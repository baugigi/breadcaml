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

(** This is the module {!C64_mcu.Tone}: use it with that name. *)

val start : ?pin:int -> int -> bool
(** [start ~pin hz] (pin 6 by default) returns [false] if the arguments
    are invalid. The wave keeps running while the program does something
    else, until {!stop}. *)

val stop : ?pin:int -> unit -> unit
(** The pin returns to its port B latch value. *)
