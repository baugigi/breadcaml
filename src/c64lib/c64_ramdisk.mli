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

(** {1 Ramdisk on an SD2IEC: blocks of a disk image as a store of slots}

    The SD2IEC has no way to be addressed like a RAM: this module gives the
    blocks of a disk image on its SD card the same interface of {!C64_reu.Store}
    (slots of fixed size, [put]/[get] of a [bytes]), so that a program can
    keep its data on one or the other.

    {b The image.} Mount a {e dedicated} image ({!C64_sd2iec.chdir}) and
    open it with {!open_}. The module reads and writes blocks with [U1]/[U2]
    ({!C64_disk.block_read}) {e without touching the block allocation map or
    the directory}: any file in the image, and its directory, would be
    corrupted. Use an image that is empty (for a DNP, [empty.dnp] of the
    sd2iec sources, 16 MB; it is not created here).
    - [Dnp]: native partition, up to 255 tracks of 256 blocks (about 16 MB).
      The track 1 (system blocks) is not used, nor the track 0.
    - [D81]: 1581 image, 800 KB; the directory track 40 and the last blocks
      are not used.

    {b The cache.} The IEC bus is some orders of magnitude slower than the
    DMA of the REU, and a block (256 bytes) is the smallest unit that can
    be moved. Some blocks are kept in the heap ([~cache] blocks, least
    recently used first out); a block is written back to the image when it
    is evicted, and by {!flush}, {!close} and {!Store.release}. {b A program
    that ends or crashes without them loses the changes that are still in
    the cache.}

    {b Sizes.} OCaml integers have 15 bits, so the number of blocks of a DNP
    does not fit: sizes are given in KB ({!size_kb}) and the slots of a store
    are in blocks. The slot size is a power of two up to 128 (a block holds
    several slots) or a multiple of 256 up to 16128. A [bytes] holds 509 bytes
    at most ({!Sys.max_string_length}): a slot larger than that is moved in
    pieces with [~at].

    {b Not covered by the sources} (unverified on a real SD2IEC; tested on
    VICE with a 1581 image, that has no DNP): the 255 tracks and the error 66
    for the tracks beyond the end of a DNP that {!open_} relies on to find
    its size. There is one open image at a time. *)

type kind = Dnp | D81

val open_ : ?dev:int -> ?cache:int -> kind -> unit
(** [open_ kind]: opens the image mounted on the drive [dev] (default
    {!C64_disk.default_device}); [cache] (default 4, at least 1) is the number
    of blocks kept in the heap (256 bytes each). For a [Dnp] it finds the
    number of tracks by trying them.
    @raise Failure if an image is already open, or the drive does not have
    the track 2.
    @raise C64_disk.Dos_error on a drive error. *)

val close : unit -> unit
(** {!flush}, closes the block channel and forgets the stores. Does nothing
    if no image is open. *)

val flush : unit -> unit
(** Writes back the changed blocks of the cache. @raise Failure if no image
    is open. *)

val size_kb : unit -> int
(** Number of KB (1024 bytes) of the image that can be used. *)

(** {2 Store: slots of fixed size}

    As {!C64_reu.Store}: the image is an arena; [create] reserves [count]
    consecutive slots (the next call goes after them), there is no [free],
    only {!Store.release}. *)
module Store : sig
  type t

  val create : slot_size:int -> count:int -> t
  (** @raise Failure if no image is open or there is not enough space.
      @raise Invalid_argument if [slot_size] is not a power of two up to 128
      nor a multiple of 256 up to 16128, or [count] is not in 1..16383. *)

  val release : unit -> unit
  (** {!flush} and forgets all the stores: the arena starts again from the
      beginning of the image. The old values of [t] must not be used. The data
      are not erased. *)

  val slot_size : t -> int
  val count : t -> int

  val put_bytes : t -> int -> ?at:int -> ?pos:int -> ?len:int -> bytes -> unit
  (** [put_bytes s i ~at ~pos ~len b]: copies [len] bytes of [b] from [pos]
      to the offset [at] of the slot [i]; the range must be inside the slot.
      The default [at] is 0, the default [len] the smaller of the rest of [b]
      and the rest of the slot. The change is in the cache until it is
      written back.
      @raise Invalid_argument if the slot or the range are out of bounds. *)

  val get_bytes : t -> int -> ?at:int -> ?pos:int -> ?len:int -> bytes -> unit
  (** The other way: from the slot into [b]. *)

  val verify_bytes :
    t -> int -> ?at:int -> ?pos:int -> ?len:int -> bytes -> bool
  (** [true] if the range of the slot is equal to the bytes of [b]. *)
end
