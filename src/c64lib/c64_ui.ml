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

module Screen = C64_screen
module Key = C64_key

(* The four assembly primitives work on rectangles that are known to lie
   within the screen (they check nothing): every entry point below goes
   through [check] first. [fill_raw v ...]: v = code + 256 * color, color 16 =
   leave the color RAM alone. *)
external fill_raw : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_ui_fill"
external xor_raw : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_ui_xor"
external save_raw : bytes -> int -> int -> int -> int -> unit
  = "caml_nonstd_ui_save"
external restore_raw : bytes -> int -> int -> int -> int -> unit
  = "caml_nonstd_ui_restore"

(* int-only min and max: the polymorphic ones of Stdlib pull the whole
   comparison machinery in the program *)
let imin (a : int) b = if a < b then a else b
let imax (a : int) b = if a > b then a else b

let cur = ref 1
let set_color c = cur := c land 15
let col = function Some c -> c land 15 | None -> !cur

let check fn x y w h =
  if w < 1 || h < 1 || x < 0 || y < 0 || x + w > 40 || y + h > 25
  then invalid_arg fn

(* PETSCII codes of the keys. They are compared as integers: the source is
   translated to PETSCII, so the char literals would be too. *)
let k_stop = 3 and k_return = 13 and k_down = 17 and k_home = 19
and k_del = 20 and k_right = 29 and k_up = 145 and k_inst = 148
and k_left = 157
let nl = Char.chr 13                    (* the '\n' of the messages *)

let key () = Char.code (Key.wait ())

(* the letters: 65..90 (unshifted keys) and 193..218 (shifted ones) are the
   same letter *)
let norm c = if c >= 193 && c <= 218 then c - 128 else c

(* ------------------------------------------------------------ rectangles *)

let fill ?color x y w h code =
  check "Ui.fill" x y w h;
  let a = match color with Some c -> c land 15 | None -> 16 in
  fill_raw ((code land 255) + 256 * a) x y w h

let invert x y w h =
  check "Ui.invert" x y w h;
  xor_raw 128 x y w h

(* [fill_raw] of a rectangle that may be empty (no check, w and h <= 0 do
   nothing): the edges of a small frame *)
let cells a x y w h code = if w > 0 && h > 0 then fill_raw (code + 256 * a) x y w h

let frame a x y w h =
  cells a (x + 1) y (w - 2) 1 0x40;
  cells a (x + 1) (y + h - 1) (w - 2) 1 0x40;
  cells a x (y + 1) 1 (h - 2) 0x5D;
  cells a (x + w - 1) (y + 1) 1 (h - 2) 0x5D;
  cells a x y 1 1 0x70;
  cells a (x + w - 1) y 1 1 0x6E;
  cells a x (y + h - 1) 1 1 0x6D;
  cells a (x + w - 1) (y + h - 1) 1 1 0x7D

let box ?color x y w h =
  check "Ui.box" x y w h;
  if w < 2 || h < 2 then invalid_arg "Ui.box";
  frame (col color) x y w h

(* --------------------------------------------------------------- windows *)

type t = { x : int; y : int; w : int; h : int; a : int; buf : bytes }

let stack : t list ref = ref []

let open_ ?color ?title x y w h =
  check "Ui.open_" x y w h;
  if w < 3 || h < 3 then invalid_arg "Ui.open_";
  let a = col color in
  let buf = Bytes.create (2 * w * h) in
  save_raw buf x y w h;
  cells a x y w h 0x20;
  frame a x y w h;
  (match title with
     Some s when w > 4 ->
       let n = imin (String.length s) (w - 4) in
       Screen.print_at ~color:a (x + 1) y (" " ^ String.sub s 0 n ^ " ")
   | _ -> ());
  let win = { x; y; w; h; a; buf } in
  stack := win :: !stack;
  win

let close win =
  match !stack with
    top :: rest when top == win ->
      restore_raw win.buf win.x win.y win.w win.h;
      stack := rest
  | _ -> invalid_arg "Ui.close"

let rec close_all () =
  match !stack with
    [] -> ()
  | win :: _ -> close win; close_all ()

let inside win = (win.x + 1, win.y + 1, win.w - 2, win.h - 2)

let put win i j s =
  let iw = win.w - 2 in
  if j >= 0 && j < win.h - 2 && i < iw then begin
    let s = if i < 0 then (if - i >= String.length s then ""
                           else String.sub s (- i) (String.length s + i))
            else s in
    let i = if i < 0 then 0 else i in
    let n = imin (String.length s) (iw - i) in
    if n > 0 then
      Screen.print_at ~color:win.a (win.x + 1 + i) (win.y + 1 + j)
        (if n < String.length s then String.sub s 0 n else s)
  end

