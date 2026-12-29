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
;; The macros caml_div_by_2 ... caml_div_by_32 below are obtained from the generator
;; tools/div6502gen.ml (exhaustive search, each routine verified for all 256
;; dividends and both carry values); it is not part of the build.
;; Then the decision trees caml_div_tree1..7 for k in 33..255 and caml_rem_bits for
;; the remainder (restoring method, comparisons with k * 2^i).
;; Included by the compiler right after nooverlap.asm: only macros, no code.
;; Input: .A = dividend; output: .A = quotient (caml_rem_bits: the remainder).
;; caml_div_by_k: X is free (any value in, any value out), Y = 0 is kept, the flags
;; are not significant, the decimal flag must be clear; they use the zero-page byte
;; `temp` (defined in codegen.asm). The trees and caml_rem_bits require Y = 0.
;; Used by SMDIVK and SMREMK (-O kdiv-smint), see caml_div_k in codegen.asm for the
;; choice of the fastest combination for each k.
;; ------------------------------------------------------------------------------

; div by 2: 2 cycles, 1 bytes
!macro	caml_div_by_2 {
	LSR
}

; div by 3: 30 cycles, 18 bytes
!macro	caml_div_by_3 {
	STA temp
	LSR
	ADC #$15
	LSR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	LSR
}

; div by 4: 4 cycles, 2 bytes
!macro	caml_div_by_4 {
	LSR
	LSR
}

; div by 5: 30 cycles, 18 bytes
!macro	caml_div_by_5 {
	STA temp
	LSR
	ADC temp
	ROR
	ADC #$06
	LSR
	LSR
	ADC temp
	ROR
	ADC temp
	ROR
	LSR
	LSR
}

; div by 6: 30 cycles, 17 bytes
!macro	caml_div_by_6 {
	LSR
	STA temp
	LSR
	LSR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	LSR
}

; div by 7: 27 cycles, 15 bytes
!macro	caml_div_by_7 {
	STA temp
	LSR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
}

; div by 8: 6 cycles, 3 bytes
!macro	caml_div_by_8 {
	LSR
	LSR
	LSR
}

; div by 9: 29 cycles, 17 bytes
!macro	caml_div_by_9 {
	STA temp
	LSR
	LSR
	LSR
	SBC temp
	LSR
	LSR
	LSR
	ADC temp
	ADC #$E0
	LSR
	LSR
	LSR
}

; div by 10: 30 cycles, 17 bytes
!macro	caml_div_by_10 {
	LSR
	STA temp
	LSR
	ADC temp
	ROR
	LSR
	LSR
	ADC temp
	ROR
	ADC temp
	ROR
	LSR
	LSR
}

; div by 11: 35 cycles, 20 bytes
!macro	caml_div_by_11 {
	STA temp
	LSR
	LSR
	ADC temp
	ROR
	ADC temp
	ROR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
}

; div by 12: 27 cycles, 16 bytes
!macro	caml_div_by_12 {
	LSR
	LSR
	STA temp
	LSR
	ADC #$05
	LSR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	LSR
}

; div by 13: 33 cycles, 19 bytes
!macro	caml_div_by_13 {
	STA temp
	LSR
	LSR
	LSR
	LSR
	SBC temp
	LSR
	LSR
	EOR #$3F
	CLC
	ADC temp
	ROR
	LSR
	LSR
	LSR
}

; div by 14: 29 cycles, 16 bytes
!macro	caml_div_by_14 {
	STA temp
	LSR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
}

; div by 15: 24 cycles, 14 bytes
!macro	caml_div_by_15 {
	STA temp
	LSR
	ADC #$04
	LSR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
}

; div by 16: 8 cycles, 4 bytes
!macro	caml_div_by_16 {
	LSR
	LSR
	LSR
	LSR
}

; div by 17: 29 cycles, 17 bytes
!macro	caml_div_by_17 {
	STA temp
	LSR
	SBC temp
	LSR
	LSR
	LSR
	CLC
	ADC temp
	ROR
	ADC #$F0
	LSR
	LSR
	LSR
}

