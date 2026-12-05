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

(* Peephole optimizations of the bytecode, for native-code generation.
   Each pass looks for sequences of instructions that can be replaced by
   cheaper ones, and fills a [Opcodes.peephole_t] record that
   [Opcodes.export] applies while writing the assembly code. A sequence can be
   rewritten only if no instruction in it, except the first, is the target of
   a pointer (branch, closure, trap, ...). *)

open OByteLib.Instr
open Opcodes

(* OPTIMIZATION OF KNOWN FUNCTIONS (-O direct-call).  A global g is a known
   function when its only SETGLOBAL g immediately follows the CLOSURE (or the
   one-function CLOSUREREC) that builds it, or when it is a static closure
   (see Staticinit), that has no SETGLOBAL.  The following sequences, whose
   callee is known at compile time and whose arity is exactly the number of
   arguments, are replaced by specific opcodes 0xA0-0xA3 which jump straight to
   the closure's code, skipping the code pointer read and the callee's GRAB:
     PUSHOFFSETCLOSURE0; APPLYn      ->  PUSH; APPLYD n,t
     PUSHOFFSETCLOSURE0; APPTERMn s  ->  PUSH; APPTERMD n,s,t
     [PUSH]GETGLOBAL g;  APPLYn      ->  ...;  APPLYG n,t
     [PUSH]GETGLOBAL g;  APPTERMn s  ->  ...;  APPTERMG n,s,t
   where t is the callee's entry, past its GRAB.

   If the callee never reads its environment (no ENVACC nor OFFSETCLOSURE in
   its code: it has no free variables and does not call itself through its
   closure), ENV is not set, the closure is not even loaded into ACCU, and the
   call is that of a self-call (opcodes 0xA0 and 0xA1):
     GETGLOBAL g; APPLYn          ->  APPLYD n,t
     PUSHGETGLOBAL g; APPLYn      ->  PUSH; APPLYD n,t
     (likewise with APPTERMn and APPTERMD)
 *)

type dc_t = APPLYD | APPTERMD | APPLYG | APPTERMG

let opc_of_dc = function
  | APPLYD   -> 0xA0
  | APPTERMD -> 0xA1
  | APPLYG   -> 0xA2
  | APPTERMG -> 0xA3

(* Return (repl. table, targets) to optimize code, given test is_pointed *)
let find_direct_calls ?(statics = []) code is_pointed =
  let n = Array.length code in
  (* is_entry.(p) is true iif p is an entry of a function *)
  let is_entry = Array.make n false in
  let mark p = if 0 <= p && p < n then is_entry.(p) <- true in
  Array.iter (function
      | CLOSURE (_, p) -> mark p
      | CLOSUREREC (_, _, o, t) -> mark o; Array.iter mark t
      | _ -> ()) code;
  List.iter (fun (_, e) -> mark e) statics;

  (* encl.(i) is the entry of the function that encloses instruction i *)
  let encl = Array.make n (-1) in
  let j = ref (-1) in
  Array.iteri (fun i _ -> (if is_entry.(i) then j := i); encl.(i) <- !j) code;

  (* The key in setcount is a global g; the value is the no. of SETGLOBAL g *)
  let setcount = Hashtbl.create 64 in
  Array.iter (function
      | SETGLOBAL g -> let c = try Hashtbl.find setcount g with Not_found -> 0
                       in Hashtbl.replace setcount g (c + 1)
      | _ -> ()) code;

  (* The key in known is a known function; the value is its entry *)
  let known = Hashtbl.create 64 in
  let add_known g e =
    if Hashtbl.find_opt setcount g = Some 1 then Hashtbl.replace known g e in
  for i = 0 to n - 3 do
    match code.(i), code.(i + 1), code.(i + 2) with
    | CLOSURE (_, e), SETGLOBAL g, _
      when not (is_pointed (i + 1)) -> add_known g e
    | CLOSUREREC (1, _, e, [||]), ACC0, SETGLOBAL g
      when not (is_pointed (i + 1) || is_pointed (i + 2)) -> add_known g e
    | _ -> ()
  done;
  (* the static closures (Staticinit): there is no CLOSURE nor SETGLOBAL *)
  List.iter (fun (g, e) -> Hashtbl.replace known g e) statics;

  (* Function calls: arity, tail *)
  let call_of = function
    | APPLY1 -> Some (1, None)
    | APPLY2 -> Some (2, None)
    | APPLY3 -> Some (3, None)
    | APPTERM1 s -> Some (1, Some s)
    | APPTERM2 s -> Some (2, Some s)
    | APPTERM3 s -> Some (3, Some s)
    | _ -> None in

  (* Target address for callee i when called with arity args: i+1 if i is a GRAB
     matching arity; i if not GRAB and arity=1; else none. *)
  let get_target i arity =
    if i < 0 || i >= n then None else
      match code.(i) with
      | GRAB m -> if arity = m + 1 && i + 1 < n then Some (i + 1) else None
      | _ -> if arity = 1 then Some i else None in

  (* Does the code of the function from address t (past its GRAB) to the next
     entry never read ENV? *)
  let reads_env = function
    | ENVACC1 | ENVACC2 | ENVACC3 | ENVACC4 | ENVACC _
    | PUSHENVACC1 | PUSHENVACC2 | PUSHENVACC3 | PUSHENVACC4 | PUSHENVACC _
    | OFFSETCLOSUREM2 | OFFSETCLOSURE0 | OFFSETCLOSURE2 | OFFSETCLOSURE _
    | PUSHOFFSETCLOSUREM2 | PUSHOFFSETCLOSURE0 | PUSHOFFSETCLOSURE2
    | PUSHOFFSETCLOSURE _ | RESTART -> true
    | _ -> false in
  let env_free t =
    let rec go i = i >= n || (i > t && is_entry.(i)) || (not (reads_env code.(i)) && go (i + 1)) in
    go t in

  (* Build the replacement table and the list of targets *)
  let (repl, targets) = Hashtbl.create 64, ref [] in
  let removed = Hashtbl.create 16 in
  for i = 0 to n - 2 do
    match call_of code.(i + 1) with
    | Some (arity, tail) when not (is_pointed (i + 1)) ->
       let optimize ~caller ~target ~self =
         let (instr, args) = match self, tail with
           | true,  None   -> APPLYD,   [Num arity; Ptr target]
           | true,  Some s -> APPTERMD, [Num arity; Num s; Ptr target]
           | false, None   -> APPLYG,   [Num arity; Ptr target]
           | false, Some s -> APPTERMG, [Num arity; Num s; Ptr target] in
         targets := target :: !targets;
         if self then Hashtbl.replace repl caller (opc_of PUSH, []);
         Hashtbl.replace repl (caller + 1) (opc_of_dc instr, args) in
       (match code.(i) with
        | PUSHOFFSETCLOSURE0 when encl.(i) >= 0 ->
           (match get_target encl.(i) arity with
            | Some target -> optimize ~caller:i ~target ~self:true
            | None -> ())
        | GETGLOBAL g | PUSHGETGLOBAL g ->
           (match get_target (Hashtbl.find known g) arity with
            | Some target when env_free target ->
              (* the closure is not needed: a call as to the function itself *)
              (match code.(i) with
               | GETGLOBAL _ when not (is_pointed i) -> Hashtbl.replace removed i ()
               | PUSHGETGLOBAL _ -> Hashtbl.replace repl i (opc_of PUSH, [])
               | _ -> ());
              targets := target :: !targets;
              let (instr, args) = match tail with
                | None   -> APPLYD,   [Num arity; Ptr target]
                | Some s -> APPTERMD, [Num arity; Num s; Ptr target] in
              Hashtbl.replace repl (i + 1) (opc_of_dc instr, args)
            | Some target -> optimize ~caller:i ~target ~self:false
            | None | exception Not_found -> ())
        | _ -> ())
    | _ -> ()
  done;
  (repl, removed, !targets)

