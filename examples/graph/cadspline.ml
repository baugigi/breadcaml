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

(** B-splines with [[%cad "SPLINE ..."]].

    An open spline and a closed one, each with the polygon of its control
    points (the curve does not pass through them, except through the first
    and the last of an open spline).  The compiler computes the uniform cubic
    B-spline and flattens it into segments: the program only contains the calls
    of [Vec.add].  The picture stays on the screen until a key is pressed.

    Build (hires bank 2, so the stack is below $8000):
      bcamlopt -O size -mem 0x7FFF -lib c64 -o cadspline.prg cadspline.ml
      bcamlnat -O size -mem 0x7FFF -o cadspline.prg c64lib.cma cadspline.ml
      bcamlc   -mem 0x7FFF -o cadspline.prg c64lib.cma cadspline.ml *)

open C64
module V = Vec
module M = Vec.Mat

(* The arena must exist before the first command runs *)
let () = V.init ~page:0x90 ~off:0 ~segments:128

let () =
  (* an open spline, and its control polygon *)
  ignore [%cad "LINE 10,150 40,30 100,160 160,30 220,150 290,60"];
  ignore [%cad "SPLINE 10,150 40,30 100,160 160,30 220,150 290,60"];
  (* a closed one *)
  ignore [%cad "LINE 250,110 270,150 210,190 170,160 150,110 190,80 CLOSE"];
  ignore [%cad "SPLINE 250,110 270,150 210,190 170,160 150,110 190,80 CLOSE"]

let () =
  Gfx.init (Gfx.BmapA000 Gfx.Scr0000);
  Gfx.colors ~ink:1 ~paper:0;                     (* white on black *)
  Gfx.clear (); Gfx.pen 1;
  let m = M.create () in
  M.identity m;
  ignore (V.draw m ());
  while Key.get () = '\000' do () done;
  Gfx.exit ()
