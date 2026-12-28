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

module Hw = C64_hw

(* The primitives (asm/c64lib_reu.asm). C64 addresses are (page, off) pairs and
   REU addresses are (hi, lo) pairs with address = hi * 8192 + lo, because the
   OCaml integers of BreadCaml have 15 bits. *)
external stash_b : bytes -> int -> int -> int -> int -> int
  = "caml_nonstd_reu_stash_b"
external fetch_b : bytes -> int -> int -> int -> int -> int
  = "caml_nonstd_reu_fetch_b"
external swap_b : bytes -> int -> int -> int -> int -> int
  = "caml_nonstd_reu_swap_b"
external verify_b : bytes -> int -> int -> int -> int -> int
  = "caml_nonstd_reu_verify_b"
external stash_r : int -> int -> int -> int -> int -> int
  = "caml_nonstd_reu_stash_r"
external fetch_r : int -> int -> int -> int -> int -> int
  = "caml_nonstd_reu_fetch_r"
external swap_r : int -> int -> int -> int -> int -> int
  = "caml_nonstd_reu_swap_r"
external verify_r : int -> int -> int -> int -> int -> int
  = "caml_nonstd_reu_verify_r"

let bad f = invalid_arg ("C64.Reu." ^ f)
let imin (a : int) b = if a < b then a else b

(* ---- REU addresses: hi * 8192 + lo, 0 <= lo < 8192 (so that the sum of two
   lo stays below 2^14) ---- *)

type addr = { hi : int; lo : int }

let addr ~bank ~page ~off =
  if bank < 0 || bank > 255 || page < 0 || page > 255 || off < 0 || off > 255
  then bad "addr";
  { hi = bank * 8 + page / 32; lo = (page land 31) * 256 + off }

let bank a = a.hi / 8
let page a = (a.hi land 7) * 32 + a.lo / 256
let off a = a.lo land 255

let of_int n = { hi = n / 8192; lo = n land 8191 }   (* 0 <= n <= 16383 *)

let plus a b =
  let l = a.lo + b.lo in
  if l >= 8192 then { hi = a.hi + b.hi + 1; lo = l - 8192 }
  else { hi = a.hi + b.hi; lo = l }

let add a n =
  if n < 0 || n > 16383 then bad "add";
  plus a (of_int n)

(* ---- detection and size ---- *)

let rd r = Hw.Mem.peek_at_view 0xDF r
let wr r v = Hw.Mem.poke_at 0xDF r v

(* Writes bit patterns into the registers that the REC does not use to start a
   DMA ($DF02-$DF08) and reads them back; the unused bits of $DF09 and $DF0A
   read as 1. The registers $DF1B-$DF1F (UCI of the 1541 Ultimate overlaps the
   REC there) and the command register are not touched. *)
let detect () =
  let ok = ref true in
  let pat a b c d =
    wr 2 a; wr 3 b; wr 4 c; wr 5 d;
    if rd 2 <> a || rd 3 <> b || rd 4 <> c || rd 5 <> d then ok := false in
  pat 0x55 0xAA 0xA5 0x5A;
  pat 0xAA 0x55 0x5A 0xA5;
  wr 7 0x12; wr 8 0x34;
  if rd 7 <> 0x12 || rd 8 <> 0x34 then ok := false;
  wr 9 0; wr 0xA 0;
  if rd 9 land 0x1F <> 0x1F || rd 0xA land 0x3F <> 0x3F then ok := false;
  !ok

(* ---- transfers ---- *)

let check_mem f ~page ~off ~len =
  if page < 0 || page > 255 || off < 0 || off > 255 || len < 0 || len > 16383
  then bad f

let stash a ~page ~off ~len =
  check_mem "stash" ~page ~off ~len;
  ignore (stash_r page off a.hi a.lo len)
let fetch a ~page ~off ~len =
  check_mem "fetch" ~page ~off ~len;
  ignore (fetch_r page off a.hi a.lo len)
let swap a ~page ~off ~len =
  check_mem "swap" ~page ~off ~len;
  ignore (swap_r page off a.hi a.lo len)
let verify a ~page ~off ~len =
  check_mem "verify" ~page ~off ~len;
  verify_r page off a.hi a.lo len = 0

let range f b pos len =
  let n = Bytes.length b in
  let len = match len with Some l -> l | None -> n - pos in
  if pos < 0 || len < 0 || len > 16383 || pos > n - len then bad f;
  len

