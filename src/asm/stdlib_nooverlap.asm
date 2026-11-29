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
;;                  DATA OF THE STANDARD LIBRARY ROUTINES
;; -----------------------------------------------------------------------------
;; This file is included by bcamlc/bcamlopt right after loader.asm, before the
;; program code: the data below (tables, constants, buffers and variables of
;; the routines of the stdlib_*.asm files) lie in the lowest part of the memory,
;; which never overlaps the BASIC ROM. So the BASIC ROM routines can read them
;; directly (no need to copy them to a buffer), and they are always reachable
;; with the ROM on. Each block is assembled only when the corresponding routine
;; is used (see depends.asm). The file is NOT included in stdlib.asm and NOT
;; scanned by tools/mkdepends.
;; -----------------------------------------------------------------------------

!zone caml_NOOVERLAP {

;; ------------------------------ stdlib_floats.asm ----------------------------

;; Float templates, copied by caml_float_ret_tpl, loaded as ARG/FAC by the erf
;; routines. The offsets Ft_* are defined in stdlib_floats.asm.
!ifdef caml_AUX__caml_float_ret_tpl {
caml_float_ret_tpl__tab
        !byte $00, $00, $00, $00, $00, $00      ;Ft_ZERO  0.0
        !byte $81, $00, $00, $00, $00, $00      ;Ft_ONE   1.0
        !byte $81, $80, $00, $00, $00, $00      ;Ft_M1   -1.0
        !byte $81, $49, $0F, $DA, $A2, $00      ;Ft_PIH   pi/2
        !byte $81, $C9, $0F, $DA, $A2, $00      ;Ft_NPIH -pi/2
        !byte $FF, $7F, $FF, $FF, $FF, Fl_pinf  ;Ft_PINF +infinity
        !byte $FF, $FF, $FF, $FF, $FF, Fl_ninf  ;Ft_NINF -infinity
        !byte $00, $00, $00, $00, $00, Fl_nan   ;Ft_NAN  nan
        !byte $82, $00, $00, $00, $00, $00      ;Ft_TWO  2.0
        !byte $80, $00, $00, $00, $00, $00      ;Ft_HALF 0.5
  !ifdef caml_PRIM__caml_nextafter_float {      ;must follow the table:
caml_nextafter__res                             ; template Ft_RES (scratch)
        !byte $00, $00, $00, $00, $00, $00      ;Ft_RES
  }
}

!ifdef caml_AUX__caml_float_special1 {
caml_float_special1__tab                        ;+inf    -inf    nan
        !byte Ft_NINF, Ft_PINF, Ft_NAN          ;neg
        !byte Ft_PINF, Ft_PINF, Ft_NAN          ;abs
        !byte Ft_PINF, Ft_ZERO, Ft_NAN          ;exp
        !byte Ft_PINF, Ft_M1,   Ft_NAN          ;expm1
        !byte Ft_PINF, Ft_NAN,  Ft_NAN          ;log, log1p, log10, sqrt
        !byte Ft_NAN,  Ft_NAN,  Ft_NAN          ;sin, cos, tan
        !byte Ft_PIH,  Ft_NPIH, Ft_NAN          ;atan
        !byte Ft_PINF, Ft_NINF, Ft_NAN          ;floor, ceil
        !byte Ft_ONE,  Ft_M1,   Ft_NAN          ;erf
        !byte Ft_ZERO, Ft_TWO,  Ft_NAN          ;erfc
}

!ifdef caml_AUX__caml_float_overflow {
caml_float_overflow__sp
        !byte 0
caml_float_overflow__op
        !byte Fo_NONE
}

!ifdef caml_PRIM__caml_log10_float {
caml_log10__ln10m1
        !h 7f 5e 5b d8 a9               ;(ln 10)^-1
}

!ifdef caml_PRIM__caml_nextafter_float {
caml_nextafter__x       !byte 0, 0, 0, 0, 0, 0  ;copy of x: 5 bytes + flag
caml_nextafter__y       !byte 0, 0, 0, 0, 0, 0  ;copy of y
}

;; erf, erfc: ROM POLY tables (degree, then degree + 1 coefficients, highest
;; first), the sign of the argument and the float buffers z, t, p, each of 5
;; bytes + the flag byte (finite).
!ifdef caml_AUX__caml_erf {
caml_erf__tab
        !byte 9                                  ;degree
        !byte $7E, $2E, $F9, $45, $7C                ;c9 = +0.17087277
        !byte $80, $D2, $78, $91, $8C                ;c8 = -0.82215223
        !byte $81, $3E, $87, $B0, $23                ;c7 = +1.48851587
        !byte $81, $91, $4E, $5D, $30                ;c6 = -1.13520398
        !byte $7F, $0E, $C7, $CB, $B1                ;c5 = +0.27886807
        !byte $7E, $BE, $C2, $4C, $15                ;c4 = -0.18628806
        !byte $7D, $46, $36, $C8, $BF                ;c3 = +0.09678418
        !byte $7F, $3F, $88, $FB, $3C                ;c2 = +0.37409196
        !byte $81, $00, $00, $C6, $A4                ;c1 = +1.00002368
        !byte $81, $A1, $FC, $4E, $04                ;c0 = -1.26551223
caml_erf__sertab
        !byte 7                                  ;degree in x^2
        !byte $70, $FA, $69, $2E, $1F                ;x^14: -0.0000149257
        !byte $73, $7C, $D1, $93, $7D                ;x^12: +0.0001205533
        !byte $76, $E0, $16, $DA, $00                ;x^10: -0.0008548327
        !byte $79, $2B, $2D, $E6, $87                ;x^8: +0.0052239776
        !byte $7B, $DC, $16, $71, $89                ;x^6: -0.0268661706
        !byte $7D, $67, $17, $90, $D0                ;x^4: +0.1128379167
        !byte $7F, $C0, $93, $A3, $58                ;x^2: -0.3761263890
        !byte $81, $10, $6E, $BA, $82                ;x^0: +1.1283791671
caml_erf__sgn   !byte 0                 ;sign byte of the argument
caml_erf__z     !byte 0, 0, 0, 0, 0, 0
caml_erf__t     !byte 0, 0, 0, 0, 0, 0
caml_erf__p     !byte 0, 0, 0, 0, 0, 0
}

;; ------------------------------ stdlib_integers.asm --------------------------

;; Custom operations (compare, hash) of Int32 and Int64
!ifdef caml_AUX__caml_i_custom {
!align $01, $00
caml_i_custom
caml_i_custom__int32
        !word caml_int32_compare, caml_int32_hash
caml_i_custom__int64
        !word caml_int64_compare, caml_int64_hash
}

;; ------------------------------ stdlib_obj.asm -------------------------------

caml_OOID
        !word Val_zero                  ; init value for OOID

} ;zone caml_NOOVERLAP