(* ___________________________ Fusions ______________________________________ *)
(* FUSION OF OPERANDS AND OF COMPARES (-O fused-instr).  A constant
   operand is pushed by PUSHCONST n, which also loads n into ACCU; the following
   operation then computes n op x, where x is the former ACCU, now on top of the
   stack.  The sequences
     PUSHCONST n; ADDINT              ->  OFFSETINT n
     PUSHCONST n; SUBINT              ->  NEGINT; OFFSETINT n
     PUSHCONST n; ANDINT|ORINT|XORINT ->  ANDI|ORI|XORI n            (0xA6-0xA8)
     PUSHCONST n; EQ|NEQ              ->  EQI|NEQI n                 (0xA4, 0xA5)
   and, when ocamlc pushes the right operand first and ACC k reads below the
   constant (the stack holds the constant and the former ACCU):
     [PUSH]CONST n; PUSHACC k; ADDINT|SUBINT|ANDINT|ORINT|XORINT
                                      ->  [PUSH;] ACC (k-1); OFFSETINT n|-n
                                          or ANDI|ORI|XORI n
   need no stack. n must fit the argument of the new instruction:
   -0x4000 <= n <= 0x3FFF.

   A compare followed by BRANCHIF or BRANCHIFNOT is fused into one instruction
   that jumps if the (possibly negated) relation holds:
     cmp; BRANCHIF|BRANCHIFNOT p      ->  BREQ|BRNE|BRLT|BRGE|BRGT|BRLE p m
                                                                    (0xB0-0xB5)
     PUSHCONST n; cmp; BRANCHIF|BRANCHIFNOT p
                                      ->  BCEQ|BCNE|BCLT|BCLE|BCGT|BCGE n p m
                                                                    (0xC0-0xC5)
   The original sequence leaves a boolean in ACCU, and ocamlc relies on it when
   the code that follows reads ACCU (as in "if c then 1 else 0", or in the
   second test of "&&").  The mode m tells the fused instruction on which path
   to load that boolean: 0 none (ACCU is dead on both paths), 1 or 2 if the
   jump is taken (true or false), 3 or 4 if it is not (true or false). If ACCU
   is live on both paths the sequence is left alone. *)

(* The constant pushed by a PUSHCONST instruction *)
let pushed_const = function
  | PUSHCONST0 -> Some 0 | PUSHCONST1 -> Some 1 | PUSHCONST2 -> Some 2
  | PUSHCONST3 -> Some 3 | PUSHCONSTINT n -> Some n | _ -> None

(* The constant loaded by a CONST instruction *)
let loaded_const = function
  | CONST0 -> Some 0 | CONST1 -> Some 1 | CONST2 -> Some 2 | CONST3 -> Some 3
  | CONSTINT n -> Some n | _ -> None

(* The offset k >= 1 of a PUSHACC k instruction *)
let pushacc_offset = function
  | PUSHACC1 -> Some 1 | PUSHACC2 -> Some 2 | PUSHACC3 -> Some 3
  | PUSHACC4 -> Some 4 | PUSHACC5 -> Some 5 | PUSHACC6 -> Some 6
  | PUSHACC7 -> Some 7 | PUSHACC k when k >= 1 -> Some k | _ -> None

