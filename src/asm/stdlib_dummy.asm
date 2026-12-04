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
;;                                ALLOC DUMMY
;; -----------------------------------------------------------------------------

!zone caml_DUMMY {

!ifdef caml_PRIM__caml_alloc_dummy_function {
caml_alloc_dummy_function = caml_alloc_dummy
}
!ifdef caml_PRIM__caml_alloc_dummy {
        ;; allocate a dummy block for a recursive value (or function)
        ;; ACCU = size, (SP[0] = function arity, ignored)
caml_alloc_dummy
  !if caml_BE = 0 {
        LSR ACCU + 1
        LDA ACCU
        ROR
        BNE +                           ; size = 0
  } else {
        LDA ACCU + 1                    ;size (< 256)
        BNE +                           ; size = 0
  }
        JMP caml_mkatom0
        ;; allocate block
+       TAX
        TYA
        JSR caml_alloc
        JSR caml_block_fill0            ;fill fields with Val_zero
        JMP caml_load_newblk   
}

!ifdef caml_PRIM__caml_alloc_dummy_float {
        ;; allocate a dummy block for a recursive array/record of floats
        ;; ACCU = no. of floats
caml_alloc_dummy_float
        ;; ignore ACCU + 1, as 0 <= no. of floats <= 85
  !if caml_BE = 0 {
        LDA ACCU
        LSR
        BNE +                           ; Atom(0)
  } else {
        LDA ACCU + 1
        BNE +                           ; Atom(0)
  }
        JMP caml_mkatom0
        ;; X <- no. of floats * Double_wosize
  !if caml_BE = 0 {
+       CLC
        ADC ACCU
        TAX
        DEX
  } else {
+       ASL                             ;A := 2n
        CLC
        ADC ACCU + 1                    ;X := 3n
        TAX
  }
        ;; allocate block
        TYA                             ; A = Y = 0
        JSR caml_alloc
        JMP caml_load_newblk   
}

!ifdef caml_PRIM__caml_update_dummy {
        ;; update a dummy block with given value
        ;; ACCU = dummy, SP[0] = newval   {Y = 0 at entry and at exit}
caml_update_dummy
        ;; load newval size
        LDA (SP),Y
        STA TMP
        INY
        LDA (SP),Y
        STA TMP + 1
        LDY # -1
        DEC TMP + 1
        LDA (TMP),y
        BNE +
        ;; size = 0, update nothing
        INY                             ; Y = 0
        BEQ ++
        ;; tag(dummy) <- tag(newval)
+       TAX                             ; save size
        DEY
        DEC ACCU + 1
        LDA (TMP),y
        STA (ACCU),y
        INC ACCU + 1
        INC TMP + 1
        ;; copy newval fields into dummy ones. caml_blkcpy copies the fields from
        ;; ACCU to BLK, so: BLK := dummy, ACCU := newval (ACCU is set to ()
        ;; before returning).
        LDA ACCU
        STA BLK
        LDA ACCU + 1
        STA BLK + 1
        LDA TMP
        STA ACCU
        LDA TMP + 1
        STA ACCU + 1
        TXA                             ; reload size
        ASL
        TAY                             ; Y = 2 * size, Carry = MSB
        JSR caml_blkcpy
        ;; ACCU <- ()
++      STY ACCU + 1                    ; Y = 0
        LDA # <Val_unit
        STA ACCU
        RTS
}

}       ;; !zone caml_DUMMY
