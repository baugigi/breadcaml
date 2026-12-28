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

(** This is the module {!C64_hw.Mem}: use it with that name. *)

val peek : ?ram:bool -> int -> int
(** [peek a] reads what the CPU sees at [a]. With [~ram:true] it reads
    the RAM under the ROMs/I/O. In [$A000-$BFFF] (the BASIC ROM) only that ROM
    is switched off, for a few cycles: the Kernal and the I/O stay in, so IRQs
    and NMIs (RESTORE included) are served as usual, no {!Nmi.block} is needed
    and it is also faster. Elsewhere ([$D000-$DFFF] and above) all the ROMs and
    the I/O go out with interrupts disabled, and an NMI in that window would
    jump through RAM at [$FFFA]: call {!Nmi.block} first.
    Note: in a program built with [-kernal-off] the Kernal and
    BASIC ROMs are banked out while the program runs, so the CPU view
    of $A000-$BFFF and $E000-$FFFF is the RAM, not the ROM (I/O at
    $D000-$DFFF is still visible). *)

val peek_at : ?ram:bool -> int -> int -> int
(** [peek_at page off]: same as {!peek}, page form. *)

external peek_view : int -> int = "caml_nonstd_hw_peek"
  (** Faster {!peek} (CPU view). With [-kernal-off] the ROMs
      are off, so reads above $A000 return the RAM, not the ROM. *)
external peek_ram : int -> int = "caml_nonstd_hw_peek_ram"
  (** Faster [peek ~ram:true]. *)
external peek_at_view : int -> int -> int = "caml_nonstd_hw_peek_at"
external peek_at_ram : int -> int -> int = "caml_nonstd_hw_peek_at_ram"

external poke : int -> int -> unit = "caml_nonstd_hw_poke"
(** [poke a v] writes [v] at [a]. Raises [Invalid_argument] if [a] is
    below the end of the BreadCaml stack (program, heap, stack, zero page
    and system area are protected). *)

external poke_at : int -> int -> int -> unit = "caml_nonstd_hw_poke_at"
(** [poke_at page off v]: same as {!poke}, page form. *)

external unsafe_poke : int -> int -> unit = "caml_nonstd_hw_unsafe_poke"
(** Like {!poke}, no check at all. *)

external unsafe_poke_at : int -> int -> int -> unit
  = "caml_nonstd_hw_unsafe_poke_at"

val fill : int -> int -> int -> unit
(** [fill a len v] writes [v] (8 bit) in [len] bytes from [a] (short
    form), [0 <= len <= 16383]. Raises [Invalid_argument] like {!poke},
    and if [len] is negative or the range wraps past [0xFFFF]. *)

external fill_at : int -> int -> int -> int -> unit
  = "caml_nonstd_hw_fill_at"
(** [fill_at page off len v]: same as {!fill}, page form. *)

val blit : int -> int -> int -> unit
(** [blit src dst len] copies [len] bytes from [src] to [dst] (short
    forms); source and destination may overlap. Only [dst] is checked
    (as in {!fill}). *)

external blit_at : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_hw_blit_at"
(** [blit_at spage soff dpage doff len]: same as {!blit}, page form. *)

val unsafe_fill : int -> int -> int -> unit
external unsafe_fill_at : int -> int -> int -> int -> unit
  = "caml_nonstd_hw_unsafe_fill_at"
val unsafe_blit : int -> int -> int -> unit
external unsafe_blit_at : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_hw_unsafe_blit_at"

val blit_ram : int -> int -> int -> unit
(** [blit_ram src dst len]: like {!blit}, but the source is read as RAM also in
    [$A000-$BFFF]: the BASIC ROM is switched off during the copy (only its bit of
    the CPU port, with no SEI: the Kernal and the I/O stay in, so IRQs and NMIs are
    served as usual and the clock and the keyboard go on during a long copy). The
    destination is checked as in {!blit}. In a program built with [-kernal-off] it
    is the same as {!blit}. An interrupt handler that calls the BASIC ROM would
    not find it during the copy (none of the Kernal's does). It does not read the
    RAM under the Kernal ROM ([$E000-$FFFF]): use {!peek_ram} with {!Nmi.block}. *)
external blit_at_ram : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_hw_blit_at_ram"
(** [blit_at_ram spage soff dpage doff len]: same as {!blit_ram}, page form. *)
val unsafe_blit_ram : int -> int -> int -> unit
external unsafe_blit_at_ram : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_hw_unsafe_blit_at_ram"

(** {2 Smallint variants}

    The same operations with the 8-bit value as a {!Smallint.t}: no
    conversion from and to [int] (the value is already the byte), so they
    are the natural way to read and write registers and buffers, together
    with the {!Smallint} operations. The functions with optional arguments
    or loops are in {!Mem8}. With [-O inline-hw] the calls of [peek8_view],
    [unsafe_poke8] and [poke8] (I/O area only) with a literal address are
    replaced by a load or a store, like those of {!peek_view}, {!unsafe_poke}
    and {!poke}. *)


external peek8_view : int -> Smallint.t = "caml_nonstd_hw_peek8" "caml_nonstd_hw_peek"
  (** Like {!peek_view}. *)
external peek8_ram : int -> Smallint.t = "caml_nonstd_hw_peek_ram8" "caml_nonstd_hw_peek_ram"
  (** Like {!peek_ram}. *)
external peek8_at_view : int -> int -> Smallint.t = "caml_nonstd_hw_peek_at8" "caml_nonstd_hw_peek_at"
external peek8_at_ram : int -> int -> Smallint.t
  = "caml_nonstd_hw_peek_at_ram8" "caml_nonstd_hw_peek_at_ram"

external poke8 : int -> Smallint.t -> unit = "caml_nonstd_hw_poke8" "caml_nonstd_hw_poke"
(** Like {!poke}. *)
external unsafe_poke8 : int -> Smallint.t -> unit
  = "caml_nonstd_hw_unsafe_poke8" "caml_nonstd_hw_unsafe_poke"
external poke8_at : int -> int -> Smallint.t -> unit
  = "caml_nonstd_hw_poke_at8" "caml_nonstd_hw_poke_at"
external unsafe_poke8_at : int -> int -> Smallint.t -> unit
  = "caml_nonstd_hw_unsafe_poke_at8" "caml_nonstd_hw_unsafe_poke_at"

external fill8_at : int -> int -> int -> Smallint.t -> unit
  = "caml_nonstd_hw_fill_at8" "caml_nonstd_hw_fill_at"
external unsafe_fill8_at : int -> int -> int -> Smallint.t -> unit
  = "caml_nonstd_hw_unsafe_fill_at8" "caml_nonstd_hw_unsafe_fill_at"