let imm_ok n = -0x4000 <= n && n <= 0x3FFF

(* Opcodes of the synthetic instructions *)
let opc_eqi = 0xA4 and opc_neqi = 0xA5
let opc_andi = 0xA6 and opc_ori = 0xA7 and opc_xori = 0xA8

type rel = Eq | Ne | Lt | Le | Gt | Ge

let rel_of_cmp = function
  | EQ -> Some Eq | NEQ -> Some Ne | LTINT -> Some Lt | LEINT -> Some Le
  | GTINT -> Some Gt | GEINT -> Some Ge | _ -> None

let negate = function
  | Eq -> Ne | Ne -> Eq | Lt -> Ge | Ge -> Lt | Gt -> Le | Le -> Gt

(* BREQ, BRNE, BRLT, BRGE, BRGT, BRLE: ACCU rel *SP *)
let opc_br = function
  | Eq -> 0xB0 | Ne -> 0xB1 | Lt -> 0xB2 | Ge -> 0xB3 | Gt -> 0xB4 | Le -> 0xB5

(* BCEQ, BCNE, BCLT, BCLE, BCGT, BCGE: n rel ACCU *)
let opc_bc = function
  | Eq -> 0xC0 | Ne -> 0xC1 | Lt -> 0xC2 | Le -> 0xC3 | Gt -> 0xC4 | Ge -> 0xC5

(* [dead code j]: the instruction at j loads ACCU without reading it, possibly
   after instructions that neither read nor write it, or after unconditional
   branches. *)
let rec dead code j depth =
  j < Array.length code && depth < 8 &&
  match code.(j) with
  | CONST0 | CONST1 | CONST2 | CONST3 | CONSTINT _
  | ACC0 | ACC1 | ACC2 | ACC3 | ACC4 | ACC5 | ACC6 | ACC7 | ACC _
  | ENVACC1 | ENVACC2 | ENVACC3 | ENVACC4 | ENVACC _
  | GETGLOBAL _ | GETGLOBALFIELD (_, _) | ATOM0 | ATOM _
  | OFFSETCLOSUREM2 | OFFSETCLOSURE0 | OFFSETCLOSURE2 | OFFSETCLOSURE _ -> true
  | PUSH_RETADDR _ | POP _ -> dead code (j + 1) (depth + 1)
  | BRANCH p -> dead code p (depth + 1)
  | _ -> false

(* The mode of a fused compare-and-branch, given the jump target, the
   instruction that follows the branch, and the kind of branch; None if ACCU
   is live on both paths *)
let accu_mode code ~target ~next ~branchif =
  match dead code target 0, dead code next 0 with
  | true, true -> Some 0
  | false, true -> Some (if branchif then 1 else 2)
  | true, false -> Some (if branchif then 4 else 3)
  | false, false -> None

let find_fusions code is_pointed repl removed =
  let n = Array.length code in
  let setraw a opc args = Hashtbl.replace repl a (opc, args) in
  let set a instr args = setraw a (opc_of instr) args in
  let del a = Hashtbl.replace removed a () in
  (* [free a]: instruction a exists and can be absorbed by the previous one *)
  let free a = a < n && not (is_pointed a) in
  (* The instruction that ANDINT, ORINT, XORINT, ADDINT, SUBINT become when the
     constant is c: (opcode, argument) *)
  let alu_imm op c = match op with
    | ADDINT -> Some (opc_of (OFFSETINT 0), c)
    | SUBINT -> Some (opc_of (OFFSETINT 0), -c)
    | ANDINT -> Some (opc_andi, c)
    | ORINT  -> Some (opc_ori, c)
    | XORINT -> Some (opc_xori, c)
    | _ -> None in
  (* Form B: [PUSH]CONST c; PUSHACC k; ADDINT|SUBINT|ANDINT|ORINT|XORINT *)
  let form_b i =
    let const, live = match pushed_const code.(i), loaded_const code.(i) with
      | Some c, _ -> Some c, true
      | None, c -> c, false in
    match const, free (i + 1), free (i + 2) with
    | Some c, true, true ->
      (match pushacc_offset code.(i + 1), alu_imm code.(i + 2) c with
       | Some k, Some (opc, arg) when imm_ok c && imm_ok arg ->
         if live then begin
           set i PUSH [];
           set (i + 1) (ACC 0) [Num (k - 1)];
           setraw (i + 2) opc [Num arg]
         end else begin
           set i (ACC 0) [Num (k - 1)];
           setraw (i + 1) opc [Num arg];
           del (i + 2)
         end;
         3
       | _ -> 0)
    | _ -> 0 in
  (* Form A: PUSHCONST c; op *)
  let form_a i =
    match pushed_const code.(i) with
    | Some c when imm_ok c && free (i + 1) ->
      let op = code.(i + 1) in
      (match op, alu_imm op c with
       | SUBINT, _ -> set i NEGINT []; set (i + 1) (OFFSETINT 0) [Num c]; 2
       | _, Some (opc, arg) -> setraw i opc [Num arg]; del (i + 1); 2
       | _ ->
         (match rel_of_cmp op with
          | None -> 0
          | Some rel ->
            let fused =
              if free (i + 2) then
                (match code.(i + 2) with
                 | (BRANCHIF p | BRANCHIFNOT p) as br ->
                   let branchif = (br = BRANCHIF p) in
                   (match accu_mode code ~target:p ~next:(i + 3) ~branchif with
                    | Some m ->
                      let rel = if branchif then rel else negate rel in
                      setraw i (opc_bc rel) [Num c; Ptr p; Num m];
                      del (i + 1); del (i + 2); true
                    | None -> false)
                 | _ -> false)
              else false in
            if fused then 3
            else match rel with
              | Eq -> setraw i opc_eqi [Num c]; del (i + 1); 2
              | Ne -> setraw i opc_neqi [Num c]; del (i + 1); 2
              | _ -> 0))
    | _ -> 0 in
  (* Form C: cmp; BRANCHIF|BRANCHIFNOT p *)
  let form_c i =
    match rel_of_cmp code.(i) with
    | Some rel when free (i + 1) ->
      (match code.(i + 1) with
       | (BRANCHIF p | BRANCHIFNOT p) as br ->
         let branchif = (br = BRANCHIF p) in
         (match accu_mode code ~target:p ~next:(i + 2) ~branchif with
          | Some m ->
            let rel = if branchif then rel else negate rel in
            setraw i (opc_br rel) [Ptr p; Num m];
            del (i + 1); 2
          | None -> 0)
       | _ -> 0)
    | _ -> 0 in
  let i = ref 0 in
  while !i < n do
    let used = match form_b !i with
      | 0 -> (match form_a !i with 0 -> form_c !i | u -> u)
      | u -> u in
    i := !i + max 1 used
  done

