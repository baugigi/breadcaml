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

(* 8-bit unsigned integers, with the arithmetic modulo 256.

   A smallint n is the word [$01][n]: n is in the high byte and the low byte
   is the tag of the immediate values. As an OCaml int, that word is 128n
   (mod 2^16, seen as a signed number); the operations are primitives written
   in assembly that work on the high byte. *)

type t = CamlinternalVec.elt

external of_int : int -> t = "caml_nonstd_smallint_of_int" [@@noalloc]
external to_signed_int : t -> int = "caml_nonstd_smallint_to_signed" [@@noalloc]
external of_char : char -> t = "caml_nonstd_smallint_of_int" [@@noalloc]
external to_char : t -> char = "caml_nonstd_smallint_to_int" [@@noalloc]
external to_int : t -> int = "caml_nonstd_smallint_to_int" [@@noalloc]

(* the integers whose words are [$01][0], [$01][1], [$01][255] *)
let zero  = of_int 0
let one   = of_int 1
let max_value = of_int 255

(* Vectors of smallints: the representation of the bytes, one byte per
   element *)
(* BreadCaml Note: Vec is in a unit of its own, CamlinternalVec, so that a program
   links it only if it uses it. *)
module Vec = CamlinternalVec

external add : t -> t -> t = "caml_nonstd_smallint_add" [@@noalloc]
external sub : t -> t -> t = "caml_nonstd_smallint_sub" [@@noalloc]
external mul : t -> t -> t = "caml_nonstd_smallint_mul" [@@noalloc]
external div : t -> t -> t = "caml_nonstd_smallint_div" [@@noalloc]
external rem : t -> t -> t = "caml_nonstd_smallint_rem" [@@noalloc]
external neg : t -> t = "caml_nonstd_smallint_neg" [@@noalloc]
external succ : t -> t = "caml_nonstd_smallint_succ" [@@noalloc]
external pred : t -> t = "caml_nonstd_smallint_pred" [@@noalloc]
let incr r = r := succ !r
let decr r = r := pred !r
external logand : t -> t -> t = "caml_nonstd_smallint_and" [@@noalloc]
external logor : t -> t -> t = "caml_nonstd_smallint_or" [@@noalloc]
external logxor : t -> t -> t = "caml_nonstd_smallint_xor" [@@noalloc]
external lognot : t -> t = "caml_nonstd_smallint_not" [@@noalloc]
external shift_left : t -> int -> t = "caml_nonstd_smallint_shl" [@@noalloc]
external shift_right : t -> int -> t = "caml_nonstd_smallint_shr" [@@noalloc]
external shift_right_signed : t -> int -> t = "caml_nonstd_smallint_asr"
  [@@noalloc]
external msb : t -> bool = "caml_nonstd_smallint_msb" [@@noalloc]
external compare_signed : t -> t -> int = "caml_nonstd_smallint_compare_signed"
  [@@noalloc]

external equal : t -> t -> bool = "caml_nonstd_smallint_eq" [@@noalloc]
external compare : t -> t -> int = "caml_nonstd_smallint_compare" [@@noalloc]
external ( = ) : t -> t -> bool = "caml_nonstd_smallint_eq" [@@noalloc]
external ( <> ) : t -> t -> bool = "caml_nonstd_smallint_ne" [@@noalloc]
external ( < ) : t -> t -> bool = "caml_nonstd_smallint_lt" [@@noalloc]
external ( > ) : t -> t -> bool = "caml_nonstd_smallint_gt" [@@noalloc]
external ( <= ) : t -> t -> bool = "caml_nonstd_smallint_le" [@@noalloc]
external ( >= ) : t -> t -> bool = "caml_nonstd_smallint_ge" [@@noalloc]
let min (a : t) (b : t) = if a <= b then a else b
let max (a : t) (b : t) = if a >= b then a else b

external ( ~- ) : t -> t = "caml_nonstd_smallint_neg" [@@noalloc]
external ( + ) : t -> t -> t = "caml_nonstd_smallint_add" [@@noalloc]
external ( - ) : t -> t -> t = "caml_nonstd_smallint_sub" [@@noalloc]
external ( * ) : t -> t -> t = "caml_nonstd_smallint_mul" [@@noalloc]
external ( / ) : t -> t -> t = "caml_nonstd_smallint_div" [@@noalloc]
external ( mod ) : t -> t -> t = "caml_nonstd_smallint_rem" [@@noalloc]
external ( land ) : t -> t -> t = "caml_nonstd_smallint_and" [@@noalloc]
external ( lor ) : t -> t -> t = "caml_nonstd_smallint_or" [@@noalloc]
external ( lxor ) : t -> t -> t = "caml_nonstd_smallint_xor" [@@noalloc]
external lnot : t -> t = "caml_nonstd_smallint_not" [@@noalloc]
external ( lsl ) : t -> int -> t = "caml_nonstd_smallint_shl" [@@noalloc]
external ( lsr ) : t -> int -> t = "caml_nonstd_smallint_shr" [@@noalloc]
external ( asr ) : t -> int -> t = "caml_nonstd_smallint_asr" [@@noalloc]
