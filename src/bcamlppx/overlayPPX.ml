(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 20-Dec-2026 Piero Furiesi
   
   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.
   
   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

(* [%overlay "file" (fun () -> body)]: a code overlay (see c64_overlay.mli).
   It becomes
     let module Overlay__M = struct external mark : 'a -> 'a
                                      = "caml_overlay__<hex of file>" end in
     C64_overlay.make "file" (Overlay__M.mark (fun () -> body))
   The primitive is the identity: bcamlc and bcamlnat find in the bytecode the
   closure given to it, place its code in the overlay area and write the file
   (the name of the file is the primitive's, in hexadecimal, because it must
   be a valid assembly label). *)

open Asttypes
open Parsetree
open Ast_mapper
open Ast_helper

let err_form = "%%overlay: expected [%%overlay \"file\" (fun () -> ...)]."
let err_name = "%%overlay: the name of the file must have at most 16 characters \
                of A-Z a-z 0-9 . _ -"
let err_backend = "%%overlay: overlays are supported only by bcamlc and bcamlnat."
let err_call = "%%overlay: an overlay cannot call another overlay (the program \
                is the orchestrator)."

let valid name =
  let n = String.length name in
  n >= 1 && n <= 16 &&
  (let ok = ref true in
   String.iter (fun c -> match c with
       | 'a'..'z' | 'A'..'Z' | '0'..'9' | '.' | '_' | '-' -> ()
       | _ -> ok := false) name; !ok)

let hex name =
  String.concat "" (List.map (fun c -> Printf.sprintf "%02x" (Char.code c))
                      (List.of_seq (String.to_seq name)))

let id ~loc l = Exp.ident ~loc { txt = l; loc }

(* does the body use Overlay.call (with any prefix)? *)
let calls_overlay body =
  let found = ref false in
  let it = { Ast_iterator.default_iterator with
             expr = (fun it e ->
                 (match e.pexp_desc with
                  | Pexp_ident { txt = Longident.Ldot (m, "call"); _ } ->
                      (match Longident.flatten m with
                       | l when (match List.rev l with
                           | ("Overlay" | "C64_overlay") :: _ -> true
                           | _ -> false) -> found := true
                       | _ -> ())
                  | _ -> ());
                 Ast_iterator.default_iterator.expr it e) } in
  it.expr it body; !found

let is_unit_fun e = match e.pexp_desc with
  | Pexp_fun (Nolabel, None,
              { ppat_desc = (Ppat_construct ({ txt = Longident.Lident "()"; _ }, None)
                            | Ppat_any); _ }, _) -> true
  | _ -> false

let error ~loc msg = Exp.extension ~loc (extension_of_error (Location.errorf ~loc "%s" msg))

let expand ~loc name f =
  (* 'a -> 'a, not (unit -> unit) -> (unit -> unit): the arity of an external
     is the number of the arrows of its type, and the primitive has one
     argument *)
  let a_t = Typ.var ~loc "a" in
  let ext = Str.primitive ~loc
      (Val.mk ~loc ~prim:[ "caml_overlay__" ^ hex name ] { txt = "mark"; loc }
         (Typ.arrow ~loc Nolabel a_t a_t)) in
  let m = { txt = Some "Overlay__M"; loc } in
  let str s = Exp.constant ~loc (Pconst_string (s, loc, None)) in
  Exp.letmodule ~loc m (Mod.structure ~loc [ ext ])
    (Exp.apply ~loc (id ~loc (Longident.Ldot (Longident.Lident "C64_overlay", "make")))
       [ Nolabel, str name;
         Nolabel, Exp.apply ~loc
           (id ~loc (Longident.Ldot (Longident.Lident "Overlay__M", "mark")))
           [ Nolabel, f ] ])

let mapper =
  { default_mapper with
    expr = (fun mapper e ->
        match e.pexp_desc with
        | Pexp_extension ({ txt = "overlay"; loc }, PStr [ { pstr_desc = Pstr_eval
              ({ pexp_desc = Pexp_apply
                     ({ pexp_desc = Pexp_constant (Pconst_string (name, _, _)); _ },
                      [ (Nolabel, f) ]); _ }, _); _ } ]) ->
            if !CondPPX.backend = "bcamlopt" then error ~loc err_backend
            else if not (valid name) then error ~loc err_name
            else if not (is_unit_fun f) then error ~loc err_form
            else if calls_overlay f then error ~loc err_call
            else expand ~loc name (default_mapper.expr mapper f)
        | Pexp_extension ({ txt = "overlay"; loc }, _) -> error ~loc err_form
        | _ -> default_mapper.expr mapper e) }
