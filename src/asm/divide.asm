;; Unsigned 8-bit division by a constant, 2..32 by Omegamatrix (caml_div_by_2 ...
;; caml_div_by_32), then caml_div_bits and caml_rem_bits for any k in 2..255
;; (the restoring method, by comparisons with k * 2^i).
;; Included by the compiler right after nooverlap.asm: only macros, no code.
;; Input: .A = dividend; output: .A = quotient (caml_rem_bits: the remainder).
;; They use the zero-page byte `temp` (defined in codegen.asm) and require
;; Y = 0. Used by SMDIVK and SMREMK (-O kdiv-smint), see caml_div_k in
;; codegen.asm for the choice of the fastest combination for each k.
;; ------------------------------------------------------------------------------
; Unsigned Integer Division Routines
; by Omegamatrix


!macro	caml_div_by_2 {			;Divide by 2	;1 byte, 2 cycles
	lsr
}

!macro	caml_div_by_3 {			;Divide by 3	;18 bytes, 30 cycles
	sta temp
	lsr
	adc #21
	lsr
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
}

!macro	caml_div_by_4 {			;Divide by 4	;2 bytes, 4 cycles
	lsr
	lsr
}

!macro	caml_div_by_5 {			;Divide by 5	;18 bytes, 30 cycles
	sta temp
	lsr
	adc #13
	adc temp
	ror
	lsr
	lsr
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
}

!macro	caml_div_by_6 {			;Divide by 6	;17 bytes, 30 cycles
	lsr
	sta temp
	lsr
	lsr
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
}
	
!macro	caml_div_by_7 {			;Divide by 7	;15 bytes, 27 cycles
	sta temp
	lsr
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
}

!macro	caml_div_by_8 {			;Divide by 8	;3 bytes, 6 cycles
	lsr
	lsr
	lsr
}

!macro	caml_div_by_9 {			;Divide by 9	;17 bytes, 30 cycles
	sta temp
	lsr
	lsr
	lsr
	adc temp
	ror
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
	lsr
}

!macro	caml_div_by_10 {			;Divide by 10	;17 bytes, 30 cycles
	lsr
	sta temp
	lsr
	adc temp
	ror
	lsr
	lsr
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
}

!macro	caml_div_by_11 {			;Divide by 11	;20 bytes, 35 cycles
	sta temp
	lsr
	lsr
	adc temp
	ror
	adc temp
	ror
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
}

!macro	caml_div_by_12 {			;Divide by 12	;17 bytes, 30 cycles
	lsr
	lsr
	sta temp
	lsr
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
}

!macro	caml_div_by_13 {			; Divide by 13	;21 bytes, 37 cycles
	sta temp
	lsr
	adc temp
	ror
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
	clc
	adc temp
	ror
	lsr
	lsr
	lsr
}

!macro	caml_div_by_14 {			;Divide by 14	;16 bytes, 29 cycles
	sta temp
	lsr
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
}

!macro	caml_div_by_15 {			;Divide by 15	;14 bytes, 24 cycles
	sta temp
	lsr
	adc #4
	lsr
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
}

!macro	caml_div_by_16 {			;Divide by 16	;4 bytes, 8 cycles
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_17 {			;Divide by 17	;18 bytes, 30 cycles
	sta temp
	lsr
	adc temp
	ror
	adc temp
	ror
	adc temp
	ror
	adc #0
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_18 {			;Divide by 18	;18 bytes, 32 cycles
	sta temp
	lsr
	lsr
	lsr
	adc temp
	ror
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_19 {			;Divide by 19	;17 bytes, 30 cycles
	sta temp
	lsr
	adc temp
	ror
	lsr
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_20 {			;Divide by 20	;18 bytes, 32 cycles
	lsr
	lsr
	sta temp
	lsr
	adc temp
	ror
	lsr
	lsr
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
}

!macro	caml_div_by_21 {			;Divide by 21	;20 bytes, 36 cycles
	sta temp
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_22 {			;Divide by 22	;21 bytes, 34 cycles
	lsr
	cmp #33
	adc #0
	sta temp
	lsr
	adc temp
	ror
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
}

!macro	caml_div_by_23 {			;Divide by 23	;19 bytes, 34 cycles
	sta temp
	lsr
	lsr
	lsr
	adc temp
	ror
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_24 {			;Divide by 24	;15 bytes, 27 cycles
	lsr
	lsr
	lsr
	sta  temp
	lsr
	lsr
	adc  temp
	ror
	lsr
	adc  temp
	ror
	lsr
}

!macro	caml_div_by_25 {			;Divide by 25	;16 bytes, 29 cycles
	sta temp
	lsr
	lsr
	lsr
	adc temp
	ror
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_26 {			;Divide by 26	;21 bytes, 37 cycles
	lsr
	sta temp
	lsr
	adc temp
	ror
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
}

!macro	caml_div_by_27 {			;Divide by 27	;15 bytes, 27 cycles
	sta temp
	lsr
	adc temp
	ror
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_28 {			;Divide by 28	;14 bytes, 24 cycles
	lsr
	lsr
	sta temp
	lsr
	adc #2
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
}

!macro	caml_div_by_29 {			;Divide by 29	;20 bytes, 36 cycles
	sta temp
	lsr
	lsr
	adc temp
	ror
	adc temp
	ror
	lsr
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_30 {			;Divide by 30	;14 bytes, 26 cycles
	sta temp
	lsr
	lsr
	lsr
	lsr
	sec
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_31 {			;Divide by 31	;14 bytes, 26 cycles
	sta temp
	lsr
	lsr
	lsr
	lsr
	lsr
	adc temp
	ror
	lsr
	lsr
	lsr
	lsr
}

!macro	caml_div_by_32 {			;Divide by 32	;5 bytes, 10 cycles
	lsr
	lsr
	lsr
	lsr
	lsr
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

!macro caml_div_bits .k {               ;A := A / k; Y = 0
  +caml_nbits ~.nb, .k
  !if .nb = 1 {                         ;;6 cycles, 4 bytes: 128 <= k
        cmp # .k                        ;C := (A >= k)
        tya
        rol                             ;A := C
  } else {                              ;;3 + 11 (NB - 1) + 7 cycles
        sty temp                        ;temp := 0, the quotient
    !for .i, .nb - 1, 1 {
        cmp # .k * (2 ^ .i)
        bcc +
        sbc # .k * (2 ^ .i)
+       rol temp
    }
        cmp # .k
        lda temp
        rol
  }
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
