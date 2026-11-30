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
(* erf, erfc primitives (caml_erf_float, caml_erfc_float) against reference
   values: absolute error < 2e-7 for erf, relative error < 3e-7 for erfc. *)
external erf : float -> float = "caml_erf_float" "caml_erf" [@@unboxed] [@@noalloc]
external erfc : float -> float = "caml_erfc_float" "caml_erfc" [@@unboxed] [@@noalloc]

let bad = ref 0
let chk name ok = if not ok then begin incr bad; print_string "FAIL "; print_string name; print_newline () end

let tab = [
  (0.0, 0.0, 1.0);
  (0.001, 0.0011283787909692365, 0.9988716212090307);
  (-0.001, -0.0011283787909692365, 1.0011283787909693);
  (0.1, 0.1124629160182849, 0.8875370839817152);
  (0.25, 0.2763263901682369, 0.7236736098317631);
  (0.4, 0.42839235504666845, 0.5716076449533315);
  (0.49, 0.511668261188523, 0.4883317388114769);
  (0.5, 0.5204998778130465, 0.4795001221869535);
  (0.51, 0.5292436198411704, 0.4707563801588296);
  (0.75, 0.7111556336535151, 0.28884436634648486);
  (1., 0.8427007929497149, 0.15729920705028513);
  (1.5, 0.9661051464753108, 0.033894853524689274);
  (2., 0.9953222650189527, 0.004677734981047265);
  (2.5, 0.999593047982555, 0.0004069520174449589);
  (3., 0.9999779095030014, 2.2090496998585438e-05);
  (4., 0.9999999845827421, 1.541725790028002e-08);
  (5., 0.9999999999984626, 1.5374597944280351e-12);
  (6., 1.0, 2.1519736712498916e-17);
  (7., 1.0, 4.183825607779414e-23);
  (7.9, 1.0, 5.572718056952545e-29);
  (8., 1.0, 1.1224297172982928e-29);
  (9., 1.0, 4.13703174651381e-37);
  (9.4, 1.0, 2.5212336392626993e-40);
  (10., 1.0, 2.088487583762545e-45);
  (12., 1.0, 1.3562611692059042e-64);
  (15.9, 1.0, 5.690956171169624e-112);
  (16., 1.0, 2.3284857515715308e-113);
  (20., 1.0, 5.3958656116079005e-176);
  (100000.0, 1.0, 0.0);
  (1e+30, 1.0, 0.0);
  (-0.3, -0.3286267594591274, 1.3286267594591274);
  (-0.5, -0.5204998778130465, 1.5204998778130465);
  (-1., -0.8427007929497149, 1.842700792949715);
  (-2., -0.9953222650189527, 1.9953222650189528);
  (-3., -0.9999779095030014, 1.9999779095030015);
  (-5., -0.9999999999984626, 1.9999999999984626);
  (-6., -1.0, 2.0);
  (-7.9, -1.0, 2.0);
  (-8., -1.0, 2.0);
  (-9., -1.0, 2.0);
  (-100000.0, -1.0, 2.0);
  (-1e+30, -1.0, 2.0) ]

let () =
  List.iter (fun (x, e, c) ->
    let nm = string_of_float x in
    chk ("erf " ^ nm) (Float.abs (erf x -. e) < 2e-7);
    chk ("erfc " ^ nm) (Float.abs (erfc x -. c) <= 3e-7 *. c +. 1e-38)) tab;
  chk "erf inf" (erf infinity = 1.0);
  chk "erf -inf" (erf neg_infinity = -1.0);
  chk "erfc inf" (erfc infinity = 0.0);
  chk "erfc -inf" (erfc neg_infinity = 2.0);
  chk "erf nan" (Float.is_nan (erf nan));
  chk "erfc nan" (Float.is_nan (erfc nan));
  if !bad = 0 then print_string "ALL OK" else print_string "FAILED";
  print_newline ()
