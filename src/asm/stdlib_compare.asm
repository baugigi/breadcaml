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
;;                                COMPARISONS
;; -----------------------------------------------------------------------------

!zone caml_COMPARISONS {

.dummy = $1234                          ;dummy address for SMC

.V1     = ACCU                          ;word, 1st argument
.V2     = TMP                           ;word, 2nd argument
.SAVESP = TMP + 2                       ;word, SP backup
.CMP    = TMP + 4                       ;byte, result/temp
.COMPARE= TMP + 5                       ;byte, total ordering flag

.LESS    = %10000000			;operator bitmasks
.GREATER = %00000010
.EQUAL   = %00000001
.UNORD   = %00000100                    ;unordered (nan): floats only

        ;;
        ;; int
        ;;

!ifdef caml_PRIM__caml_int_compare {
caml_int_compare
  !if caml_BE = 0 {
        LDA ACCU + 1
        SEC
        INY
        SBC (SP),Y
        BVC +
        BPL @y0_m1
        BMI @y0_p1
+       BMI @y0_m1
        BNE @y0_p1
        DEY
        LDA ACCU
        CMP (SP),Y
        BCC @m1
        BNE caml_return_one
        BEQ caml_return_zero
@y0_p1  DEY
        BEQ caml_return_one     	;BEQ=JMP
@y0_m1  DEY
  } else {                              ;1st byte (signed) then 2nd byte
        LDA ACCU
        SEC
        SBC (SP),Y
        BVC +
        BPL @m1
        BMI @p1
+       BMI @m1
        BNE @p1
        INY
        LDA ACCU + 1
        CMP (SP),Y
        BCC @y1_m1
        BNE @y1_p1
        DEY
        BEQ caml_return_zero            ;BEQ=JMP
@y1_p1  DEY
@p1     JMP caml_return_one
@y1_m1  DEY
  }
@m1	LDA # -1
        STA ACCU
        STA ACCU + 1
        RTS
}

        ;;
        ;; float
        ;;

!ifdef caml_PRIM__caml_float_compare {
caml_float_compare
        JSR caml_compare_identity_setV2
        BEQ caml_return_zero            ;(compare nan nan = 0: total ordering)
        LDA # 1
        STA .COMPARE                    ;total ordering: nan < -inf < x < inf
        JSR caml_compare_val_double_tag
        JMP caml_cmp_res
}

        ;;
        ;; bytes/string
        ;;

!ifdef caml_PRIM__caml_string_equal {
caml_string_equal
        LDA # .EQUAL
        BNE caml_scmp
}

!ifdef caml_PRIM__caml_string_notequal {
caml_string_notequal
        LDA # .LESS | .GREATER
        BNE caml_scmp
}

!ifdef caml_PRIM__caml_string_lessthan {
caml_string_lessthan
        LDA # .LESS
        BNE caml_scmp
}

!ifdef caml_PRIM__caml_string_greaterequal {
caml_string_greaterequal
        LDA # .GREATER | .EQUAL
        BNE caml_scmp
}

!ifdef caml_PRIM__caml_string_lessequal {
caml_string_lessequal
        LDA # .LESS | .EQUAL
        BNE caml_scmp
}

!ifdef caml_PRIM__caml_string_greaterthan {
caml_string_greaterthan
        LDA # .GREATER
        BNE caml_scmp
}

!ifdef caml_PRIM__caml_string_compare {
caml_string_compare
        JSR caml_compare_identity_setV2
        BEQ caml_return_zero
        JSR caml_compare_val_string_tag
        JMP caml_cmp_res
}

!ifdef caml_PRIM__caml_bytes_equal {
caml_bytes_equal = caml_string_equal
}
!ifdef caml_PRIM__caml_bytes_notequal {
caml_bytes_notequal = caml_string_notequal
}
!ifdef caml_PRIM__caml_bytes_lessthan {
caml_bytes_lessthan = caml_string_lessthan
}
!ifdef caml_PRIM__caml_bytes_greaterequal {
caml_bytes_greaterequal = caml_string_greaterequal
}
!ifdef caml_PRIM__caml_bytes_lessequal {
caml_bytes_lessequal = caml_string_lessequal
}
!ifdef caml_PRIM__caml_bytes_greaterthan {
caml_bytes_greaterthan = caml_string_greaterthan
}
!ifdef caml_PRIM__caml_bytes_compare {
caml_bytes_compare = caml_string_compare
}

        ;;
        ;; comparison results
        ;;

!ifdef  caml_AUX__caml_return_true {
caml_return_true
  !if caml_BE = 0 {
        STY ACCU + 1
        LDA # <Val_true
        STA ACCU
  } else {
        LDA # 1
        STA ACCU
        STA ACCU + 1
  }
        RTS
}

!ifdef  caml_AUX__caml_return_false {
caml_return_false
        STY ACCU + 1
        LDA # <Val_false
        STA ACCU
        RTS
}

!ifdef  caml_AUX__caml_return_zero {
caml_return_zero = caml_return_false
}
!ifdef  caml_AUX__caml_return_one {
caml_return_one = caml_return_true
}

        ;;
        ;; polymorphic comparisons
        ;;

!ifdef caml_PRIM__caml_equal {
caml_equal
        JSR caml_compare_val
        BNE caml_return_false
        BEQ caml_return_true
}

!ifdef caml_PRIM__caml_notequal {
caml_notequal
        JSR caml_compare_val
        BNE caml_return_true
        BEQ caml_return_false
}

!ifdef caml_PRIM__caml_lessthan {
caml_lessthan
        JSR caml_compare_val
        BPL caml_return_false
        BMI caml_return_true
}

!ifdef caml_PRIM__caml_greaterequal {
caml_greaterequal
        JSR caml_compare_val
        BMI caml_return_false
        CMP # 2                         ;2 = unordered (nan)
        BCC caml_return_true
        BCS caml_return_false
}

!ifdef caml_PRIM__caml_lessequal {
caml_lessequal
        JSR caml_compare_val
        BMI caml_return_true
        BEQ caml_return_true
        BPL caml_return_false
}

!ifdef caml_PRIM__caml_greaterthan {
caml_greaterthan
        JSR caml_compare_val
        BMI caml_return_false
        BEQ caml_return_false
        CMP # 2                         ;2 = unordered (nan)
        BCC caml_return_true
        BCS caml_return_false
}

!ifdef caml_PRIM__caml_compare {
caml_compare
        INY                             ;set .COMPARE=1
        JSR caml_compare_val
        ;; FALLTHROUGH caml_cmp_res
}

!ifdef  caml_AUX__caml_cmp_res {
caml_cmp_res
        BMI +
        BEQ caml_return_zero
        BPL caml_return_one
+       LDA # -1
        STA ACCU
        STA ACCU + 1
        RTS
}

!ifdef caml_AUX__caml_scmp {
caml_scmp                               ;{A = mask}
        STA caml_cmp__mask
        JSR caml_compare_identity_setV2
        BNE @diff
        LDA # 0                         ;identical strings: A := 0 (equal)
        JMP caml_cmp
@diff   JSR caml_compare_val_string_tag
        JMP caml_cmp
}

!ifdef caml_AUX__caml_fcmp {
caml_fcmp                               ;{A = mask}
        STA caml_cmp__mask
        LDA (SP),Y                      ;.V2 := SP[0] (no shortcut if v1 == v2:
        STA .V2                         ; nan <> nan)
        INY
        LDA (SP),Y
        STA .V2 + 1
        LDA # 0
        STA .COMPARE                    ;partial ordering: nan is unordered
        JSR caml_compare_val_double_tag
        ;; FALLTHROUGH caml_cmp
}

!ifdef caml_AUX__caml_cmp {
caml_cmp
        TAX                             ;A = -1, 0, 1 or 2 (unordered)
        INX
        LDA .res,X
caml_cmp__mask = * + 1
        AND # <.dummy                   ;SMC: AND #mask
        BNE caml_return_true
        BEQ caml_return_false
.res    !byte .LESS, .EQUAL, .GREATER, .UNORD
}

        ;;
        ;; float comparison operators (kept next to caml_fcmp: BNE range)
        ;;

!ifdef caml_PRIM__caml_eq_float {
caml_eq_float
        LDA # .EQUAL
        BNE caml_fcmp
}

!ifdef caml_PRIM__caml_neq_float {
caml_neq_float
        LDA # .LESS | .GREATER | .UNORD ;(x <> nan is true)
        BNE caml_fcmp
}

!ifdef caml_PRIM__caml_le_float {
caml_le_float
        LDA # .LESS | .EQUAL
        BNE caml_fcmp
}

!ifdef caml_PRIM__caml_lt_float {
caml_lt_float
        LDA # .LESS
        BNE caml_fcmp
}

!ifdef caml_PRIM__caml_ge_float {
caml_ge_float
        LDA # .GREATER | .EQUAL
        BNE caml_fcmp
}

!ifdef caml_PRIM__caml_gt_float {
caml_gt_float
        LDA # .GREATER
        BNE caml_fcmp
}

!ifdef caml_AUX__caml_compare_identity_setV2 {
caml_compare_identity_setV2
        ;; check if ACCU == SP[0] (physical identity)
        ;; yes: return Z = 1
        ;; no:  return Z = 0, .V2 = SP[0]
        LDA (SP),Y
        TAX
        INY
        LDA (SP),Y
        DEY
        CPX .V1
        BNE +
        CMP .V1 + 1
        BNE +
        RTS
+       STX .V2
        STA .V2 + 1
        RTS
}

!ifdef caml_AUX__caml_compare_val {
caml_compare_val
        ;; Compare values in ACCU and SP[0].
        ;; PREREQUISITE: Y <> 0 if called by caml_compare, Y = 0 otherwise.
        ;; Result: A </=/> 0 according to the OCaml semantics of compare.
        ;; Status byte is set according to A.
        STY .COMPARE                    ;Y <> 0 iif called by caml_compare
        LDY # 0
        LDA SP
        STA .SAVESP
        LDA SP + 1
        STA .SAVESP + 1
        LDA (SP),Y
        STA .V2
        INY
        LDA (SP),Y
        STA .V2 + 1
.loop   LDY # 0
        STY .CMP
  !if caml_BE = 0 {
        LDA .V1 + 1
        LDX .V1
        CPX .V2
        BEQ .eq_tst
        SBC .V2 + 1
  } else {                              ;ints: the 2nd byte is the least sign.
        LDA .V1 + 1
        CMP .V2 + 1
        BEQ .eq_tst
        LDX .V1                         ;X := 1st byte (see .int_or_block)
        LDA .V1
        SBC .V2
  }
.neq    BVC +                           ;(signed) v1<v2 iif V xor N = 1
        EOR # $80
+       BMI +
        INC .CMP                        ;v1 > v2 => CMP := 1
        BNE .int_or_block               ;bne=jmp
+       DEC .CMP                        ;v1 < v2 => CMP := -1
        BNE .int_or_block               ;bne=jmp
.eq_tst
  !if caml_BE = 0 {
        SBC .V2 + 1
  } else {
        LDX .V1
        LDA .V1
        SBC .V2
  }
        BNE .neq
        CMP .COMPARE                    ;v1==v2; called by caml_compare?
        BEQ .int_or_block               ;no: go deep, maybe raise exn :(
        JMP .next_item                  ;yes: speed up, go to next_item
.int_or_block
        TXA
        BIT caml_is_block
        BEQ .v1_block
        LDA .V2
        BIT caml_is_block
        BEQ .v1_int_v2_block
        LDA .CMP
        JMP .return_or_next
.v1_int_v2_block
        LDY # -2
        DEC .V2 + 1
        LDA (.V2),Y                     ;A := Tag(v2)
        INC .V2 + 1
        CMP # Forward_tag               ;check for special cases
        BEQ .v2_forward
        LDA # -1
        JMP .return                     ;int < block => RETURN LESS
.v2_forward
        LDY # 1
        LDA (.V2),Y                     ;v2 := Field(v2,0)
        TAX
        DEY
        LDA (.V2),Y
        STX .V2 + 1
        STA .V2
        JMP .loop                       ;continue
.v1_block
        LDA .V2
        BIT caml_is_block
        BEQ .v1_block_v2_block
        LDY # -2                        ;v1:block, v2:int
        DEC .V1 + 1
        LDA (.V1),Y                     ;A := Tag(v1)
        INC .V1 + 1
        CMP # Forward_tag               ;check for special cases
        BEQ .v1_forward
        LDA # 1
        JMP .return                     ;block > int => RETURN GREATER
.v1_forward
        LDY # 1
        LDA (.V1),Y                     ;v1 := Field(v1,0)
        TAX
        DEY
        LDA (.V1),Y
        STX .V1 + 1
        STA .V1
        JMP .loop                       ;continue
.v1_block_v2_block
        LDY # -2
        DEC .V1 + 1
        DEC .V2 + 1
        LDA (.V2),Y
        TAX                             ;X := Tag_v2
        LDA (.V1),Y                     ;A := Tag_v1
        INC .V1 + 1
        INC .V2 + 1
        CMP # Forward_tag
        BEQ .v1_forward                 ;jump if Tag_v1=Forward_tag
        CPX # Forward_tag
        BNE +
        JMP .v2_forward                 ;jump if Tag_v2=Forward_tag
+       STX .CMP
        SEC
        SBC .CMP                        ;C = (Tag_v1 >= Tag_v2): UNSIGNED
        BEQ .switch_on_tag              ;Tag_v1=Tag_v2 =>choose routine
        LDA # -1                        ;LDA doesn't alter C
        BCC +                           ;Tag_v1 < Tag_v2 => RETURN LESS
        LDA # 1                         ;Tag_v1 > Tag_v2 => RETURN GREATER
+       JMP .return
.switch_on_tag
        CPX # Closure_tag
        BCC .default
        LDA .brtbl - Closure_tag,X      ;Switch on tag: load the branch offset
        STA .brtbl - 1                  ; and save it as the argument of BNE.
        BNE *                           ;SMC; branch always taken.
.brtbl  !for .t in [.tcl,.tob,.tcl,.tfw,.tab,.tst,.tdb,.tar,.tcu] {
          !byte .t - .brtbl             ;Offsets for the BNE above.
        }
.tcl    JMP .err_fun                    ;(the code is out of line: the offsets
                                        ; in .brtbl must be < 128)
.tob    JSR caml_compare_val_object_tag
        JMP .return_or_next
.tab    JMP .err_abs
.tst    JSR caml_compare_val_string_tag
        JMP .return_or_next
.tdb    JSR caml_compare_val_double_tag
        JMP .return_or_next
.tar    JSR caml_compare_val_double_array_tag
        JMP .return_or_next
.tcu    JSR caml_compare_val_custom_tag
        JMP .return_or_next
.tfw
.default
        ;; compare sizes first
        LDY # -1
        DEC .V1 + 1
        DEC .V2 + 1
        LDA (.V1),Y                     ;A := size(v1)
        TAX                             ;save it
        SEC
        SBC (.V2),Y                     ;C = (size(v1) >= size(v2)): UNSIGNED
        BEQ .samesz
        LDA # -1                        ;LDA doesn't alter C
        BCC .retsz                      ;size(v1) < size(v2) => LESS
        LDA # 1                         ;size(v1) > size(v2) => GREATER
.retsz  JMP .return
.samesz TXA                             ;reload size(v1)
        BEQ .next_item                  ;v1, v2 atoms ==> next_item
        INC .V1 + 1
        INC .V2 + 1
        DEX                             ;only one field?
        BEQ .field0                     ;yes:compare Fld(v1,0) Fld(v2,0)
        +caml_grow_stack 3              ;no: save data on stack:
        LDY # 0
        CLC
        LDA .V1
        ADC # 2
        STA (SP),Y
        INY
        LDA .V1 + 1
        ADC # 0
        STA (SP),Y                      ;address of Field(v1,1) in SP[0]
        INY
        CLC
        LDA .V2
        ADC # 2
        STA (SP),Y
        INY
        LDA .V2 + 1
        ADC # 0
        STA (SP),Y                      ;address of Field(v2,1) in SP[1]
        INY
        DEX                             ;# of following fields in SP[2]
        TXA
        STA (SP),Y
.field0 LDY # 0
        LDA (.V1),Y                     ;get <Field(v1,0)
        TAX                             ;save it
        LDA (.V2),Y                     ;get <Field(v2,0)
        STA .CMP                        ;save it
        INY
        LDA (.V1),Y                     ;get >Field(v1,0)
        STA .V1 + 1                     ;.V1 + 1 :=  >Field(v1,0)
        LDA (.V2),Y                     ;get >Field(v2,0)
        STA .V2 + 1                     ;.V2 + 1  := >Field(v2,0)
        STX .V1                         ;.V1 := Field(v1,0)
        LDA .CMP
        STA .V2                         ;.V2 := Field(v2,0)
        JMP .loop                       ;continue comparison on v1, v2
.return_or_next
        ORA # 0                         ;set status byte according to A
        BEQ .next_item                  ;if A=0 then compare nexts
.return LDX .SAVESP                     ;else
        STX SP                          ; restore SP
        LDX .SAVESP + 1
        STX SP + 1
        LDY # 0
        ORA # 0                         ; set status byte according to A
        RTS                             ; exit
.next_item
        LDA SP                          ;if SP = .SAVESP
        CMP .SAVESP
        BNE +
        LDA SP + 1
        CMP .SAVESP + 1
        BNE +
        LDA # 0                         ;then RETURN EQUAL
        BEQ .return                     ;BEQ=JMP
+       LDY # 0                         ;else get next item from stack:
        LDA (SP),Y                      ;V1 := SP[0] (lo byte)
        STA .V1
        CLC
        ADC # 2
        STA (SP),Y                      ;SP[0] := &next field (lo byte)
        INY
        LDA (SP),Y                      ;as above, hi byte
        STA .V1 + 1
        ADC # 0
        STA (SP),Y
        INY
        LDA (SP),Y                      ;V2 := SP[1] (lo byte)
        STA .V2
        CLC
        ADC # 2
        STA (SP),Y                      ;SP[1] := &next field (lo byte)
        INY
        LDA (SP),Y                      ;as above, hi byte
        STA .V2 + 1
        ADC # 0
        STA (SP),Y
        INY
        LDA (SP),Y                      ;counter = # of fields following
        BEQ .pop                        ; the one we are going to compare
        SEC                             ;counter <> 0: there are more fields
        SBC # 1                         ; => decrement the counter,
        STA (SP),Y                      ; and keep the 3 words on the stack
        BCS +                           ;BCS=JMP (A >= 1, so no borrow)
.pop    CLC                             ;counter = 0: last field
        LDA # 6                         ; => pop the 3 words from the stack
        ADC SP
        STA SP
        BCC +
        INC SP + 1
+       LDY # 1                         ;get curr. Fld(v1,x), Fld(v2,x)
        LDA (.V1),Y
        TAX
        LDA (.V2),Y
        STA .CMP
        DEY
        LDA (.V1),Y
        STA .V1
        STX .V1 + 1
        LDA (.V2),Y
        STA .V2
        LDA .CMP
        STA .V2 + 1
        JMP .loop                       ;continue loop
.err_fun +caml_raise Invalid_argument, "compare: functional value"
.err_abs +caml_raise Invalid_argument, "compare: abstract value"
 !if .tfw - .brtbl > 127 {
         !error "caml_compare_val: branch table offset too large"
 }
}

!ifdef caml_AUX__caml_compare_val_double_tag {
caml_compare_val_double_tag
        ;; Compare floats in ACCU (.V1) and .V2.
        ;; Result: A = -1/0/1 according to the OCaml semantics of compare.
        ;; Status byte is set according to A.
        ;; .COMPARE <> 0: total ordering, nan < -inf < finite numbers < +inf and
        ;;                nan = nan, else nan is unordered: A = 2 if a nan
        ;;                is involved.
        LDY # Float_flag
        LDA (.V1),Y                     ;flag bytes of both floats: if any is
        TAX                             ; not 0, a float is inf or nan
        ORA (.V2),Y
        BNE @spec
        JSR caml_float_unop             ;copy .V1 to FAC
 !ifdef caml_basic_rom_overlap {
        LDY # 4                         ;FCOMP reads its memory operand with the
-       LDA (.V2),Y                     ; BASIC ROM on, but the float may be in
        STA TMP + 8,Y                   ; the RAM under it ($A000-$BFFF): copy
        DEY                             ; it to the zero page and compare
        BPL -                           ; with the copy.
        LDA # TMP + 8
        LDY # 0
 } else {
        LDY .V2 + 1
        LDA .V2
 }
        +caml_JSR_BASROM C64_FCOMP
        LDY # 0
        ORA # 0                         ;set status byte according to A
        RTS
@spec   LDA .COMPARE                    ;.X = flag of v1, .Y = Float_flag
        BNE @key
        CPX # Fl_nan                    ;partial ordering:
        BEQ @unord                      ; v1 is nan,
        LDA (.V2),Y
        CMP # Fl_nan
        BNE @key
@unord  LDA # 2                         ; or v2 is nan: unordered
        BNE @ret                        ;BNE=JMP
@key    LDA (.V2),Y                     ;flags are signed keys: nan = -128,
        EOR # $80                       ; -inf = -1, finite = 0, +inf = 1.
        STA .CMP                        ;Compare them as unsigned, after
        TXA                             ; inverting bit 7.
        EOR # $80
        CMP .CMP
        BCC @lt
        BNE @gt
        LDA # 0                         ;(equal)
        BEQ @ret                        ;BEQ=JMP
@gt     LDA # 1
        BNE @ret                        ;BNE=JMP
@lt     LDA # -1
@ret    LDY # 0
        ORA # 0                         ;set status byte according to A
        RTS
}

!ifdef caml_AUX__caml_compare_val_string_tag {
caml_compare_val_string_tag
        ;; Compare strings in ACCU and SP[0].
        ;; Result: A -1/0/1 according to the OCaml semantics of compare.
        ;; Status byte is set according to A.
        LDY # -1
        DEC .V1 + 1
        DEC .V2 + 1
        LDA (.V1),Y
        TAX
        SEC
        SBC (.V2),Y                     ;C = (size(v1) >= size(v2)): UNSIGNED
        BEQ @eqsz
        LDA # -1                        ;LDA doesn't alter C
        BCC @setcmp                     ;v1 shorter: CMP = -1, X = size(v1)
        LDA (.V2),Y
        TAX                             ;v1 longer: X := size(v2)
        LDA # 1                         ; CMP = 1 (this LDA sets Z = 0)
        BNE @setcmp                     ;BNE=JMP
@eqsz   LDA # 0                         ;same size: CMP = 0
@setcmp STA .CMP                        ;CMP = sign(size(v1) - size(v2))
        INY                             ;Y := 0
--      INC .V1 + 1                     ;for Y := 0 to X - 1 {
        INC .V2 + 1                     ;  compare char by char:
-       DEX
        BEQ @last
        LDA (.V1),Y                     ;  1st byte
        CMP (.V2),Y
        BCC @lt : BNE @gt
        INY
        LDA (.V1),Y                     ;  2nd byte
        CMP (.V2),Y
        BCC @lt : BNE @gt
        INY
        BNE -
        BEQ --                          ;}
@last   LDA (.V1),Y                     ;last word, 1st char
        CMP (.V2),Y
        BCC @lt : BNE @gt
        LDA .CMP                        ;(sub)strings are equal, check CMP =
        BMI @lt : BNE @gt               ; size(v1)-size(v2):
        INY                             ;CMP = 0, adjust result according to
        CLC                             ; string paddings:
        ADC (.V2),Y                     ; len_v1 - len_v2 = -pad_v1 + pad_v2
        SEC
        SBC (.V1),Y
        BCC @lt : BNE @gt
        LDY # 0 : TYA      : RTS
@lt     LDY # 0 : LDA # -1 : RTS
@gt     LDY # 0 : LDA # 1  : RTS
}

        ;; Custom blocks: Field(v,0) points to the custom operations, a table
        ;; whose first word is the address of the compare primitive.
        ;; BreadCaml has no compare_ext: int vs custom is decided by
        ;; caml_compare_val (int < block), as in OCaml when compare_ext = NULL.
!ifdef caml_AUX__caml_compare_val_custom_tag {
caml_compare_val_custom_tag
        ;; Compare custom blocks in .V1 (ACCU) and .V2, by calling the
        ;; compare primitive of v1: ACCU = v1, SP[0] = v2, ACCU := Val_int(-1/0/1).
        ;; Result: A = -1/0/1 according to the OCaml semantics of compare.
        ;; Status byte is set according to A. Clobbers .V2.
        +caml_grow_stack 1              ;push v2: SP[0] := v2 (popped below)
        LDY # 1
        LDA .V2 + 1
        STA (SP),Y
        DEY
        LDA .V2
        STA (SP),Y
        LDA (.V1),Y                     ;.V2 := Field(v1,0) = custom ops
        STA .V2
        INY
        LDA (.V1),Y
        STA .V2 + 1
        LDA (.V2),Y                     ;Y = 1: hi byte of the compare routine
        STA @jsr + 2
        DEY
        LDA (.V2),Y                     ;lo byte
        STA @jsr + 1
@jsr    JSR .dummy                      ;SMC: ACCU := Val_int(compare(v1, v2))
        CLC
        LDA SP                          ;pop v2
        ADC # 2
        STA SP
        BCC +
        INC SP + 1
+       LDY # 0
  !if caml_BE = 0 {
        LDA ACCU + 1                    ;Val_int(-1) = $FFFF: A = $FF, N = 1
        BNE +
        LDA ACCU                        ;Val_int(0) = 1, Val_int(1) = 3
        LSR                             ; => A = 0 or 1, status set by LSR
+
  } else {
        LDA ACCU + 1                    ;[1][$FF] = -1, [1][0] = 0, [1][1] = 1
  }
        RTS
}

!ifdef caml_AUX__caml_compare_val_double_array_tag {
caml_compare_val_double_array_tag
        ;; Compare floatarrays in .V1 (ACCU) and .V2: first the sizes (as in
        ;; OCaml; size = 3 words per element, so comparing words is the same
        ;; as comparing lengths), then element by element.
        ;; Result: A = -1/0/1 according to the OCaml semantics of compare.
        ;; Status byte is set according to A. Clobbers .V1, .V2, .CMP.
        ;; (C64 floats have no NaN: there is no unordered case.)
        LDY # -1
        DEC .V1 + 1
        DEC .V2 + 1
        LDA (.V1),Y                     ;A := size(v1)
        TAX
        SEC
        SBC (.V2),Y                     ;C = (size(v1) >= size(v2)): UNSIGNED
        BEQ @same
        LDA # -1                        ;LDA doesn't alter C
        BCC +
        LDA # 1
+       LDY # 0
        ORA # 0                         ;set status byte according to A
        RTS
@same   INC .V1 + 1
        INC .V2 + 1
        STX .CMP                        ;.CMP := words left = 3 * elements left
        TXA
        BEQ @eq                         ;(cannot happen: empty array is an atom)
@elem   JSR caml_compare_val_double_tag ;compare the floats at .V1 and .V2
        BNE @ret                        ;different: return -1 or 1
        LDA .V1                         ;next element: both pointers += 6
        CLC
        ADC # 2 * Double_wosize
        STA .V1
        BCC +
        INC .V1 + 1
+       LDA .V2
        CLC
        ADC # 2 * Double_wosize
        STA .V2
        BCC +
        INC .V2 + 1
+       LDA .CMP
        SEC
        SBC # Double_wosize
        STA .CMP
        BNE @elem
@eq     LDY # 0
        TYA                             ;A = 0: equal
@ret    RTS
}

!ifdef caml_AUX__caml_compare_val_object_tag {
caml_compare_val_object_tag
        ;; Compare objects (in BreadCaml: exceptions) in .V1 (ACCU) and .V2
        ;; by their oid = Field(v,1), a (signed) tagged integer, as in OCaml.
        ;; Result: A = -1/0/1; equal oids => A = 0 (the caller goes on with
        ;; the next item). Status byte is set according to A.
        LDY # 3
        LDA (.V1),Y                     ;oid, hi byte: signed comparison
        SEC
        SBC (.V2),Y
        BVC +
        BPL @lt                         ;overflow: sign is inverted
        BMI @gt
+       BMI @lt
        BNE @gt
        DEY
        LDA (.V1),Y                     ;oid, lo byte: unsigned comparison
        CMP (.V2),Y
        BCC @lt
        BNE @gt
        LDY # 0
        TYA                             ;A = 0: equal
        RTS
@lt     LDY # 0
        LDA # -1
        RTS
@gt     LDY # 0
        LDA # 1
        RTS
}

!ifdef caml_AUX__caml_string_eq_neq {  ;caml_compare_val_string_tag is
caml_string_eq_neq                      ; slower for equality tests
        LDY # -1
        DEC .V1 + 1
        DEC .V2 + 1
        LDA (.V1),Y
        CMP (.V2),Y
        BNE @neq
        TAX
        INY                             ;Y := 0
--      INC .V1 + 1                     ;loop:
        INC .V2 + 1                     ; compare strings chr by chr
-       DEX
        BEQ +
        LDA (.V1),Y                     ;1st byte
        CMP (.V2),Y
        BNE @neq
        INY
        LDA (.V1),Y                     ;2nd byte
        CMP (.V2),Y
        BNE @neq
        INY
        BEQ --
        BNE -
+       LDA (.V1),Y                     ;last word, 1st char
        CMP (.V2),Y
        BNE @neq
        LDY # 0
        TYA
        RTS
@neq    LDY # 0
        LDA # -1
        RTS
}

}       ;; !zone caml_COMPARISONS
