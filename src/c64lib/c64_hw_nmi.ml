(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 21-Apr-2026 Piero Furiesi
   
   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.
   
   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

(* The submodule [Nmi] of [C64_hw], in a unit of its own: [C64_hw.Nmi] is an alias of it, so
   that a program that does not use it does not link it. *)

external block : unit -> unit = "caml_nonstd_hw_nmi_block"
external unblock : unit -> unit = "caml_nonstd_hw_nmi_unblock"

type source = Cia2_a | Cia2_b

external clear_ : int -> unit = "caml_nonstd_irq_clear"

let code = function Cia2_a -> 6 | Cia2_b -> 7

let clear s = clear_ (code s)