(* SMALLINT PRIMITIVES (-O fused-instr).  The calls of the primitives of the
   Smallint module that can be done with the instructions on the Caml values
   (a smallint n, 0 <= n <= 255, is the word [$01][n], that is the integer
   128n mod 2^16 seen as a 16-bit signed number) are replaced by them:
     and, or, xor     ->  ANDINT, ORINT, XORINT
     not              ->  XORI -128 (the word [$01][$FF])
     add, sub, neg    ->  SMADD, SMSUB, SMNEG (0xD0-0xD2): the work is done
     succ, pred           on the hi byte only, modulo 256
     msb                  SMSUCC, SMPRED, SMMSB (0xD3-0xD5)
     of_int k         ->  the constant 128k (k literal: see [of_int_sites])
   The primitives whose every call is replaced are not linked. *)
let opc_smadd = 0xD0 and opc_smsub = 0xD1 and opc_smneg = 0xD2
and opc_smsucc = 0xD3 and opc_smpred = 0xD4 and opc_smmsb = 0xD5

(* (opcode, arguments) that replaces C_CALLn p, if any *)
let smallint_repl prim instr =
  let by_name p =
    match prim.(p) with
    | "caml_nonstd_smallint_and" -> Some (opc_of ANDINT, [])
    | "caml_nonstd_smallint_or"  -> Some (opc_of ORINT, [])
    | "caml_nonstd_smallint_xor" -> Some (opc_of XORINT, [])
    | "caml_nonstd_smallint_not" -> Some (opc_xori, [Num (-128)])
    | "caml_nonstd_smallint_add" -> Some (opc_smadd, [])
    | "caml_nonstd_smallint_sub" -> Some (opc_smsub, [])
    | "caml_nonstd_smallint_neg" -> Some (opc_smneg, [])
    | "caml_nonstd_smallint_succ" -> Some (opc_smsucc, [])
    | "caml_nonstd_smallint_pred" -> Some (opc_smpred, [])
    | "caml_nonstd_smallint_msb" -> Some (opc_smmsb, [])
    | _ -> None in
  match instr with
  | C_CALL1 p | C_CALL2 p -> by_name p
  | _ -> None

(* INLINE ACCESS TO THE HARDWARE (-O inline-hw).  The calls of the primitives
   of C64.Hw (c64lib) that read or write one byte at an address known at
   compile time (a literal) are replaced by a load or a store:
     peek, peek8 a                 ->  HWPEEK a m | HWPEEK8 a m  (0xD8, 0xD9)
     poke, poke8 a v               ->  HWPOKE a | HWPOKE8 a      (0xDA, 0xDB)
                                       (the value is in ACCU)
     poke, poke8 a (literal v)     ->  HWPOKEK a v               (0xDC)
   a is the address that the primitive computes (the literal of the short
   form for Mem; base + offset for Vic, Sid, Cia1, Cia2; $D800 + offset for
   Color) and m masks the byte read ($0F for Color).  Mem.poke checks the
   address at run time: it is replaced only for the I/O area $D000-$DFFF
   (use Mem.unsafe_poke for the other addresses).  peek_ram, peek_at and
   poke_at are not replaced.  The primitives whose every call is replaced
   are not linked. *)
let opc_hwpeek = 0xD8 and opc_hwpeek8 = 0xD9 and opc_hwpoke = 0xDA
and opc_hwpoke8 = 0xDB and opc_hwpokek = 0xDC

type hw = { poke : bool; sm : bool; addr : int -> int option; mask : int }

let hw_short a = if -0x4000 <= a && a <= 0x3FFF then Some (a land 0xFFFF) else None
let hw_io a = match hw_short a with
  | Some x when 0xD000 <= x && x <= 0xDFFF -> Some x | _ -> None
let hw_reg base a = Some (base + (a land 127))
let hw_color a = if 0 <= a && a <= 1023 then Some (0xD800 + a) else None

