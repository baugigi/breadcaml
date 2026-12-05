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

(* The submodule [I2c] of [C64_mcu], in a unit of its own: [C64_mcu.I2c] is an alias of it, so
   that a program that does not use it does not link it. *)

open C64_mcu_base
module Hw = C64_hw

type t = { sda : int; scl : int }   (* pin masks *)

let create ?(sda = 4) ?(scl = 5) () =
  chk_pb "I2c.create" sda;
  chk_pb "I2c.create" scl;
  if sda = scl then bad "I2c.create: pins";
  let m = (1 lsl sda) lor (1 lsl scl) in
  Hw.Userport.clear_bits m;       (* latch 0: output = drive low *)
  Hw.Userport.dir_in m;           (* released = high *)
  { sda = 1 lsl sda; scl = 1 lsl scl }

let low m = Hw.Userport.dir_out m
let rel m = Hw.Userport.dir_in m
let level t m = Hw.Userport.read () land m <> 0
let wait () = C64_mcu_time.delay_cycles 20

(* release SCL and wait for clock stretching (at most ~ 8 ms) *)
let scl_high t =
  rel t.scl;
  let n = ref 2000 in
  while not (level t t.scl) && !n > 0 do decr n done

let start t =
  rel t.sda; scl_high t; wait ();
  low t.sda; wait ();
  low t.scl

let stop t =
  low t.sda; wait ();
  scl_high t; wait ();
  rel t.sda; wait ()

let write_byte t b =
  for i = 7 downto 0 do
    if (b lsr i) land 1 <> 0 then rel t.sda else low t.sda;
    wait (); scl_high t; wait (); low t.scl
  done;
  rel t.sda; wait (); scl_high t; wait ();
  let ack = not (level t t.sda) in
  low t.scl;
  ack

let read_byte t ~ack =
  rel t.sda;
  let v = ref 0 in
  for _i = 0 to 7 do
    wait (); scl_high t; wait ();
    v := (!v lsl 1) lor (if level t t.sda then 1 else 0);
    low t.scl
  done;
  if ack then low t.sda else rel t.sda;
  wait (); scl_high t; wait (); low t.scl;
  rel t.sda;
  !v

let probe t addr =
  start t;
  let a = write_byte t ((addr lsl 1) land 0xFE) in
  stop t;
  a

let write_reg t addr reg v =
  start t;
  let ok = write_byte t ((addr lsl 1) land 0xFE)
           && write_byte t reg && write_byte t v in
  stop t;
  ok

let read_reg t addr reg =
  start t;
  if not (write_byte t ((addr lsl 1) land 0xFE) && write_byte t reg)
  then (stop t; -1)
  else begin
    start t;
    if not (write_byte t (((addr lsl 1) land 0xFE) lor 1))
    then (stop t; -1)
    else begin
      let v = read_byte t ~ack:false in
      stop t;
      v
    end
  end
