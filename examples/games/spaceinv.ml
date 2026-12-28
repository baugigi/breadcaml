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

(* Space Invaders for the C64: multicolor bitmap (aliens, bunkers, score),
   hardware sprites (ship, shots, bombs, UFO), SID sound effects.
   Joystick in port 2, or A / D / SPACE.
   Compile with:
     bcamlnat -O time c64lib.cma -kernal-off -mem 0xBFFF -stack 8 spaceinv.ml
     bcamlopt -o spaceinv.prg -lib c64 -stack 8 -kernal-off -mem 0xBFFF spaceinv.ml
   The graphics are in VIC bank 3 ($C000-$FFFF, G.BmapE000 G.Scr0000), which needs
   -kernal-off and -mem 0xBFFF so that the heap stays below $C000. *)
open C64
module G = Gfx
module S = Sprite
module Snd = Sound

(* ---------------------------------------------------------------- data *)

let rows = 4 and cols = 8
let n_al = rows * cols
let cw = 12 and ch = 10           (* alien cell, in multicolor pixels *)

(* aliens: 8 x 6 multicolor pixels, two animation frames per type *)
let art =
  [| [| [| "..3333.."; ".333333."; "33.33.33"; "33333333"; ".3.33.3."; "3......3" |];
        [| "..3333.."; ".333333."; "33.33.33"; "33333333"; "..3..3.."; ".3.33.3." |] |];
     [| [| "1.1..1.1"; "11111111"; "11.11.11"; "11111111"; ".111111."; ".1....1." |];
        [| "1.1..1.1"; "11111111"; "11.11.11"; "11111111"; ".111111."; "1.1..1.1" |] |];
     [| [| "..2222.."; "22222222"; "22.22.22"; "22222222"; "..2..2.."; ".2....2." |];
        [| "..2222.."; "22222222"; "22.22.22"; "22222222"; ".2.22.2."; "2......2" |] |] |]

let kind r = if r = 0 then 0 else if r < 3 then 1 else 2
let points r = if r = 0 then 30 else if r < 3 then 20 else 10

(* 3 x 5 digits *)
let font =
  [| "111101101101111"; "010110010010111"; "111001111100111";
     "111001111001111"; "101101111001001"; "111100111001111";
     "111100111101111"; "111001001001001"; "111101111101111";
     "111101111001111" |]

(* sprites: 12 x 21 multicolor pixels ('0' transparent, '1'/'3' shared, '2' own) *)
let sp rows =
  Array.init 21 (fun i -> if i < Array.length rows then rows.(i) else "000000000000")

let spr_ship =
  sp [| "000002200000"; "000022220000"; "000022220000"; "011122221110";
        "112222222211"; "122222222221"; "122222222221"; "111111111111" |]
let spr_shot = sp [| "000003300000"; "000003300000"; "000003300000"; "000001100000" |]
let spr_bomb = sp [| "000001100000"; "000003300000"; "000001100000"; "000003300000";
                     "000001100000" |]
let spr_ufo =
  sp [| "000022222200"; "002222222222"; "022222222222"; "221221221221";
        "222222222222"; "002220022200"; "000100001000" |]
let spr_boom =
  sp [| "030001100030"; "003001100300"; "000303303000"; "001133331100";
        "311333333113"; "001133331100"; "000303303000"; "003001100300";
        "030001100030" |]

let blk_ship = 16 and blk_shot = 17 and blk_bomb = 18 and blk_ufo = 19
and blk_boom = 20

(* ---------------------------------------------------------------- state *)

let seed = ref 12345
let rnd n =
  seed := (!seed * 25173 + 13849) land 0x7FFF;
  (!seed lsr 3) mod n

let alive = Array.make n_al true
let dx = Array.make n_al 0
let dy = Array.make n_al 0
let drawn = Array.make n_al false
let ox = ref 8 and oy = ref 24 and dir = ref 1
let frame = ref 0
let cur = ref 0
let left = ref n_al
let score = ref 0
let lives = ref 3
let wave = ref 0

