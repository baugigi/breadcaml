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

(* Implementation of {!Bytes.Ascii}. It is a separate unit, and [Bytes.Ascii] is
   an alias of it, so that the functions that a program does not use can be
   left out of it (the members of a submodule are linked all together). It
   cannot use Bytes, which comes after it: the few functions it needs are
   here, with the same code. *)

module C = CamlinternalCharAscii

external length : bytes -> int = "%bytes_length"
external create : int -> bytes = "caml_create_bytes"
external unsafe_get : bytes -> int -> char = "%bytes_unsafe_get"
external unsafe_set : bytes -> int -> char -> unit = "%bytes_unsafe_set"
external unsafe_blit : bytes -> int -> bytes -> int -> int -> unit
                     = "caml_blit_bytes" [@@noalloc]

let map f s =
  let l = length s in
  if l = 0 then s else begin
    let r = create l in
    for i = 0 to l - 1 do unsafe_set r i (f (unsafe_get s i)) done;
    r
  end

let apply1 f s =
  let l = length s in
  if l = 0 then s else begin
    let r = create l in
    unsafe_blit s 0 r 0 l;
    unsafe_set r 0 (f (unsafe_get s 0));
    r
  end

let is_space = function
  | ' ' | '\012' | '\n' | '\r' | '\t' -> true
  | _ -> false

let trim s =
  let len = length s in
  let i = ref 0 in
  while !i < len && is_space (unsafe_get s !i) do
    incr i
  done;
  let j = ref (len - 1) in
  while !j >= !i && is_space (unsafe_get s !j) do
    decr j
  done;
  if !j >= !i then begin
    let n = !j - !i + 1 in
    let r = create n in
    unsafe_blit s !i r 0 n;
    r
  end else create 0

(* {i {b BreadCaml Note} Implemented in assembly: the OCaml version is large. *)
external escaped : bytes -> bytes = "caml_nonstd_bytes_escaped"

let uppercase_ascii s = map C.uppercase_ascii s
let lowercase_ascii s = map C.lowercase_ascii s
let capitalize_ascii s = apply1 C.uppercase_ascii s
let uncapitalize_ascii s = apply1 C.lowercase_ascii s
let to_petscii s = map C.to_petscii s
let of_petscii s = map C.of_petscii s

(* Deprecated functions implemented via other deprecated functions *)
[@@@ocaml.warning "-3"]
let uppercase s = map C.uppercase s
let lowercase s = map C.lowercase s
let capitalize s = apply1 C.uppercase s
let uncapitalize s = apply1 C.lowercase s
