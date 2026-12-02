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
    primitives written in assembly. The cost of the conversions from and to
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

val of_int : int -> t
(** [of_int i] is the remainder of [i] divided by 256, taken in the range 0 to
    255 (so, [of_int (-1)] is 255). *)

val to_int : t -> int
(** [to_int x] is [x] as an integer in the range 0 to 255. *)

val to_signed_int : t -> int
(** [to_signed_int x] is [x] as a signed integer in the range -128 to 127 (the
    bit 7 of [x] is the sign). *)

val of_char : char -> t
(** [of_char c] is the smallint with the code of [c]. *)

val to_char : t -> char
(** [to_char x] is the char with the code [x]. *)

val add : t -> t -> t
(** Addition, modulo 256. *)

val sub : t -> t -> t
(** Subtraction, modulo 256. *)

val mul : t -> t -> t
(** Multiplication, modulo 256. *)

val div : t -> t -> t
(** Integer division of unsigned numbers.
    @raise Division_by_zero if the second argument is 0. *)

val rem : t -> t -> t
(** Remainder of the integer division of unsigned numbers.
    @raise Division_by_zero if the second argument is 0. *)

val neg : t -> t
(** Unary negation, modulo 256: [neg x] is [256 - x] (0 for 0). *)

val succ : t -> t
(** [succ x] is [x + 1], modulo 256. *)

val pred : t -> t
(** [pred x] is [x - 1], modulo 256. *)

val logand : t -> t -> t
(** Bitwise logical and. *)

val logor : t -> t -> t
(** Bitwise logical or. *)

val logxor : t -> t -> t
(** Bitwise logical exclusive or. *)

val lognot : t -> t
(** Bitwise logical negation: [lognot x] is [255 - x]. *)

val shift_left : t -> int -> t
(** [shift_left x n] shifts [x] to the left by [n] bits, discarding the bits
    out of the bit 7. The result is 0 if [n] is 8 or more, or negative. *)

val shift_right : t -> int -> t
(** [shift_right x n] shifts [x] to the right by [n] bits, inserting zeros.
    The result is 0 if [n] is 8 or more, or negative. *)

val shift_right_signed : t -> int -> t
(** [shift_right_signed x n] shifts [x] to the right by [n] bits, replicating
    the bit 7. If [n] is 8 or more, or negative, the result is 0 or 255
    according to the bit 7 of [x]. *)

val msb : t -> bool
(** [msb x] is [true] if the bit 7 of [x] is set, that is if [x >= 128] (if
    [x] is negative, as a signed number). *)

val equal : t -> t -> bool
(** The equality, as unsigned numbers. *)

val compare : t -> t -> int
(** The total ordering, as unsigned numbers. *)

val compare_signed : t -> t -> int
(** [compare_signed x y] compares [x] and [y] as signed numbers in the range
    -128 to 127: the result is negative, zero or positive. *)

val min : t -> t -> t
(** The smaller of the two arguments, as unsigned numbers. *)

val max : t -> t -> t
(** The greater of the two arguments, as unsigned numbers. *)

(** {1 Operators} *)

val ( ~- ) : t -> t
(** Same as {!neg}. *)

val ( + ) : t -> t -> t
(** Same as {!add}. *)

val ( - ) : t -> t -> t
(** Same as {!sub}. *)

val ( * ) : t -> t -> t
(** Same as {!mul}. *)

val ( / ) : t -> t -> t
(** Same as {!div}. *)

val ( mod ) : t -> t -> t
(** Same as {!rem}. *)

val ( land ) : t -> t -> t
(** Same as {!logand}. *)

val ( lor ) : t -> t -> t
(** Same as {!logor}. *)

val ( lxor ) : t -> t -> t
(** Same as {!logxor}. *)

val lnot : t -> t
(** Same as {!lognot}. *)

val ( lsl ) : t -> int -> t
(** Same as {!shift_left}. *)

val ( lsr ) : t -> int -> t
(** Same as {!shift_right}. *)

val ( asr ) : t -> int -> t
(** Same as {!shift_right_signed}. *)
