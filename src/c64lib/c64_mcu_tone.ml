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

(* The submodule [Tone] of [C64_mcu], in a unit of its own: [C64_mcu.Tone] is an alias of it, so
   that a program that does not use it does not link it. *)

external start_raw : int -> int -> bool = "caml_nonstd_up_tone"
external stop_raw : int -> unit = "caml_nonstd_up_tone_stop"
let start ?(pin = 6) hz = start_raw pin hz
let stop ?(pin = 6) () = stop_raw pin
