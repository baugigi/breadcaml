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

(* The submodule [Gpio] of [C64_mcu], in a unit of its own: [C64_mcu.Gpio] is an alias of it, so
   that a program that does not use it does not link it. *)

open C64_mcu_base
module Hw = C64_hw

type mode = Input | Output
let chk p = if p < 0 || p > 8 then bad "Gpio: pin"
let mode p m =
  chk p;
  if p = 8 then Hw.Userport.pa2_output (match m with Output -> true | Input -> false)
  else (match m with
    | Output -> Hw.Userport.dir_out (1 lsl p)
    | Input -> Hw.Userport.dir_in (1 lsl p))
let write p v =
  chk p;
  if p = 8 then Hw.Userport.pa2_write v
  else if v then Hw.Userport.set_bits (1 lsl p)
  else Hw.Userport.clear_bits (1 lsl p)
let read p =
  chk p;
  if p = 8 then Hw.Userport.pa2_read ()
  else (Hw.Userport.read () lsr p) land 1 <> 0
let toggle p =
  chk p;
  if p = 8 then Hw.Userport.pa2_write (not (Hw.Userport.pa2_read ()))
  else Hw.Userport.toggle_bits (1 lsl p)
let read_port () = Hw.Userport.read ()
let write_port v = Hw.Userport.write v
