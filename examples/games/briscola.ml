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

(* Briscola (two players, 40 Italian cards) against the C64.

   Graphics: text mode, uppercase/graphics character set, colored cards.
   Strategy of the C64:
   - card counting: it knows which cards are out of play;
   - while the stock lasts: determinization (Monte Carlo). The human's hand
     and the stock are sampled among the unseen cards, each candidate card is
     tried in several simulated games with a greedy policy, and the best
     average score wins;
   - when the stock is empty the human's hand is known exactly, and the best
     card is found by a complete minimax search.
   Keys: 1, 2, 3 to play a card.
   Compile with:  bcamlopt -lib c64 -mem 0xCFFF briscola.ml
   or             bcamlnat -O time c64lib.cma -mem 0xCFFF briscola.ml *)
open C64
module Scr = Screen

(* ------------------------------------------------------------- cards *)

(* card = suit * 10 + rank; suits: 0 denari, 1 coppe, 2 spade, 3 bastoni;
   rank 0..9 in order of strength: 2 4 5 6 7 Fante Cavallo Re Tre Asso *)
let suit c = c / 10
let rk c = c mod 10
let pts c = match rk c with 5 -> 2 | 6 -> 3 | 7 -> 4 | 8 -> 10 | 9 -> 11 | _ -> 0

let trump = ref 0                         (* suit of the briscola *)
let is_trump c = suit c = !trump

(* does the second card (follower) take the trick led with the first? *)
let beats l f = if suit f = suit l then rk f > rk l else is_trump f

let rec remove c = function
  | [] -> []
  | x :: t -> if x = c then t else x :: remove c t

(* random numbers: 15-bit linear congruential generator *)
let seed = ref 4321
let rnd n =
  seed := (!seed * 25173 + 13849) land 0x7FFF;
  (!seed lsr 2) mod n

(* ------------------------------------------------------------- policy *)

(* cost of giving a card away: low values and non trumps first *)
let cost c = pts c * 4 + rk c + (if is_trump c then 40 else 0)

let cheapest = function
  | [] -> -1
  | x :: t -> List.fold_left (fun b c -> if cost c < cost b then c else b) x t

(* greedy play used in the simulations *)
let lead_policy h = cheapest h

let follow_policy h l =
  let winners = List.filter (fun c -> beats l c) h in
  match winners with
  | [] -> cheapest h
  | _ ->
    let w = cheapest winners in
    if not (is_trump w) || pts l >= 4 then w else cheapest h

(* ------------------------------------------------------------- simulation *)

(* plays to the end both sides with the greedy policy; the result is
   (points of C64 - points of the human). st = stock (the briscola is last) *)
let rec playout mh oh st lead_me acc =
  match mh with
  | [] -> acc
  | _ ->
    let cm, co =
      if lead_me then (let c = lead_policy mh in (c, follow_policy oh c))
      else (let d = lead_policy oh in (follow_policy mh d, d)) in
    finish cm co mh oh st lead_me acc

and finish cm co mh oh st lead_me acc =
  let l = if lead_me then cm else co and f = if lead_me then co else cm in
  let fwin = beats l f in
  let me_wins = if lead_me then not fwin else fwin in
  let v = pts cm + pts co in
  let acc = if me_wins then acc + v else acc - v in
  let mh = remove cm mh and oh = remove co oh in
  match st with
  | a :: b :: rest ->
    if me_wins then playout (a :: mh) (b :: oh) rest true acc
    else playout (b :: mh) (a :: oh) rest false acc
  | _ -> playout mh oh [] me_wins acc

(* ------------------------------------------------------------- exact search *)

(* both hands known, empty stock: value for the C64 with perfect play *)
let rec solve mh oh lead_me =
  match mh with
  | [] -> 0
  | _ ->
    if lead_me then
      List.fold_left (fun best c ->
          let v = List.fold_left (fun worst d -> max_pair c d worst mh oh true) 1000 oh in
          if v > best then v else best) (-1000) mh
    else
      List.fold_left (fun best d ->
          let v = List.fold_left (fun b c -> min_pair c d b mh oh) (-1000) mh in
          if v < best then v else best) 1000 oh

