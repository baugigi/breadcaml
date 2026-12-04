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
;;                                  STRINGS
;; -----------------------------------------------------------------------------

!zone caml_STRINGS {

!ifdef caml_PRIM__caml_string_of_bytes {
caml_string_of_bytes = caml_bytes_of_string
}
!ifdef caml_PRIM__caml_bytes_of_string {
caml_bytes_of_string
        DEY
        DEC ACCU + 1
        LDA (ACCU),Y
        TAX
        INC ACCU + 1
        LDA # String_tag
        JSR caml_alloc
        TXA
        ASL
        TAY
        JSR caml_blkcpy
        JMP caml_load_newblk
}

!ifdef caml_PRIM__caml_nonstd_ascii_to_petscii {
caml_nonstd_ascii_to_petscii
        ;; string -> string: copy of ACCU in which each ASCII letter and '_'
        ;; is converted to PETSCII with caml_ascii_to_petscii (loader.asm),
        ;; the same conversion used to print the name of an uncaught exception.
        ;; The padding bytes of the string (0 or 1) are not affected.
        DEY
        DEC ACCU + 1
        LDA (ACCU),Y                    ;X := block size, in words
        TAX
        INC ACCU + 1
        LDA # String_tag
        JSR caml_alloc                  ;BLK := new string, Y = 0
        LDA ACCU                        ;TMP: source, TMP+2: destination
        STA TMP
        LDA ACCU + 1
        STA TMP + 1
        LDA BLK
        STA TMP + 2
        LDA BLK + 1
        STA TMP + 3
-       LDA (TMP),Y
        JSR caml_ascii_to_petscii
        STA (TMP + 2),Y
        INY
        LDA (TMP),Y
        JSR caml_ascii_to_petscii
        STA (TMP + 2),Y
        INY
        BNE +
        INC TMP + 1                     ;next page
        INC TMP + 3
+       DEX
        BNE -
        LDY # 0
        JMP caml_load_newblk
}

!ifdef caml_PRIM__caml_create_bytes {
caml_create_bytes = caml_create_string
}
!ifdef caml_PRIM__caml_create_string {
caml_create_string
        ;; ACCU = length
        ;; alloc a new block for a string of given length (max 509)
  !if caml_BE = 0 {
        LDA ACCU
        STA TMP
        LDA ACCU + 1                    ;load >length
        LSR                             ;
        ROR TMP                         ;A:TMP := Int_val(lenght)
        LSR
        BNE +++                         ;A>0 => len > max, raise exn.
        ROR TMP                         ;TMP :=  Int_val(lenght) / 2
  } else {
        LDA ACCU
        LSR                             ;A := >Int_val(length)
        LSR                             ;A>0 => len > max, raise exn.
        BNE +++
        LDA ACCU + 1                    ;length, low byte
        ROR                             ;A := Int_val(lenght) / 2
        STA TMP
  }
        PHP                             ;save carry (remainder)
        LDX TMP                         ;X := block size, in words
        INX                             ;take into account Ocaml padding
        BEQ ++                          ;Exception if size > 255
        LDA # String_tag                ;load tag
        JSR caml_alloc                  ;allocate block
        JSR caml_load_newblk            ;ACCU := address of new block
        DEX                             ;Compute the padding bytes:
        TXA                             ;A := size - 1
        ASL                             ;A := 2 * size - 2
        BCC +
        INC BLK + 1
+       TAY                             ;BLK+.Y = address of last word
        LDA # 0
        PLP                             ;reload .C flag
        BCS +                           ;string length is odd?
        STA (BLK),Y                     ;no: padding = "\000\001"
        LDA # 1
+       INY                             ;yes: padding = "\000"
        STA (BLK),Y
        LDY # 0
        RTS
++      PLP
+++     +caml_raise Invalid_argument, "String.create"
}

!ifdef caml_PRIM__caml_ml_bytes_length {
caml_ml_bytes_length = caml_ml_string_length
}
!ifdef caml_PRIM__caml_ml_string_length {
caml_ml_string_length
        ;; ACCU = string
        ;; return the string length (0 to 509)
        JSR caml_string_length_yx       ;TMP, TMP + 1 := len
  !if caml_BE = 0 {
        TYA
        SEC
        ROL
        STA ACCU
        TXA
        ROL
        STA ACCU + 1                    ;ACCU := Val_int(len)
  } else {
        STY ACCU + 1
        TXA
        ASL
        ORA # 1
        STA ACCU                        ;ACCU := Val_int(len)
  }
        LDY # 0
        RTS
}

!ifdef caml_PRIM__caml_bytes_get {
caml_bytes_get = caml_string_get
}
!ifdef caml_PRIM__caml_string_get {
caml_string_get
        ;; ACCU=string, SP[0]=index
        ;; return string[index]
        JSR caml_string_index_y
        LDA (ACCU),Y                    ;get char
  !if caml_BE = 0 {
        SEC
        ROL
        STA ACCU
        LDA # 0
        TAY                             ;.Y := 0
        ROL
        STA ACCU + 1                    ;ACCU := Val_char(char)
  } else {
        STA ACCU + 1
        LDA # 1
        STA ACCU                        ;ACCU := Val_char(char) = [1][char]
        LDY # 0
  }
        RTS
}

!ifdef caml_PRIM__caml_bytes_set {
caml_bytes_set = caml_string_set
}
!ifdef caml_PRIM__caml_string_set {
caml_string_set
        ;; ACCU=string, SP[0]=index, SP[1]=newval
        ;; string.[index]<-newval; return: ()
;       TMP                             ; used by caml_string_index_y
;       TMP + 1                         ; used by caml_string_index_y
@CHAR   = TMP + 2
  !if caml_BE = 0 {
        LDY # 3
        LDA (SP),Y                      ; get newval, hi
        DEY
        LSR
        LDA (SP),Y                      ; get newval, lo
        ROR
  } else {
        LDY # 3
        LDA (SP),Y                      ; get newval, char_val
  }
        STA @CHAR                       ; save char_val(newval)
        JSR caml_string_index_y         ; Y := index
        LDA @CHAR
        STA (ACCU),Y                    ; modify string in place
        LDY # <Val_unit
        STY ACCU
        DEY
        STY ACCU + 1                    ; return ()
        RTS
}

!ifdef caml_PRIM__caml_fill_bytes {
caml_fill_bytes = caml_fill_string
}
!ifdef caml_PRIM__caml_fill_string {
caml_fill_string
        ;; ACCU = string, SP[0]=ofs, SP[1]=num, SP[2]=char
        ;; for num times, string.[i]<-char starting from i=ofs; return: ()
        ;; (unsafe, args are checked in Bytes module)

        ;; TMP + 1 <- int_val(num)
  !if caml_BE = 0 {
        LDY # 3
        LDA (SP),Y
        LSR
        STA TMP + 1
        DEY
        LDA (SP),Y
        ROR
  } else {
        LDY # 2
        LDA (SP),Y
        LSR
        STA TMP + 1
        INY
        LDA (SP),Y
  }
        BNE +
        CMP TMP + 1
        BEQ ++                          ;num = 0, nothing to do
+       STA TMP
        ;; ACCU <- ACCU + int_val(pos)
  !if caml_BE = 0 {
        DEY
        LDA (SP),Y
        LSR
        TAX
        DEY
        LDA (SP),Y
        ROR
  } else {
        LDY # 0
        LDA (SP),Y
        LSR
        TAX
        INY
        LDA (SP),Y
  }
        CLC
        ADC ACCU
        STA ACCU
        TXA
        ADC ACCU + 1
        STA ACCU + 1
        ;; A <- int_val(char)
  !if caml_BE = 0 {
        LDY # 5
        LDA (SP),Y
        LSR
        DEY
        LDA (SP),Y
        ROR
  } else {
        LDY # 5
        LDA (SP),Y
  }
        ;; start substitution
        LDY # 0
        LDX TMP
--      STA (ACCU),Y                    ;modify string in place
        DEX
        BEQ +
-       INY
        BNE --
        INC ACCU + 1
        JMP --
+       CPX TMP + 1
        BEQ ++
        DEC TMP + 1
        JMP -
++      LDY # <Val_unit
        STY ACCU
        DEY
        STY ACCU + 1                    ;return ()
        RTS
}

!ifdef caml_PRIM__caml_blit_bytes {
caml_blit_bytes = caml_blit_string
}
!ifdef caml_PRIM__caml_blit_string {
caml_blit_string
        ;; ACCU=src, SP[0]=sofs SP[1]=dst, SP[2]=dofs, SP[3]=len
        ;; copies len consecutive bytes, starting from src.[sofs], to dst.[dofs]
        ;; source and destination intervals may overlap.
        ;; (unsafe, args are checked in Bytes module)
@FROM   = TMP
@TO     = TMP + 2
@SIZE   = TMP + 4
  !if caml_BE = 0 {
        LDY # 7
        LDA (SP),Y                      ; >len
        LSR
        STA @SIZE + 1                   ; SIZE + 1 := >int_val(len)
        DEY
        LDA (SP),Y                      ; <len
        ROR
        STA @SIZE                       ; SIZE := <int_val(len)
        DEY
        LDA (SP),Y                      ; >dofs
        LSR
        STA @TO + 1                     ; TO := >int_val(dofs)
        DEY
        LDA (SP),Y                      ; <dofs
        ROR
        STA @TO                         ; TO := <int_val(dofs)
        DEY
  } else {
        LDY # 6
        LDA (SP),Y                      ; 1st byte of len
        LSR
        STA @SIZE + 1                   ; SIZE + 1 := >int_val(len)
        INY
        LDA (SP),Y                      ; 2nd byte of len
        STA @SIZE                       ; SIZE := <int_val(len)
        LDY # 4
        LDA (SP),Y                      ; 1st byte of dofs
        LSR
        STA @TO + 1                     ; TO := >int_val(dofs)
        INY
        LDA (SP),Y                      ; 2nd byte of dofs
        STA @TO                         ; TO := <int_val(dofs)
        LDY # 3
  }
        LDA (SP),Y                      ; >dst
        TAX
        DEY
        LDA (SP),Y                      ; <dst
        CLC
        ADC @TO
        STA @TO                         ; TO := <(dst + int_val(dofs))
        TXA
        ADC @TO + 1
        STA @TO + 1                     ; TO + 1:= >(dst+int_val(dofs))
  !if caml_BE = 0 {
        DEY
        LDA (SP),Y                      ; >sofs
        LSR
        TAX
        DEY
        LDA (SP),Y                      ; <soft
        ROR
  } else {
        LDY # 0
        LDA (SP),Y                      ; 1st byte of sofs
        LSR
        TAX
        INY
        LDA (SP),Y                      ; 2nd byte of sofs
  }
        CLC
        ADC ACCU
        STA @FROM                       ; FROM := <(src + int_val(sofs))
        TAY
        TXA
        ADC ACCU + 1
        STA @FROM + 1                   ; FROM+1 := >(src+int_val(sofs))
        JSR caml_memcpy                 ; ok, even if src & dest overlap
        LDY # <Val_unit
        STY ACCU
        DEY
        STY ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_nonstd_string_of_float {
caml_nonstd_string_of_float
        ;; Stdlib.string_of_float
        LDA ACCU
        LDX ACCU + 1
        STA caml_float_loadFAC__addr
        STX caml_float_loadFAC__addr + 1
        JSR caml_str_float_0100
        JMP caml_string_from_0100
}

;; The same for the float whose address is in caml_float_loadFAC__addr: the
;; result is at $0100, ended by a 0 (RTS); on exit Y = index of that final
;; 0 (the length of the string), NOT 0. Also used by fmt_float_conv.
!ifdef caml_AUX__caml_str_float_0100 {
caml_str_float_0100
        ;; Convert a float to string with the BASIC FOUT routine (9 significant
        ;; digits max), then make the result look like the one of OCaml:
        ;; - the leading space of the positive numbers is removed;
        ;; - a '0' is put before a leading '.' (" .5" -> "0.5", "-.5" -> "-0.5");
        ;; - a '.' is appended if the string has only digits and an optional
        ;;   '-' ("3" -> "3."); "1.5", "1e+10", "inf", "-inf" and "nan" are
        ;;   left as they are.
        ;; The exponent letter that FOUT writes, $45, is already the 'e' of
        ;; BreadCaml (PETSCII lowercase), as in the literal "1e+10".
        JSR caml_float_loadFAC          ;.A = flag byte
        BEQ @fin
        LDX # 0                         ;Special value: copy "-inf", "inf" or
        CMP # Fl_ninf                   ; "nan" to $0100 instead of calling
        BEQ @cp                         ; FOUT.
        INX
        CMP # Fl_pinf
        BEQ @cp
        LDX # @nan - @strs
@cp     LDY # 0
-       LDA @strs,X
        STA $0100,Y
        BEQ @len                        ;(copy the final 0 too)
        INX
        INY
        BNE -                           ;BNE=JMP
@fin    LDA $47                         ;WARNING: FOUT OVERWRITES $47
        PHA                             ;save it
        +caml_JSR_BASROM C64_FOUT       ;0-terminated string in $0100
        PLA                             ;restore $47 value
        STA $47
@len    LDX # 0                         ;X := source index
        LDA $0100
        CMP # ' '
        BNE @neg
        INX                             ;skip the leading space
        LDA $0101
        CMP # '.'
        BNE @move
        LDA # '0'                       ;" .5": the space becomes the 0
        STA $0100
        DEX                             ;("0.5": nothing to skip)
        BEQ @move                       ;BEQ=JMP
@neg    CMP # '-'
        BNE @move
        LDA $0101
        CMP # '.'
        BNE @move
        LDY # 0                         ;"-.5": insert a 0 after the '-',
-       INY                             ;moving up the rest, final 0 included
        LDA $0100,Y
        BNE -
        INY
-       LDA $00FF,Y                     ;($00FF is free: the loop stops at 2)
        STA $0100,Y
        DEY
        CPY # 2
        BCS -
        LDA # '0'
        STA $0101
@move   LDY # 0                         ;Y := destination index
        STY TMP                         ;TMP := 0: only digits and '-' so far
-       LDA $0100,X                     ;One loop does it all: move the string
        BEQ @end                        ; down on the leading space, and look
        STA $0100,Y                     ; for any other char than digits and
        INX                             ; '-' (a '.', an 'e', "inf", "nan").
        INY
        CMP # '-'
        BEQ -
        SEC
        SBC # '0'
        CMP # 10
        BCC -
        STY TMP                         ;found one (Y > 0): no '.' needed
        BNE -                           ;BNE=JMP
@end    LDA TMP
        BNE +
        LDA # '.'                       ;digits only: append a '.'
        STA $0100,Y
        INY
+       LDA # 0                         ;(re)write the final 0
        STA $0100,Y
        RTS
@strs   !text "-inf", 0                 ;"inf" is @strs + 1
@nan    !text "nan", 0
}

!ifdef caml_PRIM__caml_nonstd_string_of_int {
caml_nonstd_string_of_int
        ;; Stdlib.string_of_int
        ;; Convert an int to string: a '-' for negative numbers, followed by 5
        ;; digits max and no non-significative zeroes.
@DGT    = TMP
@SKIPZ  = TMP + 1
        LDA # String_tag                ;Max len is 4 words:
        LDX # 4                         ;|'-','1'|'6','3'|'8','3'|\0,\1|
        JSR caml_alloc                  ;Allocate string, addr in BLK
  !if caml_BE = 0 {
        BIT ACCU + 1
        BPL +
        SEC                             ;If value is negative,
        LDA # 2                         ; negate it
        SBC ACCU
        STA ACCU
        TYA
        SBC ACCU + 1
        STA ACCU + 1
        LDA # '-'                       ; and put a '-' into the string
        STA (BLK),Y
        INY
+       LSR ACCU + 1                    ;Get rid of trailing 1
        ROR ACCU
  } else {
        LDA ACCU                        ;ACCU := the plain 16 bit value n
        CMP # $80                       ; (the bytes of the integer are in
        ROR                             ;  ACCU+1: low, ACCU: high << 1 | 1;
        TAX                             ;  no GC can occur from here on)
        LDA ACCU + 1
        STA ACCU
        STX ACCU + 1
        BIT ACCU + 1
        BPL +
        SEC                             ;If value is negative,
        TYA                             ; negate it
        SBC ACCU
        STA ACCU
        TYA
        SBC ACCU + 1
        STA ACCU + 1
        LDA # '-'                       ; and put a '-' into the string
        STA (BLK),Y
        INY
+
  }
        LDA # '0'                       ;Set SKIPZ flag to '0' (=ignore
        STA @SKIPZ                      ; all initial zeroes)
        LDX # 3                         ;For X := 3 downto 0
--      STA @DGT                        ; Init DGT to '0'
        LDA ACCU                        ; Loop for calculating DGT:
        SEC
-       SBC @lo10,X                     ;  Subtract 10^(X+1) from ACCU
        PHA
        LDA ACCU + 1
        SBC @hi10,X
        BCC +                           ; Exit loop on negative result
        STA ACCU + 1                    ;  Store result in ACCU
        PLA
        STA ACCU
        INC @DGT                        ;  Set DGT to next char digit
        BCS -                           ; BCS=JMP, Continue loop
+       PLA
        LDA @DGT
        CMP @SKIPZ                      ; If DGT='0' & SKIPZ='0'
        BEQ +                           ; then ignore current digit
        DEC @SKIPZ                      ; else stop skipping zeroes,
        STA (BLK),Y                     ;  put DGT into the string,
        INY
        LDA # '0'                       ;  set A='0' for next iteration.
+       DEX                             ; Decrement counter
        BPL --                          ;End_For
        ORA ACCU                        ;A := '0'|ACCU  (last digit)
        STA (BLK),Y
        INY
        LDA # 0                         ;Pad string with \0
        STA (BLK),Y
        INY
        TYA
        LSR                             ;Compute block size (in wo.)
        TAX
        BCC +
        LDA # 1                         ;Add \1 pad if necessary
        STA (BLK),Y
        INX                             ;size +1 for \0\1
+       LDY # 0
        JSR caml_shrink_latest_alloc    ;Shrink block to computed size
        JMP caml_load_newblk   
@lo10   !byte <10, <100, <1000, <10000
@hi10   !byte >10, >100, >1000, >10000
}