let stash_bytes a ?(pos = 0) ?len b =
  let len = range "stash_bytes" b pos len in
  ignore (stash_b b pos a.hi a.lo len)
let fetch_bytes a ?(pos = 0) ?len b =
  let len = range "fetch_bytes" b pos len in
  ignore (fetch_b b pos a.hi a.lo len)
let swap_bytes a ?(pos = 0) ?len b =
  let len = range "swap_bytes" b pos len in
  ignore (swap_b b pos a.hi a.lo len)
let verify_bytes a ?(pos = 0) ?len b =
  let len = range "verify_bytes" b pos len in
  verify_b b pos a.hi a.lo len = 0

(* Number of 64 KB banks: the REC (or the clone) is probed with the first byte
   of the bank 1, 2, 4, 8... : the first power of two whose bank is not
   distinct from the bank 0 (it wraps around) or is not backed by memory is
   the size. All the REUs and the clones have a power of two size. The bytes
   used for the probes are saved and restored. *)
let banks_cache = ref (-1)

let banks () =
  if !banks_cache >= 0 then !banks_cache
  else if not (detect ()) then (banks_cache := 0; 0)
  else begin
    let b = Bytes.create 1 in
    let get k =
      fetch_bytes (addr ~bank:k ~page:0 ~off:0) b;
      Char.code (Bytes.get b 0) in
    let set k v =
      Bytes.set b 0 (Char.chr v);
      stash_bytes (addr ~bank:k ~page:0 ~off:0) b in
    let distinct p =
      let a = get 0 and q = get p in
      (* [set 0 x] after [set p y] empties the data latch of the REC: a read
         of an address with no DRAM returns the last value that went through
         it, that would be [y] without it (VICE does it, and so do the real
         units, I assume) *)
      let t x y = set p y; set 0 x; get p = y && get 0 = x in
      let r = t 0x5A 0xA5 && t 0xA5 0x5A in
      set p q; set 0 a;                (* restore (bank 0 last: p may alias it) *)
      r in
    let rec go p = if p > 128 then 256 else if distinct p then go (2 * p) else p in
    let n = go 1 in
    banks_cache := n; n
  end

(* ---- Store: slots in an arena of the REU ---- *)

module Store = struct
  type t = { base : addr; size : int; n : int }

  let zero = { hi = 0; lo = 0 }
  let arena = ref zero
  let release () = arena := zero

  (* a * k, k >= 0 *)
  let times a k =
    let r = ref zero and p = ref a and k = ref k in
    while !k > 0 do
      if !k land 1 = 1 then r := plus !r !p;
      k := !k lsr 1;
      if !k > 0 then begin
        p := plus !p !p;
        (* the REU has at most 2048 * 8192 bytes *)
        if !p.hi > 2048 then failwith "C64.Reu.Store: out of space"
      end
    done;
    !r

  let create ~slot_size ~count =
    if slot_size < 1 || slot_size > 16383 || count < 1 then bad "Store.create";
    let nb = banks () in
    if nb = 0 then failwith "C64.Reu.Store: no REU";
    let base = !arena in
    let last = plus base (times (of_int slot_size) count) in
    if last.hi > nb * 8 || (last.hi = nb * 8 && last.lo > 0) then
      failwith "C64.Reu.Store: out of space";
    arena := last;
    { base; size = slot_size; n = count }

  let slot_size s = s.size
  let count s = s.n

  (* REU address of the byte [at] of the slot [i]; the range [at, at+len)
     must be inside the slots from [i] on (it may span several of them) *)
  let where f s i at len =
    if i < 0 || i >= s.n || at < 0 || len < 0 || at > 16383 || len > 16383 - at
    then bad f;
    if len > 0 && (at + len - 1) / s.size >= s.n - i then bad f;
    let d =
      if i = 0 then zero
      else if i <= 16383 / s.size then of_int (i * s.size)
      else times (of_int s.size) i in
    plus (plus s.base d) (of_int at)

  let put_part s i ~at ~len ~page ~off =
    stash (where "Store.put_part" s i at len) ~page ~off ~len
  let get_part s i ~at ~len ~page ~off =
    fetch (where "Store.get_part" s i at len) ~page ~off ~len
  let swap_part s i ~at ~len ~page ~off =
    swap (where "Store.swap_part" s i at len) ~page ~off ~len
  let verify_part s i ~at ~len ~page ~off =
    verify (where "Store.verify_part" s i at len) ~page ~off ~len

  let put s i ~page ~off = put_part s i ~at:0 ~len:s.size ~page ~off
  let get s i ~page ~off = get_part s i ~at:0 ~len:s.size ~page ~off
  let swap s i ~page ~off = swap_part s i ~at:0 ~len:s.size ~page ~off
  let verify s i ~page ~off = verify_part s i ~at:0 ~len:s.size ~page ~off

  let put_bytes s i ?(at = 0) ?pos ?len b =
    let pos = match pos with Some p -> p | None -> 0 in
    let len = match len with Some l -> l | None -> imin (Bytes.length b - pos) (s.size - at) in
    stash_bytes (where "Store.put_bytes" s i at len) ~pos ~len b
  let get_bytes s i ?(at = 0) ?pos ?len b =
    let pos = match pos with Some p -> p | None -> 0 in
    let len = match len with Some l -> l | None -> imin (Bytes.length b - pos) (s.size - at) in
    fetch_bytes (where "Store.get_bytes" s i at len) ~pos ~len b