(* C64 leads c and the human answers d: keeps the minimum for the C64 *)
and max_pair c d worst mh oh _ =
  let me_wins = not (beats c d) in
  let v = pts c + pts d in
  let r = solve (remove c mh) (remove d oh) me_wins in
  let t = if me_wins then v + r else r - v in
  if t < worst then t else worst

(* the human leads d and the C64 answers c: keeps the maximum for the C64 *)
and min_pair c d b mh oh =
  let me_wins = beats d c in
  let v = pts c + pts d in
  let r = solve (remove c mh) (remove d oh) me_wins in
  let t = if me_wins then v + r else r - v in
  if t > b then t else b

(* ------------------------------------------------------------- the C64 plays *)

let played = Array.make 40 false          (* cards already out of play *)
let top = ref 0                           (* next card of the stock *)
let deck = Array.make 40 0

let rec insert x = function
  | [] -> [x]
  | y :: t as l -> if x <= y then x :: l else y :: insert x t

let shuffle_list l =
  let a = Array.of_list l in
  for i = Array.length a - 1 downto 1 do
    let j = rnd (i + 1) in
    let t = a.(i) in a.(i) <- a.(j); a.(j) <- t
  done;
  Array.to_list a

let rec take n l = if n = 0 then [] else match l with [] -> [] | x :: t -> x :: take (n - 1) t
let rec drop n l = if n = 0 then l else match l with [] -> [] | _ :: t -> drop (n - 1) t

let samples = 6

(* [led] is the card played by the human on the table, or -1 *)
let c64_choose hand led =
  let stock_n = 40 - !top in
  let tcard = deck.(39) in
  let pool = ref [] in
  for c = 39 downto 0 do
    if not played.(c) && c <> led && not (List.mem c hand)
       && (c <> tcard || stock_n = 0) then pool := c :: !pool
  done;
  let osz = List.length hand - (if led >= 0 then 1 else 0) in
  match hand with
  | [c] -> c
  | _ ->
    if stock_n = 0 then begin
      (* exact: the pool is the human hand *)
      let best = ref (-1) and bv = ref (-10000) in
      List.iter (fun c ->
          let v =
            if led < 0 then
              List.fold_left (fun w d -> max_pair c d w hand !pool true) 1000 !pool
            else begin
              let me_wins = beats led c in
              let r = solve (remove c hand) !pool me_wins in
              let t = pts c + pts led in
              if me_wins then t + r else r - t
            end in
          let v = v * 8 - cost c in
          if v > !bv then (bv := v; best := c)) hand;
      !best
    end else begin
      let total = Array.make 3 0 in
      let cands = Array.of_list hand in
      for s = 1 to samples do
        let p = shuffle_list !pool in
        let oh = take osz p in
        let st = drop osz p @ (if stock_n > 0 then [tcard] else []) in
        Array.iteri (fun i c ->
            let v =
              if led < 0 then
                finish c (follow_policy oh c) (remove c hand)
                  (remove (follow_policy oh c) oh) st true 0
              else finish c led (remove c hand) oh st false 0 in
            total.(i) <- total.(i) + v) cands
      done;
      let best = ref (-1) and bv = ref (-16000) in
      Array.iteri (fun i c ->
          let v = total.(i) * 4 - cost c * samples in
          if v > !bv then (bv := v; best := c)) cands;
      !best
    end

(* ------------------------------------------------------------- screen *)

let suit_color s = match s with 0 -> 7 | 1 -> 2 | 2 -> 14 | _ -> 5

