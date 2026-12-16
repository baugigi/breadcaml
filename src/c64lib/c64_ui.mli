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

(** Character user interface on the 40x25 text screen: windows that overlap,
    pull-down and single row menus, dialog boxes, pop-ups and input fields
    with a controlled content. Basic and small on purpose.

    Everything is made of four assembly primitives that work on rectangles of
    the screen RAM and of the color RAM (fill, reverse video, save, restore);
    the frames use the line graphics characters of the character ROM (screen
    codes [$40 $5D $70 $6E $6D $7D], which are the same in both character
    sets) and the keys are read with the Kernal ({!C64.Key.wait}). The text
    is written with {!C64.Screen.print_at}: strings are PETSCII, as always,
    and a ['\n'] in a message is a line break.

    {b Coordinates.} [x] is the column (0..39), [y] the row (0..24). A
    rectangle must lie within the screen, otherwise [Invalid_argument] is
    raised (nothing is drawn).

    {b Keys.} Cursor keys move, RETURN confirms, RUN/STOP cancels, DEL erases.
    A menu item is also selected by the first letter of its text.

    {b Overlapping windows.} Each window saves the screen under it
    ([2 * w * h] bytes of heap), so the windows must be closed in the reverse
    order of opening, like a stack: {!close} of a window that is not the top
    one raises [Invalid_argument]. The menu, dialog and message functions open
    and close their own windows. *)

val set_color : int -> unit
(** Default color (0..15) of the frames and of the text, 1 (white) at start.
    The colors of the windows opened afterwards are not affected unless
    changed with [~color]. *)

(** {2 Rectangles} *)

val fill : ?color:int -> int -> int -> int -> int -> int -> unit
(** [fill ?color x y w h code] fills the rectangle with the screen code
    [code]; with [~color] (0..15) the color RAM is set too. *)

val invert : int -> int -> int -> int -> unit
(** [invert x y w h] toggles the reverse video of the rectangle. *)

val box : ?color:int -> int -> int -> int -> int -> unit
(** [box ?color x y w h] draws a frame ([w >= 2], [h >= 2]) with the edges
    on the border of the rectangle; the inside is left alone. *)

(** {2 Windows} *)

type t
(** An open window: a frame with a title and an inside of
    [(w - 2) x (h - 2)] characters. *)

val open_ : ?color:int -> ?title:string -> int -> int -> int -> int -> t
(** [open_ ?color ?title x y w h] saves the screen under the rectangle
    ([w >= 3], [h >= 3]), clears it, draws the frame and the title (cut to
    fit). *)

val close : t -> unit
(** Restores the screen under the window, which must be the last one opened
    and still open. *)

val close_all : unit -> unit
(** Closes every open window, last one first. *)

val put : t -> int -> int -> string -> unit
(** [put w i j s] writes [s] at the column [i] of the row [j] of the inside of
    [w] (0, 0 is the top left corner of the inside); what is outside the
    inside is cut. *)

val clear : t -> unit
(** Empties the inside of the window. *)

val highlight : t -> int -> unit
(** [highlight w j] toggles the reverse video of the row [j] of the inside:
    a menu bar, a selection. *)

val inside : t -> int * int * int * int
(** [(x, y, w, h)] of the inside of the window, in screen coordinates. *)

(** {2 Menus} *)

val bar : ?color:int -> ?x:int -> int -> string array -> int
(** [bar y items] shows a single row menu on the row [y], from the column
    [x] (default 0) and chooses with left/right + RETURN, or with the first
    letter of the item. Returns the index of the item, or [-1] with
    RUN/STOP. The row is saved and restored. *)

val pull : ?color:int -> ?title:string -> ?first:int -> int -> int ->
  string array -> int
(** [pull x y items] opens a window with a column of items at [(x, y)] (up
    and down + RETURN, or the first letter; [~first], default 0, is the
    item highlighted at start). The window is closed before returning; the
    result is the index of the item, or [-1] with RUN/STOP. *)

val menu : ?color:int -> (string * string array) array -> (int * int) option
(** [menu m] is a menu bar on the row 0, each item of which opens a pull
    down menu: left/right switch among the titles, down or RETURN open the
    items, RUN/STOP closes them (or leaves, if they are closed). Returns
    [Some (i, j)]: the item [j] of the menu [i]; [None] if cancelled. *)

(** {2 Pop-ups and dialog boxes} *)

val popup : ?color:int -> ?title:string -> string -> t
(** [popup text] opens a window in the middle of the screen with [text] (the
    lines are separated by ['\n']) and returns at once: for a message that
    stays while the program works. Close it with {!close}. *)

val message : ?color:int -> ?title:string -> string -> unit
(** Like {!popup}, then waits for a key and closes the window. *)

val dialog : ?color:int -> ?title:string -> ?default:int -> string ->
  string array -> int
(** [dialog text buttons] shows [text] and a row of buttons, chosen with
    left/right + RETURN or with the first letter. Returns the index of the
    button ([~default], default 0, is the first one selected), or [-1] with
    RUN/STOP. *)

val confirm : ?color:int -> ?title:string -> string -> bool
(** A dialog with the buttons Yes and No, [true] for Yes. Cancelling gives
    [false]. The buttons are written in English (["Yes"], ["No"]); use
    {!dialog} for other texts. *)

(** {2 Input fields} *)

val any : char -> bool
(** Filter: every printable character. *)

val digits : char -> bool
(** Filter: the digits ['0'..'9']. *)

val letters : char -> bool
(** Filter: the letters. *)

val alnum : char -> bool
(** Filter: the letters and the digits. *)

val hex : char -> bool
(** Filter: the hexadecimal digits (letters of either case). *)

val input : ?color:int -> ?filter:(char -> bool) -> ?accept:(string -> bool) ->
  ?init:string -> int -> int -> int -> int -> string option
(** [input x y width maxlen] edits a string of at most [maxlen] characters in
    a field of [width] columns at [(x, y)] (the field scrolls if
    [maxlen > width]); only the characters for which [~filter] (default
    {!any}) holds are accepted. Left/right and HOME move the cursor;
    DEL erases to the left of the cursor and INST at the cursor; RETURN
    accepts, provided that [~accept] (default: always) holds for the
    string; RUN/STOP cancels. Returns the string, or [None]. The field is
    drawn in reverse video, the cursor is the character at the insertion
    point not in reverse; the screen under the field is restored. *)

val input_int : ?color:int -> ?min:int -> ?max:int -> ?init:int ->
  int -> int -> int -> int option
(** [input_int x y width] reads an integer in a field of [width] columns
    (at most 6 characters, the sign included): a ['-'] is accepted as the
    first character, and RETURN only if the number is within [~min] and
    [~max] (default: the whole range of [int]). [None] if cancelled. *)
