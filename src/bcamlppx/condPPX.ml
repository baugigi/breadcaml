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

(* CONDITIONAL COMPILATION, selected by the compiler that is running.

   The floating attributes [@@@if COND], [@@@elif COND], [@@@else] and
   [@@@endif] (in implementations and in interfaces) keep or drop the items
   they delimit, before anything else is done to them (the strings of COND are
   not translated to PETSCII). They can be nested. COND is an expression made of
       backend = "name"    backend <> "name"    not COND    COND && COND
       COND || COND        true    false
   where "name" is the argument of the -backend option of bcamlppx: "bcamlc",
   "bcamlnat" (the bytecode compiler and the one with the native back end of
   BreadCaml) or "bcamlopt" (ocamlopt for the 6502). Without -backend the name
   is "bytecode": the libraries of the bytecode compilers are compiled once and
   shared by bcamlc and bcamlnat. *)

open Parsetree
open Ast_mapper

let backend = ref "bytecode"

let error loc msg = raise (Location.Error (Location.error ~loc msg))

let rec eval (e : expression) = match e.pexp_desc with
  | Pexp_construct ({ txt = Longident.Lident "true"; _ }, None) -> true
  | Pexp_construct ({ txt = Longident.Lident "false"; _ }, None) -> false
  | Pexp_apply ({ pexp_desc = Pexp_ident { txt = Longident.Lident op; _ }; _ },
                [ (Asttypes.Nolabel, a); (Asttypes.Nolabel, b) ])
    when op = "=" || op = "<>" ->
    (match a.pexp_desc, b.pexp_desc with
     | Pexp_ident { txt = Longident.Lident "backend"; _ },
       Pexp_constant (Pconst_string (s, _, _))
     | Pexp_constant (Pconst_string (s, _, _)),
       Pexp_ident { txt = Longident.Lident "backend"; _ } ->
       (s = !backend) = (op = "=")
     | _ -> error e.pexp_loc "conditional compilation: expected backend = \"name\"")
  | Pexp_apply ({ pexp_desc = Pexp_ident { txt = Longident.Lident "not"; _ }; _ },
                [ (Asttypes.Nolabel, a) ]) -> not (eval a)
  | Pexp_apply ({ pexp_desc = Pexp_ident { txt = Longident.Lident "&&"; _ }; _ },
                [ (Asttypes.Nolabel, a); (Asttypes.Nolabel, b) ]) -> eval a && eval b
  | Pexp_apply ({ pexp_desc = Pexp_ident { txt = Longident.Lident "||"; _ }; _ },
                [ (Asttypes.Nolabel, a); (Asttypes.Nolabel, b) ]) -> eval a || eval b
  | _ -> error e.pexp_loc "conditional compilation: unsupported condition"

type marker = If of expression | Elif of expression | Else | Endif

let marker_of_attr (a : attribute) loc =
  let cond () = match a.attr_payload with
    | PStr [ { pstr_desc = Pstr_eval (e, _); _ } ] -> e
    | _ -> error loc "conditional compilation: the condition is missing" in
  match a.attr_name.txt with
  | "if" -> Some (If (cond ()))
  | "elif" -> Some (Elif (cond ()))
  | "else" -> Some Else
  | "endif" -> Some Endif
  | _ -> None

(* Generic filter. [attr item] gives the floating attribute of a marker item. *)
let filter attr loc_of items =
  (* stack of (parent active, a branch was taken, current branch active) *)
  let stack = ref [] in
  let active () = match !stack with [] -> true | (_, _, a) :: _ -> a in
  let out = ref [] in
  List.iter (fun it ->
      let loc = loc_of it in
      match (match attr it with Some a -> marker_of_attr a loc | None -> None) with
      | Some (If e) ->
        let p = active () in
        let v = p && eval e in
        stack := (p, v, v) :: !stack
      | Some (Elif e) ->
        (match !stack with
         | (p, taken, _) :: r ->
           let v = p && not taken && eval e in
           stack := (p, taken || v, v) :: r
         | [] -> error loc "[@@@elif] without [@@@if]")
      | Some Else ->
        (match !stack with
         | (p, taken, _) :: r -> stack := (p, true, p && not taken) :: r
         | [] -> error loc "[@@@else] without [@@@if]")
      | Some Endif ->
        (match !stack with
         | _ :: r -> stack := r
         | [] -> error loc "[@@@endif] without [@@@if]")
      | None -> if active () then out := it :: !out) items;
  if !stack <> [] then
    error (match items with i :: _ -> loc_of i | [] -> Location.none)
      "[@@@if] without [@@@endif]";
  List.rev !out

