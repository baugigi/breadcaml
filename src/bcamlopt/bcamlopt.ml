(* bcamlopt: link the units compiled by the 6502 back end of ocamlopt into a
   C64 program (.prg), with the BreadCaml runtime.
     bcamlopt [-o out.prg] [-ocamlopt CMD] [-libdir DIR] [-acme CMD]
              [-stack-pages N] [-keep] a.ml b.ml ... *)

open Util

let read_file f =
  let ic = open_in_bin f in
  let n = in_channel_length ic in
  let s = really_input_string ic n in
  close_in ic; s

let write_file f s =
  let oc = open_out_bin f in
  output_string oc s; close_out oc

let die ?(code = 1) fmt = Printf.ksprintf (fun s -> prerr_string s; exit code) fmt

let env_nonempty name = match Sys.getenv_opt name with Some s when s <> "" -> true | _ -> false
let env_default name d = match Sys.getenv_opt name with Some s -> s | None -> d

let absolute p = if Filename.is_relative p then Filename.concat (Sys.getcwd ()) p else p

(* the directory of this executable (bin/ in the source tree and when installed) *)
let exe_dir = Filename.dirname (absolute Sys.executable_name)

(* ---- options ---- *)

let o_out = ref "a.prg"
(* the 6502 ocamlopt: absolute path (installed directory, or build/cross in the
   source tree before the installation), so that the user's PATH is not needed *)
let default_ocamlopt =
  let usable d = Sys.file_exists (Filename.concat d "ocamlrun") && Sys.file_exists (Filename.concat d "ocamlopt") in
  let tree = Filename.concat (Filename.dirname exe_dir) "build/cross" in
  let d = if usable Config.crossdir then Config.crossdir else if usable tree then tree else Config.crossdir in
  Filename.quote (Filename.concat d "ocamlrun") ^ " " ^ Filename.quote (Filename.concat d "ocamlopt")
let o_ocamlopt = ref (env_default "BCAMLOPT_OCAMLOPT" default_ocamlopt)
let o_flags = ref (env_default "BCAMLOPT_FLAGS" "")
let o_libdir = ref (env_default "BCAMLOPT_LIBDIR" Config.libdir)
let o_acme = ref (env_default "ACME" Config.acme)
let o_stack_end = ref 0xA000
let o_stack_pages = ref 8
let o_stdlib = ref (env_default "BCAMLOPT_STDLIB" "")
let o_no_shake = ref false
let o_no_exn_msg = ref false
let o_fix_fmul = ref false
let o_no_xy = ref false
let o_opts : string list ref = ref []
let o_keep = ref false
let o_lib : string list ref = ref []
let o_asmlib : string list ref = ref []
let o_mem : int option ref = ref None
let o_showmem = ref false
let o_kernal_off = ref false
let o_stack_hi = ref false
let o_files : string list ref = ref []

let usage () =
  prerr_string
    "usage: bcamlopt [-o out.prg] [-ocamlopt CMD] [-ocamlopt-flags FLAGS] [-libdir DIR]\n\
    \                [-acme CMD] [-stack-end N] [-stack-pages N | -stack N] [-stdlib DIR] [-no-shake]\n\
    \                [-no-exn-msg] [-fix-fmul] [-no-xy] [-O size|lax[,...]] [-keep] [-lib DIR] [-asmlib DIR]\n\
    \                [-mem N] [-gc mark_and_compact] [-showmem] [-db X] [-kernal-off] [-stack-hi]\n\
    \                files...\n"

let parse_args () =
  let args = Array.to_list Sys.argv |> List.tl in
  let err fmt = Printf.ksprintf (fun s -> usage (); prerr_string ("bcamlopt: error: " ^ s ^ "\n"); exit 2) fmt in
  let int_arg opt v = match int_of_string_opt v with Some n -> n | None -> err "argument %s: invalid int value: '%s'" opt v in
  let rec go = function
    | [] -> ()
    | "-o" :: v :: r -> o_out := v; go r
    | "-ocamlopt" :: v :: r -> o_ocamlopt := v; go r
    | "-ocamlopt-flags" :: v :: r -> o_flags := v; go r
    | "-libdir" :: v :: r -> o_libdir := v; go r
    | "-acme" :: v :: r -> o_acme := v; go r
    | "-stack-end" :: v :: r -> o_stack_end := int_arg "-stack-end" v; go r
    | ("-stack-pages" | "-stack") :: v :: r -> o_stack_pages := int_arg "-stack-pages" v; go r   (* -stack: as in bcamlc *)
    | "-stdlib" :: v :: r -> o_stdlib := v; go r
    | "-no-shake" :: r -> o_no_shake := true; go r
    | "-no-exn-msg" :: r -> o_no_exn_msg := true; go r
    | "-fix-fmul" :: r -> o_fix_fmul := true; go r
    | "-no-xy" :: r -> o_no_xy := true; go r
    | "-O" :: v :: r -> o_opts := !o_opts @ List.filter (fun x -> x <> "") (String.split_on_char ',' v); go r
    | "-keep" :: r -> o_keep := true; go r
    | "-lib" :: v :: r -> o_lib := !o_lib @ [ v ]; go r
    | "-asmlib" :: v :: r -> o_asmlib := !o_asmlib @ [ v ]; go r
    | "-mem" :: v :: r -> o_mem := Some (int_arg "-mem" v); go r
    | "-gc" :: v :: r -> if v <> "mark_and_compact" then err "argument -gc: invalid choice: '%s'" v; go r
    | "-showmem" :: r -> o_showmem := true; go r
    | "-db" :: _ :: r -> go r
    | "-kernal-off" :: r -> o_kernal_off := true; go r
    | "-stack-hi" :: r -> o_stack_hi := true; go r
    | ("-h" | "-help" | "--help") :: _ -> usage (); exit 0
    | [ (("-o" | "-ocamlopt" | "-ocamlopt-flags" | "-libdir" | "-acme" | "-stack-end" | "-stack-pages" | "-stack" | "-stdlib"
         | "-O" | "-lib" | "-asmlib" | "-mem" | "-gc" | "-db") as o) ] -> err "argument %s: expected one argument" o
    | x :: r when String.length x > 1 && x.[0] = '-' -> err "unrecognized arguments: %s" x
    | x :: r -> o_files := !o_files @ [ x ]; go r in
  go args;
  if !o_files = [] then err "the following arguments are required: files";
  List.iter (fun x -> if x <> "size" && x <> "lax" then err "unknown -O option: %s" x) !o_opts

(* ---- running commands: (exit code, stdout, stderr) ---- *)

let tmp_counter = ref 0
let run ?cwd cmd =
  incr tmp_counter;
  let base = Filename.concat (Filename.get_temp_dir_name ()) (Printf.sprintf "bcamlopt%d_%d" (Unix.getpid ()) !tmp_counter) in
  let fo = base ^ ".out" and fe = base ^ ".err" in
  let full = (match cwd with Some d -> "cd " ^ Filename.quote d ^ " && " | None -> "")
             ^ cmd ^ " >" ^ Filename.quote fo ^ " 2>" ^ Filename.quote fe in
  let rc = Sys.command full in
  let o = try read_file fo with _ -> "" and e = try read_file fe with _ -> "" in
  (try Sys.remove fo with _ -> ()); (try Sys.remove fe with _ -> ());
  (rc, o, e)

let copy_file src dst = write_file dst (read_file src)

(* ---- word-run scans of the texts ---- *)

(* the word runs ([A-Za-z0-9_]+) of a text, with the position after the end *)
let iter_words f s =
  let n = String.length s in
  let i = ref 0 in
  while !i < n do
    if is_word s.[!i] then begin
      let j = ref !i in
      while !j < n && is_word s.[!j] do incr j done;
      f (String.sub s !i (!j - !i)) !j;
      i := !j
    end else incr i
  done

let is_ws c = c = ' ' || c = '\t' || c = '\n' || c = '\r' || c = '\011' || c = '\012'

(* the words of the texts that follow `jsr` or `jmp` (\b(?:jsr|jmp)\s+(caml_\w+)) *)
let called_names texts =
  let acc = ref [] in
  List.iter (fun t ->
      let n = String.length t in
      iter_words (fun w e ->
          if w = "jsr" || w = "jmp" then begin
            let p = ref e in
            while !p < n && is_ws t.[!p] do incr p done;
            if !p > e && !p < n && is_word t.[!p] then begin
              let q = ref !p in
              while !q < n && is_word t.[!q] do incr q done;
              let nm = String.sub t !p (!q - !p) in
              if starts_with "caml_" nm then acc := nm :: !acc
            end
          end) t) texts;
  !acc

let has_word texts w =
  List.exists (fun t -> let r = ref false in iter_words (fun x _ -> if x = w then r := true) t; !r) texts

let nf_keys = [ "add", Some "caml_add_float"; "sub", Some "caml_sub_float"; "mul", Some "caml_mul_float";
                "div", Some "caml_div_float"; "neg", Some "caml_neg_float"; "abs", Some "caml_abs_float";
                "ofint", Some "caml_float_of_int"; "toint", Some "caml_int_of_float"; "cmp", None ]

let contains_sub texts s = List.exists (fun t -> find_sub s t <> None) texts

let dump_dir = Sys.getenv_opt "DUMPST"
let dump_n = ref 0
let dump name texts =
  match dump_dir with
  | Some d when d <> "" ->
    incr dump_n;
    (try Sys.mkdir d 0o755 with Sys_error _ -> ());
    List.iteri (fun i t -> write_file (Printf.sprintf "%s/%02d_%s_%d.s" d !dump_n name i) t) texts
  | _ -> ()

let () =
  parse_args ();
  let osize = List.mem "size" !o_opts and olax = List.mem "lax" !o_opts in
  if osize then Unix.putenv "OCAML6502_OSIZE" "1";
  (* the inlining of ocamlopt only makes the code bigger: -O size compiles with
     -inline 0 unless the options of ocamlopt say otherwise *)
  if osize && not (List.exists (fun w -> w = "-inline") (String.split_on_char ' ' !o_flags))
  then o_flags := !o_flags ^ " -inline 0";
  let verbose = env_nonempty "BCAMLOPT_VERBOSE" in
  let out_prefix = Filename.remove_extension !o_out in
  let work = absolute (out_prefix ^ ".bcamlopt") in
  let rec mkdir_p d =
    if not (Sys.file_exists d) then begin mkdir_p (Filename.dirname d); (try Sys.mkdir d 0o755 with Sys_error _ -> ()) end in
  mkdir_p work;
  (* the native libraries (see src/natlib): the standard library, and «c64» and
     «sql» given to -lib by name, unless the directories are given explicitly *)
  let variant = if osize then "size" else "time" in
  let native d = Filename.concat (Filename.concat (Filename.concat !o_libdir "native") variant) d in
  if !o_stdlib = "" then o_stdlib := native "std";
  (* the assembly primitives of the libraries given by name (c64lib_*.asm, sqllib_*.asm) are in the
     library directory: -lib c64 is enough, without -asmlib *)
  let named_libs = List.filter (fun d -> (d = "c64" || d = "sql") && not (Sys.file_exists d)) !o_lib in
  o_lib := List.map (fun d -> if (d = "c64" || d = "sql") && not (Sys.file_exists d) then native d else d) !o_lib;
  let has_flag f = List.mem f (String.split_on_char ' ' !o_flags) in
  if not (has_flag "-nostdlib") then o_flags := !o_flags ^ " -nostdlib";
  List.iter (fun d -> if d <> "" then o_flags := !o_flags ^ " -I " ^ Filename.quote d) (!o_stdlib :: !o_lib);
  if not (has_flag "-ppx") then
    o_flags := !o_flags ^ " -ppx " ^ Filename.quote (Filename.quote (Filename.concat (Filename.dirname Sys.executable_name) "bcamlppx") ^ " -backend bcamlopt -nodb");
  let ocamlopt_cmd extra = String.concat " " ([ !o_ocamlopt; !o_flags ] @ extra) in
  let units = ref [] in
  let pre_dir : (string, string) Hashtbl.t = Hashtbl.create 16 in
  let user_asm = ref [] in
  List.iter (fun f ->
      let base = Filename.remove_extension (Filename.basename f) in
      if Filename.check_suffix f ".asm" then user_asm := !user_asm @ [ absolute f ]
      else if Filename.check_suffix f ".c" then ()
      else if Filename.check_suffix f ".mli" then begin
        copy_file f (Filename.concat work (base ^ ".mli"));
        let rc, o, e = run ~cwd:work (ocamlopt_cmd [ "-c"; Filename.quote (base ^ ".mli") ]) in
        if rc <> 0 then (prerr_string (o ^ e); exit 1)
      end else if Filename.check_suffix f ".cmx" then begin
        let d = Filename.dirname (absolute f) in
        List.iter (fun ext -> copy_file (Filename.concat d (base ^ ext)) (Filename.concat work (base ^ ext))) [ ".cmx"; ".cmi"; ".s" ];
        units := !units @ [ base ]; Hashtbl.replace pre_dir base d
      end else begin
        copy_file f (Filename.concat work (base ^ ".ml"));
        let _, o, e = run ~cwd:work (ocamlopt_cmd [ "-S"; "-c"; Filename.quote (base ^ ".ml") ]) in
        let s = Filename.concat work (base ^ ".s") in
        if not (Sys.file_exists s) then (prerr_string (o ^ e); exit 1);
        if find_sub "Error" e <> None && find_sub "Assembler error" e = None then (prerr_string e; exit 1);
        units := !units @ [ base ]
      end) !o_files;
  (* startup file: ocamlopt writes it before calling the C linker (which fails) *)
  let pre = ref (List.filter (fun u -> Hashtbl.mem pre_dir u) !units) in
  let link cmxs =
    run ~cwd:work (ocamlopt_cmd ([ "-nopervasives"; "-S"; "-dstartup"; "-output-obj"; "-o"; "prog.o" ] @ List.map Filename.quote cmxs)) in
  let cmxs () = List.map (fun u -> u ^ ".cmx") !units in
  let r = ref (link (cmxs ())) in
  let libdirs = List.filter (fun d -> d <> "") (!o_stdlib :: !o_lib) in
  (try
     while (let (_, _, e) = !r in find_sub "No implementations provided" e <> None) && libdirs <> [] do
       let (_, _, e) = !r in
       (* `^\s+(\w+) referenced from` *)
       let miss = List.filter_map (fun l ->
           if l <> "" && is_space l.[0] then begin
             let s = lstrip l in
             let n = String.length s in
             let j = ref 0 in
             while !j < n && is_word s.[!j] do incr j done;
             if !j > 0 && starts_with " referenced from" (String.sub s !j (n - !j)) then Some (String.sub s 0 !j) else None
           end else None) (split_lines e) in
       let nw = ref [] in
       List.iter (fun m ->
           let u = String.uncapitalize_ascii m in
           if not (Hashtbl.mem pre_dir u) && List.exists (fun d -> Sys.file_exists (Filename.concat d (u ^ ".cmx"))) libdirs
              && not (List.mem u !nw) then nw := !nw @ [ u ]) miss;
       if !nw = [] then raise Exit;
       List.iter (fun u ->
           let d = List.find (fun d -> Sys.file_exists (Filename.concat d (u ^ ".cmx"))) libdirs in
           List.iter (fun ext -> copy_file (Filename.concat d (u ^ ext)) (Filename.concat work (u ^ ext))) [ ".cmx"; ".cmi"; ".s" ];
           Hashtbl.replace pre_dir u d; pre := !pre @ [ u ]) !nw;
       let order = List.concat_map (fun d ->
           List.filter (fun x -> x <> "") (String.split_on_char ' ' (String.map (fun c -> if is_ws c then ' ' else c) (read_file (Filename.concat d "order.txt"))))) libdirs in
       let idx u = let rec f i = function [] -> die "%s: not in order.txt\n" u | x :: r -> if x = u then i else f (i + 1) r in f 0 order in
       pre := List.stable_sort (fun a b -> compare (idx a) (idx b)) !pre;
       units := !pre @ List.filter (fun u -> not (Hashtbl.mem pre_dir u)) !units;
       r := link (cmxs ())
     done
   with Exit -> ());
  let startup = Filename.concat work "prog.o.startup.s" in
  if not (Sys.file_exists startup) then begin
    let (_, o, e) = !r in
    prerr_string (o ^ e ^ "startup file not generated\n"); exit 1
  end;
  let unit_names = "startup" :: !units in
  let texts = ref (read_file startup :: List.map (fun u -> read_file (Filename.concat work (u ^ ".s"))) !units) in
  dump "pre" !texts;
  (* dead code elimination (functions and data of the stdlib that nothing uses) *)
  if not !o_no_shake then begin
    let prunable = SS.of_list (Hashtbl.fold (fun k _ acc -> k :: acc) pre_dir []) in
    texts := Shake.shake ~verbose ~prunable ~icf:osize !texts unit_names;
    dump "shake" !texts;
    if verbose then
      List.iter2 (fun n t ->
          let lines = split_lines t in
          Printf.eprintf "  %-28s %6d lines %6d insn\n" n
            (List.length lines - 1) (List.length (List.filter (fun l -> l <> "" && l.[0] = '\t') lines))) unit_names !texts
  end;
  let off = if osize then String.split_on_char ',' (env_default "BCAMLSIZE_OFF" "") else [] in
  let on s = not (List.mem s off) in
  if osize then begin
    (match Sys.getenv_opt "BCAMLOPT_DUMPPRE" with
     | Some p when p <> "" -> List.iteri (fun i t -> write_file (Printf.sprintf "%s_%d.s" p i) t) !texts
     | _ -> ());
    let iters = match int_of_string_opt (env_default "BCAMLSIZE_ITER" "1") with Some n -> n | None -> 1 in
    (try
       for it = 0 to iters - 1 do
         let before = !texts in
         if on "peep" then texts := Peep.peephole ~verbose !texts;
         dump "peephole" !texts;
         if on "copy" then texts := Size.copy_loops ~verbose !texts;
         dump "copy_loops" !texts;
         if on "chain" then texts := Size.compare_chains ~verbose !texts;
         dump "compare_chains" !texts;
         if !texts = before then raise Exit;
         if verbose then
           Printf.eprintf "iteration %d: %d -> %d bytes of text\n" (it + 1)
             (List.fold_left (fun s t -> s + String.length t) 0 before)
             (List.fold_left (fun s t -> s + String.length t) 0 !texts)
       done
     with Exit -> ());
    if on "out" then texts := Out.outline ~verbose !texts;
    dump "outline" !texts
  end;
  if not !o_no_xy then (texts := Xy.promote ~verbose !texts; dump "promote" !texts);
  if osize then begin
    if on "ad" then texts := Size.alloc_d ~verbose !texts;
    dump "alloc_d" !texts;
    if on "ctab" then texts := Size.const_tables2 ~verbose (Size.const_tables ~verbose !texts);
    dump "const_tables2" !texts;
    if on "inl" then texts := Size.inline_ol ~verbose !texts;
    dump "inline_ol" !texts;
    if env_nonempty "BCAMLSIZE_POST" then texts := Peep.peephole ~verbose !texts;
    dump "peephole" !texts;
    if on "alias" then texts := Size.alias_trampolines ~verbose !texts;
    dump "alias_trampolines" !texts;
    if on "inl" then texts := Size.inline_ol ~verbose !texts;
    dump "inline_ol" !texts;
    if on "bit" then texts := Size.bit_stubs ~verbose !texts;
    dump "bit_stubs" !texts;
    if on "data" then texts := Size.data_dedup ~verbose !texts;
    dump "data_dedup" !texts;
    if on "gcr" then texts := Size.gc_retry ~verbose !texts;
    dump "gc_retry" !texts;
    if on "relax" then texts := Size.relax_branches ~verbose !texts;
    dump "relax_branches" !texts
  end;
  (* GC root areas of the data: the module blocks (both -O size and time) *)
  if not osize || on "seg" then (texts := Size.data_segments ~verbose !texts; dump "data_segments" !texts);
  if olax then (texts := Size.lax ~verbose !texts; dump "lax" !texts);
  let texts = !texts in
  (* primitives: every name called by the code that has a caml_PRIM__ guard *)
  let guards = Hashtbl.create 64 in
  let asm_dirs = !o_libdir :: List.map absolute !o_asmlib in
  List.iter (fun ad ->
      Array.iter (fun fn ->
          if Filename.check_suffix fn ".asm" then
            iter_words (fun w _ ->
                if starts_with "caml_PRIM__" w && String.length w > 11 then
                  Hashtbl.replace guards (String.sub w 11 (String.length w - 11)) ())
              (read_file (Filename.concat ad fn))) (Sys.readdir ad)) asm_dirs;
  let used = ref SS.empty in
  List.iter (fun nm -> if Hashtbl.mem guards nm then used := SS.add nm !used) (called_names texts);
  (* floating point: routines of bcamlopt.asm and the primitives they call *)
  let nf_used = ref SS.empty in
  List.iter (fun t ->
      iter_words (fun w _ ->
          if starts_with "caml_nf_" w && List.mem_assoc (String.sub w 8 (String.length w - 8)) nf_keys then
            nf_used := SS.add (String.sub w 8 (String.length w - 8)) !nf_used) t) texts;
  SS.iter (fun k -> match List.assoc k nf_keys with Some p -> used := SS.add p !used | None -> ()) !nf_used;
  let stack_end = ref (match !o_mem with None -> !o_stack_end | Some m -> m + 1) in
  let heap_end = ref None in
  if !o_stack_hi then begin
    if not !o_kernal_off then die "-stack-hi requires -kernal-off\n";
    heap_end := Some (match !o_mem with Some _ -> min !stack_end 0xD000 | None -> 0xD000);
    stack_end := 0xFFFA
  end;
  let stack_start = !stack_end - 256 * !o_stack_pages in
  if !o_stack_hi && stack_start < 0xE000 then die "-stack-hi: at most %d stack pages\n" ((!stack_end - 0xE000) / 256);
  let out = Buffer.create 65536 in
  let w s = Buffer.add_string out s; Buffer.add_char out '\n' in
  let wf fmt = Printf.ksprintf w fmt in
  wf "!to \"%s\", cbm" !o_out;
  w "caml_BCAMLOPT = 1";
  if !o_kernal_off then (w "caml_KERNAL_OFF = 1"; w "caml_basic_rom_overlap = 1");
  if !o_showmem then w "caml_SHOWMEM = 1";
  if !o_no_exn_msg then w "caml_NO_EXN_MSG = 1";
  if !o_fix_fmul then w "caml_FIX_FMUL = 1";
  (* The handler of the errors of the ROM floating-point routines (caml_syserr) is
     needed only if the program can reach one of them: a routine of the library that
     calls them (caml_AUX__caml_JSR_BASROM, set by depends.asm), a float operation of
     the compiled code, or an assembly primitive of the user (unknown calls). *)
  let any_nf = List.exists (fun t -> let r = ref false in iter_words (fun x _ -> if starts_with "caml_nf_" x && String.length x > 8 then r := true) t; !r) texts in
  if any_nf || !user_asm <> [] then w "!set caml_AUX__caml_JSR_BASROM = 1";
  (* and the hardware cleanup of caml_end (loader.asm) is needed if it has assembly files too *)
  if !user_asm <> [] then w "!set caml_AUX__caml_hw_exit = 1";

  w "caml_GC_MARK_AND_COMPACT = 1";
  (* no infix closures (mutually recursive functions) in the program: the
     collector needs no support for them *)
  if not (contains_sub texts "#249") then w "caml_no_infix = 1";
  wf "caml_stack_start = $%04x" stack_start;
  wf "caml_stack_end = $%04x" !stack_end;
  (match !heap_end with Some h -> wf "caml_heap_end = $%04x" h; wf "caml_prot_end = $%04x" h | None -> ());
  wf "!source \"%s/c64defs.asm\"" !o_libdir;
  SS.iter (fun n -> wf "caml_PRIM__%s = 1" n) !used;
  (* [%irq "label"] (C64.Hw.Irq, [%nmi] of C64.Hw.Nmi): the primitive caml_irq__label registers the routine
     "label" of an assembly file of the program (see c64_hw_irq.mli) *)
  let irqs = List.sort_uniq compare (List.filter (fun n -> String.length n > 10 && String.sub n 0 10 = "caml_irq__") (called_names texts)) in
  if irqs <> [] then w "!set caml_IRQ_ANY = 1";
  SS.iter (fun k -> wf "caml_NF__%s = 1" k) !nf_used;
  (* float helpers and error routines of bcamlopt.asm, only if referenced *)
  if List.exists (fun t -> let r = ref false in iter_words (fun x _ -> if starts_with "caml_nf_" x && String.length x > 8 then r := true) t; !r) texts
  then w "caml_NF_ANY = 1";
  List.iter (fun n -> if has_word texts n then wf "caml_REF__%s = 1" n) [ "caml_nf_unimpl"; "caml_ml_array_bound_error" ];
  (* integer multiplication / division routines of bcamlopt.asm, only if called *)
  if has_word texts "caml_bcamlopt_mul" then w "caml_OPT__mul = 1";
  if has_word texts "caml_bcamlopt_div" || has_word texts "caml_bcamlopt_mod" then w "caml_OPT__div = 1";
  (* dependency file and library (generated here, as the Makefile does) *)
  let lsd d = Array.to_list (Sys.readdir d) in
  let srcs = List.sort compare
      (List.filter_map (fun f -> if starts_with "stdlib_" f && Filename.check_suffix f ".asm" then Some (Filename.concat !o_libdir f) else None) (lsd !o_libdir)) in
  (* ... unless a file of the same name comes from an -asmlib directory (the source tree) *)
  let asmlib_names = List.concat_map (fun ad -> lsd ad) (List.tl asm_dirs) in
  let named_asm =
    List.concat_map (fun d ->
        let pre = if d = "c64" then "c64lib_" else "sqllib_" in
        List.sort compare (List.filter_map (fun f ->
            if starts_with pre f && Filename.check_suffix f ".asm" && not (List.mem f asmlib_names)
            then Some (Filename.concat !o_libdir f) else None) (lsd !o_libdir))) named_libs in
  let srcs = srcs @ named_asm in
  let srcs = srcs @ List.concat_map (fun ad ->
      List.sort compare (List.filter_map (fun f -> if Filename.check_suffix f ".asm" then Some (Filename.concat ad f) else None) (lsd ad)))
      (List.tl asm_dirs) in
  let mk =
    match Sys.getenv_opt "BCAMLOPT_MKDEPENDS" with
    | Some m when m <> "" -> m
    | _ ->
      (* installed in the library directory; in the source tree: tools/ *)
      let c1 = Filename.concat Config.libdir "mkdepends" and c2 = Filename.concat exe_dir "../tools/mkdepends" in
      if Sys.file_exists c2 then c2 else c1 in
  let dep = Filename.concat work "depends.asm" in
  let (rc, _, e) = run (String.concat " " (List.map Filename.quote (mk :: dep :: srcs))) in
  if rc <> 0 then (prerr_string e; exit 1);
  let lib = Filename.concat work "stdlib.asm" in
  write_file lib ("caml_stdlib\n" ^ String.concat "" (List.map (fun f -> Printf.sprintf "\t!source \"%s\"\n" f) srcs) ^ "caml_stdlib_end\n");
  (* boxed Int32/Int64 constants point to the custom operations of the runtime *)
  if has_word texts "caml_int32_ops" || has_word texts "caml_int64_ops" then begin
    w "!set caml_AUX__caml_i_custom = 1";
    w "caml_int32_ops = caml_i_custom__int32";
    w "caml_int64_ops = caml_i_custom__int64"
  end;
  wf "!source \"%s\"" dep;
  if SS.mem "cmp" !nf_used then w "!set caml_AUX__caml_float_loadFAC = 1";
  (* after the dependency file: caml_AUX__caml_JSR_BASROM is final here *)
  w "!ifndef caml_AUX__caml_JSR_BASROM {"; w "  caml_no_syserr = 1"; w "}";
  List.iter (fun inc ->
      let p = Filename.concat !o_libdir inc in
      if Sys.file_exists p then wf "!source \"%s\"" p)
    ([ "loader.asm" ] @ (if !o_kernal_off then [ "kernalout.asm" ] else []) @ [ "nooverlap.asm"; "divide.asm" ]);
  w ";; ---- startup + units";
  w "caml_program";
  if olax then w "!cpu 6510";
  List.iteri (fun i t -> wf "!zone caml_unit%d {" i; w t; w "}") texts;
  if olax then w "!cpu 6502";
  w "caml_program_end";
  List.iter (fun inc ->
      let p = if Filename.is_relative inc && inc <> lib then Filename.concat !o_libdir inc else inc in
      if Sys.file_exists p then wf "!source \"%s\"" p) [ "runtime.asm"; "memory_mc.asm"; "bcamlopt.asm"; lib ];
  if !user_asm <> [] then begin
    w ";; ---- primitives of the user";
    List.iter (fun p -> wf "!source \"%s\"" p) !user_asm
  end;
  List.iter (fun n ->
      let l = String.sub n 10 (String.length n - 10) in
      wf "%s\n\tLDX # <%s\n\tLDY # >%s\n\tJMP caml_irq_install" n l l) irqs;
  w "!align 1, 0";
  w "caml_exec_name";
  w "\t!byte String_tag, (++ - +) / 2";
  let esc = replace_all "\"" "\\\"" (replace_all "\\" "\\\\" (Filename.basename !o_out)) in
  wf "+\t+caml_string \"%s\"" esc;
  w "++";
  w "!align 1, 0";
  w "caml_system__frametable !word 0";
  w "caml_globals_inited !word 0";
  w "caml_glob_table";
  w "caml_glob_data";
  w "caml_glob_end";
  wf "!source \"%s/showmem.asm\"" !o_libdir;
  w "!if caml_stack_start < caml_glob_end {";
  w "\t!serious \"ERROR: Not enough memory for stack.\"";
  w "}";
  (* in the work directory (removed without -keep): a file next to the output would overwrite the
     assembly file of the program that has the same name as the output (splitscreen.asm for
     splitscreen.prg) and would include itself *)
  let asm = Filename.concat work "prog.asm" in
  (* the Python wrote '\n'.join(out) + '\n': one line per w *)
  write_file asm (Buffer.contents out);
  (* Branch relaxation: the back end emits short conditional branches to local
     labels (bne .L12); the ones that ACME finds out of range (+-127 bytes) are
     turned back into the long form  b<not cond> .R; jmp .L12; .R  and the
     assembly is repeated until there are no more. *)
  let inv = function
    | "bne" -> Some "beq" | "beq" -> Some "bne" | "bcc" -> Some "bcs" | "bcs" -> Some "bcc"
    | "bpl" -> Some "bmi" | "bmi" -> Some "bpl" | "bvc" -> Some "bvs" | "bvs" -> Some "bvc" | _ -> None in
  let relaxed = ref 0 in
  let last = ref (0, "", "") in
  let re_err = Str.regexp "Error - File \\([^ ]+\\), line \\([0-9]+\\) ([^)]*): \\(.*\\)" in
  (try
     for _ = 0 to 29 do
       let (rc, o, e) = run (String.concat " " [ !o_acme; "--maxerrors"; "100000"; "-l"; Filename.quote (Filename.remove_extension asm ^ ".sym"); Filename.quote asm ]) in
       last := (rc, o, e);
       if rc = 0 then raise Exit;
       let errs = List.filter_map (fun l ->
           if re_search re_err l then Some (Str.matched_group 1 l, int_of_string (Str.matched_group 2 l), Str.matched_group 3 l) else None)
           (split_lines (o ^ e)) in
       let fix = List.sort_uniq (fun a b -> compare b a)
           (List.filter_map (fun (f, n, m) -> if f = asm && starts_with "Target out of range" m then Some n else None) errs) in
       (* other errors (e.g. "heap too small", reported by the last pass) must not
          stop the relaxation: they are shown at the end *)
       if fix = [] then raise Exit;
       let lines = Array.of_list (split_lines (read_file asm)) in
       let repl = Hashtbl.create 16 in
       let ok = ref true in
       List.iter (fun n ->
           if !ok then begin
             let l = lines.(n - 1) in
             (* ^\t(b[a-z]{2}) (\.\w+)$ *)
             let good =
               String.length l >= 8 && l.[0] = '\t' && l.[1] = 'b' && l.[4] = ' ' && l.[5] = '.'
               && is_alpha l.[2] && is_alpha l.[3] && l.[2] = Char.lowercase_ascii l.[2] && l.[3] = Char.lowercase_ascii l.[3]
               && String.length l > 6 && String.for_all is_word (String.sub l 6 (String.length l - 6)) in
             match (if good then inv (String.sub l 1 3) else None) with
             | None -> ok := false
             | Some iv ->
               incr relaxed;
               let lab = Printf.sprintf ".RX%d" !relaxed in
               Hashtbl.replace repl n [ Printf.sprintf "\t%s %s" iv lab; "\tjmp " ^ String.sub l 5 (String.length l - 5); lab ]
           end) fix;
       if not !ok then raise Exit;
       let res = ref [] in
       Array.iteri (fun i l ->
           match Hashtbl.find_opt repl (i + 1) with
           | Some r -> res := List.rev_append r !res
           | None -> res := l :: !res) lines;
       write_file asm (join_lines (List.rev !res))
     done
   with Exit -> ());
  if !relaxed > 0 && verbose then Printf.eprintf "relaxed %d branches\n" !relaxed;
  let (rc, o, e) = !last in
  print_string o; prerr_string e;
  flush stdout; flush stderr;
  if rc <> 0 then exit rc;
  if not !o_keep then ignore (Sys.command ("rm -rf " ^ Filename.quote work))