;; Bytes.escaped: a new string where the double quote, the backslash and the
;; non-printable characters are escaped as in OCaml: \", \\, \n, \t, \r, \b,
;; and \ddd (decimal code) for the other codes outside 32..126. The codes are
;; those of the PETSCII translation of the ASCII characters: the backslash is
;; 92 and the letters n, t, r, b are 78, 84, 82, 66. Raises Invalid_argument
;; if the result is longer than 509 characters.
!ifdef caml_PRIM__caml_nonstd_bytes_escaped {
caml_nonstd_bytes_escaped
@R      = TMP                           ;read pointer
@CNT    = TMP + 2                       ;characters still to read
@OUT    = TMP + 4                       ;length of the result
@W      = TMP + 6                       ;write pointer
        LDY # 0
        JSR caml_string_length_yx       ;Y:X := length of ACCU
        STY @CNT
        STX @CNT + 1
        LDA ACCU
        STA @R
        LDA ACCU + 1
        STA @R + 1
        LDA # 0
        STA @OUT
        STA @OUT + 1
@count  LDA @CNT                        ;Pass 1: compute the length
        ORA @CNT + 1
        BEQ @alloc
        LDY # 0
        LDA (@R),Y
        JSR @cost
        CLC
        ADC @OUT
        STA @OUT
        BCC +
        INC @OUT + 1
+       JSR @skip
        JMP @count
@alloc  LDA @OUT + 1                    ;result length <= 509 ($01FD)?
        CMP # 2
        BCS @error
        CMP # 1
        BCC +
        LDA @OUT
        CMP # $FE
        BCC +
@error  +caml_raise Invalid_argument, "String.create"
+       LDA @OUT + 1
        LSR
        LDA @OUT
        ROR
        TAX
        INX                             ;X := length / 2 + 1 words
        LDA # String_tag
        JSR caml_alloc                  ;BLK := new string; ACCU still valid
        LDA BLK
        STA @W
        LDA BLK + 1
        STA @W + 1
        LDA ACCU                        ;(ACCU is updated if a GC happened)
        STA @R
        LDA ACCU + 1
        STA @R + 1
        LDY # 0
        JSR caml_string_length_yx
        STY @CNT
        STX @CNT + 1
@emit   LDA @CNT                        ;Pass 2: copy and escape
        ORA @CNT + 1
        BEQ @pad
        LDY # 0
        LDA (@R),Y
        TAX                             ;X := the character
        JSR @cost
        CMP # 1
        BNE @esc
        TXA                             ;printable: as it is
        JSR @put
        JMP @next
@esc    LDA # 92                        ;every escape starts with a backslash
        JSR @put
        TXA
        LDY # 0
        CMP # 34
        BEQ @lit                        ;\" and \\: the character itself
        CMP # 92
        BEQ @lit
        LDA # 66                        ;b (backspace)
        CPX # 8
        BEQ @lit
        LDA # 84                        ;t (tab)
        CPX # 9
        BEQ @lit
        LDA # 78                        ;n (newline)
        CPX # 10
        BEQ @lit
        LDA # 82                        ;r (return)
        CPX # 13
        BEQ @lit
        TXA                             ;none: \ddd
        LDX # 47                        ;X := '0' - 1
-       INX                             ;hundreds
        SEC
        SBC # 100
        BCS -
        ADC # 100                       ;(C = 0) A := the code mod 100
        PHA
        TXA
        JSR @put
        PLA
        LDX # 47
-       INX                             ;tens
        SEC
        SBC # 10
        BCS -
        ADC # 10                        ;A := units
        PHA
        TXA
        JSR @put
        PLA
        ORA # 48                        ;'0'
@lit    JSR @put
@next   JSR @skip
        JMP @emit
@pad    LDA # 0                         ;padding, as in String.create
        STA (@W),Y
        LDA @OUT
        LSR
        BCS @done                       ;odd length: that was the last byte
        INC @W
        BNE +
        INC @W + 1
+       LDA # 1
        STA (@W),Y
@done   JMP caml_load_newblk
        ;; A := the length of the escape of the character A (1, 2 or 4)
@cost   CMP # 32
        BCC @ctl
        CMP # 127
        BCS @c4
        CMP # 34
        BEQ @c2
        CMP # 92
        BEQ @c2
        LDA # 1
        RTS
@ctl    CMP # 8
        BEQ @c2
        CMP # 9
        BEQ @c2
        CMP # 10
        BEQ @c2
        CMP # 13
        BEQ @c2
@c4     LDA # 4
        RTS
@c2     LDA # 2
        RTS
        ;; store A at the write pointer (Y = 0) and advance it
@put    STA (@W),Y
        INC @W
        BNE +
        INC @W + 1
+       RTS
        ;; next character: R := R + 1, CNT := CNT - 1
@skip   INC @R
        BNE +
        INC @R + 1
+       LDA @CNT
        BNE +
        DEC @CNT + 1
+       DEC @CNT
        RTS
}

        ;;
        ;; AUX
        ;;

