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
(*   Xavier Leroy and Pierre Weis, projet Cristal, INRIA Rocquencourt     *)
(*                                                                        *)
(*   Copyright 1996 Institut National de Recherche en Informatique et     *)
(*     en Automatique.                                                    *)
(*                                                                        *)
(*   All rights reserved.  This file is distributed under the terms of    *)
(*   the GNU Lesser General Public License version 2.1, with the          *)
(*   special exception on linking described in the file LICENSE.          *)
(*                                                                        *)
(**************************************************************************)

open CamlinternalFormatBasics

(*--
open CamlinternalFormat
--*)
(*++ *)
(* {i {b BreadCaml Note} This is a new implementation of Printf. The format is
   no longer turned into a chain of closures by the [make_printf] of
   CamlinternalFormat (about 8 KB of bytecode and 16 KB of native code whenever
   any function of this module is used): [arity] counts the arguments that a
   format takes, [collect] receives them one at a time, with closures of one
   argument, and [run] walks the format and prints. The padding of the strings
   and the conversion of the integers are made by assembly primitives. The
   supported conversions are the same as before: not supported are the ones of
   int32, int64 and nativeint, [%#d], [%e], [%E], [%h], [%H], [%(], [%{] and the
   ones that only Format and Scanf use, which raise [Invalid_argument]. } *)

external fix_padding : padty -> int -> string -> string = "caml_nonstd_fmt_pad"
external fmt_int : int_conv -> int -> int -> string = "caml_nonstd_fmt_int"
external fmt_float : int -> float -> string = "caml_nonstd_fmt_float"
external bos : string -> bytes = "%bytes_of_string"
external bts : bytes -> string = "%bytes_to_string"

let unsupported () = invalid_arg "Printf: unsupported conversion"

let string_of_formatting_lit formatting_lit = match formatting_lit with
  | Close_box            -> "@]"
  (* "{" starts a special token for the bcamlppx: use [%ascii] for "}" *)
  | Close_tag            -> [%ascii "@}"]
  | Break (str, _, _)    -> str
  | FFlush               -> "@?"
  | Force_newline        -> "@\r"      (* RETURN: newline on the C64 *)
  | Flush_newline        -> "@."
  | Magic_size (str, _)  -> str
  | Escaped_at           -> "@@"
  | Escaped_percent      -> "@%"
  (* "@" followed by any other char, e.g. "user@host": printed as is. *)
  | Scan_indic c         ->
    let s = Bytes.create 2 in
    Bytes.unsafe_set s 0 '@'; Bytes.unsafe_set s 1 c;
    Bytes.unsafe_to_string s



(* string_of_float, without the final '.' of the integral values ("3." -> "3"):
   what %g and the fallback of %f print. *)
let float_string x =
  let s = string_of_float x in
  let len = String.length s in
  if len > 0 && String.unsafe_get s (len - 1) = '.'
  then String.sub s 0 (len - 1) else s

(* %f: fixed notation. Up to 9 decimals are got from the ROM, more are 0s. *)
let fixed_float prec x =
  let p = if prec > 9 then 9 else prec in
  let s = fmt_float p x in
  if s = "" then float_string x
  else if prec > p then s ^ String.make (prec - p) '0'
  else s

(* %F: a valid OCaml float lexeme (string_of_float always gives one). *)
let caml_float x =
  if x <> x then "nan"
  else if x = infinity then "infinity"
  else if x = neg_infinity then "neg_infinity"
  else string_of_float x

(* Convert a float to a string according to a conversion. *)
let convert_float fconv prec x =
  let s = match snd fconv with
    | Float_f -> fixed_float (abs prec) x
    | Float_g | Float_G -> float_string x
    | Float_F -> caml_float x
    | Float_e | Float_E | Float_h | Float_H | Float_CF -> unsupported () in
  match fst fconv with
  | Float_flag_ -> s
  | Float_flag_p ->
    if String.length s > 0 && String.unsafe_get s 0 <> '-' then "+" ^ s else s
  | Float_flag_s ->
    if String.length s > 0 && String.unsafe_get s 0 <> '-' then " " ^ s else s



(* Where the output goes. *)
type dest =
  { out : string -> unit;
    outc : char -> unit;
    flush : unit -> unit;
    alpha : Obj.t -> Obj.t -> unit;     (* %a: the function and its argument *)
    theta : Obj.t -> unit }             (* %t *)

let default_float_precision fconv =
  match snd fconv with
  | Float_F -> 12
  | _ -> -6

(* Arguments taken by a padding / a precision: 0 or 1 (the [*] of the format). *)
let pad_args : type x y. (x, y) padding -> int = function
  | Arg_padding _ -> 1 | _ -> 0
let prec_args : type x y. (x, y) precision -> int = function
  | Arg_precision -> 1 | _ -> 0

(* The number of arguments of a format, [n] more than those seen so far. *)
let rec arity : type a b c d e f. (a, b, c, d, e, f) fmt -> int -> int =
  fun fmt n -> match fmt with
  | End_of_format -> n
  | String_literal (_, r) -> arity r n
  | Char_literal (_, r) -> arity r n
  | Flush r -> arity r n
  | Formatting_lit (_, r) -> arity r n
  | Char r -> arity r (n + 1)
  | Caml_char r -> arity r (n + 1)
  | String (p, r) -> arity r (n + 1 + pad_args p)
  | Caml_string (p, r) -> arity r (n + 1 + pad_args p)
  | Bool (p, r) -> arity r (n + 1 + pad_args p)
  | Int (_, p, q, r) -> arity r (n + 1 + pad_args p + prec_args q)
  | Float (_, p, q, r) -> arity r (n + 1 + pad_args p + prec_args q)
  | Alpha r -> arity r (n + 2)
  | Theta r -> arity r (n + 1)
  | _ -> unsupported ()

let nth_arg : Obj.t list -> Obj.t * Obj.t list = function
  | x :: t -> x, t
  | [] -> invalid_arg "Printf: missing argument"

let get_padding : type x y.
    (x, y) padding -> Obj.t list -> (padty * int) * Obj.t list =
  fun pad args -> match pad with
  | No_padding -> (Right, 0), args
  | Lit_padding (p, w) -> (p, w), args
  | Arg_padding p -> let w, t = nth_arg args in (p, (Obj.obj w : int)), t

let get_precision : type x y. (x, y) precision -> Obj.t list -> int * Obj.t list =
  fun prec args -> match prec with
  | No_precision -> -1, args
  | Lit_precision n -> n, args
  | Arg_precision -> let n, t = nth_arg args in abs (Obj.obj n : int), t

(* Print a format with its arguments. *)
let rec run : type a b c d e f.
    (a, b, c, d, e, f) fmt -> Obj.t list -> dest -> unit =
  fun fmt args d -> match fmt with
  | End_of_format -> ()
  | String_literal (s, r) -> d.out s; run r args d
  | Char_literal (c, r) -> d.outc c; run r args d
  | Flush r -> d.flush (); run r args d
  | Formatting_lit (l, r) -> d.out (string_of_formatting_lit l); run r args d
  | Char r -> let x, t = nth_arg args in d.outc (Obj.obj x); run r t d
  | Caml_char r ->
    let x, t = nth_arg args in
    d.out ("'" ^ Char.escaped (Obj.obj x) ^ "'"); run r t d
  | String (p, r) ->
    let (pt, w), t = get_padding p args in
    let x, t = nth_arg t in
    d.out (fix_padding pt w (Obj.obj x : string)); run r t d
  | Caml_string (p, r) ->
    let (pt, w), t = get_padding p args in
    let x, t = nth_arg t in
    d.out (fix_padding pt w
             ("\"" ^ bts (Bytes.escaped (bos (Obj.obj x : string))) ^ "\""));
    run r t d
  | Bool (p, r) ->
    let (pt, w), t = get_padding p args in
    let x, t = nth_arg t in
    d.out (fix_padding pt w (string_of_bool (Obj.obj x : bool))); run r t d
  | Int (conv, p, q, r) ->
    let (pt, w), t = get_padding p args in
    let prec, t = get_precision q t in
    let x, t = nth_arg t in
    d.out (fix_padding pt w (fmt_int conv prec (Obj.obj x : int))); run r t d
  | Float (conv, p, q, r) ->
    let (pt, w), t = get_padding p args in
    let prec, t = get_precision q t in
    let x, t = nth_arg t in
    let prec = if prec < 0 then default_float_precision conv else prec in
    d.out (fix_padding pt w (convert_float conv prec (Obj.obj x : float)));
    run r t d
  | Alpha r ->
    let f, t = nth_arg args in
    let x, t = nth_arg t in
    d.alpha f x; run r t d
  | Theta r -> let f, t = nth_arg args in d.theta f; run r t d
  | _ -> unsupported ()

(* A function that takes [n] arguments, one at a time, and then calls [k] with
   the list of them. The list is immutable: a partial application can be used
   more than once. *)
let rec collect n args k : Obj.t =
  if n = 0 then k (List.rev args)
  else Obj.repr (fun x -> collect (n - 1) (Obj.repr x :: args) k)

let kall (Format (fmt, _)) body =
  collect (arity fmt 0) [] (fun args -> body fmt args)

let chan oc =
  { out = output_string oc;
    outc = output_char oc;
    flush = (fun () -> flush oc);
    alpha = (fun f x -> (Obj.obj f : out_channel -> Obj.t -> unit) oc x);
    theta = (fun f -> (Obj.obj f : out_channel -> unit) oc) }

let buf b =
  { out = Buffer.add_string b;
    outc = Buffer.add_char b;
    flush = ignore;
    alpha = (fun f x -> (Obj.obj f : Buffer.t -> Obj.t -> unit) b x);
    theta = (fun f -> (Obj.obj f : Buffer.t -> unit) b) }

(* The same for sprintf, whose %a and %t return a string. *)
let str b =
  { out = Buffer.add_string b;
    outc = Buffer.add_char b;
    flush = ignore;
    alpha = (fun f x ->
        Buffer.add_string b ((Obj.obj f : unit -> Obj.t -> string) () x));
    theta = (fun f -> Buffer.add_string b ((Obj.obj f : unit -> string) ())) }

let kfprintf k o fmt =
  Obj.obj (kall fmt (fun fmt args -> run fmt args (chan o); Obj.repr (k o)))
let kbprintf k b fmt =
  Obj.obj (kall fmt (fun fmt args -> run fmt args (buf b); Obj.repr (k b)))
let ikfprintf k oc fmt =
  Obj.obj (kall fmt (fun _ _ -> Obj.repr (k oc)))
let ikbprintf = ikfprintf

let fprintf oc fmt = kfprintf ignore oc fmt
let bprintf b fmt = kbprintf ignore b fmt
let ifprintf oc fmt = ikfprintf ignore oc fmt
let ibprintf b fmt = ikbprintf ignore b fmt
let printf fmt = fprintf stdout fmt
let eprintf fmt = fprintf stderr fmt

let ksprintf k fmt =
  Obj.obj (kall fmt (fun fmt args ->
      let b = Buffer.create 64 in
      run fmt args (str b);
      Obj.repr (k (Buffer.contents b))))

let sprintf fmt = ksprintf (fun s -> s) fmt

let kprintf = ksprintf
(* ++*)