let clear win = cells win.a (win.x + 1) (win.y + 1) (win.w - 2) (win.h - 2) 0x20

let highlight win j =
  if j >= 0 && j < win.h - 2 then invert (win.x + 1) (win.y + 1 + j) (win.w - 2) 1

(* ----------------------------------------------------------------- menus *)

let letter items k =
  let k = norm k in
  let rec go i =
    if i >= Array.length items then -1
    else if String.length items.(i) > 0
         && norm (Char.code (String.get items.(i) 0)) = k then i
    else go (i + 1) in
  go 0

(* The common loop of the menus and of the buttons: [hl sel] toggles the
   highlight of the item [sel]; [prev] and [next] are the keys that move the
   selection; with [side] the keys left and right end the loop with -2 and -3
   (a pull down menu of a menu bar). Returns the item, or -1 for RUN/STOP. *)
let choose ?(side = false) hl prev next items first =
  let n = Array.length items in
  if n = 0 then invalid_arg "Ui: no items";
  let rec loop sel =
    hl sel;
    let k = key () in
    hl sel;
    if k = k_return then sel
    else if k = k_stop then -1
    else if k = prev then loop ((sel + n - 1) mod n)
    else if k = next then loop ((sel + 1) mod n)
    else if side && k = k_left then -2
    else if side && k = k_right then -3
    else begin
      let i = letter items k in
      if i >= 0 then i else loop sel
    end in
  loop (if first < 0 || first >= n then 0 else first)

let max_len items =
  let m = ref 0 in
  Array.iter (fun s -> if String.length s > !m then m := String.length s) items;
  !m

(* a row of items, each one written as " item " and a blank in between *)
let row_off items i =
  let o = ref 0 in
  for k = 0 to i - 1 do o := !o + String.length items.(k) + 3 done;
  !o

let row_width items =
  let n = Array.length items in
  row_off items (n - 1) + String.length items.(n - 1) + 2

let draw_row a x y items =
  Array.iteri
    (fun i s -> Screen.print_at ~color:a (x + row_off items i + 1) y s)
    items

let bar ?color ?(x = 0) y items =
  if Array.length items = 0 then invalid_arg "Ui.bar";
  let a = col color in
  let bw = row_width items in
  check "Ui.bar" x y bw 1;
  let buf = Bytes.create (2 * bw) in
  save_raw buf x y bw 1;
  cells a x y bw 1 0x20;
  draw_row a x y items;
  let hl i = invert (x + row_off items i) y (String.length items.(i) + 2) 1 in
  let r = choose hl k_left k_right items 0 in
  restore_raw buf x y bw 1;
  r

let pull_core side a title first x y items =
  let n = Array.length items in
  let w = max_len items + 4 in
  let win = match title with
      Some t -> open_ ~color:a ~title:t x y w (n + 2)
    | None -> open_ ~color:a x y w (n + 2) in
  Array.iteri (fun j s -> put win 1 j s) items;
  let r = choose ~side (highlight win) k_up k_down items first in
  close win;
  r

let pull ?color ?title ?(first = 0) x y items =
  pull_core false (col color) title first x y items

let menu ?color m =
  let n = Array.length m in
  if n = 0 then invalid_arg "Ui.menu";
  let a = col color in
  let titles = Array.map fst m in
  let bw = row_width titles in
  check "Ui.menu" 0 0 bw 1;
  let buf = Bytes.create (2 * bw) in
  save_raw buf 0 0 bw 1;
  cells a 0 0 bw 1 0x20;
  draw_row a 0 0 titles;
  let hlb i = invert (row_off titles i) 0 (String.length titles.(i) + 2) 1 in
  let result = ref None in
  let rec nav sel =
    hlb sel;
    let k = key () in
    hlb sel;
    if k = k_stop then ()
    else if k = k_left then nav ((sel + n - 1) mod n)
    else if k = k_right then nav ((sel + 1) mod n)
    else if k = k_return || k = k_down then drop sel
    else begin
      let i = letter titles k in
      if i >= 0 then drop i else nav sel
    end
  and drop sel =
    let items = snd m.(sel) in
    let x = imin (row_off titles sel) (40 - max_len items - 4) in
    hlb sel;
    let j = pull_core true a None 0 (imax x 0) 1 items in
    hlb sel;
    if j >= 0 then result := Some (sel, j)
    else if j = -2 then drop ((sel + n - 1) mod n)
    else if j = -3 then drop ((sel + 1) mod n)
    else nav sel in
  nav 0;
  restore_raw buf 0 0 bw 1;
  !result

(* ---------------------------------------------------- pop-ups and dialogs *)

let lines_of text =
  let l = String.split_on_char nl text in
  (l, List.length l, List.fold_left (fun m s -> imax m (String.length s)) 0 l)

