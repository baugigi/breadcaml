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

(* SYNOPSIS:
   command [-o outfile] [OPTIONS] [OCAMLC_OPTIONS] FILE... [-- [ACME_OPTIONS]]
   command -c [OCAMLC_OPTIONS] FILE...
   command (-where|-ocamlc|-acme|-version|-help|--help)
   OPTIONS: [-db dbfile] [-mem address] [-stack npages] [-showmem] [-keep-asm]
            [-kernal-off] [-stack-hi] [-no-exn-msg] [-fix-fmul]
            [-gc mark_and_compact | stop_and_copy]
            [-O time | size | [no-]OPT]...
   OPT for bcamlnat: static-init | fast-path | direct-call | fused-instr | kdiv-smint |
            inline-hw | inline-hwvar | inline-sm | fused-for | ccall-direct | fast-sort | small-sort | cmn-growstk | cmn-stk2blk |
            cmn-frame
   OPT for bcamlc: static-init | fast-sort | small-sort | cmn-stk2blk
*)

(* The type for the result of command line parsing *)
type t =
  | Fullprocess of fullprocess_t        (* no -c option *)
  | Compileonly of compileonly_t        (* -c option *)
  | Show of show_t                      (* -where, -ocamlc, -acme, -version *)
and fullprocess_t =
  { ocamlc_cmdline : string;
    acme_cmdline   : string;
    prgfile        : string;
    top_of_mem     : int;
    stack_pages    : int;
    kernal_off     : bool;
    stack_hi       : bool;
    mem_given      : bool;
    externs        : string list;
    verbose        : bool;
    keep_asm       : bool }
and compileonly_t =
  { ocamlc_cmdline : string;
    verbose        : bool }
and show_t = Where | Ocamlc | Acme | Version

(* Default values for options, option arguments, and file type flags *)
let compile_only = ref false
let input_files  = ref []
let ocamlc_opts  = ref []
let acme_opts    = ref []
let o_arg        = ref ""
let db_arg       = ref ""
let mem_arg      = ref 0x9FFF
let mem_given    = ref false  (* -mem explicitly given *)
let kernal_off   = ref false
let stack_hi     = ref false
let stack_arg    = ref 4
let gc_arg       = ref "mark_and_compact"
let o_args       = ref []   (* -O arguments, last first *)
let show_opt     = ref None
let showmem      = ref false
let no_exn_msg   = ref false
let fix_fmul     = ref false
let verbose      = ref false
let keep_asm     = ref false
let ml, mli, cmo, asm = ref false, ref false, ref false, ref false

(* Set the compiler kind according to the compiler name *)
type compiler_t = Native | Bytecode
let compiler = match Filename.basename Sys.argv.(0) with
  | "bcamlnat" -> Native
  | "bcamlc"   -> Bytecode
  | unknown    -> Printf.eprintf "Unknown compiler: %s\n%!" unknown; exit 1

(* Treat anonymous arguments as input FILEs or OCAMLC_OPTIONS *)
let anon_fun arg = match Filename.extension arg with
  | ".ml"  -> ml  := true; input_files := arg :: !input_files
  | ".mli" -> mli := true; input_files := arg :: !input_files
  | ".cmo" -> cmo := true; input_files := arg :: !input_files
  | ".asm" -> asm := true; input_files := arg :: !input_files
  | _ -> ocamlc_opts := arg :: !ocamlc_opts

(* Treat all options following '--' as ACME_OPTIONS *)
let rest_all args = acme_opts := !acme_opts @ args

(* -where, -ocamlc, -acme, -version: the early bird gets the worm. *)
let show info () = match !show_opt with
  | None -> show_opt := Some info
  | _ -> ()

