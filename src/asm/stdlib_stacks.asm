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
;;                                   STACK
;; -----------------------------------------------------------------------------

!zone caml_STACK {

!ifdef caml_PRIM__caml_ensure_stack_capacity {
        ;; ACCU = required space (ignored). Do nothing and return Val_unit.
	;; It is used solely by ocamlrun for stack expansion. OCamlclean has
	;; been patched to remove CCALLs to this primitive, except when the
	;; subsequent instruction reads the contents of ACCU -- in which case,
	;; it expects the value Val_unit.
caml_ensure_stack_capacity
        LDA # < Val_unit
        STA ACCU
        STY ACCU + 1
        RTS
}

}       ;; !zone caml_STACK

