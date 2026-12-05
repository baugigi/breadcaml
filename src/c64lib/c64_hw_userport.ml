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

(* The submodule [Userport] of [C64_hw], in a unit of its own: [C64_hw.Userport] is an alias of it, so
   that a program that does not use it does not link it. *)

external read : unit -> int = "caml_nonstd_up_read"
external write : int -> unit = "caml_nonstd_up_write"
external ddr : unit -> int = "caml_nonstd_up_ddr"
external set_ddr : int -> unit = "caml_nonstd_up_set_ddr"
external set_bits : int -> unit = "caml_nonstd_up_set"
external clear_bits : int -> unit = "caml_nonstd_up_clear"
external toggle_bits : int -> unit = "caml_nonstd_up_toggle"
external dir_out : int -> unit = "caml_nonstd_up_dir_out"
external dir_in : int -> unit = "caml_nonstd_up_dir_in"
external pa2_read : unit -> bool = "caml_nonstd_up_pa2_read"
external pa2_write : bool -> unit = "caml_nonstd_up_pa2_write"
external pa2_output : bool -> unit = "caml_nonstd_up_pa2_dir"
external flag2 : unit -> bool = "caml_nonstd_up_flag2"
