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
;;                       NUMBER FORMATTING FOR PRINTF
;; -----------------------------------------------------------------------------
;; Primitives used by Printf. The digits of the
;; floating point numbers are produced by the BASIC ROM (DIV10, INT, MUL10...),
;; the results are built at $0100 and turned into a string by
;; caml_string_from_0100 (in stdlib_strings.asm).

!zone caml_FORMAT {

;; fmt_hex flags n -> string
;;   flags = 0: octal, 1: hexadecimal with the letters of the (unshifted)
;;   PETSCII "a".."f", 2: with the shifted ones ("A".."F").
;;   n is treated as a 15 bit pattern (so -1 gives 7fff), no prefix, no
;;   padding, at least one digit.
!ifdef caml_PRIM__caml_nonstd_fmt_hex {
caml_nonstd_fmt_hex
@VAL    = TMP                           ;(16 bit) value still to convert
  !if caml_BE = 0 {
        LDY # 1
        LDA (SP),Y                      ;n, hi byte
        LSR                             ;drop the tag bit:
        STA @VAL + 1                    ; VAL := tagged(n) >> 1 = n & $7FFF
        DEY
        LDA (SP),Y
        ROR
        STA @VAL
        LDA ACCU                        ;low byte of the tagged flags
        LSR                             ;A := flags
  } else {
        LDY # 0
        LDA (SP),Y                      ;n, 1st byte
        LSR                             ;drop the tag bit:
        STA @VAL + 1                    ; VAL := n & $7FFF
        INY
        LDA (SP),Y
        STA @VAL
        LDA ACCU + 1                    ;A := flags
  }
        BNE @hex
        LDA # 3                         ;octal: 3 bits per digit
        STA @bits
        LDA # 7
        STA @mask
        BNE @conv                       ;BNE = JMP
@hex    TAX                             ;X := 1 or 2
        LDA # 4                         ;hexadecimal: 4 bits per digit
        STA @bits
        LDA # 15
        STA @mask
        LDA @lbase - 1,X                ;letters base for flags 1, 2
        STA @letter
@conv   LDX # 0                         ;X := number of digits so far
@next   LDA @VAL                        ;next digit, least significant first,
        AND @mask                       ; stored at $0120,X
        CMP # 10
        BCC @dig
        ADC @letter                     ;(C = 1): letter = $41 or $C1 + d - 10
        BNE @put                        ;BNE = JMP
@dig    ORA # $30
@put    STA $0120,X
        INX
        LDY @bits
-       LSR @VAL + 1                    ;VAL := VAL >> bits
        ROR @VAL
        DEY
        BNE -
        LDA @VAL
        ORA @VAL + 1
        BNE @next                       ;until no more digits
        LDY # 0                         ;copy the digits reversed to $0100
-       DEX
        LDA $0120,X
        STA $0100,Y
        INY
        TXA
        BNE -
        STA $0100,Y                     ;final 0 (A = 0)
        JMP caml_string_from_0100
@lbase  !byte $41 - 11, $C1 - 11        ;value to add with C = 1
@bits   !byte 0
@mask   !byte 0
@letter !byte 0
}

;; fmt_float prec x -> string
;;   x with prec decimal digits and no exponent, like printf "%.<prec>f";
;;   0 <= prec <= 9 (prec is not checked). The number x*10^prec, rounded to an
;;   integer, must be less than 2^32: the digits are got with DIV10 and INT,
;;   exactly. If not (and for inf and nan) the result is the empty string.
!ifdef caml_PRIM__caml_nonstd_fmt_float {
caml_nonstd_fmt_float
        LDY # 0
        LDA (SP),Y
        STA caml_float_loadFAC__addr
        INY
        LDA (SP),Y
        STA caml_float_loadFAC__addr + 1
  !if caml_BE = 0 {
        LDA ACCU
        LSR                             ;prec
        JSR caml_fmt_float_0100
  } else {
        LDA ACCU + 1                    ;prec
        JSR caml_fmt_float_0100
  }
        JMP caml_string_from_0100
}

;; The same for the float whose address is in caml_float_loadFAC__addr, with
;; .A = prec: the result is at $0100, ended by a 0 (RTS); on exit
;; Y = index of that final 0 (the length of the string), NOT 0.
!ifdef caml_AUX__caml_fmt_float_0100 {
caml_fmt_float_0100
        STA @p
        JSR caml_float_loadFAC          ;FAC := x, .A = flag byte
        BEQ @normal
@empty  LDA # 0                         ;inf, nan or too big: empty string
        STA $0100
        RTS
@normal LDA C64_FACSGN
        AND # $80
        STA @neg                        ;$80 if x < 0
        LDA # 0
        STA C64_FACSGN                  ;FAC := |x|
        LDA @p
        STA @cnt
@scale  BEQ @round                      ;FAC := |x| * 10^prec; the test of
        LDA C64_FACEXP                  ; the size avoids the BASIC overflow
        CMP # $A1
        BCS @empty                      ;|x| * 10^k >= 2^32
        +caml_JSR_BASROM C64_MUL10
        DEC @cnt
        JMP @scale
@round  +caml_JSR_BASROM C64_FADDH      ;FAC := INT(FAC + 0.5)
        +caml_JSR_BASROM C64_INT
        LDA C64_FACEXP
        CMP # $A1
        BCS @empty
        LDX # 0                         ;X := number of digits so far
        STX @n
        TAY
        BEQ @pad                        ;FAC = 0: no digits (padded below)
@digit  LDX # <@x                       ;x := FAC
        LDY # >@x
        +caml_JSR_BASROM C64_MOVMF
        +caml_JSR_BASROM C64_DIV10      ;q := INT(x / 10)
        +caml_JSR_BASROM C64_INT
        LDX # <@q
        LDY # >@q
        +caml_JSR_BASROM C64_MOVMF
        +caml_JSR_BASROM C64_MUL10      ;FAC := x - 10 * q = last digit
        LDA # <@x
        LDY # >@x
        +caml_JSR_BASROM C64_FSUB
        +caml_JSR_BASROM C64_FACINX     ;.Y := digit
        TYA
        ORA # $30
        LDX @n
        STA $0120,X                     ;digits are stored reversed
        INX
        STX @n
        LDA # <@q                       ;FAC := q
        LDY # >@q
        +caml_JSR_BASROM C64_MOVFM
        LDA C64_FACEXP
        BNE @digit                      ;until q = 0
        LDX @n
@pad    LDA @p                          ;at least prec + 1 digits, so that
        CLC                             ; there is an integer digit: "0.05"
        ADC # 1
        STA @cnt
        LDA # $30
-       CPX @cnt
        BCS @out
        STA $0120,X
        INX
        BNE -                           ;BNE = JMP
@out    LDY # 0                         ;compose the string at $0100
        LDA @neg
        BPL @nosign
        LDA # $2D                       ;'-'
        STA $0100,Y
        INY
@nosign DEX                             ;next digit, most significant first
        LDA $0120,X
        STA $0100,Y
        INY
        CPX @p                          ;just put the units digit?
        BNE @nodot
        LDA @p
        BEQ @nodot                      ;prec = 0: no decimal point
        LDA # $2E                       ;'.'
        STA $0100,Y
        INY
@nodot  TXA
        BNE @nosign
        STA $0100,Y                     ;final 0 (A = 0)
        RTS
@p      !byte 0
@neg    !byte 0
@cnt    !byte 0
@n      !byte 0
;; Operands of the BASIC ROM routines (FSUB, MOVFM read them, MOVMF writes them).
;; They must not be in the code area: if it overlaps the BASIC ROM, the ROM
;; routines would read the ROM instead of our data.  Page 1 is used instead
;; (as for the digits at $0120 and the result at $0100, which does not reach
;; $0110 before x and q are no longer needed).
@x      = $0110                         ;5 bytes
@q      = $0115                         ;5 bytes
}

;; fmt_float_conv flag kind prec x -> string
;;   %f, %g, %G and %F of Printf. flag: 0 none, 1 '+', 2 ' '; kind is the
;;   constructor of float_kind_conv (Float_f = 0, Float_g = 3, Float_G = 4,
;;   Float_F = 5; the others raise Invalid_argument); prec < 0 is 6, and is
;;   used by %f only, 0 <= prec <= 100. The result is:
;;   %f   as fmt_float (the digits after the 9th are 0); if it gives the empty
;;        string (a big number, inf or nan), as %g;
;;   %g   as string_of_float, but without the final '.' ("3." -> "3");
;;   %F   as string_of_float, but with "infinity" and "neg_infinity".
;;   The flag '+' or ' ' is put before the numbers which do not begin with '-'.
!ifdef caml_PRIM__caml_nonstd_fmt_float_conv {
caml_nonstd_fmt_float_conv
  !if caml_BE = 0 {
        LDA ACCU
        LSR
        STA @flag
        LDY # 0
        LDA (SP),Y
        LSR
        STA @kind
        LDY # 2
        LDA (SP),Y                      ;prec, lo byte
        STA @p
        INY
        LDA (SP),Y                      ;hi byte
        BMI @dflt                       ;negative: default precision, 6
        BNE @bad                        ;prec >= 128
        LDA @p
        CMP # 2 * 100 + 2
        BCS @bad                        ;prec > 100
        LSR @p                          ;p := prec
        JMP @go
  } else {
        LDA ACCU + 1
        STA @flag
        LDY # 1
        LDA (SP),Y
        STA @kind
        LDY # 3
        LDA (SP),Y                      ;prec, 2nd byte
        STA @p
        DEY
        LDA (SP),Y                      ;1st byte
        TAX
        INY                             ;Y := 3
        TXA
        BMI @dflt                       ;negative: default precision, 6
        CMP # 1
        BNE @bad                        ;prec >= 256
        LDA @p
        CMP # 101
        BCS @bad                        ;prec > 100
        JMP @go
  }
@bad    +caml_raise Invalid_argument, "Printf: precision too large"
@dflt   LDA # 6
        STA @p
@go     INY
        LDA (SP),Y                      ;x
        STA caml_float_loadFAC__addr
        INY
        LDA (SP),Y
        STA caml_float_loadFAC__addr + 1
        LDA @kind
        BEQ @f
        CMP # 3                         ;g
        BEQ @g
        CMP # 4                         ;G
        BEQ @g
        CMP # 5                         ;F
        BEQ @F
        +caml_raise Invalid_argument, "Printf: unsupported conversion"
@F      JSR caml_str_float_0100
        LDX # 0                         ;"inf" or "-inf": X := 0 or 1
        LDA $0100
        CMP # '-'
        BNE +
        INX
+       LDA $0100,X
        CMP @tab + 4                    ;first char of "infinity"
        BNE @fin
        CPX # 1
        BEQ +
        LDX # 4                         ;"infinity"
        BNE @cp
+       LDX # 0                         ;"neg_infinity"
@cp     LDY # 0
-       LDA @tab,X
        STA $0100,Y
        BEQ @fin
        INX
        INY
        BNE -                           ;BNE=JMP
@f      LDA @p
        CMP # 10
        BCC +
        LDA # 9
+       JSR caml_fmt_float_0100
        LDA $0100
        BNE @more
@g      JSR caml_str_float_0100
        LDX # $FF                       ;remove the final '.'
-       INX
        LDA $0100,X
        BNE -
        LDA $00FF,X                     ;(X > 0)
        CMP # '.'
        BNE @fin
        LDA # 0
        STA $00FF,X
        BEQ @fin                        ;BEQ=JMP
@more   LDA @p                          ;prec > 9: add the missing 0s
        SEC
        SBC # 9
        BCC @fin
        BEQ @fin
        TAY                             ;Y := number of 0s
        LDX # $FF
-       INX
        LDA $0100,X
        BNE -
        LDA # '0'
-       STA $0100,X
        INX
        DEY
        BNE -
        TYA
        STA $0100,X                     ;final 0 (Y = 0)
@fin    LDA @flag
        BEQ @end
        LDA $0100
        CMP # '-'
        BEQ @end
        LDX # $FF                       ;make room for the '+' or ' '
-       INX
        LDA $0100,X
        BNE -
-       LDA $0100,X                     ;(the final 0 too)
        STA $0101,X
        DEX
        BPL -
        LDA # '+'
        LDY @flag
        DEY
        BEQ +
        LDA # ' '
+       STA $0100
@end    JMP caml_string_from_0100
@flag   !byte 0
@kind   !byte 0
@p      !byte 0
@tab    !text "neg"                     ;"infinity" is @tab + 4
        !byte $A4                       ;the "_" of PETSCII (as bcamlppx)
        !text "infinity", 0
}

;; fmt_pad padty width str -> string
;;   Printf's fix_padding: str padded with spaces (or zeros) up to |width|
;;   characters. padty = 0 (Left): padding after the text; 1 (Right): before;
;;   2 (Zeros): zeros before the text, but after a sign (+, - or space) or
;;   after the "0x"/"0X" prefix. A negative width means Left with |width|.
;;   If |width| <= length(str) the result is str itself. The result is at most
;;   509 characters long (else Invalid_argument).
!ifdef caml_PRIM__caml_nonstd_fmt_pad {
caml_nonstd_fmt_pad
@R      = TMP                           ;source pointer
@W      = TMP + 2                       ;destination pointer
@WD     = TMP + 4                       ;width
@LEN    = TMP + 6                       ;length of the string
@PT     = TMP + 8                       ;padty
@N      = TMP + 10                      ;characters still to fill
@D      = TMP + 12                      ;offset of the text in the result
  !if caml_BE = 0 {
        LDA ACCU
        LSR
        STA @PT                         ;Int_val(padty)
        LDY # 0
        LDA (SP),Y
        STA @WD
        INY
        LDA (SP),Y
        STA @WD + 1
        CMP # $80
        ROR @WD + 1
        ROR @WD                         ;WD := Int_val(width), 16 bits signed
  } else {
        LDA ACCU + 1
        STA @PT                         ;Int_val(padty)
        LDY # 0
        LDA (SP),Y
        CMP # $80
        ROR
        STA @WD + 1
        INY
        LDA (SP),Y
        STA @WD                         ;WD := Int_val(width), 16 bits signed
  }
        BIT @WD + 1
        BPL +
        LDA # 0
        STA @PT                         ;negative width: Left justified,
        SEC                             ; with the absolute value
        SBC @WD
        STA @WD
        LDA # 0
        SBC @WD + 1
        STA @WD + 1
+       LDY # 2
        LDA (SP),Y
        STA ACCU
        INY
        LDA (SP),Y
        STA ACCU + 1                    ;ACCU := str (a valid root)
        LDY # 0
        JSR caml_string_length_yx
        STY @LEN
        STX @LEN + 1
        LDA @LEN
        CMP @WD
        LDA @LEN + 1
        SBC @WD + 1
        BCC +                           ;len < width: pad
        RTS                             ;else the result is str
+       LDA @WD + 1                     ;width <= 509 ($01FD)?
        CMP # 2
        BCS @error
        CMP # 1
        BCC +
        LDA @WD
        CMP # $FE
        BCC +
@error  +caml_raise Invalid_argument, "String.create"
+       LDA @WD + 1
        LSR
        LDA @WD
        ROR
        TAX
        INX                             ;X := width / 2 + 1 words
        LDA # String_tag
        JSR caml_alloc                  ;BLK := the result; ACCU still valid
        LDA BLK
        STA @W
        LDA BLK + 1
        STA @W + 1
        LDA @WD
        STA @N
        LDA @WD + 1
        STA @N + 1
        LDA # ' '                       ;fill the result with the padding
        LDX @PT                         ; character
        CPX # 2
        BNE +
        LDA # '0'
+       TAX                             ;(Y = 0)
-       LDA @N
        ORA @N + 1
        BEQ @filled
        TXA
        STA (@W),Y
        INC @W
        BNE +
        INC @W + 1
+       LDA @N
        BNE +
        DEC @N + 1
+       DEC @N
        JMP -
@filled LDA # 0                         ;padding of the string block
        STA (@W),Y
        LDA @WD
        LSR
        BCS +                           ;odd width: that was the last byte
        INC @W
        BNE ++
        INC @W + 1
++      LDA # 1
        STA (@W),Y
+       LDA ACCU                        ;(ACCU is updated if a GC happened)
        STA @R
        LDA ACCU + 1
        STA @R + 1
        SEC
        LDA @WD
        SBC @LEN
        STA @D
        LDA @WD + 1
        SBC @LEN + 1
        STA @D + 1                      ;D := width - len (Right)
        LDA @PT
        BEQ @left
        CMP # 2
        BNE @go                         ;Right
        LDA @LEN                        ;Zeros
        ORA @LEN + 1
        BEQ @go                         ;empty string
        LDA (@R),Y
        CMP # '+'
        BEQ @sign
        CMP # '-'
        BEQ @sign
        CMP # ' '
        BEQ @sign
        CMP # '0'
        BNE @go
        LDA @LEN + 1                    ;"0x" or "0X" (PETSCII 88 and 216):
        BNE +
        LDA @LEN
        CMP # 2
        BCC @go
+       LDY # 1
        LDA (@R),Y
        CMP # 88
        BEQ @prefix
        CMP # 216
        BNE @go
@prefix STA (BLK),Y                     ;result[1] := x or X; skip "0x"
        LDX # 2
        BNE @skip                       ;BNE = JMP
@sign   LDY # 0
        STA (BLK),Y                     ;result[0] := the sign; skip it
        LDX # 1
@skip   LDY # 0
-       INC @R
        BNE +
        INC @R + 1
+       INC @D
        BNE +
        INC @D + 1
+       LDA @LEN
        BNE +
        DEC @LEN + 1
+       DEC @LEN
        DEX
        BNE -
        BEQ @go                         ;BEQ = JMP
@left   STA @D                          ;(A = 0)
        STA @D + 1
@go     CLC                             ;W := BLK + D: where the text goes
        LDA BLK
        ADC @D
        STA @W
        LDA BLK + 1
        ADC @D + 1
        STA @W + 1
        LDY # 0
-       LDA @LEN                        ;copy the text
        ORA @LEN + 1
        BEQ @done
        LDA (@R),Y
        STA (@W),Y
        INC @R
        BNE +
        INC @R + 1
+       INC @W
        BNE +
        INC @W + 1
+       LDA @LEN
        BNE +
        DEC @LEN + 1
+       DEC @LEN
        JMP -
@done   JMP caml_load_newblk
}

;; fmt_int conv prec n -> string
;;   Printf's convert_int followed by fix_int_precision: the integer n (15 bits)
;;   as text, according to conv (the index of the constructor of int_conv:
;;   0 d, 1 +d, 2 " "d, 3 i, 4 +i, 5 " "i, 6 x, 7 #x, 8 X, 9 #X, 10 o, 11 #o,
;;   12 u), with at least prec digits (prec < 0: no minimum; the zeros go after
;;   the sign or the "0x" prefix). x, X, o and u show n as a 15 bit pattern, as
;;   fmt_hex does. Other conversions (13..15: #d #i #u) raise Invalid_argument.
!ifdef caml_PRIM__caml_nonstd_fmt_int {
caml_nonstd_fmt_int
@V      = TMP                           ;the value
@PR     = TMP + 2                       ;precision
@CV     = TMP + 4                       ;conversion
@MODE   = TMP + 5                       ;0: decimal, 3: octal, 4: hexadecimal
@LB     = TMP + 6                       ;letter base for the hexadecimal digits
@PRE    = TMP + 7                       ;characters of the prefix: 0, 1 or 2
@SGN    = TMP + 8                       ;the sign, or the x of "0x"
@ND     = TMP + 9                       ;number of digits
@Z      = TMP + 10                      ;zeros to add
@W      = TMP + 12                      ;write pointer
@L      = TMP + 14                      ;length of the result
  !if caml_BE = 0 {
        LDA ACCU
        LSR
        STA @CV
        CMP # 13
  } else {
        LDA ACCU + 1
        STA @CV
        CMP # 13
  }
        BCC +
        +caml_raise Invalid_argument, "Printf: unsupported conversion"
+       LDY # 0
  !if caml_BE = 0 {
        LDA (SP),Y
        STA @PR
        INY
        LDA (SP),Y
        STA @PR + 1
        CMP # $80
        ROR @PR + 1
        ROR @PR                         ;PR := Int_val(prec), 16 bits signed
        INY
        LDA (SP),Y
        STA @V
        INY
        LDA (SP),Y
        STA @V + 1
        CMP # $80
        ROR @V + 1
        ROR @V                          ;V := Int_val(n)
  } else {
        LDA (SP),Y
        CMP # $80
        ROR
        STA @PR + 1
        INY
        LDA (SP),Y
        STA @PR                         ;PR := Int_val(prec), 16 bits signed
        INY
        LDA (SP),Y
        CMP # $80
        ROR
        STA @V + 1
        INY
        LDA (SP),Y
        STA @V                          ;V := Int_val(n)
  }
        LDA # 0
        STA @PRE
        STA @MODE
        LDA @CV
        CMP # 12
        BEQ @unsgn
        CMP # 6
        BCS @based
        CMP # 3                         ;d, i, +d, +i, " "d, " "i
        BCC +
        SBC # 3                         ;(C = 1)
+       TAX                             ;X := 0, 1, 2: no sign, '+', ' '
        BIT @V + 1
        BPL @pos
        SEC                             ;V < 0: V := -V and the sign is '-'
        LDA # 0
        SBC @V
        STA @V
        LDA # 0
        SBC @V + 1
        STA @V + 1
        LDA # '-'
        BNE @sign                       ;BNE = JMP
@pos    LDA # '+'
        CPX # 1
        BEQ @sign
        LDA # ' '
        CPX # 2
        BNE @digits
@sign   STA @SGN
        LDA # 1
        STA @PRE
        BNE @digits                     ;BNE = JMP
@unsgn  LDA @V + 1                      ;u: decimal, 15 bit pattern
        AND # $7F
        STA @V + 1
        JMP @digits
@based  LDX # 54                        ;lowercase letters: 65 = 10 + 54 + 1
        CMP # 8
        BCC +
        LDX # 182                       ;uppercase letters: 193
+       STX @LB
        LDX # 4                         ;hexadecimal: 4 bits per digit
        CMP # 10
        BCC +
        LDX # 3                         ;octal: 3 bits per digit
+       STX @MODE
        LDA @V + 1
        AND # $7F
        STA @V + 1                      ;15 bit pattern
@digits LDX # 0                         ;X := number of digits so far; they are
@next   LDA @MODE                       ; stored at $0120, least significant first
        BNE @bits
        LDA # 0                         ;decimal: V := V / 10, A := V mod 10
        LDY # 16
-       ASL @V
        ROL @V + 1
        ROL
        CMP # 10
        BCC +
        SBC # 10
        INC @V
+       DEY
        BNE -
        ORA # '0'
        BNE @put                        ;BNE = JMP
@bits   LDA @V
        AND # 15
        LDY @MODE
        CPY # 3
        BNE +
        AND # 7
+       CMP # 10
        BCC +
        ADC @LB                         ;(C = 1)
        BNE @put                        ;BNE = JMP
+       ORA # '0'
@put    STA $0120,X
        INX
        LDY @MODE
        BEQ @more
-       LSR @V + 1                      ;V := V >> MODE
        ROR @V
        DEY
        BNE -
@more   LDA @V
        ORA @V + 1
        BNE @next
        STX @ND
        LDA @CV                         ;#x, #X, #o: a prefix if n <> 0
        CMP # 7
        BEQ @hash
        CMP # 9
        BEQ @hash
        CMP # 11
        BNE @lens
@hash   CPX # 1
        BNE @pre
        LDA $0120
        CMP # '0'
        BEQ @lens                       ;a single digit 0: no prefix
@pre    LDA @CV
        CMP # 11
        BNE +
        LDA # '0'                       ;octal: one more digit, a 0
        STA $0120,X
        INX
        STX @ND
        BNE @lens                       ;BNE = JMP
+       LDX # 88                        ;"0x"  (88 = PETSCII x)
        CMP # 7
        BEQ +
        LDX # 216                       ;"0X"  (216 = PETSCII X)
+       STX @SGN
        LDA # 2
        STA @PRE
@lens   LDA # 0                         ;Z := max(PR - ND, 0) if PR >= 0
        STA @Z
        STA @Z + 1
        BIT @PR + 1
        BMI +
        SEC
        LDA @PR
        SBC @ND
        TAX
        LDA @PR + 1
        SBC # 0
        BCC +                           ;PR < ND
        STA @Z + 1
        STX @Z
+       LDA @PRE                        ;L := PRE + ND + Z
        CLC
        ADC @ND
        STA @L
        LDA # 0
        STA @L + 1
        CLC
        LDA @L
        ADC @Z
        STA @L
        LDA @L + 1
        ADC @Z + 1
        STA @L + 1
        CMP # 2                         ;L <= 509 ($01FD)?
        BCS @error
        CMP # 1
        BCC +
        LDA @L
        CMP # $FE
        BCC +
@error  +caml_raise Invalid_argument, "String.create"
+       LDA @L + 1
        LSR
        LDA @L
        ROR
        TAX
        INX                             ;X := L / 2 + 1 words
        LDA # String_tag
        JSR caml_alloc                  ;BLK := the result
        LDA BLK
        STA @W
        LDA BLK + 1
        STA @W + 1
        LDY # 0
        LDA @PRE
        BEQ @zeros
        CMP # 2
        BNE +
        LDA # '0'
        JSR @emit
+       LDA @SGN
        JSR @emit
@zeros  LDA @Z
        ORA @Z + 1
        BEQ @dig
        LDA # '0'
        JSR @emit
        LDA @Z
        BNE +
        DEC @Z + 1
+       DEC @Z
        JMP @zeros
@dig    LDX @ND
-       DEX                             ;the digits, most significant first
        LDA $0120,X
        JSR @emit
        CPX # 0
        BNE -
        LDA # 0                         ;padding of the string block
        STA (@W),Y
        LDA @L
        LSR
        BCS @done                       ;odd length: that was the last byte
        INC @W
        BNE +
        INC @W + 1
+       LDA # 1
        STA (@W),Y
@done   JMP caml_load_newblk
@emit   STA (@W),Y                      ;put A and advance (X and Y are kept)
        INC @W
        BNE +
        INC @W + 1
+       RTS
}

} ;!zone caml_FORMAT
