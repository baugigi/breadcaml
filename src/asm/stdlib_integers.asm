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
;;                                  INTEGERS
;; -----------------------------------------------------------------------------

;; - Each primitive is a stub that loads parameters and jumps to a shared core.
;; - The NB parameter (4 or 8) is passed in X. The core stores it within the
;;   operand of an LDX # inside caml_i_alloc.
;; - For add, sub, and, or, and xor operations, the core patches their opcode
;;   and sets the C flag using CMP #$80, which results in C=1 only for SBC.
;; - caml_i_alloc allocates the block and writes the custom pointer to
;;   Field(0).
;; - A 27-byte scratch area (.MZ) is used, it starts from TMP + 6 to keep
;;   caml_compare's SAVE_SP and COMPARE intact.

!zone caml_INTEGERS {

.MZ = TMP + 6                           ;27 bytes of scratch area 
.ORA_OPC = $11                          ;opcode for ORA (zp),Y
.AND_OPC = $31                          ;opcode for AND (zp),Y
.EOR_OPC = $51                          ;opcode for EOR (zp),Y
.ADC_OPC = $71                          ;opcode for ADC (zp),Y
.SBC_OPC = $F1                          ;opcode for SBC (zp),Y -- negative
.L_SHIFT = $00                          ;flag: logical shift
.A_SHIFT = $80                          ;flag: arithmetic shift

!macro caml_i_stub .a, .nb, .core {
        LDA # .a
        LDX # .nb
        BNE .core                       ;BNE=JMP
}
!macro caml_i_stub .nb, .core {
        LDX # .nb
        BNE .core                       ;BNE=JMP
}

        ;; -----------------------------------------
        ;; allocation / common prologue and epilogue
        ;; -----------------------------------------

!ifdef caml_AUX__caml_i_custom {
        ;; The table caml_i_custom is in nooverlap.asm; these comments
        ;; only tell mkdepends which routines it refers to:
        ;; fallthrough caml_int32_compare
        ;; fallthrough caml_int32_hash
        ;; fallthrough caml_int64_compare
        ;; fallthrough caml_int64_hash
}

!ifdef caml_AUX__caml_i_alloc {
caml_i_alloc                          ;{X = NB}
        STX caml_i_alloc__nb          ;SMC: NB = operand of the LDX # below
        TXA
        LSR
        TAX
        INX                             ;X := size in words = NB / 2 + 1
        LDA # Custom_tag
        JSR caml_alloc                  ;BLK := new block, Y = 0
        LDA caml_i_alloc__nb
        CLC
        ADC # < (caml_i_custom - 4)
        STA (BLK),Y                     ;Field(0) := caml_int32/64_custom
        LDA # > (caml_i_custom - 4)
        ADC # 0
        INY
        STA (BLK),Y
        DEY
caml_i_alloc__nb = * + 1
        LDX # 0                         ;SMC: X := NB
        RTS                             ;{X = NB, Y = 0}
}

!ifdef caml_AUX__caml_i_ret {
caml_i_ret
        LDY # 0
        JMP caml_load_newblk   
}

        ;; --------------------------
        ;;   add, sub, and, or, xor
        ;; --------------------------

!ifdef caml_PRIM__caml_int32_add {
caml_int32_add
        +caml_i_stub .ADC_OPC, 4, caml_i_alu
}
!ifdef caml_PRIM__caml_int32_sub {
caml_int32_sub
        +caml_i_stub .SBC_OPC, 4, caml_i_alu
}
!ifdef caml_PRIM__caml_int32_and {
caml_int32_and
        +caml_i_stub .AND_OPC, 4, caml_i_alu
}
!ifdef caml_PRIM__caml_int32_or  {
caml_int32_or 
        +caml_i_stub .ORA_OPC, 4, caml_i_alu
}
!ifdef caml_PRIM__caml_int32_xor {
caml_int32_xor
        +caml_i_stub .EOR_OPC, 4, caml_i_alu
}
!ifdef caml_PRIM__caml_int64_add {
caml_int64_add
        +caml_i_stub .ADC_OPC, 8, caml_i_alu
}
!ifdef caml_PRIM__caml_int64_sub {
caml_int64_sub
        +caml_i_stub .SBC_OPC, 8, caml_i_alu
}
!ifdef caml_PRIM__caml_int64_and {
caml_int64_and
        +caml_i_stub .AND_OPC, 8, caml_i_alu
}
!ifdef caml_PRIM__caml_int64_or  {
caml_int64_or 
        +caml_i_stub .ORA_OPC, 8, caml_i_alu
}
!ifdef caml_PRIM__caml_int64_xor {
caml_int64_xor
        +caml_i_stub .EOR_OPC, 8, caml_i_alu
}

!ifdef caml_AUX__caml_i_bin {
caml_i_bin                            ;{X = NB}
        JSR caml_i_alloc
        LDA (SP),Y
        STA TMP                         ;TMP := ptr to the 2nd operand
        INY
        LDA (SP),Y
        STA TMP + 1
        DEY
        RTS                             ;{X = NB, Y = 0}
}

!ifdef caml_AUX__caml_i_alu {
caml_i_alu                            ;{A = opcode of "op (TMP),Y", X = NB}
        STA @opc                        ;SMC: patch the opcode
        JSR caml_i_bin
        LDY # 2
        LDA @opc
        CMP # $80                       ;C=1 only for SBC ($F1); ADC needs 0
-       LDA (ACCU),Y
@opc    ADC (TMP),Y                     ;SMC: ADC, SBC, AND, ORA, or EOR.
        STA (BLK),Y
        INY
        DEX
        BNE -
        JMP caml_i_ret
}

        ;; -------
        ;;   neg
        ;; -------

!ifdef caml_PRIM__caml_int32_neg {
caml_int32_neg
        +caml_i_stub 4, caml_i_neg
}
!ifdef caml_PRIM__caml_int64_neg {
caml_int64_neg
        +caml_i_stub 8, caml_i_neg
}

!ifdef caml_AUX__caml_i_neg {
caml_i_neg
        JSR caml_i_alloc
        LDY # 2
        SEC
-       LDA # 0
        SBC (ACCU),Y
        STA (BLK),Y
        INY
        DEX
        BNE -
        JMP caml_i_ret
}

        ;; -----------------------------------
        ;; shifts -- count is taken modulo 64,
        ;; n >= NB * 8 is unspecified in OCaml
        ;; -----------------------------------

!ifdef caml_PRIM__caml_int32_shift_left {
caml_int32_shift_left
        +caml_i_stub 4, caml_i_shl
}
!ifdef caml_PRIM__caml_int32_shift_right {
caml_int32_shift_right
        +caml_i_stub .A_SHIFT, 4, caml_i_shr
}
!ifdef caml_PRIM__caml_int32_shift_right_unsigned {
caml_int32_shift_right_unsigned
        +caml_i_stub .L_SHIFT, 4, caml_i_shr
}
!ifdef caml_PRIM__caml_int64_shift_left {
caml_int64_shift_left
        +caml_i_stub 8, caml_i_shl
}
!ifdef caml_PRIM__caml_int64_shift_right_unsigned {
caml_int64_shift_right_unsigned
        +caml_i_stub .L_SHIFT, 8, caml_i_shr
}
!ifdef caml_PRIM__caml_int64_shift_right {
caml_int64_shift_right
        +caml_i_stub .A_SHIFT, 8, caml_i_shr
}

!ifdef caml_AUX__caml_i_shp {
caml_i_shp                            ;{X = NB}
        JSR caml_i_alloc
        LDY # 2
-       LDA (ACCU),Y
        STA (BLK),Y
        INY
        DEX
        BNE -
        LDY # 0
        LDA (SP),Y                      ;low byte of Val_int(count)
        LSR
        AND # %00111111
        RTS                             ;{BLK = copy of ACCU; A = count}
}

!ifdef caml_AUX__caml_i_shl {
caml_i_shl
        JSR caml_i_shp
        BEQ @done
        STA TMP
-       LDY # 2
        LDX caml_i_alloc__nb
        CLC
@l      LDA (BLK),Y
        ROL
        STA (BLK),Y
        INY
        DEX
        BNE @l
        DEC TMP
        BNE -
@done   JMP caml_i_ret
}

!ifdef caml_AUX__caml_i_shr {
caml_i_shr                            ;{A=$80 arithmetic|0 logical, X = NB}
        STA TMP + 1
        JSR caml_i_shp
        BEQ @done
        STA TMP
-       LDY caml_i_alloc__nb
        INY                             ;Y := index of the top byte
        LDX caml_i_alloc__nb
        LDA (BLK),Y
        AND TMP + 1
        CMP # $80                       ;C = sign (arithmetic) or 0 (logical)
@l      LDA (BLK),Y
        ROR
        STA (BLK),Y
        DEY
        DEX
        BNE @l
        DEC TMP
        BNE -
@done   JMP caml_i_ret
}

        ;; --------------------------------------------
        ;; multiplication (low NB bytes of the product)
        ;; --------------------------------------------

!ifdef caml_PRIM__caml_int32_mul {
caml_int32_mul
        +caml_i_stub 4, caml_i_mul
}
!ifdef caml_PRIM__caml_int64_mul {
caml_int64_mul
        +caml_i_stub 8, caml_i_mul
}

!ifdef caml_AUX__caml_i_mul {
caml_i_mul
@P      = .MZ                           ;8 by: partial product
@N      = .MZ + 8                       ;8 by: 2nd operand
@B      = .MZ + 16                      ;multiplier byte, then result byte
@CNT    = .MZ + 17
@J      = .MZ + 18                      ;index (2...) of current multiplier byte
@W      = .MZ + 19                      ;P/N signific. by. in this pass (NB...1)
        JSR caml_i_bin
        STX @W
        LDY # 2
-       LDA (TMP),Y
        STA @N - 2,Y
        INY
        DEX
        BNE -
        LDX @W
        LDA # 0
-       DEX
        STA @P,X
        BNE -
        LDA # 2
        STA @J
@pass   LDY @J
        LDA (ACCU),Y
        LSR                             ;bit 0 -> C
        STA @B
        LDA # 8
        STA @CNT
@step   BCC @shift
        LDX # 0                         ;P += N (W bytes)
        LDY @W
        CLC
-       LDA @P,X
        ADC @N,X
        STA @P,X
        INX
        DEY
        BNE -
@shift  LDX @W                          ;(P:B) >>= 1, carry in from ADC
        DEX
-       ROR @P,X
        DEX
        BPL -
        ROR @B
        DEC @CNT
        BNE @step
        LDY @J
        LDA @B
        STA (BLK),Y
        INC @J
        DEC @W
        BNE @pass
        JMP caml_i_ret
}

        ;; -----------------------------------------
        ;; div / mod (truncated towards zero, exact)
        ;; -----------------------------------------

!ifdef caml_PRIM__caml_int32_div {
caml_int32_div
        +caml_i_stub 0, 4, caml_i_div
}
!ifdef caml_PRIM__caml_int32_mod {
caml_int32_mod
        +caml_i_stub 8, 4, caml_i_div
}
!ifdef caml_PRIM__caml_int64_div {
caml_int64_div
        +caml_i_stub 0, 8, caml_i_div
}
!ifdef caml_PRIM__caml_int64_mod {
caml_int64_mod
        +caml_i_stub 8, 8, caml_i_div
}

!ifdef caml_AUX__caml_i_div {
caml_i_div                            ;{A=result idx: 0 quot.|8 rem., X = NB}
@D      = .MZ                           ;dividend, then quotient (8 by)
@R      = .MZ + 8                       ;remainder (8 by)
@S      = .MZ + 16                      ;divisor (8 by)
@BASE   = .MZ + 24
@SGN    = .MZ + 25
@CNT    = .MZ + 26
        STA @BASE
        JSR caml_i_bin
        STY @SGN                        ;OR of the divisor bytes
        LDY # 2
-       LDA (ACCU),Y
        STA @D - 2,Y
        LDA (TMP),Y
        STA @S - 2,Y
        ORA @SGN
        STA @SGN
        INY
        DEX
        BNE -
        LDA @SGN
        BNE +
        +caml_raise Division_by_zero
+       LDX caml_i_alloc__nb
        LDA @D - 1,X
        STA @SGN                        ;bit 7 := sign of the dividend
        LDA @BASE
        BNE +                           ;rem.: sign of the dividend
        LDA @SGN
        EOR @S - 1,X                    ;quot.: dividend sign EOR divisor sign
        STA @SGN
+       LDA @D - 1,X
        BPL +
        LDX # 0
        JSR @neg                        ;D := |D|
        LDX caml_i_alloc__nb
+       LDA @S - 1,X
        BPL +
        LDX # 16
        JSR @neg                        ;S := |S|
+       LDA # 0                         ;R := 0
        LDY # 7
-       STA @R,Y
        DEY
        BPL -
        LDA caml_i_alloc__nb
        ASL
        ASL
        ASL
        STA @CNT                        ;8 * NB steps
@bit    CLC                             ;(D:R) <<= 1
        LDX # 0
        JSR @rol
        LDX # 8
        JSR @rol
        SEC                             ;BLK := R - S (scratch)
        LDY # 2
        LDX caml_i_alloc__nb
-       LDA @R - 2,Y
        SBC @S - 2,Y
        STA (BLK),Y
        INY
        DEX
        BNE -
        BCC @next                       ;R < S
        LDY # 2                         ;R := R - S, quotient bit := 1
        LDX caml_i_alloc__nb
-       LDA (BLK),Y
        STA @R - 2,Y
        INY
        DEX
        BNE -
        INC @D
@next   DEC @CNT
        BNE @bit
        BIT @SGN
        BPL +
        LDX @BASE
        JSR @neg                        ;negate the selected result
+       LDA caml_i_alloc__nb
        CLC
        ADC # 2
        STA @CNT
        LDX @BASE
        LDY # 2
-       LDA @D,X
        STA (BLK),Y
        INX
        INY
        CPY @CNT
        BNE -
        JMP caml_i_ret
@neg    SEC                             ;negate NB bytes at @D + X
        LDY caml_i_alloc__nb
-       LDA # 0
        SBC @D,X
        STA @D,X
        INX
        DEY
        BNE -
        RTS
@rol    LDY caml_i_alloc__nb          ;ROL NB bytes at @D + X
-       ROL @D,X
        INX
        DEY
        BNE -
        RTS
}

        ;; -----------
        ;; conversions
        ;; -----------

!ifdef caml_PRIM__caml_int32_of_int {
caml_int32_of_int
        +caml_i_stub 4, caml_i_of_int
}
!ifdef caml_PRIM__caml_int32_to_int {
caml_int32_to_int = caml_i_to_int
}
!ifdef caml_PRIM__caml_int32_bswap {
caml_int32_bswap
        +caml_i_stub 4, caml_i_bswap
}
!ifdef caml_PRIM__caml_int64_of_int {
caml_int64_of_int
        +caml_i_stub 8, caml_i_of_int
}
!ifdef caml_PRIM__caml_int64_of_int32 {
caml_int64_of_int32
        +caml_i_stub 8, caml_i_conv
}
!ifdef caml_PRIM__caml_int64_to_int32 {
caml_int64_to_int32
        +caml_i_stub 4, caml_i_conv
}
!ifdef caml_PRIM__caml_int64_to_int {
caml_int64_to_int = caml_i_to_int
}
!ifdef caml_PRIM__caml_int64_bswap {
caml_int64_bswap
        +caml_i_stub 8, caml_i_bswap
}

!ifdef caml_AUX__caml_i_of_int {
caml_i_of_int                         ;ACCU = Val_int(n), 15-bit signed
        JSR caml_i_alloc
        LDA ACCU + 1
        CMP # $80                       ;C := sign
        ROR                             ;arithmetic shift of Val_int
        STA TMP
        LDA ACCU
        ROR
        LDY # 2
        STA (BLK),Y
        INY
        LDA TMP
        STA (BLK),Y
        INY
        JMP caml_i_sext               ;fill the upper bytes with the sign
}

!ifdef caml_AUX__caml_i_sext {
caml_i_sext                           ;{Y=1st byte to fill}:
                                        ;BLK[Y...NB+1] := sign of BLK[Y-1]
        LDA caml_i_alloc__nb
        CLC
        ADC # 2
        STA TMP                         ;TMP := index past the last byte
        DEY
        LDA (BLK),Y
        INY
        ASL                             ;C := sign
        LDA # 0
        SBC # 0
        EOR # $FF                       ;A := $FF if negative, else 0
-       CPY TMP
        BEQ +
        STA (BLK),Y
        INY
        BNE -
+       JMP caml_i_ret
}

!ifdef caml_AUX__caml_i_conv {
caml_i_conv                           ;{X = NB of the result}
        JSR caml_i_alloc              ;copy the low 4 bytes, sign-extend
        LDY # 2
-       LDA (ACCU),Y
        STA (BLK),Y
        INY
        CPY # 6
        BNE -
        JMP caml_i_sext
}

!ifdef caml_AUX__caml_i_to_int {
caml_i_to_int                         ;only the low 15 bits matter
        LDY # 2
        LDA (ACCU),Y
        SEC
        ROL
        TAX
        INY
        LDA (ACCU),Y
        ROL
        STA ACCU + 1
        STX ACCU
        LDY # 0
        RTS
}

!ifdef caml_AUX__caml_i_bswap {
caml_i_bswap                          ;push NB bytes, pop them back
        JSR caml_i_alloc
        LDY # 2
-       LDA (ACCU),Y
        PHA
        INY
        DEX
        BNE -
        LDX caml_i_alloc__nb
        LDY # 2
-       PLA
        STA (BLK),Y
        INY
        DEX
        BNE -
        JMP caml_i_ret
}

;; float -> int, truncated towards zero, without C64_QINT because it's bugged.  
;; The 32-bit mantissa is copied MSB first at the top of a big-endian NB-byte
;; magnitude M, shifted right by 8*NB - e bits (e = exponent - 128), then
;; negated if needed.

!ifdef caml_PRIM__caml_int32_of_float {
caml_int32_of_float
        +caml_i_stub 4, caml_i_of_float
}
!ifdef caml_PRIM__caml_int64_of_float {
caml_int64_of_float
        +caml_i_stub 8, caml_i_of_float
}

!ifdef caml_AUX__caml_i_of_float {
caml_i_of_float
        JSR caml_i_alloc
        LDA ACCU
        STA caml_float_loadFAC__addr
        LDA ACCU + 1
        STA caml_float_loadFAC__addr + 1
        JSR caml_float_loadFAC
        LDA # 0                         ;M := 0 (.MZ[0...7])
        LDX # 7
-       STA .MZ,X
        DEX
        BPL -
        LDA C64_FAC                     ;biased exponent
        CMP # 129
        BCC @store                      ;|x| < 1, or x = 0
        SBC # 128                       ;C = 1: A := e
        STA TMP
        LDA caml_i_alloc__nb
        ASL
        ASL
        ASL                             ;8 * NB
        SEC
        SBC TMP                         ;A := s = 8*NB - e
        BCC @store                      ;out of range: unspecified, return 0
        STA TMP
        LDX # 3
-       LDA C64_FAC + 1,X
        STA .MZ,X                       ;mantissa, MSB first
        DEX
        BPL -
        LDA TMP
        BEQ @sign
@shr    CLC                             ;M >>= 1
        LDX # 0
        LDY caml_i_alloc__nb
-       ROR .MZ,X
        INX
        DEY
        BNE -
        DEC TMP
        BNE @shr
@sign   BIT C64_FAC + 5
        BPL @store
        LDX caml_i_alloc__nb          ;M := -M, from the last byte
        DEX
        SEC
-       LDA # 0
        SBC .MZ,X
        STA .MZ,X
        DEX
        BPL -
@store  LDX caml_i_alloc__nb          ;BLK := M, little endian
        DEX
        LDY # 2
-       LDA .MZ,X
        STA (BLK),Y
        INY
        DEX
        BPL -
        JMP caml_i_ret
}

        ;; ------------------
        ;;   int -> float
        ;; ------------------

;; The float is built directly in MFLPT format (exponent byte + 4 mantissa
;; bytes, no ROM call): the NB-byte magnitude M is negated if needed, the
;; leading zero bytes are skipped, then it is shifted left up to 7 bits to
;; normalize. The 32-bit mantissa is rounded to nearest (ties away from zero)
;; on the 33rd bit, so integers with more than 32 significant bits may lose
;; precision. -2^(8*NB-1) needs no special case: it is 2^(8*NB-1) as magnitude.

!ifdef caml_PRIM__caml_int32_to_float {
caml_int32_to_float
        +caml_i_stub 4, caml_i_to_float
}
!ifdef caml_PRIM__caml_int64_to_float {
caml_int64_to_float
        +caml_i_stub 8, caml_i_to_float
}

;; The core is right after the stubs that jump to it with a BNE (range: with
;; all the primitives assembled it was more than 500 bytes away).

!ifdef caml_AUX__caml_i_to_float {
caml_i_to_float                         ;{X = NB}
@M      = .MZ                           ;16 by: magnitude, MSB first, then 0
@NB     = .MZ + 16
@SGN    = .MZ + 17                      ;bit 7 = sign
@E      = .MZ + 18                      ;biased exponent
@W      = .MZ + 19                      ;5 by: exponent-aligned mantissa
        TXA
        PHA                             ;save NB across the allocation
        LDA # Double_tag
        LDX # Double_wosize
        LDY # 0
        JSR caml_alloc                  ;BLK := new float; ACCU is still valid
        PLA
        STA @NB
        LDX # 15
        TYA                             ;A := 0 (Y = 0)
-       STA @M,X                        ;M := 0
        DEX
        BPL -
        LDA @NB
        TAY
        INY                             ;.Y := offset of the MSB (NB + 1)
        LDX # 0
-       LDA (ACCU),Y                    ;copy M, MSB first
        STA @M,X
        INX
        DEY
        CPY # 2
        BCS -
        LDA @M
        AND # $80
        STA @SGN
        BPL @pos
        LDX @NB                         ;M := -M, from the last byte
        DEX
        SEC
-       LDA # 0
        SBC @M,X
        STA @M,X
        DEX
        BPL -
@pos    LDX # 0                         ;find the first non-zero byte
-       LDA @M,X
        BNE @nz
        INX
        CPX @NB
        BNE -
        LDY # 4                         ;M = 0: the float is 0 (all bytes 0)
        LDA # 0
-       STA (BLK),Y
        DEY
        BPL -
        BMI @done                       ;(always: .Y = $FF)
@nz     STX TMP                         ;k
        LDA @NB
        SEC
        SBC TMP
        ASL
        ASL
        ASL                             ;8 * (NB - k)
        CLC
        ADC # $80
        STA @E
        LDY # 0
-       LDA @M,X                        ;W := M[k...k+4]
        STA @W,Y
        INX
        INY
        CPY # 5
        BNE -
@norm   BIT @W                          ;shift left until bit 7 of W[0] is 1
        BMI @round
        ASL @W + 4
        ROL @W + 3
        ROL @W + 2
        ROL @W + 1
        ROL @W
        DEC @E
        BNE @norm                       ;(always, E >= 121)
@round  ASL @W + 4                      ;C := 33rd bit
        BCC @store
        INC @W + 3
        BNE @store
        INC @W + 2
        BNE @store
        INC @W + 1
        BNE @store
        INC @W
        BNE @store
        LDA # $80                       ;overflow: 1.000... * 2
        STA @W
        INC @E
@store  LDY # 0
        LDA @E
        STA (BLK),Y
        INY
        LDA @W
        AND # $7F
        ORA @SGN                        ;bit 7 of the mantissa byte = sign
        STA (BLK),Y
        INY
        LDA @W + 1
        STA (BLK),Y
        INY
        LDA @W + 2
        STA (BLK),Y
        INY
        LDA @W + 3
        STA (BLK),Y
@done   LDY # Float_flag
        LDA # 0
        STA (BLK),Y                     ;finite
        TAY
        JMP caml_load_newblk
}

        ;; --------------------------------------------------
        ;;  bits_of_float, float_of_bits (IEEE 754 images)
        ;; --------------------------------------------------
        ;; The BreadCaml float is the MFLPT of the BASIC ROM: exponent E (biased
        ;; 129: 1.f * 2^(E-129), E = 0 for 0.0), 31 bit fraction f with the sign
        ;; in bit 7 of the first fraction byte, and the flag byte (+inf, -inf,
        ;; nan). Int32 holds the single precision image (bias 127: Ei = E - 2,
        ;; 23 bit fraction), Int64 the double precision one (bias 1023: Ei =
        ;; E + 894, 52 bit fraction). float -> bits: to single the fraction is
        ;; rounded to nearest even, and exponents below the normal range give
        ;; +-0 (no denormals, as in the rest of the runtime); to double all
        ;; floats are exact. bits -> float: denormals and underflow give 0.0,
        ;; overflow gives +-infinity, the 52 bit fraction is rounded to nearest
        ;; even to 31 bits. The bytes of the integers are little endian from
        ;; offset 2 (offset 0 is the custom pointer).

!ifdef caml_PRIM__caml_int32_bits_of_float {
caml_int32_bits_of_float
        LDX # 4
        JMP caml_f_bits
}
!ifdef caml_PRIM__caml_int64_bits_of_float {
caml_int64_bits_of_float
        LDX # 8
        JMP caml_f_bits
}
!ifdef caml_PRIM__caml_int32_float_of_bits {
caml_int32_float_of_bits
        LDX # 4
        JMP caml_f_frombits
}
!ifdef caml_PRIM__caml_int64_float_of_bits {
caml_int64_float_of_bits
        LDX # 8
        JMP caml_f_frombits
}

!ifdef caml_AUX__caml_f_bits {
caml_f_bits                             ;{X = NB}: ACCU = float
@S      = .MZ                           ;sign in bit 7
@X      = .MZ + 1                       ;NB
@E      = .MZ + 2                       ;exponent of the float
@F      = .MZ + 3                       ;5 by: F0...F3 = the 31 bit fraction, MSB first, F4 = 0
@Q      = .MZ + 8
@B      = .MZ + 9                       ;8 by: the result, LSB first
        JSR caml_i_alloc                ;BLK := new block; ACCU is still valid
        STX @X                          ;(X = NB)
        LDA # 0
        LDX # 7
-       STA @B,X                        ;B := 0
        DEX
        BPL -
        STA @F + 4
        LDY # 1
        LDA (ACCU),Y
        AND # $80
        STA @S
        LDA (ACCU),Y
        AND # $7F
        STA @F
        INY
        LDA (ACCU),Y
        STA @F + 1
        INY
        LDA (ACCU),Y
        STA @F + 2
        INY
        LDA (ACCU),Y
        STA @F + 3
        INY
        LDA (ACCU),Y                    ;flag byte
        BEQ +
        JMP @special
+       LDY # 0
        LDA (ACCU),Y
        STA @E
        BNE +
        JMP @store                      ;0.0: all the bits are 0
+
        LDA @X
        CMP # 8
        BEQ @dbl
        ;; single: Ei = E - 2 (0 or less: +-0)
        LDA @E
        SEC
        SBC # 2
        BCC @sign
        BEQ @sign
        LSR                             ;A := Ei >> 1, C := bit 0 of Ei
        STA @B + 3
        LDA @F
        BCC +
        ORA # $80
+       STA @B + 2
        LDA @F + 1
        STA @B + 1
        LDA @F + 2
        STA @B
        LDA @F + 3                      ;the 8 bits that are lost: round to nearest even
        CMP # $80
        BCC @sign
        BNE @up
        LDA @B
        LSR
        BCC @sign                       ;a tie and the result is even
@up     INC @B                          ;(the carry goes on to the exponent)
        BNE @sign
        INC @B + 1
        BNE @sign
        INC @B + 2
        BNE @sign
        INC @B + 3
@sign   LDA @B + 3
        ORA @S
        STA @B + 3
        JMP @store
        ;; double: Ei = E + 894 = hi:lo with lo = E + $7E, hi = 3 + carry
@dbl    LDA @E
        CLC
        ADC # $7E
        TAX                             ;lo
        LDA # 3
        ADC # 0                         ;hi
        ASL
        ASL
        ASL
        ASL
        STA @Q
        TXA
        LSR
        LSR
        LSR
        LSR
        ORA @Q
        ORA @S
        STA @B + 7                      ;sign, Ei bits 10...4
        TXA
        ASL
        ASL
        ASL
        ASL
        STA @Q                          ;Ei bits 3...0
        LDA @F
        LSR
        LSR
        LSR
        ORA @Q
        STA @B + 6
        LDX # 0                         ;B5...B2 := the other 28 bits of the
        LDY # 5                         ; fraction, shifted by 21 bits
-       LDA @F,X
        AND # 7
        ASL
        ASL
        ASL
        ASL
        ASL
        STA @Q
        LDA @F + 1,X
        LSR
        LSR
        LSR
        ORA @Q
        STA @B,Y
        INX
        DEY
        CPY # 1
        BNE -
        JMP @store
        ;; +-infinity (A = Fl_pinf, Fl_ninf), nan (Fl_nan): fraction 0, top bit
@special
        LDX # 0
        CMP # Fl_ninf
        BNE +
        LDX # $80
+       STX @S
        LDY # 0
        CMP # Fl_nan
        BNE +
        LDY # $40
        LDA # 0
        STA @S
+       STY @Q
        LDA @X
        CMP # 8
        BEQ +
        LDA # $7F
        ORA @S
        STA @B + 3
        LDA # $80
        ORA @Q
        STA @B + 2
        BNE @store                      ;(always)
+       LDA # $7F
        ORA @S
        STA @B + 7
        LDA @Q
        LSR
        LSR
        LSR
        ORA # $F0
        STA @B + 6
@store  LDX # 0
        LDY # 2
-       LDA @B,X
        STA (BLK),Y
        INX
        INY
        CPX @X
        BNE -
        JMP caml_i_ret
}

!ifdef caml_AUX__caml_f_frombits {
caml_f_frombits                         ;{X = NB}: ACCU = Int32/Int64
@X      = .MZ
@S      = .MZ + 1                       ;sign in bit 7
@E      = .MZ + 2
@H      = .MZ + 3
@Q      = .MZ + 4
@R      = .MZ + 5                       ;5 by: E, sign + F0, F1, F2, F3
@B      = .MZ + 10                      ;8 by: the integer, LSB first
        TXA
        PHA                             ;save NB across the allocation
        LDA # Double_tag
        LDX # Double_wosize
        JSR caml_alloc                  ;BLK := new float (Y = 0); ACCU is still valid
        PLA
        STA @X
        LDY # 2
        LDX # 0
-       LDA (ACCU),Y
        STA @B,X
        INY
        INX
        CPX @X
        BNE -
        LDA @X
        CMP # 8
        BEQ @dbl
        ;; single: Ei = (B3 & $7F) * 2 + B2 / 128
        LDA @B + 3
        AND # $80
        STA @S
        LDA @B + 2
        ASL                             ;C := the lowest bit of Ei
        LDA @B + 3
        ROL                             ;A := Ei
        BNE +
        JMP @zero                       ;0 and denormals
+       CMP # $FE
        BCC @sfin
        BNE +
        JMP @inf                        ;254: E would be 256
+       LDA @B + 2                      ;255: infinity or nan
        AND # $7F
        ORA @B + 1
        ORA @B
        BEQ +
        JMP @nan
+       JMP @inf
@sfin   CLC
        ADC # 2
        STA @R
        LDA @B + 2
        AND # $7F
        ORA @S
        STA @R + 1
        LDA @B + 1
        STA @R + 2
        LDA @B
        STA @R + 3
        LDA # 0
        STA @R + 4
        JMP @fin
        ;; double: Ei = hi:lo, 11 bits; E = Ei - $37E
@dbl    LDA @B + 7
        AND # $80
        STA @S
        LDA @B + 7
        AND # $7F
        LSR
        LSR
        LSR
        LSR
        STA @H
        LDA @B + 7
        ASL
        ASL
        ASL
        ASL
        STA @Q
        LDA @B + 6
        LSR
        LSR
        LSR
        LSR
        ORA @Q
        STA @E                          ;lo
        LDA @B + 6
        AND # $0F
        STA @B + 6                      ;B6..B0 := the 52 bit fraction
        LDA @H
        CMP # 7
        BNE @dok
        LDA @E
        CMP # $FF
        BNE @dok                        ;Ei = $7FF: infinity or nan
        LDA @B + 6
        ORA @B + 5
        ORA @B + 4
        ORA @B + 3
        ORA @B + 2
        ORA @B + 1
        ORA @B
        BEQ +
        JMP @nan
+       JMP @inf
@dok    LDA @E
        SEC
        SBC # $7E
        STA @E
        LDA @H
        SBC # 3
        BCS +
        JMP @zero                       ;Ei < $37E: underflow
+       BEQ +
        JMP @inf                        ;E > 255: overflow
+       LDA @E
        BNE +
        JMP @zero
+
        LDX # 0                         ;F0...F3 (in R1...R4) := the top 31 bits of the fraction
        LDY # 6
-       LDA @B,Y
        AND # $1F
        ASL
        ASL
        ASL
        STA @Q
        LDA @B - 1,Y
        LSR
        LSR
        LSR
        LSR
        LSR
        ORA @Q
        STA @R + 1,X
        DEY
        INX
        CPX # 4
        BNE -
        LDA @B + 2                      ;round to nearest even on the 32nd bit
        AND # $10
        BEQ @nr
        LDA @B + 2
        AND # $0F
        ORA @B + 1
        ORA @B
        BNE @ru                         ;not a tie
        LDA @R + 4
        LSR
        BCC @nr                         ;a tie and the result is even
@ru     INC @R + 4
        BNE @nr
        INC @R + 3
        BNE @nr
        INC @R + 2
        BNE @nr
        INC @R + 1
        BPL @nr
        LDA # 0                         ;carry out of the fraction: 1.0 * 2^(E+1)
        STA @R + 1
        INC @E
        BEQ @inf                        ;E = 256
@nr     LDA @E
        STA @R
        LDA @R + 1
        ORA @S
        STA @R + 1
@fin    LDY # 0
-       LDA @R,Y
        STA (BLK),Y
        INY
        CPY # 5
        BNE -
        LDA # 0
        STA (BLK),Y                     ;the flag of a finite float
        LDY # 0
        JMP caml_load_newblk
@inf    LDA @S
        BMI +
        LDA # Ft_PINF
        BNE @tpl                        ;(always)
+       LDA # Ft_NINF
        BNE @tpl                        ;(always)
@nan    LDA # Ft_NAN
        BNE @tpl                        ;(always)
@zero   LDA # Ft_ZERO
@tpl    JMP caml_float_ret_tpl
}

        ;; -------------------------
        ;; custom ops: compare, hash
        ;; -------------------------

!ifdef caml_PRIM__caml_int32_compare {
caml_int32_compare
        +caml_i_stub 4, caml_i_compare
}
!ifdef caml_PRIM__caml_int32_hash {
caml_int32_hash
        +caml_i_stub 4, caml_i_hash
}
!ifdef caml_PRIM__caml_int64_compare {
caml_int64_compare
        +caml_i_stub 8, caml_i_compare
}
!ifdef caml_PRIM__caml_int64_hash {
caml_int64_hash
        +caml_i_stub 8, caml_i_hash
}

!ifdef caml_AUX__caml_i_compare {
caml_i_compare                        ;{X = NB, Y = 0}
        DEX                             ;NB-1 uns. bytes, then the signed one
        STY .MZ + 2                     ;OR of the differences
        LDA (SP),Y
        STA .MZ
        INY
        LDA (SP),Y
        STA .MZ + 1
        SEC
-       INY
        LDA (ACCU),Y
        SBC (.MZ),Y
        ORA .MZ + 2
        STA .MZ + 2
        DEX
        BNE -
        INY
        LDA (ACCU),Y
        SBC (.MZ),Y                     ;top byte: signed difference
        TAX                             ;X := raw difference (EOR below may
        ORA .MZ + 2                     ; turn a non-zero one into 0, e.g. $80)
        STA .MZ + 2                     ;OR of all raw differences
        TXA                             ;(TAX/ORA/STA/TXA leave V untouched)
        BVC +
        EOR # $80                       ;overflow: true sign is inverted
+       BMI @lt
        LDY # 0
        STY ACCU + 1
        LDA .MZ + 2
        BNE +                           ;greater
        LDA # <Val_zero
        STA ACCU
        RTS
+
        LDA # <Val_one
        STA ACCU
        RTS
@lt     LDY # $FF
        STY ACCU
        STY ACCU + 1
        INY
        RTS
}

!ifdef caml_AUX__caml_i_hash {
caml_i_hash                           ;{X = NB, Y = 0}: custom hash of Int32
                                        ;(NB = 4) and Int64 (NB = 8) blocks:
                                        ;ACCU := Val_int(hash of the NB/2 words
                                        ; of data), see caml_hash_mix.
                                        ;Clobbers TMP..TMP+2.
        TXA
        CLC
        ADC # 2
        STA TMP + 2                   ;TMP+2 := offset of the end of the data
        LDA # <caml_hash_mix__seed
        STA TMP
        LDA # >caml_hash_mix__seed
        STA TMP + 1
        LDY # 2                       ;the data follow the pointer to the
-       LDA (ACCU),Y                  ; custom operations
        PHA
        INY
        LDA (ACCU),Y
        INY
        TAX
        PLA
        JSR caml_hash_mix
        CPY TMP + 2
        BCC -
        LDA TMP                       ;ACCU := Val_int(H)  (15 bits)
        SEC
        ROL
        STA ACCU
        LDA TMP + 1
        ROL
        STA ACCU + 1
        LDY # 0
        RTS
}


        ;; ------------------------------
        ;; conversions from/to the string
        ;; ------------------------------

;; Int32.to_string and Int64.to_string: the decimal digits of the signed value
;; (and the '-'). The value is sign extended to 64 bits, made positive, and
;; divided by 10 until it is 0, whatever its size.
!ifdef caml_PRIM__caml_nonstd_int32_to_string {
caml_nonstd_int32_to_string
        +caml_i_stub 4, caml_i_tostring
}
!ifdef caml_PRIM__caml_nonstd_int64_to_string {
caml_nonstd_int64_to_string
        +caml_i_stub 8, caml_i_tostring
}

!ifdef caml_AUX__caml_i_tostring {
caml_i_tostring                       ;{X = NB}
@V      = .MZ                           ;8 bytes: the magnitude
@NEG    = .MZ + 8                       ;$FF if the value is negative
@NB     = .MZ + 9
        STX @NB
        LDY # 2                         ;V := the NB bytes of the value
        LDX # 0
-       LDA (ACCU),Y
        STA @V,X
        INY
        INX
        CPX @NB
        BNE -
        CMP # $80                       ;(A = the last byte) C := sign
        LDA # 0
        SBC # 0
        EOR # $FF                       ;A := $FF if negative, else 0
        STA @NEG
-       CPX # 8                         ;sign extension up to 8 bytes
        BEQ +
        STA @V,X
        INX
        BNE -
+       LDA @NEG
        BEQ @digits
        SEC                             ;V := -V
        LDX # 0
        LDY # 8
-       LDA # 0
        SBC @V,X
        STA @V,X
        INX
        DEY
        BNE -
@digits LDX # 0                         ;X := number of digits
@div    LDA # 0                         ;V := V / 10, A := V mod 10
        LDY # 64
-       ASL @V
        ROL @V + 1
        ROL @V + 2
        ROL @V + 3
        ROL @V + 4
        ROL @V + 5
        ROL @V + 6
        ROL @V + 7
        ROL
        CMP # 10
        BCC +
        SBC # 10
        INC @V                          ;(bit 0 is 0 after the ASL)
+       DEY
        BNE -
        ORA # '0'
        STA $0120,X                     ;the digits are stored reversed
        INX
        LDA @V
        ORA @V + 1
        ORA @V + 2
        ORA @V + 3
        ORA @V + 4
        ORA @V + 5
        ORA @V + 6
        ORA @V + 7
        BNE @div
        LDY # 0
        LDA @NEG
        BEQ @out
        LDA # '-'
        STA $0100
        INY
@out    DEX                             ;the digits, most significant first
        LDA $0120,X
        STA $0100,Y
        INY
        TXA
        BNE @out
        STA $0100,Y                     ;final 0 (A = 0)
        JMP caml_string_from_0100
}

;; Int32.of_string and Int64.of_string, as caml_int32_of_string and
;; caml_int64_of_string of OCaml: an optional '-' or '+', the prefix 0x, 0o, 0b
;; (the digits are then unsigned) or 0u (decimal, unsigned), the digits (the '_'
;; are ignored, but the first character must be a digit). Failure "Int32.of_string"
;; if the string is not a number or does not fit: -2^(n-1)..2^(n-1)-1 for the
;; signed decimals, 0..2^n-1 for the others (-0xFFFFFFFF.. is accepted).
;; The characters are PETSCII: the letters of the digits are $41-$46 and $C1-$C6,
;; the prefixes are x $58/$D8, o $4F/$CF, b $42/$C2, u $55/$D5; the '_' is $A4.
!ifdef caml_PRIM__caml_nonstd_int32_of_string {
caml_nonstd_int32_of_string
        +caml_i_stub 4, caml_i_ofstring
}
!ifdef caml_PRIM__caml_nonstd_int64_of_string {
caml_nonstd_int64_of_string
        +caml_i_stub 8, caml_i_ofstring
}

!ifdef caml_AUX__caml_i_ofstring {
caml_i_ofstring                       ;{X = NB}
@V      = .MZ                           ;8 bytes: the value
@T      = .MZ + 8                       ;8 bytes: V before the multiplication
@BASE   = .MZ + 16
@SGN    = .MZ + 17                      ;1 if there is a '-'
@UNS    = .MZ + 18                      ;1 if the digits are unsigned
@NB     = .MZ + 19
@D      = .MZ + 20                      ;the digit
@FIRST  = .MZ + 21                      ;1 until the first digit
@P      = TMP                           ;read pointer
@L      = TMP + 2                       ;characters still to read
        STX @NB
        JSR caml_i_alloc                ;BLK := the result (ACCU = the string)
        LDY # 0
        JSR caml_string_length_yx
        STY @L
        STX @L + 1
        LDA ACCU
        STA @P
        LDA ACCU + 1
        STA @P + 1
        LDA # 0
        LDX # 7
-       STA @V,X
        DEX
        BPL -
        STA @SGN
        STA @UNS
        LDA # 10
        STA @BASE
        LDA # 1
        STA @FIRST
        LDA @L
        ORA @L + 1
        BNE +
        JMP @fail
+       LDY # 0
        LDA (@P),Y
        CMP # '-'
        BNE +
        STA @SGN                        ;(nonzero)
        JSR @adv
        JMP @pref
+       CMP # '+'
        BNE @pref
        JSR @adv
@pref   LDA @L + 1                      ;a prefix needs 2 characters at least
        BNE +
        LDA @L
        CMP # 2
        BCC @loop
+       LDY # 0
        LDA (@P),Y
        CMP # '0'
        BNE @loop
        INY
        LDA (@P),Y
        LDX # 16
        CMP # $58
        BEQ @setb
        CMP # $D8
        BEQ @setb
        LDX # 8
        CMP # $4F
        BEQ @setb
        CMP # $CF
        BEQ @setb
        LDX # 2
        CMP # $42
        BEQ @setb
        CMP # $C2
        BEQ @setb
        LDX # 10
        CMP # $55
        BEQ @setb
        CMP # $D5
        BNE @loop
@setb   STX @BASE
        LDA # 1
        STA @UNS
        JSR @adv
        JSR @adv
@loop   LDA @L
        ORA @L + 1
        BNE +
        JMP @done
+               LDY # 0
        LDA (@P),Y
        LDX @FIRST
        BNE +
        CMP # $A4                       ;'_': ignored after the first digit
        BNE +
        JSR @adv
        JMP @loop
+       SEC                             ;A := the value of the digit
        SBC # '0'
        CMP # 10
        BCC @val
        CMP # $11
        BCC @fail                       ;(not a digit)
        CMP # $17
        BCS +
        SBC # 6                         ;(C = 0) a-f: A - 7
        BCC @fail
        JMP @val
+       CMP # $91
        BCC @fail
        CMP # $97
        BCS @fail
        SEC
        SBC # $87                       ;A-F
@val    CMP @BASE
        BCS @fail
        STA @D
        LDX # 7                         ;T := V, V := 0
-       LDA @V,X
        STA @T,X
        TYA                             ;A := 0 (Y = 0)
        STA @V,X
        DEX
        BPL -
        LDY @BASE                       ;V := BASE * T
@mul    CLC
        LDX # -8
-       LDA @V + 8,X
        ADC @T + 8,X
        STA @V + 8,X
        INX
        BNE -
        BCS @fail                       ;(it does not fit in 64 bits)
        DEY
        BNE @mul
        LDA @V                          ;V := V + digit
        CLC
        ADC @D
        STA @V
        BCC @chk
        INC @V + 1
        BNE @chk
        INC @V + 2
        BNE @chk
        INC @V + 3
        BNE @chk
        INC @V + 4
        BNE @chk
        INC @V + 5
        BNE @chk
        INC @V + 6
        BNE @chk
        INC @V + 7
        BNE @chk
@fail   LDA @NB
        CMP # 8
        BEQ +
        +caml_raise Failure, "Int32.of_string"
+       +caml_raise Failure, "Int64.of_string"
@chk    LDA @NB                         ;int32: the value must stay in 32 bits
        CMP # 8
        BEQ +
        LDA @V + 4
        ORA @V + 5
        ORA @V + 6
        ORA @V + 7
        BNE @fail
+       LDA # 0
        STA @FIRST
        JSR @adv
        JMP @loop
@fl     JMP @fail
@done   LDA @FIRST                      ;no digits
        BNE @fl
        LDA @UNS
        BNE @neg                        ;unsigned: any value is ok
        LDX @NB
        LDA @V - 1,X                    ;the top byte
        BPL @neg
        LDY @SGN                        ;the sign bit is set: only -2^(n-1)
        BEQ @fl
        CMP # $80
        BNE @fl
        DEX
        LDY # 0
-       LDA @V,Y
        BNE @fl
        INY
        DEX
        BNE -
@neg    LDA @SGN
        BEQ @store
        SEC                             ;V := -V (NB bytes)
        LDX # 0
        LDY @NB
-       LDA # 0
        SBC @V,X
        STA @V,X
        INX
        DEY
        BNE -
@store  LDY # 2
        LDX # 0
-       LDA @V,X
        STA (BLK),Y
        INY
        INX
        CPX @NB
        BNE -
        JMP caml_i_ret
@adv    INC @P                          ;next character
        BNE +
        INC @P + 1
+       LDA @L
        BNE +
        DEC @L + 1
+       DEC @L
        RTS
}

}       ;; !zone caml_INTEGERS
