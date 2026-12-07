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
(* Regression test for bcamlopt -O size (outlining): a function called from an
   outlined routine caught an exception internally; caml_RAISE resets the
   hardware stack, losing the return address of the outlined routine.
   Expected output: BAD.BAD.BAD.BAD.BAD. *)
let f n = if n > 1 then invalid_arg "x"
let t n = try f n; print_string "ok" with Invalid_argument _ -> print_string "bad"
let () =
  t 2; print_string ".";
  t 2; print_string ".";
  t 2; print_string ".";
  t 2; print_string ".";
  t 2; print_string "."
