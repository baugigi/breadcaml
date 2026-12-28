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

(** Regions of [[%cad]]: UNION, INTERSECT, SUBTRACT and BOUNDARY.

    All the operands are HIDDEN: only the results are drawn, so the picture
    shows what each command makes.  Top row: the union of a circle and a
    rectangle, the lens common to two circles, a ring (a circle minus a smaller
    one: two loops, the inner one is a hole).  Bottom row: the circular segment
    that an arc and its chord enclose, and the cell that two vertical lines
    cut out of a circle (BOUNDARY with a point inside it).  The compiler computes
    all of it; the program only has the segments.  The picture stays on the
    screen until a key is pressed.

    Build (hires bank 2, so the stack is below $8000):
      bcamlopt -O size -mem 0x7FFF -lib c64 -o cadregions.prg cadregions.ml
      bcamlnat -O size -mem 0x7FFF -o cadregions.prg c64lib.cma cadregions.ml
      bcamlc   -mem 0x7FFF -o cadregions.prg c64lib.cma cadregions.ml *)

open C64
module V = Vec
module M = Vec.Mat

let () = V.init ~page:0x90 ~off:0 ~segments:250

let () =
  (* union of a circle and a rectangle *)
  let c1 = [%cad "HIDDEN CIRCLE 45,45 30"] in
  let r1 = [%cad "HIDDEN RECTANGLE 55,30 100,65"] in
  ignore [%cad "UNION :e c1 :e r1"];
  (* the lens common to two circles *)
  let c2 = [%cad "HIDDEN CIRCLE 150,45 30"] in
  let c3 = [%cad "HIDDEN CIRCLE 185,45 30"] in
  ignore [%cad "INTERSECT :e c2 :e c3"];
  (* a ring *)
  let c4 = [%cad "HIDDEN CIRCLE 270,45 32"] in
  let c5 = [%cad "HIDDEN CIRCLE 270,45 14"] in
  ignore [%cad "SUBTRACT :e c4 :e c5"];
  (* the segment between an arc and its chord: any point inside will do *)
  let arc = [%cad "HIDDEN ARC 20,170 70,120 120,170"] in
  let chord = [%cad "HIDDEN LINE 20,170 120,170"] in
  ignore [%cad "BOUNDARY 70,150 IN :e arc :e chord"];
  (* the cell of a circle between two lines that cross it *)
  let c6 = [%cad "HIDDEN CIRCLE 220,145 42"] in
  let l1 = [%cad "HIDDEN LINE 200,90 200,200"] in
  let l2 = [%cad "HIDDEN LINE 240,90 240,200"] in
  ignore [%cad "BOUNDARY 220,145 IN :e c6 :e l1 :e l2"];
  ignore (c1, r1, c2, c3, c4, c5, arc, chord, c6, l1, l2)

let () =
  Gfx.init (Gfx.BmapA000 Gfx.Scr0000);
  Gfx.colors ~ink:1 ~paper:0;
  Gfx.clear (); Gfx.pen 1;
  let m = M.create () in
  M.identity m;
  ignore (V.draw m ());
  while Key.get () = '\000' do () done;
  Gfx.exit ()
