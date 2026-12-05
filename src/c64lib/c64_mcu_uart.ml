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

(* The submodule [Uart] of [C64_mcu], in a unit of its own: [C64_mcu.Uart] is an alias of it, so
   that a program that does not use it does not link it. *)

open C64_mcu_base
module Hw = C64_hw

external tx : int -> int -> unit = "caml_nonstd_up_uart_tx"
external rx : int -> int -> int = "caml_nonstd_up_uart_rx"

type t = { tx_cfg : int; rx_cfg : int }

let create ?(tx = 2) ?(rx = 3) baud =
  chk_pb "Uart.create" tx;
  chk_pb "Uart.create" rx;
  if baud < 250 || baud > 14000 then bad "Uart.create: baud";
  let cpb = C64_mcu_time.cycles_of_rate baud in
  if cpb < 70 || cpb > 4095 then bad "Uart.create: baud";
  Hw.Userport.set_bits (1 lsl tx);       (* idle = high *)
  Hw.Userport.dir_out (1 lsl tx);
  Hw.Userport.dir_in (1 lsl rx);
  { tx_cfg = tx lor (cpb lsl 3); rx_cfg = rx lor (cpb lsl 3) }

let write_byte u b = tx u.tx_cfg (b land 255)
let write_string u s =
  for i = 0 to String.length s - 1 do
    tx u.tx_cfg (Char.code (String.get s i))
  done

let read_byte ?(timeout_ms = 100) u =
  if timeout_ms < 0 || timeout_ms > 4000 then bad "Uart.read_byte: timeout";
  rx u.rx_cfg (timeout_ms * 4)
