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

module Disk = C64_disk

type kind = Dnp | D81

(* A block address: [tr * 256 + sc], with [sc] in 0..255. A number of blocks
   up to 65024 does not fit in an OCaml integer (15 bits): it is always kept
   as a pair. *)
type baddr = { tr : int; sc : int }

let badd a b =
  let s = a.sc + b.sc in
  { tr = a.tr + b.tr + (s lsr 8); sc = s land 255 }

let blt a b = a.tr < b.tr || (a.tr = b.tr && a.sc < b.sc)

(* [i * k] blocks, [i] in 0..16383 and [k] in 1..63: [i] is split in
   [ih * 256 + il], so that the products (at most 255 * 63 and 63 * 63) fit *)
let bmul i k =
  let m = (i land 255) * k in
  { tr = (i lsr 8) * k + (m lsr 8); sc = m land 255 }

let of_int n = { tr = n lsr 8; sc = n land 255 }   (* 0 <= n <= 16383 *)

(* ---- the open image ---- *)

type st = {
  kind : kind;
  bd : Disk.block_dev;
  n : int;                (* blocks of the cache *)
  buf : bytes array;      (* n blocks of 256 bytes: a bytes holds 509 at most *)
  ttr : int array;        (* tag (block) of each entry; ttr = -1: empty *)
  tsc : int array;
  dirty : bool array;
  order : int array;      (* entries, the most recently used first *)
  cap : baddr;            (* number of usable blocks *)
  mutable arena : baddr;  (* first block not yet in a store *)
}

let cur : st option ref = ref None

let get_st () =
  match !cur with Some s -> s | None -> failwith "C64.Ramdisk: no open image"

(* track and sector of the block [a]. Dnp: the tracks 0 and 1 are skipped.
   D81: the same blocks as Pager (3120 = 78 tracks of 40 blocks, the
   directory track 40 skipped). *)
let phys st a =
  match st.kind with
  | Dnp -> (a.tr + 2, a.sc)
  | D81 ->
    let n = a.tr * 256 + a.sc in      (* < 3120: no overflow *)
    let t = n / 40 + 1 in
    ((if t >= 40 then t + 1 else t), n mod 40)

let touch st e =
  (* move [e] to the front of [order] *)
  let o = st.order in
  let i = ref 0 in
  while o.(!i) <> e do incr i done;
  while !i > 0 do o.(!i) <- o.(!i - 1); decr i done;
  o.(0) <- e

let write_back st e =
  if st.dirty.(e) then begin
    let (track, sector) = phys st { tr = st.ttr.(e); sc = st.tsc.(e) } in
    Disk.block_write st.bd ~track ~sector st.buf.(e) 0;
    st.dirty.(e) <- false
  end

(* The cache entry of the block [a]. [load = false]: the caller is going to
   overwrite all the 256 bytes, the block is not read. *)
let entry st a ~load =
  let rec find i =
    if i >= st.n then -1
    else if st.ttr.(i) = a.tr && st.tsc.(i) = a.sc then i
    else find (i + 1) in
  let e = find 0 in
  if e >= 0 then (touch st e; e)
  else begin
    let v = st.order.(st.n - 1) in            (* the least recently used *)
    write_back st v;
    st.ttr.(v) <- -1;     (* empty if the read fails *)
    if load then begin
      let (track, sector) = phys st a in
      Disk.block_read st.bd ~track ~sector st.buf.(v) 0
    end;
    st.ttr.(v) <- a.tr; st.tsc.(v) <- a.sc; st.dirty.(v) <- false;
    touch st v;
    v
  end

let flush () =
  let st = get_st () in
  for e = 0 to st.n - 1 do
    if st.ttr.(e) >= 0 then write_back st e
  done

let size_kb () =
  let st = get_st () in
  st.cap.tr * 64 + st.cap.sc / 4

let open_ ?dev ?(cache = 4) kind =
  if (match !cur with None -> false | Some _ -> true) then failwith "C64.Ramdisk.open_: an image is already open";
  if cache < 1 || cache > 32 then invalid_arg "C64.Ramdisk.open_: cache";
  let bd = Disk.block_open ?dev () in
  (try
     let cap =
       match kind with
       | D81 -> { tr = 12; sc = 48 }             (* 3120 = 12 * 256 + 48 *)
       | Dnp ->
         (* the highest track that answers: a track beyond the end of the
            image is an error (66) *)
         let tmp = Bytes.create 256 in
         let ok t =
           try Disk.block_read bd ~track:t ~sector:0 tmp 0; true
           with Disk.Dos_error _ -> false in
         if not (ok 2) then failwith "C64.Ramdisk.open_: no track 2";
         let lo = ref 2 and hi = ref 255 in
         while !lo < !hi do
           let mid = (!lo + !hi + 1) / 2 in
           if ok mid then lo := mid else hi := mid - 1
         done;
         { tr = !lo - 1; sc = 0 } in
     cur := Some {
         kind; bd; n = cache;
         buf = Array.init cache (fun _ -> Bytes.create 256);
         ttr = Array.make cache (-1); tsc = Array.make cache 0;
         dirty = Array.make cache false;
         order = Array.init cache (fun i -> i);
         cap; arena = { tr = 0; sc = 0 } }
   with e -> (try Disk.block_close bd with _ -> ()); raise e)

