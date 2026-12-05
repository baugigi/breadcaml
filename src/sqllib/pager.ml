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

module Disk = C64.Disk

type kind = D64 | D81
exception Error of string

let page_size = 256
let jslots = 100
let first_data_page = 2 + jslots

type t = {
  bd : Disk.block_dev;
  kind : kind;
  total : int;
  sb : bytes;                      (* the superblock, in memory *)
  mutable sb_dirty : bool;
  mutable in_txn : bool;
  mutable jn : int;                (* pages saved in the journal *)
  jlist : int array;               (* their numbers *)
  mutable hw0 : int;               (* high water mark at begin *)
  cache : bytes array;             (* read cache *)
  cpage : int array;               (* page held by each entry (-1: none) *)
  mutable cnext : int;
  tmp : bytes;                     (* general buffer *)
  jh : bytes;                      (* journal header *)
}

external get16 : bytes -> int -> int = "caml_nonstd_db_get16"
external set16 : bytes -> int -> int -> unit = "caml_nonstd_db_set16"

(* geometry: page -> (track, sector) *)
let total_pages = function D64 -> 664 | D81 -> 3120

let d64_spt t = if t <= 17 then 21 else if t <= 24 then 19
  else if t <= 30 then 18 else 17

let locate kind p =
  match kind with
  | D81 ->
    let tr = p / 40 + 1 in
    ((if tr >= 40 then tr + 1 else tr), p mod 40)
  | D64 ->
    let rec go tr p =
      if tr = 18 then go 19 p else
      let n = d64_spt tr in
      if p < n then (tr, p) else go (tr + 1) (p - n) in
    go 1 p

let raw_read t p b =
  let (track, sector) = locate t.kind p in
  Disk.block_read t.bd ~track ~sector b 0

let raw_write t p b =
  let (track, sector) = locate t.kind p in
  Disk.block_write t.bd ~track ~sector b 0

let check_page t p =
  if p < 0 || p >= t.total then raise (Error "page out of range")

(* superblock layout *)
let o_magic = 0     (* "BCDB" *)
let o_total = 5
let o_hw = 7
let o_free = 9
let o_root0 = 11
let o_root1 = 13

let make bd kind =
  { bd; kind; total = total_pages kind; sb = Bytes.make page_size '\000';
    sb_dirty = false; in_txn = false; jn = 0; jlist = Array.make jslots 0;
    hw0 = 0;
    cache = Array.init 3 (fun _ -> Bytes.create page_size);
    cpage = Array.make 3 (-1); cnext = 0;
    tmp = Bytes.create page_size; jh = Bytes.make page_size '\000' }

let cache_drop t p =
  for i = 0 to Array.length t.cpage - 1 do
    if t.cpage.(i) = p then t.cpage.(i) <- -1
  done

let write_jheader t =
  Bytes.fill t.jh 0 page_size '\000';
  set16 t.jh 0 t.jn;
  set16 t.jh 2 t.hw0;
  for i = 0 to t.jn - 1 do set16 t.jh (4 + 2 * i) t.jlist.(i) done;
  raw_write t 1 t.jh

(* undo what the journal holds *)
let rollback t =
  for i = t.jn - 1 downto 0 do
    raw_read t (2 + i) t.tmp;
    raw_write t t.jlist.(i) t.tmp
  done;
  t.jn <- 0;
  write_jheader t;
  Array.fill t.cpage 0 (Array.length t.cpage) (-1);
  raw_read t 0 t.sb;
  t.sb_dirty <- false;
  t.in_txn <- false

let load_journal t =
  raw_read t 1 t.jh;
  t.jn <- get16 t.jh 0;
  t.hw0 <- get16 t.jh 2;
  if t.jn > jslots then raise (Error "corrupt journal");
  for i = 0 to t.jn - 1 do t.jlist.(i) <- get16 t.jh (4 + 2 * i) done

let format ?dev ~kind () =
  let bd = Disk.block_open ?dev () in
  let t = make bd kind in
  Bytes.blit_string "BCDB" 0 t.sb o_magic 4;
  Bytes.set t.sb 4 '\001';
  set16 t.sb o_total t.total;
  set16 t.sb o_hw first_data_page;
  set16 t.sb o_free 0;
  raw_write t 0 t.sb;
  t.jn <- 0; t.hw0 <- first_data_page;
  write_jheader t;
  t

