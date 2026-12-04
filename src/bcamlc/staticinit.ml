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
open OByteLib.Normalised_instr

(* STATIC INITIALIZATION OF THE GLOBALS (-O static-init)

   The code that initializes a module builds, at run time, a closure for each
   function (CLOSURE 0 p; SETGLOBAL g), pushes the constants of the module and
   gathers them in a block.  All of this is known at compile time: it is better
   to store the closures, the constants and the blocks in the global data, as
   the compiler does for the constants of the program, and to leave in the
   code only what has to be computed.

   The code is scanned for runs of straight-line instructions (no jump target
   inside) that the pass simulates on a symbolic stack, while the values are
   known:

     CONSTINT n            the integer n
     CLOSURE (0, p)        a closure without environment (the code at p)
     GETGLOBAL g           the value of a global that is a constant of the
                           program, or that this pass has made static
     PUSH, ACC k, POP k    the stack, with its values
     SETGLOBAL g           (g set once only, in the whole code) the known
                           value becomes the initial value of g: the
                           instruction is dropped
     MAKEBLOCK (tag, n); SETGLOBAL g
                           a block of known fields (integers, closures,
                           constants) becomes the initial value of g.  It is
                           done only if every use of g is GETGLOBAL g; GETFIELD i
                           (a module): the block is never modified and the
                           garbage collector, that does not look into the
                           blocks outside the heap, needs not to see it.

   At the first instruction that the simulation can not follow, the run is
   replaced with the instructions that rebuild the stack and the accumulator
   (the values left in the stack are pushed again), to keep the state that the
   original code would have left.  A run is replaced only if the new code is
   not longer than the old one.  Globals that are modified by the program (set
   more than once) and values that depend on the stack below the run are
   never taken as known. *)

type sv =
  | KInt of int           (* the integer n *)
  | Glob of int           (* the value of global g (static, never modified) *)
  | Cl of int             (* closure without environment, code at index p *)
  | Unk                   (* not known *)

let nop = OByteLib.Normalised_instr.POP 0

let exn_no = 12           (* the first global of the program (caml_exn_no) *)

(* The code pointers that are the entry of a static closure: the labels of
   these instructions are needed by the data *)
let rec map_closures f = function
  | Globals.Closure p -> Globals.Closure (f p)
  | Globals.Blk (t, fields) -> Globals.Blk (t, Array.map (map_closures f) fields)
  | v -> v

(* The code pointers (indexes of normalised instructions) of the static
   closures *)
let closure_ptrs gdata =
  let l = ref [] in
  Array.iter (fun v -> ignore (map_closures (fun p -> l := p :: !l; p) v)) gdata;
  List.sort_uniq compare !l

(* [run ~enabled code data] is the new code (without the instructions that
   are dropped), and the array of the global values to store, with the static
   closures and blocks; the code pointers of the closures are indexes in the
   new code *)
