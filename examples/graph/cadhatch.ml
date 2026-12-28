(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 24-Dec-2026 Piero Furiesi

   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.

   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

(** HATCH of [[%cad]]: parallel lines clipped to an area, computed by the compiler.

    Top left, a ring (the hole stays empty); top right, the union of a circle
    and a rectangle with crossed lines; bottom left, the segment that an arc and
    its chord enclose, horizontal lines 3 pixels apart; bottom middle, a hexagon,
    vertical lines; bottom right, two adjacent rectangles with lines at 45 and
    135 degrees (the lines lie on the multiples of the spacing from the origin,
    so hatches of the same spacing fit together).  HATCH does not draw the
    boundary: the shapes are drawn by their own commands.  Each line is one
    segment of the scene (9 bytes in the arena, so 210 of them end well before the bitmap at $A000);
    the compiler prints the total.
    The picture stays on the screen until a key is pressed.

    Build (hires bank 2, so the stack is below $8000):
      bcamlopt -O size -mem 0x7FFF -lib c64 -o cadhatch.prg cadhatch.ml
      bcamlnat -O size -mem 0x7FFF -o cadhatch.prg c64lib.cma cadhatch.ml
      bcamlc   -mem 0x7FFF -o cadhatch.prg c64lib.cma cadhatch.ml *)

open C64
module V = Vec
module M = Vec.Mat

let () = V.init ~page:0x90 ~off:0 ~segments:210

let () =
  (* a ring *)
  let big = [%cad "HIDDEN CIRCLE 60,55 42"] in
  let hole = [%cad "HIDDEN CIRCLE 60,55 16"] in
  let ring = [%cad "SUBTRACT :e big :e hole"] in
  ignore [%cad "HATCH :e ring ANGLE 45 SPACING 4"];
  (* the union of a circle and a rectangle, crossed lines *)
  let c = [%cad "HIDDEN CIRCLE 195,55 32"] in
  let r = [%cad "HIDDEN RECTANGLE 205,35 255,70"] in
  let u = [%cad "UNION :e c :e r"] in
  ignore [%cad "HATCH :e u ANGLE 45 SPACING 6 CROSS"];
  (* the area between an arc and its chord *)
  let arc = [%cad "HIDDEN ARC 10,190 50,145 90,190"] in
  let chord = [%cad "HIDDEN LINE 10,190 90,190"] in
  let seg = [%cad "BOUNDARY 50,170 IN :e arc :e chord"] in
  ignore [%cad "HATCH :e seg ANGLE 0 SPACING 3"];
  (* a hexagon *)
  let hex = [%cad "POLYGON 6 150,150 38"] in
  ignore [%cad "HATCH :e hex ANGLE 90 SPACING 5"];
  (* two rectangles side by side *)
  let r1 = [%cad "RECTANGLE 205,115 245,190"] in
  let r2 = [%cad "RECTANGLE 245,115 305,190"] in
  ignore [%cad "HATCH :e r1 ANGLE 45 SPACING 5"];
  ignore [%cad "HATCH :e r2 ANGLE 135 SPACING 5"];
  ignore (big, hole, c, r, arc, chord, r1, r2, hex, ring, u, seg)

let () =
  Gfx.init (Gfx.BmapA000 Gfx.Scr0000);
  Gfx.colors ~ink:1 ~paper:0;
  Gfx.clear (); Gfx.pen 1;
  let m = M.create () in
  M.identity m;
  ignore (V.draw m ());
  while Key.get () = '\000' do () done;
  Gfx.exit ()
