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

   A smallint is a char whose code is the value, so that its conversions from
   and to chars and ints are cheap, and the operations are primitives written
   in assembly. *)

type t = char

external of_int : int -> t = "caml_nonstd_smallint_of_int" [@@noalloc]
external to_signed_int : t -> int = "caml_nonstd_smallint_to_signed" [@@noalloc]
external of_char : char -> t = "%identity"
external to_char : t -> char = "%identity"
external to_int : t -> int = "%identity"

let zero  = '\000'
let one   = '\001'
let max_value = '\255'

external add : t -> t -> t = "caml_nonstd_smallint_add" [@@noalloc]
external sub : t -> t -> t = "caml_nonstd_smallint_sub" [@@noalloc]
external mul : t -> t -> t = "caml_nonstd_smallint_mul" [@@noalloc]
external div : t -> t -> t = "caml_nonstd_smallint_div" [@@noalloc]
external rem : t -> t -> t = "caml_nonstd_smallint_rem" [@@noalloc]
external neg : t -> t = "caml_nonstd_smallint_neg" [@@noalloc]
external succ : t -> t = "caml_nonstd_smallint_succ" [@@noalloc]
external pred : t -> t = "caml_nonstd_smallint_pred" [@@noalloc]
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

let equal (a : t) (b : t) = a = b
let compare (a : t) (b : t) = Stdlib.compare a b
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