let run ~enabled (code : t array) (data : Obj.t array) =
  let ndata = Array.length data in
  let plain () = Array.map (fun o -> Globals.Val (OByteLib.Value.of_obj o)) data in
  if not enabled then (code, plain ())
  else begin
    let n = Array.length code in
    (* uses of the globals *)
    let setters = Array.make ndata 0 in
    let field_only = Array.make ndata true in
    Array.iteri (fun i ins ->
        match ins with
        | SETGLOBAL g -> if g < ndata then setters.(g) <- setters.(g) + 1
        | GETGLOBAL g ->
          if g < ndata && not (i + 1 < n && (match code.(i + 1) with
              | GETFIELD _ -> true | _ -> false))
          then field_only.(g) <- false
        | _ -> ()) code;
    (* the targets of the jumps *)
    let target = Array.make (n + 1) false in
    Array.iter (fun ins -> List.iter (fun p -> target.(p) <- true)
                   (get_ptrs ins)) code;
    (* the new static values, and the new globals (closures to be loaded) *)
    let made : (int, Globals.gval) Hashtbl.t = Hashtbl.create 64 in
    let known : (int, sv) Hashtbl.t = Hashtbl.create 64 in
    let new_globals : (int, int) Hashtbl.t = Hashtbl.create 16 in
    let extra = ref ndata in
    let const_global g =
      g >= exn_no && g < ndata && setters.(g) = 0 &&
      (try ignore (OByteLib.Value.of_obj data.(g)); true with _ -> false) in
    let gsv g =
      match Hashtbl.find_opt known g with
      | Some v -> v
      | None -> if const_global g then Glob g else Unk in
    let gval_of_global g =
      match Hashtbl.find_opt made g with
      | Some v -> Some v
      | None -> if const_global g
        then Some (Globals.Val (OByteLib.Value.of_obj data.(g))) else None in
    (* is the accumulator dead at i (overwritten before being read)? *)
    let rec accu_dead j depth =
      j < n && depth < 8 &&
      match code.(j) with
      | ACC _ | ENVACC _ | CONSTINT _ | GETGLOBAL _ | ATOM _
      | OFFSETCLOSURE _ | CLOSURE (0, _) -> true
      | PUSH_RETADDR _ | POP _ -> accu_dead (j + 1) (depth + 1)
      | BRANCH p -> accu_dead p (depth + 1)
      | _ -> false in
    let out = Array.copy code in
    let a = ref 0 in
    while !a < n do
      (* simulation from !a *)
      let stack = ref [] and depth = ref 0 and accu = ref Unk in
      let fresh = ref true in
      let sets = ref [] in               (* (g, value), the latest first *)
      let local_known = ref [] in
      let i = ref !a and stop = ref false in
      let lookup g = match List.assoc_opt g !local_known with
        | Some v -> v | None -> gsv g in
      let to_gval = function
        | KInt k -> Some (Globals.Val (OByteLib.Value.Int k))
        | Cl p -> Some (Globals.Closure p)
        | Glob g ->
          (match List.assoc_opt g !sets with
           | Some v -> Some v
           | None -> gval_of_global g)
        | Unk -> None in
      let push_v v = stack := v :: !stack; incr depth in
      let rec take k l = if k = 0 then ([], l) else
          match l with [] -> assert false
                     | x :: r -> let (t, rest) = take (k - 1) r in (x :: t, rest) in
      while not !stop && !i < n do
        if !i > !a && target.(!i) then stop := true
        else match code.(!i) with
          | CONSTINT k when k >= -0x4000 && k <= 0x7FFF ->
            accu := KInt k; fresh := false; incr i
          | CLOSURE (0, p) -> accu := Cl p; fresh := false; incr i
          | GETGLOBAL g ->
            (match lookup g with
             | Unk -> stop := true
             | v -> accu := v; fresh := false; incr i)
          | PUSH ->
            if !fresh then stop := true
            else (push_v !accu; incr i)
          | ACC k when k < !depth ->
            accu := List.nth !stack k; fresh := false; incr i
          | POP k when k <= !depth ->
            let (_, rest) = take k !stack in
            stack := rest; depth := !depth - k; incr i
          | SETGLOBAL g
            when g >= exn_no && g < ndata && setters.(g) = 1 && not !fresh ->
            (match !accu with
             | KInt k ->
               sets := (g, Globals.Val (OByteLib.Value.Int k)) :: !sets;
               local_known := (g, KInt k) :: !local_known;
               accu := KInt 0; incr i
             | Cl p ->
               sets := (g, Globals.Closure p) :: !sets;
               local_known := (g, Cl p) :: !local_known;
               accu := KInt 0; incr i
             | _ -> stop := true)
          | MAKEBLOCK (tag, sz)
            when tag < 246 && sz >= 1 && sz - 1 <= !depth && not !fresh
              && !i + 1 < n && not target.(!i + 1) ->
            (match code.(!i + 1) with
             | SETGLOBAL g
               when g >= exn_no && g < ndata && setters.(g) = 1
                    && field_only.(g) ->
               let (top, _) = take (sz - 1) !stack in
               let fields = List.map to_gval (!accu :: top) in
               if List.exists (fun f -> f = None) fields then stop := true
               else begin
                 let fields = List.map (function Some f -> f | None -> assert false) fields in
                 let (_, rest) = take (sz - 1) !stack in
                 stack := rest; depth := !depth - (sz - 1);
                 let gv = Globals.Blk (tag, Array.of_list fields) in
                 sets := (g, gv) :: !sets;
                 local_known := (g, Glob g) :: !local_known;
                 accu := KInt 0; i := !i + 2
               end
             | _ -> stop := true)
          | _ -> stop := true
      done;
      let j = !i in
      if j = !a then incr a
      else begin
        let needed = not !fresh && not (accu_dead j 0) in
        let slots = List.rev !stack in
        let known_ok = List.for_all (fun v -> v <> Unk) slots
                       && (not needed || !accu <> Unk) in
        (* the instructions that rebuild the stack and the accumulator;
           [slot_of_closure] gives the global that holds a closure *)
        let rebuild slot_of_closure =
          let loader = function
            | KInt k -> CONSTINT k
            | Glob g -> GETGLOBAL g
            | Cl p -> GETGLOBAL (slot_of_closure p)
            | Unk -> assert false in
          let emitted = ref [] and cur = ref None in
          let set v =
            if !cur <> Some v then (emitted := loader v :: !emitted; cur := Some v) in
          List.iter (fun v -> set v; emitted := PUSH :: !emitted) slots;
          if needed then set !accu;
          List.rev !emitted in
        if not known_ok || List.length (rebuild (fun _ -> 0)) > j - !a
        then a := j
        else begin
          (* commit: the static values, the new globals, the code *)
          List.iter (fun (g, gv) -> Hashtbl.replace made g gv) (List.rev !sets);
          List.iter (fun (g, v) -> Hashtbl.replace known g v) (List.rev !local_known);
          let slot_of_closure p =
            match Hashtbl.find_opt new_globals p with
            | Some g -> g
            | None ->
              let g = !extra in
              incr extra; Hashtbl.add new_globals p g; g in
          let emitted = rebuild slot_of_closure in
          List.iteri (fun k ins -> out.(!a + k) <- ins) emitted;
          for k = List.length emitted to j - !a - 1 do out.(!a + k) <- nop done;
          a := j
        end
      end
    done;
    (* drop the nops, keeping the pointers of the data in step *)
    let map = Rmnop.compute_map out in
    let new_code = Rmnop.clean out in
    let remap = map_closures (fun p -> map.(p)) in
    let gdata = Array.make !extra (Globals.Val (OByteLib.Value.Int 0)) in
    for g = 0 to ndata - 1 do
      gdata.(g) <-
        (match Hashtbl.find_opt made g with
         | Some v -> remap v
         | None -> Globals.Val (OByteLib.Value.of_obj data.(g)))
    done;
    Hashtbl.iter (fun p g -> gdata.(g) <- remap (Globals.Closure p)) new_globals;
    (new_code, gdata)
  end
