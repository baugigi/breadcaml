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
   OCamldoc comments are marked with: {i {b BreadCaml Note} text…}.

   Questo file è distribuito nei  termini della GNU LESSER GENERAL PUBLIC
   LICENSE (LGPL) versione 2.1, con l’eccezione indicata nel file LICENSE
   (in inglese).
   Modifiche: il codice originale escluso tramite commentatura è compreso
   tra (*-- e  --*); (*++ e ++*)  delimitano il nuovo codice;  le note ai
   commenti di OCamldoc sono marcate con {i {b BreadCaml Note} testo…}.
   —————————————————————————————————————————————————————————————————————— *)

(*++ *)
(* OCaml Backend for the MOS 6502 (BreadCaml). Derived from the RISC-V one. Copyright 2026 Institut National de Recherche en Informatique et en Automatique, and BreadCaml contributors. All rights reserved. This file is distributed under the terms of the GNU Lesser General Public License version 2.1, with the special exception on linking described in the file LICENSE. *)

(* Specific operations for the 6502 *)

open Format

(* Machine-specific command-line options *)

let command_line_options = []

(* Specific operations: none for now (candidates: increment/decrement of a
   zero-page pair, indexed load through (zp),Y, (zp,X) on a register array) *)

type specific_operation =
  | Inone_yet   (* placeholder, never generated *)

(* Addressing modes: register (a zero-page pair) + displacement; the
   displacement is placed in Y for (zp),Y, so it must fit in a byte. *)

type addressing_mode =
  | Iindexed of int                     (* reg + displ *)

let is_immediate n =
  (* 16-bit immediates (the code is generated as two byte operations) *)
  (n <= 0xFFFF) && (n >= -0x8000)

(* Sizes, endianness *)

let big_endian = false

let size_addr = 2
let size_int = size_addr
let size_float = 6            (* BASIC floating point (5 bytes) + status byte *)

(* A float in the stack: each byte is followed by $01, so that the GC, which
   scans the stack by 16-bit words, never takes it for a pointer *)
let size_float_slot = 12

(* Words on the stack: a Val slot or an argument takes 2 bytes; a raw slot
   (Int/Addr) takes 4, stored as [01 lo][01 hi] so that the GC, that scans
   the stack by parity, takes the two words as OCaml integers *)
let size_stack_word = 2

let allow_unaligned_access = true

(* Behavior of division *)

let division_crashes_on_overflow = false

(* Zero page address of each allocatable register (16-bit pair) *)

let zp_pair =
  [| 0x2F; 0x31; 0x33; 0x35; 0x37; 0x39; 0x3B; 0x3D; 0x3F; 0x41; 0x43; 0x45;
     0x03; 0x05; 0x08; 0x0A; 0x0E; 0x10;
     0x13; 0x15; 0x17; 0x19; 0x1B; 0x1D; 0x1F |]

(* Operations on addressing modes *)

let identity_addressing = Iindexed 0

let offset_addressing addr delta =
  match addr with
  | Iindexed n -> Iindexed(n + delta)

let num_args_addressing = function
  | Iindexed _ -> 1

(* Printing operations and addressing modes *)

let print_addressing printreg addr ppf arg =
  match addr with
  | Iindexed n ->
      let idx = if n <> 0 then Printf.sprintf " + %i" n else "" in
      fprintf ppf "%a%s" printreg arg.(0) idx

let print_specific_operation _printreg (Inone_yet : specific_operation)
    ppf _arg =
  fprintf ppf "none_yet"

(* Specific operations that are pure *)

let operation_is_pure (_ : specific_operation) = true

(* Specific operations that can raise *)

let operation_can_raise (_ : specific_operation) = false
(* ++*)