let hw_prim name =
  let mk poke sm addr mask = Some { poke; sm; addr; mask } in
  let chip c base =
    let p = "caml_nonstd_hw_" ^ c in
    if name = p ^ "_peek" then mk false false (hw_reg base) 255
    else if name = p ^ "_peek8" then mk false true (hw_reg base) 255
    else if name = p ^ "_poke" then mk true false (hw_reg base) 255
    else if name = p ^ "_poke8" then mk true true (hw_reg base) 255
    else None in
  match name with
  | "caml_nonstd_hw_peek" -> mk false false hw_short 255
  | "caml_nonstd_hw_peek8" -> mk false true hw_short 255
  | "caml_nonstd_hw_unsafe_poke" -> mk true false hw_short 255
  | "caml_nonstd_hw_unsafe_poke8" -> mk true true hw_short 255
  | "caml_nonstd_hw_poke" -> mk true false hw_io 255
  | "caml_nonstd_hw_poke8" -> mk true true hw_io 255
  | "caml_nonstd_hw_color_peek" -> mk false false hw_color 15
  | "caml_nonstd_hw_color_peek8" -> mk false true hw_color 15
  | "caml_nonstd_hw_color_poke" -> mk true false hw_color 255
  | "caml_nonstd_hw_color_poke8" -> mk true true hw_color 255
  | _ ->
    let rec first = function
      | [] -> None
      | (c, b) :: r -> (match chip c b with Some h -> Some h | None -> first r) in
    first ["vic", 0xD000; "sid", 0xD400; "cia1", 0xDC00; "cia2", 0xDD00]

(* The sites: (address i, pushed, length, (opcode, arguments), the primitives
   replaced).  If [pushed], the first instruction of the sequence pushes a
   literal (PUSHCONST): the push, that belongs to a previous computation, is
   kept (as PUSH) and the new instruction takes the place of the next one. *)
let hw_sites prim code is_pointed =
  let n = Array.length code in
  let sites = ref [] in
  let covered = Array.make (n + 4) false in
  let ok i len =
    i + len <= n
    && (let r = ref true in
        for a = i to i + len - 1 do
          if covered.(a) || (a > i && is_pointed a) then r := false
        done; !r) in
  let add i pushed len ins qs =
    for a = i to i + len - 1 do covered.(a) <- true done;
    sites := (i, pushed, len, ins, qs) :: !sites in
  let lit i =
    match loaded_const code.(i) with
    | Some k -> Some (k, false)
    | None ->
      (match pushed_const code.(i) with Some k -> Some (k, true) | None -> None) in
  let prim_at j =
    match code.(j) with
    | C_CALL1 p | C_CALL2 p -> Some (p, hw_prim prim.(p))
    | _ -> None in
  for i = 0 to n - 2 do
    if not covered.(i) then begin
      (* poke a v, v a literal (smallint: of_int k) *)
      let try_poke_k () =
        match lit i with
        | None -> ()
        | Some (v, pv) ->
          let sm_len =
            match code.(i + 1) with
            | C_CALL1 q when prim.(q) = "caml_nonstd_smallint_of_int" -> 1
            | _ -> 0 in
          let j = i + 1 + sm_len in
          if j + 1 < n then
            match pushed_const code.(j), prim_at (j + 1) with
            | Some a, Some (p, Some h) when h.poke && h.sm = (sm_len = 1) ->
              (match code.(j + 1), h.addr a with
               | C_CALL2 _, Some ad ->
                 let len = j + 2 - i in
                 if ok i len then begin
                   let qs = (if sm_len = 1 then
                               (match code.(i + 1) with C_CALL1 q -> [q] | _ -> []) else []) in
                   add i pv len (opc_hwpokek, [Num ad; Num (v land 255)]) (p :: qs)
                 end
               | _ -> ())
            | _ -> () in
      try_poke_k ();
      if not covered.(i) then begin
        (* poke a, the value being in ACCU: PUSHCONST a; C_CALL2 poke *)
        (match pushed_const code.(i), prim_at (i + 1) with
         | Some a, Some (p, Some h) when h.poke ->
           (match code.(i + 1), h.addr a with
            | C_CALL2 _, Some ad when ok i 2 ->
              add i false 2
                ((if h.sm then opc_hwpoke8 else opc_hwpoke), [Num ad]) [p]
            | _ -> ())
         | _ -> ());
        (* peek a: CONST a; C_CALL1 peek *)
        if not covered.(i) then
          (match lit i, prim_at (i + 1) with
           | Some (a, pa), Some (p, Some h) when not h.poke ->
             (match code.(i + 1), h.addr a with
              | C_CALL1 _, Some ad when ok i 2 ->
                add i pa 2
                  ((if h.sm then opc_hwpeek8 else opc_hwpeek), [Num ad; Num h.mask])
                  [p]
              | _ -> ())
           | _ -> ())
      end
    end
  done;
  List.rev !sites

(* SMALLINT DIVISION BY A LITERAL (-O kdiv-smint).  The sequence that the
   compiler emits for Smallint.div x (Smallint.of_int k) and Smallint.rem ...,
   with k a literal in 1..255 and x loaded by a single instruction L that does
   not push (acc, envacc, getglobal):
     CONST k; C_CALL1 of_int; PUSH; L; C_CALL2 div|rem
     CONST k; C_CALL1 of_int; PUSHL; C_CALL2 div|rem     (PUSHL = PUSH; L)
   becomes
     L; SMDIVK k | SMREMK k          (opcodes 0xD6, 0xD7)
   (the offset of an ACC drops by 1, as the PUSH is gone). *)
let opc_smdivk = 0xD6 and opc_smremk = 0xD7

(* The instruction that replaces the load L once the PUSH is gone, as
   (instruction, argument) *)
