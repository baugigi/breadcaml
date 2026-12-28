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

(** Arcs, circles and the object snaps CEN, QUA and TAN of [[%cad]].

    A circle with its two tangents from an outside point and its quadrant
    cross; an arc of 90 degrees with its chord and the radius to its end; a
    circle through three points, with its upper half as an arc, the tangents
    to the arc and to the circle from a point and the radius to the middle of
    the arc.  The compiler flattens the arcs into segments and computes every
    point: the program only contains the calls of [Vec.add].  The picture stays
    on the screen until a key is pressed.

    Build (hires bank 2, so the stack is below $8000):
      bcamlopt -O size -mem 0x7FFF -lib c64 -o cadarcs.prg cadarcs.ml
      bcamlnat -O size -mem 0x7FFF -o cadarcs.prg c64lib.cma cadarcs.ml
      bcamlc   -mem 0x7FFF -o cadarcs.prg c64lib.cma cadarcs.ml *)

open C64
module V = Vec
module M = Vec.Mat

(* The arena must exist before the first command runs *)
let () = V.init ~page:0x90 ~off:0 ~segments:160

let () =
  let c1 = [%cad "CIRCLE 90,100 45"] in
  (* the two tangents from a point outside the circle *)
  ignore [%cad "LINE 270,100 TAN(:e c1,0)"];
  ignore [%cad "LINE 270,100 TAN(:e c1,1)"];
  (* the quadrant points: right, down, left, up *)
  ignore [%cad "LINE QUA(:e c1,0) QUA(:e c1,2)"];
  ignore [%cad "LINE QUA(:e c1,1) QUA(:e c1,3)"];
  (* an arc from the right of the circle to the top, centre on the circle's *)
  let a1 = [%cad "ARC C 90,100 S 165,100 A 90"] in
  ignore [%cad "LINE CEN(:e a1) END(:e a1,1)"];
  ignore [%cad "LINE END(:e a1,0) END(:e a1,1)"];
  (* a circle through three points, its upper half as an arc, the tangents from
     the point (40,190) (the second one touches the lower half: the circle) and
     the radius to the middle of the arc *)
  let c2 = [%cad "CIRCLE 3P 165,160 200,125 235,160"] in
  let a2 = [%cad "ARC 165,160 200,125 235,160"] in
  ignore [%cad "LINE 40,190 TAN(:e a2,0)"];
  ignore [%cad "LINE 40,190 TAN(:e c2,1)"];
  ignore [%cad "LINE CEN(:e c2) MID(:e a2)"];
  ignore a1; ignore a2; ignore c1; ignore c2

let () =
  Gfx.init (Gfx.BmapA000 Gfx.Scr0000);
  Gfx.colors ~ink:1 ~paper:0;                     (* white on black *)
  Gfx.clear (); Gfx.pen 1;
  let m = M.create () in
  M.identity m;
  ignore (V.draw m ());
  while Key.get () = '\000' do () done;
  Gfx.exit ()
