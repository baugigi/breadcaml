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
(* next_after primitive (caml_nextafter_float) *)
external next_after : float -> float -> float
  = "caml_nextafter_float" "caml_nextafter" [@@unboxed] [@@noalloc]

let bad = ref 0
let chk name ok = if not ok then begin incr bad; print_string "FAIL "; print_string name; print_newline () end

let succ x = next_after x infinity
let pred x = next_after x neg_infinity

let () =
  let ulp1 = 1.0 /. 2147483648.0 in                     (* 2^-31 *)
  chk "eq" (next_after 1.5 1.5 = 1.5);
  chk "up1" (succ 1.0 > 1.0);
  chk "up1 ulp" (abs_float (succ 1.0 -. 1.0 -. ulp1) < 1e-15);
  chk "down1" (pred 1.0 < 1.0);
  (* round trips, also across a change of exponent and of mantissa bytes *)
  List.iter (fun x ->
    let nm = string_of_float x in
    chk ("rt up " ^ nm) (pred (succ x) = x);
    chk ("rt down " ^ nm) (succ (pred x) = x);
    chk ("up " ^ nm) (succ x > x);
    chk ("down " ^ nm) (pred x < x);
    chk ("towards " ^ nm) (next_after x (if x < 0.0 then 0.0 else x +. x +. 1.0) = succ x))
    [1.0; 2.0; 0.5; 3.0; 0.75; 1e10; 1e-10; 255.0; 256.0; 65535.0; 65536.0; 0.1; 12345.678;
     -1.0; -2.0; -0.5; -3.0; -1e10; -1e-10; -65536.0; 1e30; -1e30; 1e-30];
  (* zero and infinities *)
  chk "0 up" (succ 0.0 > 0.0 && succ 0.0 < 1e-37);
  chk "0 down" (pred 0.0 < 0.0 && pred 0.0 > -1e-37);
  chk "0 towards" (next_after 0.0 5.0 = succ 0.0 && next_after 0.0 (-5.0) = pred 0.0);
  chk "0 stay" (next_after 0.0 0.0 = 0.0);
  chk "tiny to 0" (pred (succ 0.0) = 0.0);
  let big = next_after infinity 0.0 in
  chk "big" (big < infinity && big > 1e38);
  chk "big up" (succ big = infinity);
  chk "inf stay" (next_after infinity infinity = infinity);
  let nbig = next_after neg_infinity 0.0 in
  chk "nbig" (nbig > neg_infinity && nbig < -1e38);
  chk "nbig down" (pred nbig = neg_infinity);
  chk "big down" (pred big < big && succ (pred big) = big);
  chk "x to inf" (next_after 1.0 infinity > 1.0);
  chk "x to -inf" (next_after 1.0 neg_infinity < 1.0);
  chk "-x to inf" (next_after (-1.0) infinity > -1.0);
  chk "sign cross" (next_after (-1.0) 1.0 > -1.0 && next_after 1.0 (-1.0) < 1.0);
  chk "to 0 from -" (next_after (-1.0) 0.0 > -1.0);
  chk "nan x" (Float.is_nan (next_after nan 1.0));
  chk "nan y" (Float.is_nan (next_after 1.0 nan));
  if !bad = 0 then print_string "ALL OK" else print_string "FAILED";
  print_newline ()
