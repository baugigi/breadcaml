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

(** This is the module {!C64_mcu.Gpio}: use it with that name. *)

type mode = Input | Output

val mode : int -> mode -> unit
val write : int -> bool -> unit
val read : int -> bool
val toggle : int -> unit
(** All raise [Invalid_argument] on a pin outside [0..8]. [write] only
    changes the latch: set the mode first (the latch of a pin that has
    never been written is 0). *)

val read_port : unit -> int      (** PB0..PB7 as one byte. *)
val write_port : int -> unit     (** All 8 latches at once. *)
