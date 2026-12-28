(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 17-Dec-2026 Piero Furiesi
   
   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.
   
   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

(** A fan of 28 lines that rotates about the centre of the screen until a key is
    pressed.

    Every line is a [[%cad "LINE x1,y1 x2,y2"]] command of C64.Vec: the compiler
    reads the text and the program only contains the calls of [Vec.add] with the
    coordinates already computed (no parser, no geometry at run time).  The 28
    lines have the ends on two rails whose spacing grows by 9% from one line to
    the next (a perspective effect); the coordinates were computed once, with
    the rails (15,880)-(265,1240) and (485,60)-(1280,495) of the model scaled by
    0.11 and centred at (160,100).  The frame draws the scene through a rotation
    matrix; the scene itself is never changed.

    Build (hires bank 2, so the stack is below $8000):
      bcamlopt -O size -mem 0x7FFF -lib c64 -o cadfan.prg cadfan.ml
      bcamlnat -O size -mem 0x7FFF -o cadfan.prg c64lib.cma cadfan.ml
      bcamlc   -mem 0x7FFF -o cadfan.prg c64lib.cma cadfan.ml *)

open C64
module V = Vec
module M = Vec.Mat

let cx = 160 and cy = 100

(* The arena must exist before the first command runs *)
let () = V.init ~page:0x90 ~off:0 ~segments:32

let () =
  ignore [%cad "LINE 90,125 142,35"];
  ignore [%cad "LINE 91,126 143,36"];
  ignore [%cad "LINE 91,126 144,36"];
  ignore [%cad "LINE 91,127 145,37"];
  ignore [%cad "LINE 92,127 146,37"];
  ignore [%cad "LINE 92,128 147,38"];
  ignore [%cad "LINE 92,128 149,39"];
  ignore [%cad "LINE 93,129 150,39"];
  ignore [%cad "LINE 93,130 152,40"];
  ignore [%cad "LINE 94,130 153,41"];
  ignore [%cad "LINE 95,131 155,42"];
  ignore [%cad "LINE 95,132 157,43"];
  ignore [%cad "LINE 96,133 159,44"];
  ignore [%cad "LINE 97,134 162,46"];
  ignore [%cad "LINE 97,135 164,47"];
  ignore [%cad "LINE 98,137 167,49"];
  ignore [%cad "LINE 99,138 170,50"];
  ignore [%cad "LINE 100,140 174,52"];
  ignore [%cad "LINE 102,141 177,54"];
  ignore [%cad "LINE 103,143 181,57"];
  ignore [%cad "LINE 104,145 186,59"];
  ignore [%cad "LINE 106,147 191,62"];
  ignore [%cad "LINE 107,150 196,64"];
  ignore [%cad "LINE 109,152 201,67"];
  ignore [%cad "LINE 111,155 208,71"];
  ignore [%cad "LINE 113,158 214,75"];
  ignore [%cad "LINE 115,161 222,79"];
  ignore [%cad "LINE 118,165 230,83"]

let () =
  Gfx.init (Gfx.BmapA000 Gfx.Scr0000);
  Gfx.colors ~ink:1 ~paper:0;                     (* white on black *)
  Gfx.clear (); Gfx.pen 1;
  let m = M.create () in
  let a = ref 0 in
  while Key.get () = '\000' do
    Gfx.clear ();
    M.identity m; M.rotate_about m !a cx cy;
    ignore (V.draw m ());
    a := (!a + 3) mod 360
  done;
  Gfx.exit ()
