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
    [bcamlnat], the calls of the simplest operations are replaced by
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

type t = CamlinternalVec.elt
(** The type of smallints. *)

val zero : t
(** The smallint 0. *)

val one : t
(** The smallint 1. *)

val max_value : t
(** The smallint 255. *)

external of_int : int -> t = "caml_nonstd_smallint_of_int" [@@noalloc] [@@val_in "bcamlopt"]
(** [of_int i] is the remainder of [i] divided by 256, taken in the range 0 to
    255 (so, [of_int (-1)] is 255). *)

external to_int : t -> int = "caml_nonstd_smallint_to_int" [@@noalloc] [@@prim_in ("bcamlopt", "%identity")]
(** [to_int x] is [x] as an integer in the range 0 to 255. *)

external to_signed_int : t -> int = "caml_nonstd_smallint_to_signed" [@@noalloc] [@@val_in "bcamlopt"]
(** [to_signed_int x] is [x] as a signed integer in the range -128 to 127 (the
    bit 7 of [x] is the sign). *)

external of_char : char -> t = "caml_nonstd_smallint_of_int" [@@noalloc] [@@prim_in ("bcamlopt", "%identity")]
(** [of_char c] is the smallint with the code of [c]. *)

external to_char : t -> char = "caml_nonstd_smallint_to_int" [@@noalloc] [@@prim_in ("bcamlopt", "%identity")]
(** [to_char x] is the char with the code [x]. *)

external add : t -> t -> t = "caml_nonstd_smallint_add" [@@noalloc] [@@val_in "bcamlopt"]
(** Addition, modulo 256. *)

external sub : t -> t -> t = "caml_nonstd_smallint_sub" [@@noalloc] [@@val_in "bcamlopt"]
(** Subtraction, modulo 256. *)

external mul : t -> t -> t = "caml_nonstd_smallint_mul" [@@noalloc] [@@val_in "bcamlopt"]
(** Multiplication, modulo 256. *)

external div : t -> t -> t = "caml_nonstd_smallint_div" [@@noalloc] [@@val_in "bcamlopt"]
(** Integer division of unsigned numbers.
    @raise Division_by_zero if the second argument is 0. *)

external rem : t -> t -> t = "caml_nonstd_smallint_rem" [@@noalloc] [@@val_in "bcamlopt"]
(** Remainder of the integer division of unsigned numbers.
    @raise Division_by_zero if the second argument is 0. *)

external neg : t -> t = "caml_nonstd_smallint_neg" [@@noalloc] [@@val_in "bcamlopt"]
(** Unary negation, modulo 256: [neg x] is [256 - x] (0 for 0). *)

external succ : t -> t = "caml_nonstd_smallint_succ" [@@noalloc] [@@val_in "bcamlopt"]
(** [succ x] is [x + 1], modulo 256. *)

external pred : t -> t = "caml_nonstd_smallint_pred" [@@noalloc] [@@val_in "bcamlopt"]
(** [pred x] is [x - 1], modulo 256. *)

val incr : t ref -> unit
(** [incr r] is [r := succ !r]. *)

val decr : t ref -> unit
(** [decr r] is [r := pred !r]. *)

external logand : t -> t -> t = "caml_nonstd_smallint_and" [@@noalloc] [@@val_in "bcamlopt"]
(** Bitwise logical and. *)

external logor : t -> t -> t = "caml_nonstd_smallint_or" [@@noalloc] [@@val_in "bcamlopt"]
(** Bitwise logical or. *)

external logxor : t -> t -> t = "caml_nonstd_smallint_xor" [@@noalloc] [@@val_in "bcamlopt"]
(** Bitwise logical exclusive or. *)

external lognot : t -> t = "caml_nonstd_smallint_not" [@@noalloc] [@@val_in "bcamlopt"]
(** Bitwise logical negation: [lognot x] is [255 - x]. *)

external shift_left : t -> int -> t = "caml_nonstd_smallint_shl" [@@noalloc] [@@val_in "bcamlopt"]
(** [shift_left x n] shifts [x] to the left by [n] bits, discarding the bits
    out of the bit 7. The result is 0 if [n] is 8 or more, or negative. *)