let shipx = ref 148
let shot_on = ref false and shotx = ref 0 and shoty = ref 0
let bomb_on = [| false; false |]
let bombx = [| 0; 0 |] and bomby = [| 0; 0 |]
let ufo_on = ref false and ufox = ref 0 and ufo_t = ref 600
let boom_t = ref 0 and ship_t = ref 0
let shoot_t = ref 0 and expl_t = ref 0 and march_t = ref 0 and march_i = ref 0
let march = [| 0xA9; 0x80; 0x60; 0x40 |]

(* ---------------------------------------------------------------- drawing *)

let draw_art a x y =
  for j = 0 to 5 do
    let s = a.(j) in
    for i = 0 to 7 do
      let c = s.[i] in
      if c <> '.' then begin G.pen (Char.code c - Char.code '0'); G.plot (x + i) (y + j) end
    done
  done

let erase x y = G.pen 0; G.fill_rect x y (x + 7) (y + 5)

let draw_digit d x y =
  let s = font.(d) in
  for j = 0 to 4 do
    for i = 0 to 2 do
      if s.[j * 3 + i] = '1' then G.plot (x + i) (y + j)
    done
  done

let draw_number n x y =
  G.pen 0; G.fill_rect x y (x + 19) (y + 4);
  G.pen 1;
  let rec go n x =
    draw_digit (n mod 10) x y;
    if n >= 10 && x > 0 then go (n / 10) (x - 4) in
  go n (x + 16)

let show_score () = draw_number !score 2 2
let show_lives () = draw_number !lives 138 2

let bunker i =
  let x = 20 + i * 36 in
  G.pen 3; G.fill_rect x 150 (x + 13) 157;
  G.pen 0; G.fill_rect (x + 4) 154 (x + 9) 157

let new_wave () =
  for i = 0 to n_al - 1 do alive.(i) <- true; drawn.(i) <- false done;
  left := n_al; cur := 0; dir := 1; ox := 8;
  oy := 24 + (if !wave > 4 then 4 else !wave) * 8;
  G.pen 0; G.fill_rect 0 12 159 148;
  for i = 0 to 3 do bunker i done;
  shot_on := false; bomb_on.(0) <- false; bomb_on.(1) <- false

(* ---------------------------------------------------------------- sound *)

let sound_setup () =
  Snd.init ~detect_clock:false (); Snd.volume 15;
  Snd.waveform 1 Snd.pulse; Snd.pulse_width 1 2048;
  Snd.adsr 1 ~a:0 ~d:3 ~s:0 ~r:3;
  Snd.waveform 2 Snd.noise; Snd.adsr 2 ~a:0 ~d:6 ~s:4 ~r:6;
  Snd.waveform 3 Snd.tri; Snd.adsr 3 ~a:0 ~d:4 ~s:0 ~r:2

let snd_shoot () = shoot_t := 6; Snd.freq_raw 1 ~hi:0x40 ~lo:0; Snd.gate 1 true
let snd_boom () =
  expl_t := 18; Snd.waveform 2 Snd.noise; Snd.freq_raw 2 ~hi:0x20 ~lo:0; Snd.gate 2 true
let snd_march () =
  march_t := 3; march_i := (!march_i + 1) land 3;
  Snd.freq_raw 3 ~hi:3 ~lo:march.(!march_i); Snd.gate 3 true

let sound_tick () =
  if !shoot_t > 0 then begin
    decr shoot_t; Snd.freq_raw 1 ~hi:(0x20 + !shoot_t * 4) ~lo:0;
    if !shoot_t = 0 then Snd.gate 1 false
  end;
  if !expl_t > 0 then begin
    decr expl_t; Snd.freq_raw 2 ~hi:(4 + !expl_t) ~lo:0;
    if !expl_t = 0 then Snd.gate 2 false
  end else if !ufo_on then begin
    Snd.waveform 2 Snd.pulse;
    Snd.freq_raw 2 ~hi:(if !frame land 1 = 0 then 0x30 else 0x38) ~lo:0; Snd.gate 2 true
  end;
  if !march_t > 0 then begin
    decr march_t; if !march_t = 0 then Snd.gate 3 false
  end

