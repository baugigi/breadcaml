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

(* [%irq "label"]: the function  C64.Irq.source -> unit  that registers the
   assembly routine "label" as the handler of an interrupt source (see c64_irq.mli).
   It is the application of an external whose primitive is  caml_irq__label: the
   drivers (bcamlc, bcamlnat, bcamlopt) generate, for each of these primitives, the
   assembly routine that gives the address of "label" to the runtime of C64.Irq. *)

open Asttypes
open Parsetree
open Ast_mapper
open Ast_helper

let err = "%%irq: expected the name of an assembly label, e.g. [%%irq \"my_irq\"]."

let valid name =
  name <> "" && not (name.[0] >= '0' && name.[0] <= '9') &&
  (let ok = ref true in
   String.iter (fun c -> match c with
       | 'a'..'z' | 'A'..'Z' | '0'..'9' | '_' -> ()
       | _ -> ok := false) name; !ok)

let id ~loc l = Exp.ident ~loc { txt = l; loc }

let expand ~loc name =
  let int_t = Typ.constr ~loc { txt = Longident.Lident "int"; loc } [] in
  let unit_t = Typ.constr ~loc { txt = Longident.Lident "unit"; loc } [] in
  let ext = Str.primitive ~loc
      (Val.mk ~loc ~prim:[ "caml_irq__" ^ name ] { txt = "f"; loc }
         (Typ.arrow ~loc Nolabel int_t unit_t)) in
  let m = { txt = Some "Irq__M"; loc } in
  let call =
    Exp.fun_ ~loc Nolabel None (Pat.var ~loc { txt = "s"; loc })
      (Exp.apply ~loc (id ~loc (Longident.Ldot (Longident.Lident "Irq__M", "f")))
         [ Nolabel,
           Exp.apply ~loc (id ~loc (Longident.Ldot (Longident.Lident "C64_irq", "code")))
             [ Nolabel, id ~loc (Longident.Lident "s") ] ]) in
  Exp.letmodule ~loc m (Mod.structure ~loc [ ext ]) call

let mapper =
  { default_mapper with
    expr = (fun mapper e ->
        match e.pexp_desc with
        | Pexp_extension ({ txt = "irq"; loc },
                          PStr [ { pstr_desc = Pstr_eval
                                       ({ pexp_desc = Pexp_constant
                                              (Pconst_string (name, _, _)) }, _) } ]) ->
            if valid name then expand ~loc name
            else Exp.extension ~loc (extension_of_error (Location.errorf ~loc "%s" err))
        | _ -> default_mapper.expr mapper e) }
