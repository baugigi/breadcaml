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
(* PPX rewriter for BreadCaml *)

open Ast_mapper

let self = Sys.argv.(0)
let bn_self = Filename.basename self

let usage () =
  Printf.printf
    "%s - The BreadCaml preprocessor.\n\
     Usage:\t%s <db_file> <in_file> <out_file>\n\
     \t%s -nodb <in_file> <out_file>\n\
     \t(each of the first two forms can be preceded by -backend <name>)\n\
     \t%s -d|--dump <db_file>\n\
     \t%s -h|-help|--help\n\
     Read the AST from <in_file>, pre-process it using the <db_file> database\n\
     and save the resulting AST in <out_file>.\n\
     The pre-processing translates the [%%sql \"...\"] statements into the\n\
     expressions that build them with the Sql module, converts the char and\n\
     string literals to PETSCII, renames the polymorphic variants and folds\n\
     the integer constants.\n\
     \n\
     Options:\n\
     \  -d, --dump <db_file>\n\
     \tshow the list of polymorphic variant renamings saved in <db_file>\n\
     \  -nodb\n\
     \tfor bcamlopt: no renaming of the polymorphic variants (its compiler\n\
     \thashes the labels to 15 bits) and no database\n\
     \  -h, -help, --help\n\
     \tprint this message\n"
    bn_self bn_self bn_self bn_self bn_self

(* [nodb]: the compiler hashes the labels of the polymorphic variants to 15
   bits itself (bcamlopt), so they are not renamed *)
let ppx ~nodb _argv =
  let mi = IrqPPX.mapper in
  let mo = OverlayPPX.mapper in
  let mc = CadPPX.mapper in
  let m0 = SqlPPX.mapper in
  let m1 = PolyvarPPX.mapper in
  let m2 = PetsciiPPX.mapper in
  let m3 = ConstFoldPPX.mapper in
  let m1 = if nodb then default_mapper else m1 in
  { default_mapper with
    (* conditional compilation: before everything else *)
    structure = (fun m s -> default_mapper.structure m (CondPPX.structure s));
    signature = (fun m s -> default_mapper.signature m (CondPPX.signature s));
    structure_item = (fun m s -> default_mapper.structure_item m (CondPPX.structure_item s));
    signature_item = (fun m s -> default_mapper.signature_item m (CondPPX.signature_item s));
    expr = (fun mapper expr' ->
        m3.expr m3 (m2.expr m2 (m1.expr m1 (m0.expr m0 (mi.expr mi (mc.expr mc (mo.expr mo expr')))))));
    value_binding = (fun mapper vb ->
        default_mapper.value_binding mapper (CadPPX.value_binding_hook vb));
    pat  = (fun mapper pat'  -> m2.pat  m2 (m1.pat  m1 pat'));
    typ  = (fun mapper typ'  -> m2.typ  m2 (m1.typ  m1 typ')) }

(* Optional first option: -backend NAME (see condPPX.ml); the rest of the
   command line is as before *)
let argv =
  match Array.to_list Sys.argv with
  | self :: "-backend" :: name :: rest ->
    CondPPX.backend := name; Array.of_list (self :: rest)
  | _ -> Sys.argv

let () =
  match argv with
  | [| self; "-nodb"; infile; outfile |] ->
    (* no database: the labels are not renamed *)
    run_main (fun _ -> ppx ~nodb:true [| self; infile; outfile |])
  | [| self; dbfile; infile; outfile |] ->
    let fd = Unix.(openfile dbfile [O_RDWR; O_CREAT] 0o666) in
    Unix.(lockf fd F_LOCK 0);
    begin (* critical section *)
      if Unix.((fstat fd).st_size) > 0 then
        PolyvarPPX.db_load (Unix.in_channel_of_descr fd);
      run_main (fun _ -> ppx ~nodb:false [| self; infile; outfile |]);
      ignore Unix.(lseek fd 0 SEEK_SET);
      Unix.ftruncate fd 0;
      PolyvarPPX.db_save (Unix.out_channel_of_descr fd);
    end; (* critical section *)
    Unix.(lockf fd F_ULOCK 0);
    Unix.close fd
  | [| _; opt; dbfile |] when List.mem opt ["-d"; "--dump"] ->
    Unix.handle_unix_error
      (fun file -> 
         let fd = Unix.(openfile file [O_RDONLY; O_NONBLOCK] 0o666) in
         PolyvarPPX.db_dump (Unix.in_channel_of_descr fd) stdout;
         Unix.close fd)
      dbfile
  | [| _; opt |] when List.mem opt ["-h"; "-help"; "--help"] ->
    usage ();
    exit 0
  | _ ->
    Printf.eprintf
      "Illegal option or argument in command line:\n'%s'\n\n%!"
      (String.concat " " (Array.to_list Sys.argv));
    usage ();
    exit 1