(* ---------------------------------------------------------------- game logic *)

let screen_x mx = (mx - 5) * 2        (* sprite x for a bitmap column *)

let kill_alien i =
  alive.(i) <- false; decr left;
  erase dx.(i) dy.(i);
  score := !score + points (i / cols);
  show_score (); snd_boom ()

let step_alien () =
  (* one alien per frame, as in the arcade original *)
  let i = !cur in
  if alive.(i) then begin
    if drawn.(i) then erase dx.(i) dy.(i);
    let x = !ox + (i mod cols) * cw and y = !oy + (i / cols) * ch in
    draw_art art.(kind (i / cols)).(!frame land 1) x y;
    dx.(i) <- x; dy.(i) <- y; drawn.(i) <- true
  end;
  incr cur;
  if !cur >= n_al then begin
    cur := 0; frame := !frame + 1; snd_march ();
    (* extent of the formation *)
    let lo = ref cols and hi = ref (-1) in
    for c = 0 to cols - 1 do
      for r = 0 to rows - 1 do
        if alive.(r * cols + c) then begin
          if c < !lo then lo := c;
          if c > !hi then hi := c
        end
      done
    done;
    if !hi >= 0 then begin
      let l = !ox + !lo * cw and r = !ox + !hi * cw + 8 in
      if (!dir > 0 && r >= 157) || (!dir < 0 && l <= 2) then begin
        dir := - !dir; oy := !oy + 4
      end else ox := !ox + 2 * !dir
    end
  end;
  if !left > 0 then
    while not alive.(!cur) && !cur < n_al - 1 do incr cur done

let try_hit_alien mx my =
  let rx = mx - !ox and ry = my - !oy in
  if rx >= 0 && ry >= 0 then begin
    let c = rx / cw and r = ry / ch in
    if c < cols && r < rows && rx mod cw < 8 && ry mod ch < 6
       && alive.(r * cols + c) then (kill_alien (r * cols + c); true)
    else false
  end else false

let erode mx my =
  G.pen 0; G.fill_rect (mx - 1) (my - 1) (mx + 1) (my + 2)

let fire_bomb () =
  let b = if not bomb_on.(0) then 0 else if not bomb_on.(1) then 1 else -1 in
  if b >= 0 && !left > 0 then begin
    let c = rnd cols in
    let r = ref (rows - 1) in
    while !r >= 0 && not alive.(!r * cols + c) do decr r done;
    if !r >= 0 then begin
      bomb_on.(b) <- true;
      bombx.(b) <- screen_x (!ox + c * cw + 4);
      bomby.(b) <- !oy + !r * ch + 6;
      S.enable (2 + b) true
    end
  end

let move_ship () =
  let j = Key.joy 2 in
  let k = Key.get () in
  if j land Key.joy_left <> 0 || k = 'a' then shipx := !shipx - 3;
  if j land Key.joy_right <> 0 || k = 'd' then shipx := !shipx + 3;
  if !shipx < 0 then shipx := 0;
  if !shipx > 296 then shipx := 296;
  S.move 0 !shipx 176;
  if (j land Key.joy_fire <> 0 || k = ' ') && not !shot_on then begin
    shot_on := true; shotx := !shipx; shoty := 170;
    S.enable 1 true; snd_shoot ()
  end

let move_shot () =
  if !shot_on then begin
    shoty := !shoty - 6;
    S.move 1 !shotx !shoty;
    let mx = !shotx / 2 + 5 in
    if !shoty < 14 then (shot_on := false; S.enable 1 false)
    else if try_hit_alien mx !shoty then (shot_on := false; S.enable 1 false)
    else if !shoty > 146 && !shoty < 160 && G.point mx !shoty <> 0 then begin
      erode mx !shoty; shot_on := false; S.enable 1 false
    end
  end

