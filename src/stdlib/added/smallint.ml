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

type t = int

external of_int : int -> t = "caml_nonstd_smallint_of_int" [@@noalloc]
external to_signed_int : t -> int = "caml_nonstd_smallint_to_signed" [@@noalloc]
external of_char : char -> t = "caml_nonstd_smallint_of_int" [@@noalloc]
external to_char : t -> char = "caml_nonstd_smallint_to_int" [@@noalloc]
external to_int : t -> int = "caml_nonstd_smallint_to_int" [@@noalloc]

(* the integers whose words are [$01][0], [$01][1], [$01][255] *)
let zero  = 0
let one   = 128
let max_value = -128

(* Vectors of smallints: the representation of the bytes, one byte per
   element *)
module Vec = struct
  type elt = t
  type t = bytes
  external length : t -> int = "%bytes_length"
  external get : t -> int -> elt = "caml_nonstd_smallint_vec_get" [@@noalloc]
  external set : t -> int -> elt -> unit = "caml_nonstd_smallint_vec_set"
    [@@noalloc]
  external to_bytes : t -> bytes = "%identity"
  external of_bytes : bytes -> t = "%identity"
  let create n = Bytes.make n '\000'
  let make n (x : elt) = Bytes.make n (to_char x)
  let init n f = Bytes.init n (fun i -> to_char (f i))
  let copy = Bytes.copy
  let sub = Bytes.sub
  let fill v ofs len (x : elt) = Bytes.fill v ofs len (to_char x)
  let blit = Bytes.blit
  let append = Bytes.cat
  let concat l = Bytes.concat Bytes.empty l
  let sort ?desc ?signed v = Bytes.sort ?desc ?signed v
  let equal = Bytes.equal
  let compare = Bytes.compare
  let iter f v = for i = 0 to length v - 1 do f (get v i) done
  let iteri f v = for i = 0 to length v - 1 do f i (get v i) done
  let map f v = init (length v) (fun i -> f (get v i))
  let fold_left f a v =
    let r = ref a in
    for i = 0 to length v - 1 do r := f !r (get v i) done;
    !r
  let fold_right f v a =
    let r = ref a in
    for i = length v - 1 downto 0 do r := f (get v i) !r done;
    !r
  let exists f v =
    let rec go i = i < length v && (f (get v i) || go (i + 1)) in
    go 0
  let for_all f v =
    let rec go i = i >= length v || (f (get v i) && go (i + 1)) in
    go 0
  let of_list l =
    let v = create (List.length l) in
    List.iteri (fun i x -> set v i x) l;
    v
  let to_list v =
    let rec go i acc = if i < 0 then acc else go (i - 1) (get v i :: acc) in
    go (length v - 1) []
end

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
