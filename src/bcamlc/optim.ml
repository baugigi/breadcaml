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
(* The optimization flags of the BreadCaml compilers: one flag for each
   optimization, selected with the -O option.  A flag that is on defines the
   ACME symbol [symbol] (to 1) at the top of the assembly file written by
   Export; the compiler passes (Peephole) read the flag directly.

   -O time is the set of the speed optimizations (all but small-sort and the
   cmn-* ones); -O size is the set of the optimizations that never enlarge a
   program.  Only the flags that apply to the compiler stay on: with bcamlc
   (bytecode) -O time is fast-sort, -O size is small-sort and cmn-stk2blk.
   The options are processed in order, so that "-O time -O no-direct-call" is
   every optimization of the time set but the direct calls.  The default is
   -O time for bcamlnat and -O size for bcamlc. *)

type flag = {
  name : string;          (* argument of -O (with the "no-" prefix: off) *)
  symbol : string;        (* ACME symbol defined when the flag is on *)
  in_bytecode : bool;     (* is it meaningful for bcamlc? *)
  mutable on : bool;
}

let make name symbol in_bytecode = { name; symbol; in_bytecode; on = false }

(* Closures without environment, constants and blocks of constants of the code
   of the modules stored in the global data at compile time instead of being
   built at run time (Staticinit); a pass of the compiler, bytecode too *)
let static_init = make "static-init" "caml_O_STATICINIT" true
(* Speed-oriented routines in the runtime (they may be larger) *)
let fast_path   = make "fast-path"   "caml_O_FASTPATH"   false
(* Direct calls to functions known at compile time (peephole) *)
let direct_call = make "direct-call" "caml_O_DIRECTCALL" false
(* Fusion of constant operands and compares into instructions (peephole) *)
let fused_instr = make "fused-instr" "caml_O_FUSEDINSTR" false
(* Smallint.div and Smallint.rem by a literal in 1..255: inline code, without
   the division loop (peephole; macros in divide.asm) *)
let kdiv_smint  = make "kdiv-smint"  "caml_O_KDIVSMINT"  false
(* Peek and poke of C64.Hw at a literal address: a load or a store instead
   of the call (peephole) *)
let inline_hw   = make "inline-hw"   "caml_O_INLINEHW"   false
(* Smallint.to_int, of_int and to_signed done inline (peephole) *)
let inline_sm   = make "inline-sm"   "caml_O_INLINESM"   false
(* Peek and poke of C64.Hw at an address computed at run time (Mem, Vic, Sid,
   Cia1, Cia2): a load or a store instead of the call (peephole) *)
let inline_hwvar = make "inline-hwvar" "caml_O_INLINEHWVAR" false
(* C_CALL: a JSR straight to the primitive's routine, with the arguments popped
   in line, instead of the shared CCALL routine and the jumptable (peephole);
   the primitives that are only called this way have no jumptable entry *)
let ccall_direct = make "ccall-direct" "caml_O_CCALLDIRECT" false
(* The tail of a for loop (increment, compare with the limit, jump) in one
   instruction that works in place on the stack (peephole) *)
let fused_for   = make "fused-for"   "caml_O_FUSEDFOR"   false
(* A routine for each type of sort and kind of array (Array.sort_int...),
   always: it has priority over small_sort *)
let fast_sort   = make "fast-sort"   "caml_O_FASTSORT"   true
(* The same routines, but only if the program (all the sorts it uses
   together) is smaller than with the engine shared by the sorts *)
let small_sort  = make "small-sort"  "caml_O_SMALLSORT"  true

(* Common code: one copy in the runtime, in a subroutine, of the code that the
   instructions repeat to grow the stack with the overflow check.  Smaller, but
   slower *)
let cmn_growstk = make "cmn-growstk" "caml_O_CMNGROWSTK" false

(* cmn-stk2blk: the copy of words from the stack into a block, with the pop *)
let cmn_stk2blk = make "cmn-stk2blk" "caml_O_CMNSTK2BLK" true

(* cmn-frame: loops for the transfer of the return frame and of the trap frame
   between the registers and the stack (they are adjacent in the zero page);
   bytecode too: the frames are moved by the same code *)
let cmn_frame = make "cmn-frame" "caml_O_CMNFRAME" true

let all = [static_init; fast_path; direct_call; fused_instr; kdiv_smint; inline_hw; inline_hwvar; inline_sm; fused_for; ccall_direct;
           fast_sort; small_sort; cmn_growstk; cmn_stk2blk; cmn_frame]
(* small_sort is not in time: -O time -O no-fast-sort must give the shared
   engine *)
let time = [static_init; fast_path; direct_call; fused_instr; kdiv_smint; inline_hw; inline_hwvar; inline_sm; fused_for; ccall_direct;
            fast_sort]
let size = [static_init; fused_instr; small_sort; cmn_growstk; cmn_stk2blk; cmn_frame]

(* Set the flags of a profile; the ones that do not apply to bytecode stay off
   with bcamlc *)
let profile ~bytecode set =
  List.iter (fun f -> f.on <- List.memq f set && (f.in_bytecode || not bytecode))
    all

(* Process an argument of -O: [Some message] if it is invalid *)
let apply ~bytecode arg = match arg with
  | "time" -> profile ~bytecode time; None
  | "size" -> profile ~bytecode size; None
  | _ ->
    let by_name n = List.find_opt (fun f -> f.name = n) all in
    let prefix = "no-" in
    let pl = String.length prefix in
    if String.length arg > pl && String.sub arg 0 pl = prefix then
      match by_name (String.sub arg pl (String.length arg - pl)) with
      | Some f -> f.on <- false; None
      | None -> Some (Printf.sprintf "invalid argument to -O: '%s'." arg)
    else match by_name arg with
      | Some f when bytecode && not f.in_bytecode ->
        Some (Printf.sprintf "-O %s is not available for bcamlc." arg)
      | Some f -> f.on <- true; None
      | None -> Some (Printf.sprintf "invalid argument to -O: '%s'." arg)

(* Define the symbols of the flags that are on *)
let export ch =
  List.iter (fun f -> if f.on then Printf.fprintf ch "%s = 1\n" f.symbol) all
