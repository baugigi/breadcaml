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

(* The submodule [Cia] of [C64_hw], in a unit of its own: [C64_hw.Cia] is an alias of it, so
   that a program that does not use it does not link it. *)

let pra = 0 and prb = 1 and ddra = 2 and ddrb = 3 and talo = 4
and tahi = 5 and tblo = 6 and tbhi = 7 and tod10 = 8 and todsec = 9
and todmin = 10 and todhr = 11 and sdr = 12 and icr = 13 and cra = 14
and crb = 15
