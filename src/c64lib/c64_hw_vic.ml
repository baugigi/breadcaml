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

(* The submodule [Vic] of [C64_hw], in a unit of its own: [C64_hw.Vic] is an alias of it, so
   that a program that does not use it does not link it. *)

external peek : int -> int = "caml_nonstd_hw_vic_peek"
external poke : int -> int -> unit = "caml_nonstd_hw_vic_poke"
external peek8 : int -> Smallint.t = "caml_nonstd_hw_vic_peek8" "caml_nonstd_hw_vic_peek"
external poke8 : int -> Smallint.t -> unit = "caml_nonstd_hw_vic_poke8" "caml_nonstd_hw_vic_poke"
let mx8 = 0x10 and cr1 = 0x11 and raster = 0x12 and lpx = 0x13
and lpy = 0x14 and me = 0x15 and cr2 = 0x16 and mye = 0x17
and vmcb = 0x18 and irqst = 0x19 and irqen = 0x1A and mdp = 0x1B
and mmc = 0x1C and mxe = 0x1D and mm = 0x1E and md = 0x1F
and ec = 0x20 and b0c = 0x21 and b1c = 0x22 and b2c = 0x23
and b3c = 0x24 and mm0 = 0x25 and mm1 = 0x26
let mx n = 2 * n
let my n = 2 * n + 1
let mc n = 0x27 + n
