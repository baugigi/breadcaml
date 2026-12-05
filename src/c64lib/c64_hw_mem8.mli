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

(** This is the module {!C64_hw.Mem8}: use it with that name. *)

val peek : ?ram:bool -> int -> Smallint.t
(** Like {!C64_hw.Mem.peek}, the result is a smallint. *)

val peek_at : ?ram:bool -> int -> int -> Smallint.t
(** Like {!C64_hw.Mem.peek_at}. *)

val fill : int -> int -> Smallint.t -> unit
(** [fill a len v]: like {!C64_hw.Mem.fill}, the value is a smallint
    (see {!C64_hw.Mem.fill8_at} for the page form). *)

val unsafe_fill : int -> int -> Smallint.t -> unit

val to_vec : ?ram:bool -> int -> int -> Smallint.Vec.t
(** [to_vec a len] is a vector with a copy of the [len] bytes from the
    address [a] (short form; [~ram:true] as in {!C64_hw.Mem.peek}). The bytes are
    read one at a time.
    @raise Invalid_argument if [len] is negative. *)

val of_vec : Smallint.Vec.t -> int -> unit
(** [of_vec v a] writes the elements of [v] from the address [a] (short
    form), with {!C64_hw.Mem.poke8}: it raises [Invalid_argument] if a byte is in
    the protected area. *)

val unsafe_of_vec : Smallint.Vec.t -> int -> unit
(** Like {!of_vec}, with {!C64_hw.Mem.unsafe_poke8}. *)