; div by 18: 31 cycles, 18 bytes
!macro	caml_div_by_18 {
	STA temp
	LSR
	LSR
	LSR
	SBC temp
	LSR
	LSR
	LSR
	ADC temp
	ADC #$E0
	LSR
	LSR
	LSR
	LSR
}

; div by 19: 30 cycles, 17 bytes
!macro	caml_div_by_19 {
	STA temp
	LSR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	ADC temp
	ROR
	LSR
	LSR
	LSR
	LSR
}

; div by 20: 29 cycles, 16 bytes
!macro	caml_div_by_20 {
	LSR
	LSR
	STA temp
	LSR
	LSR
	CLC
	ADC temp
	ROR
	CLC
	ADC temp
	ROR
	LSR
	LSR
}

; div by 21: 36 cycles, 20 bytes
!macro	caml_div_by_21 {
	STA temp
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
	LSR
	ADC temp
	ROR
	ADC temp
	ROR
	LSR
	LSR
	LSR
	LSR
}

; div by 22: 33 cycles, 20 bytes
!macro	caml_div_by_22 {
	LSR
	STA temp
	LSR
	LSR
	LSR
	SBC temp
	LSR
	CLC
	EOR #$BF
	ADC temp
	ADC #$41
	LSR
	LSR
	LSR
	LSR
}

; div by 23: 34 cycles, 19 bytes
!macro	caml_div_by_23 {
	STA temp
	LSR
	LSR
	LSR
	ADC temp
	ROR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
	LSR
}

; div by 24: 27 cycles, 15 bytes
!macro	caml_div_by_24 {
	LSR
	LSR
	LSR
	STA temp
	LSR
	LSR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	LSR
}

; div by 25: 29 cycles, 16 bytes
!macro	caml_div_by_25 {
	STA temp
	LSR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
	LSR
}

; div by 26: 35 cycles, 20 bytes
!macro	caml_div_by_26 {
	STA temp
	LSR
	LSR
	LSR
	LSR
	SBC temp
	LSR
	LSR
	EOR #$3F
	CLC
	ADC temp
	ROR
	LSR
	LSR
	LSR
	LSR
}

; div by 27: 27 cycles, 15 bytes
!macro	caml_div_by_27 {
	STA temp
	LSR
	ADC temp
	ROR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
	LSR
}

; div by 28: 24 cycles, 14 bytes
!macro	caml_div_by_28 {
	LSR
	LSR
	STA temp
	LSR
	ADC #$02
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
}

; div by 29: 36 cycles, 20 bytes
!macro	caml_div_by_29 {
	STA temp
	LSR
	LSR
	ADC temp
	ROR
	ADC temp
	ROR
	LSR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
	LSR
}

; div by 30: 24 cycles, 13 bytes
!macro	caml_div_by_30 {
	LSR
	STA temp
	LSR
	LSR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
}

; div by 31: 26 cycles, 14 bytes
!macro	caml_div_by_31 {
	STA temp
	LSR
	LSR
	LSR
	LSR
	LSR
	ADC temp
	ROR
	LSR
	LSR
	LSR
	LSR
}

; div by 32: 10 cycles, 5 bytes
!macro	caml_div_by_32 {
	LSR
	LSR
	LSR
	LSR
	LSR
}


;; ------------------------------------------------------------------------------
;; Division and remainder by any constant k, 2 <= k <= 255, by the restoring
;; method: the quotient of an 8 bit number has at most NB = 8 - int(log2(k))
;; bits, and each of them is found by comparing the dividend with k * 2^i, from
;; the highest bit: if A >= k * 2^i, then A -= k * 2^i and the bit is 1.
;; The comparison leaves its result in the carry, which is rolled into the
;; quotient (the last bit needs no subtraction).

!macro caml_nbits ~.nb, .k {            ;number of bits of the quotient
  !if .k >= 128 { !set .nb = 1
  } elif .k >= 64 { !set .nb = 2
  } elif .k >= 32 { !set .nb = 3
  } elif .k >= 16 { !set .nb = 4
  } elif .k >= 8 { !set .nb = 5
  } elif .k >= 4 { !set .nb = 6
  } else { !set .nb = 7 }
}