!ifdef caml_AUX__caml_string_from_0100 {
caml_string_from_0100
        ;; Make a string with the characters at $0100, ended by a 0 (255 at
        ;; most): ACCU := the new string.
        LDX # $FF
-       INX                             ;count string length (except 0)
        LDA $0100,X
        BNE -                           ;(X = length when loop ends)
        LDA # 1                         ;add a final 1 for padding; it
        STA $0101,X                     ;won't be copied if len is odd
        TXA                             ;A := length
        LSR
        TAX                             ;X := length / 2
        INX                             ;X := length/2+1=blk size (wo.)
        LDA # String_tag
        LDY # 0
        JSR caml_alloc                  ;allocate the new block
        JSR caml_load_newblk            ;ACCU := new string
        TXA
        ASL
        TAY                             ;Y := 2 * size
        DEY
-       LDA $0100,Y                     ;copy string and 0/01 padding
        STA (BLK),Y                     ;to the new block
        DEY
        BNE -
        LDA $0100
        STA (BLK),Y
        RTS
}

!ifdef caml_AUX__caml_string_index_y {
caml_string_index_y
        ;; given a string in ACCU, read index from SP[0], then
        ;; set Y and ACCU+1 so that ACCU+Y = &string[index];
        ;; raise Invalid_argument if not 0<=index<length(string).
        ;; On exit: Y = low byte of index (NOT 0), ACCU+1 is incremented if
        ;; index >= 256 (the caller must undo it), X is destroyed.
  !if caml_BE = 0 {
        LDY # 1
        LDA (SP),Y                      ;get ARGh
        LSR                             ;Int_val(ARGh)
        STA TMP + 1                     ;save
        DEY
        LDA (SP),Y                      ;get ARGl
        ROR                             ;Int_val(ARGl)
        STA TMP                         ;save
  } else {
        LDY # 1
        LDA (SP),Y                      ;get ARGl = Int_val(ARGl)
        STA TMP                         ;save
        DEY
        LDA (SP),Y                      ;get ARGh
        LSR                             ;Int_val(ARGh)
        STA TMP + 1                     ;save
  }
        JSR caml_string_length_yx       ;get string length in .Y.X
        CPX TMP + 1                     ;compare hi bytes
        BCC ++                          ;.X < ARGh: error
        BNE +                           ;.X > ARGh: ok
        CPY TMP                         ;.X = ARGh: compare lo byte
        BCC ++                          ;.Y < ARGl: error
        BEQ ++                          ;.Y = ARGl: error
+       LDY TMP                         ;reload index, lo
        LDA TMP + 1
        BEQ +
        INC ACCU + 1                    ;inc ACCUh if needed
+       RTS
++      JMP caml_err_index_oob
}

