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

(* Code overlays: see c64_overlay.mli.  The code of an overlay is a block of
   the program assembled for the overlay area (!pseudopc) and saved by bcamlc
   in a file of its own, a PRG whose load address is the one of the area: the
   Kernal LOAD with secondary address 1 puts it where it must be.  The program
   itself is the orchestrator: an overlay never calls another one, so there is
   nothing to restore when an overlay returns, and nothing of the stack or of
   the heap refers to the code of an overlay but the descriptor of the overlay
   itself (its code pointer is a constant, outside the heap, as that of any
   other function). *)

module Hw = C64_hw
module Disk = C64_disk

exception Error of string

type t = { file : string; run : unit -> unit }

let make file run = { file; run }

(* Never matches a descriptor: nothing is loaded. *)
let none = { file = ""; run = (fun () -> ()) }

let resident = ref none
let busy = ref false

let load o =
  resident := none;               (* the area is dirty if the load fails *)
  let e = Hw.Kernal.load_at !Disk.default_device 1 o.file 0 0 in
  if e <> 0 then raise (Error ("load " ^ o.file ^ ": Kernal error " ^ string_of_int e));
  let st = Hw.Kernal.readst () in
  if st land 0xBF <> 0 then
    raise (Error ("load " ^ o.file ^ ": status " ^ string_of_int st));
  resident := o

let call o =
  if !busy then
    raise (Error "an overlay cannot call another one");
  if !resident != o then load o;
  busy := true;
  (try o.run () with e -> busy := false; raise e);
  busy := false

let is_resident o = !resident == o

let forget () = resident := none