let kdiv_acc k = if k >= 1 then Some (ACC 0, k - 1) else None
let kdiv_load = function
  | ACC1 -> kdiv_acc 1 | ACC2 -> kdiv_acc 2 | ACC3 -> kdiv_acc 3
  | ACC4 -> kdiv_acc 4 | ACC5 -> kdiv_acc 5 | ACC6 -> kdiv_acc 6
  | ACC7 -> kdiv_acc 7 | ACC k -> kdiv_acc k
  | ENVACC1 -> Some (ENVACC 0, 1) | ENVACC2 -> Some (ENVACC 0, 2)
  | ENVACC3 -> Some (ENVACC 0, 3) | ENVACC4 -> Some (ENVACC 0, 4)
  | ENVACC n -> Some (ENVACC 0, n)
  | GETGLOBAL n -> Some (GETGLOBAL 0, n)
  | _ -> None

(* The same, for PUSHL *)
let kdiv_pushload = function
  | PUSHACC1 -> kdiv_acc 1 | PUSHACC2 -> kdiv_acc 2 | PUSHACC3 -> kdiv_acc 3
  | PUSHACC4 -> kdiv_acc 4 | PUSHACC5 -> kdiv_acc 5 | PUSHACC6 -> kdiv_acc 6
  | PUSHACC7 -> kdiv_acc 7 | PUSHACC k -> kdiv_acc k
  | PUSHENVACC1 -> Some (ENVACC 0, 1) | PUSHENVACC2 -> Some (ENVACC 0, 2)
  | PUSHENVACC3 -> Some (ENVACC 0, 3) | PUSHENVACC4 -> Some (ENVACC 0, 4)
  | PUSHENVACC n -> Some (ENVACC 0, n)
  | PUSHGETGLOBAL n -> Some (GETGLOBAL 0, n)
  | _ -> None

(* The set of the addresses that are the target of a pointer *)
let pointed_set code =
  let module S = Set.Make(Int) in
  let s = Array.fold_left
      (fun s i -> List.fold_left (Fun.flip S.add) s (get_ptrs i))
      (S.add 0 S.empty) code in
  fun a -> S.mem a s

(* The sites: (address i, k, rem, (load instruction, argument), length,
   pushed). If [pushed], the literal is pushed by a PUSHCONST, that is the
   sequence has a PUSH in front of it, to be kept *)
let kdiv_sites prim code is_pointed =
  let n = Array.length code in
  let name p = prim.(p) in
  let sites = ref [] in
  let add pushed i len k q l =
    let ok = ref true in
    for a = i + 1 to i + len - 1 do if is_pointed a then ok := false done;
    if !ok then
      match name q with
      | "caml_nonstd_smallint_div" ->
        sites := (i, k, false, l, len, pushed) :: !sites
      | "caml_nonstd_smallint_rem" ->
        sites := (i, k, true, l, len, pushed) :: !sites
      | _ -> () in
  let lit i =    (* (k, pushed) if code.(i) loads or pushes a literal *)
    match loaded_const code.(i) with
    | Some k -> Some (k, false)
    | None ->
      (match pushed_const code.(i) with Some k -> Some (k, true) | None -> None) in
  for i = 0 to n - 4 do
    match lit i, code.(i + 1) with
    | Some (k, pushed), C_CALL1 p
      when 1 <= k && k <= 255 && name p = "caml_nonstd_smallint_of_int" ->
      (match kdiv_pushload code.(i + 2), code.(i + 3) with
       | Some l, C_CALL2 q -> add pushed i 4 k q l
       | _ ->
         if i + 4 < n && code.(i + 2) = PUSH then
           match kdiv_load code.(i + 3), code.(i + 4) with
           | Some l, C_CALL2 q -> add pushed i 5 k q l
           | _ -> ())
    | _ -> ()
  done;
  List.rev !sites

(* Smallint.of_int of a literal: CONST k; C_CALL1 of_int  ->  the constant
   whose 16-bit word is [$01][k mod 256], that is the integer 128 * k8,
   k8 in -128..127 being k mod 256 as a signed number *)
let of_int_value k = 128 * (((k land 255) lxor 128) - 128)

let of_int_sites prim code is_pointed =
  let n = Array.length code in
  let sites = ref [] in
  for i = 0 to n - 2 do
    match code.(i + 1) with
    | C_CALL1 p
      when prim.(p) = "caml_nonstd_smallint_of_int" && not (is_pointed (i + 1)) ->
      (match loaded_const code.(i), pushed_const code.(i) with
       | Some k, _ -> sites := (i, of_int_value k, false) :: !sites
       | None, Some k -> sites := (i, of_int_value k, true) :: !sites
       | None, None -> ())
    | _ -> ()
  done;
  List.rev !sites

(* INLINE SMALLINT CONVERSIONS (-O inline-sm) AND HARDWARE ACCESS AT AN
   ADDRESS COMPUTED AT RUN TIME (-O inline-hwvar).  What the sites above do not
   replace, call by call (the arguments are where the call finds them: ACCU,
   and for the pokes SP[0], that the instruction pops):
     Smallint.to_int, of_int, to_signed    ->  SMTOINT, SMOFINT, SMTOSIGNED
                                               (0xDD-0xDF)
     Mem.peek, peek8                       ->  HWVPEEK, HWVPEEK8     (0xE2, 0xE3)
     Mem.unsafe_poke, unsafe_poke8         ->  HWVUPOKE, HWVUPOKE8   (0xE4, 0xE5)
     Vic, Sid, Cia1, Cia2  peek, peek8     ->  HWRPEEK b, HWRPEEK8 b (0xE6, 0xE7)
                           poke, poke8         HWRPOKE b, HWRPOKE8 b (0xE8, 0xE9)
   b is the address of the first register of the chip.  Mem.poke, Mem.poke8
   (they check the address), peek_ram, peek_at, poke_at and Color are not
   replaced. *)
