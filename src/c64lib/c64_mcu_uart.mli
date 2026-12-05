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

(** This is the module {!C64_mcu.Uart}: use it with that name. *)

type t

val create : ?tx:int -> ?rx:int -> int -> t
(** [create baud] with [tx] (default PB2, idle high) and [rx] (default
    PB3). Baud: 250..14000. @raise Invalid_argument on bad arguments. *)

val write_byte : t -> int -> unit
val write_string : t -> string -> unit

val read_byte : ?timeout_ms:int -> t -> int
(** Waits (default 100 ms, max 4000) for a start bit and returns the byte;
    [-1] on timeout, [-2] on framing error (stop bit low). Characters
    arriving while the CPU is busy elsewhere are lost. *)
