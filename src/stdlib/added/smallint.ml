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
[@@@if backend = "bcamlopt"]
(* bcamlopt: a smallint is an ordinary int in 0..255 (the word [$01+2n] as any
   int), so its operations are inline int operations and no primitive of
   stdlib_smallint.asm is linked. The bytes of the hardware and of the vectors
   are read and written as ints (see CamlinternalVec and the hw modules of C64),
   which is why the interface of the other compilers is kept unchanged.
   Semantics as in the primitives: arithmetic modulo 256; the count of a shift is
   min 8 (it is 8 if negative); [div] and [rem] by zero raise Division_by_zero. *)
external raw : t -> int = "%identity"
external unraw : int -> t = "%identity"
external of_char : char -> t = "%identity" [@@noalloc]
external to_char : t -> char = "%identity" [@@noalloc]
external to_int : t -> int = "%identity" [@@noalloc]
let[@inline] of_int (x : int) : t = unraw (x land 255)
let[@inline] to_signed_int (a : t) : int =
  let x = raw a in if x >= 128 then x - 256 else x

let zero  = of_int 0
let one   = of_int 1
let max_value = of_int 255

module Vec = CamlinternalVec

let[@inline] add (a : t) (b : t) : t = unraw ((raw a + raw b) land 255)
let[@inline] sub (a : t) (b : t) : t = unraw ((raw a - raw b) land 255)
let[@inline] mul (a : t) (b : t) : t = unraw ((raw a * raw b) land 255)
let[@inline] div (a : t) (b : t) : t = unraw (raw a / raw b)
let[@inline] rem (a : t) (b : t) : t = unraw (raw a mod raw b)
let[@inline] neg (a : t) : t = unraw ((- (raw a)) land 255)
let[@inline] succ (a : t) : t = unraw ((raw a + 1) land 255)
let[@inline] pred (a : t) : t = unraw ((raw a - 1) land 255)
let incr r = r := succ !r
let decr r = r := pred !r
let[@inline] logand (a : t) (b : t) : t = unraw (raw a land raw b)
let[@inline] logor (a : t) (b : t) : t = unraw (raw a lor raw b)
let[@inline] logxor (a : t) (b : t) : t = unraw (raw a lxor raw b)
let[@inline] lognot (a : t) : t = unraw (raw a lxor 255)
let[@inline] shift_left (a : t) n : t =
  if n < 0 || n >= 8 then unraw 0 else unraw ((raw a lsl n) land 255)
let[@inline] shift_right (a : t) n : t =
  if n < 0 || n >= 8 then unraw 0 else unraw (raw a lsr n)
let[@inline] shift_right_signed (a : t) n : t =
  unraw ((to_signed_int a asr (if n < 0 || n > 8 then 8 else n)) land 255)
let[@inline] msb (a : t) = raw a >= 128
let[@inline] equal (a : t) (b : t) = raw a = raw b
let[@inline] compare (a : t) (b : t) = Stdlib.compare (raw a) (raw b)
let[@inline] compare_signed (a : t) (b : t) =
  Stdlib.compare (to_signed_int a) (to_signed_int b)
let[@inline] ( = ) (a : t) (b : t) = Stdlib.( = ) (raw a) (raw b)
let[@inline] ( <> ) (a : t) (b : t) = Stdlib.( <> ) (raw a) (raw b)
let[@inline] ( < ) (a : t) (b : t) = Stdlib.( < ) (raw a) (raw b)
let[@inline] ( > ) (a : t) (b : t) = Stdlib.( > ) (raw a) (raw b)
let[@inline] ( <= ) (a : t) (b : t) = Stdlib.( <= ) (raw a) (raw b)
let[@inline] ( >= ) (a : t) (b : t) = Stdlib.( >= ) (raw a) (raw b)
let min (a : t) (b : t) = if a <= b then a else b
let max (a : t) (b : t) = if a >= b then a else b

let[@inline] ( ~- ) a = neg a
let[@inline] ( + ) a b = add a b
let[@inline] ( - ) a b = sub a b
let[@inline] ( * ) a b = mul a b
let[@inline] ( / ) a b = div a b
let[@inline] ( mod ) a b = rem a b
let[@inline] ( land ) a b = logand a b
let[@inline] ( lor ) a b = logor a b
let[@inline] ( lxor ) a b = logxor a b
let[@inline] lnot a = lognot a
let[@inline] ( lsl ) a n = shift_left a n
let[@inline] ( lsr ) a n = shift_right a n
let[@inline] ( asr ) a n = shift_right_signed a n
[@@@else]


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
[@@@endif]
