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
;;                                   RANDOM
;; -----------------------------------------------------------------------------

;; Fast 16-bit Xorshift, based on the algorithm published by George Marsaglia
;; "Xorshift RNGs", Journal of Statistical Software 8(14), 2003.
;;
;; Original implementation; the triplet (7, 9, 8) has a full period, verified by
;; enumeration. Since GCD(2^16 - 1, 2^16) = 1, the total guaranteed period is
;; 2^32 - 2^16 (~4.29E9).
;;
;; The result is a 15-bit OCaml integer, whose least significant 8 bits are
;; taken from the low byte of s2:s1 + s3:s0 and the remaining 7 bits from its high
;; byte (discarding the most significant bit).

!zone caml_RANDOM {
	
!ifdef caml_PRIM__caml_nonstd_random_int {
caml_nonstd_random_int
        ;; 1) Advance 16-bit Weyl sequence: s3:s0 += $9E37
        CLC
caml_nonstd_random_int__s0 = * + 1
        LDA # $00                       ;SMC: LDA s0 (Weyl low byte)
        ADC # $37
        STA caml_nonstd_random_int__s0
        STA TMP                         ;scratch: new s0
caml_nonstd_random_int__s3 = * + 1
        LDA # $00                       ;SMC: LDA s3 (Weyl high byte)
        ADC # $9E
        STA caml_nonstd_random_int__s3
        STA TMP + 1                     ;scratch: new s3
        ;; 2) Advance 16-bit Xorshift (7, 9, 8) on s2:s1 [non-0 default: (0:1)]
        ;; 2a) s2:s1 ^= s2:s1 << 7  (computed as (s2:s1 << 8) >> 1)
caml_nonstd_random_int__s2 = * + 1
        LDA # $00                       ;SMC: LDA s2 (Xorshift hi byte)
        LSR                             ;C = bit 0 of s2
caml_nonstd_random_int__s1 = * + 1
        LDA # $01                       ;SMC: LDA s1 (Xorshift lo byte, non-0)
        TAX                             ;save old s1
        ROR                             ;A = (s1 >> 1) | (bit 0 of s2 << 7)
        EOR caml_nonstd_random_int__s2
        STA caml_nonstd_random_int__s2   ;s2 ^= (s1 >> 1) | (bit 0 of s2 << 7)

        TXA                             ;restore old s1
        LSR                             ;C = bit 0 of s1
        LDA # $00
        ROR                             ;A = (bit 0 of s1 << 7)
        EOR caml_nonstd_random_int__s1
        STA caml_nonstd_random_int__s1   ;s1 ^= (bit 0 of s1 << 7)
        ;; 2b) s2:s1 ^= s2:s1 >> 9  (computed as (s2:s1 >> 8) >> 1)
        LDA caml_nonstd_random_int__s2
        LSR                             ;A = s2 >> 1
        EOR caml_nonstd_random_int__s1
        STA caml_nonstd_random_int__s1   ;s1 ^= (s2 >> 1)
        ;; 2c) s2:s1 ^= s2:s1 << 8
        EOR caml_nonstd_random_int__s2
        STA caml_nonstd_random_int__s2   ;s2 ^= new s1
        TAX                             ;X = new s2
        ;; 3) Non-linear output mix: s2:s1 + s3:s0
        LDA caml_nonstd_random_int__s1
        CLC
        ADC TMP
        STA TMP
        TXA
        ADC TMP + 1
        TAX                             ;sum = X:TMP
        ;; 4) The 15-bit OCaml integer is X6..X0:TMP:1
        LDA TMP
        SEC
        ROL
        STA ACCU
        TXA
        ROL
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_random_self_init {
caml_nonstd_random_self_init
        ;; ARG0 is (), returned as is
        LDA C64_TIME + 2                ;Use the jiffy clock and the
        STA caml_nonstd_random_int__s0   ;current raster line no. to
        EOR C64_VIC_RASTER              ;generate a "random" seed
        STA caml_nonstd_random_int__s1
-       ASL                             ;"random" delay
        BNE -
        LDA caml_nonstd_random_int__s0
        EOR C64_VIC_RASTER
        STA caml_nonstd_random_int__s2
-       LSR                             ;"random" delay
        BNE -
        LDA C64_VIC_RASTER
        STA caml_nonstd_random_int__s3
        ;; Ensure 16-bit Xorshift state s2:s1 is never all-zero
        LDA caml_nonstd_random_int__s1
        ORA caml_nonstd_random_int__s2
        BNE +
        INC caml_nonstd_random_int__s1
+       RTS
}

!ifdef caml_PRIM__caml_nonstd_random_set_state {
caml_nonstd_random_set_state
        ;; ARG0 is a 4-char string: the bytes s0, s1, s2, s3
        LDY #3
        LDA (ACCU),Y
        STA caml_nonstd_random_int__s3
        DEY
        LDA (ACCU),Y
        STA caml_nonstd_random_int__s2
        DEY
        LDA (ACCU),Y
        STA caml_nonstd_random_int__s1
        DEY
        LDA (ACCU),Y
        STA caml_nonstd_random_int__s0
        ;; Ensure 16-bit Xorshift state s2:s1 is never all-zero
        LDA caml_nonstd_random_int__s1
        ORA caml_nonstd_random_int__s2
        BNE +
        INC caml_nonstd_random_int__s1
+       STY ACCU + 1                    ;Y is 0 here
        LDA #<Val_unit
        STA ACCU
        RTS
}

!ifdef caml_PRIM__caml_nonstd_random_get_state {
caml_nonstd_random_get_state
        ;; return a 4-char string: the bytes s0, s1, s2, s3
        LDX # 3
        LDA # String_tag
        JSR caml_alloc
        LDY # 5
        LDA # 1                         ;OCaml string padding \001
        STA (BLK),Y
        DEY
        LDA # 0                         ;OCaml string padding \000
        STA (BLK),Y
        DEY
        LDA caml_nonstd_random_int__s3
        STA (BLK),Y
        DEY
        LDA caml_nonstd_random_int__s2
        STA (BLK),Y
        DEY
        LDA caml_nonstd_random_int__s1
        STA (BLK),Y
        DEY
        LDA caml_nonstd_random_int__s0
        STA (BLK),Y
        JMP caml_load_newblk   
}
}       ;; !zone caml_RANDOM
