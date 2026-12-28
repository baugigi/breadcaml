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

(** Vector graphics: a rotating figure (C64.Vec) and the speed of its primitives.

    The scene is a 16-gon and a star (every fifth vertex), 32 segments in a RAM
    arena at $9000.  Frame f draws the figure with a view matrix that rotates
    about the centre of the screen by 3*f degrees (the figure itself is never
    changed).  After 60 frames the program leaves the bitmap and prints the
    time of each primitive, measured with the jiffy clock ($A1-$A2, 1/50 s on
    PAL).

    Build (hires bank 2, so the stack is below $8000):
      bcamlopt -O size -mem 0x7FFF -lib c64 -o vecdemo.prg vecdemo.ml
      bcamlnat -O size -mem 0x7FFF -o vecdemo.prg c64lib.cma vecdemo.ml
      bcamlc   -mem 0x7FFF -o vecdemo.prg c64lib.cma vecdemo.ml *)

open C64
module V = Vec
module M = Vec.Mat

let n = 16
let cx = 160 and cy = 100
let vx = [| 90; 83; 64; 34; 0; -34; -64; -83; -90; -83; -64; -34; 0; 34; 64; 83 |]
let vy = [| 0; 34; 64; 83; 90; 83; 64; 34; 0; -34; -64; -83; -90; -83; -64; -34 |]

let build () =
  V.init ~page:0x90 ~off:0 ~segments:64;
  for k = 0 to n - 1 do
    let j = (k + 1) mod n and s = (k + 5) mod n in
    ignore (V.add (cx + vx.(k)) (cy + vy.(k)) (cx + vx.(j)) (cy + vy.(j)));
    ignore (V.add (cx + vx.(k)) (cy + vy.(k)) (cx + vx.(s)) (cy + vy.(s)))
  done

(* jiffy clock: $A1 (high, < 64 here) and $A2 (low) *)
let now () = Hw.Mem.peek 0xA1 * 256 + Hw.Mem.peek 0xA2
let report what reps t0 =
  let dt = now () - t0 in
  print_string what; print_string ": "; print_int dt;
  print_string " jiffies / "; print_int reps; print_newline ()

(* Gfx.init selects the bitmap mode but initializes neither the bitmap nor the
   screen matrix, which in hires mode holds the colors of the pixels
   ((ink lsl 4) lor paper): without [Gfx.colors] they are whatever was in
   RAM (the power-on pattern, typically). *)
let graphics () =
  Gfx.init (Gfx.BmapA000 Gfx.Scr0000);
  Gfx.colors ~ink:1 ~paper:0;                     (* white on black *)
  Gfx.clear (); Gfx.pen 1

let () =
  build ();
  let m = M.create () in
  graphics ();
  for f = 0 to 59 do
    Gfx.clear ();
    M.identity m; M.rotate_about m (f * 3) cx cy;
    ignore (V.draw m ())
  done;
  Gfx.exit ();
  print_string "segments: "; print_int (V.count ()); print_newline ();
  (* the matrix is the same as the last frame: only the cost of each step *)
  let t0 = now () in
  for _ = 1 to 100 do M.identity m; M.rotate_about m 30 cx cy done;
  report "rotate_about" 100 t0;
  let t0 = now () in
  for _ = 1 to 100 do V.transform m () done;
  report "transform 32 seg" 100 t0;
  graphics ();
  let t0 = now () in
  for _ = 1 to 20 do ignore (V.draw m ()) done;
  let dt = now () - t0 in
  Gfx.exit ();
  print_string "draw 32 seg: "; print_int dt; print_string " jiffies / 20";
  print_newline ();
  (* sparse matrices: coefficients 0 and +-1.0 need no multiplication *)
  M.translate m 1 1;
  let t0 = now () in
  for _ = 1 to 100 do V.transform m () done;
  report "transform, translation" 100 t0;
  M.rotate m 90;
  let t0 = now () in
  for _ = 1 to 100 do V.transform m () done;
  report "transform, quarter turn" 100 t0;
  graphics ();
  M.translate m 1 1;
  let t0 = now () in
  for _ = 1 to 20 do ignore (V.draw m ()) done;
  let dt = now () - t0 in
  Gfx.exit ();
  print_string "draw, translation: "; print_int dt; print_string " jiffies / 20";
  print_newline ()
