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

(* The submodule [Pulse] of [C64_mcu], in a unit of its own: [C64_mcu.Pulse] is an alias of it, so
   that a program that does not use it does not link it. *)

open C64_mcu_base

external out_raw : int -> int -> int -> unit = "caml_nonstd_up_pulse_out"
external width_raw : int -> int -> int -> int = "caml_nonstd_up_pulse_width"
let overhead = 56   (* fixed cycles added by pulse_out *)

let out ?(level = true) pin ~us =
  chk_pb "Pulse.out" pin;
  let c = C64_mcu_time.cycles_of_us us in
  (* NB: 16383 + overhead would not fit in 15 bits (it wraps to a negative) *)
  if us < 0 || c < 0 || c - overhead > 16383 then bad "Pulse.out: us";
  let c = c - overhead in
  out_raw (1 lsl pin) (if level then 1 else 0) (if c < 0 then 0 else c)

let width ?(level = true) ?(timeout_ms = 100) pin =
  chk_pb "Pulse.width" pin;
  if timeout_ms < 0 || timeout_ms > 4000 then bad "Pulse.width: timeout";
  let c = width_raw (1 lsl pin) (if level then 1 else 0) (timeout_ms * 4) in
  if c < 0 then -1
  else begin
    let u = us_of_cycles c in
    if u < c then 16383 else u
  end
