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
open Printf

module Primitives = struct
  (* The primitives that are not called (see Peephole.dropped_prims) are not
     defined; those called only with ccall-direct (Peephole.notable_prims)
     are defined but have no entry in the jumptable: the others are numbered
     consecutively (see [index]) and the limit of 256 is for them only *)
  let index dropped =
    let idx = Array.make (Array.length dropped) 0 in
    let _ = Array.fold_left (fun (p, n) d ->
        idx.(p) <- n; (p + 1, if d then n else n + 1)) (0, 0) dropped in
    idx
  let used dropped =
    Array.fold_left (fun n d -> if d then n else n + 1) 0 dropped
  let export_used_prims ch prim dropped notable =
    let n = used notable in
    if n > 256 then failwith (sprintf "Too many primitives: %d > 256" n)
    else Array.iteri (fun p name ->
        if not dropped.(p) then fprintf ch "caml_PRIM__%s = 1\n" name) prim
  let export_jumptable ch prim dropped =
    let entries sel =
      Array.iteri (fun p name ->
          if not dropped.(p) then fprintf ch "\t!byte %c(%s)\n" sel name) prim in
    output_string ch "caml_externals_lo\n";
    entries '<';
    output_string ch "caml_externals_hi\n";
    entries '>'
end

module Includes = struct
  let source ch ?(dir = Config.libdir ^ "/") incl_list =
    List.iter (fprintf ch "!source \"%s%s\"\n" dir) incl_list
  let verbatim ch ?(dir = Config.libdir ^ "/") incl_list =
    let rec copy in_ch = 
      try output_string ch (input_line in_ch ^ "\n");
        copy in_ch
      with End_of_file -> close_in in_ch in
    List.iter (fun file -> copy (open_in (dir ^ file))) incl_list
end

module OCamlclean = struct
  (* ocamlc prefixes the code of a function or of a module with
       CONSTINT n; C_CALL1 caml_ensure_stack_capacity
     when its frame may be large, to let ocamlrun grow the stack.  The stack
     of a BreadCaml program has a fixed size, so the call does nothing, apart
     from loading () into ACCU.  ocamlc never reads ACCU there, but the pair is
     removed only if the next instruction loads ACCU without reading it. *)
  let drop_stack_checks code prim =
    let open OByteLib.Normalised_instr in
    let n = Array.length code in
    let rec accu_dead j depth =
      j < n && depth < 8 &&
      match code.(j) with
      | ACC _ | ENVACC _ | CONSTINT _ | GETGLOBAL _ | ATOM _
      | OFFSETCLOSURE _ -> true
      | PUSH_RETADDR _ | POP _ -> accu_dead (j + 1) (depth + 1)
      | _ -> false in
    for i = 0 to n - 2 do
      match code.(i), code.(i + 1) with
      | CONSTINT _, C_CALL (1, p)
        when prim.(p) = "caml_ensure_stack_capacity" && accu_dead (i + 2) 0 ->
        code.(i) <- Step1.nop;
        code.(i + 1) <- Step1.nop
      | _ -> ()
    done

  let rec compress_loop (orig_code, prim, data) =
    let code = Step1.clean orig_code data in
    Step2.clean code prim;
    Step3.clean code;
    drop_stack_checks code prim;
    let data = Data.clean code data in
    Cleanbra.clean code;
    let code = Rmnop.clean code in
    if orig_code = code then (code, prim, data)
    else compress_loop (code, prim, data)
  let clean bytecode =
    let code, prim, data =
      OByteLib.(let to_obj = Value.make_to_obj () in
                Normalised_code.of_code bytecode.Bytefile.code,
                bytecode.prim,
                Array.map to_obj bytecode.data) in
    let code, prim, data = compress_loop (code, prim, data) in
    let code, data = Globalise.globalise_closures code data in
    let code, data = Cleanenvs.clean_environments code data in
    let code, prim, data = compress_loop (code, prim, data) in
    (code, Prim.clean code prim, data)
end

(* Statically allocate the OCaml string block holding the name of the output
   file (basename only, at most 509 characters, the maximum length of an OCaml
   string), for Sys.executable_name and Sys.argv.(0); emitted only if needed. *)
