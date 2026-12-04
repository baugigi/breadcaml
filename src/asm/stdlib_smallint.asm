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
;;                       SMALLINT: 8-BIT UNSIGNED INTEGERS
;; -----------------------------------------------------------------------------
;; The smallint n, 0 <= n <= 255, is the Caml word [$01][n]: the lo byte (ACCU)
;; is $01 (the tag bit of an immediate value, the rest is 0) and the hi byte
;; (ACCU + 1) is n itself. As a Caml int it is 128n (mod 2^16), so it is not
;; the int n: use of_int, to_int. The arithmetic is modulo 256 and works
;; directly on the hi byte; the lo byte of an operand is always $01 and the
;; one of the result is that of the 1st operand, already in ACCU.
;; Primitives: 1st argument in ACCU, 2nd one in SP[0] (popped by CCALL).
;; All the routines require Y = 0 and return with Y = 0.

!zone caml_SMALLINT {

;; caml_sm_ld2: A := n of ACCU, TMP := n of SP[0]   {Y = 0 at entry and at exit}
!ifdef caml_AUX__caml_sm_ld2 {
caml_sm_ld2
        LDY # 1
        LDA (SP),Y
        STA TMP
        DEY
        LDA ACCU + 1
        RTS
}

;; caml_sm_cmp: compare n of ACCU with n of SP[0], as unsigned numbers:
;; Z := (equal), C := (ACCU >= SP[0])   {Y = 0 at entry and at exit}
!ifdef caml_AUX__caml_sm_cmp {
caml_sm_cmp
        JSR caml_sm_ld2
        CMP TMP
        RTS
}

;; caml_sm_cnt: X := min(8, Int_val(SP[0])), the count of a shift (8 if < 0)
!ifdef caml_AUX__caml_sm_cnt {
caml_sm_cnt
        LDY # 1
        LDA (SP),Y
        BNE +                           ;hi byte <> 0: the count is not in 0..127
        DEY
        LDA (SP),Y
        LSR
        CMP # 8
        BCC ++
+       LDA # 8
++      TAX
        LDY # 0
        RTS
}

;; of_int: int -> smallint, n := i mod 256 (also used by of_char)
!ifdef caml_PRIM__caml_nonstd_smallint_of_int {
caml_nonstd_smallint_of_int
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
        STA ACCU + 1
        LDA # 1
        STA ACCU
        RTS
}

;; to_int: smallint -> int in 0..255 (also used by to_char): 2n + 1
!ifdef caml_PRIM__caml_nonstd_smallint_to_int {
caml_nonstd_smallint_to_int
        LDA ACCU + 1
        ASL                             ;C := bit 7 of n
        ORA # 1
        STA ACCU                        ;lo byte := 2n + 1 mod 256
        TYA                             ;A := 0 (Y = 0)
        ROL
        STA ACCU + 1                    ;hi byte := C
        RTS
}

;; to_signed: smallint -> int in -128..127
!ifdef caml_PRIM__caml_nonstd_smallint_to_signed {
caml_nonstd_smallint_to_signed
        LDA ACCU + 1
        ASL                             ;C := bit 7 of n
        ORA # 1
        STA ACCU
        TYA                             ;A := 0 (Y = 0)
        BCC +
        LDA # $FF                       ;n >= 128: sign extension
+       STA ACCU + 1
        RTS
}

;; msb: smallint -> bool, bit 7 (n >= 128)
!ifdef caml_PRIM__caml_nonstd_smallint_msb {
caml_nonstd_smallint_msb
        LDA ACCU + 1
        ASL                             ;C := bit 7 of n
        TYA                             ;A := 0 (Y = 0)
        ROL                             ;A := C
        ASL
        ORA # 1                         ;Val_false = 1, Val_true = 3
        STA ACCU
        STY ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_add {
caml_nonstd_smallint_add
        JSR caml_sm_ld2
        CLC
        ADC TMP
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_sub {
caml_nonstd_smallint_sub
        JSR caml_sm_ld2
        SEC
        SBC TMP
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_succ {
caml_nonstd_smallint_succ
        INC ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_pred {
caml_nonstd_smallint_pred
        DEC ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_neg {
caml_nonstd_smallint_neg
        TYA                             ;A := 0 (Y = 0)
        SEC
        SBC ACCU + 1
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_mul {
;; caml_nonstd_smallint_mul: product mod 256, by shift and add
caml_nonstd_smallint_mul
        JSR caml_sm_ld2
        STA TMP + 1                     ;TMP+1 := multiplicand, TMP := multiplier
        TYA                             ;A := 0 (Y = 0)
-       LSR TMP
        BCC +
        CLC
        ADC TMP + 1
+       ASL TMP + 1
        LDX TMP
        BNE -
        STA ACCU + 1
        RTS
}

;; caml_sm_div: unsigned division n(ACCU) / n(SP[0]): A := remainder,
;; TMP + 1 := quotient. Raises Division_by_zero.
!ifdef caml_AUX__caml_sm_div {
caml_sm_div
        JSR caml_sm_ld2
        STA TMP + 1                     ;TMP+1 := dividend, TMP := divisor
        LDA TMP
        BNE +
        +caml_raise Division_by_zero
+       LDX # 8
        TYA                             ;A := 0 (Y = 0): remainder
-       ASL TMP + 1                     ;shift the next dividend bit into it
        ROL
        BCS +                           ;(9th bit set: surely >= divisor)
        CMP TMP
        BCC ++
+       SBC TMP
        INC TMP + 1                     ;quotient bit := 1
++      DEX
        BNE -
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_div {
caml_nonstd_smallint_div
        JSR caml_sm_div
        LDA TMP + 1
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_rem {
caml_nonstd_smallint_rem
        JSR caml_sm_div
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_and {
caml_nonstd_smallint_and
        JSR caml_sm_ld2
        AND TMP
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_or {
caml_nonstd_smallint_or
        JSR caml_sm_ld2
        ORA TMP
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_xor {
caml_nonstd_smallint_xor
        JSR caml_sm_ld2
        EOR TMP
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_not {
;; caml_nonstd_smallint_not: 255 - n
caml_nonstd_smallint_not
        LDA ACCU + 1
        EOR # $FF
        STA ACCU + 1
        RTS
}

;; The shifts: the count is Int_val(SP[0]); if it is >= 8 (or negative) the
;; result is 0 (for the arithmetic shift: 0 or 255, the sign of the operand).
!ifdef caml_PRIM__caml_nonstd_smallint_shl {
caml_nonstd_smallint_shl
        JSR caml_sm_cnt
        LDA ACCU + 1
        INX
-       DEX
        BEQ +
        ASL
        BNE -
+       STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_shr {
caml_nonstd_smallint_shr
        JSR caml_sm_cnt
        LDA ACCU + 1
        INX
-       DEX
        BEQ +
        LSR
        BNE -
+       STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_asr {
caml_nonstd_smallint_asr
        JSR caml_sm_cnt
        LDA ACCU + 1
        INX
-       DEX
        BEQ +
        CMP # $80                       ;C := bit 7 (sign)
        ROR
        BNE -
+       STA ACCU + 1
        RTS
}

;; The comparisons, as unsigned numbers, return a bool: Val_false = 1,
;; Val_true = 3 ([$01][0] and [$03][0]); the trick !by $2C (BIT abs) skips
;; the LDA # 3 that follows.
!ifdef caml_PRIM__caml_nonstd_smallint_eq {
caml_nonstd_smallint_eq
        JSR caml_sm_cmp
        BEQ @t
        LDA # 1
        !by $2C
@t      LDA # 3
        STA ACCU
        STY ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_ne {
caml_nonstd_smallint_ne
        JSR caml_sm_cmp
        BNE @t
        LDA # 1
        !by $2C
@t      LDA # 3
        STA ACCU
        STY ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_lt {
caml_nonstd_smallint_lt
        JSR caml_sm_cmp
        BCC @t
        LDA # 1
        !by $2C
@t      LDA # 3
        STA ACCU
        STY ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_le {
caml_nonstd_smallint_le
        JSR caml_sm_cmp
        BCC @t
        BEQ @t
        LDA # 1
        !by $2C
@t      LDA # 3
        STA ACCU
        STY ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_gt {
caml_nonstd_smallint_gt
        JSR caml_sm_cmp
        BEQ @f
        BCS @t
@f      LDA # 1
        !by $2C
@t      LDA # 3
        STA ACCU
        STY ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_ge {
caml_nonstd_smallint_ge
        JSR caml_sm_cmp
        BCS @t
        LDA # 1
        !by $2C
@t      LDA # 3
        STA ACCU
        STY ACCU + 1
        RTS
}

;; compare: the result is the int -1, 0 or 1
!ifdef caml_PRIM__caml_nonstd_smallint_compare {
caml_nonstd_smallint_compare
        JSR caml_sm_cmp
        BEQ @eq
        BCC @lt
        LDA # 3                         ;a > b: 1
        !by $2C
@eq     LDA # 1                         ;a = b: 0
        STA ACCU
        STY ACCU + 1
        RTS
@lt     LDA # $FF                       ;a < b: -1
        STA ACCU
        STA ACCU + 1
        RTS
}

;; compare_signed: the two operands as numbers in -128..127
!ifdef caml_PRIM__caml_nonstd_smallint_compare_signed {
caml_nonstd_smallint_compare_signed
        JSR caml_sm_ld2
        EOR # $80                       ;flip bit 7: the order is the unsigned one
        STA TMP + 1
        LDA TMP
        EOR # $80
        CMP TMP + 1                     ;compare b with a
        BEQ @eq
        BCC @gt                         ;b < a
        LDA # $FF                       ;a < b: -1
        STA ACCU
        STA ACCU + 1
        RTS
@gt     LDA # 3                         ;a > b: 1
        !by $2C
@eq     LDA # 1                         ;a = b: 0
        STA ACCU
        STY ACCU + 1
        RTS
}

;; Smallint.Vec: vectors of smallints, with the same representation of the bytes
;; (one byte per element). Both raise Invalid_argument "index out of bounds".
;; vec_get: ACCU = vec, SP[0] = index; return the smallint
!ifdef caml_PRIM__caml_nonstd_smallint_vec_get {
caml_nonstd_smallint_vec_get
        JSR caml_string_index_y         ;Y := index (the string is ACCU + Y)
        LDA (ACCU),Y
        STA ACCU + 1
        LDA # 1
        STA ACCU                        ;ACCU := [$01][n]
        LDY # 0
        RTS
}

;; vec_set: ACCU = vec, SP[0] = index, SP[1] = smallint; return ()
!ifdef caml_PRIM__caml_nonstd_smallint_vec_set {
caml_nonstd_smallint_vec_set
@N      = TMP + 2                       ;(TMP, TMP + 1: used by caml_string_index_y)
        LDY # 3
        LDA (SP),Y                      ;n := hi byte of the smallint
        STA @N
        JSR caml_string_index_y
        LDA @N
        STA (ACCU),Y
        LDY # <Val_unit
        STY ACCU
        DEY
        STY ACCU + 1                    ;return ()
        RTS
}

} ;!zone caml_SMALLINT
