;; ——————————————————————————————————————————————————————————————————————
;; The BreadCaml Project / Progetto BreadCaml
;; Copyright (C) 12-Dec-2026 Piero Furiesi
;;
;; This program is  free software; you can redistribute  it and/or modify
;; it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
;; as specified in the LICENSE-en file in the project root folder.
;;
;; Questo  programma  è software  libero;  può  essere ridistribuito  e/o
;; modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
;; 2, come specificato nel file  LICENZA-it nella cartella principale del
;; progetto.
;; ——————————————————————————————————————————————————————————————————————
;; -----------------------------------------------------------------------------
;; -----------------------------------------------------------------------------
;;               C64.Reu - REC (REU 17xx and compatible) DMA transfers
;; -----------------------------------------------------------------------------
;; Registers of the REC at $DF00-$DF0A (Hable, "Programming the Commodore RAM
;; Expansion Units", C=Hacking #8; zimmers.net reu.registers; VICE reu.c).
;; Only the primitives that move data are here (the access to the Bytes needs
;; the address of the block); detection and sizing are in c64_reu.ml.
;;
;; One transfer is one DMA of 1..16383 bytes. The command register is written
;; with execute ($80) + "$FF00 trigger disabled" ($10) + type, no autoload;
;; the address control register is 0 (both addresses increment) and no REC
;; interrupt is enabled. The DMA stops the CPU: the instruction that follows
;; the write of the command register starts when the transfer is over.
;; Interrupts are masked (SEI) while the registers are programmed.
;;
;; What the REC sees of the C64 is what the CPU sees (PLA): the I/O area, and
;; the Kernal ROM if it is on. For the BASIC ROM ($A000-$BFFF) the primitive
;; puts LORAM = 0 during the transfer, so that a bitmap under the ROM can be
;; stashed; writes into $A000-$BFFF go to the RAM anyway. $D000-$DFFF is the
;; I/O area (color RAM at $D800 included: only the low nibbles are meaningful);
;; the I/O must be visible (CHAREN = 1), as it is in every BreadCaml program.
;;
;; arguments (all 15 bit non negative integers)
;;   *_b  bytes ofs hi lo len      the block of the Bytes + ofs is the C64 side
;;   *_r  page off hi lo len       C64 address = page * 256 + off
;;   REU address (24 bit) = hi * 8192 + lo   (hi 0..2047, lo 0..8191)
;; stash: C64 -> REU, fetch: REU -> C64, swap: exchange, verify: compare.
;; Result: 0, or 1 if verify found a difference (always 0 for the others).
;; NO CHECKS on the Bytes (the OCaml wrapper validates the range); the _r
;; versions that write into the C64 (fetch, swap) raise Invalid_argument if the
;; destination is below caml_prot_end or wraps around $FFFF.

!zone caml_C64_REU {

caml_REU_BASE   = $DF00                 ;status, command, C64 addr, REU addr,
caml_REU_CMD    = $DF01                 ; bank, length, interrupt mask,
caml_REU_C64    = $DF02                 ; address control
caml_REU_ADDR   = $DF04
caml_REU_BANK   = $DF06
caml_REU_LEN    = $DF07
caml_REU_IMASK  = $DF09
caml_REU_ACTL   = $DF0A

;; TMP map: +0,+1 C64 address   +2 bank   +3,+4 REU offset (16 bit)
;;          +5,+6 length        +7 command type   +8..+11 hi, lo   +12 scratch

;; TMP + .dst := Int_val(SP[.n])  (16 bit, non negative)   {Y = 0}
!macro caml_reu_int .n, .dst {
        LDY # .n * 2 + 1
        LDA (SP),Y
        LSR
        STA .dst + 1
        DEY
        LDA (SP),Y
        ROR
        STA .dst
        LDY # 0
}

;; hi (SP[.n]), lo (SP[.n+1]) -> TMP+2 (bank), TMP+3,4 (offset in the bank)
;; REU address = hi * 8192 + lo;  bank = hi >> 3;  offset = (hi & 7) << 13 | lo
!macro caml_reu_addr .n {
        +caml_reu_int .n, TMP + 8       ;hi
        +caml_reu_int .n + 1, TMP + 10  ;lo
        LDA TMP + 8
        LSR
        LSR
        LSR
        STA TMP + 2
        LDA TMP + 9
        ASL
        ASL
        ASL
        ASL
        ASL
        ORA TMP + 2
        STA TMP + 2                     ;bank
        LDA TMP + 8
        AND # 7
        ASL
        ASL
        ASL
        ASL
        ASL
        ORA TMP + 11
        STA TMP + 4                     ;offset, high byte
        LDA TMP + 10
        STA TMP + 3                     ;offset, low byte
}

;; Bytes version: ACCU = bytes, SP[0] = ofs, SP[1],SP[2] = hi,lo, SP[3] = len
!macro caml_reu_bytes .type {
        LDA # .type
        STA TMP + 7
        +caml_reu_int 0, TMP + 12       ;ofs (TMP+12,13)
        CLC
        LDA ACCU
        ADC TMP + 12
        STA TMP
        LDA ACCU + 1
        ADC TMP + 13
        STA TMP + 1                     ;C64 address = block + ofs
        +caml_reu_addr 1
        +caml_reu_int 3, TMP + 5        ;len
}

;; raw version: ACCU = page, SP[0] = off, SP[1],SP[2] = hi,lo, SP[3] = len
!macro caml_reu_raw .type {
        LDA # .type
        STA TMP + 7
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
        STA TMP + 1                     ;page
        +caml_reu_int 0, TMP + 12
        LDA TMP + 12
        STA TMP                         ;off
        +caml_reu_addr 1
        +caml_reu_int 3, TMP + 5        ;len
}

!ifdef caml_AUX__caml_reu_chk {
;; C := 1 if the C64 range TMP,TMP+1 + TMP+5,TMP+6 is not writable
caml_reu_chk
        LDA TMP
        CMP # <caml_prot_end
        LDA TMP + 1
        SBC # >caml_prot_end
        BCC @bad                        ;below caml_prot_end
        LDA TMP
        CLC
        ADC TMP + 5
        STA TMP + 12
        LDA TMP + 1
        ADC TMP + 6
        BCC @ok
        ORA TMP + 12
        BNE @bad                        ;wraps around $FFFF
@ok     CLC
        RTS
@bad    SEC
        RTS
}

!ifdef caml_AUX__caml_reu_go {
;; the transfer: parameters in TMP (see the map above); returns Val_int(0 or 1)
caml_reu_go
        LDX # 0
        LDA TMP + 5
        ORA TMP + 6
        BEQ @ret                        ;len = 0: nothing (the REC would move 64 KB)
        PHP
        SEI
        LDA C64_R6510
        PHA
        AND # 3
        CMP # 3
        BNE @io
        LDA C64_R6510
        AND # $FE                       ;LORAM := 0: BASIC ROM off, I/O stays
        STA C64_R6510
@io     LDA TMP
        STA caml_REU_C64
        LDA TMP + 1
        STA caml_REU_C64 + 1
        LDA TMP + 3
        STA caml_REU_ADDR
        LDA TMP + 4
        STA caml_REU_ADDR + 1
        LDA TMP + 2
        STA caml_REU_BANK
        LDA TMP + 5
        STA caml_REU_LEN
        LDA TMP + 6
        STA caml_REU_LEN + 1
        LDA # 0
        STA caml_REU_IMASK              ;no interrupts
        STA caml_REU_ACTL               ;both addresses increment
        LDA caml_REU_BASE               ;clears the status flags
        LDA TMP + 7
        ORA # $90                       ;execute, no $FF00 trigger, no autoload
        STA caml_REU_CMD                ;the DMA runs here
        LDA caml_REU_BASE
        AND # $20                       ;verify error
        BEQ @nov
        LDX # 1
@nov    PLA
        STA C64_R6510
        PLP
@ret    LDY # 0
        STY ACCU + 1
        TXA
        SEC
        ROL
        STA ACCU                        ;Val_int(X)
        RTS
}

!ifdef caml_PRIM__caml_nonstd_reu_stash_b {
caml_nonstd_reu_stash_b
        +caml_reu_bytes 0
        JMP caml_reu_go
}
!ifdef caml_PRIM__caml_nonstd_reu_fetch_b {
caml_nonstd_reu_fetch_b
        +caml_reu_bytes 1
        JMP caml_reu_go
}
!ifdef caml_PRIM__caml_nonstd_reu_swap_b {
caml_nonstd_reu_swap_b
        +caml_reu_bytes 2
        JMP caml_reu_go
}
!ifdef caml_PRIM__caml_nonstd_reu_verify_b {
caml_nonstd_reu_verify_b
        +caml_reu_bytes 3
        JMP caml_reu_go
}

!ifdef caml_PRIM__caml_nonstd_reu_stash_r {
caml_nonstd_reu_stash_r
        +caml_reu_raw 0
        JMP caml_reu_go
}
!ifdef caml_PRIM__caml_nonstd_reu_fetch_r {
caml_nonstd_reu_fetch_r
        +caml_reu_raw 1
        JSR caml_reu_chk
        BCS @err
        JMP caml_reu_go
@err    +caml_raise Invalid_argument, "C64.Reu.fetch"
}
!ifdef caml_PRIM__caml_nonstd_reu_swap_r {
caml_nonstd_reu_swap_r
        +caml_reu_raw 2
        JSR caml_reu_chk
        BCS @err
        JMP caml_reu_go
@err    +caml_raise Invalid_argument, "C64.Reu.swap"
}
!ifdef caml_PRIM__caml_nonstd_reu_verify_r {
caml_nonstd_reu_verify_r
        +caml_reu_raw 3
        JMP caml_reu_go
}

}
