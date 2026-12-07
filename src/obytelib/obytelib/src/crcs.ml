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

type entry = string * Digest.t option
type t = entry list

let empty = []

let print oc crcs =
  let pp_entry (name, hash) =
    Printf.fprintf oc "%s  %s\n" (match hash with Some h -> Digest.to_hex h | None -> "-") name in
  List.iter pp_entry (List.sort compare crcs)

let read index ic =
  let (offset, _length) = Index.find_section index Section.CRCS in
  seek_in ic offset;
  let crcs = (input_value ic : t) in
  crcs

let write oc crcs =
  output_value oc (crcs : t)
