;; ——————————————————————————————————————————————————————————————————————
;; The BreadCaml Project / Progetto BreadCaml
;; Copyright (C) 17-Dec-2026 Piero Furiesi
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
;;        C64.Vec - SEGMENTS IN FIXED POINT AND AFFINE TRANSFORMATIONS
;; -----------------------------------------------------------------------------
;; Numbers: 24 bit two's complement, little endian (3 bytes).
;;   coordinate  Q16.8   value = n / 256        (-$7FFFFF..$7FFFFF, never $800000)
;;   coefficient Q8.16   value = n / 65536
;; Matrix (12 bytes, a Bytes):  a b c d (Q8.8)  e f (16 bit integers, translation)
;;      x' = a * x + b * y + e        y' = c * x + d * y + f
;; Coordinates are 16 bit signed integers (+-32767), the coefficients are 16 bit signed
;; Q8.8 (step 1/256, +-127.99).  Every product is 16 x 16 -> 32 bit, shift-and-add on the
;; magnitudes; the two products of a coordinate are added in 32 bit and rounded ONCE
;; (half up: +$80 then >> 8); the translation is added and the result that does not fit
;; is saturated to +-32767 (-32768 is never produced).
;; The scene is an arena of segments of 9 bytes in plain RAM:
;;      +0 flags (bit 0 used, bit 1 selected)  +1 x1  +3 y1  +5 x2  +7 y2  (16 bit, lo/hi)
;; The primitives do NOT check ranges: c64_vec.ml validates them.
;; TMP map (all of TMP is free while a primitive runs; Gfx.line clobbers it).

