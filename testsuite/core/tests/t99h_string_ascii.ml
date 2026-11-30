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
(* String.Ascii and PETSCII-based String functions.
   Strings with raw codes are built from lists of integers, so that the
   literal translation of bcamlppx does not interfere. *)
let bad = ref 0
let chk n ok = if not ok then begin incr bad; print_string "FAIL "; print_string n; print_newline () end

let mk l = String.init (List.length l) (fun i -> Char.chr (List.nth l i))

let () =
  let ahello = mk [104;101;108;108;111] and aHELLO = mk [72;69;76;76;79] in
  let aHello = mk [72;101;108;108;111] and ahELLO = mk [104;69;76;76;79] in
  (* PETSCII: typed lowercase letters are codes 65..90, uppercase are 193..218 *)
  let lo = mk [72;69;76;76;79] and up = mk [200;197;204;204;207] in
  chk "up_petscii" (String.uppercase_petscii lo = up);
  chk "low_petscii" (String.lowercase_petscii up = lo);
  chk "cap_petscii" (String.capitalize_petscii lo = mk [200;69;76;76;79]);
  chk "uncap_petscii" (String.uncapitalize_petscii up = mk [72;197;204;204;207]);
  chk "alias" (String.uppercase lo = up && String.lowercase up = lo
               && String.capitalize lo = String.capitalize_petscii lo
               && String.uppercase_ascii lo = up);
  (* ASCII: raw codes *)
  chk "A.up" (String.Ascii.uppercase_ascii ahello = aHELLO);
  chk "A.low" (String.Ascii.lowercase_ascii aHELLO = ahello);
  chk "A.cap" (String.Ascii.capitalize_ascii ahello = aHello);
  chk "A.uncap" (String.Ascii.uncapitalize_ascii aHELLO = ahELLO);
  chk "A.nochange" (String.Ascii.uppercase_ascii (mk [49;50;33]) = mk [49;50;33]);
  chk "A.to" (String.Ascii.to_petscii ahello = lo);
  chk "A.of" (String.Ascii.of_petscii lo = ahello);
  chk "A.to_" (String.Ascii.to_petscii (mk [95;124]) = mk [164;221]);
  chk "A.of_" (String.Ascii.of_petscii (mk [164;221]) = mk [95;124]);
  (* trim: PETSCII whitespace is space and CR; ASCII adds TAB, LF, FF *)
  chk "trim" (String.trim (mk [32;32;120;32;13]) = mk [120]);
  chk "trim_keeps_tab" (String.trim (mk [9;120;9]) = mk [9;120;9]);
  chk "A.trim" (String.Ascii.trim (mk [9;10;32;120;12;13;32]) = mk [120]);
  chk "A.trim_none" (String.Ascii.trim (mk [120]) = mk [120] && String.Ascii.trim "" = ""
                     && String.Ascii.trim (mk [32;32]) = "");
  (* escaped: quote, backslash and control char *)
  chk "A.escaped" (String.Ascii.escaped (mk [97;34;92;1]) = mk [97;92;34;92;92;92;48;48;49]);
  if !bad = 0 then print_string "ALL OK" else print_string "FAILED";
  print_newline ()
