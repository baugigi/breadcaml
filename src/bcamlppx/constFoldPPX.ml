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
(* Constant folding of integer expressions, so that they can be written in the
   source code in the readable way, for instance
     Hw.Mem.peek (0xD020 - 0x10000)       Vic.poke 0x20 (1 lsl 3 lor 2)
   The literals of the compiler that BreadCaml uses (ocamlc) are 63-bit
   integers, whereas BreadCaml integers have 15 bits, and ocamlc does not
   compute the operations on the constants: 0xD020 does not fit and the
   program is rejected by the assembler.  Here the operations on integer
   literals are computed with exact arithmetic, and the result replaces the
   expression if it is a valid BreadCaml integer, that is in [-16384, 16383]
   (otherwise the expression is left as it is, with its run-time meaning).

   Folded: the binary operators + - * / mod land lor lxor lsl lsr asr and the
   functions min and max; the unary ~- ~+ lnot succ pred abs; the arguments
   being integer literals (without suffix: 5l, 5L and 5n are other types) or
   already folded expressions.  The operators and the functions must be the
   ones of Stdlib (no qualification, or Stdlib.): the expressions inside a
   local open (M.(...), let open M in ...) are not touched, since M may define
   its own operators. Division by 0 and shifts by an amount outside 0..14 are
   not folded; lsr is folded for arguments in 0..16383 only. *)

open Asttypes
open Parsetree
open Ast_mapper
open Ast_helper

let lo = -16384 and hi = 16383
let big = 1 lsl 30               (* operands beyond it: no folding (no overflow) *)

let value e =
  match e.pexp_desc with
  | Pexp_constant (Pconst_integer (s, None)) ->
    (match int_of_string_opt s with
     | Some v when -big <= v && v <= big -> Some v
     | _ -> None)
  | _ -> None

let op_name f =
  match f.pexp_desc with
  | Pexp_ident { txt = Longident.Lident n; _ }
  | Pexp_ident { txt = Longident.Ldot (Longident.Lident "Stdlib", n); _ } ->
    Some n
  | _ -> None

let binary name a b =
  match name with
  | "+" -> Some (a + b)
  | "-" -> Some (a - b)
  | "*" -> Some (a * b)
  | "/" -> if b = 0 then None else Some (a / b)
  | "mod" -> if b = 0 then None else Some (a mod b)
  | "land" -> Some (a land b)
  | "lor" -> Some (a lor b)
  | "lxor" -> Some (a lxor b)
  | "lsl" -> if 0 <= b && b <= 14 then Some (a lsl b) else None
  | "lsr" -> if 0 <= b && b <= 14 && 0 <= a && a <= hi then Some (a lsr b) else None
  | "asr" -> if 0 <= b && b <= 14 && lo <= a && a <= hi then Some (a asr b) else None
  | "min" -> Some (min a b)
  | "max" -> Some (max a b)
  | _ -> None

let unary name a =
  match name with
  | "~-" -> Some (- a)
  | "~+" -> Some a
  | "lnot" -> Some (lnot a)
  | "succ" -> Some (a + 1)
  | "pred" -> Some (a - 1)
  | "abs" -> Some (abs a)
  | _ -> None

let literal e v =
  Exp.constant ~loc:e.pexp_loc ~attrs:e.pexp_attributes
    (Pconst_integer (string_of_int v, None))

let fold e =
  let result =
    match e.pexp_desc with
    | Pexp_apply (f, [ (Nolabel, x) ]) ->
      (match op_name f, value x with
       | Some n, Some a -> unary n a
       | _ -> None)
    | Pexp_apply (f, [ (Nolabel, x); (Nolabel, y) ]) ->
      (match op_name f, value x, value y with
       | Some n, Some a, Some b -> binary n a b
       | _ -> None)
    | _ -> None in
  match result with
  | Some v when lo <= v && v <= hi -> literal e v
  | _ -> e

let expr mapper e =
  match e.pexp_desc with
  | Pexp_open _ -> e
  | _ -> fold (default_mapper.expr mapper e)

let mapper = { default_mapper with expr }
