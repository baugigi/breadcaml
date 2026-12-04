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

(** 8-bit unsigned integers.

    A smallint is an integer in the range 0 to 255 that is stored in the
    high byte of the machine word, the low byte being the tag of the
    immediate values: the arithmetic and the bitwise operations work directly
    on that byte, with no conversion, and are small and fast primitives
    written in assembly. The arithmetic is {e modulo 256}: the result of an
    operation is the remainder of the mathematical result divided by 256, so
    there is no overflow error. With [-O fused-instr], the default of
    [bcamlopt], the calls of the simplest operations are replaced by
    instructions of the compiled code.

    A smallint is {e not} an [int] nor a [char]: its conversions from and to
    them (see {!of_int}, {!to_int}, {!of_char}, {!to_char}) are not free, but
    they are paid only at the beginning and at the end of a computation. The
    type is abstract: there is no coercion to [char].

    {b Comparisons.} The comparison operators of this module ([=], [<>], [<],
    [>], [<=], [>=], {!compare}, {!min}, {!max}) are monomorphic, and compare
    the smallints as unsigned numbers. Those of the standard library
    ([Stdlib.(=)], [Stdlib.compare]...) are correct for [=], [<>] and
    [Hashtbl.hash], but {e not} for the ordering when the smallints are
    greater than 127: do not use them, in particular on tuples, records or
    lists containing smallints. Write [Smallint.(a + b < c)] to use the
    operators of this module in an expression, or [module S = Smallint] and
    [S.(a + b < c)]: an [open Smallint] is discouraged, because it hides the
    comparison and arithmetic operators of the standard library, and the type
    checker then rejects them on [int].

    To know the carry or the overflow of an operation, you can use {!msb} on
    the operands and on the result.

    {i {b BreadCaml Note} This module does not exist in the OCaml standard
    library.} *)

type t
(** The type of smallints. *)

val zero : t
(** The smallint 0. *)

val one : t
(** The smallint 1. *)

val max_value : t
(** The smallint 255. *)

external of_int : int -> t = "caml_nonstd_smallint_of_int" [@@noalloc]
(** [of_int i] is the remainder of [i] divided by 256, taken in the range 0 to
    255 (so, [of_int (-1)] is 255). *)

external to_int : t -> int = "caml_nonstd_smallint_to_int" [@@noalloc]
(** [to_int x] is [x] as an integer in the range 0 to 255. *)

external to_signed_int : t -> int = "caml_nonstd_smallint_to_signed" [@@noalloc]
(** [to_signed_int x] is [x] as a signed integer in the range -128 to 127 (the
    bit 7 of [x] is the sign). *)

external of_char : char -> t = "caml_nonstd_smallint_of_int" [@@noalloc]
(** [of_char c] is the smallint with the code of [c]. *)

external to_char : t -> char = "caml_nonstd_smallint_to_int" [@@noalloc]
(** [to_char x] is the char with the code [x]. *)

external add : t -> t -> t = "caml_nonstd_smallint_add" [@@noalloc]
(** Addition, modulo 256. *)

external sub : t -> t -> t = "caml_nonstd_smallint_sub" [@@noalloc]
(** Subtraction, modulo 256. *)

external mul : t -> t -> t = "caml_nonstd_smallint_mul" [@@noalloc]
(** Multiplication, modulo 256. *)

external div : t -> t -> t = "caml_nonstd_smallint_div" [@@noalloc]
(** Integer division of unsigned numbers.
    @raise Division_by_zero if the second argument is 0. *)

external rem : t -> t -> t = "caml_nonstd_smallint_rem" [@@noalloc]
(** Remainder of the integer division of unsigned numbers.
    @raise Division_by_zero if the second argument is 0. *)

external neg : t -> t = "caml_nonstd_smallint_neg" [@@noalloc]
(** Unary negation, modulo 256: [neg x] is [256 - x] (0 for 0). *)

external succ : t -> t = "caml_nonstd_smallint_succ" [@@noalloc]
(** [succ x] is [x + 1], modulo 256. *)

external pred : t -> t = "caml_nonstd_smallint_pred" [@@noalloc]
(** [pred x] is [x - 1], modulo 256. *)

val incr : t ref -> unit
(** [incr r] is [r := succ !r]. *)

val decr : t ref -> unit
(** [decr r] is [r := pred !r]. *)

external logand : t -> t -> t = "caml_nonstd_smallint_and" [@@noalloc]
(** Bitwise logical and. *)

external logor : t -> t -> t = "caml_nonstd_smallint_or" [@@noalloc]
(** Bitwise logical or. *)

external logxor : t -> t -> t = "caml_nonstd_smallint_xor" [@@noalloc]
(** Bitwise logical exclusive or. *)

external lognot : t -> t = "caml_nonstd_smallint_not" [@@noalloc]
(** Bitwise logical negation: [lognot x] is [255 - x]. *)

external shift_left : t -> int -> t = "caml_nonstd_smallint_shl" [@@noalloc]
(** [shift_left x n] shifts [x] to the left by [n] bits, discarding the bits
    out of the bit 7. The result is 0 if [n] is 8 or more, or negative. *)

external shift_right : t -> int -> t = "caml_nonstd_smallint_shr" [@@noalloc]
(** [shift_right x n] shifts [x] to the right by [n] bits, inserting zeros.
    The result is 0 if [n] is 8 or more, or negative. *)

