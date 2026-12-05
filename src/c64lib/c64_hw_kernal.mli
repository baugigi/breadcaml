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

(** This is the module {!C64_hw.Kernal}: use it with that name. *)

external open_file : int -> int -> int -> string -> int
  = "caml_nonstd_kn_open"
(** [open_file lfn dev sa name] (SETLFS, SETNAM, OPEN). For a disk
    drive [name] is a file name with the DOS modifiers, e.g.
    ["FILE,S,R"], ["@0:FILE,S,W"], or a command if [sa = 15]. *)

external close : int -> unit = "caml_nonstd_kn_close"  (** [close lfn] *)
external chkin : int -> int = "caml_nonstd_kn_chkin"
  (** [chkin lfn]: input from [lfn] *)
external chkout : int -> int = "caml_nonstd_kn_chkout"
  (** [chkout lfn]: output to [lfn] *)
external clrchn : unit -> unit = "caml_nonstd_kn_clrchn"
  (** restore keyboard and screen *)
external clall : unit -> unit = "caml_nonstd_kn_clall"
  (** close all files, like [clrchn] *)

external chrin : unit -> int = "caml_nonstd_kn_chrin"
(** Read a byte from the current input channel; check {!readst} after
    each byte ({!st_eof} is set while reading the last byte). *)

external chrout : int -> unit = "caml_nonstd_kn_chrout"
(** Write a byte to the current output channel. *)

external readst : unit -> int = "caml_nonstd_kn_readst"
  (** the status byte (ST) *)

external load_at : int -> int -> string -> int -> int -> int
  = "caml_nonstd_kn_load"
(** [load_at dev sa name page off] loads a file into memory (LOAD) and
    returns the error code. With [sa = 0] the file is loaded at
    [page * 256 + off]; with [sa <> 0] at the address stored in the first
    two bytes of the file ([page] and [off] are ignored). {b Nothing
    protects the program, the heap or the stack of BreadCaml from being
    overwritten.} The end address (last byte + 1) is then given by
    {!load_end_page} and {!load_end_off}. Kernal messages are
    suppressed. *)

val load_end_page : unit -> int
val load_end_off : unit -> int

external set_range : int -> int -> int -> int -> unit
  = "caml_nonstd_kn_range"
(** [set_range spage soff epage eoff] sets the memory area to save
    ([\[start, end)]), for {!save_raw}. *)

external save_raw : int -> string -> int = "caml_nonstd_kn_save"
(** [save_raw dev name] saves the area set by {!set_range} (SAVE) as a
    program file (the first two bytes are the start address) and returns
    the error code. Kernal messages are suppressed. *)

val save : dev:int -> string -> int -> int -> int -> int -> int
(** [save ~dev name spage soff epage eoff]: {!set_range} then
    {!save_raw}. The area is read with the current memory configuration
    (ROMs visible as the CPU sees them). *)

(** Kernal error codes. *)
val err_too_many_files : int       val err_file_open : int
val err_file_not_open : int        val err_file_not_found : int
val err_device_not_present : int   val err_not_input_file : int
val err_not_output_file : int      val err_missing_file_name : int
val err_illegal_device : int

(** Bits of the status byte. *)
val st_timeout_write : int  val st_timeout_read : int
val st_eof : int            val st_device_not_present : int
