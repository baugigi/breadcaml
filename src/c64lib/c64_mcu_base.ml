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

(* Helpers shared by the units of the submodules of C64_mcu *)

module Hw = C64_hw

let bad s = invalid_arg ("C64.Mcu." ^ s)
let pal () = Hw.Mem.peek_view 0x2A6 <> 0
let chk_pb f p = if p < 0 || p > 7 then bad (f ^ ": pin")

(* inverse; may exceed 16383 for c > 16140 (PAL): callers clamp *)
let us_of_cycles c =
  if pal () then c + (c lsr 6) else c - (c lsr 5) + (c lsr 7)
