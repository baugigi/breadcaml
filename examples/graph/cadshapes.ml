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

(** Ready-made shapes of [[%cad]]: RECTANGLE (also with rounded corners), POLYGON,
    ELLIPSE, and a HIDDEN construction circle.

    The circle in the middle is never drawn: it only gives its quadrant points
    to the two lines of the cross and the circle in which the octagon is
    inscribed.  The compiler prints the number of segments that the program adds
    to the scene.  The picture stays on the screen until a key is pressed.

    Build (hires bank 2, so the stack is below $8000):
      bcamlopt -O size -mem 0x7FFF -lib c64 -o cadshapes.prg cadshapes.ml
      bcamlnat -O size -mem 0x7FFF -o cadshapes.prg c64lib.cma cadshapes.ml
      bcamlc   -mem 0x7FFF -o cadshapes.prg c64lib.cma cadshapes.ml *)

open C64
module V = Vec
module M = Vec.Mat

(* The arena must exist before the first command runs *)
let () = V.init ~page:0x90 ~off:0 ~segments:200

let () =
  ignore [%cad "RECTANGLE 5,5 315,195"];
  ignore [%cad "RECTANGLE 20,20 100,70 R 12"];
  ignore [%cad "ELLIPSE 60,150 100,150 18"];
  ignore [%cad "POLYGON 5 EDGE 230,90 270,90"];
  ignore [%cad "POLYGON 6 270,150 25 C ANGLE 15"];
  let guide = [%cad "HIDDEN CIRCLE 160,100 40"] in
  ignore [%cad "POLYGON 8 160,100 40"];
  ignore [%cad "LINE QUA(:e guide,0) QUA(:e guide,2)"];
  ignore [%cad "LINE QUA(:e guide,1) QUA(:e guide,3)"];
  ignore guide

let () =
  Gfx.init (Gfx.BmapA000 Gfx.Scr0000);
  Gfx.colors ~ink:1 ~paper:0;                     (* white on black *)
  Gfx.clear (); Gfx.pen 1;
  let m = M.create () in
  M.identity m;
  ignore (V.draw m ());
  while Key.get () = '\000' do () done;
  Gfx.exit ()