let opc_smtoint = 0xDD and opc_smofint = 0xDE and opc_smtosigned = 0xDF
let opc_hwvpeek = 0xE2 and opc_hwvpeek8 = 0xE3
and opc_hwvupoke = 0xE4 and opc_hwvupoke8 = 0xE5
and opc_hwrpeek = 0xE6 and opc_hwrpeek8 = 0xE7
and opc_hwrpoke = 0xE8 and opc_hwrpoke8 = 0xE9

let var_repl prim instr =
  let chip name =
    let try_chip c b =
      let p = "caml_nonstd_hw_" ^ c in
      if name = p ^ "_peek" then Some (opc_hwrpeek, [Num b])
      else if name = p ^ "_peek8" then Some (opc_hwrpeek8, [Num b])
      else if name = p ^ "_poke" then Some (opc_hwrpoke, [Num b])
      else if name = p ^ "_poke8" then Some (opc_hwrpoke8, [Num b])
      else None in
    let rec first = function
      | [] -> None
      | (c, b) :: r ->
        (match try_chip c b with Some x -> Some x | None -> first r) in
    first ["vic", 0xD000; "sid", 0xD400; "cia1", 0xDC00; "cia2", 0xDD00] in
  match instr with
  | C_CALL1 p | C_CALL2 p ->
    let name = prim.(p) in
    (match name with
     | "caml_nonstd_smallint_to_int" when Optim.inline_sm.on ->
       Some (opc_smtoint, [])
     | "caml_nonstd_smallint_of_int" when Optim.inline_sm.on ->
       Some (opc_smofint, [])
     | "caml_nonstd_smallint_to_signed" when Optim.inline_sm.on ->
       Some (opc_smtosigned, [])
     | _ when not Optim.inline_hwvar.on -> None
     | "caml_nonstd_hw_peek" -> Some (opc_hwvpeek, [])
     | "caml_nonstd_hw_peek8" -> Some (opc_hwvpeek8, [])
     | "caml_nonstd_hw_unsafe_poke" -> Some (opc_hwvupoke, [])
     | "caml_nonstd_hw_unsafe_poke8" -> Some (opc_hwvupoke8, [])
     | _ -> chip name)
  | _ -> None

(* The calls (index, primitive, instruction) replaced by [var_repl]: the ones
   not already inside a site of the passes above *)
let var_sites prim code is_pointed =
  let n = Array.length code in
  let covered = Array.make n false in
  let cover i len = for a = i to min (n - 1) (i + len - 1) do covered.(a) <- true done in
  if Optim.inline_hw.on then
    List.iter (fun (i, _, len, _, _) -> cover i len) (hw_sites prim code is_pointed);
  if Optim.kdiv_smint.on then
    List.iter (fun (i, _, _, _, len, _) -> cover i len) (kdiv_sites prim code is_pointed);
  if Optim.fused_instr.on then
    List.iter (fun (i, _, _) -> cover i 2) (of_int_sites prim code is_pointed);
  let r = ref [] in
  Array.iteri (fun i ins ->
      if not covered.(i) then
        match var_repl prim ins, ins with
        | Some x, (C_CALL1 p | C_CALL2 p) -> r := (i, p, x) :: !r
        | _ -> ()) code;
  List.rev !r

(* FOR LOOPS (-O fused-for).  The end of the loop  for i = a to b | downto
   is always (the stack is [b; i; ...], i the counter):
     ACC1; PUSH; OFFSETINT d; ASSIGN 2; ACC1; NEQ; BRANCHIF loop   (d = +1|-1)
   that is: i <- i + d in place, and jump if the old i <> b.  It becomes
   FORUP p | FORDN p (opcodes 0xE0, 0xE1), that works directly on the stack
   without touching ACCU.  The loop is followed by the load of unit, so ACCU is dead
   at the exit; at the start of the loop it must be dead too, as the
   original sequence leaves the boolean in it. *)
let opc_forup = 0xE0 and opc_fordn = 0xE1

let for_sites code is_pointed =
  let n = Array.length code in
  let sites = ref [] in
  let loop_dead p =
    let p = if p < n && code.(p) = CHECK_SIGNALS then p + 1 else p in
    dead code p 0 in
  for i = 0 to n - 8 do
    match code.(i), code.(i + 1), code.(i + 2), code.(i + 3),
          code.(i + 4), code.(i + 5), code.(i + 6) with
    | ACC1, PUSH, OFFSETINT d, ASSIGN 2, ACC1, NEQ, BRANCHIF p
      when (d = 1 || d = -1)
        && not (is_pointed (i + 1) || is_pointed (i + 2) || is_pointed (i + 3)
                || is_pointed (i + 4) || is_pointed (i + 5)
                || is_pointed (i + 6))
        && dead code (i + 7) 0
        && loop_dead p ->
      sites := (i, d = 1, p) :: !sites
    | _ -> ()
  done;
  List.rev !sites

(* [dropped.(p)] is true iif every call of the primitive p is replaced *)
let dropped_prims code prim =
  let calls = Array.make (Array.length prim) 0 in
  let repl = Array.make (Array.length prim) 0 in
  Array.iter (fun i ->
      match i with
      | C_CALL1 p | C_CALL2 p | C_CALL3 p | C_CALL4 p | C_CALL5 p
      | C_CALLN (_, p) ->
        calls.(p) <- calls.(p) + 1;
        if Optim.fused_instr.on && smallint_repl prim i <> None
        then repl.(p) <- repl.(p) + 1
      | _ -> ()) code;
  if Optim.kdiv_smint.on then
    List.iter (fun (i, _, _, _, len, _) ->
        match code.(i + len - 1) with
        | C_CALL2 q -> repl.(q) <- repl.(q) + 1
        | _ -> ()) (kdiv_sites prim code (pointed_set code));
  if Optim.inline_hw.on then
    List.iter (fun (_, _, _, _, qs) ->
        List.iter (fun q -> repl.(q) <- repl.(q) + 1) qs)
      (hw_sites prim code (pointed_set code));
  List.iter (fun (_, q, _) -> repl.(q) <- repl.(q) + 1)
    (var_sites prim code (pointed_set code));
  Array.mapi (fun p c -> c > 0 && c = repl.(p)) calls

