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
;; A smallint is a char: the integer n, 0 <= n <= 255, is the Caml value
;; 2n + 1 (a 9-bit number, lo byte in ACCU, bit 0 of the hi byte in ACCU + 1).
;; The arithmetic is modulo 256. The operands are first converted to the plain
;; 8-bit values n (by LSR/ROR), the result is converted back by caml_sm_ret;
;; the bitwise operations work directly on the Caml values.
;; Primitives: 1st argument in ACCU, 2nd one in SP[0] (popped by CCALL).

!zone caml_SMALLINT {

;; caml_sm_ret: A = n (the result); ACCU := Val_int(n)   {Y = 0}
!ifdef caml_AUX__caml_sm_ret {
caml_sm_ret
  !if caml_BE = 0 {
        ASL                             ;C := bit 7 of n
        ORA # 1                         ;lo byte := 2n + 1 mod 256
        STA ACCU
        TYA                             ;A := 0 (Y = 0)
        ROL                             ;hi byte := C
        STA ACCU + 1
        RTS
  } else {
        STA ACCU + 1                    ;[1][n]
        LDA # 1
        STA ACCU
        RTS
  }
}

;; caml_sm_ld2: A := n of ACCU, TMP := n of SP[0]   {Y = 0 at entry and at exit}
!ifdef caml_AUX__caml_sm_ld2 {
caml_sm_ld2
  !if caml_BE = 0 {
        LDY # 1
        LDA (SP),Y
        LSR                             ;C := bit 0 of the hi byte
        DEY
        LDA (SP),Y
        ROR                             ;A := n
        STA TMP
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
        RTS
  } else {
        LDY # 1
        LDA (SP),Y
        STA TMP                         ;TMP := n
        DEY
        LDA ACCU + 1                    ;A := n
        RTS
  }
}

;; caml_sm_cnt: X := min(8, Int_val(SP[0])), the count of a shift (8 if < 0)
!ifdef caml_AUX__caml_sm_cnt {
caml_sm_cnt
  !if caml_BE = 0 {
        LDY # 1
        LDA (SP),Y
        BNE +                           ;hi byte <> 0: the count is not in 0..127
        DEY
        LDA (SP),Y
        LSR
        CMP # 8
        BCC ++
  } else {
        LDA (SP),Y                      ;(Y = 0)
        CMP # 1
        BNE +                           ;1st byte <> 1: not in 0..255
        INY
        LDA (SP),Y
        CMP # 8
        BCC ++
  }
+       LDA # 8
++      TAX
        LDY # 0
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_of_int {
;; caml_nonstd_smallint_of_int: int -> smallint: n := i mod 256
caml_nonstd_smallint_of_int
  !if caml_BE = 0 {
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
        JMP caml_sm_ret
  } else {
        LDA ACCU + 1                    ;n := the 2nd byte
        JMP caml_sm_ret
  }
}

!ifdef caml_PRIM__caml_nonstd_smallint_to_signed {
;; caml_nonstd_smallint_to_signed: smallint -> int in -128..127
caml_nonstd_smallint_to_signed
  !if caml_BE = 0 {
        LDA ACCU + 1                    ;(Val_int(n) - 512 if n >= 128)
        BEQ +
        LDA # $FF
        STA ACCU + 1
+       RTS
  } else {
        LDA ACCU + 1                    ;n >= 128: 1st byte := $FF
        BPL +
        LDA # $FF
        STA ACCU
+       RTS
  }
}

!ifdef caml_PRIM__caml_nonstd_smallint_msb {
;; caml_nonstd_smallint_msb: smallint -> bool: bit 7 (n >= 128)
caml_nonstd_smallint_msb
  !if caml_BE = 0 {
        LDA ACCU + 1
        ASL
        ORA # 1
        STA ACCU
        STY ACCU + 1
        RTS
  } else {
        LDA ACCU + 1
        CMP # $80                       ;C := bit 7
        TYA                             ;A := 0 (Y = 0)
        ROL
        STA ACCU + 1                    ;[1][bit 7]
        RTS
  }
}

!ifdef caml_PRIM__caml_nonstd_smallint_add {
caml_nonstd_smallint_add
        JSR caml_sm_ld2
        CLC
        ADC TMP
        JMP caml_sm_ret
}

!ifdef caml_PRIM__caml_nonstd_smallint_sub {
caml_nonstd_smallint_sub
        JSR caml_sm_ld2
        SEC
        SBC TMP
        JMP caml_sm_ret
}

!ifdef caml_PRIM__caml_nonstd_smallint_succ {
caml_nonstd_smallint_succ
  !if caml_BE = 0 {
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
        SEC                             ;+1
        ADC # 0
        JMP caml_sm_ret
  } else {
        INC ACCU + 1
        RTS
  }
}

!ifdef caml_PRIM__caml_nonstd_smallint_pred {
caml_nonstd_smallint_pred
  !if caml_BE = 0 {
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
        SEC
        SBC # 1
        JMP caml_sm_ret
  } else {
        DEC ACCU + 1
        RTS
  }
}

!ifdef caml_PRIM__caml_nonstd_smallint_neg {
caml_nonstd_smallint_neg
  !if caml_BE = 0 {
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
        EOR # $FF
        SEC                             ;+1
        ADC # 0
        JMP caml_sm_ret
  } else {
        TYA                             ;A := 0 (Y = 0)
        SEC
        SBC ACCU + 1
        STA ACCU + 1
        RTS
  }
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
        JMP caml_sm_ret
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
        JMP caml_sm_ret
}

!ifdef caml_PRIM__caml_nonstd_smallint_rem {
caml_nonstd_smallint_rem
        JSR caml_sm_div
        JMP caml_sm_ret
}

!ifdef caml_PRIM__caml_nonstd_smallint_and {
caml_nonstd_smallint_and
        LDA ACCU
        AND (SP),Y
        STA ACCU
        INY
        LDA ACCU + 1
        AND (SP),Y
        STA ACCU + 1
        DEY
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_or {
caml_nonstd_smallint_or
        LDA ACCU
        ORA (SP),Y
        STA ACCU
        INY
        LDA ACCU + 1
        ORA (SP),Y
        STA ACCU + 1
        DEY
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_xor {
caml_nonstd_smallint_xor
        LDA ACCU
        EOR (SP),Y
        ORA # 1                         ;bit 0 is always 1
        STA ACCU
        INY
        LDA ACCU + 1
        EOR (SP),Y
        STA ACCU + 1
        DEY
        RTS
}

!ifdef caml_PRIM__caml_nonstd_smallint_not {
;; caml_nonstd_smallint_not: Val_int(255 - n) = 512 - Val_int(n)
caml_nonstd_smallint_not
  !if caml_BE = 0 {
        SEC
        TYA                             ;A := 0 (Y = 0)
        SBC ACCU
        STA ACCU
        LDA ACCU + 1
        EOR # 1
        STA ACCU + 1
        RTS
  } else {
        LDA ACCU + 1
        EOR # $FF
        STA ACCU + 1
        RTS
  }
}

;; The shifts: the count is Int_val(SP[0]); if it is >= 8 (or negative) the
;; result is 0 (for the arithmetic shift: 0 or 255, the sign of the operand).
!ifdef caml_PRIM__caml_nonstd_smallint_shl {
caml_nonstd_smallint_shl
  !if caml_BE = 0 {
        JSR caml_sm_cnt
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
  } else {
        JSR caml_sm_cnt
        LDA ACCU + 1
  }
        INX
-       DEX
        BEQ +
        ASL
        BNE -
+       JMP caml_sm_ret
}

!ifdef caml_PRIM__caml_nonstd_smallint_shr {
caml_nonstd_smallint_shr
  !if caml_BE = 0 {
        JSR caml_sm_cnt
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
  } else {
        JSR caml_sm_cnt
        LDA ACCU + 1
  }
        INX
-       DEX
        BEQ +
        LSR
        BNE -
+       JMP caml_sm_ret
}

!ifdef caml_PRIM__caml_nonstd_smallint_asr {
caml_nonstd_smallint_asr
  !if caml_BE = 0 {
        JSR caml_sm_cnt
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
  } else {
        JSR caml_sm_cnt
        LDA ACCU + 1
  }
        INX
-       DEX
        BEQ +
        CMP # $80                       ;C := bit 7 (sign)
        ROR
        BNE -
+       JMP caml_sm_ret
}

!ifdef caml_PRIM__caml_nonstd_smallint_compare_signed {
;; caml_nonstd_smallint_compare_signed: the two operands as numbers in -128..127
caml_nonstd_smallint_compare_signed
        JSR caml_sm_ld2                 ;(result: int < 0, = 0, > 0)
        EOR # $80
        STA TMP + 1
        LDA TMP
        EOR # $80
        CMP TMP + 1                     ;compare b' with a' (a' = a EOR $80)
        BEQ @eq
        BCC @gt                         ;b' < a': a > b
  !if caml_BE = 0 {
        LDA # $FF                       ;a < b: -1
        STA ACCU
        STA ACCU + 1
        RTS
@gt     LDA # 3                         ;a > b: 1
        !by $2C                         ;BIT abs: skips the next LDA
@eq     LDA # 1                         ;a = b: 0
        STA ACCU
        STY ACCU + 1
        RTS
  } else {
        LDA # $FF                       ;a < b: -1
        STA ACCU
        STA ACCU + 1
        RTS
@gt     LDA # 1                         ;a > b: 1
        !by $2C                         ;BIT abs: skips the next LDA
@eq     LDA # 0                         ;a = b: 0
        STA ACCU + 1
        LDA # 1
        STA ACCU
        RTS
  }
}

} ;!zone caml_SMALLINT