end

(* ---- Gfx: bitmap, screen matrix and color RAM in a slot ---- *)

module Gfx = struct
  (* slot: bitmap 8000 bytes at 0, screen matrix 1000 at 8192, color RAM 1000
     at 9216 *)
  let slot_size = 10240
  let create ~count = Store.create ~slot_size ~count

  let check s = if Store.slot_size s <> slot_size then bad "Gfx"

  (* page of the bitmap and of the screen matrix in the 64 KB of the C64 *)
  let bm_page (l : C64_gfx.layout) = C64_gfx.bank l * 64 + C64_gfx.bitmap l / 256
  let sc_page (l : C64_gfx.layout) = C64_gfx.bank l * 64 + C64_gfx.screen l / 256

  let save ?(color = true) l s i =
    check s;
    Store.put_part s i ~at:0 ~len:8000 ~page:(bm_page l) ~off:0;
    Store.put_part s i ~at:8192 ~len:1000 ~page:(sc_page l) ~off:0;
    if color then Store.put_part s i ~at:9216 ~len:1000 ~page:0xD8 ~off:0

  let restore ?(color = true) l s i =
    check s;
    Store.get_part s i ~at:0 ~len:8000 ~page:(bm_page l) ~off:0;
    Store.get_part s i ~at:8192 ~len:1000 ~page:(sc_page l) ~off:0;
    if color then Store.get_part s i ~at:9216 ~len:1000 ~page:0xD8 ~off:0

  let flip ?(color = true) l s i =
    check s;
    Store.swap_part s i ~at:0 ~len:8000 ~page:(bm_page l) ~off:0;
    Store.swap_part s i ~at:8192 ~len:1000 ~page:(sc_page l) ~off:0;
    if color then Store.swap_part s i ~at:9216 ~len:1000 ~page:0xD8 ~off:0
end

(* ---- Sprite: 64 byte slots, copied to the sprite blocks of the VIC bank ---- *)

module Sprite = struct
  let create ~count = Store.create ~slot_size:64 ~count

  let check s blk n =
    if Store.slot_size s <> 64 || n < 1 || blk < 0 || blk + n > 256 then
      bad "Sprite"

  (* page and offset of the block [blk] in the VIC bank of the sprites *)
  let pg blk = C64_gfx.bank (C64_sprite.layout ()) * 64 + blk / 4
  let off_ blk = (blk land 3) * 64

  let save s i ~blk ?(n = 1) () =
    check s blk n;
    Store.put_part s i ~at:0 ~len:(64 * n) ~page:(pg blk) ~off:(off_ blk)
  let load s i ~blk ?(n = 1) () =
    check s blk n;
    Store.get_part s i ~at:0 ~len:(64 * n) ~page:(pg blk) ~off:(off_ blk)
  let swap s i ~blk ?(n = 1) () =
    check s blk n;
    Store.swap_part s i ~at:0 ~len:(64 * n) ~page:(pg blk) ~off:(off_ blk)

  let define s i a =
    if Store.slot_size s <> 64 || Array.length a < 63 then bad "Sprite.define";
    let b = Bytes.make 64 '\000' in
    for k = 0 to 62 do Bytes.set b k (Char.chr (a.(k) land 255)) done;
    Store.put_bytes s i b
end
