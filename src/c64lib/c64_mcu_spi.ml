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

(* The submodule [Spi] of [C64_mcu], in a unit of its own: [C64_mcu.Spi] is an alias of it, so
   that a program that does not use it does not link it. *)

open C64_mcu_base
module Hw = C64_hw

external xfer : int -> int -> int -> int = "caml_nonstd_up_spi_xfer"
external buf : int -> int -> bytes -> int -> int -> unit
  = "caml_nonstd_up_spi_buf"

type t = { cfg : int; delay : int }

let create ?(sck = 0) ?(mosi = 1) ?(miso = 2) ?(mode = 0) ?(delay = 0) () =
  chk_pb "Spi.create" sck;
  chk_pb "Spi.create" mosi;
  if miso < -1 || miso > 7 then bad "Spi.create: miso";
  if mode < 0 || mode > 3 then bad "Spi.create: mode";
  if delay < 0 || delay > 255 then bad "Spi.create: delay";
  Hw.Userport.dir_out ((1 lsl sck) lor (1 lsl mosi));
  if miso >= 0 then Hw.Userport.dir_in (1 lsl miso);
  let m = if miso < 0 then 0 else miso in
  let cfg =
    sck lor (mosi lsl 3) lor (m lsl 6)
    lor ((mode lsr 1) lsl 9) lor ((mode land 1) lsl 10)
    lor (if miso < 0 then 1 lsl 12 else 0) in
  { cfg; delay }

let transfer t b = xfer t.cfg t.delay (b land 255)
let write t b = ignore (xfer t.cfg t.delay (b land 255))
let read t = xfer t.cfg t.delay 255

let transfer_bytes t ?(pos = 0) ?len b =
  let n = Bytes.length b in
  let len = match len with Some l -> l | None -> n - pos in
  if pos < 0 || len < 0 || pos > n - len then bad "Spi.transfer_bytes";
  buf t.cfg t.delay b pos len
