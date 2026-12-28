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

module Hw = C64_hw

external prim_setup : int -> int -> unit = "caml_nonstd_vec_setup"
external prim_transform : bytes -> int -> int -> int -> unit
  = "caml_nonstd_vec_transform"
external prim_draw : bytes -> int -> int -> int = "caml_nonstd_vec_draw"
external prim_compose : bytes -> bytes -> bytes -> unit
  = "caml_nonstd_vec_compose"
external prim_load : string -> int -> int -> int = "caml_nonstd_vec_load"

(* ---- numbers: 2 bytes, little endian, two's complement ---- *)

let set16 m off v =
  Bytes.unsafe_set m off (Char.unsafe_chr (v land 255));
  Bytes.unsafe_set m (off + 1) (Char.unsafe_chr ((v asr 8) land 255))

(* sin of 0..90 degrees * 256 (Q8.8, 256 = 1.0). Not a string: the literals are
   converted to PETSCII. *)
let qsin = [|
    0; 4; 9; 13; 18; 22; 27; 31; 36; 40; 44; 49; 53; 58; 62; 66; 71; 75; 79; 83; 88; 92;
    96; 100; 104; 108; 112; 116; 120; 124; 128; 132; 136; 139; 143; 147; 150; 154; 158;
    161; 165; 168; 171; 175; 178; 181; 184; 187; 190; 193; 196; 199; 202; 204; 207; 210;
    212; 215; 217; 219; 222; 224; 226; 228; 230; 232; 234; 236; 237; 239; 241; 242; 243;
    245; 246; 247; 248; 249; 250; 251; 252; 253; 254; 254; 255; 255; 255; 256; 256; 256;
    256
|]

(* sin of [d] degrees as a Q8.8 integer (-256..256) *)
let sin16 d =
  let d = d mod 360 in
  let d = if d < 0 then d + 360 else d in
  if d <= 90 then qsin.(d)
  else if d <= 180 then qsin.(180 - d)
  else if d <= 270 then - qsin.(d - 180)
  else - qsin.(360 - d)

module Mat = struct
  type t = bytes

  (* 12 bytes: a b c d (Q8.8) e f (integers); a = d = 1.0 = $0100 *)
  let size = 12

  let identity m =
    if Bytes.length m <> size then invalid_arg "C64.Vec.Mat";
    Bytes.fill m 0 size '\000';
    Bytes.unsafe_set m 1 '\001';       (* a *)
    Bytes.unsafe_set m 7 '\001'        (* d *)

  let create () = let m = Bytes.create size in identity m; m

  let translate m dx dy =
    identity m;
    set16 m 8 dx;
    set16 m 10 dy

  (* the coefficient s / 256 in Q8.8 is s *)
  let scale m sx sy =
    identity m;
    set16 m 0 sx;
    set16 m 6 sy

  let rotate m deg =
    identity m;
    let c = sin16 (deg + 90) and s = sin16 deg in
    set16 m 0 c;                        (* a =  cos *)
    set16 m 2 (- s);                    (* b = -sin *)
    set16 m 4 s;                        (* c =  sin *)
    set16 m 6 c                         (* d =  cos *)

  let mul dst a b =
    if Bytes.length dst <> size || Bytes.length a <> size || Bytes.length b <> size
    then invalid_arg "C64.Vec.Mat.mul";
    prim_compose dst a b

  let rotate_about m deg cx cy =
    let t1 = create () and r = create () and t2 = create () in
    translate t1 cx cy; rotate r deg; translate t2 (-cx) (-cy);
    mul r r t2;
    mul m t1 r

  let scale_about m sx sy cx cy =
    let t1 = create () and r = create () and t2 = create () in
    translate t1 cx cy; scale r sx sy; translate t2 (-cx) (-cy);
    mul r r t2;
    mul m t1 r
end

(* ---- the scene ---- *)

let seg_size = 9

let b_page = ref 0           (* arena *)
let b_off = ref 0
let cap = ref 0
let n = ref 0
let ready = ref false

(* Address of the byte [k] of the segment [i], as page and offset.

   The former code had three products by [seg_size] for every byte read or
   written (two of them in the page, one in the offset), and a 6502 has no
   multiplication: each product took hundreds of cycles, more than the access
   itself, so that [add] (nine bytes) cost from 37 ms (bcamlopt) to 88 ms
   (bcamlc).  Now the address of the segment is computed once per call and the
   byte [k] is reached by an addition:
   - [seg_lo i] is the offset of the segment inside its page group: with
     seg_size = 9 = 8 + 1, [9 * a] is [(a lsl 3) + a] (THE SHIFTS ASSUME
     seg_size = 9); it is at most 255*9 + 255, and the arena starts at
     [b_page], [b_off];
   - [seg_pg i lo] is the page of that offset, [lo lsr 8] included;
   - the byte [k] is at [q = (lo land 255) + k]: page [pg + (q lsr 8)] and
     offset [q land 255] ([k] < 9, so [q] < 264).
   The result is exactly the old [addr_page]/[addr_off], since
   (lo + k) lsr 8 = lo lsr 8 + ((lo land 255) + k) lsr 8.
   There is no global state (no cursor): an experiment with a global cursor
   in two new top-level refs made the 6502 [ocamlopt] build of this module
   unreliable (see the commit message), so every value is a local one. *)
let seg_lo i = ((i land 255) lsl 3) + (i land 255) + !b_off
let seg_pg i lo = !b_page + ((i lsr 8) lsl 3) + (i lsr 8) + (lo lsr 8)

(* byte [k] of the segment whose page is [p] and offset [o] *)
let pk p o k v =
  let q = o + k in
  Hw.Mem.unsafe_poke_at (p + (q lsr 8)) (q land 255) v
let pg p o k =
  let q = o + k in
  Hw.Mem.peek_at_view (p + (q lsr 8)) (q land 255)

(* the 16-bit little-endian value [v] in the bytes [k], [k + 1] *)
let pk16 p o k v =
  pk p o k (v land 255);
  pk p o (k + 1) ((v asr 8) land 255)

let rd i k = let lo = seg_lo i in pg (seg_pg i lo) (lo land 255) k
let wr i k v = let lo = seg_lo i in pk (seg_pg i lo) (lo land 255) k v

let init ~page ~off ~segments =
  if segments < 1 || segments > 7281 || page < 0 || page > 255
     || off < 0 || off > 255 then invalid_arg "C64.Vec.init";
  (* the first byte after the arena: page, off *)
  let lo = (segments land 255) * seg_size + off in
  let ep = page + (segments lsr 8) * seg_size + (lo lsr 8)
  and eo = lo land 255 in
  if ep > 256 || (ep = 256 && eo > 0) then invalid_arg "C64.Vec.init: past $FFFF";
  let lp = if eo = 0 then ep - 1 else ep
  and lof = if eo = 0 then 255 else eo - 1 in         (* the last byte *)
  if page <= 0xDF && lp >= 0xD0 then invalid_arg "C64.Vec.init: I/O area";
  (* poke raises Invalid_argument below the end of the stack; the CPU must
     read back what it writes (not a ROM) at both ends *)
  let probe p o =
    Hw.Mem.poke_at p o 0xA5;
    let a = Hw.Mem.peek_at_view p o in
    Hw.Mem.poke_at p o 0x5A;
    let b = Hw.Mem.peek_at_view p o in
    if a <> 0xA5 || b <> 0x5A then invalid_arg "C64.Vec.init: not RAM" in
  probe page off;
  probe lp lof;
  b_page := page; b_off := off; cap := segments; n := 0; ready := true;
  prim_setup page off

let chk_ready () = if not !ready then failwith "C64.Vec: no scene (init)"
let capacity () = !cap
let count () = !n
let clear () = n := 0

let chk_idx i =
  chk_ready ();
  if i < 0 || i >= !n then invalid_arg "C64.Vec: segment"

let put_coord i k v =
  let lo = seg_lo i in
  pk16 (seg_pg i lo) (lo land 255) (1 + 2 * k) v

let add x1 y1 x2 y2 =
  chk_ready ();
  if !n >= !cap then failwith "C64.Vec.add: the scene is full";
  let i = !n in
  (* the address of the segment once; the coordinates, then the flag (the
     segment is in use) last, as before *)
  let lo = seg_lo i in
  let p = seg_pg i lo and o = lo land 255 in
  pk16 p o 1 x1; pk16 p o 3 y1; pk16 p o 5 x2; pk16 p o 7 y2;
  pk p o 0 1;
  n := i + 1;
  i

(* [load table count]: the polylines of [table] (see c64_vec.mli) as at most
   [count] segments from the end of the scene, decoded by an assembly routine
   that writes the arena directly.  The room is checked here, before: the
   routine does not write more than [count] segments, whatever the table says. *)
let load table count =
  chk_ready ();
  if count < 0 || !n + count > !cap then
    failwith "C64.Vec.load: the scene is full";
  let first = !n in
  n := first + prim_load table first count;
  first

let chk_k k = if k < 0 || k > 3 then invalid_arg "C64.Vec: coordinate index"

let coord i k =
  chk_idx i; chk_k k;
  let o = 1 + 2 * k in
  let sl = seg_lo i in
  let p = seg_pg i sl and so = sl land 255 in
  let lo = pg p so o and hi = pg p so (o + 1) in
  let hi = if hi >= 128 then hi - 256 else hi in
  (* [hi lsl 8] is [hi * 256] here (|hi| < 64), without the product *)
  if hi >= 64 then 16383 else if hi < -64 then -16384 else (hi lsl 8) + lo

let set i k v =
  chk_idx i; chk_k k;
  put_coord i k v

let used i = chk_idx i; rd i 0 land 1 <> 0
let delete i = chk_idx i; wr i 0 (rd i 0 land 0xFE)
let selected i = chk_idx i; rd i 0 land 2 <> 0
let select i b =
  chk_idx i;
  let f = rd i 0 in
  wr i 0 (if b then f lor 2 else f land 0xFD)

let compact () =
  chk_ready ();
  let j = ref 0 in
  for i = 0 to !n - 1 do
    if rd i 0 land 1 <> 0 then begin
      if !j <> i then for k = 0 to seg_size - 1 do wr !j k (rd i k) done;
      incr j
    end
  done;
  n := !j;
  !j

let chk_mat m = if Bytes.length m <> Mat.size then invalid_arg "C64.Vec: matrix"

let range name first cnt =
  chk_ready ();
  let first = match first with Some f -> f | None -> 0 in
  let cnt = match cnt with Some c -> c | None -> !n - first in
  if first < 0 || cnt < 0 || first + cnt > !n then invalid_arg name;
  (first, cnt)

let transform m ?(selected = false) ?first ?count () =
  chk_mat m;
  let (first, cnt) = range "C64.Vec.transform" first count in
  prim_transform m first cnt (if selected then 1 else 0)

let draw m ?first ?count () =
  chk_mat m;
  let (first, cnt) = range "C64.Vec.draw" first count in
  prim_draw m first cnt
