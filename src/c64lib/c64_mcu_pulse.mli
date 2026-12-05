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

(** This is the module {!C64_mcu.Pulse}: use it with that name. *)

val out : ?level:bool -> int -> us:int -> unit
(** [out pin ~us] drives [pin] to [level] (default [true]) for [us] us
    (about 60 us to 16 ms; the fixed overhead is compensated), then to the
    opposite level. *)

val width : ?level:bool -> ?timeout_ms:int -> int -> int
(** [width pin] waits for the next complete pulse at [level] (default
    [true]) on the input [pin] and measures its width in us (resolution
    ~12 cycles). Returns [-1] if it does not arrive within [timeout_ms]
    (default 100, max 4000) or lasts more than ~16 ms. *)
