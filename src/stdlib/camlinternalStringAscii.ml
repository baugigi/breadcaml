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

(* Implementation of {!String.Ascii}. It is a separate unit, and [String.Ascii]
   is an alias of it, so that the functions that a program does not use can be
   left out of it (the members of a submodule are linked all together). *)

module B = CamlinternalBytesAscii

external length : string -> int = "%string_length"
external unsafe_get : string -> int -> char = "%string_unsafe_get"
external bts : bytes -> string = "%bytes_to_string"
external bos : string -> bytes = "%bytes_of_string"

let is_space = function
  | '\032' | '\012' | '\010' | '\013' | '\009' -> true
  | _ -> false

let trim s =
  if s = "" then s
  else if is_space (unsafe_get s 0) || is_space (unsafe_get s (length s - 1))
    then bts (B.trim (bos s))
  else s

let escaped s = bts (B.escaped (bos s))
let uppercase_ascii s = B.uppercase_ascii (bos s) |> bts
let lowercase_ascii s = B.lowercase_ascii (bos s) |> bts
let capitalize_ascii s = B.capitalize_ascii (bos s) |> bts
let uncapitalize_ascii s = B.uncapitalize_ascii (bos s) |> bts
let to_petscii s = B.to_petscii (bos s) |> bts
let of_petscii s = B.of_petscii (bos s) |> bts

(* Deprecated functions implemented via other deprecated functions *)
[@@@ocaml.warning "-3"]
let uppercase s = B.uppercase (bos s) |> bts
let lowercase s = B.lowercase (bos s) |> bts
let capitalize s = B.capitalize (bos s) |> bts
let uncapitalize s = B.uncapitalize (bos s) |> bts
