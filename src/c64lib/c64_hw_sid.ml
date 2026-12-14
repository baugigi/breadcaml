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

(* The submodule [Sid] of [C64_hw], in a unit of its own: [C64_hw.Sid] is an alias of it, so
   that a program that does not use it does not link it. *)

external peek : int -> int = "caml_nonstd_hw_sid_peek"
external poke : int -> int -> unit = "caml_nonstd_hw_sid_poke"
external peek8 : int -> Smallint.t = "caml_nonstd_hw_sid_peek8" "caml_nonstd_hw_sid_peek"
external poke8 : int -> Smallint.t -> unit = "caml_nonstd_hw_sid_poke8" "caml_nonstd_hw_sid_poke"
let fl = 0 and fh = 1 and pwl = 2 and pwh = 3 and cr = 4 and ad = 5
and sr = 6
let voice n = 7 * (n - 1)
let fcl = 0x15 and fch = 0x16 and resflt = 0x17 and modvol = 0x18
and potx = 0x19 and poty = 0x1A and osc3 = 0x1B and env3 = 0x1C
