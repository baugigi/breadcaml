(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 12-Dec-2026 Piero Furiesi
   
   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.
   
   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

type source =
  | Cia1_a | Cia1_b | Raster | Sprite_bg | Sprite_sprite | Light_pen
  | Cia2_a | Cia2_b

external clear_ : int -> unit = "caml_nonstd_irq_clear"

let code = function
  | Cia1_a -> 0 | Cia1_b -> 1 | Raster -> 2 | Sprite_bg -> 3
  | Sprite_sprite -> 4 | Light_pen -> 5 | Cia2_a -> 6 | Cia2_b -> 7

let clear s = clear_ (code s)
