;; ——————————————————————————————————————————————————————————————————————
;; The BreadCaml Project / Progetto BreadCaml
;; Copyright (C) 06-Dec-2026 Piero Furiesi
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
;;      RUNTIME ROUTINES FOR THE CODE COMPILED BY THE 6502 BACK-END OF OCAMLOPT
;; -----------------------------------------------------------------------------
;; Arithmetic on the machine word (16 bits) of the compiled code, and the
;; indirect call. Operands: ACCU (first) and $BE-$BF (second, "ACC2"); result:
;; ACCU. They clobber A, X, Y, ACC2 and TMP..TMP+4. The operands of
;; division are OCaml integers without the tag (15 bits, sign-extended), so
;; the quotient never overflows. Divisor <> 0 (the compiled code checks it).

!ifndef caml_BCAMLOPT !eof

!zone caml_BCAMLOPT_ASM {

.ACC2   = $BE
.REM    = TMP                   ;remainder (2 by.), also the product
.SGN    = TMP + 2               ;sign flags of the division

        ;; Indirect call: ACCU = address of the code
caml_icall
        JMP (ACCU)

        ;; caml_modify, caml_initialize (ACCU = address of the field, the new
        ;; value on the stack): a plain store, the GC is not generational.
caml_modify
caml_initialize
        LDY # 0
        LDA (SP),Y
        STA (ACCU),Y
        INY
        LDA (SP),Y
        STA (ACCU),Y
        LDY # 0
        LDA # <Val_unit
        STA ACCU
        LDA # >Val_unit
        STA ACCU + 1
        RTS

!ifdef caml_OPT__mul {
        ;; ACCU := ACCU * ACC2 (low 16 bits: the same for signed and unsigned)
caml_bcamlopt_mul
        LDA # 0
        STA TMP
        STA TMP + 1
        LDX # 16
-       LSR .ACC2 + 1
        ROR .ACC2
        BCC +
        CLC
        LDA TMP
        ADC ACCU
        STA TMP
        LDA TMP + 1
        ADC ACCU + 1
        STA TMP + 1
+       ASL ACCU
        ROL ACCU + 1
        DEX
        BNE -
        LDA TMP
        STA ACCU
        LDA TMP + 1
        STA ACCU + 1
        RTS
}

!ifdef caml_OPT__div {
        ;; ACCU := ACCU / ACC2, truncated towards zero
caml_bcamlopt_div
        JSR .sdiv
        BIT .SGN
        BPL +                           ;bit 7: quotient negative
        JMP .neg_accu
+       RTS

        ;; ACCU := ACCU mod ACC2, with the sign of the dividend
caml_bcamlopt_mod
        JSR .sdiv
        LDA .REM                        ;ACCU := remainder
        STA ACCU
        LDA .REM + 1
        STA ACCU + 1
        BIT .SGN
        BVC +                           ;bit 6: remainder negative
        JMP .neg_accu
+       RTS

        ;; Signed division, on the absolute values: ACCU := |ACCU| / |ACC2|,
        ;; REM := |ACCU| mod |ACC2|, SGN = signs flags (bit 7 = quotient is
        ;; negative, bit 6 = remainder is negative).
.sdiv   LDA # 0
        STA .SGN
        LDA ACCU + 1
        BPL +
        LDA # %11000000
        STA .SGN
        JSR .neg_accu
+       LDA .ACC2 + 1
        BPL +
        LDA .SGN
        EOR # %10000000
        STA .SGN
        SEC                             ;ACC2 := -ACC2
        LDA # 0
        SBC .ACC2
        STA .ACC2
        LDA # 0
        SBC .ACC2 + 1
        STA .ACC2 + 1
+       LDA # 0
        STA .REM
        STA .REM + 1
        LDX # 16
-       ASL ACCU
        ROL ACCU + 1
        ROL .REM
        ROL .REM + 1
        SEC
        LDA .REM
        SBC .ACC2
        TAY
        LDA .REM + 1
        SBC .ACC2 + 1
        BCC +
        STA .REM + 1
        STY .REM
        INC ACCU
+       DEX
        BNE -
        LDY # 0
        RTS

.neg_accu
        SEC
        LDA # 0
        SBC ACCU
        STA ACCU
        LDA # 0
        SBC ACCU + 1
        STA ACCU + 1
        RTS
}


;; ------------------------- FLOATING POINT (see emit.mlp) ---------------------
;; The float registers are the cells caml_nfr + 6 * n (6 bytes each). The
;; routines take the address of the operands (cells) in ACCU and ACC2 and the
;; offset of the result cell in X; they use the primitives of stdlib_floats.asm
;; (boxed floats), then copy the result block to the cell. The BASIC ROM
;; switching is done by the primitives (+caml_JSR_BASROM).

!ifdef caml_NF_ANY {
.NFD    !byte 0                         ;offset of the result cell

;; copy the float block at ACCU to the cell at offset .NFD
.nf_store
        LDX .NFD
        LDY # 0
-       LDA (ACCU),Y
        STA caml_nfr,X
        INX
        INY
        CPY # 6
        BNE -
        LDY # 0
        RTS

caml_nf_copy                            ;X = offset of the destination
        STX .NFD
        JMP .nf_store

;; push ACC2 as the second argument of a primitive
.nf_push
        SEC
        LDA SP
        SBC # 2
        STA SP
        BCS +
        DEC SP + 1
        JSR caml_spmin
+       LDY # 0
        LDA .ACC2
        STA (SP),Y
        INY
        LDA .ACC2 + 1
        STA (SP),Y
        LDY # 0
        RTS

.nf_pop
        CLC
        LDA SP
        ADC # 2
        STA SP
        BCC +
        INC SP + 1
+       RTS
}

!ifdef caml_NF__add {
caml_nf_add
        STX .NFD
        JSR .nf_push
        JSR caml_add_float
        JSR .nf_pop
        JMP .nf_store
}
!ifdef caml_NF__sub {
caml_nf_sub
        STX .NFD
        JSR .nf_push
        JSR caml_sub_float
        JSR .nf_pop
        JMP .nf_store
}
!ifdef caml_NF__mul {
caml_nf_mul
        STX .NFD
        JSR .nf_push
        JSR caml_mul_float
        JSR .nf_pop
        JMP .nf_store
}
!ifdef caml_NF__div {
caml_nf_div
        STX .NFD
        JSR .nf_push
        JSR caml_div_float
        JSR .nf_pop
        JMP .nf_store
}
!ifdef caml_NF__neg {
caml_nf_neg
        STX .NFD
        JSR caml_neg_float
        JMP .nf_store
}
!ifdef caml_NF__abs {
caml_nf_abs
        STX .NFD
        JSR caml_abs_float
        JMP .nf_store
}
!ifdef caml_NF__ofint {
caml_nf_ofint
        STX .NFD
        JSR caml_float_of_int
        JMP .nf_store
}
!ifdef caml_NF__toint {
caml_nf_toint                           ;ACCU = cell -> ACCU = tagged integer
        JMP caml_int_of_float
}

        ;; Comparison of the cells ACCU and ACC2: .A = 0 (=), 1 (>), $FF (<),
        ;; 2 (unordered: nan)
!ifdef caml_NF__cmp {
caml_nf_cmp
        LDY # 5
        LDA (ACCU),Y
        TAX                             ;flag of the first
        LDA (.ACC2),Y
        STA .NFD                        ;flag of the second
        TXA
        ORA .NFD
        BNE .nf_special
        LDA ACCU                        ;both finite: FAC := first
        STA caml_float_loadFAC__addr
        LDA ACCU + 1
        STA caml_float_loadFAC__addr + 1
        JSR caml_float_loadFAC
        LDA .ACC2                       ;ROM: compare FAC with (Y:A)
        LDY .ACC2 + 1
        +caml_JSR_BASROM C64_FCOMP
        LDY # 0
        RTS
.nf_special
        CPX # $80
        BEQ .nf_unord
        LDA .NFD
        CMP # $80
        BEQ .nf_unord
        TXA                             ;flags 0, 1, $FF = ranks 0, 1, -1
        SEC
        SBC .NFD
        BEQ .nf_eq
        BVC +
        EOR # $80
+       BMI .nf_lt
        LDA # 1
        RTS
.nf_lt  LDA # $FF
        RTS
.nf_eq  LDA # 0
        RTS
.nf_unord
        LDA # 2
        RTS
}

        ;; Out of memory, or no room in the stack (see memory_mc.asm)
caml_bcamlopt_oom
        +caml_raise Out_of_memory
caml_bcamlopt_stack_overflow
        +caml_raise Stack_overflow

        ;; Stack pointer adjustment by A bytes (1..255), clobbers A only
caml_sp_sub
        STA .spt
        SEC
        LDA SP
        SBC .spt
        STA SP
        BCS +
        DEC SP + 1
        JMP caml_spmin                  ;checks the lower limit, then returns
+       RTS
caml_sp_add
        CLC
        ADC SP
        STA SP
        BCC +
        INC SP + 1
+       RTS
.spt    !byte 0

        ;; Allocation of the frame of a function (A = size, 1..255): as caml_sp_sub,
        ;; then the frame is filled with $01. The GC scans the slots that the
        ;; function has not written yet: they must be integers (odd words).
        ;; Clobbers A, X, Y and TMP.
caml_sp_subz
        PHA
        JSR caml_sp_sub
        PLA
        LDX # 0
        ;; caml_fillz: fill with $01 the A + 256 * X bytes at SP (clobbers A, X, Y, TMP)
caml_fillz
        PHA
        LDA SP
        STA TMP
        LDA SP + 1
        STA TMP + 1
        LDA # 1
        CPX # 0
        BEQ ++
        LDY # 0
-       STA (TMP),Y
        INY
        BNE -
        INC TMP + 1
        DEX
        BNE -
++      PLA
        TAY
        BEQ +
        LDA # 1
-       DEY
        STA (TMP),Y
        BNE -
+       RTS

        ;; Garbage collection from an allocation point of the compiled code:
        ;;   JSR caml_gcm / !byte words, m0, m1, m2, m3
        ;; words = the size wanted (see caml_gc); the 25-bit mask says which
        ;; register cells (indexes of the zero page pairs of the back end) hold a
        ;; live Val: they are pushed on the stack (roots, updated by the
        ;; compaction) and loaded again afterwards. The cells of the GC
        ;; workspace ($3D-$46) are saved as they are. Returns after the data.
caml_gcm
        PLA
        STA $BE
        PLA
        STA $BF
        LDY # 1
        LDA ($BE),Y
        STA .gw
        LDX # 0
-       INY
        LDA ($BE),Y
        STA .vm,X
        INX
        CPX # 4
        BNE -
        CLC
        LDA $BE
        ADC # 5
        STA .gr
        LDA $BF
        ADC # 0
        STA .gr + 1
        LDX # 9                         ;save the workspace cells
-       LDA $3D,X
        STA .rs,X
        DEX
        BPL -
        LDA # 0                         ;count the live Val cells
        STA .cnt
        LDX # 3
.gc1    LDA .vm,X
        LDY # 8
.gc2    LSR
        BCC .gc3
        INC .cnt
.gc3    DEY
        BNE .gc2
        DEX
        BPL .gc1
        LDA .cnt
        ASL
        STA .cb
        BEQ +
        JSR caml_sp_sub
+       JSR .gcm_mask
.gp1    LSR .vt + 3
        ROR .vt + 2
        ROR .vt + 1
        ROR .vt
        BCC .gp2
        LDA .zt,X
        STA $BE
        LDY # 0
        LDA ($BE),Y
        STA .t0
        INY
        LDA ($BE),Y
        STA .t1
        LDY .off
        LDA .t0
        STA (SP),Y
        INY
        LDA .t1
        STA (SP),Y
        INY
        STY .off
.gp2    INX
        CPX # 25
        BNE .gp1
        LDX .gw
        JSR caml_gc
        LDX # 9                         ;restore the workspace cells
-       LDA .rs,X
        STA $3D,X
        DEX
        BPL -
        JSR .gcm_mask
.gq1    LSR .vt + 3
        ROR .vt + 2
        ROR .vt + 1
        ROR .vt
        BCC .gq2
        LDA .zt,X
        STA $BE
        LDY .off
        LDA (SP),Y
        STA .t0
        INY
        LDA (SP),Y
        STA .t1
        INY
        STY .off
        LDY # 0
        LDA .t0
        STA ($BE),Y
        INY
        LDA .t1
        STA ($BE),Y
.gq2    INX
        CPX # 25
        BNE .gq1
        LDA .cb
        BEQ +
        JSR caml_sp_add
+       LDA .gr + 1
        PHA
        LDA .gr
        PHA
        RTS
        ;; .vt := .vm, .off := 0, $BF := 0, X := 0
.gcm_mask
        LDX # 3
-       LDA .vm,X
        STA .vt,X
        DEX
        BPL -
        LDA # 0
        STA .off
        STA $BF
        TAX
        RTS
.zt     !byte $2F,$31,$33,$35,$37,$39,$3B,$3D,$3F,$41,$43,$45
        !byte $03,$05,$08,$0A,$0E,$10,$13,$15,$17,$19,$1B,$1D,$1F
.vm     !byte 0,0,0,0
.vt     !byte 0,0,0,0
.rs     !fill 10, 0
.gw     !byte 0
.gr     !word 0
.cnt    !byte 0
.cb     !byte 0
.off    !byte 0
.t0     !byte 0
.t1     !byte 0

        ;; Shared prologue/epilogue of the compiled functions that make calls
        ;; (-O size). The frame is [slots][return address]: A = its size.
        ;; caml_enter: JSR'd as the first instruction of the function; moves the
        ;; return address from the hardware stack into the frame. Clobbers A, Y.
caml_enter
        STA .fs
        PLA
        STA .rl
        PLA
        STA .rh
        LDA .fs
        JSR caml_sp_subz
        LDY .fs
        DEY
        DEY
        PLA
        STA (SP),Y
        INY
        PLA
        STA (SP),Y
        LDA .rh
        PHA
        LDA .rl
        PHA
        RTS
        ;; caml_leave: JMP'd to return: the return address goes back to the
        ;; hardware stack, the frame is popped, return to the caller.
caml_leave
        STA .fs
        TAY
        DEY
        LDA (SP),Y
        PHA
        DEY
        LDA (SP),Y
        PHA
        LDA .fs
        JMP caml_sp_add
        ;; caml_tleave: JSR'd just before the JMP of a tail call: same as
        ;; caml_leave, but it returns to the next instruction (the JMP), with
        ;; the return address of the caller already on the hardware stack.
caml_tleave
        STA .fs
        PLA
        STA .rl
        PLA
        STA .rh
        LDY .fs
        DEY
        LDA (SP),Y
        PHA
        DEY
        LDA (SP),Y
        PHA
        LDA .fs
        JSR caml_sp_add
        LDA .rh
        PHA
        LDA .rl
        PHA
        RTS
.fs     !byte 0
.rl     !byte 0
.rh     !byte 0

        ;; Float function without a primitive in BreadCaml (acos, sinh, ...)
!ifdef caml_REF__caml_nf_unimpl {
caml_nf_unimpl
        +caml_raise Failure, "float function not available"
}

        ;; Array or string access out of bounds
!ifdef caml_REF__caml_ml_array_bound_error {
caml_ml_array_bound_error
        +caml_raise Invalid_argument, "index out of bounds"
}

} ;!zone caml_BCAMLOPT_ASM
