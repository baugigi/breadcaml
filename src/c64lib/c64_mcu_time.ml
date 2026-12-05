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

(* The submodule [Time] of [C64_mcu], in a unit of its own: [C64_mcu.Time] is an alias of it, so
   that a program that does not use it does not link it. *)

open C64_mcu_base

external delay_cycles : int -> unit = "caml_nonstd_up_delay"
external clock_start : unit -> unit = "caml_nonstd_up_clock_start"
external clock_ticks : unit -> int = "caml_nonstd_up_clock_read"
external cycles_of_rate : int -> int = "caml_nonstd_up_cycles_of_rate"

(* 1 us = 0.98525 cycles (PAL) / 1.02273 cycles (NTSC) *)
let cycles_of_us us =
  if pal () then us - (us lsr 6) else us + (us lsr 6) + (us lsr 7)

let delay_us us =
  if us < 0 then bad "Time.delay_us";
  let r = ref us in
  while !r > 10000 do
    delay_cycles (cycles_of_us 10000);
    r := !r - 10000
  done;
  delay_cycles (cycles_of_us !r)

let delay_ms ms =
  if ms < 0 then bad "Time.delay_ms";
  let r = ref ms in
  while !r >= 10 do
    delay_us 10000;
    r := !r - 10
  done;
  delay_us (!r * 1000)

let ticks_per_ms () = if pal () then 246 else 256
