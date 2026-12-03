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
(* If this file is named 'config.ml' then it has been created by 'make':
   edit 'config.ml.tpl' instead. *)

let header_includes    = ["c64defs.asm"]
let pre_code_includes  = ["depends.asm"; "loader.asm"; "nooverlap.asm";
                          "divide.asm";
                          "codegen.asm"]
let post_code_includes = ["runtime.asm"; "memory_mc.asm"; "memory_sc.asm";
                          "stdlib.asm"]
let trailer_includes   = ["showmem.asm"]

(* Layout of the integers in the constant data: must agree with caml_BE in
   loader.asm (false: 2n+1 little endian; true: tag in the lsb of the first byte) *)
let int_big_endian     = false

(* Auto-generated lines below this point *)

