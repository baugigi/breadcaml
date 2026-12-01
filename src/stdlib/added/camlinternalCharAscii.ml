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

(* Implementation of {!Char.Ascii}. It is a separate unit (and [Char.Ascii] is an
   alias of it) so that the functions that a program does not use can be left
   out of it: the members of a submodule are linked all together. This file is
   compiled with bcamlppx: see char.ml. *)

external code: char -> int = "%identity"
external unsafe_chr: int -> char = "%identity"
external bytes_create: int -> bytes = "caml_create_bytes"
external bytes_unsafe_set : bytes -> int -> char -> unit
                           = "%bytes_unsafe_set"
external unsafe_to_string : bytes -> string = "%bytes_to_string"

(* {i {b BreadCaml Note} The work is done by the assembly primitive of
   [Bytes.escaped]; only the single quote, that [Bytes.escaped] leaves alone,
   is handled here. *)
external bytes_escaped : bytes -> bytes = "caml_nonstd_bytes_escaped"

let escaped = function
  | '\'' -> "\\'"
  | c ->
     let s = bytes_create 1 in
     bytes_unsafe_set s 0 c;
     unsafe_to_string (bytes_escaped s)

let lowercase = function
  | [%ascii? 'A' .. 'Z']
    | '\192' .. '\214'
    | '\216' .. '\222' as c ->
     unsafe_chr(code c + 32)
  | c -> c

let uppercase = function
  | [%ascii? 'a' .. 'z']
    | '\224' .. '\246'
    | '\248' .. '\254' as c ->
     unsafe_chr(code c - 32)
  | c -> c

let lowercase_ascii = function
  | [%ascii? 'A' .. 'Z'] as c -> unsafe_chr(code c + 32)
  | c -> c

let uppercase_ascii = function
  | [%ascii? 'a' .. 'z'] as c -> unsafe_chr(code c - 32)
  | c -> c

let to_petscii = function
  | [%ascii? 'a' .. 'z'] as c -> unsafe_chr(code c - 0x20)
  | [%ascii? 'A' .. 'Z'] as c -> unsafe_chr(code c + 0x80)
  | [%ascii '_'] -> '\xA4'
  | [%ascii '|'] -> '\xDD'
  | c -> c

let of_petscii = function
  | [%ascii? '\x41' .. '\x5A'] as c -> unsafe_chr(code c + 0x20)
  | [%ascii? '\x61' .. '\x7A'] as c -> unsafe_chr(code c - 0x20)
  | '\xC1' .. '\xDA' as c -> unsafe_chr(code c - 0x80)
  | '\xA4' -> [%ascii '_']
  | '\xDD' -> [%ascii '|']
  | c -> c
