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

(** This is the module {!C64_mcu.Time}: use it with that name. *)

val cycles_of_us : int -> int
(** Microseconds to cycles for the current video standard (no range check:
    the result is only valid up to 16383). *)

external cycles_of_rate : int -> int = "caml_nonstd_up_cycles_of_rate"
(** [cycles_of_rate hz]: cycles in a period at [hz] Hz, exactly rounded;
    [-1] if [hz = 0] or the result exceeds 16383 (hz < 61 PAL / 63 NTSC). *)

external delay_cycles : int -> unit = "caml_nonstd_up_delay"
(** [delay_cycles n] waits about [n + 45] cycles (0 <= n <= 16383). *)

val delay_us : int -> unit
val delay_ms : int -> unit
(** Long delays are split in chunks of 10 ms; each chunk adds the call
    overhead (a few tenths of per cent). *)

external clock_start : unit -> unit = "caml_nonstd_up_clock_start"
(** Starts the clock (timer B, free running). *)

external clock_ticks : unit -> int = "caml_nonstd_up_clock_read"
(** Ticks since {!clock_start}: 1 tick = 4 cycles (~4 us); 0..16383, then
    it wraps (~64 ms). *)

val ticks_per_ms : unit -> int   (** 250 (PAL: 246, NTSC: 256). *)
