(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 12-Dec-2026 Piero Furiesi
   
   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.
   
   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

(** {1 REU: RAM expansion with DMA}

    The REC chip of the Commodore REU 1700/1750/1764 and of the compatible
    clones (CLD Super 1750, CMD 1750/1750XL, and the {e RAD} cartridge, that
    emulates a REU of up to 16 MB) moves blocks between the C64 memory and a
    RAM that the CPU cannot address. This module programs the registers
    [$DF00-$DF0A] (Hable, "Programming the Commodore RAM Expansion Units",
    C=Hacking #8) and works as a block device: data is {e copied} between the
    C64 memory and the REU; code or heap objects are never run or allocated
    there. A transfer is atomic with respect to the program (the DMA stops the
    CPU) and to the GC: the address of a [bytes] is valid during the
    primitive, so no pinning is needed.

    {b C64 side.} Raw C64 addresses are given as [~page ~off] (address =
    [page * 256 + off]), as in {!C64_hw.Mem}, because OCaml integers have 15
    bits. [bytes] arguments are copied from/to the block of the [bytes].
    One transfer is at most 16383 bytes. {e Writes into the C64} ([fetch],
    [swap]) raise [Invalid_argument] below the end of the stack/heap
    ([caml_prot_end]), like [Hw.Mem.poke].

    {b What the DMA sees.} What the CPU sees (PLA), with one adjustment: the
    BASIC ROM is switched off during the transfer, so that a bitmap at
    [$A000-$BFFF] is stashed from the RAM under it. The I/O area is visible:
    [~page:0xD8] reaches the color RAM (only the low nibble of each byte is
    meaningful). The Kernal ROM is seen if it is on: [bcamlopt -kernal-off]
    for a bitmap in bank 3.

    {b Timing.} The DMA takes about one cycle per byte and stops the CPU
    (and so delays the IRQs) for that time: 8000 bytes are less than half a
    PAL frame (19656 cycles). Do the large transfers in the vertical blanking
    (see {!C64_irq}, raster) to avoid visible glitches.

    {b Not covered by the sources} (unverified on a real REU, tested on
    VICE 3.10): the state of the registers after a verify error (the
    transfer is not repeated by this module); the UCI registers of the 1541
    Ultimate ([$DF1B-$DF1F]) overlap the REC registers: this module never
    touches them. *)

(** {2 Addresses of the REU} *)

type addr
(** A 24 bit address (16 MB maximum: bank 0..255, 64 KB each). *)

val addr : bank:int -> page:int -> off:int -> addr
(** [addr ~bank ~page ~off] = [bank * 65536 + page * 256 + off] (page and
    offset 0..255). *)

val bank : addr -> int
val page : addr -> int
(** Page (0..255) inside the bank. *)

val off : addr -> int

val add : addr -> int -> addr
(** [add a n], [0 <= n <= 16383]. The result is not checked against the
    size of the REU. *)

(** {2 Detection} *)

val detect : unit -> bool
(** Is there a REC? Writes patterns in the registers [$DF02-$DF08] and reads
    them back, and checks the bits that read as 1 in [$DF09] and [$DF0A].
    It does not start a DMA and does not touch the registers [$DF1B-$DF1F]. *)

val banks : unit -> int
(** Number of 64 KB banks: [0] if there is no REU, [2] for a 1700 (128 KB),
    [4] for a 1764, [8] for a 1750 (512 KB), up to [256] (16 MB, RAD or
    clones). Probes the first byte of banks 1, 2, 4, 8... and assumes a power
    of two size; the probed bytes are restored. The result is cached. (The
    size in KB would not fit in 15 bits.) *)

(** {2 Transfers with the C64 memory} *)

val stash : addr -> page:int -> off:int -> len:int -> unit
(** [stash a ~page ~off ~len]: C64 memory -> REU at [a]. [len] is
    0..16383 (0 does nothing). *)

val fetch : addr -> page:int -> off:int -> len:int -> unit
(** REU at [a] -> C64 memory. *)

val swap : addr -> page:int -> off:int -> len:int -> unit
(** Exchanges the two blocks. *)

val verify : addr -> page:int -> off:int -> len:int -> bool
(** [true] if the two blocks are equal. *)

(** {2 Transfers with a [bytes]} *)

val stash_bytes : addr -> ?pos:int -> ?len:int -> bytes -> unit
(** The default [len] is up to the end of the [bytes]; at most 16383. *)

val fetch_bytes : addr -> ?pos:int -> ?len:int -> bytes -> unit
val swap_bytes : addr -> ?pos:int -> ?len:int -> bytes -> unit
val verify_bytes : addr -> ?pos:int -> ?len:int -> bytes -> bool

(** {2 Store: slots of fixed size}

    The REU is used as an arena: [create] reserves [count] consecutive
    slots of [slot_size] bytes (the next call goes after them); there is no
    [free], only {!Store.release} (all the stores are forgotten). The REU
    works as a RAM disk: with [slot_size = 256] a store is a block device
    (block [i] = slot [i]). *)
module Store : sig
  type t

  val create : slot_size:int -> count:int -> t
  (** @raise Failure if there is no REU or not enough space.
      @raise Invalid_argument if [slot_size] is not in 1..16383. *)

  val release : unit -> unit
  (** Forgets all the stores: the arena starts again from the beginning of the
      REU. The old values of [t] must not be used. *)

  val slot_size : t -> int
  val count : t -> int

  val put : t -> int -> page:int -> off:int -> unit
  (** [put s i ~page ~off]: stashes [slot_size] bytes of the C64 memory in
      the slot [i]. [get] fetches them back, [swap] exchanges them, [verify]
      compares them. [Invalid_argument] if [i] is out of range. *)

  val get : t -> int -> page:int -> off:int -> unit
  val swap : t -> int -> page:int -> off:int -> unit
  val verify : t -> int -> page:int -> off:int -> bool

  val put_part : t -> int -> at:int -> len:int -> page:int -> off:int -> unit
  (** Same, [len] bytes at the offset [at] from the start of the slot [i]; the
      range may go on through the following slots (up to the end of the
      store), so that [n] consecutive slots are moved by one DMA. *)

  val get_part : t -> int -> at:int -> len:int -> page:int -> off:int -> unit
  val swap_part : t -> int -> at:int -> len:int -> page:int -> off:int -> unit
  val verify_part :
    t -> int -> at:int -> len:int -> page:int -> off:int -> bool

  val put_bytes : t -> int -> ?at:int -> ?pos:int -> ?len:int -> bytes -> unit
  (** [put_bytes s i ~at ~pos ~len b]: copies [len] bytes of [b] from [pos] to
      the offset [at] of the slot [i]. The default [len] is the smaller of the
      rest of [b] and the rest of the slot. *)

  val get_bytes : t -> int -> ?at:int -> ?pos:int -> ?len:int -> bytes -> unit
end

(** {2 Gfx: bitmap pages}

    A slot ([Gfx.slot_size] = 10240 bytes) holds a bitmap (8000), the screen
    matrix (1000) and optionally the color RAM (1000, [~color:true], the
    default). The layout is the one given to {!C64_gfx.init}. [flip] exchanges
    the screen with the slot with one DMA per area: the screen becomes the
    stored picture and the slot keeps the old one (the picture is
    switched in less than a frame). Do not draw while a transfer is going on
    (there is no way: the CPU is stopped). *)
module Gfx : sig
  val slot_size : int
  val create : count:int -> Store.t
  val save : ?color:bool -> C64_gfx.layout -> Store.t -> int -> unit
  val restore : ?color:bool -> C64_gfx.layout -> Store.t -> int -> unit
  val flip : ?color:bool -> C64_gfx.layout -> Store.t -> int -> unit
end

(** {2 Sprite: definitions in the REU}

    Slots of 64 bytes, copied to the sprite blocks of the VIC bank of
    {!C64_sprite.layout} (the one given to {!C64_sprite.setup}). Animation:
    [load] the frame into the block that the sprite shows (the pointer does
    not change). [n] consecutive slots go to [n] consecutive blocks in one
    DMA. *)
module Sprite : sig
  val create : count:int -> Store.t
  val define : Store.t -> int -> int array -> unit
  (** Fills a slot with [a.(0..62)] (as {!C64_sprite.define}). *)

  val save : Store.t -> int -> blk:int -> ?n:int -> unit -> unit
  (** Block(s) [blk..blk+n-1] -> slot(s) [i...] ([n] defaults to 1). *)

  val load : Store.t -> int -> blk:int -> ?n:int -> unit -> unit
  val swap : Store.t -> int -> blk:int -> ?n:int -> unit -> unit
end