let close () =
  match !cur with
  | None -> ()
  | Some st ->
    (try flush () with e -> (try Disk.block_close st.bd with _ -> ()); cur := None; raise e);
    Disk.block_close st.bd;
    cur := None

module Store = struct
  type t = {
    base : baddr;
    ssize : int;
    count : int;
    k : int;       (* blocks per slot, 0 if a block holds several slots *)
    spb : int;     (* slots per block (k = 0) *)
  }

  let create ~slot_size ~count =
    let st = get_st () in
    if count < 1 || count > 16383 then invalid_arg "C64.Ramdisk.Store.create: count";
    let k, spb =
      if slot_size >= 256 then begin
        if slot_size land 255 <> 0 || slot_size > 16128 then
          invalid_arg "C64.Ramdisk.Store.create: slot_size";
        (slot_size lsr 8, 0)
      end else
        match slot_size with
        | 1 | 2 | 4 | 8 | 16 | 32 | 64 | 128 -> (0, 256 / slot_size)
        | _ -> invalid_arg "C64.Ramdisk.Store.create: slot_size" in
    let blocks =
      if k > 0 then bmul count k else of_int ((count + spb - 1) / spb) in
    let next = badd st.arena blocks in
    if blt st.cap next then failwith "C64.Ramdisk.Store.create: no space";
    let s = { base = st.arena; ssize = slot_size; count; k; spb } in
    st.arena <- next;
    s

  let release () =
    match !cur with
    | None -> ()
    | Some st -> flush (); st.arena <- { tr = 0; sc = 0 }

  let slot_size s = s.ssize
  let count s = s.count

  (* block and offset in it of the byte [at] of the slot [i] *)
  let locate s i at =
    if s.k > 0 then
      (badd s.base (badd (bmul i s.k) (of_int (at lsr 8))), at land 255)
    else
      (badd s.base (of_int (i / s.spb)), (i mod s.spb) * s.ssize + at)

  let check s i at pos len b =
    if i < 0 || i >= s.count || at < 0 || pos < 0 || len < 0
       || at + len > s.ssize || pos + len > Bytes.length b
    then invalid_arg "C64.Ramdisk.Store"

  let range s i at pos len b =
    let at = match at with Some a -> a | None -> 0 in
    let pos = match pos with Some p -> p | None -> 0 in
    let len = match len with
      | Some l -> l
      | None ->
        let r = Bytes.length b - pos and q = s.ssize - at in
        if r < q then r else q in
    check s i at pos len b;
    (at, pos, len)

  (* [f st e boff pos chunk full]: the cache entry [e] holds the block, the
     chunk starts at [boff] in it and at [pos] in the bytes. [full]: the
     chunk is the whole block. *)
  let walk s i at pos len ~write f =
    let st = get_st () in
    let (a0, off0) = locate s i at in
    let a = ref a0 and off = ref off0 and pos = ref pos and rem = ref len in
    while !rem > 0 do
      let chunk = if 256 - !off < !rem then 256 - !off else !rem in
      let full = chunk = 256 in
      let e = entry st !a ~load:(not (write && full)) in
      f st e !off !pos chunk;
      pos := !pos + chunk; rem := !rem - chunk; off := 0;
      a := badd !a { tr = 0; sc = 1 }
    done

  let put_bytes s i ?at ?pos ?len b =
    let (at, pos, len) = range s i at pos len b in
    walk s i at pos len ~write:true (fun st e off p chunk ->
        Bytes.blit b p st.buf.(e) off chunk;
        st.dirty.(e) <- true)

  let get_bytes s i ?at ?pos ?len b =
    let (at, pos, len) = range s i at pos len b in
    walk s i at pos len ~write:false (fun st e off p chunk ->
        Bytes.blit st.buf.(e) off b p chunk)

  let verify_bytes s i ?at ?pos ?len b =
    let (at, pos, len) = range s i at pos len b in
    let same = ref true in
    walk s i at pos len ~write:false (fun st e off p chunk ->
        if !same then begin
          let j = ref 0 in
          while !same && !j < chunk do
            if Bytes.unsafe_get st.buf.(e) (off + !j)
               <> Bytes.unsafe_get b (p + !j) then same := false;
            incr j
          done
        end);
    !same
end