(* DIRECT CALL OF THE PRIMITIVES (-O ccall-direct).  C_CALLn p, that the
   runtime executes by reading the address of the primitive from the jumptable
   and calling it by self-modifying code, becomes
     CCALLD name n                    (opcode 0xEA)
   a JSR to the routine, followed by the pop of the n - 1 arguments that are
   on the stack.  A primitive whose calls are all of this kind has no entry in
   the jumptable.  n - 1 must be at most 127 (the pop adds 2(n - 1) to SP in
   a byte). *)
let opc_ccalld = 0xEA
let ccall_of = function
  | C_CALL1 p -> Some (p, 1) | C_CALL2 p -> Some (p, 2) | C_CALL3 p -> Some (p, 3)
  | C_CALL4 p -> Some (p, 4) | C_CALL5 p -> Some (p, 5)
  | C_CALLN (n, p) -> Some (p, n) | _ -> None
let ccall_direct_ok n = 1 <= n && n <= 128

(* [notable.(p)] is true iif the primitive p, that is used, needs no entry in
   the jumptable: with ccall-direct, if no call of it is a C_CALLN with
   too many arguments *)
let notable_prims code prim dropped =
  let big = Array.make (Array.length prim) false in
  Array.iter (fun i ->
      match ccall_of i with
      | Some (p, n) when not (ccall_direct_ok n) -> big.(p) <- true
      | _ -> ()) code;
  Array.mapi (fun p d -> d || (Optim.ccall_direct.on && not big.(p))) dropped

(* The pass applied by [Opcodes.export] *)
let optimize ~prim ?(statics = []) code is_pointed =
  let repl, removed = Hashtbl.create 64, Hashtbl.create 64 in
  let targets =
    if Optim.direct_call.on then begin
      let (r, rm, t) = find_direct_calls ~statics code is_pointed in
      Hashtbl.iter (Hashtbl.replace repl) r;
      Hashtbl.iter (Hashtbl.replace removed) rm;
      t
    end else [] in
  if Optim.kdiv_smint.on then
    List.iter (fun (i, k, rem, (l, arg), len, pushed) ->
        let load = if pushed then i + len - 2 else i in
        if pushed then begin
          Hashtbl.replace repl i (opc_of PUSH, []);
          for a = i + 1 to i + len - 3 do Hashtbl.replace removed a () done
        end else
          for a = i + 1 to i + len - 2 do Hashtbl.replace removed a () done;
        Hashtbl.replace repl load (opc_of l, [Num arg]);
        Hashtbl.replace repl (i + len - 1)
          ((if rem then opc_smremk else opc_smdivk), [Num k]))
      (kdiv_sites prim code is_pointed);
  if Optim.inline_hw.on then
    List.iter (fun (i, pushed, len, ins, _) ->
        if pushed then begin
          Hashtbl.replace repl i (opc_of PUSH, []);
          Hashtbl.replace repl (i + 1) ins;
          for a = i + 2 to i + len - 1 do Hashtbl.replace removed a () done
        end else begin
          Hashtbl.replace repl i ins;
          for a = i + 1 to i + len - 1 do Hashtbl.replace removed a () done
        end) (hw_sites prim code is_pointed);
  if Optim.fused_instr.on then begin
    find_fusions code is_pointed repl removed;
    Array.iteri (fun a i ->
        if not (Hashtbl.mem repl a || Hashtbl.mem removed a) then
          match smallint_repl prim i with
          | Some r -> Hashtbl.replace repl a r
          | None -> ()) code
  end;
  if Optim.fused_instr.on then
    List.iter (fun (i, v, pushed) ->
        if not (Hashtbl.mem repl i || Hashtbl.mem removed i
                || Hashtbl.mem repl (i + 1) || Hashtbl.mem removed (i + 1))
        then begin
          Hashtbl.replace repl i
            ((if pushed then opc_of (PUSHCONSTINT 0) else opc_of (CONSTINT 0)),
             [Num v]);
          Hashtbl.replace removed (i + 1) ()
        end) (of_int_sites prim code is_pointed);
  List.iter (fun (i, _, ins) ->
      if not (Hashtbl.mem repl i || Hashtbl.mem removed i) then
        Hashtbl.replace repl i ins) (var_sites prim code is_pointed);
  if Optim.fused_for.on then
    List.iter (fun (i, up, p) ->
        Hashtbl.replace repl i ((if up then opc_forup else opc_fordn), [Ptr p]);
        for a = i + 1 to i + 6 do
          Hashtbl.remove repl a; Hashtbl.replace removed a ()
        done) (for_sites code is_pointed);
  if Optim.ccall_direct.on then
    Array.iteri (fun i ins ->
        if not (Hashtbl.mem repl i || Hashtbl.mem removed i) then
          match ccall_of ins with
          | Some (p, n) when ccall_direct_ok n ->
            Hashtbl.replace repl i (opc_ccalld, [Sym prim.(p); Num n])
          | _ -> ()) code;
  { repl; removed; targets }