(* Usage message *)
let usage =
  let me = Sys.argv.(0) in
  Printf.sprintf
    ("Usage:\n\
      %s [-o outfile] [OPTIONS] [OCAMLC_OPTS] FILE... [-- [ACME_OPTS]]\n\
      %s -c [OCAMLC_OPTS] FILE...\n\
      %s -where|-ocamlc|-acme|-version\n\
      \n\
      Compile and links the given FILEs into a standalone %s executable file\n\
      for Commodore 64 computers. See also the %s(1) man page.\n\
      FILE type is determined by extension:\n\
     \  .ml, .mli:  OCaml source code;\n\
     \  .cmo, .cma: OCaml compiled bytecode and libraries;\n\
     \  .c, .o:     C source and object code;\n\
     \  .asm:       ACME assembly source code.\n\
      Other arguments are added to OCAMLC_OPTS and passed to ocamlc;\n\
      arguments past -- are added to ACME_OPTS and passed to acme.\n\
      \n\
      Valid OPTIONS are:")
    me me me
    (match compiler with Native -> "native-code" | Bytecode -> "bytecode")
    (Filename.basename me)

(* prevent specifying an option with argument more than once *)
let seen_opts = ref []
let set_once o r v =
  if List.mem o !seen_opts then
    raise (Arg.Bad
             (Printf.sprintf "the %s option is specified more than once." o))
  else (r := v; seen_opts := o :: !seen_opts)

(* (key * spec * doc) list for Arg.align and Arg.parse *)
let (^+) s1 s2 = s1 ^ "\n" ^ String.make 17 ' ' ^ s2
(* The help of -O: each compiler lists only its own optimizations *)
let o_help =
  "<opt>"
  ^ " Enable the optimization <opt>, or disable it if it begins with"
  ^+ "'no-'; repeatable, processed in order. <opt> is one of:"
  ^+ (match compiler with
      | Native ->
        "  static-init  closures, constants and blocks of the modules built"
        ^+ "               at compile time, in the global data;"
        ^+ "  fast-path    speed-oriented routines in the runtime;"
        ^+ "  direct-call  direct calls to functions known at compile time;"
        ^+ "  fused-instr  fusion of constant operands and compares into the"
        ^+ "               instructions that use them;"
        ^+ "  kdiv-smint   Smallint.div and Smallint.rem by a literal 1..255"
        ^+ "               done inline;"
        ^+ "  inline-hw    C64.Hw peek and poke at a literal address done"
        ^+ "               inline (no call);"
        ^+ "  inline-hwvar C64.Hw peek and poke at an address computed at run"
        ^+ "               time (Mem unsafe_poke, Vic, Sid, Cia1, Cia2) done"
        ^+ "               inline (no call);"
        ^+ "  inline-sm    Smallint.to_int, of_int and to_signed done inline;"
        ^+ "  fused-for    the end of each for loop in one instruction, that"
        ^+ "               works in place on the stack;"
        ^+ "  ccall-direct primitives called with a JSR to their routine,"
        ^+ "               not through the jumptable;"
        ^+ "  fast-sort    a routine of its own for each sort"
        ^+ "               (Array.sort_int, Bytes.sort...);"
        ^+ "  small-sort   the same routines, but only if the program is"
        ^+ "               smaller than with the engine shared by the sorts"
        ^+ "               (fast-sort has priority over it);"
        ^+ "  cmn-growstk  one copy of the code that grows the stack:"
        ^+ "               smaller, slower;"
        ^+ "  cmn-stk2blk  one copy of the code that moves words from the"
        ^+ "               stack into a block (closures, blocks): smaller,"
        ^+ "               slower;"
        ^+ "  cmn-frame    loops for the return and trap frames: smaller,"
        ^+ "               slower;"
        ^+ "  time         the speed optimizations: static-init, fast-path,"
        ^+ "               direct-call, fused-instr, kdiv-smint, inline-hw,"
        ^+ "               inline-hwvar, inline-sm, fused-for, ccall-direct,"
        ^+ "               fast-sort"
        ^+ "               (default);"
        ^+ "  size         those that never enlarge the program:"
        ^+ "               static-init, fused-instr, small-sort, cmn-growstk,"
        ^+ "               cmn-stk2blk, cmn-frame."
      | Bytecode ->
        "  static-init  closures, constants and blocks of the modules built"
        ^+ "               at compile time, in the global data;"
        ^+ "  fast-sort    a routine of its own for each sort"
        ^+ "               (Array.sort_int, Bytes.sort...);"
        ^+ "  small-sort   the same routines, but only if the program is"
        ^+ "               smaller than with the engine shared by the sorts"
        ^+ "               (fast-sort has priority over it);"
        ^+ "  cmn-stk2blk  one copy of the code that moves words from the"
        ^+ "               stack into a block (closures, blocks): smaller,"
        ^+ "               slower;"
        ^+ "  time         the speed optimizations: static-init, fast-sort;"
        ^+ "  size         those that never enlarge the program: static-init,"
        ^+ "               small-sort, cmn-stk2blk (default).")

