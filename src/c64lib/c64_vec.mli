(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 17-Dec-2026 Piero Furiesi
   
   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.
   
   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

(** {1 Vector graphics: segments and affine transformations}

    A scene is a set of line segments kept in a block of plain RAM (the {e arena}),
    outside the heap, and moved, rotated, scaled and drawn with Assembly
    primitives. Numbers are 16 bit two's complement quantities:
    - {b coordinates} are integers, -32767..32767 (the API takes and returns
      -16384..16383, the range of an OCaml [int] and of {!C64_gfx.line});
    - the {b coefficients} of the matrices are Q8.8 (8 bits of integer part, 8 of
      fraction; a step of 1/256, range +-127.99).
    A coefficient does not fit in an OCaml [int] together with its sign and
    fraction in the way the API wants, so the matrices are [bytes] filled by {!Mat}.

    {b Precision.} Each coordinate of a transformation is one sum of two 16x16-bit
    products computed in 32 bits and rounded {e once}, half up, to an integer;
    then the translation is added and the result is saturated to +-32767. The
    rotations by multiples of 90 degrees, the translations, the mirrors and the
    scalings by integers or exact fractions of 1/256 introduce no error. Every other
    transformation rounds to the nearest pixel: applying it many times to the same
    scene accumulates the error (about half a pixel each time). Compose the matrices
    ({!Mat.mul}) and apply the result once, or keep the scene and draw it through the
    matrix ({!draw}, which does not change it). The coefficients have a step of
    1/256 as well: the sine of 1 degree is stored as 4/256 instead of 4.47/256, so
    rotations by a few degrees are coarse (steps of 15 degrees or more are fine).

    {b Segments.} One segment takes 9 bytes: a flag byte (used, selected) and the
    four coordinates [x1 y1 x2 y2]. They are numbered from 0 in the order of {!add};
    deleting one does not renumber the others ({!compact} does).

    {b The arena.} {!init} gives its address and size; it must be RAM that the
    CPU sees as RAM (not the I/O area, not under a ROM that is on), above the
    stack of the program: for the layout of {!C64_gfx} with [-mem 0x7FFF] the
    block [$9000-$9FFF] is free. One scene at a time.

    {b Drawing} uses {!C64_gfx.line}: it clips against the screen and obeys
    {!C64_gfx.pen} and {!C64_gfx.window}. The range of {!C64_gfx.line} is
    -16384..16383: a segment with an endpoint outside it is drawn with that
    endpoint clamped (its slope changes), and {!draw} counts it.

    {b Angles} are integer degrees; a positive angle turns clockwise on the
    screen (the y axis points down).

    {b Speed.} The multiplication is a shift-and-add on the magnitudes that skips
    the zero bytes of the coefficient and does not multiply by 0 or by +-1.0, so
    the sparse matrices (translations, quarter turns, mirrors) are the cheapest. *)

(** {2 Matrices}

    A matrix is a [bytes] of 12 bytes, [x' = a x + b y + e], [y' = c x + d y + f].
    The functions of this module overwrite their first argument. *)
module Mat : sig
  type t = bytes

  val create : unit -> t
  (** The identity. *)

  val identity : t -> unit

  val translate : t -> int -> int -> unit
  (** [translate m dx dy]: a translation of [dx] and [dy] (integers). *)

  val scale : t -> int -> int -> unit
  (** [scale m sx sy]: the scale factors, in 1/256: 256 is 1.0, 128 is a half,
      -256 mirrors; the largest is 16383 (about 64). *)

  val rotate : t -> int -> unit
  (** [rotate m deg]: a rotation about the origin, in degrees (any integer). The
      sines come from a table of 91 entries (1/256 of precision). *)

  val mul : t -> t -> t -> unit
  (** [mul dst a b]: [dst] becomes "[b] first, then [a]". [dst] may be [a] or
      [b]. The coefficients are saturated to +-127.99. *)

  val rotate_about : t -> int -> int -> int -> unit
  (** [rotate_about m deg cx cy]: the rotation about the point [(cx, cy)]. *)

  val scale_about : t -> int -> int -> int -> int -> unit
  (** [scale_about m sx sy cx cy]. *)
end

(** {2 The scene} *)

val init : page:int -> off:int -> segments:int -> unit
(** The arena starts at [page * 256 + off] and holds [segments] segments (1..7281,
    9 bytes each). The scene is empty. The first and the last byte of the arena
    are overwritten.
    @raise Invalid_argument if the arena is not writable RAM that the CPU sees as
    RAM (below the end of the stack, in the I/O area, under a ROM that is on,
    past $FFFF) or [segments] is out of range. *)

val capacity : unit -> int
val count : unit -> int
(** Number of segments in use plus deleted ones: indexes are 0..[count () - 1]. *)

val clear : unit -> unit
(** Empties the scene. *)

val add : int -> int -> int -> int -> int
(** [add x1 y1 x2 y2]: a new segment (coordinates -16384..16383). Returns its
    index. @raise Failure if the scene is full. *)

val load : string -> int -> int
(** [load table count] adds polylines described by [table], a string of records
    made by the compiler for [[%cad]] (a table is shorter than the calls of {!add}
    that it replaces, and decoded by a routine in assembly, faster than them):
    - one byte [n + 128 * c]: [n] vertices (0 to 127), [c] = 1 for a closed polyline;
    - [n] vertices of 4 bytes: [x + 16384] and [y + 16384], 16 bit, low byte first
      (so the table must be written with [[%ascii "\x.."]], which does not convert
      the bytes to PETSCII).
    A record makes the segments v1-v2, v2-v3, ..., and vn-v1 if it is closed. [count]
    is the number of segments of the whole table, and at most [count] are written (a
    string that is too short for its last record is ignored from it on). Returns the
    index of the first new segment, like {!add}.
    @raise Failure if the [count] segments do not fit in the scene. *)

val coord : int -> int -> int
(** [coord i k]: the coordinate [k] of the segment [i] ([k] = 0 [x1], 1 [y1],
    2 [x2], 3 [y2]), clamped to -16384..16383 (a transformation can leave it up to
    +-32767). *)

val set : int -> int -> int -> unit
(** [set i k v]: the coordinate [k] of the segment [i] := [v]. *)

val used : int -> bool
val delete : int -> unit
(** The segment is not drawn nor transformed any more. *)

val selected : int -> bool
val select : int -> bool -> unit

val compact : unit -> int
(** Moves the used segments down, in order, and returns the new {!count}. The
    indexes change. *)

val transform : Mat.t -> ?selected:bool -> ?first:int -> ?count:int -> unit -> unit
(** Applies the matrix to both endpoints of the used segments [first..first+count-1]
    (default: all); with [~selected:true] only to the selected ones. The
    coordinates in the scene change. *)

val draw : Mat.t -> ?first:int -> ?count:int -> unit -> int
(** Draws the used segments [first..first+count-1] (default: all) after applying
    the view matrix to them (the scene does not change), with the pen of
    {!C64_gfx}. {!C64_gfx.init} must have been called. Returns the number of
    segments that had an endpoint clamped to -16384..16383. *)
