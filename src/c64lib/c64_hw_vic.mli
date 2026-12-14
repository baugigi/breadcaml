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

(** This is the module {!C64_hw.Vic}: use it with that name. *)

external peek : int -> int = "caml_nonstd_hw_vic_peek"
external poke : int -> int -> unit = "caml_nonstd_hw_vic_poke"
external peek8 : int -> Smallint.t = "caml_nonstd_hw_vic_peek8" "caml_nonstd_hw_vic_peek"
(** Like [peek], the result is a smallint. *)
external poke8 : int -> Smallint.t -> unit = "caml_nonstd_hw_vic_poke8" "caml_nonstd_hw_vic_poke"
(** Like [poke], the value is a smallint. *)
val mx : int -> int   (** offset of the X position of sprite [n] (0..7) *)
val my : int -> int   (** offset of the Y position of sprite [n] *)
val mc : int -> int   (** offset of the color of sprite [n] *)
val mx8 : int   val cr1 : int    val raster : int  val lpx : int
val lpy : int   val me : int     val cr2 : int     val mye : int
val vmcb : int  val irqst : int  val irqen : int   val mdp : int
val mmc : int   val mxe : int    val mm : int      val md : int
val ec : int    val b0c : int    val b1c : int     val b2c : int
val b3c : int   val mm0 : int    val mm1 : int