external shift_right : t -> int -> t = "caml_nonstd_smallint_shr" [@@noalloc] [@@val_in "bcamlopt"]
(** [shift_right x n] shifts [x] to the right by [n] bits, inserting zeros.
    The result is 0 if [n] is 8 or more, or negative. *)

external shift_right_signed : t -> int -> t = "caml_nonstd_smallint_asr" [@@noalloc] [@@val_in "bcamlopt"]
(** [shift_right_signed x n] shifts [x] to the right by [n] bits, replicating
    the bit 7. If [n] is 8 or more, or negative, the result is 0 or 255
    according to the bit 7 of [x]. *)

external msb : t -> bool = "caml_nonstd_smallint_msb" [@@noalloc] [@@val_in "bcamlopt"]
(** [msb x] is [true] if the bit 7 of [x] is set, that is if [x >= 128] (if
    [x] is negative, as a signed number). *)

external equal : t -> t -> bool = "caml_nonstd_smallint_eq" [@@noalloc] [@@val_in "bcamlopt"]
(** The equality. *)

external compare : t -> t -> int = "caml_nonstd_smallint_compare" [@@noalloc] [@@val_in "bcamlopt"]
(** The total ordering, as unsigned numbers: the result is negative, zero or
    positive. *)

external compare_signed : t -> t -> int = "caml_nonstd_smallint_compare_signed" [@@noalloc] [@@val_in "bcamlopt"]
(** [compare_signed x y] compares [x] and [y] as signed numbers in the range
    -128 to 127: the result is negative, zero or positive. *)

val min : t -> t -> t
(** The smaller of the two arguments, as unsigned numbers. *)

val max : t -> t -> t
(** The greater of the two arguments, as unsigned numbers. *)

(** {1 Operators} *)

external ( ~- ) : t -> t = "caml_nonstd_smallint_neg" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!neg}. *)

external ( + ) : t -> t -> t = "caml_nonstd_smallint_add" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!add}. *)

external ( - ) : t -> t -> t = "caml_nonstd_smallint_sub" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!sub}. *)

external ( * ) : t -> t -> t = "caml_nonstd_smallint_mul" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!mul}. *)

external ( / ) : t -> t -> t = "caml_nonstd_smallint_div" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!div}. *)

external ( mod ) : t -> t -> t = "caml_nonstd_smallint_rem" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!rem}. *)

external ( land ) : t -> t -> t = "caml_nonstd_smallint_and" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!logand}. *)

external ( lor ) : t -> t -> t = "caml_nonstd_smallint_or" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!logor}. *)

external ( lxor ) : t -> t -> t = "caml_nonstd_smallint_xor" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!logxor}. *)

external lnot : t -> t = "caml_nonstd_smallint_not" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!lognot}. *)

external ( lsl ) : t -> int -> t = "caml_nonstd_smallint_shl" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!shift_left}. *)

external ( lsr ) : t -> int -> t = "caml_nonstd_smallint_shr" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!shift_right}. *)

external ( asr ) : t -> int -> t = "caml_nonstd_smallint_asr" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!shift_right_signed}. *)

(** {2 Comparison operators}

    They compare the smallints as unsigned numbers (see the {e Comparisons}
    paragraph above). *)

external ( = ) : t -> t -> bool = "caml_nonstd_smallint_eq" [@@noalloc] [@@val_in "bcamlopt"]
(** Same as {!equal}. *)

external ( <> ) : t -> t -> bool = "caml_nonstd_smallint_ne" [@@noalloc] [@@val_in "bcamlopt"]
(** The negation of {!equal}. *)

external ( < ) : t -> t -> bool = "caml_nonstd_smallint_lt" [@@noalloc] [@@val_in "bcamlopt"]
(** [x < y] is [compare x y < 0]. *)

external ( > ) : t -> t -> bool = "caml_nonstd_smallint_gt" [@@noalloc] [@@val_in "bcamlopt"]
(** [x > y] is [compare x y > 0]. *)

external ( <= ) : t -> t -> bool = "caml_nonstd_smallint_le" [@@noalloc] [@@val_in "bcamlopt"]
(** [x <= y] is [compare x y <= 0]. *)

external ( >= ) : t -> t -> bool = "caml_nonstd_smallint_ge" [@@noalloc] [@@val_in "bcamlopt"]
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
module Vec = CamlinternalVec
