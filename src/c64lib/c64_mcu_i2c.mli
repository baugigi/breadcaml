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

(** This is the module {!C64_mcu.I2c}: use it with that name. *)

type t

val create : ?sda:int -> ?scl:int -> unit -> t   (** Default PB4, PB5. *)

val start : t -> unit
val stop : t -> unit
val write_byte : t -> int -> bool    (** [true] if acknowledged. *)
val read_byte : t -> ack:bool -> int

val probe : t -> int -> bool
(** [probe i2c addr]: a device answers at [addr]. *)

val write_reg : t -> int -> int -> int -> bool
(** [write_reg i2c addr reg v]: start, addr+W, reg, v, stop. *)

val read_reg : t -> int -> int -> int
(** [read_reg i2c addr reg]: write [reg], repeated start, read one byte;
    [-1] if the device does not answer. *)
