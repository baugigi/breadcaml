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
(* Backend for the MOS 6502 (BreadCaml). Derived from the RISC-V one. *)

(* Description of the 6502 *)

open Misc
open Cmm
open Reg
open Arch
open Mach

let word_addressed = false

(* Registers are areas of the zero page; A, X, Y are scratch registers of the
   code generator and are not visible here.

   Class 0: 25 16-bit pairs (index -> zero-page address, see [zp_pair]).
   The first 12 are contiguous ascending in $2F-$46, so that (zp,X) with
   X = address gives access to an array of pointers.
   Class 1: floating point (BASIC format, 5 bytes), 4 registers in a
   dedicated memory area, not in the zero page.

   Register 0..3: arguments/results (first [num_arg_regs] arguments).
   All registers are caller-saved.

   Fixed (not allocatable): ACCU $FB-$FC, SP $FD-$FE, HEAP $2B-$2C,
   BLK $2D-$2E, TRAPSP $48-$49, ENV $4A-$4B. *)

let num_int_regs = Array.length Arch.zp_pair
let num_float_regs = 4
let num_arg_regs = 4

let int_reg_name =
  Array.map (fun a -> Printf.sprintf "r$%02X" a) Arch.zp_pair

let float_reg_name = Array.init num_float_regs (Printf.sprintf "f%d")

let num_register_classes = 2

let register_class r =
  match r.typ with
  | Val | Int | Addr -> 0
  | Float -> 1

let num_available_registers = [| num_int_regs; num_float_regs |]

let first_available_register = [| 0; 100 |]

let register_name r =
  if r < 100 then int_reg_name.(r) else float_reg_name.(r - 100)

let rotate_registers = false

(* Representation of hard registers by pseudo-registers *)

let hard_int_reg =
  Array.init num_int_regs (fun i -> Reg.at_location Int (Reg i))

let hard_float_reg =
  Array.init num_float_regs (fun i -> Reg.at_location Float (Reg (100 + i)))

let all_phys_regs = Array.append hard_int_reg hard_float_reg

let phys_reg n =
  if n < 100 then hard_int_reg.(n) else hard_float_reg.(n - 100)

let stack_slot slot ty = Reg.at_location ty (Stack slot)

(* Calling conventions: the first [num_arg_regs] integer arguments in
   registers, the others (and all floats) on the stack. *)

let calling_conventions make_stack arg =
  let loc = Array.make (Array.length arg) Reg.dummy in
  let int = ref 0 in
  let ofs = ref 0 in
  for i = 0 to Array.length arg - 1 do
    match arg.(i) with
    | Val | Int | Addr as ty ->
        if !int < num_arg_regs then begin
          loc.(i) <- phys_reg !int;
          incr int
        end else begin
          loc.(i) <- stack_slot (make_stack !ofs) ty;
          ofs := !ofs + size_stack_word
        end
    | Float ->
        loc.(i) <- stack_slot (make_stack !ofs) Float;
        ofs := !ofs + size_float_slot
  done;
  (loc, max 0 !ofs)

let not_supported _ = fatal_error "Proc.loc_results: cannot call"

let max_arguments_for_tailcalls = num_arg_regs

let loc_arguments arg = calling_conventions (fun o -> Outgoing o) arg

let loc_parameters arg =
  let (loc, _) = calling_conventions (fun o -> Incoming o) arg in loc

let loc_results res =
  let (loc, _) = calling_conventions not_supported res in loc

(* External calls (C-like routines of the runtime): all on the stack for now,
   result in register 0 (or float register 0). *)

let loc_external_arguments ty_args =
  (* the compiled code passes them to the runtime primitives (ACCU = first,
     the others on the stack): see Emit. The first [num_arg_regs] are in
     registers, the others in stack words. *)
  let arg = Cmm.machtype_of_exttype_list ty_args in
  let loc = Array.make (Array.length arg) [| Reg.dummy |] in
  let ofs = ref 0 and nf = ref 0 in
  Array.iteri (fun i ty ->
    if ty = Float && !nf < num_float_regs then begin
      loc.(i) <- [| phys_reg (100 + !nf) |]; incr nf
    end else if i < num_arg_regs && ty <> Float then loc.(i) <- [| phys_reg i |]
    else begin
      loc.(i) <- [| stack_slot (Outgoing !ofs) ty |];
      ofs := !ofs + (if ty = Float then size_float_slot else size_stack_word)
    end) arg;
  (loc, !ofs)

let loc_external_results res =
  let i = ref 0 in
  Array.map (fun ty ->
    if ty = Float then phys_reg 100
    else begin let r = phys_reg !i in incr i; r end) res

(* Exceptions are in register 0 *)

let loc_exn_bucket = phys_reg 0

let regs_are_volatile _ = false

(* Registers destroyed by operations: everything on calls *)

let destroyed_at_oper = function
  | Iop(Icall_ind | Icall_imm _ | Iextcall _) -> all_phys_regs
  (* allocation: caml_call_gc saves the registers itself; polling is a no-op *)
  | Iop(Ialloc _) | Iop(Ipoll _) -> [||]
  (* floating point operations call runtime primitives which may allocate (and
     so use the GC workspace $3E-$46, which overlaps the registers 7 to 11);
     the float registers are static cells, not touched *)
  | Iop(Ifloatofint | Iintoffloat | Iabsf | Inegf | Iaddf | Isubf | Imulf
       | Idivf) -> Array.init 5 (fun i -> phys_reg (7 + i))
  | _ -> [||]

let destroyed_at_raise = all_phys_regs

let destroyed_at_reloadretaddr = [| |]

(* Maximal register pressure *)

let safe_register_pressure = function
  | Iextcall _ -> 0
  | _ -> num_int_regs - 2

let max_register_pressure = function
  | Iextcall _ -> [| 0; 0 |]
  | _ -> [| num_int_regs; num_float_regs |]

(* Layout of the stack *)

let frame_required fd =
  fd.fun_contains_calls
  || fd.fun_num_stack_slots.(0) > 0
  || fd.fun_num_stack_slots.(1) > 0

let prologue_required fd = frame_required fd

(* No DWARF for the 6502 *)

let dwarf_register_numbers ~reg_class =
  match reg_class with
  | 0 -> Array.init num_int_regs (fun i -> i)
  | 1 -> Array.init num_float_regs (fun i -> 100 + i)
  | _ -> Misc.fatal_errorf "Bad register class %d" reg_class

let stack_ptr_dwarf_register_number = 0

(* Calling the assembler (ACME) *)

let assemble_file infile outfile =
  Ccomp.command
    (Config.asm ^ " -o " ^ Filename.quote outfile ^ " " ^ Filename.quote infile)

let init () = ()
(* ++*)
