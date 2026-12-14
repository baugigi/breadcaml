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

(** This is the module {!Smallint.Vec}: use it with that name. *)

type elt [@@immediate]
(** The type of the elements, that is {!Smallint.t} (which is defined as
    this one). *)

type t = private bytes
(** The type of the vectors. *)

external length : t -> int = "%bytes_length"
(** The number of elements. *)

external get : t -> int -> elt = "caml_nonstd_smallint_vec_get" [@@noalloc]
  [@@prim_in ("bcamlopt", "%bytes_safe_get")]
(** [get v i] is the element of index [i] of [v].
    @raise Invalid_argument if [i] is not a valid index of [v]. *)

external set : t -> int -> elt -> unit = "caml_nonstd_smallint_vec_set"
  [@@prim_in ("bcamlopt", "%bytes_safe_set")]
  [@@noalloc]
(** [set v i x] replaces the element of index [i] of [v] with [x].
    @raise Invalid_argument if [i] is not a valid index of [v]. *)

external to_bytes : t -> bytes = "%identity"
(** [to_bytes v] is [v] as a [bytes], with no copy: the bytes are the
    elements. Same as [(v :> bytes)]. *)

external of_bytes : bytes -> t = "%identity"
(** [of_bytes b] is [b] as a vector, with no copy: the elements are the
    bytes. The vector and [b] share the memory. *)

val create : int -> t
(** [create n] is a vector of [n] elements equal to 0.
    @raise Invalid_argument if [n] is negative or too large. *)

val make : int -> elt -> t
(** [make n x] is a vector of [n] elements equal to [x]. *)

val init : int -> (int -> elt) -> t
(** [init n f] is the vector of [n] elements [f 0], [f 1]... [f (n-1)]. *)

val copy : t -> t
(** A copy of the vector. *)

val sub : t -> int -> int -> t
(** [sub v ofs len] is the vector of the [len] elements of [v] that start
    at [ofs].
    @raise Invalid_argument if the range is not valid. *)

val fill : t -> int -> int -> elt -> unit
(** [fill v ofs len x] sets to [x] the [len] elements of [v] that start at
    [ofs].
    @raise Invalid_argument if the range is not valid. *)

val blit : t -> int -> t -> int -> int -> unit
(** [blit src sofs dst dofs len] copies [len] elements from [src], starting
    at [sofs], to [dst], starting at [dofs]; the ranges may overlap.
    @raise Invalid_argument if the ranges are not valid. *)

val append : t -> t -> t
(** The concatenation of two vectors. *)

val concat : t list -> t
(** The concatenation of the vectors of a list. *)

val sort : ?desc:bool -> ?signed:bool -> t -> unit
(** [sort v] sorts the elements of [v] in place, in increasing order as
    unsigned numbers. With [~desc:true] the order is the decreasing one,
    with [~signed:true] the elements are taken as signed numbers.
    It is {!Bytes.sort}, which is much smaller and faster than
    [Array.sort]. *)

val equal : t -> t -> bool
(** The equality of the vectors. *)

val compare : t -> t -> int
(** The lexicographic ordering, as unsigned numbers. *)

val iter : (elt -> unit) -> t -> unit
(** [iter f v] applies [f] to the elements of [v], from the first one. *)

val iteri : (int -> elt -> unit) -> t -> unit
(** Like {!iter}, with the index of the element too. *)

val map : (elt -> elt) -> t -> t
(** [map f v] is the vector of the results of [f] applied to the elements
    of [v]. *)

val fold_left : ('a -> elt -> 'a) -> 'a -> t -> 'a
(** [fold_left f a v] is [f (... (f (f a v.(0)) v.(1)) ...) v.(n-1)]. *)

val fold_right : (elt -> 'a -> 'a) -> t -> 'a -> 'a
(** [fold_right f v a] is [f v.(0) (f v.(1) (... (f v.(n-1) a) ...))]. *)

val exists : (elt -> bool) -> t -> bool
(** [exists p v] is true if at least one element satisfies [p]. *)

val for_all : (elt -> bool) -> t -> bool
(** [for_all p v] is true if all the elements satisfy [p]. *)

val of_list : elt list -> t
(** The vector of the elements of a list. *)

val to_list : t -> elt list
(** The list of the elements of a vector. *)
