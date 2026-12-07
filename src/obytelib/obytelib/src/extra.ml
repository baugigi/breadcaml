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

type t = string

let empty = ""

let read index ic =
  let () = seek_in ic 0 in
  let s = input_line ic in
  if String.length s < 3 || s.[0] <> '#' || s.[1] <> '!' then seek_in ic 0;
  let start = pos_in ic in
  let stop = match index with
    | [] -> Tools.fail "empty index"
    | entry0 :: rest ->
      List.fold_left (fun acc entry -> min entry.Index.offset acc)
        entry0.Index.offset rest in
  let length = stop - start in
  if length < 0 then Tools.fail "incompatible index";
  let extra = Bytes.create length in
  really_input ic extra 0 length;
  Bytes.to_string extra

let write oc extra =
  output_string oc extra

let size extra =
  String.length extra