let speclist = Arg.(
    [("-o", String (set_once "-o" o_arg),
      "<outfile>"
      ^ " Set the output filename; default: the last input FILE name"
      ^+ "with its extension replaced by '.prg'."); 
     ("-c", Set compile_only,
      " Compile only. Run ocamlc with OCAMLC_OPTS on the given FILEs.");
     ("-mem", Int (fun v -> mem_given := true; set_once "-mem" mem_arg v),
      "<address>"
      ^ " Set the maximum available memory address for the executable;"
      ^+ "default: " ^ (Printf.sprintf "%#4x (%5d)." !mem_arg !mem_arg));
     ("-stack", Int (set_once "-stack" stack_arg),
      "<pages>"
      ^ Printf.sprintf
          " Define the stack size, in 256-byte pages; default: %d pages."
          !stack_arg);
     ("-kernal-off", Set kernal_off,
      " Run with the Kernal and BASIC ROMs banked out (RAM in $A000-$BFFF and"
      ^+ "$E000-$FFFF); ROM routines are wrapped. As in bcamlopt.");
     ("-stack-hi", Set stack_hi,
      " Put the stack in $E000-$FFF9 (requires -kernal-off); the heap ends at"
      ^+ "$D000, or at -mem. As in bcamlopt.");
     ("-gc", String (set_once "-gc" gc_arg),
      "<gc_algo>"
      ^ " Select the garbage collector algorithm: 'stop_and_copy' or"
      ^+ "'mark_and_compact' (default).");
     ("-db", String (set_once "-db" db_arg),
      "<dbfile>"
      ^ " Set the pathname for the BreadCaml preprocessor database;"
      ^+ "default: <outfile> with its extension replaced by '.db'.")]
    @[("-O", String (fun s -> o_args := s :: !o_args), o_help)]
    @[("-verbose", Set verbose, " Verbose mode.");
      ("-showmem", Set showmem, " Show information on memory allocation.");
      ("-no-exn-msg", Set no_exn_msg,
       " Do not print uncaught exceptions (the exit code is still 2). As in"
       ^+ "bcamlopt.");
      ("-fix-fmul", Set fix_fmul,
       " Use corrected versions of the BASIC ROM floating point multiply"
       ^+ "(FMULT, which has a bug when a byte of the multiplier is zero) and of"
       ^+ "the ROM routines that use it (EXP, LOG, SIN, COS, TAN, ATN, SQR, ^)."
       ^+ "About 520 bytes more. As in bcamlopt.");
      ("-keep-asm", Set keep_asm,
       " Do not delete the temporary assembly file for acme; print its name.");
      ("-where", Unit (show Where),
       " Show the location of the BreadCaml standard library and exit.");
      ("-ocamlc", Unit (show Ocamlc),
       " Show the location of the OCaml bytecode compiler and exit.");
      ("-acme", Unit (show Acme),
       " Show the location of the ACME cross-assembler and exit.");
      ("-version", Unit (show Version), " Show version and exit.");
      ("--", Rest_all rest_all, "")])

