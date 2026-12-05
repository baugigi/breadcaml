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

(** This is the module {!C64_hw.Userport}: use it with that name. *)

external read : unit -> int = "caml_nonstd_up_read"  (** pins PB0..PB7 *)
external write : int -> unit = "caml_nonstd_up_write"
  (** output latch of port B *)
external ddr : unit -> int = "caml_nonstd_up_ddr"
  (** direction register *)
external set_ddr : int -> unit = "caml_nonstd_up_set_ddr"

external set_bits : int -> unit = "caml_nonstd_up_set"
  (** [PRB <- PRB lor mask] *)
external clear_bits : int -> unit = "caml_nonstd_up_clear"
  (** [PRB <- PRB land (lnot mask)] *)
external toggle_bits : int -> unit = "caml_nonstd_up_toggle"
  (** [PRB <- PRB lxor mask] *)
external dir_out : int -> unit = "caml_nonstd_up_dir_out"
  (** the pins in [mask] become outputs *)
external dir_in : int -> unit = "caml_nonstd_up_dir_in"
  (** the pins in [mask] become inputs *)

external pa2_read : unit -> bool = "caml_nonstd_up_pa2_read"
  (** level of PA2 *)
external pa2_write : bool -> unit = "caml_nonstd_up_pa2_write"
  (** output latch of PA2 *)
external pa2_output : bool -> unit = "caml_nonstd_up_pa2_dir"
  (** direction of PA2: [true] = output *)

external flag2 : unit -> bool = "caml_nonstd_up_flag2"
(** [true] if a negative edge arrived on /FLAG2 since the last read of the
    CIA 2 interrupt register (this call clears all the flags). *)
