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

(** Graph of sin and cos on the text screen (40x25 characters).

    The screen is the plotting surface: [Screen.put_char x y c] writes the
    screen code of the character [c] in the video matrix and
    [Screen.put_color] sets its color, so nothing is printed and nothing scrolls.
    A character cell is the pixel. *)

open C64

let w = Screen.cols and h = Screen.rows - 1   (* the last row is for the label *)

(* the visible rectangle: x in [-2pi, 2pi], y in [-1.2, 1.2] *)
let pi = 3.14159265
let x0 = -2.0 *. pi and x1 = 2.0 *. pi
let y0 = -1.2 and y1 = 1.2

(* from a real coordinate to a character cell *)
let col x = int_of_float ((x -. x0) /. (x1 -. x0) *. float_of_int (w - 1) +. 0.5)
let row y = h - 1 - int_of_float ((y -. y0) /. (y1 -. y0) *. float_of_int (h - 1) +. 0.5)

(* The glyphs belong to the uppercase/graphics character set (see [main]
   below); they are named by the PETSCII mnemonics of [Char.Unshifted] and
   converted to screen codes by [Screen.put_char]: a raw screen code shows
   different glyphs in the two character sets (e.g. 81, a filled circle in
   the uppercase set, is a [Q] in the lowercase one). *)
module U = Char.Unshifted

let axes () =
  let cx = col 0.0 and cy = row 0.0 in
  for c = 0 to w - 1 do Screen.put_char c cy U.chl; Screen.put_color c cy 12 done;
  for r = 0 to h - 1 do Screen.put_char cx r U.cvl; Screen.put_color cx r 12 done;
  Screen.put_char cx cy U.fwj

let plot f color ch =
  for c = 0 to w - 1 do
    let x = x0 +. (x1 -. x0) *. float_of_int c /. float_of_int (w - 1) in
    let r = row (f x) in
    if r >= 0 && r < h then (Screen.put_char c r ch; Screen.put_color c r color)
  done

(* The text is in lowercase: the string literals are translated to the
   typeable characters of the shifted set, whose lowercase letters have the
   PETSCII codes (65-90) of the capital letters of the unshifted set. *)
let () =
  Screen.lower_case false;                          (* uppercase/graphics set *)
  Screen.clear ();
  Screen.background 0; Screen.border 0;
  axes ();
  plot sin 7 '*';                                  (* sin x: yellow *)
  plot cos 13 U.disk;                              (* cos x: light green *)
  let legend = "sin(x): *     cos(x): " in
  Screen.print_at ~color:1 0 (Screen.rows - 1) legend;
  let lx = String.length legend and ly = Screen.rows - 1 in
  Screen.put_char lx ly U.disk; Screen.put_color lx ly 1
;;
(* wait for a key before going back to BASIC, or the READY. prompt would
   scroll the picture *)
ignore (Key.wait ())