(* Add to ocamlc_opts any options not listed above and not following '--' *)
let rec dyn_add_ocamlc_opts i accu =
  let nargs = Array.length Sys.argv in
  if i = nargs then accu
  else match Sys.argv.(i) with
    | "--" | "-help" | "--help" -> accu
    | opt when opt.[0] = '-' &&
               not (List.exists (fun (o,_,_) -> o = opt) speclist) ->
      let add opt () = ocamlc_opts := opt :: !ocamlc_opts in
      dyn_add_ocamlc_opts (succ i) ((opt, Arg.Unit (add opt), "") :: accu)
    | _ -> dyn_add_ocamlc_opts (succ i) accu

(* Check all arguments according to a checklist *)
let check_args () =
  let missing = List.filter (fun f -> not (Sys.file_exists f)) !input_files in
  let check (cond, err) = if not cond then failwith err in
  let bytecode = (compiler = Bytecode) in
  Optim.profile ~bytecode (if bytecode then Optim.size else Optim.time);
  let o_err =
    List.fold_left (fun err arg -> match err with
        | Some _ -> err
        | None -> Optim.apply ~bytecode arg) None (List.rev !o_args) in
  let checklist =
    let ( ==> ) b1 b2 = (not b1) || b2 in
    [| (* condition, error message if not met *)
      (!input_files <> [],
       "no input file specified.");
      (missing = [],
       (match missing with [_] -> "file '" | _  -> "files '") ^
         String.concat "', '" missing ^ "' not found.");
      (!stack_arg > 0,
       "the -stack option requires an argument greater than 0.");
      (o_err = None,
       match o_err with Some e -> e | None -> "");
      (List.mem !gc_arg ["mark_and_compact"; "stop_and_copy"],
       "the argument to the -gc option is invalid.");
      (!stack_hi ==> !kernal_off,
       "the -stack-hi option requires -kernal-off.");
      (!stack_hi ==> (!stack_arg <= 0x1FFA / 0x100),
       "the -stack option: at most 31 pages with -stack-hi.");
      (0x1000 <= !mem_arg && !mem_arg < 0xD000,
       "the argument to the -mem option is out of range.");
      (!compile_only ==> not !asm,
       ".asm files are not allowed with the -c option.");
      (!compile_only ==> not !cmo,
       ".cmo files are not allowed with the -c option.");
      (!compile_only ==> (!o_arg = ""),
       "the -c and -o options are incompatible.");
      (!compile_only ==> (!ml || !mli),
       "no .ml or .mli files specified.");
      (not !compile_only ==> (!ml || !cmo),
       "no .ml or .cmo files specified.") |] in
  try Array.iter check checklist
  with Failure err ->
    let me = Sys.argv.(0) in
    Printf.eprintf
      "Error: %s\nTry ‘%s -help’ or ‘man %s’ for more info.\n%!" err me me;
    exit 1

