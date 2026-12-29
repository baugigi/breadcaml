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
(*               Damien Doligez, projet Para, INRIA Rocquencourt          *)
(*                                                                        *)
(*   Copyright 1996 Institut National de Recherche en Informatique et     *)
(*     en Automatique.                                                    *)
(*                                                                        *)
(*   All rights reserved.  This file is distributed under the terms of    *)
(*   the GNU Lesser General Public License version 2.1, with the          *)
(*   special exception on linking described in the file LICENSE.          *)
(*                                                                        *)
(**************************************************************************)

(* Implementation of the submodule [State] of the unit random: it is a unit of its own,
   and [Random.State] is an alias of it, so that a program that does not use it does
   not carry it along. *)

(* The basic functions of Random are repeated here (only those that the
   advanced ones need), because Random has State as an alias and so it
   cannot be used here. *)
external random_self_init : unit -> unit = "caml_nonstd_random_self_init"
external random_int : unit -> int = "caml_nonstd_random_int"
external random_set_state : bytes -> unit = "caml_nonstd_random_set_state"
external random_get_state : unit -> bytes = "caml_nonstd_random_get_state"

let bytes_of_seed seed =
  let s0123 = Bytes.make 4 '\000' in
  let char n = char_of_int (n land 0xFF) in
  for i = 0 to Array.length seed - 1 do
    let j = i mod 4 in
    let new_char = char (seed.(i) lxor (Bytes.get_uint8 s0123 j)) in
    Bytes.set s0123 j new_char
  done;
  s0123

(* random_int () is a signed 15-bit integer (min_int .. max_int): abs min_int is min_int,
   and abs makes 0 half as likely as the other values. land max_int keeps the 14 low bits:
   uniform in 0 .. max_int, never negative. *)
let bits () = random_int () land max_int
let int bound =
  if bound <= 0 then invalid_arg "Random.int"
  else bits () mod bound
let full_int = int
(*--
let float (_n : float) = failwith "Random.float non implemented yet"
--*)
(*++ *)
(* BreadCaml Note: 0 <= x < bound. Two draws of 14 bits (random_int land 0x3FFF,
   always >= 0) give a fraction of 28 bits, exact in the 32 bit mantissa of the
   floats, so the fraction is always < 1 (with more bits it would be rounded to 1.0). *)
let float bound =
  let c1 = random_int () land 0x3FFF in
  let c2 = random_int () land 0x3FFF in
  ((float_of_int c1 /. 16384.0 +. float_of_int c2) /. 16384.0) *. bound
(* ++*)
let bool () = random_int () land 1 = 1

  type t = bytes ref
  let make seed = ref (bytes_of_seed seed)
  let make_self_init () =
    random_self_init ();
    ref (random_get_state ())
  let copy state = ref !state
  let call_with_state f state a =

    (* TO SPEED UP ADV.FUNCS AT COST OF BASIC ONES, COMMENT OUT THIS LINE *)
    let curr_state = random_get_state () in

    random_set_state !state;
    let result = f a in
    state := random_get_state ();

    (* TO SPEED UP ADV.FUNCS AT COST OF BASIC ONES, COMMENT OUT THIS LINE *)
    random_set_state curr_state;

    result
  let bits state = call_with_state bits state ()
  let bool state = call_with_state bool state ()
  let int state bound = call_with_state int state bound
  let full_int state bound = call_with_state full_int state bound
(* removed Int32 and Int64 dependances
  let bits32 state = call_with_state bits32 state ()
  let bits64 state = call_with_state bits64 state ()
  let int32 = call_with_state int32 
  let int64 = call_with_state int64 
*)
  let float = call_with_state float 