(* Every glyph is an element of the UPPERCASE/GRAPHICS character set, that is
   the {e unshifted} one: the glyphs are named with the mnemonic PETSCII
   constants of [Char.Unshifted] (which include those of [Char.Common]) and
   are converted to screen codes by [Scr.put_char] ([Scr.code_of_char]).
   Raw screen codes are not used any more, as the same code shows different
   glyphs in the two sets.  The set is selected by [Scr.lower_case false]
   (see [init_screen]); the BreadCaml default one is the shifted set.

   Letters need care: char and string literals are translated by the
   preprocessor to the typeable characters of the SHIFTED set, so ['F'] is the
   graphic PETSCII 198, whereas the capital F of the unshifted set is the
   PETSCII 70, written ['f'].  Hence, in this file, the text to be shown on
   the screen is written in lowercase. *)
module U = Char.Unshifted

let suit_char s = match s with 0 -> U.dmd | 1 -> U.hea | 2 -> U.spd | _ -> U.clb
let rank_char r = match r with
  | 0 -> '2' | 1 -> '4' | 2 -> '5' | 3 -> '6' | 4 -> '7'
  | 5 -> 'f' | 6 -> 'c' | 7 -> 'r' | 8 -> '3' | _ -> 'a'

let putc x y ch col = Scr.put_char x y ch; Scr.put_color x y col

(* the uppercase set is selected once, before drawing anything *)
let init_screen () = Scr.lower_case false

let draw_card x y c =
  let s = suit c and r = rk c in
  let sc = suit_color s in
  putc x y U.tlc 1; putc (x + 4) y U.trc 1;
  putc x (y + 3) U.blc 1; putc (x + 4) (y + 3) U.brc 1;
  for i = 1 to 3 do putc (x + i) y U.chl 1; putc (x + i) (y + 3) U.chl 1 done;
  putc x (y + 1) U.cvl 1; putc (x + 4) (y + 1) U.cvl 1;
  putc x (y + 2) U.cvl 1; putc (x + 4) (y + 2) U.cvl 1;
  putc (x + 1) (y + 1) (rank_char r) sc; putc (x + 2) (y + 1) ' ' sc;
  putc (x + 3) (y + 1) (suit_char s) sc;
  putc (x + 1) (y + 2) (suit_char s) sc; putc (x + 2) (y + 2) ' ' sc;
  putc (x + 3) (y + 2) (rank_char r) sc

let draw_back x y =
  putc x y U.tlc 14; putc (x + 4) y U.trc 14;
  putc x (y + 3) U.blc 14; putc (x + 4) (y + 3) U.brc 14;
  for i = 1 to 3 do putc (x + i) y U.chl 14; putc (x + i) (y + 3) U.chl 14 done;
  for j = 1 to 2 do
    putc x (y + j) U.cvl 14; putc (x + 4) (y + j) U.cvl 14;
    for i = 1 to 3 do putc (x + i) (y + j) U.chk 6 done
  done

let blank x y =
  for j = 0 to 3 do for i = 0 to 4 do putc (x + i) (y + j) ' ' 1 done done

let clear_line y = for x = 0 to 39 do putc x y ' ' 1 done
let msg y s = clear_line y; Scr.print_at ~color:1 2 y s

(* positions *)
let hx i = 3 + i * 7                       (* x of the i-th card of a hand *)
let c64_y = 2 and me_y = 19 and tab_y = 9

let wait_jiffies n =
  let t = ref (Hw.Mem.peek 0xA2) in
  let k = ref 0 in
  while !k < n do
    let u = Hw.Mem.peek 0xA2 in
    if u <> !t then (t := u; incr k)
  done

let show_hands c64h meh =
  for i = 0 to 2 do
    if i < List.length c64h then draw_back (hx i) c64_y else blank (hx i) c64_y;
    if i < List.length meh then draw_card (hx i) me_y (List.nth meh i)
    else blank (hx i) me_y
  done;
  clear_line 24;
  for i = 0 to List.length meh - 1 do
    putc (hx i + 2) 24 (Char.chr (Char.code '1' + i)) 15
  done