let open_ ?dev ~kind () =
  let bd = Disk.block_open ?dev () in
  let t = make bd kind in
  raw_read t 0 t.sb;
  if Bytes.sub_string t.sb 0 4 <> "BCDB" || get16 t.sb o_total <> t.total then begin
    Disk.block_close bd; raise (Error "not a data base")
  end;
  load_journal t;
  if t.jn > 0 then rollback t;
  t

let num_pages t = t.total

let begin_ t =
  if t.in_txn then raise (Error "transaction already open");
  t.in_txn <- true;
  t.jn <- 0;
  t.hw0 <- get16 t.sb o_hw

let commit t =
  if not t.in_txn then raise (Error "no transaction");
  if t.sb_dirty then begin
    (* the superblock is a page like the others: journal it, then write it *)
    if t.jn >= jslots then (rollback t; raise (Error "transaction too large"));
    raw_read t 0 t.tmp;
    let saved = ref false in
    for i = 0 to t.jn - 1 do if t.jlist.(i) = 0 then saved := true done;
    if not !saved then begin
      raw_write t (2 + t.jn) t.tmp;
      t.jlist.(t.jn) <- 0; t.jn <- t.jn + 1;
      write_jheader t
    end;
    raw_write t 0 t.sb;
    t.sb_dirty <- false
  end;
  t.jn <- 0;
  write_jheader t;                         (* the commit point *)
  t.in_txn <- false

let abort t =
  if not t.in_txn then raise (Error "no transaction");
  rollback t

let abandon t = Disk.block_close t.bd

let close t =
  if t.in_txn then abort t;
  Disk.block_close t.bd

let read t ~page:p =
  check_page t p;
  let n = Array.length t.cpage in
  let rec find i = if i >= n then -1 else if t.cpage.(i) = p then i else find (i + 1) in
  let i = find 0 in
  if i >= 0 then t.cache.(i)
  else begin
    let i = t.cnext in
    t.cnext <- (i + 1) mod n;
    t.cpage.(i) <- -1;
    raw_read t p t.cache.(i);
    t.cpage.(i) <- p;
    t.cache.(i)
  end

let saved t p =
  let rec go i = i < t.jn && (t.jlist.(i) = p || go (i + 1)) in
  go 0

let write t ~page:p ~data:b =
  if not t.in_txn then raise (Error "no transaction");
  if p < first_data_page then raise (Error "reserved page");
  check_page t p;
  if Bytes.length b <> page_size then invalid_arg "Pager.write";
  (* a page beyond the high water mark of the begin has no old content *)
  if p < t.hw0 && not (saved t p) then begin
    if t.jn >= jslots then (rollback t; raise (Error "transaction too large"));
    raw_read t p t.tmp;
    raw_write t (2 + t.jn) t.tmp;
    t.jlist.(t.jn) <- p; t.jn <- t.jn + 1;
    write_jheader t
  end;
  raw_write t p b;
  cache_drop t p

let alloc t =
  if not t.in_txn then raise (Error "no transaction");
  let fh = get16 t.sb o_free in
  let p =
    if fh <> 0 then begin
      let b = read t ~page:fh in
      set16 t.sb o_free (get16 b 0);
      fh
    end else begin
      let hw = get16 t.sb o_hw in
      if hw >= t.total then raise (Error "disk full");
      set16 t.sb o_hw (hw + 1);
      hw
    end in
  t.sb_dirty <- true;
  p

let free t ~page:p =
  if not t.in_txn then raise (Error "no transaction");
  if p < first_data_page then raise (Error "reserved page");
  let b = Bytes.make page_size '\000' in
  set16 b 0 (get16 t.sb o_free);
  write t ~page:p ~data:b;
  set16 t.sb o_free p;
  t.sb_dirty <- true

let root t ~slot:i = get16 t.sb (if i = 0 then o_root0 else o_root1)

let set_root t ~slot:i ~page:v =
  if not t.in_txn then raise (Error "no transaction");
  set16 t.sb (if i = 0 then o_root0 else o_root1) v;
  t.sb_dirty <- true
