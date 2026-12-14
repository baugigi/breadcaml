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
(**************************************************************************)
(*                                                                        *)
(*                                 OCaml                                  *)
(*                                                                        *)
(*             Xavier Leroy, projet Cristal, INRIA Rocquencourt           *)
(*                        Nicolas Ojeda Bar, LexiFi                       *)
(*                                                                        *)
(*   Copyright 2016 Institut National de Recherche en Informatique et     *)
(*     en Automatique.                                                    *)
(*                                                                        *)
(*   All rights reserved.  This file is distributed under the terms of    *)
(*   the GNU Lesser General Public License version 2.1, with the          *)
(*   special exception on linking described in the file LICENSE.          *)
(*                                                                        *)
(**************************************************************************)

type repr =
  | Int32 of int32
  | Int64 of int64

module type S = sig
  type t
  val zero : t
  val one : t
  val minus_one : t
  val neg : t -> t
  val add : t -> t -> t
  val sub : t -> t -> t
  val mul : t -> t -> t
  val div : t -> t -> t
  val unsigned_div : t -> t -> t
  val rem : t -> t -> t
  val unsigned_rem : t -> t -> t
  val succ : t -> t
  val pred : t -> t
  val abs : t -> t
  val max_int : t
  val min_int : t
  val logand : t -> t -> t
  val logor : t -> t -> t
  val logxor : t -> t -> t
  val lognot : t -> t
  val shift_left : t -> int -> t
  val shift_right : t -> int -> t
  val shift_right_logical : t -> int -> t
  val of_int : int -> t
  val of_int_exn : int -> t
  val to_int : t -> int
  val of_float : float -> t
  val to_float : t -> float
  val of_int32 : int32 -> t
  val to_int32 : t -> int32
  val of_int64 : int64 -> t
  val to_int64 : t -> int64
  val of_string : string -> t
  val to_string : t -> string
  val compare: t -> t -> int
  val unsigned_compare : t -> t -> int
  val equal: t -> t -> bool
  val repr: t -> repr
  val print : Format.formatter -> t -> unit
end

(*--
let size = Sys.word_size
(* Later, this will be set by the configure script
   in order to support cross-compilation. *)
--*)
(*++ *)
let size = Config.target_word_size

(* A word of 16 bits, for targets like the 6502. The values are represented as
   [int32] (so [repr] needs no new case), always kept as the sign extension of
   their 16 low bits: every operation that can leave the range wraps. *)
module Int16 = struct
  type t = int32
  let wrap x = Int32.shift_right (Int32.shift_left x 16) 16
  let zero = 0l
  let one = 1l
  let minus_one = -1l
  let neg x = wrap (Int32.neg x)
  let add a b = wrap (Int32.add a b)
  let sub a b = wrap (Int32.sub a b)
  let mul a b = wrap (Int32.mul a b)
  let div a b = wrap (Int32.div a b)
  let rem a b = wrap (Int32.rem a b)
  let unsigned_div a b =
    let u x = Int32.logand x 0xFFFFl in wrap (Int32.div (u a) (u b))
  let unsigned_rem a b =
    let u x = Int32.logand x 0xFFFFl in wrap (Int32.rem (u a) (u b))
  let succ x = add x 1l
  let pred x = sub x 1l
  let abs x = wrap (Int32.abs x)
  let max_int = 0x7FFFl
  let min_int = -0x8000l
  let logand = Int32.logand
  let logor = Int32.logor
  let logxor = Int32.logxor
  let lognot = Int32.lognot
  let shift_left x n = wrap (Int32.shift_left x n)
  let shift_right = Int32.shift_right
  let shift_right_logical x n =
    wrap (Int32.shift_right_logical (Int32.logand x 0xFFFFl) n)
  let of_int n = wrap (Int32.of_int n)
  let of_int_exn n =
    if n < -0x8000 || n > 0x7FFF then
      Misc.fatal_errorf "Targetint.of_int_exn: 0x%x out of range" n
    else Int32.of_int n
  let to_int = Int32.to_int
  let of_float f = wrap (Int32.of_float f)
  let to_float = Int32.to_float
  let of_int32 x = wrap x
  let to_int32 x = x
  let of_int64 x = wrap (Int64.to_int32 x)
  let to_int64 = Int64.of_int32
  let of_string s = wrap (Int32.of_string s)
  let to_string = Int32.to_string
  let compare = Int32.compare
  let unsigned_compare a b =
    Int32.compare (Int32.logand a 0xFFFFl) (Int32.logand b 0xFFFFl)
  let equal = Int32.equal
  let repr x = Int32 x
  let print ppf t = Format.fprintf ppf "%ld" t
end
(* ++*)

module Int32 = struct
  include Int32
  let of_int_exn =
    match Sys.word_size with (* size of [int] *)
    | 32 ->
        Int32.of_int
    | 64 ->
        fun n ->
          if n < Int32.(to_int min_int) || n > Int32.(to_int max_int) then
            Misc.fatal_errorf "Targetint.of_int_exn: 0x%x out of range" n
          else
            Int32.of_int n
    | _ ->
        assert false
  let of_int32 x = x
  let to_int32 x = x
  let of_int64 = Int64.to_int32
  let to_int64 = Int64.of_int32
  let repr x = Int32 x
  let print ppf t = Format.fprintf ppf "%ld" t
end

module Int64 = struct
  include Int64
  let of_int_exn = Int64.of_int
  let of_int64 x = x
  let to_int64 x = x
  let repr x = Int64 x
  let print ppf t = Format.fprintf ppf "%Ld" t
end

include (val
          (match size with
(*++ *)
           | 16 -> (module Int16)
(* ++*)
           | 32 -> (module Int32)
           | 64 -> (module Int64)
           | _ -> assert false
          ) : S)
