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

(** This is the module {!C64_hw.Sid}: use it with that name. *)

external peek : int -> int = "caml_nonstd_hw_sid_peek"
external poke : int -> int -> unit = "caml_nonstd_hw_sid_poke"
external peek8 : int -> Smallint.t = "caml_nonstd_hw_sid_peek8" "caml_nonstd_hw_sid_peek"
(** Like [peek], the result is a smallint. *)
external poke8 : int -> Smallint.t -> unit = "caml_nonstd_hw_sid_poke8" "caml_nonstd_hw_sid_poke"
(** Like [poke], the value is a smallint. *)
val voice : int -> int  (** [voice n]: offset of voice [n] (1..3); add
                            [fl], [fh], [pwl], [pwh], [cr], [ad], [sr]. *)
val fl : int  val fh : int  val pwl : int  val pwh : int
val cr : int  val ad : int  val sr : int
val fcl : int  val fch : int  val resflt : int  val modvol : int
val potx : int  val poty : int  val osc3 : int  val env3 : int
