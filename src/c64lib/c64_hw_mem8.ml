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

(* The submodule [Mem8] of [C64_hw], in a unit of its own: [C64_hw.Mem8] is an alias of it, so
   that a program that does not use it does not link it. *)

let peek ?(ram = false) a = if ram then C64_hw_mem.peek8_ram a else C64_hw_mem.peek8_view a
let peek_at ?(ram = false) p o =
  if ram then C64_hw_mem.peek8_at_ram p o else C64_hw_mem.peek8_at_view p o
let fill a len v = C64_hw_mem.fill8_at ((a asr 8) land 255) (a land 255) len v
let unsafe_fill a len v =
  C64_hw_mem.unsafe_fill8_at ((a asr 8) land 255) (a land 255) len v

(* memory <-> Smallint.Vec.t, byte by byte *)
let to_vec ?(ram = false) a len =
  if len < 0 then invalid_arg "C64.Hw.Mem8.to_vec";
  let v = Smallint.Vec.of_bytes (Bytes.create len) in
  for i = 0 to len - 1 do
    Smallint.Vec.set v i (peek ~ram (a + i))
  done;
  v
let of_vec v a =
  for i = 0 to Smallint.Vec.length v - 1 do
    C64_hw_mem.poke8 (a + i) (Smallint.Vec.get v i)
  done
let unsafe_of_vec v a =
  for i = 0 to Smallint.Vec.length v - 1 do
    C64_hw_mem.unsafe_poke8 (a + i) (Smallint.Vec.get v i)
  done