let export_exec_name ch prgfile =
  let name = Filename.basename prgfile in
  let name = if String.length name > 509 then String.sub name 0 509 else name in
  let esc = Buffer.create 16 in
  String.iter (function
      | ('"' | '\\') as c -> Buffer.add_char esc '\\'; Buffer.add_char esc c
      | c -> Buffer.add_char esc c) name;
  fprintf ch
    "!align $01, $00\n\
     caml_exec_name\n\
     \t!byte String_tag, (++ - +) / 2\n\
     +\t+caml_string \"%s\"\n\
     ++\n" (Buffer.contents esc)

let export ~bytefile ~asmfile ~prgfile ~externs ~top_of_mem ~stack_pages
    ~kernal_off ~stack_hi ~mem_given =
  let stack_end = top_of_mem + (top_of_mem land 1) in
  (* -stack-hi (as in bcamlopt): the stack lies in $E000-$FFF9, the heap
     below the I/O area: it ends at $D000, or at the -mem limit if given *)
  let heap_end = if stack_hi then Some (if mem_given then min stack_end 0xD000 else 0xD000)
    else None in
  let stack_end = if stack_hi then 0xFFFA else stack_end in
  let stack_start = 256 * ((stack_end lsr 8) - stack_pages) in
  let stack_start = if stack_hi then stack_end - 256 * stack_pages else stack_start in
  try
    let ch = open_out_bin asmfile in
    fprintf ch
      "!to \"%s\", cbm\n\
       caml_stack_start = $%04x\n\
       caml_stack_end = $%04x\n"
      prgfile stack_start stack_end;
    if kernal_off then
      output_string ch "caml_KERNAL_OFF = 1\ncaml_basic_rom_overlap = 1\n";
    (match heap_end with
     | Some h -> fprintf ch "caml_heap_end = $%04x\ncaml_prot_end = $%04x\n" h h
     | None -> ());
    output_string ch "\n";
    Optim.export ch;
    output_string ch "\n";
    Includes.source ch Config.header_includes;
    let bytecode = OByteLib.Bytefile.read bytefile in
    let code, prim, data = OCamlclean.clean bytecode in
    let code, gdata = Staticinit.run ~enabled:Optim.static_init.on code data in
    (* The code of the static closures: the instructions at the end of the
       code, after a STOP, point to them, so that to_code (that merges
       instructions, and so changes the indexes) remaps the pointers too *)
    let cptrs = Staticinit.closure_ptrs gdata in
    let icode, cmap =
      if cptrs = [] then OByteLib.Normalised_code.to_code code, []
      else begin
        let tail = OByteLib.Normalised_instr.STOP ::
                   List.map (fun p -> OByteLib.Normalised_instr.CLOSURE (0, p))
                     cptrs in
        let all = OByteLib.Normalised_code.to_code
            (Array.append code (Array.of_list tail)) in
        let nreal = Array.length all - List.length tail in
        (Array.sub all 0 nreal,
         List.mapi (fun i p ->
             match all.(nreal + 1 + i) with
             | OByteLib.Instr.CLOSURE (_, q) -> (p, q)
             | _ -> assert false) cptrs)
      end in
    let gdata = Array.map (Staticinit.map_closures (fun p -> List.assoc p cmap)) gdata in
    let extra_ptrs = List.map snd cmap in
    let statics = List.concat (Array.to_list (Array.mapi (fun g v ->
        match v with Globals.Closure q -> [(g, q)] | _ -> []) gdata)) in
    let dropped = Peephole.dropped_prims icode prim in
    let notable = Peephole.notable_prims icode prim dropped in
    Primitives.export_used_prims ch prim dropped notable;
    (* [%irq "label"] (C64.Hw.Irq, [%nmi] of C64.Hw.Nmi): the primitive caml_irq__label registers the routine
       "label" of an assembly file of the program (see c64_hw_irq.mli) *)
    let irqs = List.filteri (fun p _ -> not dropped.(p)) (Array.to_list prim)
               |> List.filter (fun n -> String.length n > 10 && String.sub n 0 10 = "caml_irq__") in
    if irqs <> [] then output_string ch "!set caml_IRQ_ANY = 1\n";
    let globals = Globals.collect gdata in
    if !Globals.has_custom then output_string ch "!set caml_AUX__caml_i_custom = 1\n";
    (* kernalout.asm (Kernal ROM banked out) follows the loader, as in bcamlopt *)
    let pre = if not kernal_off then Config.pre_code_includes
      else List.concat_map (fun f ->
          if f = "loader.asm" then [f; "kernalout.asm"] else [f])
          Config.pre_code_includes in
    (* The handler of the errors of the ROM floating-point routines (caml_syserr,
       174 bytes, and the install of the IERROR vector) is needed only if the
       program can reach one of them: a routine that calls them
       (caml_AUX__caml_JSR_BASROM, set by depends.asm from the used primitives)
       or an assembly file of the user (unknown calls). As in bcamlopt. *)
    (match pre with
     | dep :: rest when dep = "depends.asm" ->
       Includes.source ch [dep];
       if externs <> [] then output_string ch "!set caml_AUX__caml_JSR_BASROM = 1\n!set caml_AUX__caml_hw_exit = 1\n";
       output_string ch
         "!ifndef caml_AUX__caml_JSR_BASROM {\n  caml_no_syserr = 1\n}\n";
       Includes.source ch rest
     | _ -> Includes.source ch pre);
    if Array.exists (fun p -> p = "caml_nonstd_get_exec_name"
                              || p = "caml_nonstd_sys_argv") prim
    then export_exec_name ch prgfile;
    let idx = Primitives.index notable in
    (* code overlays: their instructions are not in the main code, but at the
       end of the assembly file, assembled for the overlay area (see Overlay) *)
    let ovls = Overlay.find ~statics icode prim in
    let emit_range =
      Opcodes.export ~peephole:(Peephole.optimize ~prim ~statics)
        ~prim_map:(Array.get idx) ~extra_ptrs
        ~overlays:(List.map snd ovls) ch icode in
    fprintf ch "\n";
    if ovls <> [] then begin
      (* The area for the code of the overlays, here and not after the rest,
         because the opcode macros (that trigger the generation of the
         routines of the runtime) must be assembled before runtime.asm.
         The overlays are assembled for the area, one over the other (acme
         warns that a segment starts inside another one): the last one is
         the overlay caml_OVL_LAST, so that in the PRG the area holds the
         code of that overlay, from which bcamlc takes its file, after
         running acme once per overlay.  The size of the area is the one of
         the largest overlay, known after a first assembly (caml_OVL_PASS1:
         size 0, no check): bcamlc passes -Dcaml_OVL_SIZE and -Dcaml_OVL_LAST *)
      fprintf ch
        "!ifndef caml_OVL_SIZE {\n\
         \tcaml_OVL_SIZE = 0\n\
         \tcaml_OVL_PASS1 = 1\n\
         }\n\
         !ifndef caml_OVL_LAST {\n\
         \tcaml_OVL_LAST = 0\n\
         }\n\
         caml_ovl_area\n";
      let block k range sel =
        fprintf ch "!if caml_OVL_LAST %s %d {\n\t* = caml_ovl_area\n\
                    \t!pseudopc caml_ovl_area {" sel k;
        emit_range range;
        fprintf ch "\tcaml_ovl%d_len = * - caml_ovl_area\n\t}\n}\n" k in
      List.iteri (fun k (_, range) -> block k range "!=") ovls;
      List.iteri (fun k (_, range) -> block k range "=") ovls;
      fprintf ch "* = caml_ovl_area + caml_OVL_SIZE\n!ifndef caml_OVL_PASS1 {\n";
      List.iteri (fun k _ ->
          fprintf ch
            "\t!if caml_ovl%d_len > caml_OVL_SIZE {\n\
             \t\t!serious \"ERROR: overlay %d does not fit in the area.\"\n\
             \t}\n" k k) ovls;
      fprintf ch "}\n"
    end;
    (* the primitives that mark the closures of the overlays: the identity *)
    Array.iter (fun n -> if Overlay.is_overlay_prim n then fprintf ch "%s\n\tRTS\n" n) prim;
    Includes.source ch ~dir:"" externs;
    List.iter (fun n ->
        fprintf ch "%s\n\tLDX # <%s\n\tLDY # >%s\n\tJMP caml_irq_install\n"
          n (String.sub n 10 (String.length n - 10)) (String.sub n 10 (String.length n - 10)))
      irqs;
    Includes.source ch Config.post_code_includes;
    fprintf ch "!align $01, $00\n";
    Primitives.export_jumptable ch prim notable;
    Globals.export ch globals;    
    fprintf ch
      "!if caml_stack_start < caml_glob_end {\n\
       \t!serious \"ERROR: Not enough memory for stack.\"\n\
       }\n";
    Includes.source ch Config.trailer_includes;
    close_out ch;
    List.map fst ovls
  with Failure msg ->
    (try Sys.remove asmfile with _ -> ());
    eprintf "Error: %s\n%!" msg;
    exit 1
