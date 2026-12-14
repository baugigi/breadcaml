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

(* Implementation of the submodule [Vec] of the unit smallint: it is a unit of its own,
   and [Smallint.Vec] is an alias of it, so that a program that does not use it does
   not carry it along. *)

type elt = int  (* it is {!Smallint.t}, that is defined as this one *)
type t = bytes
external to_char : elt -> char = "caml_nonstd_smallint_to_int" [@@noalloc]
  [@@prim_in ("bcamlopt", "%identity")]
external length : t -> int = "%bytes_length"
external get : t -> int -> elt = "caml_nonstd_smallint_vec_get" [@@noalloc]
  [@@prim_in ("bcamlopt", "%bytes_safe_get")]
external set : t -> int -> elt -> unit = "caml_nonstd_smallint_vec_set"
  [@@prim_in ("bcamlopt", "%bytes_safe_set")]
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
