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
(* Sys.heap_start/heap_end/stack_start/stack_end/kernal_off: prints the
   (page, offset) pairs in hex and KO or ROM. *)
let p (a, b) = Printf.printf "%02X%02X " a b
let () =
  p Sys.heap_start; p Sys.heap_end; p Sys.stack_start; p Sys.stack_end;
  print_string (if Sys.kernal_off then "KO" else "ROM"); print_newline ()
