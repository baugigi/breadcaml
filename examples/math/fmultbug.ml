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

(* Shows the multiply bug of the C64 BASIC ROM (a zero byte in the multiplier).
   Compile it with and without -fix-fmul: without it the last two lines
   print non-zero values; with it all three are 0 *)

let () =
  let x = 1.0 +. 255.0 /. 2147483648.0 and y = 1.5 in
  Printf.printf "x*1-x = %g\n1*x-x = %g\nx*y-y*x = %g\n"
    (x *. 1.0 -. x) (1.0 *. x -. x) (x *. y -. y *. x)
