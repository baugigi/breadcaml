(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 23-Dec-2026 Piero Furiesi

   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.

   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

(** Copies of entities with [[%cad]]: COPY, ROTATE, SCALE, MIRROR and the two
    ARRAY forms.

    The small rectangle and the arc are HIDDEN models: they are never drawn,
    so the arrays do not draw them twice (an array also has the position of
    the model).  Rotations and polar angles are counterclockwise on the screen,
    like the angle of ARC.  The picture stays on the screen until a key is
    pressed.

    Build (hires bank 2, so the stack is below $8000):
      bcamlopt -O size -mem 0x7FFF -lib c64 -o cadcopies.prg cadcopies.ml
      bcamlnat -O size -mem 0x7FFF -o cadcopies.prg c64lib.cma cadcopies.ml
      bcamlc   -mem 0x7FFF -o cadcopies.prg c64lib.cma cadcopies.ml *)

open C64
module V = Vec
module M = Vec.Mat

let () = V.init ~page:0x90 ~off:0 ~segments:250

let () =
  (* a model cell, HIDDEN: the array draws it at its first position *)
  let cell = [%cad "HIDDEN RECTANGLE 10,10 26,22"] in
  ignore [%cad "ARRAY R :e cell 3 3 30,24"];
  (* the axis of a mirror, and the mirror image of the model at its right *)
  ignore [%cad "LINE 160,10 160,190"];
  ignore [%cad "MIRROR :e cell 160,0 160,1"];
  (* an arc, the same arc turned half a turn about its centre, and its mirror
     image; the angles are counterclockwise on the screen *)
  let hook = [%cad "ARC C 60,150 S 90,150 A 120"] in
  ignore [%cad "ROTATE :e hook ABOUT 60,150 180"];
  ignore [%cad "MIRROR :e hook 160,0 160,1"];
  (* a flower: an HIDDEN ellipse copied six times around the centre, and the
     same ellipse made bigger (SCALE draws a new one, the model stays) *)
  let petal = [%cad "HIDDEN ELLIPSE 250,50 275,50 7"] in
  ignore [%cad "ARRAY P :e petal 250,50 6 360"];
  ignore [%cad "SCALE :e petal ABOUT 250,50 1.6"];
  (* COPY from a point to a point: the second corner of the model to (110,100) *)
  ignore [%cad "COPY :e cell FROM 26,22 TO 110,100"];
  ignore (cell, hook, petal)

let () =
  Gfx.init (Gfx.BmapA000 Gfx.Scr0000);
  Gfx.colors ~ink:1 ~paper:0;
  Gfx.clear (); Gfx.pen 1;
  let m = M.create () in
  M.identity m;
  ignore (V.draw m ());
  while Key.get () = '\000' do () done;
  Gfx.exit ()
