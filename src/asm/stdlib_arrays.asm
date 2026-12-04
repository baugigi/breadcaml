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
;;                                   ARRAYS
;; -----------------------------------------------------------------------------

!zone caml_ARRAYS {

        
!ifdef caml_PRIM__caml_make_vect {
caml_make_vect
        ;; allocate and initialize an array
        ;; ACCU = length
        ;; SP[0] = init
@NFLO2  = TMP                           ;set by caml_floatarray_create, then
@LEN    = TMP                           ; the no. of elements to fill in
@INIT   = TMP + 1                       ;(= @NEW of caml_fill_*)
        ;; check init type
        LDA (SP),Y
        STA @INIT
        INY
        LDA (SP),Y
        STA @INIT + 1                   ;hi byte needed also if init is an int
        LDY # 0
        LDA @INIT
        LSR
        BCS @chklen
        ;; block: check if float
        LDY # -2
        DEC @INIT + 1
        LDA (@INIT),Y
        INC @INIT + 1
        LDY # 0
        CMP # Double_tag
        BEQ @float
        ;; check array length
  !if caml_BE = 0 {
@chklen LDA ACCU + 1
        LSR
        BNE @error
        LDA ACCU
        ROR
        BNE @noflo
  } else {
@chklen LDA ACCU
        LSR
        BNE @error
        LDA ACCU + 1
        BNE @noflo
  }
        JMP caml_mkatom0
@error  +caml_raise Invalid_argument, "Array.make"
        ;; init is a float
@float  JSR caml_floatarray_create      ;allocate a floatarray, set @NFLO2
        BCC +
        ;; GC occurred, reload SP[0]
        LDA (SP),Y
        STA @INIT
        INY
        LDA (SP),Y
        STA @INIT + 1
        LDY # 0
+       LSR @NFLO2                      ;@LEN = no. of array elements
        BEQ +                           ;exit if empty array
        JMP caml_fill_floats            ;BLK = block, {Y = 0}
+       RTS
        ;; init is int or non-float block
@noflo  TAX                             ;X = Int_val(lenght)
        TYA                             ;A = tag = 0
        JSR caml_alloc                  ;allocate a non-float array
        JSR caml_load_newblk
        STX @LEN
        LDA (SP),Y                      ;reload SP[0] (a GC may have occurred)
        STA @INIT
        INY
        LDA (SP),Y
        STA @INIT + 1
        DEY
        JMP caml_fill_words             ;BLK = block, {Y = 0}
}

!ifdef caml_AUX__caml_fill_words {
        ;; Store @NEW in @LEN consecutive words, from the address in BLK.
        ;; @LEN > 0, Y = 0. Return Y = 0.
caml_fill_words
@LEN    = TMP
@NEW    = TMP + 1
-       LDA @NEW
        STA (BLK),Y
        INY
        LDA @NEW + 1
        STA (BLK),Y
        DEY
        INC BLK                         ;BLK is even: no carry out of the
        INC BLK                         ; first INC
        BNE +
        INC BLK + 1
+       DEC @LEN
        BNE -
        RTS                             ;{Y = 0}
}

!ifdef caml_AUX__caml_fill_floats {
        ;; Copy the float block pointed by @NEW in @LEN consecutive float array
        ;; elements, from the address in BLK. @LEN > 0, Y = 0. Return Y = 0.
caml_fill_floats
@LEN    = TMP
@NEW    = TMP + 1
-       +caml_move_float @NEW, BLK      ;{Y = 0}
        LDA BLK
        CLC
        ADC # 2 * Double_wosize         ;next float = 6 bytes ahead
        STA BLK
        BCC +
        INC BLK + 1
+       DEC @LEN
        BNE -
        RTS                             ;{Y = 0}
}

!ifdef caml_PRIM__caml_floatarray_create {
        ;; allocate an array of floats
        ;; ACCU = length
caml_floatarray_create
@NFLO2 = TMP                            ;shared with caml_make_vect
  !if caml_BE = 0 {
        LDA ACCU + 1                    ;load and check length
        BNE @error
        LDA ACCU
        AND # $FE
        STA @NFLO2                      ;@NFLO2 = 2 * no. of array elements
        BNE +
  } else {
        LDA ACCU                        ;load and check length
        LSR
        BNE @error
        LDA ACCU + 1
        BMI @error
        ASL
        STA @NFLO2                      ;@NFLO2 = 2 * no. of array elements
        BNE +
  }
        CLC                             ;atom0 => no GC, tell caml_make_vect
        JMP caml_mkatom0
+       LSR
       ;CLC
        ADC @NFLO2
        BCS @error
        TAX                             ;X = size = length * 3
        LDA # Double_array_tag          ;Allocate a floatarray
        JSR caml_alloc
        JMP caml_load_newblk   
@error  +caml_raise Invalid_argument, "Float.Array.create"
}

!ifdef caml_PRIM__caml_make_array {
        ;; If ACCU is a block of floats, unbox all elements, else do nothing
caml_make_array
@FLD = TMP
@NFL = TMP + 2
caml_sort_ofs = TMP + 3
@RES = TMP + 4
        LDA ACCU
        BIT caml_is_block
        BNE @exit                       ;exit if !is_block(ACCU)
        CMP # <caml_atom0
        BNE +
        LDA ACCU + 1
        CMP # >caml_atom0
        BEQ @exit                       ;exit if size(ACCU)=0
+       LDA (ACCU),Y
        BIT caml_is_block
        BNE @exit                       ;exit if !is_block(Field0)
        STA @FLD
        INY
        LDA (ACCU),Y
        CMP # > caml_glob_data
        BCC @exit0                      ;exit if out_of_heap(Field0): only the
                                        ; high byte is compared; the blocks
                                        ; (global data and heap) all lie at or
                                        ; above caml_glob_data
        STA @FLD + 1
        LDY # -2
        DEC @FLD + 1
        LDA (@FLD),Y
        CMP # Double_tag
        BEQ +                           ;exit if tag(Field0)<>Double_tag
@exit0  LDY # 0
@exit   RTS
+       INY                             ;Y = -1
        DEC ACCU + 1
        LDA (ACCU),Y                    ;size of the source array
        INC ACCU + 1
        INY                             ;Y = 0
        CMP # 255 DIV Double_wosize + 1  ;check length
        BCC +
        +caml_raise Out_of_memory
        ;; size is lenght * 3
+       STA @NFL
        ASL
        ;CLC
        ADC @NFL
        TAX                              ;X = @NFL * 3 = @NFL * Double_wosize 
        LDA # Double_array_tag           ;A = tag
        JSR caml_alloc                   ;allocate array of floats; ACCU (the
                                         ; source array) is a GC root, so it
                                         ; stays valid. {Y = 0}
        LDA BLK
        STA @RES
        LDA BLK + 1
        STA @RES + 1                     ;save result address
        STY caml_sort_ofs                         ;offset of the source field (Y = 0)
        ;; for each element: unbox Field(ACCU,i) into the new block
@loop   LDY caml_sort_ofs
        LDA (ACCU),Y
        STA @FLD
        INY
        LDA (ACCU),Y
        STA @FLD + 1
        INY
        STY caml_sort_ofs
        +caml_move_float @FLD, BLK       ;{Y = 0}
        DEC @NFL
        BEQ @end
        LDA BLK
        CLC
        ADC # Double_wosize * 2
        STA BLK
        BCC @loop
        INC BLK + 1
        BCS @loop                        ;C is still set
@end    LDA @RES                         ;ACCU := new array
        STA ACCU
        LDA @RES + 1
        STA ACCU + 1
        RTS                              ;{Y = 0}
}

!ifdef caml_PRIM__caml_array_get {
caml_array_get
        ;; return an array element
        ;; ACCU = array
        ;; SP[0] = index
        LDY # -2
        DEC ACCU + 1
        LDA (ACCU),Y
        INY
        CMP # Double_array_tag
        BNE caml_array_get_addr__loadsize
        JMP caml_floatarray_get__loadsize   ;{Y=-1, ACCU+1 already decremented}
}

!ifdef caml_PRIM__caml_array_get_addr {
        ;; return an array element (no-float version)
        ;; ACCU = array
        ;; SP[0] = index
caml_array_get_addr
        DEY
        DEC ACCU + 1
caml_array_get_addr__loadsize
@SZ     = TMP
        ;; load size
        LDA (ACCU),Y
        STA @SZ
        INC ACCU + 1                    ;restore ACCU+1
  !if caml_BE = 0 {
        LDY # 1
        LDA (SP),Y                      ;load index, hi
        LSR
        BNE @error                      ;exn if index>255 or index<0
        BCC +
        INC ACCU + 1                    ;inc ACCU if index > 127
+       DEY
        LDA (SP),Y                      ;load index, lo
        TAY                             ;now ACCU+Y points to elt, hi
        ROR
        CMP @SZ
        BCS @error                      ;exn if index >= size
  } else {
        LDY # 0
        LDA (SP),Y                      ;load 1st byte of index
        CMP # 1
        BNE @error                      ;exn if index>255 or index<0
        INY
        LDA (SP),Y                      ;load index, lo
        CMP @SZ
        BCS @error                      ;exn if index >= size
        SEC
        ROL                             ;A := 2*index+1, C = index > 127
        TAY                             ;now ACCU+Y points to elt, hi
        BCC +
        INC ACCU + 1                    ;inc ACCU if index > 127
+
  }
        LDA (ACCU),Y                    ;get array elt, hi
        TAX
        DEY
        LDA (ACCU),Y                    ;get array elt, lo
        STA ACCU                        ;ACCU <- array[index]
        STX ACCU + 1
        LDY # 0
        RTS
@error  JMP caml_err_index_oob
}

!ifdef caml_PRIM__caml_floatarray_get {
        ;; return an array element (floatarray version)
        ;; ACCU = array
        ;; SP[0] = index
caml_floatarray_get
        DEY
        DEC ACCU + 1
caml_floatarray_get__loadsize
@SZ     = TMP
@IDX    = TMP + 1
        ;; load size
        LDA (ACCU),Y
        STA @SZ
        INC ACCU + 1                    ;restore ACCU+1
        ;; allocate float
        LDA # Double_tag
        LDX # Double_wosize
        JSR caml_alloc
        ;; load index, hi
  !if caml_BE = 0 {
        LDY # 1
        LDA (SP),Y
        BNE @error                      ;exn if hi > 0
        ;; load index, lo
        DEY
        LDA (SP),Y
        ;; exn if 3 * index >= size
        JSR caml_IntValx3
  } else {
        LDY # 0
        LDA (SP),Y
        CMP # 1
        BNE @error                      ;exn if index > 255 or < 0
        INY
        LDA (SP),Y                      ;index, lo
        DEY
        ;; exn if 3 * index >= size
        JSR caml_IntValx3
  }
        BCS @error
        CMP @SZ
        BCS @error
        ;; ACCU <- &array[index]
        LDX # ACCU
        JSR caml_ptr_add2A
        ;; copy float
        +caml_move_float ACCU, BLK
        ;; return float
        JMP caml_load_newblk
@error  JMP caml_err_index_oob
}

!ifdef caml_PRIM__caml_array_unsafe_get {
caml_array_unsafe_get
        ;; return an array element (unsafe version)
        ;; ACCU = array
        ;; SP[0] = index
        LDY # -2
        DEC ACCU + 1
        LDA (ACCU),Y                    ;load tag
        INC ACCU + 1                    ;restore ptr
        LDY # 0
        CMP # Double_array_tag          ;check if float
        BEQ caml_floatarray_unsafe_get  ;yes: special case
  !if caml_BE = 0 {
        LDA (SP),Y                      ;Val_int(index), lo
        STA TMP
        INY
        LDA (SP),Y                      ;Val_int(index), hi
        BEQ +
        INC ACCU + 1
+       LDY TMP
        ;; get array element
  } else {
        INY
        LDA (SP),Y                      ;index
        SEC
        ROL                             ;A := 2 * index + 1, C = index > 127
        TAY
        BCC +
        INC ACCU + 1
+
        ;; get array element
  }
        LDA (ACCU),Y                    ;array[index], hi
        TAX
        DEY
        LDA (ACCU),Y                    ;array[index], lo
        STA ACCU
        STX ACCU + 1
        LDY # 0
        RTS
}

!ifdef caml_PRIM__caml_floatarray_unsafe_get {
        ;; return an array element (unsafe, floatarray version)
        ;; ACCU = array
        ;; SP[0] = index
caml_floatarray_unsafe_get
        ;; allocate float
        LDA # Double_tag
        LDX # Double_wosize
        JSR caml_alloc
        ;; load index, lo (ignore hi byte)
  !if caml_BE = 0 {
        LDA (SP),Y                      ;2*i+1
        ;; calc 3 * i
        JSR caml_IntValx3
        ;; ACCU <- &array[index]
        LDX # ACCU
        JSR caml_ptr_add2A
        ;; copy float
        +caml_move_float ACCU, BLK
  } else {
        INY
        LDA (SP),Y                      ;i
        DEY
        ;; calc 3 * i
        JSR caml_IntValx3
        ;; ACCU <- &array[index]
        LDX # ACCU
        JSR caml_ptr_add2A
        ;; copy float
        +caml_move_float ACCU, BLK
  }
        ;; return float
        JMP caml_load_newblk   
}

!ifdef caml_PRIM__caml_array_set {
caml_array_set
        ;; set an array element to given value
        ;; ACCU = array
        ;; SP[0] = index
        ;; SP[1] = newval

        ;; load tag
        LDY # -2
        DEC ACCU + 1
        LDA (ACCU),Y
        INY
        ;; check if float
        CMP # Double_array_tag
        BNE caml_array_set_addr__loadsize
        JMP caml_floatarray_set__loadsize   ;{Y=-1, ACCU+1 already decremented}
}

!ifdef caml_PRIM__caml_array_set_addr {
        ;; set an array element to given value (no-float version)
        ;; ACCU = array
        ;; SP[0] = Val_int(index)
        ;; SP[1] = newval
caml_array_set_addr
        ;; load size
        DEY
        DEC ACCU + 1
caml_array_set_addr__loadsize
@SZ     = TMP
@NEW    = TMP + 1
        LDA (ACCU),Y
        STA @SZ
        INC ACCU + 1
        ;; load newval
        LDY # 3
        LDA (SP),Y
        STA @NEW + 1
        DEY
        LDA (SP),Y
        STA @NEW
  !if caml_BE = 0 {
        ;; load index, hi
        DEY
        LDA (SP),Y
        ;; exn if index > 255 or index < 0
        LSR
        BNE @error
        ;; load index, lo
        DEY
        LDA (SP),Y
        ROR
        ;; exn if index >= size
        CMP @SZ
        BCS @error
  } else {
        ;; load index
        DEY
        DEY
        LDA (SP),Y
        CMP # 1
        BNE @error                      ;exn if index > 255 or index < 0
        INY
        LDA (SP),Y
        ;; exn if index >= size
        CMP @SZ
        BCS @error
  }
        ;; array[index] <- newval
        ASL
        BCC +
        INC ACCU + 1
+       TAY
        LDA @NEW
        STA (ACCU),Y
        INY
        LDA @NEW + 1
        STA (ACCU),Y
        ;; ACCU <- ()
        LDY # <Val_unit                 ;Y := 1
        STY ACCU
        DEY
        STY ACCU + 1
        RTS
@error  JMP caml_err_index_oob
}

!ifdef caml_PRIM__caml_floatarray_set {
        ;; set an array element to given value (floatarray version)
        ;; ACCU = array
        ;; SP[0] = index
        ;; SP[1] = newval
caml_floatarray_set
        ;; load size
        DEY
        DEC ACCU + 1
caml_floatarray_set__loadsize
@SZ     = TMP
@IDX    = TMP + 1
@NEW    = TMP + 2
        LDA (ACCU),Y
        STA @SZ
        INC ACCU + 1
        ;; load newval
        LDY # 3
        LDA (SP),Y
        STA @NEW + 1
        DEY
        LDA (SP),Y
        STA @NEW
  !if caml_BE = 0 {
        ;; load index, hi
        DEY
        LDA (SP),Y
        ;; exn if hi > 0
        BNE @error
        ;; load index, lo
        DEY
        LDA (SP),Y
        ;; exn if 3 * index >= size
        JSR caml_IntValx3
  } else {
        ;; load index
        DEY
        DEY
        LDA (SP),Y
        CMP # 1
        BNE @error                      ;exn if index > 255 or < 0
        INY
        LDA (SP),Y
        ;; exn if 3 * index >= size
        JSR caml_IntValx3
  }
        BCS @error
        CMP @SZ
        BCS @error
        ;; ACCU <- &array[index]
        LDX # ACCU
        JSR caml_ptr_add2A
        ;; copy float
        +caml_move_float @NEW, ACCU
        ;; ACCU <- ()
        STY ACCU + 1
        INY
        STY ACCU
        DEY
        RTS
@error  JMP caml_err_index_oob
}

!ifdef caml_PRIM__caml_array_unsafe_set {
caml_array_unsafe_set
        ;; set an array element to given value (unsafe version)
        ;; ACCU = array
        ;; SP[0] = index
        ;; SP[1] = newval

        ;; load tag
        LDY # -2
        DEC ACCU + 1
        LDA (ACCU),Y
        INC ACCU + 1
        LDY # 0
        ;; check if float
        CMP # Double_array_tag
        BEQ caml_floatarray_unsafe_set
        ;; FALLTHROUGH caml_array_unsafe_set_addr
}

!ifdef caml_PRIM__caml_array_unsafe_set_addr {
        ;; set an array element to given value (unsafe, no-float version)
        ;; ACCU = array
        ;; SP[0] = index
        ;; SP[1] = newval
caml_array_unsafe_set_addr
        ;; load index
  !if caml_BE = 0 {
        LDA (SP),Y                      ;Val_int(index), lo
        STA TMP
        INY
        LDA (SP),Y                      ;Val_int(index), hi
        BEQ +
        INC ACCU + 1
        ;; load newval
+       INY
        LDA (SP),Y
        TAX
  } else {
        INY
        LDA (SP),Y                      ;index
        SEC
        ROL                             ;A := 2 * index + 1, C = index > 127
        STA TMP
        BCC +
        INC ACCU + 1
        ;; load newval
+       LDY # 2
        LDA (SP),Y
        TAX
  }
        INY
        LDA (SP),Y
        ;; array[index] <- newval
        LDY TMP
        STA (ACCU),Y
        DEY
        TXA
        STA (ACCU),Y
        ;; ACCU <- ()
        LDY # <Val_unit                 ;Y := 1
        STY ACCU
        DEY
        STY ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_floatarray_unsafe_set {
        ;; set an array element to given value (unsafe, floatarray version)
        ;; ACCU = array
        ;; SP[0] = index
        ;; SP[1] = newval
caml_floatarray_unsafe_set
        ;; load index, lo (ignore hi byte)
  !if caml_BE = 0 {
        LDA (SP),Y                      ;2*i+1
        ;; calc 3 * i
        JSR caml_IntValx3
        ;; ACCU <- &array[index]
        LDX # ACCU
        JSR caml_ptr_add2A
        ;; load newval
  } else {
        INY
        LDA (SP),Y                      ;i
        DEY
        ;; calc 3 * i
        JSR caml_IntValx3
        ;; ACCU <- &array[index]
        LDX # ACCU
        JSR caml_ptr_add2A
        ;; load newval
  }
        LDY # 2
        LDA (SP),Y
        STA TMP
        INY
        LDA (SP),Y
        STA TMP + 1
        ;; copy float
        +caml_move_float TMP, ACCU
        ;; ACCU <- ()
        LDA # <Val_unit
        STA ACCU
        STY ACCU + 1                    ;Y = 0
        RTS
}

!ifdef caml_PRIM__caml_array_blit {
        ;; copy a subarray to other one (source and dest may overlap)
        ;; ACCU = arr1
        ;; SP[0] = ofs1
        ;; SP[1] = arr2
        ;; SP[2] = ofs2
        ;; SP[3] = n
caml_array_blit
@SRC    = TMP                           ;the 3 operands of caml_memcpy
@DST    = TMP + 2
@NBY    = TMP + 4
        ;; load tag
        LDY # -2
        DEC ACCU + 1
        LDA (ACCU),Y
        INC ACCU + 1
	LDY #0
        ;; check if float
        CMP # Double_array_tag
        BEQ caml_floatarray_blit
        ;; ordinary array, compute source start address
  !if caml_BE = 0 {
        CLC
        LDA (SP),Y
        ADC ACCU
        STA ACCU
        INY
        LDA (SP),Y
        ADC ACCU + 1
        STA ACCU + 1
        LDA ACCU
        BNE +
        DEC ACCU + 1
+       DEC ACCU
        ;; compute destination start address
        INY
        LDA (SP),Y
        STA @DST
        INY
        LDA (SP),Y
        STA @DST + 1
        INY
        CLC
        LDA @DST
        ADC (SP),Y
        STA @DST
        INY
        LDA @DST + 1
        ADC (SP),Y
        STA @DST + 1
        LDA @DST
        BNE +
        DEC @DST + 1
+       DEC @DST
        ;; compute no. of bytes to be copied: @NBY = 2n (n = SP[3] = 2n+1 - 1)
        INY
        LDA (SP),Y
        STA @NBY
        INY
        LDA (SP),Y
        STA @NBY + 1
        LDA @NBY
        BNE +
        DEC @NBY + 1
+       DEC @NBY
  } else {
        INY
        LDA (SP),Y                      ;ofs1
        LDX # ACCU
        JSR caml_ptr_add2A              ;ACCU += 2 * ofs1
        ;; compute destination start address
        LDY # 2
        LDA (SP),Y
        STA @DST
        INY
        LDA (SP),Y
        STA @DST + 1
        LDY # 5
        LDA (SP),Y                      ;ofs2
        LDX # @DST
        JSR caml_ptr_add2A              ;@DST += 2 * ofs2
        ;; compute no. of bytes to be copied: @NBY = 2n (n = SP[3])
        LDY # 7
        LDA (SP),Y
        ASL
        STA @NBY
        LDA # 0
        ROL
        STA @NBY + 1
  }
        ;; copy: ACCU = source, @DST = destination, @NBY = no. of bytes
        LDA ACCU
        STA @SRC
        LDA ACCU + 1
        STA @SRC + 1
        JSR caml_memcpy                 ;source and dest may overlap. {Y = 0}
        STY ACCU + 1
        LDA # <Val_unit
        STA ACCU                        ;ACCU <- ()
        RTS
}
	
!ifdef caml_PRIM__caml_floatarray_blit {
        ;; array of floats, compute source start address
caml_floatarray_blit
@SRC    = TMP                           ;the 3 operands of caml_memcpy
@DST    = TMP + 2
@NBY    = TMP + 4
  !if caml_BE = 0 {
        STY @NBY + 1
        LDA (SP),Y                      ;ofs1, ignore hi byte
        JSR caml_IntValx3
  } else {
        STY @NBY + 1
        INY
        LDA (SP),Y                      ;ofs1
        DEY
        JSR caml_IntValx3
  }
        ;; ACCU <- &arr1[ofs1]
        LDX # ACCU                      ;A = 6 * ofs1
        JSR caml_ptr_add2A
        ;; compute destination start address
  !if caml_BE = 0 {
        LDY # 4
        LDA (SP),Y                      ;ofs2, ignore hi byte
        ;; calc 3 * index
        JSR caml_IntValx3
        STA @DST
        ;; TMP <- &arr2[ofs2]
        TAX                             ;X = 3 * ofs2
        DEY
        LDA (SP),Y
  } else {
        LDY # 5
        LDA (SP),Y                      ;ofs2
        ;; calc 3 * index
        JSR caml_IntValx3
        STA @DST
        ;; TMP <- &arr2[ofs2]
        TAX                             ;X = 3 * ofs2
        DEY
        DEY
        LDA (SP),Y
  }
        STA @DST + 1
        TXA
        ASL                             ;A = 6 * ofs2
        BCC +
        INC @DST + 1
        CLC
+       DEY
        ADC (SP),Y
        STA @DST
        BCC +
        INC @DST + 1
        ;; @NBY = 6 * n (no. of bytes to be moved)
  !if caml_BE = 0 {
+       LDY # 6
        LDA (SP),Y                      ;ignore hi byte
        JSR caml_IntValx3
  } else {
+       LDY # 7
        LDA (SP),Y                      ;n
        JSR caml_IntValx3
  }
        ASL
        STA @NBY
        BCC +
        INC @NBY + 1
+       LDA ACCU
        STA @SRC
        LDA ACCU + 1
        STA @SRC + 1
        JSR caml_memcpy                 ;source and dest may overlap. {Y = 0}
        STY ACCU + 1
        LDA # <Val_unit
        STA ACCU                        ;ACCU <- ()
        RTS
}


!ifdef caml_PRIM__caml_array_sub {
caml_array_sub
        ;; allocate and return a subarray
        ;; ACCU = a
        ;; SP[0] = ofs
        ;; SP[1] = n
        ;; GC-safe: while caml_alloc may run a GC, ACCU is kept equal to the
        ;; array's start (a root) and the source address is computed after it.
@NB     = TMP                           ;no. of bytes to be copied
@TG     = TMP + 2                       ;tag of the new array
        ;; load tag
        LDY # -2
        DEC ACCU + 1
        LDA (ACCU),Y
        INC ACCU + 1
        STA @TG
        CMP # Double_array_tag
        BNE @ordinary
        ;; array of floats: @NB = 6 * n
  !if caml_BE = 0 {
        LDY # 2
        LDA (SP),Y                      ;ignore hi byte
        JSR caml_IntValx3
        ASL
        STA @NB
        LDA # 0
        ROL
        STA @NB + 1
        JMP @alloc
  } else {
        LDY # 3
        LDA (SP),Y                      ;n
        JSR caml_IntValx3
        ASL
        STA @NB
        LDA # 0
        ROL
        STA @NB + 1
        JMP @alloc
  }
@ordinary
        LDA # 0
        STA @TG
  !if caml_BE = 0 {
        LDY # 2
        LDA (SP),Y
        STA @NB
        INY
        LDA (SP),Y
        STA @NB + 1
        LDA @NB
        BNE +
        DEC @NB + 1
+       DEC @NB                         ;@NB = 2 * n
  } else {
        LDY # 3
        LDA (SP),Y                      ;n
        ASL
        STA @NB
        LDA # 0
        ROL
        STA @NB + 1                     ;@NB = 2 * n
  }
        ;; allocate subarray (an empty one is the atom 0)
@alloc  LDA @NB + 1
        LSR
        LDA @NB
        ROR
        TAX
        BNE +
        LDY # 0
        JMP caml_mkatom0
+       LDA @TG
        JSR caml_alloc                  ;ACCU = a is still a valid root
        ;; compute source address (ACCU may have been moved by the GC)
        LDY # 0
        LDA @TG
        CMP # Double_array_tag
        BEQ @floats
  !if caml_BE = 0 {
        CLC
        LDA ACCU
        ADC (SP),Y
        STA ACCU
        INY
        LDA ACCU + 1
        ADC (SP),Y
        STA ACCU + 1
        LDA ACCU
        BNE +
        DEC ACCU + 1
+       DEC ACCU                        ;ACCU := a + 2 * ofs
        JMP @copy
@floats LDA (SP),Y                      ;ofs, ignore hi byte
        JSR caml_IntValx3
  } else {
        INY
        LDA (SP),Y                      ;ofs
        LDX # ACCU
        JSR caml_ptr_add2A              ;ACCU := a + 2 * ofs
        JMP @copy
@floats INY
        LDA (SP),Y                      ;ofs
        JSR caml_IntValx3
  }
        LDX # ACCU
        JSR caml_ptr_add2A              ;ACCU := &a[ofs] (6 * ofs bytes)
        ;; copy bytes from source to destination
@copy   LSR @NB + 1
        LDY @NB
        JSR caml_blkcpy
        ;; ACCU <- subarray
        JMP caml_load_newblk
}

!ifdef caml_PRIM__caml_array_append {
caml_array_append
        ;; append two arrays
        ;; ACCU = arr1
        ;; SP[0] = arr2
        ;; GC-safe: ACCU and SP[0] are roots; arr2 is reloaded from the stack
        ;; after caml_alloc, and no cached/internal pointer lives across it.
@AUX    = TMP
@SIZE1  = TMP + 2
@SIZE2  = TMP + 4
        ;; load sizes and tag
        LDA (SP),Y                      ;{Y = 0}
        STA @AUX
        INY
        LDA (SP),Y
        STA @AUX + 1
        LDY # -1
        DEC ACCU + 1
        DEC @AUX + 1
        LDA (ACCU),Y
        STA @SIZE1
        LDA (@AUX),Y
        STA @SIZE2
        DEY
        LDA (ACCU),Y                    ;tag
        INC ACCU + 1                    ;ACCU = arr1 again (valid pointer)
        PHA
        LDA @SIZE2
        CLC
        ADC @SIZE1
        BCC +
        ;; exception if total size > 255
        PLA
        LDY # 0
        JMP @error
+       TAX                             ;size
        BNE +
        PLA
        LDY # 0
        JMP caml_mkatom0                ;both arrays empty
+       PLA                             ;tag
        JSR caml_alloc                  ;ACCU and SP[0] updated if GC
        LDA BLK
        STA @AUX                        ;save ptr to result
        LDA BLK + 1
        STA @AUX + 1
        ;; copy arr1 to dest
        LDA @SIZE1
        BEQ +
        ASL
        TAY
        JSR caml_blkcpy                 ;{BLK unchanged, Y = 0}
        ;; BLK <- &BLK[SIZE1]
+       LDA @SIZE1
        LDX # BLK
        JSR caml_ptr_add2A
        ;; ACCU <- arr2 (reloaded from the stack)
        LDY # 0
        LDA (SP),Y
        STA ACCU
        INY
        LDA (SP),Y
        STA ACCU + 1
        ;; copy arr2 to dest
        LDA @SIZE2
        BEQ +
        ASL
        TAY
        JSR caml_blkcpy
        ;; ACCU <- result
+       LDY # 0
        LDA @AUX
        STA ACCU
        LDA @AUX + 1
        STA ACCU + 1
        RTS
@error  +caml_raise Invalid_argument, "Array.append"
}

!ifdef caml_PRIM__caml_array_concat {
caml_array_concat
        ;; concatenate all arrays in a list
        ;; ACCU = list
@TAG    = TMP
@SIZE   = TMP + 1
@HEAD   = TMP + 2
@TAIL   = TMP + 4
@RESULT = TMP + 2
        DEY
        STY @TAG                        ;@TAG = -1
        INY
        STY @SIZE
        ;; return caml_atom0 if list = []
        LDA ACCU
        BIT caml_is_block
        BEQ +
        JMP caml_mkatom0
        ;; scan list and sum all arrays sizes
+       LDA (ACCU),Y
        STA @HEAD
        INY
        LDA (ACCU),Y
        STA @HEAD + 1
        INY
        LDA (ACCU),Y
        STA @TAIL
        INY
        LDA (ACCU),Y
        STA @TAIL + 1
        ;; get current array size and add it to @SIZE
-       LDY # -1
        DEC @HEAD + 1
        LDA (@HEAD),Y
        BEQ +
        CLC
        ADC @SIZE
        BCC ++
        +caml_raise Invalid_argument, "Array.concat"
++      STA @SIZE
        ;; only once: set @TAG from first non-empty array
        CPY @TAG                        ;test if @TAG = -1
        BNE +
        DEY
        LDA (@HEAD),Y
        STA @TAG
        INY
        ;; set @HEAD to next list element, @TAIL to rest
+       INY
        LDA @TAIL
        BIT caml_is_block               ;end of list?
        BNE @alloc                      ;Z=0: not a block, i.e. []: exit loop
        LDA (@TAIL),Y                   ;no:   continue
        STA @HEAD
        INY
        LDA (@TAIL),Y
        STA @HEAD + 1
        INY
        LDA (@TAIL),Y
        TAX
        INY
        LDA (@TAIL),Y
        STX @TAIL
        STA @TAIL + 1
        JMP -
        ;; allocate destination array
@alloc  LDX @SIZE
        BNE +
        JMP caml_mkatom0
+       LDA @TAG
        JSR caml_alloc                  ;OK: ACCU (list) is a root, @TAIL reloaded below
        LDA BLK
        STA @RESULT
        LDA BLK + 1
        STA @RESULT + 1                 ;save dest address
        ;; scan list again and append all arrays
        LDY # 3
        LDA (ACCU),Y
        STA @TAIL + 1
        DEY
        LDA (ACCU),Y
        STA @TAIL
        DEY
        LDA (ACCU),Y
        TAX
        DEY
        LDA (ACCU),Y
        STX ACCU + 1
        STA ACCU
        ;; get current array size
-       LDY # -1
        DEC ACCU + 1
        LDA (ACCU),Y
        BEQ +                           ;skip if zero
        INC ACCU + 1
        TAX
        ASL
        TAY
        ;; copy array elements to destination
        JSR caml_blkcpy
        TXA
        ;; set BLK pointer to first element to be copied next
        LDX # BLK
        JSR caml_ptr_add2A
        ;; set ACCU to next list element, @TAIL to rest
+       LDY # 0
        LDA @TAIL
        BIT caml_is_block               ;end of list?
        BNE @eol                        ;Z=0: not a block, i.e. []: exit
        LDA (@TAIL),Y                   ;no:   continue
        STA ACCU
        INY
        LDA (@TAIL),Y
        STA ACCU + 1
        INY
        LDA (@TAIL),Y
        TAX
        INY
        LDA (@TAIL),Y
        STX @TAIL
        STA @TAIL + 1
        JMP -
        ;; set ACCU = destination array and return
@eol    LDA @RESULT
        STA ACCU
        LDA @RESULT + 1
        STA ACCU + 1
        RTS
}

!ifdef caml_PRIM__caml_array_fill {
caml_array_fill
        ;; a.(ofs) <- v; ...; a.(ofs+len-1) <- v (unsafe: ofs and len are
        ;; already checked by Array.fill, so they fit in a byte)
        ;; ACCU = array
        ;; SP[0] = ofs
        ;; SP[1] = len
        ;; SP[2] = v
        ;; No allocation: the GC cannot run.
@LEN    = TMP                           ;the operands of caml_fill_*
@NEW    = TMP + 1
caml_sort_ofs    = TMP + 3
        ;; load len; exit if zero
  !if caml_BE = 0 {
        LDY # 3
        LDA (SP),Y
        LSR
        DEY
        LDA (SP),Y
        ROR                             ;A = len (Val_int(len) >> 1)
        STA @LEN
  } else {
        LDY # 3
        LDA (SP),Y                      ;A = len
        STA @LEN
  }
        BEQ @done
        ;; load v
        LDY # 5
        LDA (SP),Y
        STA @NEW + 1
        DEY
        LDA (SP),Y
        STA @NEW
        ;; load the array tag
        LDY # -2
        DEC ACCU + 1
        LDA (ACCU),Y
        INC ACCU + 1
        TAX
        ;; BLK <- array
        LDA ACCU
        STA BLK
        LDA ACCU + 1
        STA BLK + 1
        ;; load ofs
  !if caml_BE = 0 {
        LDY # 1
        LDA (SP),Y
        LSR
        DEY
        LDA (SP),Y
        ROR                             ;A = ofs
        CPX # Double_array_tag
  } else {
        LDY # 1
        LDA (SP),Y                      ;A = ofs
        LDY # 0
        CPX # Double_array_tag
  }
        BEQ @float
        ;; ordinary array: BLK <- &a[ofs]
        LDX # BLK
        JSR caml_ptr_add2A              ;{Y = 0}
        JSR caml_fill_words
        BEQ @done                       ;Z = 1 (@LEN = 0 after the loop)
        ;; array of floats: BLK <- &a[ofs] = a + 3 * ofs words
@float  STA caml_sort_ofs
        ASL
        CLC
        ADC caml_sort_ofs                        ;A = 3 * ofs (ofs <= 85)
        LDX # BLK
        JSR caml_ptr_add2A              ;{Y = 0}
        JSR caml_fill_floats
@done   LDY # 0
        STY ACCU + 1
        LDA # <Val_unit
        STA ACCU                        ;ACCU <- ()
        RTS
}


}      ;; !zone caml_ARRAYS

;; -----------------------------------------------------------------------------
;; SPECIALIZED SORTS - ASSEMBLED WITH -O fast-sort, OR -O small-sort IF SMALLER.
;; With this option each sort primitive is a routine of its own, specialized
;; by the macros below on the element size, the kind of array and the
;; comparison: no run-time tests, no self-modifying code, the integers are
;; compared inline.  The decreasing order is obtained by swapping the
;; operands of the comparisons (self-modifying code, set in the prologue).
;; Without it, the primitives share the engine further on
;; (smaller when several types of sort are used).
;;
;; caml_SORT_SPEC is defined if the specialized routines are to be assembled:
;; with -O fast-sort always; with -O small-sort (and not -O fast-sort) only if
;; they take less room than the shared engine for the sorts that the program
;; uses (the primitives in the table).  The engine is paid once whatever the
;; number of sorts, so it is all or nothing: a mixed choice never wins.  The
;; sizes, in bytes, are measured (see below).  The lines below do not
;; begin with !ifdef, which tools/mkdepends takes for the start of a block.
;; -----------------------------------------------------------------------------
!ifdef caml_O_FASTSORT {
caml_SORT_SPEC = 1
}
!ifdef caml_O_SMALLSORT {
 !ifndef caml_O_FASTSORT {
  !set caml_ss_pint = 0 : !set caml_ss_pstr = 0 : !set caml_ss_pflo = 0
  !set caml_ss_lint = 0 : !set caml_ss_lstr = 0 : !set caml_ss_lflo = 0
  !set caml_ss_byte = 0
  !if 1 = 1 { !ifdef caml_PRIM__caml_nonstd_array_sort_int         { !set caml_ss_pint = 1 } }
  !if 1 = 1 { !ifdef caml_PRIM__caml_nonstd_array_sort_string      { !set caml_ss_pstr = 1 } }
  !if 1 = 1 { !ifdef caml_PRIM__caml_nonstd_array_sort_float       { !set caml_ss_pflo = 1 } }
  !if 1 = 1 { !ifdef caml_PRIM__caml_nonstd_largearray_sort_int    { !set caml_ss_lint = 1 } }
  !if 1 = 1 { !ifdef caml_PRIM__caml_nonstd_largearray_sort_string { !set caml_ss_lstr = 1 } }
  !if 1 = 1 { !ifdef caml_PRIM__caml_nonstd_largearray_sort_float  { !set caml_ss_lflo = 1 } }
  !if 1 = 1 { !ifdef caml_PRIM__caml_nonstd_bytes_sort             { !set caml_ss_byte = 1 } }
  !set caml_ss_plain = caml_ss_pint | caml_ss_pstr | caml_ss_pflo
  !set caml_ss_large = caml_ss_lint | caml_ss_lstr | caml_ss_lflo
  !set caml_ss_arr = caml_ss_plain | caml_ss_large
  ;; gain = size of the shared engine - size of the specialized routines, for
  ;; the sorts that the program uses: the engine (~695) is paid once, the
  ;; specialized routines are paid one by one.  The coefficients come from a
  ;; fit of the sizes of the programs that use each of the 127 combinations of
  ;; the 7 primitives (the error is at most 18 bytes, the smallest gain in
  ;; absolute value is 18, and the sign is always right): measure them again if the sorts change.
  !set caml_ss_gain = 695 - 26 * caml_ss_arr + 23 * caml_ss_plain + 109 * caml_ss_large - 195 * caml_ss_byte - 351 * caml_ss_pint - 309 * caml_ss_pstr - 401 * caml_ss_pflo - 638 * caml_ss_lint - 596 * caml_ss_lstr - 669 * caml_ss_lflo
  !if caml_ss_gain > 0 {
caml_SORT_SPEC = 1
  }
 }
}
caml_sortf_ptr = TMP + 11               ;address of an element (2 bytes)

        ;; the variables (absolute memory: the comparison routines of the
        ;; runtime clobber ACCU and TMP)
!ifdef caml_AUX__caml_sortf_vars {
  !ifdef caml_SORT_SPEC {
caml_sortf_ar   !word 0                 ;plain: array - ES; large: array
caml_sortf_n    !word 0                 ;no. of elements
caml_sortf_i    !word 0
caml_sortf_k    !word 0
caml_sortf_b    !word 0
caml_sortf_c    !word 0
caml_sortf_t2   !word 0
caml_sortf_t3   !byte 0
caml_sortf_sel  !byte 0                 ;buffer holding the chosen child
caml_sortf_buf  !fill 18                ;E (offset 0), T (6), Q (12)
  }
}

        ;; the variables of the counting sort of Bytes.sort
!ifdef caml_AUX__caml_sortb_vars {
  !ifdef caml_SORT_SPEC {
caml_sortb_d    !byte 0                 ;<> 0: decreasing order
caml_sortb_sgn  !byte 0                 ;$80: signed bytes, 0: unsigned
caml_sortb_rem  !word 0                 ;characters still to count
caml_sortb_big  !byte 0                 ;the value whose counter wrapped
caml_sortb_flag !byte 0                 ;<> 0: that counter is 256 more
caml_sortb_v    !byte 0                 ;current value
caml_sortb_dir  !byte 0                 ;+1 or -1
caml_sortb_iter !byte 0                 ;values still to visit
caml_sortb_cn   !word 0                 ;copies of the value still to write
  }
}

        ;; comparison routines: N := (buffer X) < (buffer Y)
!ifdef caml_AUX__caml_sortf_lt_str {
  !ifdef caml_SORT_SPEC {
caml_sortf_lt_str
        LDA caml_sortf_buf,X
        STA ACCU
        LDA caml_sortf_buf + 1,X
        STA ACCU + 1
        LDA caml_sortf_buf,Y
        STA TMP
        LDA caml_sortf_buf + 1,Y
        STA TMP + 1
        JMP caml_compare_val_string_tag ;A = -1/0/1, N set if -1
  }
}

!ifdef caml_AUX__caml_sortf_lt_flo {
  !ifdef caml_SORT_SPEC {
caml_sortf_lt_flo
        CLC
        TXA
        ADC # <caml_sortf_buf
        STA ACCU
        LDA # >caml_sortf_buf
        ADC # 0
        STA ACCU + 1
        CLC
        TYA
        ADC # <caml_sortf_buf
        STA TMP
        LDA # >caml_sortf_buf
        ADC # 0
        STA TMP + 1
        LDA # 1                         ;total ordering (nan < -inf < ...)
        STA TMP + 5
        JMP caml_compare_val_double_tag
  }
}

        ;; decreasing order: A = 0 (increasing) or <> 0 (decreasing).  The
        ;; operands of the comparison are swapped by patching the operands of
        ;; the STAs of caml_sortf_lt_str (offsets 4, 9, 14, 19) and the TXA and
        ;; TYA of caml_sortf_lt_flo (offsets 1, 13).
!ifdef caml_AUX__caml_sortf_smc_str {
  !ifdef caml_SORT_SPEC {
caml_sortf_smc_str
        LDX # ACCU
        LDY # TMP
        CMP # 0
        BEQ +
        LDX # TMP
        LDY # ACCU
+       STX caml_sortf_lt_str + 4
        INX
        STX caml_sortf_lt_str + 9
        STY caml_sortf_lt_str + 14
        INY
        STY caml_sortf_lt_str + 19
        RTS
  }
}

!ifdef caml_AUX__caml_sortf_smc_flo {
  !ifdef caml_SORT_SPEC {
caml_sortf_smc_flo
        LDX # $8A                       ;TXA
        LDY # $98                       ;TYA
        CMP # 0
        BEQ +
        LDX # $98
        LDY # $8A
+       STX caml_sortf_lt_flo + 1
        STY caml_sortf_lt_flo + 13
        RTS
  }
}

        ;; N := (buffer X) < (buffer Y); .ty = 0: int, 1: string, 2: float
!macro caml_sortf_lt .ty {
  !if .ty = 0 {
  !if caml_BE = 0 {
        LDA caml_sortf_buf,X
        CMP caml_sortf_buf,Y
        LDA caml_sortf_buf + 1,X
        SBC caml_sortf_buf + 1,Y
        BVC +
  } else {
        LDA caml_sortf_buf + 1,X
        CMP caml_sortf_buf + 1,Y
        LDA caml_sortf_buf,X
        SBC caml_sortf_buf,Y
        BVC +
  }
        EOR # $80
+
  } elif .ty = 1 {
        JSR caml_sortf_lt_str
  } else {
        JSR caml_sortf_lt_flo
  }
}

        ;; copy .es bytes: buffer at X <- (caml_sortf_ptr) (.dir = 0) or (caml_sortf_ptr) <- buffer
!macro caml_sortf_copy .es, .dir {
        LDY # 0
  !for .j, 1, .es {
    !if .dir = 0 {
        LDA (caml_sortf_ptr),Y
        STA caml_sortf_buf,X
    } else {
        LDA caml_sortf_buf,X
        STA (caml_sortf_ptr),Y
    }
    !if .j < .es {
        INY
        INX
    }
  }
        RTS
}

        ;; the sort of a plain array (at most 255 words, so the indices are
        ;; bytes); .es = element size (2 or 6), .ty = type of the elements
        ;; ACCU = array, SP[0] = desc
!macro caml_sortf8 .es, .ty {
  !if caml_BE = 0 {
        LDY # 0
        LDA (SP),Y
        AND # 2
  } else {
        LDY # 1
        LDA (SP),Y
        AND # 1
  }
  !if .ty = 0 {                         ;decreasing: swap the operands of the
        TAX                             ; inline comparisons, at @s1 and @s2:
        BEQ .asc                        ; LDA abs,X (BD) / CMP abs,Y (D9) /
        LDA # $B9                       ; LDA abs,X (BD) / SBC abs,Y (F9)
        LDX # $DD                       ; become LDA abs,Y (B9) / CMP abs,X (DD)
        LDY # $FD                       ; / LDA abs,Y (B9) / SBC abs,X (FD)
        BNE .patch                      ;BNE=JMP
.asc    LDA # $BD
        LDX # $D9
        LDY # $F9
.patch  STA @s1
        STA @s1 + 6
        STA @s2
        STA @s2 + 6
        STX @s1 + 3
        STX @s2 + 3
        STY @s1 + 9
        STY @s2 + 9
  } elif .ty = 1 {
        JSR caml_sortf_smc_str
  } else {
        JSR caml_sortf_smc_flo
  }
        SEC                             ;ar := array - ES, so that the element
        LDA ACCU                        ; number j (1-based) is at ar + ES * j
        SBC # .es
        STA caml_sortf_ar
        LDA ACCU + 1
        SBC # 0
        STA caml_sortf_ar + 1
        LDY # -1                        ;A := size of the block
        DEC ACCU + 1
        LDA (ACCU),Y
        INC ACCU + 1
  !if .es = 6 {
        LDX # 0                         ;A := A / 3
-       SEC
        SBC # 3
        BCC +
        INX
        BCS -
+       TXA
  }
        STA caml_sortf_n
        CMP # 2
        BCS @go
        JMP @done
        ;; build the heap: I = n/2 downto 1
@go     LSR
        STA caml_sortf_i
@build  LDA caml_sortf_i                ;E := a[I]
        LDX # 0
        JSR @ld
        LDA caml_sortf_i                ;K := I; B := N
        STA caml_sortf_k
        LDA caml_sortf_n
        STA caml_sortf_b
        JSR @sift
        DEC caml_sortf_i
        BNE @build
        ;; extract the maximum: I = n downto 2
        LDA caml_sortf_n
        STA caml_sortf_i
@ext    LDA caml_sortf_i                ;E := a[I]
        LDX # 0
        JSR @ld
        LDA # 1                         ;T := a[1]
        LDX # 6
        JSR @ld
        LDA caml_sortf_i                ;a[I] := T
        LDX # 6
        JSR @st
        LDA # 1                         ;K := 1; B := I - 1
        STA caml_sortf_k
        LDX caml_sortf_i
        DEX
        STX caml_sortf_b
        JSR @sift
        DEC caml_sortf_i
        LDA caml_sortf_i
        CMP # 2
        BCS @ext
@done   LDY # 0
        STY ACCU + 1
        LDA # <Val_unit
        STA ACCU                        ;ACCU <- ()
        RTS

        ;; sift E down from the hole K in the heap a[1..B]
@sift   LDA caml_sortf_k                ;C := 2 * K
        ASL
        BCS @put                        ;C > 255: no children
        STA caml_sortf_c
        CMP caml_sortf_b
        BEQ @one                        ;C = B: one child only
        BCS @put                        ;C > B: no children
        LDA caml_sortf_c                ;Q := a[C]; T := a[C+1]
        LDX # 12
        JSR @ld
        LDA caml_sortf_c
        CLC
        ADC # 1
        LDX # 6
        JSR @ld
        LDX # 12                        ;Q < T ?
        LDY # 6
@s1
        +caml_sortf_lt .ty
        BMI @right
        LDA # 12                        ;no: the child is Q
        STA caml_sortf_sel
        BNE @cmpe                       ;BNE=JMP
@right  INC caml_sortf_c                ;yes: C := C + 1, the child is T
        LDA # 6
        STA caml_sortf_sel
        BNE @cmpe                       ;BNE=JMP
@one    LDA caml_sortf_c                ;T := a[C]
        LDX # 6
        JSR @ld
        LDA # 6
        STA caml_sortf_sel
@cmpe   LDX # 0                         ;E < child ?
        LDY caml_sortf_sel
@s2
        +caml_sortf_lt .ty
        BPL @put                        ;no: the hole is at its place
        LDA caml_sortf_k                ;yes: a[K] := child; K := C
        LDX caml_sortf_sel
        JSR @st
        LDA caml_sortf_c
        STA caml_sortf_k
        JMP @sift
@put    LDA caml_sortf_k                ;a[K] := E
        LDX # 0
        ;; a[A] := buffer at offset X
@st     JSR @adr
        +caml_sortf_copy .es, 1
        ;; buffer at offset X := a[A]
@ld     JSR @adr
        +caml_sortf_copy .es, 0
        ;; caml_sortf_ptr := ar + ES * A  (A is a byte; X is preserved)
@adr
  !if .es = 2 {
        ASL
        STA caml_sortf_ptr
        LDA # 0
        ROL
        STA caml_sortf_ptr + 1
  } else {
        ASL                             ;caml_sortf_ptr := 2 * A
        STA caml_sortf_ptr
        LDA # 0
        ROL
        STA caml_sortf_ptr + 1
        LDA caml_sortf_ptr                        ;t2 := 2 * A; caml_sortf_ptr := 4 * A + 2 * A
        STA caml_sortf_t2
        LDA caml_sortf_ptr + 1
        STA caml_sortf_t2 + 1
        ASL caml_sortf_ptr
        ROL caml_sortf_ptr + 1
        CLC
        LDA caml_sortf_ptr
        ADC caml_sortf_t2
        STA caml_sortf_ptr
        LDA caml_sortf_ptr + 1
        ADC caml_sortf_t2 + 1
        STA caml_sortf_ptr + 1
  }
        CLC
        LDA caml_sortf_ptr
        ADC caml_sortf_ar
        STA caml_sortf_ptr
        LDA caml_sortf_ptr + 1
        ADC caml_sortf_ar + 1
        STA caml_sortf_ptr + 1
        RTS
}

        ;; the sort of a large array (indices are words; the array is an array
        ;; of chunks of 64 elements); .es, .ty as above
        ;; ACCU = array, SP[0] = desc
!macro caml_sortf16 .es, .ty {
  !if caml_BE = 0 {
        LDY # 0
        LDA (SP),Y
        AND # 2
  } else {
        LDY # 1
        LDA (SP),Y
        AND # 1
  }
  !if .ty = 0 {                         ;decreasing: swap the operands of the
        TAX                             ; inline comparisons, at @s1 and @s2:
        BEQ .asc                        ; LDA abs,X (BD) / CMP abs,Y (D9) /
        LDA # $B9                       ; LDA abs,X (BD) / SBC abs,Y (F9)
        LDX # $DD                       ; become LDA abs,Y (B9) / CMP abs,X (DD)
        LDY # $FD                       ; / LDA abs,Y (B9) / SBC abs,X (FD)
        BNE .patch                      ;BNE=JMP
.asc    LDA # $BD
        LDX # $D9
        LDY # $F9
.patch  STA @s1
        STA @s1 + 6
        STA @s2
        STA @s2 + 6
        STX @s1 + 3
        STX @s2 + 3
        STY @s1 + 9
        STY @s2 + 9
  } elif .ty = 1 {
        JSR caml_sortf_smc_str
  } else {
        JSR caml_sortf_smc_flo
  }
        LDA ACCU
        STA caml_sortf_ar
        LDA ACCU + 1
        STA caml_sortf_ar + 1
        LDY # -1                        ;A := no. of chunks
        DEC ACCU + 1
        LDA (ACCU),Y
        INC ACCU + 1
        TAX
        BNE +
        JMP @done                       ;empty
+       DEX
        STX caml_sortf_t2               ;t2 := no. of chunks - 1
        TXA                             ;TMP := arr + 2 * (chunks - 1)
        ASL
        STA TMP
        LDA # 0
        ROL
        STA TMP + 1
        CLC
        LDA TMP
        ADC caml_sortf_ar
        STA TMP
        LDA TMP + 1
        ADC caml_sortf_ar + 1
        STA TMP + 1
        LDY # 0                         ;the last chunk
        LDA (TMP),Y
        TAX
        INY
        LDA (TMP),Y
        STA TMP + 1
        STX TMP
        LDY # -1                        ;A := its size
        DEC TMP + 1
        LDA (TMP),Y
  !if .es = 6 {
        LDX # 0                         ;A := A / 3
-       SEC
        SBC # 3
        BCC +
        INX
        BCS -
+       TXA
  }
        STA caml_sortf_n                ;n := 64 * (chunks - 1) + its length
        LDA caml_sortf_t2
        LSR
        LSR
        STA caml_sortf_n + 1
        LDA caml_sortf_t2
        AND # 3
        ASL
        ASL
        ASL
        ASL
        ASL
        ASL
        CLC
        ADC caml_sortf_n
        STA caml_sortf_n
        BCC +
        INC caml_sortf_n + 1
+       LDA caml_sortf_n + 1
        BNE @go
        LDA caml_sortf_n
        CMP # 2
        BCS @go
        JMP @done
        ;; build the heap: I = n/2 downto 1
@go     LDA caml_sortf_n + 1
        LSR
        STA caml_sortf_i + 1
        LDA caml_sortf_n
        ROR
        STA caml_sortf_i
@build  LDA caml_sortf_i                ;E := a[I]
        LDY caml_sortf_i + 1
        LDX # 0
        JSR @ld
        LDA caml_sortf_i                ;K := I; B := N
        STA caml_sortf_k
        LDA caml_sortf_i + 1
        STA caml_sortf_k + 1
        LDA caml_sortf_n
        STA caml_sortf_b
        LDA caml_sortf_n + 1
        STA caml_sortf_b + 1
        JSR @sift
        LDA caml_sortf_i                ;I := I - 1
        BNE +
        DEC caml_sortf_i + 1
+       DEC caml_sortf_i
        LDA caml_sortf_i
        ORA caml_sortf_i + 1
        BNE @build
        ;; extract the maximum: I = n downto 2
        LDA caml_sortf_n
        STA caml_sortf_i
        LDA caml_sortf_n + 1
        STA caml_sortf_i + 1
@ext    LDA caml_sortf_i                ;E := a[I]
        LDY caml_sortf_i + 1
        LDX # 0
        JSR @ld
        LDA # 1                         ;T := a[1]
        LDY # 0
        LDX # 6
        JSR @ld
        LDA caml_sortf_i                ;a[I] := T
        LDY caml_sortf_i + 1
        LDX # 6
        JSR @st
        LDA # 1                         ;K := 1
        STA caml_sortf_k
        LDA # 0
        STA caml_sortf_k + 1
        LDA caml_sortf_i                ;B := I - 1
        SEC
        SBC # 1
        STA caml_sortf_b
        LDA caml_sortf_i + 1
        SBC # 0
        STA caml_sortf_b + 1
        JSR @sift
        LDA caml_sortf_i                ;I := I - 1
        BNE +
        DEC caml_sortf_i + 1
+       DEC caml_sortf_i
        LDA caml_sortf_i + 1
        BNE @ext
        LDA caml_sortf_i
        CMP # 2
        BCS @ext
@done   LDY # 0
        STY ACCU + 1
        LDA # <Val_unit
        STA ACCU                        ;ACCU <- ()
        RTS

        ;; sift E down from the hole K in the heap a[1..B]
@sift   LDA caml_sortf_k                ;C := 2 * K
        ASL
        STA caml_sortf_c
        LDA caml_sortf_k + 1
        ROL
        STA caml_sortf_c + 1
        LDA caml_sortf_b                ;B < C: no children
        CMP caml_sortf_c
        LDA caml_sortf_b + 1
        SBC caml_sortf_c + 1
        BCS +
        JMP @put
+
        LDA caml_sortf_c                ;C = B: one child only
        CMP caml_sortf_b
        BNE @two
        LDA caml_sortf_c + 1
        CMP caml_sortf_b + 1
        BEQ @one
@two    LDA caml_sortf_c                ;Q := a[C]; T := a[C+1]
        LDY caml_sortf_c + 1
        LDX # 12
        JSR @ld
        LDA caml_sortf_c
        LDY caml_sortf_c + 1
        CLC
        ADC # 1
        BCC +
        INY
+       LDX # 6
        JSR @ld
        LDX # 12                        ;Q < T ?
        LDY # 6
@s1
        +caml_sortf_lt .ty
        BMI @right
        LDA # 12                        ;no: the child is Q
        STA caml_sortf_sel
        BNE @cmpe                       ;BNE=JMP
@right  INC caml_sortf_c                ;yes: C := C + 1, the child is T
        BNE +
        INC caml_sortf_c + 1
+       LDA # 6
        STA caml_sortf_sel
        BNE @cmpe                       ;BNE=JMP
@one    LDA caml_sortf_c                ;T := a[C]
        LDY caml_sortf_c + 1
        LDX # 6
        JSR @ld
        LDA # 6
        STA caml_sortf_sel
@cmpe   LDX # 0                         ;E < child ?
        LDY caml_sortf_sel
@s2
        +caml_sortf_lt .ty
        BPL @put                        ;no: the hole is at its place
        LDA caml_sortf_k                ;yes: a[K] := child; K := C
        LDY caml_sortf_k + 1
        LDX caml_sortf_sel
        JSR @st
        LDA caml_sortf_c
        STA caml_sortf_k
        LDA caml_sortf_c + 1
        STA caml_sortf_k + 1
        JMP @sift
@put    LDA caml_sortf_k                ;a[K] := E
        LDY caml_sortf_k + 1
        LDX # 0
        ;; a[Y:A] := buffer at offset X
@st     JSR @adr
        +caml_sortf_copy .es, 1
        ;; buffer at offset X := a[Y:A]
@ld     JSR @adr
        +caml_sortf_copy .es, 0
        ;; caml_sortf_ptr := address of the element number Y:A (1-based);
        ;; X is preserved
@adr    SEC                             ;e := Y:A - 1 (0-based)
        SBC # 1
        STA caml_sortf_ptr
        TYA
        SBC # 0
        STA caml_sortf_ptr + 1
        LDA caml_sortf_ptr              ;ptr+1 := chunk number = e / 64
        ASL
        ROL caml_sortf_ptr + 1
        ASL
        ROL caml_sortf_ptr + 1
        LDA caml_sortf_ptr              ;t2 := ES * (e mod 64)
        AND # 63
        ASL
  !if .es = 2 {
        STA caml_sortf_t2
        LDA # 0
        STA caml_sortf_t2 + 1
  } else {
        STA caml_sortf_t2               ;2 * w
        ASL                             ;4 * w
        CLC
        ADC caml_sortf_t2
        STA caml_sortf_t2
        LDA # 0
        ROL
        STA caml_sortf_t2 + 1
  }
        LDA caml_sortf_ptr + 1          ;ptr := arr + 2 * chunk
        ASL
        STA caml_sortf_ptr
        LDA # 0
        ROL
        STA caml_sortf_ptr + 1
        CLC
        LDA caml_sortf_ptr
        ADC caml_sortf_ar
        STA caml_sortf_ptr
        LDA caml_sortf_ptr + 1
        ADC caml_sortf_ar + 1
        STA caml_sortf_ptr + 1
        LDY # 0                         ;ptr := the chunk + t2
        LDA (caml_sortf_ptr),Y
        STA caml_sortf_t3
        INY
        LDA (caml_sortf_ptr),Y
        STA caml_sortf_ptr + 1
        LDA caml_sortf_t3
        CLC
        ADC caml_sortf_t2
        STA caml_sortf_ptr
        LDA caml_sortf_ptr + 1
        ADC caml_sortf_t2 + 1
        STA caml_sortf_ptr + 1
        RTS
}

;; -----------------------------------------------------------------------------
;; Sorting of arrays of int, string and float (Array.sort_int, _string, _float,
;; and the same for LargeArray): a heap sort with the comparison done in
;; assembly (no closure is called), increasing or decreasing ("desc").
;; The heap is 1-based: a[k] is the element number k-1 of the array; the
;; children of k are 2k and 2k+1.  An element is ES bytes (2 for int and
;; string, 6 for float); the array is plain or, if LG <> 0, a large array
;; (an array of chunks of 64 elements).  Elements are moved through three
;; buffers (E, T, Q), as the comparison routines of the runtime clobber ACCU
;; and TMP: the state is kept in absolute memory.  No allocation: the GC
;; cannot run.
;; -----------------------------------------------------------------------------

!ifdef caml_AUX__caml_sort_engine {
  !ifndef caml_SORT_SPEC {
        ;; the variables, by byte offset from caml_sort_vars
caml_sort_vars
caml_sort_arr   !word 0                 ; 0: the array
caml_sort_n     !word 0                 ; 2: no. of elements
caml_sort_i     !word 0                 ; 4: loop variable
caml_sort_k     !word 0                 ; 6: hole of the sift-down
caml_sort_b     !word 0                 ; 8: last element of the heap
caml_sort_c     !word 0                 ;10: child
caml_sort_ix    !word 0                 ;index (0-based) for caml_sort_addr
caml_sort_t2    !word 0                 ;temporaries
caml_sort_d     !byte 0                 ;<> 0: decreasing order
caml_sort_es    !byte 2                 ;element size
caml_sort_lg    !byte 0                 ;<> 0: large array
caml_sort_buf   !fill 18                ;E (offset 0), T (6), Q (12)
caml_sort_ofs   !byte 0                 ;saved buffer offset

caml_sort_engine
@PTR    = TMP + 11                      ;address of an element (2 bytes)
        LDA caml_sort_n + 1
        BNE @go
        LDA caml_sort_n
        CMP # 2
        BCS @go
        JMP @done
        ;; build the heap: I = n/2 downto 1
@go     LDA caml_sort_n + 1
        LSR
        STA caml_sort_i + 1
        LDA caml_sort_n
        ROR
        STA caml_sort_i
@build  LDX # 4                         ;E := a[I]
        LDY # 1
        JSR @setix
        LDX # 0
        JSR @ld
        LDA caml_sort_i                 ;K := I; B := N
        STA caml_sort_k
        LDA caml_sort_i + 1
        STA caml_sort_k + 1
        LDA caml_sort_n
        STA caml_sort_b
        LDA caml_sort_n + 1
        STA caml_sort_b + 1
        JSR @sift
        LDA caml_sort_i                 ;I := I - 1
        BNE +
        DEC caml_sort_i + 1
+       DEC caml_sort_i
        LDA caml_sort_i
        ORA caml_sort_i + 1
        BNE @build
        ;; extract the maximum: I = n downto 2
        LDA caml_sort_n
        STA caml_sort_i
        LDA caml_sort_n + 1
        STA caml_sort_i + 1
@ext    LDX # 4                         ;E := a[I]
        LDY # 1
        JSR @setix
        LDX # 0
        JSR @ld
        LDA # 0                         ;T := a[1]
        STA caml_sort_ix
        STA caml_sort_ix + 1
        LDX # 6
        JSR @ld
        LDX # 4                         ;a[I] := T
        LDY # 1
        JSR @setix
        LDX # 6
        JSR @st
        LDA # 1                         ;K := 1
        STA caml_sort_k
        LDA # 0
        STA caml_sort_k + 1
        LDA caml_sort_i                 ;B := I - 1
        SEC
        SBC # 1
        STA caml_sort_b
        LDA caml_sort_i + 1
        SBC # 0
        STA caml_sort_b + 1
        JSR @sift
        LDA caml_sort_i                 ;I := I - 1
        BNE +
        DEC caml_sort_i + 1
+       DEC caml_sort_i
        LDA caml_sort_i + 1
        BNE @ext
        LDA caml_sort_i
        CMP # 2
        BCS @ext
@done   LDY # 0
        STY ACCU + 1
        LDA # <Val_unit
        STA ACCU                        ;ACCU <- ()
        RTS

        ;; sift E down from the hole K in the heap a[1..B]
@sift   LDA caml_sort_k                 ;C := 2 * K
        ASL
        STA caml_sort_c
        LDA caml_sort_k + 1
        ROL
        STA caml_sort_c + 1
        LDA caml_sort_b                 ;B < C: no children
        CMP caml_sort_c
        LDA caml_sort_b + 1
        SBC caml_sort_c + 1
        BCC @put
        LDA caml_sort_c                 ;C = B: one child only
        CMP caml_sort_b
        BNE @two
        LDA caml_sort_c + 1
        CMP caml_sort_b + 1
        BEQ @one
@two    LDX # 10                        ;Q := a[C]; T := a[C+1]
        LDY # 1
        JSR @setix
        LDX # 12
        JSR @ld
        LDX # 10
        LDY # 0
        JSR @setix
        LDX # 6
        JSR @ld
        LDX # 12                        ;Q < T ?
        LDY # 6
        JSR caml_sort_lt
        BMI @right
        LDY # 5                         ;no: T := Q
-       LDA caml_sort_buf + 12,Y
        STA caml_sort_buf + 6,Y
        DEY
        BPL -
        BMI @cmpe                       ;BMI=JMP
@right  INC caml_sort_c                 ;yes: C := C + 1
        BNE @cmpe
        INC caml_sort_c + 1
        BNE @cmpe                       ;BNE=JMP
@one    LDX # 10                        ;T := a[C]
        LDY # 1
        JSR @setix
        LDX # 6
        JSR @ld
@cmpe   LDX # 0                         ;E < T ?
        LDY # 6
        JSR caml_sort_lt
        BPL @put                        ;no: the hole is at its place
        LDX # 6                         ;yes: a[K] := T
        LDY # 1
        JSR @setix
        LDX # 6
        JSR @st
        LDA caml_sort_c                 ;K := C
        STA caml_sort_k
        LDA caml_sort_c + 1
        STA caml_sort_k + 1
        JMP @sift
@put    LDY # 5                         ;T := E
-       LDA caml_sort_buf,Y
        STA caml_sort_buf + 6,Y
        DEY
        BPL -
        LDX # 6                         ;a[K] := T
        LDY # 1
        JSR @setix
        LDX # 6
        ;; a[ix] := buffer at offset X
@st     STX caml_sort_ofs
        JSR @addr
        LDX caml_sort_ofs
        LDY # 0
-       LDA caml_sort_buf,X
        STA (@PTR),Y
        INX
        INY
        CPY caml_sort_es
        BNE -
        RTS
        ;; buffer at offset X := a[ix]
@ld     STX caml_sort_ofs
        JSR @addr
        LDX caml_sort_ofs
        LDY # 0
-       LDA (@PTR),Y
        STA caml_sort_buf,X
        INX
        INY
        CPY caml_sort_es
        BNE -
        RTS
        ;; ix := word variable at offset X, minus Y (0 or 1)
@setix  STY caml_sort_t2
        LDA caml_sort_vars,X
        SEC
        SBC caml_sort_t2
        STA caml_sort_ix
        LDA caml_sort_vars + 1,X
        SBC # 0
        STA caml_sort_ix + 1
        RTS
        ;; @PTR := address of the element number ix
@addr   LDA caml_sort_ix                ;W := ix (plain) or ix mod 64 (large)
        LDX caml_sort_ix + 1
        LDY caml_sort_lg
        BEQ +
        AND # 63
        LDX # 0
+       STA @PTR                        ;@PTR := 2 * W (W for bytes)
        STX @PTR + 1
        LDA caml_sort_es
        CMP # 1
        BEQ @e1
        ASL @PTR
        ROL @PTR + 1
@e1     LDA caml_sort_es
        CMP # 6
        BNE +
        LDA @PTR                        ;float: @PTR := 2 * W + 4 * W
        STA caml_sort_t2
        LDA @PTR + 1
        STA caml_sort_t2 + 1
        ASL @PTR
        ROL @PTR + 1
        CLC
        LDA @PTR
        ADC caml_sort_t2
        STA @PTR
        LDA @PTR + 1
        ADC caml_sort_t2 + 1
        STA @PTR + 1
+       LDA caml_sort_lg
        BEQ @plain
        LDA @PTR                        ;large array: save the offset in the
        STA caml_sort_t2                ; chunk, then find the chunk
        LDA @PTR + 1
        STA caml_sort_t2 + 1
        LDA caml_sort_ix                ;A := ix / 64 (< 256)
        LDX # 6
-       LSR
        DEX
        BNE -
        STA @PTR                        ;(@PTR is free: the offset is in t2)
        LDA caml_sort_ix + 1
        ASL
        ASL
        ORA @PTR                        ;A := chunk number
        ASL                             ;@PTR := arr + 2 * A
        STA @PTR
        LDA # 0
        ROL
        STA @PTR + 1
        CLC
        LDA @PTR
        ADC caml_sort_arr
        STA @PTR
        LDA @PTR + 1
        ADC caml_sort_arr + 1
        STA @PTR + 1
        LDY # 0                         ;@PTR := the chunk
        LDA (@PTR),Y
        TAX
        INY
        LDA (@PTR),Y
        STA @PTR + 1
        STX @PTR
        CLC                             ;@PTR += offset in the chunk
        LDA @PTR
        ADC caml_sort_t2
        STA @PTR
        LDA @PTR + 1
        ADC caml_sort_t2 + 1
        STA @PTR + 1
        RTS
@plain  CLC                             ;@PTR := arr + offset
        LDA @PTR
        ADC caml_sort_arr
        STA @PTR
        LDA @PTR + 1
        ADC caml_sort_arr + 1
        STA @PTR + 1
        RTS

        ;; N := (buffer at offset X) < (buffer at offset Y), in the order
        ;; requested (the comparison routine is patched in caml_sort_ltvec)
caml_sort_lt
        LDA caml_sort_d
        BEQ caml_sort_ltvec
        STX caml_sort_ofs                        ;decreasing order: swap X and Y
        TYA
        TAX
        LDY caml_sort_ofs
caml_sort_ltvec
        JMP $0000                       ;SMC: JMP caml_sort_lt_xxx
  }
}

        ;; common start: A:X = comparison routine, Y = element size;
        ;; ACCU = array, SP[0] = desc
        ;; On exit: A = size of the block (in words), Y = $FF (NOT 0).
!ifdef caml_AUX__caml_sort_start {
  !ifndef caml_SORT_SPEC {
caml_sort_start
        STA caml_sort_ltvec + 1
        STX caml_sort_ltvec + 2
        STY caml_sort_es
  !if caml_BE = 0 {
        LDY # 0
        LDA (SP),Y
        AND # 2
        STA caml_sort_d
  } else {
        LDY # 1
        LDA (SP),Y
        AND # 1
        STA caml_sort_d
  }
        LDA ACCU
        STA caml_sort_arr
        LDA ACCU + 1
        STA caml_sort_arr + 1
        LDY # -1                        ;A := size of the block
        DEC ACCU + 1
        LDA (ACCU),Y
        INC ACCU + 1
        RTS
  }
}

        ;; A := A / 3 if the element size is 6 (floats), A otherwise
        ;; On exit: Y = element size (NOT 0), X is destroyed if A is divided.
!ifdef caml_AUX__caml_sort_nelem {
  !ifndef caml_SORT_SPEC {
caml_sort_nelem
        LDY caml_sort_es
        CPY # 6
        BNE @ret
        LDX # 0
-       SEC
        SBC # 3
        BCC +
        INX
        BCS -
+       TXA
@ret    RTS
  }
}

!ifdef caml_AUX__caml_sort_plain {
  !ifndef caml_SORT_SPEC {
caml_sort_plain
        JSR caml_sort_start
        LDX # 0
        STX caml_sort_lg
        JSR caml_sort_nelem
        STA caml_sort_n
        LDA # 0
        STA caml_sort_n + 1
        JMP caml_sort_engine
  }
}

!ifdef caml_AUX__caml_sort_large {
  !ifndef caml_SORT_SPEC {
caml_sort_large
        JSR caml_sort_start             ;A := no. of chunks
        LDX # 1
        STX caml_sort_lg
        LDX # 0
        STX caml_sort_n + 1
        TAX
        BNE +
        STA caml_sort_n                 ;empty
        JMP caml_sort_engine
+       DEX
        STX caml_sort_t2                ;t2 := no. of chunks - 1
        TXA                             ;@PTR := arr + 2 * (chunks - 1)
        ASL
        STA TMP
        LDA # 0
        ROL
        STA TMP + 1
        CLC
        LDA TMP
        ADC caml_sort_arr
        STA TMP
        LDA TMP + 1
        ADC caml_sort_arr + 1
        STA TMP + 1
        LDY # 0                         ;the last chunk
        LDA (TMP),Y
        TAX
        INY
        LDA (TMP),Y
        STA TMP + 1
        STX TMP
        LDY # -1                        ;A := its size
        DEC TMP + 1
        LDA (TMP),Y
        JSR caml_sort_nelem
        STA caml_sort_n                 ;n := 64 * (chunks - 1) + its length
        LDA caml_sort_t2
        LSR
        LSR
        STA caml_sort_n + 1
        LDA caml_sort_t2
        AND # 3
        ASL
        ASL
        ASL
        ASL
        ASL
        ASL
        CLC
        ADC caml_sort_n
        STA caml_sort_n
        BCC +
        INC caml_sort_n + 1
+       JMP caml_sort_engine
  }
}

        ;; comparison routines: N := (buffer X) < (buffer Y)
!ifdef caml_AUX__caml_sort_lt_int {
  !ifndef caml_SORT_SPEC {
caml_sort_lt_int
  !if caml_BE = 0 {
        LDA caml_sort_buf,X
        CMP caml_sort_buf,Y
        LDA caml_sort_buf + 1,X
        SBC caml_sort_buf + 1,Y
        BVC +
  } else {
        LDA caml_sort_buf + 1,X
        CMP caml_sort_buf + 1,Y
        LDA caml_sort_buf,X
        SBC caml_sort_buf,Y
        BVC +
  }
        EOR # $80
+       RTS
  }
}

!ifdef caml_AUX__caml_sort_lt_str {
  !ifndef caml_SORT_SPEC {
caml_sort_lt_str
        LDA caml_sort_buf,X
        STA ACCU
        LDA caml_sort_buf + 1,X
        STA ACCU + 1
        LDA caml_sort_buf,Y
        STA TMP
        LDA caml_sort_buf + 1,Y
        STA TMP + 1
        JMP caml_compare_val_string_tag ;A = -1/0/1, N set if -1
  }
}

!ifdef caml_AUX__caml_sort_lt_flo {
  !ifndef caml_SORT_SPEC {
caml_sort_lt_flo
        CLC
        TXA
        ADC # <caml_sort_buf
        STA ACCU
        LDA # >caml_sort_buf
        ADC # 0
        STA ACCU + 1
        CLC
        TYA
        ADC # <caml_sort_buf
        STA TMP
        LDA # >caml_sort_buf
        ADC # 0
        STA TMP + 1
        LDA # 1                         ;total ordering (nan < -inf < ...)
        STA TMP + 5
        JMP caml_compare_val_double_tag
  }
}

!ifdef caml_AUX__caml_sort_lt_sbyte {
  !ifndef caml_SORT_SPEC {
caml_sort_lt_sbyte
        SEC
        LDA caml_sort_buf,X
        SBC caml_sort_buf,Y
        BVC +
        EOR # $80                       ;N set iff (X) < (Y), signed
+       RTS
  }
}

!ifdef caml_AUX__caml_sort_lt_byte {
  !ifndef caml_SORT_SPEC {
caml_sort_lt_byte
        LDA caml_sort_buf,X
        CMP caml_sort_buf,Y             ;C = 0 iff (X) < (Y), unsigned
        LDA # 0
        SBC # 0                         ;A = $FF (N set) iff C = 0
        RTS
  }
}

        ;; the primitives
!ifdef caml_PRIM__caml_nonstd_array_sort_int {
caml_nonstd_array_sort_int
  !ifdef caml_SORT_SPEC {
        +caml_sortf8 2, 0
        ;; fallthrough caml_sortf_vars
  } else {
        LDA # <caml_sort_lt_int
        LDX # >caml_sort_lt_int
        LDY # 2
        JMP caml_sort_plain
  }
}
!ifdef caml_PRIM__caml_nonstd_array_sort_string {
caml_nonstd_array_sort_string
  !ifdef caml_SORT_SPEC {
        +caml_sortf8 2, 1
        ;; fallthrough caml_sortf_smc_str
        ;; fallthrough caml_sortf_vars
        ;; fallthrough caml_sortf_lt_str
  } else {
        LDA # <caml_sort_lt_str
        LDX # >caml_sort_lt_str
        LDY # 2
        JMP caml_sort_plain
  }
}
!ifdef caml_PRIM__caml_nonstd_array_sort_float {
caml_nonstd_array_sort_float
  !ifdef caml_SORT_SPEC {
        +caml_sortf8 6, 2
        ;; fallthrough caml_sortf_smc_flo
        ;; fallthrough caml_sortf_vars
        ;; fallthrough caml_sortf_lt_flo
  } else {
        LDA # <caml_sort_lt_flo
        LDX # >caml_sort_lt_flo
        LDY # 6
        JMP caml_sort_plain
  }
}
!ifdef caml_PRIM__caml_nonstd_largearray_sort_int {
caml_nonstd_largearray_sort_int
  !ifdef caml_SORT_SPEC {
        +caml_sortf16 2, 0
        ;; fallthrough caml_sortf_vars
  } else {
        LDA # <caml_sort_lt_int
        LDX # >caml_sort_lt_int
        LDY # 2
        JMP caml_sort_large
  }
}
!ifdef caml_PRIM__caml_nonstd_largearray_sort_string {
caml_nonstd_largearray_sort_string
  !ifdef caml_SORT_SPEC {
        +caml_sortf16 2, 1
        ;; fallthrough caml_sortf_smc_str
        ;; fallthrough caml_sortf_vars
        ;; fallthrough caml_sortf_lt_str
  } else {
        LDA # <caml_sort_lt_str
        LDX # >caml_sort_lt_str
        LDY # 2
        JMP caml_sort_large
  }
}
!ifdef caml_PRIM__caml_nonstd_largearray_sort_float {
caml_nonstd_largearray_sort_float
  !ifdef caml_SORT_SPEC {
        +caml_sortf16 6, 2
        ;; fallthrough caml_sortf_smc_flo
        ;; fallthrough caml_sortf_vars
        ;; fallthrough caml_sortf_lt_flo
  } else {
        LDA # <caml_sort_lt_flo
        LDX # >caml_sort_lt_flo
        LDY # 6
        JMP caml_sort_large
  }
}

        ;; Bytes.sort: ACCU = bytes, SP[0] = desc, SP[1] = signed.  The shared
        ;; engine (bytes are compared as unsigned or signed) or, with
        ;; -O fast-sort (or -O small-sort if smaller), a counting sort: the counters are the 256 bytes of a
        ;; string allocated on the heap (the GC frees it), patched into
        ;; INC abs,X and LDA abs,X.  The string has at most 509 characters,
        ;; so at most one counter wraps at 256: it is recorded in
        ;; caml_sortb_big, caml_sortb_flag.
!ifdef caml_PRIM__caml_nonstd_bytes_sort {
caml_nonstd_bytes_sort
  !ifdef caml_SORT_SPEC {
        ;; fallthrough caml_sortb_vars
        ;; fallthrough caml_string_length_yx
  !if caml_BE = 0 {
        LDY # 0
        LDA (SP),Y
        AND # 2
        STA caml_sortb_d
        LDY # 2                         ;signed
        LDA (SP),Y
        AND # 2
        BEQ +
  } else {
        LDY # 1
        LDA (SP),Y
        AND # 1
        STA caml_sortb_d
        LDY # 3                         ;signed
        LDA (SP),Y
        AND # 1
        BEQ +
  }
        LDA # $80
+       STA caml_sortb_sgn
        LDY # 0
        JSR caml_string_length_yx       ;X:Y := n (Y low)
        STY caml_sortb_rem
        STX caml_sortb_rem + 1
        CPX # 0
        BNE @go
        CPY # 2
        BCS @go
        JMP @done
@go     LDA # String_tag                ;the counters
        LDX # 128
        JSR caml_alloc                  ;BLK := them, Y = 0 (ACCU is kept by
        LDA BLK                         ; the GC, and so is the string)
        STA @inc + 1
        STA @get + 1
        LDA BLK + 1
        STA @inc + 2
        STA @get + 2
        LDA # 0
        STA caml_sortb_flag
-       STA (BLK),Y                     ;clear them
        INY
        BNE -
        LDA ACCU
        STA TMP
        LDA ACCU + 1
        STA TMP + 1
        ;; count
@cnt    LDA (TMP),Y
        TAX
@inc    INC $FFFF,X                     ;SMC: counter[X] += 1
        BNE +
        STX caml_sortb_big              ;256 occurrences
        INC caml_sortb_flag
+       INY
        BNE +
        INC TMP + 1
+       LDA caml_sortb_rem
        BNE +
        DEC caml_sortb_rem + 1
+       DEC caml_sortb_rem
        LDA caml_sortb_rem
        ORA caml_sortb_rem + 1
        BNE @cnt
        ;; write the values in order
        LDA ACCU
        STA TMP
        LDA ACCU + 1
        STA TMP + 1
        LDY # 0
        LDA caml_sortb_d
        BEQ @asc
        LDA # 255                       ;decreasing: from 255 by -1
        LDX # $FF
        BNE @start                      ;BNE=JMP
@asc    LDA # 0                         ;increasing: from 0 by +1
        LDX # 1
@start  EOR caml_sortb_sgn              ;signed: from 128 (127 if decreasing)
        STA caml_sortb_v
        STX caml_sortb_dir
        LDA # 0
        STA caml_sortb_iter             ;256 values
@next   LDX caml_sortb_v
@get    LDA $FFFF,X                     ;SMC: counter[X]
        STA caml_sortb_cn
        LDA # 0
        STA caml_sortb_cn + 1
        CPX caml_sortb_big
        BNE @wr
        LDA caml_sortb_flag
        BEQ @wr
        INC caml_sortb_cn + 1           ;+ 256
@wr     LDA caml_sortb_cn
        ORA caml_sortb_cn + 1
        BEQ @adv
-       TXA
        STA (TMP),Y
        INY
        BNE +
        INC TMP + 1
+       LDA caml_sortb_cn
        BNE +
        DEC caml_sortb_cn + 1
+       DEC caml_sortb_cn
        LDA caml_sortb_cn
        ORA caml_sortb_cn + 1
        BNE -
@adv    LDA caml_sortb_v
        CLC
        ADC caml_sortb_dir
        STA caml_sortb_v
        DEC caml_sortb_iter
        BNE @next
@done   LDY # 0
        STY ACCU + 1
        LDA # <Val_unit
        STA ACCU                        ;ACCU <- ()
        RTS
  } else {
  !if caml_BE = 0 {
        LDY # 2                         ;signed ?
        LDA (SP),Y
        AND # 2
        BNE @sg
  } else {
        LDY # 3                         ;signed ?
        LDA (SP),Y
        AND # 1
        BNE @sg
  }
        LDA # <caml_sort_lt_byte
        LDX # >caml_sort_lt_byte
        BNE @go                         ;BNE=JMP
@sg     LDA # <caml_sort_lt_sbyte
        LDX # >caml_sort_lt_sbyte
@go     LDY # 1
        JSR caml_sort_start
        LDY # 0
        JSR caml_string_length_yx       ;X:Y := n
        STY caml_sort_n
        STX caml_sort_n + 1
        LDA # 0
        STA caml_sort_lg
        JMP caml_sort_engine
  }
}
