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

(** Hires / multicolor bitmap graphics (VIC-II), 320x200 (hires) or 160x200
    (multicolor, 4 colors per 4x8 cell). Origin (0,0) is the top left.

    {b Memory.} The VIC sees 16 KB at a time ("bank"). The program must
    leave the bitmap area outside the OCaml stack: with the standard
    [bank2] layout run with [-mem 0x7FFF] (stack below $8000):
    {v
      $8000-$83E7  screen matrix (colors)      $83F8-$83FF sprite pointers
      $8400-$8FFF  sprite data (pointers 16..63)
      $9000-$9FFF  CPU only (VIC sees char ROM there)
      $A000-$BF3F  bitmap (RAM under the BASIC ROM, handled automatically)
      $BF40-$BFFF  3 more sprite blocks (pointers 253..255)
    v}
    {b Interrupts.} Do not rely on the BASIC ROM while the bitmap is in
    $A000-$BFFF; reading it back from OCaml needs [Hw.Mem.peek ~ram:true]
    (and [Hw.Nmi.block] against RESTORE). *)

module Hw = C64_hw

type mode = Hires | Multicolor

(** {b Layouts.} The VIC sees 16 KB (a "bank") and the bitmap can start only at
    offset $0000 or $2000 in it; the screen matrix (1000 bytes) is in one of the
    slots of 1 KB of the bank that are not the bitmap, nor the character ROM
    image ($1000-$1FFF of banks 0 and 2), nor the I/O window (bank 3, from
    $1000). That leaves 28 layouts, named by the address of the bitmap
    ([Bmap2000] is bank 0, ...); the argument is the offset of the screen
    matrix in the bank, [Scr0400] is [$0400].

    {v
      constructor  bank  bitmap (offset)  screens (offset in the bank)
      Bmap2000      0    $2000 ($2000)    $0000 $0400 $0800 $0C00
      Bmap4000      1    $4000 ($0000)    $2000 .. $3C00 (8, step $400)
      Bmap6000      1    $6000 ($2000)    $0000 .. $1C00 (8, step $400)
      BmapA000      2    $A000 ($2000)    $0000 $0400 $0800 $0C00
      BmapE000      3    $E000 ($2000)    $0000 $0400 $0800 $0C00
    v}

    Bank 3 needs [-kernal-off] and [-mem 0xBFFF] (the heap stays below
    $C000; do not combine with [-stack-hi]). Not all of them are usable in
    practice: bank 0 is where the program lives. {!init} rejects the layouts
    that overlap the memory of the program. *)
type lo_scr = Scr0000 | Scr0400 | Scr0800 | Scr0C00
type scr = Scr0000 | Scr0400 | Scr0800 | Scr0C00
         | Scr1000 | Scr1400 | Scr1800 | Scr1C00
(** [lo_scr] and [scr] have constructors of the same names: as the argument of a
    layout the expected type tells which is meant; written alone, [Scr0400] is
    the one of [scr]. *)
type hi_scr = Scr2000 | Scr2400 | Scr2800 | Scr2C00
            | Scr3000 | Scr3400 | Scr3800 | Scr3C00

type layout =
  | Bmap2000 of lo_scr
  | Bmap4000 of hi_scr
  | Bmap6000 of scr
  | BmapA000 of lo_scr
  | BmapE000 of lo_scr

val bank : layout -> int
(** VIC bank 0..3. *)

val screen : layout -> int
(** Offset of the screen matrix in the bank. *)

val bitmap : layout -> int
(** Offset of the bitmap in the bank ($0000 or $2000). *)

val bank1 : layout
[@@deprecated "use Bmap6000 Scr0000 (screen $4000, bitmap $6000; -mem 0x3FFF)"]
val bank2 : layout
[@@deprecated "use BmapA000 Scr0000 (screen $8000, bitmap $A000; -mem 0x7FFF)"]
val bank3 : layout
[@@deprecated "use BmapE000 Scr0000 (screen $C000, bitmap $E000; -kernal-off -mem 0xBFFF)"]
(** The old names: [bank1] = [Bmap6000 Scr0000], [bank2] = [BmapA000 Scr0000],
    [bank3] = [BmapE000 Scr0000]. *)

val clashes : int -> int -> bool
(** [clashes a b]: the pages [a..b] of the 64 KB (the address / 256) overlap the
    memory of the program: code and global data, heap or stack, as given by
    {!Sys}. Used by [init] and by [Sprite]; a byte above $7FFF is in a
    page above 127, which an [int] holds. *)

val init : ?mode:mode -> layout -> unit
(** Switches to bitmap mode (default [Hires]). Resets pen and window.
    The type allows only valid layouts; what it cannot know is the memory of
    the program, so
    @raise Invalid_argument if the screen matrix or the bitmap overlap the
    memory of the program (code, heap or stack: the addresses given by [-mem],
    [-stack] and the like are read with {!Sys}), or if the layout is a
    [BmapE000] and the program was not built with [-kernal-off].
    The bitmap is not cleared. *)

val exit : unit -> unit
(** Back to text mode, bank 0, standard memory control. *)

val width : unit -> int   (** 320 (hires) or 160 (multicolor). *)
val height : int          (** 200 *)

val clear : unit -> unit
(** Clears the bitmap (all pixels pen 0). *)

val fill_screen : int -> unit
(** Fills the screen matrix with a byte. *)

val colors : ink:int -> paper:int -> unit
(** Hires: sets every cell colors (pen 1 = [ink], pen 0 = [paper]).
    Multicolor: pen 1 = [ink], pen 2 = [paper] (matrix nibbles). *)

val fill_color : int -> unit
(** Fills the color RAM (multicolor pen 3 color). *)

val background : int -> unit
(** Background color ($D021, multicolor pen 0). *)

val pen : int -> unit
(** Hires: 0 (erase) or 1. Multicolor: 0..3. *)

external plot : int -> int -> unit = "caml_nonstd_gfx_plot"
(** Pixel with the current pen; silently clipped. *)

external point : int -> int -> int = "caml_nonstd_gfx_point"
(** Pen value of the pixel, or [-1] if outside. *)

external line : int -> int -> int -> int -> unit = "caml_nonstd_gfx_line"
(** [line x1 y1 x2 y2]: Bresenham line, clipped. Fully visible lines use a
    self-modifying fast loop. *)

external window : int -> int -> int -> int -> unit
  = "caml_nonstd_gfx_window"
(** [window x0 y0 x1 y1] defines virtual coordinates: [(x0,y0)] maps to the
    top left pixel and [(x1,y1)] to the bottom right one (spans may be
    reversed, giving flipped axes; coordinates are saturated to +-16383).
    Must be called after [init]. @raise Invalid_argument if a span is < 2. *)

external unwindow : unit -> unit = "caml_nonstd_gfx_unwindow"
  (** Back to physical coordinates. *)

(** {b Shapes} are drawn with [line]/[plot], so they are clipped and follow
    the window (in virtual coordinates; with a window that enlarges, rows of
    [fill_rect] / [fill_circle] may leave gaps). In multicolor mode pixels
    are twice as wide as tall, so circles come out as ellipses. *)

val hline : int -> int -> int -> unit  (** [hline x1 x2 y] *)
val vline : int -> int -> int -> unit  (** [vline x y1 y2] *)
val rect : int -> int -> int -> int -> unit
(** [rect x1 y1 x2 y2]: outline. *)
val fill_rect : int -> int -> int -> int -> unit
val circle : int -> int -> int -> unit
(** [circle cx cy r]: midpoint algorithm. A negative [r] is taken as 0. *)
val fill_circle : int -> int -> int -> unit
