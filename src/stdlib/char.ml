(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 21-Apr-2026 Piero Furiesi

                   3RD PARTY SOFTWARE / SOFTWARE DI TERZI
           OCaml Core System - (C) 1996 INRIA <https://ocaml.org>

   Modifications / Modifiche: 21-Apr-2026 Piero Furiesi

   This file  is distributed under  the terms  of the GNU  LESSER GENERAL
   PUBLIC LICENSE  (LGPL) version 2.1,  with the exception stated  in the
   LICENSE  file.
   Modifications:  (*-- and  --*)  enclose original  code  that has  been
   commented out; (*++  and ++*) delimit new code sections;  new notes in
   OCamldoc comments are marked with {i {b BreadCaml Note} text…  }.

   Questo file è distribuito nei  termini della GNU LESSER GENERAL PUBLIC
   LICENSE (LGPL) versione 2.1, con l’eccezione indicata nel file LICENSE
   (in inglese).
   Modifiche: il codice originale  escluso tramite commentatura è incluso
   tra (*-- e --*); (*++ e  ++*) delimitano il nuovo codice; il marcatore
   {i {b BreadCaml Note} testo…  } indica note ai commenti di OCamldoc.
   —————————————————————————————————————————————————————————————————————— *)
(**************************************************************************)
(*                                                                        *)
(*                                 OCaml                                  *)
(*                                                                        *)
(*             Xavier Leroy, projet Cristal, INRIA Rocquencourt           *)
(*                                                                        *)
(*   Copyright 1996 Institut National de Recherche en Informatique et     *)
(*     en Automatique.                                                    *)
(*                                                                        *)
(*   All rights reserved.  This file is distributed under the terms of    *)
(*   the GNU Lesser General Public License version 2.1, with the          *)
(*   special exception on linking described in the file LICENSE.          *)
(*                                                                        *)
(**************************************************************************)

(* Character operations *)

external code: char -> int = "%identity"
external unsafe_chr: int -> char = "%identity"

let chr n =
  if n < 0 || n > 255 then invalid_arg "Char.chr" else unsafe_chr n

(*++ *)
(* This file is compiled with bcamlppx: char and string literals (also the
   ends of the ranges in patterns) are translated to PETSCII. Literals and
   ranges that must keep their raw code are written [%ascii 'c'] in
   expressions, and [%ascii? 'a' .. 'z'] (or-patterns allowed) in patterns. *)
(* ++*)

(*--
let escaped = function
  | '\'' -> "\\'"
  | '\\' -> "\\\\"
  | '\n' -> "\\n"
  | '\t' -> "\\t"
  | '\r' -> "\\r"
  | '\b' -> "\\b"
  | ' ' .. '~' as c ->
     let s = bytes_create 1 in
     bytes_unsafe_set s 0 c;
     unsafe_to_string s
  | c ->
     let n = code c in
     let s = bytes_create 4 in
     bytes_unsafe_set s 0 '\\';
     bytes_unsafe_set s 1 (unsafe_chr (48 + n / 100));
     bytes_unsafe_set s 2 (unsafe_chr (48 + (n / 10) mod 10));
     bytes_unsafe_set s 3 (unsafe_chr (48 + n mod 10));
     unsafe_to_string s
--*)
(*++ *)
(* {i {b BreadCaml Note} [escaped] is in CamlinternalCharAscii. *)
let escaped = CamlinternalCharAscii.escaped
(* ++*)

(*++ *)
(* BreadCaml Note: Char.Ascii is in a unit of its own, so that a program
   links only the functions of it that it uses. *)
module Ascii = CamlinternalCharAscii
(* ++*)

type t = char

let compare c1 c2 = code c1 - code c2
let equal (c1: t) (c2: t) = compare c1 c2 = 0

(*++ *)
let is_control = function
  | '\x00'..'\x1F' | '\x80'..'\x9F' -> true
  | _ -> false

let is_letter = function
  | [%ascii? '\x41'..'\x5A' | '\x61'..'\x7A'] | '\xC1'..'\xDA' -> true
  | _ -> false

let is_upper = function
  | '\xC1'..'\xDA' | [%ascii? '\x61'..'\x7A'] -> true
  | _ -> false

let is_lower = function
  | [%ascii? '\x41'..'\x5A'] -> true
  | _ -> false

let is_digit = function
  | '\x30'..'\x39' -> true
  | _ -> false

let is_alphanum c = is_letter c || is_digit c

let is_white = function
  | ' ' | '\r' -> true
  | _ -> false

let is_symbol = function
  | [%ascii? '\x21'..'\x2F' | '\x3A'..'\x40' | '\x5B'..'\x5F'] -> true
  | _ -> false

let is_graphic = function
  | '\x60' | '\x7B'..'\x7F' | '\xA0'..'\xC0' | '\xDB'..'\xFF' -> true
  | _ -> false

let is_print = function
  | '\x00'..'\x1F' | '\x80'..'\x9F' -> false
  | _ -> true

let is_type = function
  | '\x60'..'\x7F' | '\xE0'..'\xFF' -> false
  | _ -> true

let is_dup = function
  | '\x60'..'\x7F' | '\xE0'..'\xFF' -> true
  | _ -> false

let dup = function
  | '\xA0'..'\xBE' as c -> Some (unsafe_chr(code c + 0x40))
  | '\xC0'..'\xDF' as c -> Some (unsafe_chr(code c - 0x60))
  | _ -> None

let org = function
  | '\x60'..'\x7F' as c -> Some (unsafe_chr(code c + 0x60))
  | '\xE0'..'\xFE' as c -> Some (unsafe_chr(code c - 0x40))
  | '\xFF' -> Some '\xDE'
  | _ -> None

let lowercase_petscii = function
  | [%ascii? '\x61' .. '\x7A'] as c -> unsafe_chr(code c - 0x20)
  | '\xC1' .. '\xDA' as c -> unsafe_chr(code c - 0x80)
  | c -> c

let uppercase_petscii = function
  | [%ascii? '\x41' .. '\x5A'] as c -> unsafe_chr(code c + 0x80)
  | c -> c

let lowercase = lowercase_petscii
let uppercase = uppercase_petscii
let lowercase_ascii = lowercase_petscii
let uppercase_ascii = uppercase_petscii

(* BreadCaml Note: Control is in a unit of its own, CamlinternalControl, so that a program
   links it only if it uses it. *)
module Control = CamlinternalControl

(* BreadCaml Note: Common is in a unit of its own, CamlinternalCommon, so that a program
   links it only if it uses it. *)
module Common = CamlinternalCommon

(* BreadCaml Note: UnshiftedOnly is in a unit of its own, CamlinternalUnshiftedOnly, so that a program
   links it only if it uses it. *)
module UnshiftedOnly = CamlinternalUnshiftedOnly

(* BreadCaml Note: ShiftedOnly is in a unit of its own, CamlinternalShiftedOnly, so that a program
   links it only if it uses it. *)
module ShiftedOnly = CamlinternalShiftedOnly

(* BreadCaml Note: Shifted is in a unit of its own, CamlinternalShifted, so that a program
   links it only if it uses it. *)
module Shifted = CamlinternalShifted

(* BreadCaml Note: Unshifted is in a unit of its own, CamlinternalUnshifted, so that a program
   links it only if it uses it. *)
module Unshifted = CamlinternalUnshifted

(* ++*)