!zone caml_C64_VEC {

caml_vec_P      = TMP                   ;4  multiplier, then the product (32 bit magnitude)
caml_vec_M      = TMP + 4               ;2  multiplicand (magnitude)
caml_vec_S      = TMP + 6               ;   sign of the product in bit 7
caml_vec_ACC    = TMP + 7               ;4  sum of products (signed 32 bit)
caml_vec_V1     = TMP + 11              ;2  x (V2 follows: the two are one 4-byte area)
caml_vec_V2     = TMP + 13              ;2  y
caml_vec_R      = TMP + 15              ;3  result (24 bit before the saturation, 16 after)
caml_vec_PM     = TMP + 18              ;2  pointer to the matrix
caml_vec_PE     = TMP + 20              ;2  pointer to the segment (to B in compose)
caml_vec_T      = TMP + 22              ;1  scratch

;; .dst := Int_val(SP[.n]), 0..16383   {Y = 0}
!macro caml_vec_int .n, .dst {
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
;; .dst := SP[.n] as it is (a pointer)   {Y = 0}
!macro caml_vec_ptr .n, .dst {
        LDY # .n * 2
        LDA (SP),Y
        STA .dst
        INY
        LDA (SP),Y
        STA .dst + 1
        LDY # 0
}
!macro caml_vec_ret_unit {              ;{Y = 0}
        LDX # <Val_unit
        STX ACCU
        STY ACCU + 1
}

;; ---- data ---------------------------------------------------------------------

!ifdef caml_AUX__caml_vec_data {
caml_vec_data
caml_vec_data__base     !byte 0, 0      ;address of the arena
caml_vec_data__idx      !byte 0, 0      ;index of the first segment
caml_vec_data__left     !byte 0, 0      ;segments left
caml_vec_data__t4       !byte 0, 0      ;4 * idx; also a scratch
caml_vec_data__sel      !byte 0, 0      ;1 = only the selected ones
caml_vec_data__ox       !byte 0, 0      ;x' while y' is computed
caml_vec_data__pm       !byte 0, 0      ;PM, PE and the count: Gfx.line clobbers TMP
caml_vec_data__pe       !byte 0, 0
caml_vec_data__pd       !byte 0, 0      ;compose: destination
caml_vec_data__cl       !byte 0         ;1 = an endpoint of this segment was clamped
caml_vec_data__cnt      !byte 0, 0      ;segments with a clamped endpoint
caml_vec_data__k        !byte 0         ;compose: element of the matrix
caml_vec_data__seg      !fill 8, 0      ;x1 y1 x2 y2 as 16 bit, for Gfx
caml_vec_data__mat      !fill 12, 0     ;compose: result
}

;; ---- arithmetic ---------------------------------------------------------------

!ifdef caml_AUX__caml_vec_mulacc {
caml_vec_mulacc
        ;; ACC += coef * val.  coef: 2 bytes at (PM),Y.  val: V1 (X = 0) or V2 (X = 2).
        ;; Sign-magnitude.  P (4 bytes) holds the multiplier in the low half and receives
        ;; the product in the high half (shift-and-add, 16 steps).  Sparse matrices are
        ;; cheap: a zero coefficient or value adds nothing, |coef| = 1.0 ($0100: identity,
        ;; translations, quarter turns, mirrors) is a shift of the value, and a zero byte
        ;; of the multiplier skips its 8 steps (a coefficient below 1 has a zero high byte).
        LDA (caml_vec_PM),Y
        STA caml_vec_P
        INY
        LDA (caml_vec_PM),Y
        STA caml_vec_P + 1
        STA caml_vec_S
        BPL @c
        SEC
        LDA # 0
        SBC caml_vec_P
        STA caml_vec_P
        LDA # 0
        SBC caml_vec_P + 1
        STA caml_vec_P + 1
@c      LDA caml_vec_V1,X
        STA caml_vec_M
        LDA caml_vec_V1 + 1,X
        STA caml_vec_M + 1
        EOR caml_vec_S
        STA caml_vec_S                  ;bit 7 = sign of the product
        LDA caml_vec_M + 1
        BPL @v
        SEC
        LDA # 0
        SBC caml_vec_M
        STA caml_vec_M
        LDA # 0
        SBC caml_vec_M + 1
        STA caml_vec_M + 1
@v      LDA caml_vec_P                  ;a zero operand: nothing to add
        ORA caml_vec_P + 1
        BEQ @done
        LDA caml_vec_M
        ORA caml_vec_M + 1
        BNE @mul
@done   RTS
@mul    LDA caml_vec_P + 1              ;|coef| = 1.0: the product is the value << 8
        CMP # 1
        BNE @gen
        LDA caml_vec_P
        BNE @gen
        LDA caml_vec_M
        STA caml_vec_P + 1
        LDA caml_vec_M + 1
        STA caml_vec_P + 2
        LDA # 0
        STA caml_vec_P + 3              ;(P + 0 is already 0)
        BEQ @sgn                        ;(Z = 1)
@gen    LDA # 0
        STA caml_vec_P + 2
        STA caml_vec_P + 3
        LDY # 2                         ;one round per byte of the multiplier
@byte   LDA caml_vec_P
        BNE @bits
        LDA caml_vec_P + 1              ;a zero byte: its 8 steps add nothing, so they
        STA caml_vec_P                  ; are a shift of the 4 bytes by 8 bits (zero in
        LDA caml_vec_P + 2              ; from the top: the carry of a step without an
        STA caml_vec_P + 1              ; add is 0)
        LDA caml_vec_P + 3
        STA caml_vec_P + 2
        LDA # 0
        STA caml_vec_P + 3
        BEQ @nxt                        ;(Z = 1)
@bits   LDX # 8
@loop   LDA caml_vec_P
        LSR                             ;C = low bit of the multiplier
        BCC @sh                         ;(C = 0)
        CLC
        LDA caml_vec_P + 2
        ADC caml_vec_M
        STA caml_vec_P + 2
        LDA caml_vec_P + 3
        ADC caml_vec_M + 1
        STA caml_vec_P + 3              ;(C = carry out of bit 31)
@sh     ROR caml_vec_P + 3
        ROR caml_vec_P + 2
        ROR caml_vec_P + 1
        ROR caml_vec_P
        DEX
        BNE @loop
@nxt    DEY
        BNE @byte
@sgn    LDA caml_vec_S
        BPL @add
        LDX # 3                         ;P := -P (32 bit)
@inv    LDA caml_vec_P,X
        EOR # $FF
        STA caml_vec_P,X
        DEX
        BPL @inv
        INC caml_vec_P
        BNE @add
        INC caml_vec_P + 1
        BNE @add
        INC caml_vec_P + 2
        BNE @add
        INC caml_vec_P + 3
@add    CLC
        LDA caml_vec_ACC
        ADC caml_vec_P
        STA caml_vec_ACC
        LDA caml_vec_ACC + 1
        ADC caml_vec_P + 1
        STA caml_vec_ACC + 1
        LDA caml_vec_ACC + 2
        ADC caml_vec_P + 2
        STA caml_vec_ACC + 2
        LDA caml_vec_ACC + 3
        ADC caml_vec_P + 3
        STA caml_vec_ACC + 3
        RTS
}

!ifdef caml_AUX__caml_vec_dot2 {
caml_vec_dot2
        ;; R := round(coef1 * V1 + coef2 * V2) as 24 bit; coef1 at (PM),Y and coef2 at
        ;; (PM),Y+2.  Each |product| < 2^30, so the sum fits in 32 bit.  Clobbers X, Y.
        STY caml_vec_T
        LDA # 0
        LDX # 3
@z      STA caml_vec_ACC,X
        DEX
        BPL @z
        LDX # 0
        JSR caml_vec_mulacc
        LDA caml_vec_T
        CLC
        ADC # 2
        TAY
        LDX # 2
        JSR caml_vec_mulacc
        CLC                             ;+ 1/2 of the unit of the result (1/256)
        LDA caml_vec_ACC
        ADC # $80
        LDA caml_vec_ACC + 1            ;(the low byte is dropped: R = ACC >> 8)
        ADC # 0
        STA caml_vec_R
        LDA caml_vec_ACC + 2
        ADC # 0
        STA caml_vec_R + 1
        LDA caml_vec_ACC + 3
        ADC # 0
        STA caml_vec_R + 2
        RTS
}

!ifdef caml_AUX__caml_vec_addsat {
caml_vec_addsat
        ;; R := R + the 16 bit number at (PM),Y, then saturated to +-32767.  Clobbers Y, T.
        INY
        LDA (caml_vec_PM),Y             ;the sign extension of the number
        DEY
        ASL                             ;C = sign
        LDA # 0
        BCC @p
        LDA # $FF
@p      STA caml_vec_T
        CLC
        LDA caml_vec_R
        ADC (caml_vec_PM),Y
        STA caml_vec_R
        INY
        LDA caml_vec_R + 1
        ADC (caml_vec_PM),Y
        STA caml_vec_R + 1
        LDA caml_vec_R + 2
        ADC caml_vec_T
        STA caml_vec_R + 2
        ;; Fallthrough caml_vec_sat
}

!ifdef caml_AUX__caml_vec_sat {
caml_vec_sat
        ;; R (24 bit) := R saturated to +-32767 (16 bit; -32768 is not valid: -> -32767).
        ;; It fits if R + 2 is the sign extension of R + 1.
        LDA caml_vec_R + 2
        BMI @neg
        BNE @pos
        LDA caml_vec_R + 1
        BPL @ok
@pos    LDA # $FF                       ;+32767
        STA caml_vec_R
        LDA # $7F
        STA caml_vec_R + 1
@ok     RTS
@neg    CMP # $FF
        BNE @ng
        LDA caml_vec_R + 1
        BPL @ng
        CMP # $80
        BNE @ok
        LDA caml_vec_R
        BNE @ok
@ng     LDA # 1                         ;-32767
        STA caml_vec_R
        LDA # $80
        STA caml_vec_R + 1
        RTS
}

!ifdef caml_AUX__caml_vec_xpt {
caml_vec_xpt
        ;; (V1, V2) := the matrix at PM applied to (V1, V2)
        LDY # 0
        JSR caml_vec_dot2
        LDY # 8
        JSR caml_vec_addsat
        LDA caml_vec_R
        STA caml_vec_data__ox
        LDA caml_vec_R + 1
        STA caml_vec_data__ox + 1
        LDY # 4
        JSR caml_vec_dot2
        LDY # 10
        JSR caml_vec_addsat
        LDA caml_vec_R
        STA caml_vec_V2
        LDA caml_vec_R + 1
        STA caml_vec_V2 + 1
        LDA caml_vec_data__ox
        STA caml_vec_V1
        LDA caml_vec_data__ox + 1
        STA caml_vec_V1 + 1
        RTS
}

!ifdef caml_AUX__caml_vec_cvt {
caml_vec_cvt
        ;; The coordinate V1 (X = 0) or V2 (X = 2) as 16 bit in R, R+1, clamped to
        ;; -16384..16383 (the range of Gfx); caml_vec_data__cl := 1 if it was clamped.
        LDA caml_vec_V1,X
        STA caml_vec_R
        LDA caml_vec_V1 + 1,X
        STA caml_vec_R + 1
        BMI @neg
        CMP # $40
        BCC @done
        LDA # $FF
        STA caml_vec_R
        LDA # $3F
        STA caml_vec_R + 1
        BNE @cl
@neg    CMP # $C0
        BCS @done
        LDA # 0
        STA caml_vec_R
        LDA # $C0
        STA caml_vec_R + 1
@cl     LDA # 1
        STA caml_vec_data__cl
@done   RTS
}

;; ---- segments -----------------------------------------------------------------

!ifdef caml_AUX__caml_vec_elptr {
caml_vec_elptr
        ;; PE := base + idx * 9   (9 = 8 + 1)
        LDA caml_vec_data__idx
        ASL
        STA caml_vec_PE
        LDA caml_vec_data__idx + 1
        ROL
        STA caml_vec_PE + 1
        ASL caml_vec_PE
        ROL caml_vec_PE + 1             ;4 * idx
        ASL caml_vec_PE
        ROL caml_vec_PE + 1             ;8 * idx
        CLC
        LDA caml_vec_PE
        ADC caml_vec_data__idx
        STA caml_vec_PE
        LDA caml_vec_PE + 1
        ADC caml_vec_data__idx + 1
        STA caml_vec_PE + 1
        CLC
        LDA caml_vec_PE
        ADC caml_vec_data__base
        STA caml_vec_PE
        LDA caml_vec_PE + 1
        ADC caml_vec_data__base + 1
        STA caml_vec_PE + 1
        RTS
}

!ifdef caml_AUX__caml_vec_next {
caml_vec_next
        ;; PE += 9; left -= 1
        CLC
        LDA caml_vec_PE
        ADC # 9
        STA caml_vec_PE
        BCC @l
        INC caml_vec_PE + 1
@l      LDA caml_vec_data__left
        BNE @d
        DEC caml_vec_data__left + 1
@d      DEC caml_vec_data__left
        RTS
}

!ifdef caml_AUX__caml_vec_ldpt {
caml_vec_ldpt
        ;; (V1, V2) := the 4 bytes at (PE),Y
        LDX # 0
@l      LDA (caml_vec_PE),Y
        STA caml_vec_V1,X
        INY
        INX
        CPX # 4
        BNE @l
        RTS
}

!ifdef caml_AUX__caml_vec_stpt {
caml_vec_stpt
        ;; the 4 bytes at (PE),Y := (V1, V2)
        LDX # 0
@s      LDA caml_vec_V1,X
        STA (caml_vec_PE),Y
        INY
        INX
        CPX # 4
        BNE @s
        RTS
}

;; ---- primitives ---------------------------------------------------------------

!ifdef caml_PRIM__caml_nonstd_vec_setup {
caml_nonstd_vec_setup
        ;; Vec.setup page off: address of the arena
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
        STA caml_vec_data__base + 1
        +caml_vec_int 0, caml_vec_data__t4
        LDA caml_vec_data__t4
        STA caml_vec_data__base
        +caml_vec_ret_unit
        RTS
}

!ifdef caml_PRIM__caml_nonstd_vec_load {
caml_nonstd_vec_load
        ;; Vec.load table first count: decodes a table of polylines into the segments
        ;; first, first+1, ... of the arena and returns how many it wrote (at most
        ;; count: the caller has checked that they fit; it is also a limit for a table
        ;; that lies).  The table is a string of records:
        ;;      +0 n + 128 * closed    n = number of vertices (0..127)
        ;;      +1 x1 y1 x2 y2 ...     n vertices, 4 bytes each: x and y are v + 16384,
        ;;                             16 bit, lo/hi (so 0..32767 and the high byte
        ;;                             is below $80)
        ;; (the branches to @end are long: each is a short branch over a JMP)
        ;; A record is the n-1 segments v1-v2, v2-v3, ... and, if the closed bit is
        ;; set, vn-v1.  A string too short for its last record stops the decoding.
        ;; Variables: PM = cursor in the table, pd = bytes of the table left,
        ;; V1..V2 = the previous vertex, seg+0..3 = the current vertex, seg+4..7 =
        ;; the first one, k = vertices left to read, cl = closed bit, t4 = bytes of
        ;; the record, cnt = segments written.
        LDA ACCU
        STA caml_vec_PM
        LDA ACCU + 1
        STA caml_vec_PM + 1
        LDY # 0
        JSR caml_string_length_yx       ;Y:X := length (ACCU preserved)
        STY caml_vec_data__pd
        STX caml_vec_data__pd + 1
        +caml_vec_int 0, caml_vec_data__idx
        +caml_vec_int 1, caml_vec_data__left
        LDA # 0
        STA caml_vec_data__cnt
        STA caml_vec_data__cnt + 1
        JSR caml_vec_elptr              ;PE := the first segment to write
@rec    LDA caml_vec_data__pd           ;no table or no room left: done
        ORA caml_vec_data__pd + 1
        BNE +
        JMP @end
+
        LDA caml_vec_data__left
        ORA caml_vec_data__left + 1
        BNE +
        JMP @end
+
        LDY # 0
        LDA (caml_vec_PM),Y
        TAX
        AND # $80
        STA caml_vec_data__cl
        TXA
        AND # $7F
        STA caml_vec_data__k            ;n
        STA caml_vec_data__t4
        STY caml_vec_data__t4 + 1       ;Y = 0
        ASL caml_vec_data__t4
        ROL caml_vec_data__t4 + 1
        ASL caml_vec_data__t4
        ROL caml_vec_data__t4 + 1
        INC caml_vec_data__t4           ;t4 := 1 + 4 n (the low byte is at most $FD)
        LDA caml_vec_data__pd           ;the whole record must be in the table
        CMP caml_vec_data__t4
        LDA caml_vec_data__pd + 1
        SBC caml_vec_data__t4 + 1
        BCS +
        JMP @end
+
        INC caml_vec_PM                 ;to the first vertex
        BNE +
        INC caml_vec_PM + 1
+       LDA caml_vec_data__k
        BEQ @adv                        ;a record without vertices
        JSR @vtx
        LDX # 3
-       LDA caml_vec_data__seg,X
        STA caml_vec_V1,X               ;the previous vertex
        STA caml_vec_data__seg + 4,X    ;the first one
        DEX
        BPL -
        DEC caml_vec_data__k
@vl     LDA caml_vec_data__k
        BEQ @close
        LDA caml_vec_data__left
        ORA caml_vec_data__left + 1
        BNE +
        JMP @end
+
        JSR @vtx
        LDA # 0                         ;previous -> current
        JSR @emit
        LDX # 3
-       LDA caml_vec_data__seg,X
        STA caml_vec_V1,X
        DEX
        BPL -
        DEC caml_vec_data__k
        BEQ @close
        JMP @vl
@close  LDA caml_vec_data__cl
        BEQ @adv
        LDA caml_vec_data__left
        ORA caml_vec_data__left + 1
        BNE +
        JMP @end
+
        LDA # 4                         ;previous -> the first one
        JSR @emit
@adv    SEC                             ;the record is consumed
        LDA caml_vec_data__pd
        SBC caml_vec_data__t4
        STA caml_vec_data__pd
        LDA caml_vec_data__pd + 1
        SBC caml_vec_data__t4 + 1
        STA caml_vec_data__pd + 1
        JMP @rec
@end    LDA caml_vec_data__cnt          ;ACCU := Val_int(cnt)
        ASL
        STA ACCU
        LDA caml_vec_data__cnt + 1
        ROL
        STA ACCU + 1
        INC ACCU
        LDY # 0
        RTS
        ;; seg+0..3 := the vertex at (PM) (v = u - 16384: the high bytes lose $40);
        ;; PM += 4
@vtx    LDY # 0
        LDA (caml_vec_PM),Y
        STA caml_vec_data__seg
        INY
        LDA (caml_vec_PM),Y
        SEC
        SBC # $40
        STA caml_vec_data__seg + 1
        INY
        LDA (caml_vec_PM),Y
        STA caml_vec_data__seg + 2
        INY
        LDA (caml_vec_PM),Y
        SEC
        SBC # $40
        STA caml_vec_data__seg + 3
        CLC
        LDA caml_vec_PM
        ADC # 4
        STA caml_vec_PM
        BCC +
        INC caml_vec_PM + 1
+       RTS
        ;; the segment at PE := used, V1..V2 -> seg+A..A+3; then PE += 9, left -= 1,
        ;; cnt += 1
@emit   STA caml_vec_T
        LDY # 0
        LDA # 1
        STA (caml_vec_PE),Y
        LDX # 0
-       INY
        LDA caml_vec_V1,X
        STA (caml_vec_PE),Y
        INX
        CPX # 4
        BNE -
        LDX caml_vec_T
-       INY
        LDA caml_vec_data__seg,X
        STA (caml_vec_PE),Y
        INX
        CPY # 8
        BNE -
        JSR caml_vec_next
        INC caml_vec_data__cnt
        BNE +
        INC caml_vec_data__cnt + 1
+       RTS
}

!ifdef caml_PRIM__caml_nonstd_vec_transform {
caml_nonstd_vec_transform
        ;; Vec.transform m first count sel: the segments first..first+count-1 that are
        ;; used (and selected, if sel = 1) are transformed in place
        LDA ACCU
        STA caml_vec_PM
        LDA ACCU + 1
        STA caml_vec_PM + 1
        +caml_vec_int 0, caml_vec_data__idx
        +caml_vec_int 1, caml_vec_data__left
        +caml_vec_int 2, caml_vec_data__sel
        JSR caml_vec_elptr
@next   LDA caml_vec_data__left
        ORA caml_vec_data__left + 1
        BEQ @end
        LDY # 0
        LDA (caml_vec_PE),Y
        LSR                             ;C = used
        BCS @used
@skip   JSR caml_vec_next
        JMP @next
@used   LDA caml_vec_data__sel
        BEQ @do
        LDA (caml_vec_PE),Y
        AND # 2
        BEQ @skip
@do     LDY # 1
        JSR caml_vec_ldpt
        JSR caml_vec_xpt
        LDY # 1
        JSR caml_vec_stpt
        LDY # 5
        JSR caml_vec_ldpt
        JSR caml_vec_xpt
        LDY # 5
        JSR caml_vec_stpt
        JMP @skip
@end    LDY # 0
        +caml_vec_ret_unit
        RTS
}

!ifdef caml_PRIM__caml_nonstd_vec_draw {
caml_nonstd_vec_draw
        ;; Vec.draw view first count: draws the used segments with Gfx.line after
        ;; the transformation; result: the number of segments with an endpoint
        ;; clamped to -16384..16383
        LDA ACCU
        STA caml_vec_PM
        STA caml_vec_data__pm
        LDA ACCU + 1
        STA caml_vec_PM + 1
        STA caml_vec_data__pm + 1
        +caml_vec_int 0, caml_vec_data__idx
        +caml_vec_int 1, caml_vec_data__left
        LDA # 0
        STA caml_vec_data__cnt
        STA caml_vec_data__cnt + 1
        JSR caml_vec_elptr
@next   LDA caml_vec_data__left
        ORA caml_vec_data__left + 1
        BNE @go
        JMP @end
@go        LDY # 0
        LDA (caml_vec_PE),Y
        LSR                             ;C = used
        BCS @used
        JSR caml_vec_next
        JMP @next
@used   LDA # 0
        STA caml_vec_data__cl
        LDY # 1
        JSR caml_vec_ldpt
        JSR caml_vec_xpt
        LDX # 0
        JSR caml_vec_cvt
        LDA caml_vec_R
        STA caml_vec_data__seg
        LDA caml_vec_R + 1
        STA caml_vec_data__seg + 1
        LDX # 2
        JSR caml_vec_cvt
        LDA caml_vec_R
        STA caml_vec_data__seg + 2
        LDA caml_vec_R + 1
        STA caml_vec_data__seg + 3
        LDY # 5
        JSR caml_vec_ldpt
        JSR caml_vec_xpt
        LDX # 0
        JSR caml_vec_cvt
        LDA caml_vec_R
        STA caml_vec_data__seg + 4
        LDA caml_vec_R + 1
        STA caml_vec_data__seg + 5
        LDX # 2
        JSR caml_vec_cvt
        LDA caml_vec_R
        STA caml_vec_data__seg + 6
        LDA caml_vec_R + 1
        STA caml_vec_data__seg + 7
        LDA caml_vec_data__cl
        BEQ @nc
        INC caml_vec_data__cnt
        BNE @nc
        INC caml_vec_data__cnt + 1
@nc     JSR caml_vec_next
        LDA caml_vec_PE                 ;Gfx.line clobbers TMP: save what we need
        STA caml_vec_data__pe
        LDA caml_vec_PE + 1
        STA caml_vec_data__pe + 1
        LDX # 7
@cp     LDA caml_vec_data__seg,X
        STA TMP,X                       ;X1 Y1 X2 Y2 of Gfx
        DEX
        BPL @cp
        JSR caml_gfx_line16
        LDA caml_vec_data__pm
        STA caml_vec_PM
        LDA caml_vec_data__pm + 1
        STA caml_vec_PM + 1
        LDA caml_vec_data__pe
        STA caml_vec_PE
        LDA caml_vec_data__pe + 1
        STA caml_vec_PE + 1
        JMP @next
@end    LDY # 0
        LDA caml_vec_data__cnt
        ASL
        STA ACCU
        LDA caml_vec_data__cnt + 1
        ROL
        STA ACCU + 1
        INC ACCU                        ;Val_int
        RTS
}

!ifdef caml_PRIM__caml_nonstd_vec_compose {
caml_nonstd_vec_compose
        ;; Vec.compose dst a b: dst := a after b (apply b, then a), computed in
        ;; caml_vec_data__mat first, so dst may be a or b.  Each element is one dot2:
        ;; k = 0..5 -> a b e c d f   (see the tables)
        LDA ACCU
        STA caml_vec_data__pd
        LDA ACCU + 1
        STA caml_vec_data__pd + 1
        +caml_vec_ptr 0, caml_vec_PM    ;a
        +caml_vec_ptr 1, caml_vec_PE    ;b
        LDA # 0
        STA caml_vec_data__k
@loop   LDX caml_vec_data__k
        LDY @tb1,X                      ;V1 := the first element of the column of b
        LDX # 0
@c1     LDA (caml_vec_PE),Y
        STA caml_vec_V1,X
        INY
        INX
        CPX # 2
        BNE @c1
        LDX caml_vec_data__k
        LDY @tb2,X                      ;V2 := the second
        LDX # 0
@c2     LDA (caml_vec_PE),Y
        STA caml_vec_V2,X
        INY
        INX
        CPX # 2
        BNE @c2
        LDX caml_vec_data__k
        LDY @ta,X                       ;the row of a
        JSR caml_vec_dot2
        LDA caml_vec_data__k
        CMP # 2
        BEQ @tr
        CMP # 5
        BEQ @tr
        JSR caml_vec_sat                ;a b c d: saturated to +-127.99
        JMP @st
@tr     LDX caml_vec_data__k            ;e and f: + the translation of a
        LDY @td,X
        JSR caml_vec_addsat
@st     LDX caml_vec_data__k
        LDY @td,X
        LDA caml_vec_R
        STA caml_vec_data__mat,Y
        INY
        LDA caml_vec_R + 1
        STA caml_vec_data__mat,Y
        INC caml_vec_data__k
        LDA caml_vec_data__k
        CMP # 6
        BEQ @fin
        JMP @loop
@fin    LDA caml_vec_data__pd
        STA caml_vec_PE
        LDA caml_vec_data__pd + 1
        STA caml_vec_PE + 1
        LDY # 11
@cpy    LDA caml_vec_data__mat,Y
        STA (caml_vec_PE),Y
        DEY
        BPL @cpy
        INY
        +caml_vec_ret_unit
        RTS
@ta     !byte 0, 0, 0, 4, 4, 4          ;row of a: (a b) or (c d)
@tb1    !byte 0, 2, 8, 0, 2, 8          ;first element of the column of b
@tb2    !byte 4, 6, 10, 4, 6, 10        ;second element
@td     !byte 0, 2, 8, 4, 6, 10         ;element of the result (and translation of a)
}

}