let has_markers_str items =
  List.exists (fun i -> match i.pstr_desc with
      | Pstr_attribute a -> List.mem a.attr_name.txt [ "if"; "elif"; "else"; "endif" ]
      | _ -> false) items
let has_markers_sig items =
  List.exists (fun i -> match i.psig_desc with
      | Psig_attribute a -> List.mem a.attr_name.txt [ "if"; "elif"; "else"; "endif" ]
      | _ -> false) items

let structure items =
  if not (has_markers_str items) then items
  else filter (fun i -> match i.pstr_desc with Pstr_attribute a -> Some a | _ -> None)
      (fun i -> i.pstr_loc) items
let signature items =
  if not (has_markers_sig items) then items
  else filter (fun i -> match i.psig_desc with Psig_attribute a -> Some a | _ -> None)
      (fun i -> i.psig_loc) items

(* PER-DECLARATION ATTRIBUTES for the externals, to share a declaration between
   the compilers when only the primitive (or being an external) changes:
     external f : t = "caml_a" [@@prim_in ("bcamlopt", "caml_b")]
   with the compiler "bcamlopt" the primitive is "caml_b" (a name such as
   "%identity" is fine);
     external f : t = "caml_a" [@@val_in "bcamlopt"]
   with the compiler "bcamlopt", in an interface, the declaration is [val f : t]
   (the implementation, which is selected with [@@@if], defines f as a function).
   Both can appear many times, for different compilers. *)
let string_of_payload (a : attribute) =
  match a.attr_payload with
  | PStr [ { pstr_desc = Pstr_eval ({ pexp_desc = Pexp_constant (Pconst_string (s, _, _)); _ }, _); _ } ] -> Some s
  | _ -> None

let pair_of_payload (a : attribute) =
  match a.attr_payload with
  | PStr [ { pstr_desc = Pstr_eval ({ pexp_desc = Pexp_tuple [
      { pexp_desc = Pexp_constant (Pconst_string (b, _, _)); _ };
      { pexp_desc = Pexp_constant (Pconst_string (n, _, _)); _ } ]; _ }, _); _ } ] -> Some (b, n)
  | _ -> None

let value_description ~in_sig (vd : value_description) =
  if vd.pval_prim = [] then vd
  else
    List.fold_left (fun vd (a : attribute) ->
        match a.attr_name.txt with
        | "prim_in" ->
          let vd = { vd with pval_attributes =
                               List.filter (fun x -> x != a) vd.pval_attributes } in
          (match pair_of_payload a with
           | Some (b, n) -> if b = !backend then { vd with pval_prim = [ n ] } else vd
           | None -> error a.attr_loc "[@@prim_in (\"backend\", \"primitive\")] expected")
        | "val_in" ->
          let vd = { vd with pval_attributes =
                               List.filter (fun x -> x != a) vd.pval_attributes } in
          if not in_sig then error a.attr_loc "[@@val_in] only in interfaces"
          else (match string_of_payload a with
              | Some b -> if b = !backend then { vd with pval_prim = [] } else vd
              | None -> error a.attr_loc "[@@val_in \"backend\"] expected")
        | _ -> vd) vd vd.pval_attributes

let structure_item (si : structure_item) = match si.pstr_desc with
  | Pstr_primitive vd -> { si with pstr_desc = Pstr_primitive (value_description ~in_sig:false vd) }
  | _ -> si
let signature_item (si : signature_item) = match si.psig_desc with
  | Psig_value vd -> { si with psig_desc = Psig_value (value_description ~in_sig:true vd) }
  | _ -> si

let mapper =
  { default_mapper with
    structure_item = (fun m s -> default_mapper.structure_item m (structure_item s));
    signature_item = (fun m s -> default_mapper.signature_item m (signature_item s));
    structure = (fun m s -> default_mapper.structure m (structure s));
    signature = (fun m s -> default_mapper.signature m (signature s)) }