let move_bombs () =
  for b = 0 to 1 do
    if bomb_on.(b) then begin
      bomby.(b) <- bomby.(b) + 3;
      S.move (2 + b) bombx.(b) bomby.(b);
      let mx = bombx.(b) / 2 + 5 in
      if bomby.(b) > 196 then (bomb_on.(b) <- false; S.enable (2 + b) false)
      else if bomby.(b) > 146 && bomby.(b) < 160 && G.point mx (bomby.(b) + 5) <> 0
      then begin
        erode mx (bomby.(b) + 5); bomb_on.(b) <- false; S.enable (2 + b) false
      end
    end
  done

let move_ufo () =
  if !ufo_on then begin
    ufox := !ufox + 2;
    S.move 4 !ufox 14;
    if !ufox > 300 then (ufo_on := false; S.enable 4 false)
    else if !shot_on && !shoty < 30 && S.hit_sprites () land 0b10010 = 0b10010 then begin
      ufo_on := false; S.enable 4 false; shot_on := false; S.enable 1 false;
      score := !score + 50 * (1 + rnd 6); show_score (); snd_boom ()
    end
  end else begin
    decr ufo_t;
    if !ufo_t <= 0 then begin
      ufo_on := true; ufox := 0; ufo_t := 500 + rnd 400; S.enable 4 true
    end
  end

let lose_life () =
  decr lives; show_lives ();
  boom_t := 40; snd_boom ();
  S.assign 0 blk_boom; S.color 0 2

let setup () =
  G.init ~mode:G.Multicolor (G.BmapE000 G.Scr0000);
  G.background 0; G.colors ~ink:5 ~paper:2; G.fill_color 7;
  G.clear ();
  S.setup (G.BmapE000 G.Scr0000);
  S.define_art_mc blk_ship spr_ship; S.define_art_mc blk_shot spr_shot;
  S.define_art_mc blk_bomb spr_bomb; S.define_art_mc blk_ufo spr_ufo;
  S.define_art_mc blk_boom spr_boom;
  S.mcolors 1 7;
  S.assign 0 blk_ship; S.assign 1 blk_shot; S.assign 2 blk_bomb;
  S.assign 3 blk_bomb; S.assign 4 blk_ufo;
  S.color 0 5; S.color 1 1; S.color 2 2; S.color 3 2; S.color 4 10;
  for i = 0 to 4 do S.multicolor i true done;
  sound_setup ()

let play () =
  score := 0; lives := 3; wave := 0; shipx := 148;
  new_wave (); show_score (); show_lives ();
  S.assign 0 blk_ship; S.color 0 5; S.enable 0 true;
  let over = ref false in
  while not !over do
    Snd.wait_frame ();
    sound_tick ();
    if !boom_t > 0 then begin
      decr boom_t;
      if !boom_t = 0 then (S.assign 0 blk_ship; S.color 0 5;
                           if !lives = 0 then over := true)
    end else begin
      move_ship ()
    end;
    move_shot (); move_bombs (); move_ufo ();
    if !boom_t = 0 then
      for b = 0 to 1 do
        if bomb_on.(b) && bomby.(b) > 170 && abs (bombx.(b) - !shipx) < 20 then begin
          bomb_on.(b) <- false; S.enable (2 + b) false; lose_life ()
        end
      done;
    if rnd 40 = 0 then fire_bomb ();
    step_alien ();
    if !oy + (rows - 1) * ch + 6 >= 168 then over := true;
    if !left = 0 then (incr wave; new_wave ())
  done

let () =
  setup ();
  while true do
    play ();
    (* game over: wait for a key or fire *)
    Snd.silence ();
    for i = 0 to 4 do S.enable i false done;
    G.pen 2; G.rect 40 60 119 120;
    while Key.get () = '\000' && Key.joy 2 land Key.joy_fire = 0 do Snd.wait_frame () done;
    G.clear (); Snd.volume 15
  done
