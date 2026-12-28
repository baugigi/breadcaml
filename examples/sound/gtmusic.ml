(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 24-Dec-2026 Piero Furiesi

   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.

   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

(** Music in the background with a player relocated by gt2reloc (GoatTracker 2):
    the interrupt calls the player once per frame while the OCaml program goes
    on with its work.  See gtmusic.asm for the glue, for the zero page and for
    how to use a tune of your own; the tune of this example is a stand-in.

    Build (the player is at $C000, above the heap, so the default -mem is fine):
      bcamlopt -O size -lib c64 -o gtmusic.prg gtmusic.asm gtmusic.c gtmusic.ml
      bcamlnat -o gtmusic.prg c64lib.cma gtmusic.asm gtmusic.c gtmusic.ml *)

module Hw = C64.Hw

external install : unit -> unit = "music_install"
external init : int -> unit = "music_init"

(* the frame counter of the stand-in player, at $C020 (the addresses above $7FFF
   do not fit an OCaml int: page and offset) *)
let frames () = Hw.Mem.peek_at 0xC0 0x20 + 256 * Hw.Mem.peek_at 0xC0 0x21

(* some work for the main program: the primes below n (n <= Sys.max_string_length = 509) *)
let primes n =
  let sieve = Bytes.make n '\001' in
  let c = ref 0 in
  for i = 2 to n - 1 do
    if Bytes.get sieve i = '\001' then begin
      incr c;
      let j = ref (i * 2) in
      while !j < n do Bytes.set sieve !j '\000'; j := !j + i done
    end
  done;
  !c

let () =
  install ();
  init 0;
  [%irq "music_irq"] C64.Hw.Irq.Cia1_a;        (* the system tick: the Kernal goes on *)
  print_string "music plays while this runs"; print_newline ();
  let f0 = frames () in
  let n = ref 0 in
  for _ = 1 to 5 do n := primes 500 done;
  let f1 = frames () in
  Printf.printf "primes below 500: %d\n" !n;
  Printf.printf "frames played meanwhile: %d\n" (f1 - f0);
  print_string "press a key"; print_newline ();
  while C64.Key.get () = '\000' do () done;
  C64.Hw.Irq.clear C64.Hw.Irq.Cia1_a;
  C64.Sound.init ~detect_clock:false ()      (* silence *)
