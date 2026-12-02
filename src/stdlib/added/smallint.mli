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

    A smallint is an integer in the range 0 to 255, represented as a char
    (its code is the value). The arithmetic is {e modulo 256}: the result of an
    operation is the remainder of the mathematical result divided by 256, so
    there is no overflow error, and the operations are small and fast
    primitives written in assembly (with [-O fused-instr], the default of
    [bcamlopt], the calls of the simplest ones are replaced by instructions of
    the compiled code). The cost of the conversions from and to
    [int] (see {!of_int}, {!to_int}) is paid only at the beginning and at the
    end of a computation.

    The comparison operators ([=], [<], [compare]...) of the standard library
    work on smallints as unsigned numbers (they are chars), and are efficient.
    To know the carry or the overflow of an operation, you can use {!msb} on
    the operands and on the result. Write [Smallint.(a + b)] to use the
    operators of this module.

    {i {b BreadCaml Note} This module does not exist in the OCaml standard
    library.} *)

type t = private char
(** The type of smallints. It can be coerced to [char]: [(x :> char)]. *)

val zero : t
(** The smallint 0. *)

val one : t
(** The smallint 1. *)

val max_value : t
(** The smallint 255. *)

external of_int : int -> t = "caml_nonstd_smallint_of_int" [@@noalloc]
(** [of_int i] is the remainder of [i] divided by 256, taken in the range 0 to
    255 (so, [of_int (-1)] is 255). *)

external to_int : t -> int = "%identity"
(** [to_int x] is [x] as an integer in the range 0 to 255. *)

external to_signed_int : t -> int = "caml_nonstd_smallint_to_signed" [@@noalloc]
(** [to_signed_int x] is [x] as a signed integer in the range -128 to 127 (the
    bit 7 of [x] is the sign). *)

external of_char : char -> t = "%identity"
(** [of_char c] is the smallint with the code of [c]. *)

external to_char : t -> char = "%identity"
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

val equal : t -> t -> bool
(** The equality, as unsigned numbers. *)

val compare : t -> t -> int
(** The total ordering, as unsigned numbers. *)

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
