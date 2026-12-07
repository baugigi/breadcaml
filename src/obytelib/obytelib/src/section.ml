(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 21-Apr-2026 Piero Furiesi

                  3RD PARTY SOFTWARE / SOFTWARE DI TERZI
   OByteLib - (C) Benoît Vaugon <https://github.com/bvaugon/obytelib>

   This  file,  originally  distributed  under  the  CeCILL  license,  is
   included in  the BreadCaml Project  and, pursuant to Section  5.3.4 of
   that license —  see LICENSE-fr, in French, or  LICENSE-en, in English,
   in the parent directory — is redistributed under the GNU GPL version 2.

   Questo file, originariamente distribuito con licenza CeCILL, è incluso
   nel Progetto  BreadCaml e, in  conformità all′Articolo 5.3.4  di detta
   licenza — vedere LICENSE-fr, in francese, o LICENSE-en, in inglese, 
   nella cartella superiore — è ridistribuito con licenza GNU GPL versione 2.
   —————————————————————————————————————————————————————————————————————— *)
(*************************************************************************)
(*                                                                       *)
(*                              OByteLib                                 *)
(*                                                                       *)
(*                            Benoit Vaugon                              *)
(*                                                                       *)
(*    This file is distributed under the terms of the CeCILL license.    *)
(*    See file ../LICENSE-en.                                            *)
(*                                                                       *)
(*************************************************************************)

type t = CODE | DLPT | DLLS | PRIM | DATA | SYMB | CRCS | DBUG
       | Unknown of string

let of_string s = match s with
  | "CODE" -> CODE | "DLPT" -> DLPT | "DLLS" -> DLLS | "PRIM" -> PRIM
  | "DATA" -> DATA | "SYMB" -> SYMB | "CRCS" -> CRCS | "DBUG" -> DBUG
  | _      -> Unknown s

let to_string ty = match ty with
  | CODE -> "CODE" | DLPT -> "DLPT" | DLLS -> "DLLS" | PRIM -> "PRIM"
  | DATA -> "DATA" | SYMB -> "SYMB" | CRCS -> "CRCS" | DBUG -> "DBUG"
  | Unknown s ->
    if String.length s <> 4 then
      invalid_arg (
        "OByteLib.Section.to_string: Sections should be only \
         4 characters: "^s)
    else
      s
