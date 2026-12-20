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

(* Code overlays (see c64_overlay.mli).
   The ppx turns  [%overlay "file" (fun () -> body)]  into the application of
   the primitive caml_overlay__<hex of file> (the identity) to a closure.  In
   the bytecode that is
        CLOSURE (n, L) ; C_CALL1 caml_overlay__<hex>
   and the code of the body is the set of the instructions reachable from L
   without following the pointers of CLOSURE and CLOSUREREC: the closures
   created by the body stay in the main code.  The ocamlc emits the body of a
   function in one piece, followed by the code of its closures, so that set
   must be a contiguous range of addresses ending with an instruction that
   does not fall through; if it is not, or if a pointer from outside enters
   it but the one of the CLOSURE above, the function is rejected. *)

open OByteLib.Instr

let prefix = "caml_overlay__"
let plen = String.length prefix

(* The name of the file, from the primitive's name (hexadecimal) *)
let file_of_prim p =
  let h = String.sub p plen (String.length p - plen) in
  if String.length h mod 2 <> 0 then failwith ("bad overlay name: " ^ p);
  String.init (String.length h / 2)
    (fun i -> Char.chr (int_of_string ("0x" ^ String.sub h (2 * i) 2)))

let is_overlay_prim p =
  String.length p > plen && String.sub p 0 plen = prefix

(* Where the control goes from [ins], not counting the next instruction:
   (targets, falls_through) *)
let flow = function
  | BRANCH p -> ([p], false)
  | BRANCHIF p | BRANCHIFNOT p | PUSHTRAP p | PUSH_RETADDR p -> ([p], true)
  | BEQ (_, p) | BNEQ (_, p) | BLTINT (_, p) | BLEINT (_, p) | BGTINT (_, p)
  | BGEINT (_, p) | BULTINT (_, p) | BUGEINT (_, p) -> ([p], true)
  | SWITCH (_, ps) -> (Array.to_list ps, false)
  | RETURN _ | APPTERM _ | APPTERM1 _ | APPTERM2 _ | APPTERM3 _ | STOP
  | RAISE | RERAISE | RAISE_NOTRACE -> ([], false)
  | _ -> ([], true)

(* The range [lo, hi) of the body that starts at [entry] *)
let body code entry =
  let n = Array.length code in
  let seen = Array.make n false in
  let work = ref [entry] in
  while !work <> [] do
    match !work with
    | [] -> ()
    | i :: rest ->
      work := rest;
      if i < 0 || i >= n then failwith "overlay: code pointer out of range";
      if not seen.(i) then begin
        seen.(i) <- true;
        let (targets, falls) = flow code.(i) in
        work := targets @ !work;
        if falls then work := (i + 1) :: !work
      end
  done;
  let lo = ref n and hi = ref (-1) in
  Array.iteri (fun i b -> if b then (lo := min !lo i; hi := i)) seen;
  for i = !lo to !hi do
    if not seen.(i) then
      failwith "overlay: the code of the function is not contiguous"
  done;
  if snd (flow code.(!hi)) then
    failwith "overlay: the code of the function does not end with a return";
  if !lo <> entry then failwith "overlay: the entry is not the first instruction";
  (!lo, !hi + 1)

(* All the overlays of the program, in order of appearance: (file, range) *)
let find ~statics code prim =
  let acc = ref [] in
  Array.iteri (fun i ins ->
      match ins with
      | C_CALL1 p when p < Array.length prim && is_overlay_prim prim.(p) ->
        (* the closure is either built here (it has free variables) or, when
           it has none, it is a static one, a global of the program *)
        let entry = if i = 0 then None else match code.(i - 1) with
          | CLOSURE (_, l) -> Some l
          | GETGLOBAL g | PUSHGETGLOBAL g -> List.assoc_opt g statics
          | _ -> None in
        (match entry with
         | Some l ->
           let file = file_of_prim prim.(p) in
           if List.mem_assoc file !acc then
             failwith (Printf.sprintf "overlay: file '%s' used twice" file);
           acc := (file, body code l) :: !acc
         | None -> failwith "overlay: the argument is not a literal function")
      | _ -> ()) code;
  let ovl = List.rev !acc in
  (* nothing outside a body but its CLOSURE may point into it *)
  List.iter (fun (file, (lo, hi)) ->
      Array.iteri (fun i ins ->
          let inside = List.exists (fun (_, (l, h)) -> i >= l && i < h) ovl in
          if not inside then
            List.iter (fun p ->
                if p >= lo && p < hi && not (p = lo && (match ins with CLOSURE _ -> true | _ -> false)) then
                  failwith (Printf.sprintf
                              "overlay '%s': a pointer from outside enters the body" file))
              (get_ptrs ins)) code) ovl;
  ovl