external shift_right_signed : t -> int -> t = "caml_nonstd_smallint_asr" [@@noalloc]
(** [shift_right_signed x n] shifts [x] to the right by [n] bits, replicating
    the bit 7. If [n] is 8 or more, or negative, the result is 0 or 255
    according to the bit 7 of [x]. *)

external msb : t -> bool = "caml_nonstd_smallint_msb" [@@noalloc]
(** [msb x] is [true] if the bit 7 of [x] is set, that is if [x >= 128] (if
    [x] is negative, as a signed number). *)

external equal : t -> t -> bool = "caml_nonstd_smallint_eq" [@@noalloc]
(** The equality. *)

external compare : t -> t -> int = "caml_nonstd_smallint_compare" [@@noalloc]
(** The total ordering, as unsigned numbers: the result is negative, zero or
    positive. *)

external compare_signed : t -> t -> int = "caml_nonstd_smallint_compare_signed" [@@noalloc]
(** [compare_signed x y] compares [x] and [y] as signed numbers in the range
    -128 to 127: the result is negative, zero or positive. *)

val min : t -> t -> t
(** The smaller of the two arguments, as unsigned numbers. *)

val max : t -> t -> t
(** The greater of the two arguments, as unsigned numbers. *)

(** {1 Operators} *)

external ( ~- ) : t -> t = "caml_nonstd_smallint_neg" [@@noalloc]
(** Same as {!neg}. *)

external ( + ) : t -> t -> t = "caml_nonstd_smallint_add" [@@noalloc]
(** Same as {!add}. *)

external ( - ) : t -> t -> t = "caml_nonstd_smallint_sub" [@@noalloc]
(** Same as {!sub}. *)

external ( * ) : t -> t -> t = "caml_nonstd_smallint_mul" [@@noalloc]
(** Same as {!mul}. *)

external ( / ) : t -> t -> t = "caml_nonstd_smallint_div" [@@noalloc]
(** Same as {!div}. *)

external ( mod ) : t -> t -> t = "caml_nonstd_smallint_rem" [@@noalloc]
(** Same as {!rem}. *)

external ( land ) : t -> t -> t = "caml_nonstd_smallint_and" [@@noalloc]
(** Same as {!logand}. *)

external ( lor ) : t -> t -> t = "caml_nonstd_smallint_or" [@@noalloc]
(** Same as {!logor}. *)

external ( lxor ) : t -> t -> t = "caml_nonstd_smallint_xor" [@@noalloc]
(** Same as {!logxor}. *)

external lnot : t -> t = "caml_nonstd_smallint_not" [@@noalloc]
(** Same as {!lognot}. *)

external ( lsl ) : t -> int -> t = "caml_nonstd_smallint_shl" [@@noalloc]
(** Same as {!shift_left}. *)

external ( lsr ) : t -> int -> t = "caml_nonstd_smallint_shr" [@@noalloc]
(** Same as {!shift_right}. *)

external ( asr ) : t -> int -> t = "caml_nonstd_smallint_asr" [@@noalloc]
(** Same as {!shift_right_signed}. *)

(** {2 Comparison operators}

    They compare the smallints as unsigned numbers (see the {e Comparisons}
    paragraph above). *)

external ( = ) : t -> t -> bool = "caml_nonstd_smallint_eq" [@@noalloc]
(** Same as {!equal}. *)

external ( <> ) : t -> t -> bool = "caml_nonstd_smallint_ne" [@@noalloc]
(** The negation of {!equal}. *)

external ( < ) : t -> t -> bool = "caml_nonstd_smallint_lt" [@@noalloc]
(** [x < y] is [compare x y < 0]. *)

external ( > ) : t -> t -> bool = "caml_nonstd_smallint_gt" [@@noalloc]
(** [x > y] is [compare x y > 0]. *)

external ( <= ) : t -> t -> bool = "caml_nonstd_smallint_le" [@@noalloc]
(** [x <= y] is [compare x y <= 0]. *)

external ( >= ) : t -> t -> bool = "caml_nonstd_smallint_ge" [@@noalloc]
(** [x >= y] is [compare x y >= 0]. *)

(** {1 Vectors} *)

(** Vectors of smallints.

    A [Smallint.Vec.t] is a [bytes] (see {!Bytes}): the smallints are stored
    one per byte, so a vector takes half of the memory of an [array] of
    smallints, and it can be sorted, copied and compared with the functions of
    [Bytes], to which it can be coerced with [(v :> bytes)]. It is a distinct
    type, and not a [Smallint.t array], because the functions of the {!Array}
    module cannot choose a representation according to the type of the
    elements. The structural equality and the [Stdlib.compare] of two
    vectors are those of two strings (the order is lexicographic, as unsigned
    numbers), and [Hashtbl.hash] works. *)
module Vec : sig

  type elt = t
  (** The type of the elements, that is {!Smallint.t}. *)

  type t = private bytes
  (** The type of the vectors. *)

  external length : t -> int = "%bytes_length"
  (** The number of elements. *)

  external get : t -> int -> elt = "caml_nonstd_smallint_vec_get" [@@noalloc]
  (** [get v i] is the element of index [i] of [v].
      @raise Invalid_argument if [i] is not a valid index of [v]. *)

  external set : t -> int -> elt -> unit = "caml_nonstd_smallint_vec_set"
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
end
