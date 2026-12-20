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
(* Show info *)
let show = function
  | Cmdline.Where ->  print_endline Config.libdir
  | Cmdline.Ocamlc -> print_endline Config.ocamlc
  | Cmdline.Acme ->   print_endline Config.acme
  | Cmdline.Version ->
    let comp_desc = match Filename.basename Sys.argv.(0) with
      | "bcamlnat" -> "native code"
      | "bcamlc"   -> "bytecode"
      | _ -> failwith "unknown compiler!" in
    Printf.printf
      "The OCaml %s compiler for the Commodore C64, version %s\n%!"
      comp_desc Config.version

(* Sys.command wrapper *)
let sys_command ~verbose ~command =
  if verbose then
    Printf.printf "BreadCaml> Executing: '%s'\n%!" command;
  match Sys.command command with
  | 0 -> ()
  | n -> Printf.eprintf
           "BreadCaml> Error: '%s' exited with status code %u.\n%!" command n;
    raise Exit

(* Sys.remove wrapper *)
let sys_remove file =
  try Sys.remove file
  with _ -> Printf.printf "BreadCaml> Warning: file '%s' not removed\n%!" file

(* Run ocamlc *)
let ocamlc ?bytefile ~verbose cmdline =
  match bytefile with
  | None ->
    sys_command ~verbose ~command:cmdline
  | Some file ->
    sys_command ~verbose ~command:(cmdline ^ " -o " ^  Filename.quote file)

(* Run acme *)
let acme ~verbose ~asmfile cmdline =
  sys_command ~verbose ~command:(cmdline ^ " " ^ Filename.quote asmfile)


(* Code overlays (see Overlay).  The assembly has the overlays after all the
   rest, assembled for the area; bcamlc runs acme twice (the first time to
   know the size of the largest overlay, which is the size of the area), reads
   from the symbol list where each overlay is in the PRG, writes each one in
   a file of its own (a PRG that loads at the address of the area) and cuts
   the PRG before the first. *)
let read_symbols file =
  let tbl = Hashtbl.create 64 in
  let ic = open_in file in
  (try
     while true do
       let l = input_line ic in
       (try Scanf.sscanf l " %[^ \t] = $%x" (fun n v -> Hashtbl.replace tbl n v)
        with _ -> ())
     done
   with End_of_file -> ());
  close_in ic;
  tbl

let sym tbl name =
  try Hashtbl.find tbl name
  with Not_found -> failwith ("symbol not found: " ^ name)

let overlays_build ~verbose ~asmfile ~acme_cmdline ~prgfile files =
  let symfile = Filename.temp_file ~temp_dir:"." prgfile ".sym~" in
  let run extra =
    acme ~asmfile ~verbose (acme_cmdline ^ " -l " ^ Filename.quote symfile ^ extra);
    read_symbols symfile in
  let len tbl k = sym tbl (Printf.sprintf "caml_ovl%d_len" k) in
  let tbl = run "" in                              (* 1st pass: the sizes *)
  let size = List.fold_left max 0 (List.mapi (fun k _ -> len tbl k) files) in
  let area = sym tbl "caml_ovl_area" in
  let read_prg () =
    let ic = open_in_bin prgfile in
    let b = really_input_string ic (in_channel_length ic) in
    close_in ic; b in
  let dir = Filename.dirname prgfile in
  (* one assembly per overlay, which is the last one in the area: the code
     is then in the PRG, at the address of the area; the PRG of the last
     assembly stays *)
  List.iteri (fun k file ->
      let tbl = run (Printf.sprintf " -Dcaml_OVL_SIZE=%d -Dcaml_OVL_LAST=%d" size k) in
      let prg = read_prg () in
      let load = Char.code prg.[0] + 256 * Char.code prg.[1] in
      let l = len tbl k in
      let oc = open_out_bin (Filename.concat dir file) in
      output_char oc (Char.chr (area land 255));
      output_char oc (Char.chr (area lsr 8));
      output_string oc (String.sub prg (2 + area - load) l);
      close_out oc;
      Printf.printf "BreadCaml> overlay %s: %d bytes\n%!" file l) files;
  Printf.printf "BreadCaml> overlay area: $%04X-$%04X (%d bytes)\n%!"
    area (area + size - 1) size;
  sys_remove symfile

(* Main *)
let () = match Cmdline.parse () with
  | Show info -> show info
  | Compileonly { ocamlc_cmdline; verbose } ->
    ocamlc ocamlc_cmdline ~verbose
  | Fullprocess { ocamlc_cmdline; acme_cmdline; prgfile;
                  top_of_mem; stack_pages; kernal_off; stack_hi; mem_given; externs; verbose; keep_asm } ->
    let asmfile  = Filename.temp_file ~temp_dir:"." prgfile ".asm~" in
    let bytefile = Filename.temp_file ~temp_dir:"." prgfile ".bc~" in
    let rm files = List.iter sys_remove files in
    let rm_all () = rm (if keep_asm then [bytefile] else [asmfile; bytefile]) in
    if keep_asm then Printf.printf "%s\n%!" asmfile;
    try 
      ocamlc ~bytefile ~verbose ocamlc_cmdline;
      let overlays =
        Export.export
          ~bytefile ~asmfile ~stack_pages ~top_of_mem ~kernal_off ~stack_hi ~mem_given ~prgfile ~externs in
      if verbose then sys_command ~verbose ~command:("cat '" ^ asmfile ^ "'");
      if overlays = [] then acme ~asmfile ~verbose acme_cmdline
      else overlays_build ~verbose ~asmfile ~acme_cmdline ~prgfile overlays;
      rm_all ()
    with
    | Failure msg ->
      Printf.eprintf "BreadCaml> Error: %s\n%!" msg;
      rm_all ();
      exit 1
    | Sys_error err ->
      Printf.eprintf "BreadCaml> Sys_error: %s\n%!" err;
      rm_all ();
      exit 1
    | Exit ->
      rm_all ();
      exit 1