(* Main *)
let parse () =
  let specs () = dyn_add_ocamlc_opts 1 speclist in
  Arg.parse (Arg.align (specs ())) anon_fun usage;
  match !show_opt with
  | Some info -> Show info
  | None ->
    check_args ();    
    let last_file = match !input_files with
      | lf :: _ -> Filename.remove_extension lf
      | [] -> assert false in
    ocamlc_opts := List.rev !ocamlc_opts;
    input_files := List.rev !input_files;
    let dbfile = match !db_arg, !o_arg with
      | "", "" -> last_file ^ ".db"
      | "", o_arg -> (Filename.remove_extension o_arg) ^ ".db"
      | _ -> !db_arg in
    let externs, ocamlc_files =
      List.partition (fun f -> Filename.check_suffix f ".asm") !input_files in
    (* [%irq "label"] (C64.Hw.Irq) and [%nmi "label"] (C64.Hw.Nmi) stand for a call of the primitive caml_irq__label,
       and [%overlay "file" ...] (C64.Overlay) for a call of
       caml_overlay__<hex of file>, both generated by export.ml: the host linker
       (ocamlc -custom) wants a definition of every primitive, so we give them
       an empty one. The names are looked for in the .ml files of the command
       line. *)
    let ocamlc_files =
      let irqs = ref [] and ovls = ref [] in
      let scan txt =
        let n = String.length txt in
        let blank c = c = ' ' || c = '\t' || c = '\n' || c = '\r' in
        let word_ok c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c = '_' in
        let file_ok c = word_ok c || c = '.' || c = '-' in
        (* the string literal that follows the extension [%name] at [i] *)
        let literal i len ok =
          let j = ref (i + len) in
          while !j < n && blank txt.[!j] do incr j done;
          if !j < n && txt.[!j] = '"' then begin
            let k = ref (!j + 1) in
            while !k < n && ok txt.[!k] do incr k done;
            if !k < n && txt.[!k] = '"' && !k > !j + 1 then
              Some (String.sub txt (!j + 1) (!k - !j - 1))
            else None
          end else None in
        let add l nm = if not (List.mem nm !l) then l := nm :: !l in
        for i = 0 to n - 6 do
          if String.sub txt i 5 = "[%irq" || String.sub txt i 5 = "[%nmi" then
            Option.iter (add irqs) (literal i 5 word_ok)
          else if i + 9 <= n && String.sub txt i 9 = "[%overlay" then
            Option.iter (add ovls) (literal i 9 file_ok)
        done in
      List.iter (fun f ->
          if Filename.check_suffix f ".ml" then
            try
              let ic = open_in_bin f in
              let txt = really_input_string ic (in_channel_length ic) in
              close_in ic;
              scan txt
            with Sys_error _ -> ()) ocamlc_files;
      if (!irqs = [] && !ovls = []) || !compile_only then ocamlc_files
      else begin
        let c = Filename.temp_file "bcamlirq" ".c" in
        let oc = open_out c in
        List.iter (fun n -> Printf.fprintf oc "void caml_irq__%s(void) {}\n" n) !irqs;
        List.iter (fun f ->
            Printf.fprintf oc "void caml_overlay__%s(void) {}\n"
              (String.concat ""
                 (List.map (fun ch -> Printf.sprintf "%02x" (Char.code ch))
                    (List.of_seq (String.to_seq f))))) !ovls;
        close_out oc;
        at_exit (fun () -> try Sys.remove c with _ -> ());
        ocamlc_files @ [ c ]
      end in
    let ocamlc_cmdline =
      "CAMLLIB=" ^ Filename.quote Config.libdir
      ^ " " ^ Filename.quote Config.ocamlc ^ " -custom"
      ^ (if !compile_only then " -c"       else "")
      ^ (if !verbose      then " -verbose" else "")
      ^ " -ppx " ^ Filename.quote (Config.bindir ^ "/bcamlppx -backend "
                                   ^ (if compiler = Bytecode then "bcamlc"
                                      else "bcamlnat") ^ " " ^ dbfile)
      ^ " " ^ String.concat " " (!ocamlc_opts @
                                   (List.map Filename.quote ocamlc_files)) in
    if !compile_only then
      Compileonly { ocamlc_cmdline; verbose = !verbose }
    else
      let prgfile = if !o_arg = "" then last_file ^ ".prg" else !o_arg in
      let acme_cmdline =
        Filename.quote Config.acme
        ^ " -Dcaml_GC_" ^ String.uppercase_ascii !gc_arg ^ "=1"
        ^ (if compiler = Bytecode      then " -Dcaml_BCAMLC=1"  else "")
        ^ (if !showmem                 then " -Dcaml_SHOWMEM=1" else "")
        ^ (if !no_exn_msg              then " -Dcaml_NO_EXN_MSG=1" else "")
        ^ (if !fix_fmul                then " -Dcaml_FIX_FMUL=1" else "")
        ^ (if !verbose                 then " -v9"              else "")
        ^ " " ^ String.concat " " !acme_opts in
      Fullprocess
        { ocamlc_cmdline; acme_cmdline; prgfile; externs; top_of_mem = !mem_arg;
          stack_pages = !stack_arg; kernal_off = !kernal_off;
          stack_hi = !stack_hi; mem_given = !mem_given; verbose = !verbose;
          keep_asm = !keep_asm }