let show_stock () =
  let n = 40 - !top in
  blank 27 6; blank 33 6;
  if n > 0 then begin
    draw_card 27 6 deck.(39);
    if n > 1 then draw_back 33 6
  end;
  Scr.print_at ~color:15 34 10 "   ";
  if n > 1 then Scr.print_at ~color:15 34 10 (string_of_int n)

let show_score a b =
  Scr.print_at ~color:7 2 0 "c64:    ";
  Scr.print_at ~color:7 7 0 (string_of_int a);
  Scr.print_at ~color:7 28 0 "tu:    ";
  Scr.print_at ~color:7 32 0 (string_of_int b)

(* ------------------------------------------------------------- game *)

let rec ask meh =
  let k = Key.wait () in
  let n = Char.code k - Char.code '1' in
  if n >= 0 && n < List.length meh then n else ask meh

let draw_one () =
  let c = deck.(!top) in incr top; c

let play_game () =
  (* shuffle *)
  for i = 0 to 39 do deck.(i) <- i; played.(i) <- false done;
  for i = 39 downto 1 do
    let j = rnd (i + 1) in
    let t = deck.(i) in deck.(i) <- deck.(j); deck.(j) <- t
  done;
  trump := suit deck.(39);
  top := 0;
  let c64h = ref [] and meh = ref [] in
  for _ = 1 to 3 do
    meh := insert (draw_one ()) !meh;
    c64h := insert (draw_one ()) !c64h
  done;
  let sc64 = ref 0 and sme = ref 0 in
  let me_leads = ref (rnd 2 = 0) in
  Scr.clear (); Scr.background 6; Scr.border 6;
  show_score 0 0; show_stock ();
  while !c64h <> [] do
    show_hands !c64h !meh;
    let cm, cc =
      if !me_leads then begin
        msg 14 "tocca a te: scegli 1-3";
        let i = ask !meh in
        let c = List.nth !meh i in
        meh := remove c !meh; show_hands !c64h !meh;
        draw_card 21 tab_y c;
        msg 14 "il c64 risponde...";
        let r = c64_choose !c64h c in
        c64h := remove r !c64h;
        draw_card 13 tab_y r;
        (c, r)
      end else begin
        msg 14 "il c64 pensa...";
        let r = c64_choose !c64h (-1) in
        c64h := remove r !c64h; show_hands !c64h !meh;
        draw_card 13 tab_y r;
        msg 14 "rispondi: scegli 1-3";
        let i = ask !meh in
        let c = List.nth !meh i in
        meh := remove c !meh; show_hands !c64h !meh;
        draw_card 21 tab_y c;
        (c, r)
      end in
    played.(cm) <- true; played.(cc) <- true;
    let me_wins =
      if !me_leads then not (beats cm cc) else beats cc cm in
    let v = pts cm + pts cc in
    if me_wins then sme := !sme + v else sc64 := !sc64 + v;
    show_score !sc64 !sme;
    msg 14 (if me_wins then "prendi tu" else "prende il c64");
    wait_jiffies 90;
    blank 13 tab_y; blank 21 tab_y;
    me_leads := me_wins;
    if !top < 40 then begin
      let a = draw_one () in
      let b = draw_one () in
      if me_wins then (meh := insert a !meh; c64h := insert b !c64h)
      else (c64h := insert a !c64h; meh := insert b !meh);
      show_stock ()
    end
  done;
  show_hands [] [];
  msg 14 (if !sme > !sc64 then "hai vinto!" else if !sme < !sc64 then "ha vinto il c64"
          else "pareggio");
  msg 16 "premi un tasto";
  ignore (Key.wait ())

let () =
  init_screen (); Scr.clear (); Scr.background 6; Scr.border 6;
  Scr.print_at ~color:7 15 8 "briscola";
  Scr.print_at ~color:1 8 12 "premi un tasto per iniziare";
  let n = ref 0 in
  while Key.get () = '\000' do incr n done;
  seed := !n land 0x7FFF;
  while true do play_game () done