;; Decision trees for A := A / k when k > 32 (the quotient q has at most 7 values:
;; q = 255 DIV k, the macro caml_div_treeQ is for k * Q <= 255 < k * (Q + 1)).
;; Each node is "cmp # m * k : bcs/bcc", the leaves are "lda # q" or, for two
;; consecutive values, "cmp # (q + 1) * k : lda # q : adc # 0" (tya : rol for q = 0).
;; The split points, the order of the branches and the final jumps (bcc/bcs when the
;; carry is known, else jmp) were chosen by a program minimizing the worst-case
;; cycles, then the bytes. They need Y = 0 (tya) and the decimal flag clear.
;; The restoring method (3 + 11 (NB - 1) + 7 cycles) and the Horner-like routines
;; above (a brute-force search with up to one adc #m found nothing faster for
;; k >= 32) are slower.
!macro caml_div_tree1 .k {                     ;A := A / k, k * 1 <= 255 < k * 2: 6 cycles, 4 bytes
        cmp # .k
        tya
        rol
}
!macro caml_div_tree2 .k {                     ;A := A / k, k * 2 <= 255 < k * 3: 11 cycles, 12 bytes
        cmp # 2 * .k
        bcc .b1
        lda # 2
        bcs .d1
.b1
        cmp # .k
        tya
        rol
.d1
}
!macro caml_div_tree3 .k {                     ;A := A / k, k * 3 <= 255 < k * 4: 13 cycles, 16 bytes
        cmp # 2 * .k
        bcs .b1
        cmp # .k
        tya
        rol
        bcc .d1
.b1
        cmp # 3 * .k
        lda # 2
        adc # 0
.d1
}
!macro caml_div_tree4 .k {                     ;A := A / k, k * 4 <= 255 < k * 5: 16 cycles, 24 bytes
        cmp # 2 * .k
        bcs .b1
        cmp # .k
        tya
        rol
        bcc .d1
.b1
        cmp # 3 * .k
        bcs .b2
        lda # 2
        bcc .d2
.b2
        cmp # 4 * .k
        lda # 3
        adc # 0
.d2
.d1
}
!macro caml_div_tree5 .k {                     ;A := A / k, k * 5 <= 255 < k * 6: 18 cycles, 28 bytes
        cmp # 2 * .k
        bcs .b1
        cmp # .k
        tya
        rol
        bcc .d1
.b1
        cmp # 4 * .k
        bcs .b2
        cmp # 3 * .k
        lda # 2
        adc # 0
        bcc .d2
.b2
        cmp # 5 * .k
        lda # 4
        adc # 0
.d2
.d1
}
!macro caml_div_tree6 .k {                     ;A := A / k, k * 6 <= 255 < k * 7: 18 cycles, 36 bytes
        cmp # 4 * .k
        bcc .b1
        cmp # 5 * .k
        bcs .b2
        lda # 4
        bcc .d2
.b2
        cmp # 6 * .k
        lda # 5
        adc # 0
.d2
        bcc .d1
.b1
        cmp # 2 * .k
        bcs .b3
        cmp # .k
        tya
        rol
        bcc .d3
.b3
        cmp # 3 * .k
        lda # 2
        adc # 0
.d3
.d1
}
!macro caml_div_tree7 .k {                     ;A := A / k, k * 7 <= 255 < k * 8: 20 cycles, 40 bytes
        cmp # 4 * .k
        bcs .b1
        cmp # 2 * .k
        bcs .b2
        cmp # .k
        tya
        rol
        bcc .d2
.b2
        cmp # 3 * .k
        lda # 2
        adc # 0
.d2
        bcc .d1
.b1
        cmp # 6 * .k
        bcs .b3
        cmp # 5 * .k
        lda # 4
        adc # 0
        bcc .d3
.b3
        cmp # 7 * .k
        lda # 6
        adc # 0
.d3
.d1
}

!macro caml_rem_bits .k {               ;A := A mod k
  +caml_nbits ~.nb, .k
  !for .i, .nb - 1, 0 {
        cmp # .k * (2 ^ .i)
        bcc +
        sbc # .k * (2 ^ .i)
+
  }
}
