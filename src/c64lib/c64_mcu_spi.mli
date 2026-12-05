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

(** This is the module {!C64_mcu.Spi}: use it with that name. *)

type t

val create : ?sck:int -> ?mosi:int -> ?miso:int -> ?mode:int ->
  ?delay:int -> unit -> t
(** Defaults: [sck] = PB0, [mosi] = PB1, [miso] = PB2 ([-1]: no input,
    reads return 0), [mode] 0..3 (CPOL * 2 + CPHA), [delay] 0..255.
    Sets the pin directions. @raise Invalid_argument on bad arguments. *)

val transfer : t -> int -> int
(** Sends a byte (0..255), returns the byte received. *)

val write : t -> int -> unit
val read : t -> int     (** Sends 0xFF. *)

val transfer_bytes : t -> ?pos:int -> ?len:int -> bytes -> unit
(** Full duplex, in place: the bytes are replaced by the bytes received.
    @raise Invalid_argument if the range is invalid. *)
