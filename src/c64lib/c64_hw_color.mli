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

(** This is the module {!C64_hw.Color}: use it with that name. *)

external peek : int -> int = "caml_nonstd_hw_color_peek"
external poke : int -> int -> unit = "caml_nonstd_hw_color_poke"
external peek8 : int -> Smallint.t = "caml_nonstd_hw_color_peek8" "caml_nonstd_hw_color_peek"
(** Like [peek], the result is a smallint. *)
external poke8 : int -> Smallint.t -> unit = "caml_nonstd_hw_color_poke8" "caml_nonstd_hw_color_poke"
(** Like [poke], the value is a smallint. *)