(* the width of a window for an inside of [iw] columns and a title *)
let win_width iw title =
  let tl = match title with Some t -> String.length t + 4 | None -> 0 in
  imin 40 (imax (iw + 2) tl)

let put_lines win lines = List.iteri (fun j s -> put win 1 j s) lines

let popup ?color ?title text =
  let lines, n, tw = lines_of text in
  let w = win_width (tw + 2) title in
  let win = open_ ?color ?title ((40 - w) / 2) ((25 - n - 2) / 2) w (n + 2) in
  put_lines win lines;
  win

let message ?color ?title text =
  let win = popup ?color ?title text in
  ignore (key ());
  close win

let dialog ?color ?title ?(default = 0) text buttons =
  let nb = Array.length buttons in
  if nb = 0 then invalid_arg "Ui.dialog";
  let lines, n, tw = lines_of text in
  let bw = row_width buttons in
  let w = win_width (imax tw bw + 2) title in
  let h = n + 4 in
  let win = open_ ?color ?title ((40 - w) / 2) ((25 - h) / 2) w h in
  put_lines win lines;
  let c0 = (w - 2 - bw) / 2 in
  Array.iteri
    (fun i s -> put win (c0 + row_off buttons i + 1) (n + 1) s) buttons;
  let hl i =
    invert (win.x + 1 + c0 + row_off buttons i) (win.y + n + 2)
      (String.length buttons.(i) + 2) 1 in
  let r = choose hl k_left k_right buttons default in
  close win;
  r

let confirm ?color ?title text =
  dialog ?color ?title text [| "Yes"; "No" |] = 0

(* ---------------------------------------------------------- input fields *)

let printable c = (c >= 32 && c <= 95) || (c >= 193 && c <= 218)
let is_digit c = c >= 48 && c <= 57
let is_letter c = (c >= 65 && c <= 90) || (c >= 193 && c <= 218)

let any c = printable (Char.code c)
let digits c = is_digit (Char.code c)
let letters c = is_letter (Char.code c)
let alnum c = let c = Char.code c in is_digit c || is_letter c
let hex c =
  let c = Char.code c in
  is_digit c || (c >= 65 && c <= 70) || (c >= 193 && c <= 198)

let input ?color ?(filter = any) ?(accept = fun _ -> true) ?(init = "")
    x y width maxlen =
  check "Ui.input" x y width 1;
  if maxlen < 1 || String.length init > maxlen then invalid_arg "Ui.input";
  let a = col color in
  let buf = Bytes.create (2 * width) in
  save_raw buf x y width 1;
  let s = Bytes.make maxlen ' ' in
  Bytes.blit_string init 0 s 0 (String.length init);
  (* the cursor is never past the last character of a full field *)
  let draw len pos =
    let cp = imin pos (maxlen - 1) in
    let off = if cp < width then 0 else cp - width + 1 in
    cells a x y width 1 0x20;
    let n = imin width (len - off) in
    if n > 0 then Screen.print_at ~color:a x y (Bytes.sub_string s off n);
    xor_raw 128 x y width 1;
    xor_raw 128 (x + cp - off) y 1 1 in
  let rec loop len pos =
    draw len pos;
    let k = key () in
    if k = k_stop then None
    else if k = k_return then begin
      let r = Bytes.sub_string s 0 len in
      if accept r then Some r else loop len pos
    end
    else if k = k_left then loop len (if pos > 0 then pos - 1 else pos)
    else if k = k_right then loop len (if pos < len then pos + 1 else pos)
    else if k = k_home then loop len 0
    else if k = k_del then begin
      if pos > 0 then begin
        Bytes.blit s pos s (pos - 1) (len - pos);
        loop (len - 1) (pos - 1)
      end else loop len pos
    end
    else if k = k_inst then begin
      if pos < len then begin
        Bytes.blit s (pos + 1) s pos (len - pos - 1);
        loop (len - 1) pos
      end else loop len pos
    end
    else if printable k && filter (Char.chr k) && len < maxlen then begin
      Bytes.blit s pos s (pos + 1) (len - pos);
      Bytes.set s pos (Char.chr k);
      loop (len + 1) (pos + 1)
    end
    else loop len pos in
  let r = loop (String.length init) (String.length init) in
  restore_raw buf x y width 1;
  r

let input_int ?color ?(min = min_int) ?(max = max_int) ?init x y width =
  let filter c = digits c || Char.code c = 45 in
  let accept s =
    match int_of_string_opt s with
      Some n -> n >= min && n <= max
    | None -> false in
  let init = match init with Some n -> string_of_int n | None -> "" in
  match input ?color ~filter ~accept ~init x y width 6 with
    Some s -> Some (int_of_string s)
  | None -> None
