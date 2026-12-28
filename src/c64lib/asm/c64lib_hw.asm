;; ——————————————————————————————————————————————————————————————————————
;; The BreadCaml Project / Progetto BreadCaml
;; Copyright (C) 21-Apr-2026 Piero Furiesi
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
;;                       C64.Hw.Mem - LOW LEVEL MEMORY ACCESS
;; -----------------------------------------------------------------------------
;; Address encodings (OCaml ints are 15 bit, addresses are 16 bit):
;;  - short form  (peek, poke):         the tagged int, sign-extended, IS the
;;      address: 0..$3FFF -> $0000-$3FFF, -16384..-1 -> $C000-$FFFF.
;;  - page form   (peek_at, poke_at):   address = page * 256 + off, both 0..255.
;; poke/poke_at refuse addresses in [$0000, caml_prot_end) (Invalid_argument);
;; unsafe_poke/unsafe_poke_at do not check anything. The value is masked to 8 bits.
;; peek_ram/peek_at_ram read the RAM under the ROMs/I/O. In $A000-$BFFF (BASIC ROM) only
;; LORAM is cleared: the Kernal and the I/O stay in, so no SEI is needed and an NMI is
;; harmless. Elsewhere all the ROMs go out with interrupts disabled, and an NMI needs
;; Nmi.block. blit_at_ram/unsafe_blit_at_ram are blit_at/unsafe_blit_at with the BASIC
;; ROM out during the copy (the source may be in $A000-$BFFF), also without SEI.
;;
;; NMOS 6502/6510 note on the pokes. STA (zp),Y, like STA abs,X and STA abs,Y, first
;; READS the target address (the "dummy read") and then writes it, even without a page
;; crossing; a plain STA abs does not. So a poke whose address is computed at run time
;; reads the register before writing it. Reading a CIA ICR ($DC0D, $DD0D) clears its
;; pending flags, so writing it (the mask) through poke, poke_at, the Vic/Sid/Cia
;; register forms (HWRPOKE, STA base,X in codegen.asm) can lose an interrupt that is
;; pending exactly then. Writing the ICR is done at start up, with the source masked,
;; so this has no effect in practice (the 65C02 does not read for a STA). A poke at a
;; literal address with -O inline-hw is a STA abs and does not read.

!ifndef caml_prot_end {                 ;End of the memory the program owns: pokes
        caml_prot_end = caml_stack_end  ; below it are refused. (With the stack in
}                                       ; $E000+, -stack-hi: heap end.)