!ifdef caml_AUX__caml_string_length_yx {
caml_string_length_yx
        ;; ACCU = string, Y = 0 (DEY is used to get -1)
        ;; return the string length in .Y,.X (int16, lo-hi); ACCU is preserved,
        ;; A is destroyed. NOTE: on exit Y is NOT 0 (it is the low byte).
        LDA ACCU + 1
        PHA                             ;save ACCU + 1
        DEY                             ;LDY # -1
        DEC ACCU + 1
        LDA (ACCU),Y                    ;.A := size
        INC ACCU + 1
        LDX # 0
        ASL
        TAY                             ;.Y := <(2 * size)
        BCC @minus1
        BNE +
        DEY                             ;shortcut when .Y=256
        BNE @pad                        ;bne=jmp
+       INC ACCU + 1
        INX                             ;.X := >(2 * size)
@minus1 DEY                             ;.Y := <(2 * size - 1)
        CPY # $FF
        BNE @pad
        DEC ACCU + 1
        DEX                             ;.X := >(2 * size - 1)
@pad    LDA (ACCU),Y                    ;.A := padding byte
        BEQ +
        DEY                             ;.Y := <(2 * size -1 -pad)
        CPY # $FF
        BNE +
        DEX                             ;.X := >(2 * size -1 -pad)
+       PLA
        STA ACCU + 1                    ;restore ACCU+1
        RTS
}

}      ;; !zone caml_STRINGS