!zone caml_C64_HW {

;; short form: ACCU := sign-extended Int_val(ACCU)
!macro caml_hw_addr_short {
        LDA ACCU + 1
        CMP # $80
        ROR ACCU + 1
        ROR ACCU
}
;; page form: ACCU = page, SP[0] = off -> ACCU := page * 256 + off   {Y = 0}
!macro caml_hw_addr_page {
        LSR ACCU + 1
        ROR ACCU
        LDX ACCU                        ;X := page
        INY
        LDA (SP),Y
        LSR
        DEY
        LDA (SP),Y
        ROR                             ;A := off
        STA ACCU
        STX ACCU + 1
}
;; C := 1 iff ACCU (address) >= caml_prot_end (unsigned 16 bit compare)
!macro caml_hw_check {
        LDA ACCU
        CMP # <caml_prot_end
        LDA ACCU + 1
        SBC # >caml_prot_end
}
;; A := low 8 bits of Int_val(SP[.n])   {leaves Y = 0}
!macro caml_hw_value .n {
        LDY # .n * 2 + 1
        LDA (SP),Y
        LSR
        DEY
        LDA (SP),Y
        ROR
        LDY # 0
}
!macro caml_hw_int16 .n {               ;TMP,TMP+1 := Int_val(SP[.n])  {Y = 0}
        LDY # .n * 2 + 1
        LDA (SP),Y
        LSR
        STA TMP + 1
        DEY
        LDA (SP),Y
        ROR
        STA TMP
        LDY # 0
}
!macro caml_hw_ret_int {                ;ACCU := Val_int(A)
        STY ACCU + 1
        SEC
        ROL
        STA ACCU
        ROL ACCU + 1
}
!macro caml_hw_value8 .n {              ;A := the smallint SP[.n]  {Y = 0}
        LDY # .n * 2 + 1
        LDA (SP),Y
        LDY # 0
}
!macro caml_hw_ret_sm {                 ;ACCU := the smallint A  {Y = 0}
        STA ACCU + 1
        LDA # 1
        STA ACCU
}
!macro caml_hw_ret_unit {
        LDX # <Val_unit
        STX ACCU
        STY ACCU + 1
}
!macro caml_hw_read_ram {               ;A := RAM[ACCU],Y, I flag preserved
        LDA ACCU + 1
        AND # $E0
        CMP # $A0                       ;$A000-$BFFF: only the BASIC ROM covers it
        BNE @all
!ifdef caml_KERNAL_OFF {                ;(the ROMs are already out)
        LDA (ACCU),Y
} else {
        ;; Only LORAM is cleared: Kernal and I/O stay in, so an IRQ or an NMI finds
        ;; its vectors and handlers as usual and no SEI is needed. The handlers do
        ;; not change the CPU port, so the read-modify-write cannot be corrupted.
        LDA C64_R6510
        PHA
        AND # $FE
        STA C64_R6510
        LDA (ACCU),Y
        TAX
        PLA
        STA C64_R6510
        TXA
}
        JMP @out
@all    PHP
        SEI
        LDA C64_R6510
        PHA
        AND # C64_R6510_RAM             ;all ROMs and the I/O out: an NMI would
        STA C64_R6510                   ; find $FFFA in RAM (see Nmi.block)
        LDA (ACCU),Y
        TAX
        PLA
        STA C64_R6510
        PLP
        TXA
@out
}

!ifdef caml_PRIM__caml_nonstd_hw_peek {
caml_nonstd_hw_peek
        +caml_hw_addr_short
        LDA (ACCU),Y
        +caml_hw_ret_int
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_peek_ram {
caml_nonstd_hw_peek_ram
        +caml_hw_addr_short
        +caml_hw_read_ram
        +caml_hw_ret_int
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_peek_at {
caml_nonstd_hw_peek_at
        +caml_hw_addr_page
        LDY # 0
        LDA (ACCU),Y
        +caml_hw_ret_int
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_peek_at_ram {
caml_nonstd_hw_peek_at_ram
        +caml_hw_addr_page
        LDY # 0
        +caml_hw_read_ram
        +caml_hw_ret_int
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_unsafe_poke {
caml_nonstd_hw_unsafe_poke
        +caml_hw_addr_short
        +caml_hw_value 0
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_poke {
caml_nonstd_hw_poke
        +caml_hw_addr_short
        +caml_hw_check
        BCC @err
        +caml_hw_value 0
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
@err    +caml_raise Invalid_argument, "C64.Hw.Mem.poke"
}

!ifdef caml_PRIM__caml_nonstd_hw_unsafe_poke_at {
caml_nonstd_hw_unsafe_poke_at
        +caml_hw_addr_page
        +caml_hw_value 1
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_poke_at {
caml_nonstd_hw_poke_at
        +caml_hw_addr_page
        LDY # 0
        +caml_hw_check
        BCC @err
        +caml_hw_value 1
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
@err    +caml_raise Invalid_argument, "C64.Hw.Mem.poke_at"
}

;; ---- block operations --------------------------------------------------------
;; fill_at page off len v / blit_at spage soff dpage doff len
;; len is 0..16383. The checked versions raise Invalid_argument if the (first)
;; destination address is below caml_prot_end, if len is negative, or if the
;; destination range wraps around $FFFF. A range ending exactly at $FFFF is ok.
;; blit_at works also if source and destination overlap.

!ifdef caml_AUX__caml_hw_fill {
caml_hw_fill
        ;; ACCU = destination, TMP,TMP+1 = count, A = value
        LDX TMP + 1                     ;X := number of full pages
        BEQ @rem
@page   LDY # 0
@byte   STA (ACCU),Y
        INY
        BNE @byte
        INC ACCU + 1
        DEX
        BNE @page
@rem    LDY TMP                         ;Y := remaining bytes
        BEQ @done
@rbyte  DEY
        STA (ACCU),Y
        BNE @rbyte
@done   LDY # 0
        +caml_hw_ret_unit
        RTS
}

!ifdef caml_AUX__caml_hw_blit {
caml_hw_blit
        ;; ACCU = source, TMP+4,TMP+5 = destination, TMP,TMP+1 = count
        LDA TMP + 4
        CMP ACCU
        LDA TMP + 5
        SBC ACCU + 1
        BCS @bwd                        ;destination >= source: copy backwards
        LDX TMP + 1                     ;forward copy: X := full pages
        BEQ @frem
@fpage  LDY # 0
@fbyte  LDA (ACCU),Y
        STA (TMP + 4),Y
        INY
        BNE @fbyte
        INC ACCU + 1
        INC TMP + 5
        DEX
        BNE @fpage
@frem   LDY # 0
        CPY TMP
        BEQ @done
@frbyte LDA (ACCU),Y
        STA (TMP + 4),Y
        INY
        CPY TMP
        BNE @frbyte
@done   LDY # 0
        +caml_hw_ret_unit
        RTS
@bwd    CLC                             ;backward copy: point both addresses
        LDA ACCU + 1                    ; to the end of the last full page,
        ADC TMP + 1                     ; copy the remainder first, then the
        STA ACCU + 1                    ; full pages from the top.
        CLC
        LDA TMP + 5
        ADC TMP + 1
        STA TMP + 5
        LDY TMP
        BEQ @bpages
        DEY
@brbyte LDA (ACCU),Y
        STA (TMP + 4),Y
        DEY
        CPY # $FF
        BNE @brbyte
@bpages LDX TMP + 1
        BEQ @bdone
@bpage  DEC ACCU + 1
        DEC TMP + 5
        LDY # $FF
@bbyte  LDA (ACCU),Y
        STA (TMP + 4),Y
        DEY
        CPY # $FF
        BNE @bbyte
        DEX
        BNE @bpage
@bdone  JMP @done
}

!ifdef caml_PRIM__caml_nonstd_hw_unsafe_fill_at {
caml_nonstd_hw_unsafe_fill_at
        +caml_hw_addr_page
        +caml_hw_int16 1
        +caml_hw_value 2
        JMP caml_hw_fill
}

!ifdef caml_PRIM__caml_nonstd_hw_fill_at {
caml_nonstd_hw_fill_at
        +caml_hw_addr_page
        +caml_hw_int16 1
        LDA ACCU
        CMP # <caml_prot_end
        LDA ACCU + 1
        SBC # >caml_prot_end
        BCC @err                        ;destination below caml_prot_end
        LDA TMP + 1
        CMP # $40
        BCS @err                        ;negative length
        LDA ACCU
        CLC
        ADC TMP
        STA TMP + 2
        LDA ACCU + 1
        ADC TMP + 1
        BCC @ok
        ORA TMP + 2
        BNE @err                        ;wraps around $FFFF
@ok     +caml_hw_value 2
        JMP caml_hw_fill
@err    +caml_raise Invalid_argument, "C64.Hw.Mem.fill_at"
}


;; ---- the same with the value a Smallint.t (peek8, poke8, fill8...) -------------

!ifdef caml_PRIM__caml_nonstd_hw_peek8 {
caml_nonstd_hw_peek8
        +caml_hw_addr_short
        LDA (ACCU),Y
        +caml_hw_ret_sm
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_peek_ram8 {
caml_nonstd_hw_peek_ram8
        +caml_hw_addr_short
        +caml_hw_read_ram
        +caml_hw_ret_sm
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_peek_at8 {
caml_nonstd_hw_peek_at8
        +caml_hw_addr_page
        LDY # 0
        LDA (ACCU),Y
        +caml_hw_ret_sm
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_peek_at_ram8 {
caml_nonstd_hw_peek_at_ram8
        +caml_hw_addr_page
        LDY # 0
        +caml_hw_read_ram
        +caml_hw_ret_sm
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_unsafe_poke8 {
caml_nonstd_hw_unsafe_poke8
        +caml_hw_addr_short
        +caml_hw_value8 0
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_poke8 {
caml_nonstd_hw_poke8
        +caml_hw_addr_short
        +caml_hw_check
        BCC @err
        +caml_hw_value8 0
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
@err    +caml_raise Invalid_argument, "C64.Hw.Mem.poke8"
}

!ifdef caml_PRIM__caml_nonstd_hw_unsafe_poke_at8 {
caml_nonstd_hw_unsafe_poke_at8
        +caml_hw_addr_page
        +caml_hw_value8 1
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_poke_at8 {
caml_nonstd_hw_poke_at8
        +caml_hw_addr_page
        LDY # 0
        +caml_hw_check
        BCC @err
        +caml_hw_value8 1
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
@err    +caml_raise Invalid_argument, "C64.Hw.Mem.poke_at8"
}

!ifdef caml_PRIM__caml_nonstd_hw_unsafe_fill_at8 {
caml_nonstd_hw_unsafe_fill_at8
        +caml_hw_addr_page
        +caml_hw_int16 1
        +caml_hw_value8 2
        JMP caml_hw_fill
}

!ifdef caml_PRIM__caml_nonstd_hw_fill_at8 {
caml_nonstd_hw_fill_at8
        +caml_hw_addr_page
        +caml_hw_int16 1
        LDA ACCU
        CMP # <caml_prot_end
        LDA ACCU + 1
        SBC # >caml_prot_end
        BCC @err                        ;destination below caml_prot_end
        LDA TMP + 1
        CMP # $40
        BCS @err                        ;negative length
        LDA ACCU
        CLC
        ADC TMP
        STA TMP + 2
        LDA ACCU + 1
        ADC TMP + 1
        BCC @ok
        ORA TMP + 2
        BNE @err                        ;wraps around $FFFF
@ok     +caml_hw_value8 2
        JMP caml_hw_fill
@err    +caml_raise Invalid_argument, "C64.Hw.Mem.fill_at8"
}

!ifdef caml_PRIM__caml_nonstd_hw_unsafe_blit_at {
caml_nonstd_hw_unsafe_blit_at
        +caml_hw_addr_page
        +caml_hw_value 1
        STA TMP + 5
        +caml_hw_value 2
        STA TMP + 4
        +caml_hw_int16 3
        JMP caml_hw_blit
}

;; the checked forms: ACCU = source, SP[0..] = soff, dpage, doff, len. The destination must
;; be at or above caml_prot_end, the length non-negative, the range must not wrap
;; around $FFFF; then it jumps to .target (caml_hw_blit or caml_hw_blit_ram).
!macro caml_hw_blit_checked .target, .name {
        +caml_hw_addr_page
        +caml_hw_value 1
        STA TMP + 5
        +caml_hw_value 2
        STA TMP + 4
        +caml_hw_int16 3
        LDA TMP + 4
        CMP # <caml_prot_end
        LDA TMP + 5
        SBC # >caml_prot_end
        BCC @err                        ;destination below caml_prot_end
        LDA TMP + 1
        CMP # $40
        BCS @err                        ;negative length
        LDA TMP + 4
        CLC
        ADC TMP
        STA TMP + 2
        LDA TMP + 5
        ADC TMP + 1
        BCC @ok
        ORA TMP + 2
        BNE @err                        ;wraps around $FFFF
@ok     JMP .target
@err    +caml_raise Invalid_argument, .name
}

!ifdef caml_PRIM__caml_nonstd_hw_blit_at {
caml_nonstd_hw_blit_at
        +caml_hw_blit_checked caml_hw_blit, "C64.Hw.Mem.blit_at"
}

;; blit_at_ram: the same, with the BASIC ROM out during the copy: the source may be the RAM
;; under it. Only LORAM is cleared (Kernal and I/O stay in: IRQ and NMI are served as usual,
;; no SEI, and a long copy does not stop the clock or the keyboard). With -kernal-off the
;; ROMs are out already. The handlers do not change the CPU port, so the read-modify-write
;; is safe; a handler that calls the BASIC ROM would not be.
!ifdef caml_PRIM__caml_nonstd_hw_blit_at_ram {
caml_nonstd_hw_blit_at_ram
        +caml_hw_blit_checked caml_hw_blit_ram, "C64.Hw.Mem.blit_at_ram"
}

!ifdef caml_PRIM__caml_nonstd_hw_unsafe_blit_at_ram {
caml_nonstd_hw_unsafe_blit_at_ram
        +caml_hw_addr_page
        +caml_hw_value 1
        STA TMP + 5
        +caml_hw_value 2
        STA TMP + 4
        +caml_hw_int16 3
        JMP caml_hw_blit_ram
}

!ifdef caml_AUX__caml_hw_blit_ram {
caml_hw_blit_ram
!ifdef caml_KERNAL_OFF {
        JMP caml_hw_blit
} else {
        LDA C64_R6510
        PHA
        AND # $FE                       ;LORAM := 0: RAM instead of the BASIC ROM
        STA C64_R6510
        JSR caml_hw_blit                ;(sets the result and ends with RTS)
        PLA
        STA C64_R6510
        RTS
}
}

;; ---- NMI blocking ------------------------------------------------------------
;; Nmi.block: the NMI vector is pointed to an RTI and a CIA2 timer NMI is
;; forced. The RTI does not read $DD0D (no ACK): CIA2 keeps /NMI low, no further
;; edge can occur (RESTORE key included) until Nmi.unblock (or program exit).
;; Needed by peek_ram/peek_at_ram outside $A000-$BFFF, which run with all ROMs
;; switched off. The vector that was in use (the Kernal's, or the stub of the
;; [%nmi] handlers, see c64lib_irq.asm) is saved, and put back by unblock; a
;; second block leaves the saved vector alone. The CIA2 interrupt mask is
;; cleared by both: the NMI handlers must be enabled again by the program.

!ifdef caml_AUX__caml_hw_nmi_data {
caml_hw_nmi_data                        ;+0,+1: NMI vector found by block
        !word 0                         ;+2: <> 0 if block is in effect
        !byte 0
}

!ifdef caml_PRIM__caml_nonstd_hw_nmi_block {
caml_nonstd_hw_nmi_block
        PHP
        SEI
        LDA caml_hw_nmi_data + 2
        BNE @have
        LDA C64_NMINV
        STA caml_hw_nmi_data
        LDA C64_NMINV + 1
        STA caml_hw_nmi_data + 1
        LDA # 1
        STA caml_hw_nmi_data + 2
@have   LDA # <@rti
        STA C64_NMINV
        LDA # >@rti
        STA C64_NMINV + 1
        LDA # C64_CIA_ICR_ALL
        STA C64_CIA2_ICR             ;disable all CIA2 interrupt sources
        LDA C64_CIA2_ICR             ; and acknowledge pending ones
        LDA # 1
        STA C64_CIA2_TALO
        STY C64_CIA2_TAHI             ;timer A latch := 1
        LDA # C64_CIA_ICR_SET | C64_CIA_ICR_TA
        STA C64_CIA2_ICR             ;enable NMI on timer A underflow
        LDA # C64_CIA_CR_LOAD | C64_CIA_CR_ONESHOT | C64_CIA_CR_START
        STA C64_CIA2_CRA             ;force load, one shot, start
        NOP
        NOP
        NOP
        NOP                             ;the NMI occurs here (and is ignored)
        PLP
        +caml_hw_ret_unit
        RTS
@rti    RTI
}

!ifdef caml_PRIM__caml_nonstd_hw_nmi_unblock {
caml_nonstd_hw_nmi_unblock
        PHP
        SEI
        LDA # C64_CIA_ICR_ALL
        STA C64_CIA2_ICR             ;disable all CIA2 interrupt sources
        LDA C64_CIA2_ICR             ; and acknowledge pending ones
        LDA caml_hw_nmi_data + 2
        BEQ @kern                       ;not blocked: the Kernal's vector, as before
        LDA caml_hw_nmi_data
        STA C64_NMINV
        LDA caml_hw_nmi_data + 1
        STA C64_NMINV + 1
        LDA # 0
        STA caml_hw_nmi_data + 2
        BEQ @done
@kern   LDA # <C64_KNMI
        STA C64_NMINV
        LDA # >C64_KNMI
        STA C64_NMINV + 1
@done   PLP
        +caml_hw_ret_unit
        RTS
}

;; ---- chip registers ------------------------------------------------------------
;; peek off / poke off v on VIC-II, SID, CIA1, CIA2: off = register offset from
;; the chip base address (0..127; larger values wrap modulo 128). No checks at all.
;; Color RAM: off = 0..999, reads return the low nybble only.

!macro caml_hw_reg_peek .base {
        LDA ACCU
        LSR
        TAX                             ;X := Int_val(off) mod 128
        LDA .base,X
        +caml_hw_ret_int
        RTS
}
!macro caml_hw_reg_peek8 .base {
        LDA ACCU
        LSR
        TAX                             ;X := Int_val(off) mod 128
        LDA .base,X
        +caml_hw_ret_sm
        RTS
}
!macro caml_hw_reg_poke8 .base {
        LDA ACCU
        LSR
        TAX                             ;X := Int_val(off) mod 128
        +caml_hw_value8 0
        STA .base,X
        +caml_hw_ret_unit
        RTS
}
!macro caml_hw_reg_poke .base {
        LDA ACCU
        LSR
        TAX                             ;X := Int_val(off) mod 128
        +caml_hw_value 0
        STA .base,X
        +caml_hw_ret_unit
        RTS
}

!ifdef caml_PRIM__caml_nonstd_hw_vic_peek {
caml_nonstd_hw_vic_peek
        +caml_hw_reg_peek C64_VIC_M0X
}
!ifdef caml_PRIM__caml_nonstd_hw_vic_poke {
caml_nonstd_hw_vic_poke
        +caml_hw_reg_poke C64_VIC_M0X
}
!ifdef caml_PRIM__caml_nonstd_hw_sid_peek {
caml_nonstd_hw_sid_peek
        +caml_hw_reg_peek C64_SID_V1FL
}
!ifdef caml_PRIM__caml_nonstd_hw_sid_poke {
caml_nonstd_hw_sid_poke
        +caml_hw_reg_poke C64_SID_V1FL
}
!ifdef caml_PRIM__caml_nonstd_hw_cia1_peek {
caml_nonstd_hw_cia1_peek
        +caml_hw_reg_peek C64_CIA1_PRA
}
!ifdef caml_PRIM__caml_nonstd_hw_cia1_poke {
caml_nonstd_hw_cia1_poke
        +caml_hw_reg_poke C64_CIA1_PRA
}
!ifdef caml_PRIM__caml_nonstd_hw_cia2_peek {
caml_nonstd_hw_cia2_peek
        +caml_hw_reg_peek C64_CIA2_PRA
}
!ifdef caml_PRIM__caml_nonstd_hw_cia2_poke {
caml_nonstd_hw_cia2_poke
        +caml_hw_reg_poke C64_CIA2_PRA
}

!ifdef caml_PRIM__caml_nonstd_hw_color_peek {
caml_nonstd_hw_color_peek
        LSR ACCU + 1
        ROR ACCU                        ;ACCU := Int_val(off)
        LDA ACCU + 1
        CLC
        ADC # >C64_COLRAM
        STA ACCU + 1                    ;ACCU := C64_COLRAM + off
        LDA (ACCU),Y
        AND # $0F
        +caml_hw_ret_int
        RTS
}
!ifdef caml_PRIM__caml_nonstd_hw_color_poke {
caml_nonstd_hw_color_poke
        LSR ACCU + 1
        ROR ACCU
        LDA ACCU + 1
        CLC
        ADC # >C64_COLRAM
        STA ACCU + 1
        +caml_hw_value 0
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
}

}       ;; !zone caml_C64_HW

;; ---- chip registers with the value a Smallint.t -------------------------------
!ifdef caml_PRIM__caml_nonstd_hw_vic_peek8 {
caml_nonstd_hw_vic_peek8
        +caml_hw_reg_peek8 C64_VIC_M0X
}
!ifdef caml_PRIM__caml_nonstd_hw_vic_poke8 {
caml_nonstd_hw_vic_poke8
        +caml_hw_reg_poke8 C64_VIC_M0X
}
!ifdef caml_PRIM__caml_nonstd_hw_sid_peek8 {
caml_nonstd_hw_sid_peek8
        +caml_hw_reg_peek8 C64_SID_V1FL
}
!ifdef caml_PRIM__caml_nonstd_hw_sid_poke8 {
caml_nonstd_hw_sid_poke8
        +caml_hw_reg_poke8 C64_SID_V1FL
}
!ifdef caml_PRIM__caml_nonstd_hw_cia1_peek8 {
caml_nonstd_hw_cia1_peek8
        +caml_hw_reg_peek8 C64_CIA1_PRA
}
!ifdef caml_PRIM__caml_nonstd_hw_cia1_poke8 {
caml_nonstd_hw_cia1_poke8
        +caml_hw_reg_poke8 C64_CIA1_PRA
}
!ifdef caml_PRIM__caml_nonstd_hw_cia2_peek8 {
caml_nonstd_hw_cia2_peek8
        +caml_hw_reg_peek8 C64_CIA2_PRA
}
!ifdef caml_PRIM__caml_nonstd_hw_cia2_poke8 {
caml_nonstd_hw_cia2_poke8
        +caml_hw_reg_poke8 C64_CIA2_PRA
}
!ifdef caml_PRIM__caml_nonstd_hw_color_peek8 {
caml_nonstd_hw_color_peek8
        LSR ACCU + 1
        ROR ACCU                        ;ACCU := Int_val(off)
        LDA ACCU + 1
        CLC
        ADC # >C64_COLRAM
        STA ACCU + 1                    ;ACCU := C64_COLRAM + off
        LDA (ACCU),Y
        AND # $0F
        +caml_hw_ret_sm
        RTS
}
!ifdef caml_PRIM__caml_nonstd_hw_color_poke8 {
caml_nonstd_hw_color_poke8
        LSR ACCU + 1
        ROR ACCU
        LDA ACCU + 1
        CLC
        ADC # >C64_COLRAM
        STA ACCU + 1
        +caml_hw_value8 0
        STA (ACCU),Y
        +caml_hw_ret_unit
        RTS
}
