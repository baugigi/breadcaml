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

type t = {
  pg : Pager.t;
  hdr : int;                       (* header page: root, klen, vlen *)
  kl : int;
  vl : int;
  mutable root : int;
}

exception Duplicate

external get16 : bytes -> int -> int = "caml_nonstd_db_get16"
external set16 : bytes -> int -> int -> unit = "caml_nonstd_db_set16"

let leaf = 1
let inner = 2
let hsz = 4

let klen t = t.kl
let vlen t = t.vl

let kind b = Char.code (Bytes.get b 0)
let cnt b = Char.code (Bytes.get b 1)
let set_cnt b n = Bytes.set b 1 (Char.chr n)
let link b = get16 b 2
let set_link b v = set16 b 2 v

let esz t b = if kind b = leaf then t.kl + t.vl else t.kl + 2
(* one entry less than what fits: a node that overflows by one entry is
   still in its 256 bytes, then it is split *)
let cap t k = (256 - hsz) / (if k = leaf then t.kl + t.vl else t.kl + 2) - 1
let minf t k = cap t k / 2
let off t b i = hsz + i * esz t b

let load t p = Bytes.copy (Pager.read t.pg ~page:p)

let new_node t k =
  let b = Bytes.make 256 '\000' in
  Bytes.set b 0 (Char.chr k);
  b

(* position of [key] in the node: 2 * i + e, where i = index of the first entry
   whose key is >= [key] (the number of entries if none) and e = 1 if it is
   equal (assembly primitive, see dbprims.asm) *)
external node_search : bytes -> string -> int -> int -> int = "caml_nonstd_db_node_search"
let search t b key = node_search b key (esz t b) t.kl

let key_at t b i = Bytes.sub_string b (off t b i) t.kl

(* index of the first entry with key >= [key] (n if none) *)
let lower t b key = search t b key lsr 1

(* inner node: the child to follow for [key] (index -1 = the leftmost) *)
let child_index t b key =
  let r = search t b key in
  if r land 1 = 1 then r lsr 1 else (r lsr 1) - 1

let child_at t b i =
  if i < 0 then link b else get16 b (off t b i + t.kl)

let set_child t b i p =
  if i < 0 then set_link b p else set16 b (off t b i + t.kl) p

(* insert an entry (already built as a string of [esz] bytes) at index i *)
let insert_entry t b i e =
  let es = esz t b and n = cnt b in
  Bytes.blit b (off t b i) b (off t b i + es) ((n - i) * es);
  Bytes.blit_string e 0 b (off t b i) es;
  set_cnt b (n + 1)

let remove_entry t b i =
  let es = esz t b and n = cnt b in
  Bytes.blit b (off t b (i + 1)) b (off t b i) ((n - i - 1) * es);
  Bytes.fill b (off t b (n - 1)) es '\000';
  set_cnt b (n - 1)

let entry t b i = Bytes.sub_string b (off t b i) (esz t b)

(* ---- header ---- *)

let write_header t =
  let b = Bytes.make 256 '\000' in
  set16 b 0 t.root;
  Bytes.set b 2 (Char.chr t.kl);
  Bytes.set b 3 (Char.chr t.vl);
  Pager.write t.pg ~page:t.hdr ~data:b

let create pg ~klen ~vlen =
  if klen < 1 || vlen < 1 || klen + vlen > 100 then invalid_arg "Btree.create";
  let hdr = Pager.alloc pg and root = Pager.alloc pg in
  let t = { pg; hdr; kl = klen; vl = vlen; root } in
  Pager.write pg ~page:root ~data:(new_node t leaf);
  write_header t;
  hdr

let open_ pg ~header:hdr =
  let b = Pager.read pg ~page:hdr in
  { pg; hdr; kl = Char.code (Bytes.get b 2); vl = Char.code (Bytes.get b 3);
    root = get16 b 0 }

(* ---- search ---- *)

let find t ~key =
  let rec go p =
    let b = Pager.read t.pg ~page:p in
    if kind b = leaf then begin
      let r = search t b key in
      let i = r lsr 1 in
      if r land 1 = 1 then
        Some (Bytes.sub_string b (off t b i + t.kl) t.vl)
      else None
    end else go (child_at t b (child_index t b key)) in
  go t.root

let iter_from t ~from:key ~f =
  let rec descend p =
    let b = Pager.read t.pg ~page:p in
    if kind b = leaf then p else descend (child_at t b (child_index t b key)) in
  let rec scan p start =
    if p <> 0 then begin
      let b = load t p in
      let n = cnt b in
      let rec go i =
        if i >= n then true
        else if f (key_at t b i) (Bytes.sub_string b (off t b i + t.kl) t.vl)
        then go (i + 1) else false in
      if go start then scan (link b) 0
    end in
  let p = descend t.root in
  let b = Pager.read t.pg ~page:p in
  scan p (lower t b key)

let first t =
  let r = ref None in
  iter_from t ~from:(String.make t.kl '\000') ~f:(fun k v -> r := Some (k, v); false);
  !r

let count t =
  let n = ref 0 in
  iter_from t ~from:(String.make t.kl '\000') ~f:(fun _ _ -> incr n; true);
  !n

(* ---- insertion ---- *)

(* returns Some (separator, new page) if the node split *)
let rec ins t p key v =
  let b = load t p in
  if kind b = leaf then begin
    let r = search t b key in
    let i = r lsr 1 in
    if r land 1 = 1 then raise Duplicate;
    insert_entry t b i (key ^ v);
    if cnt b <= cap t leaf then (Pager.write t.pg ~page:p ~data:b; None)
    else begin
      let n = cnt b in
      let m = n / 2 in
      let r = new_node t leaf in
      let es = esz t b in
      Bytes.blit b (off t b m) r hsz ((n - m) * es);
      Bytes.fill b (off t b m) ((n - m) * es) '\000';
      set_cnt b m; set_cnt r (n - m);
      let np = Pager.alloc t.pg in
      set_link r (link b); set_link b np;
      Pager.write t.pg ~page:p ~data:b; Pager.write t.pg ~page:np ~data:r;
      Some (key_at t r 0, np)
    end
  end else begin
    let ci = child_index t b key in
    match ins t (child_at t b ci) key v with
    | None -> None
    | Some (sep, np) ->
      let e = Bytes.create (t.kl + 2) in
      Bytes.blit_string sep 0 e 0 t.kl; set16 e t.kl np;
      insert_entry t b (ci + 1) (Bytes.to_string e);
      if cnt b <= cap t inner then (Pager.write t.pg ~page:p ~data:b; None)
      else begin
        let n = cnt b in
        let m = n / 2 in
        let es = esz t b in
        let promoted = key_at t b m in
        let r = new_node t inner in
        set_link r (get16 b (off t b m + t.kl));
        Bytes.blit b (off t b (m + 1)) r hsz ((n - m - 1) * es);
        set_cnt r (n - m - 1);
        Bytes.fill b (off t b m) ((n - m) * es) '\000';
        set_cnt b m;
        let np2 = Pager.alloc t.pg in
        Pager.write t.pg ~page:p ~data:b; Pager.write t.pg ~page:np2 ~data:r;
        Some (promoted, np2)
      end
  end

let insert t ~key ~value:v =
  if String.length key <> t.kl || String.length v <> t.vl then
    invalid_arg "Btree.insert";
  match ins t t.root key v with
  | None -> ()
  | Some (sep, np) ->
    let r = new_node t inner in
    set_link r t.root;
    let e = Bytes.create (t.kl + 2) in
    Bytes.blit_string sep 0 e 0 t.kl; set16 e t.kl np;
    insert_entry t r 0 (Bytes.to_string e);
    let rp = Pager.alloc t.pg in
    Pager.write t.pg ~page:rp ~data:r;
    t.root <- rp;
    write_header t

let replace t ~key ~value:v =
  let rec go p =
    let b = load t p in
    if kind b = leaf then begin
      let r = search t b key in
      let i = r lsr 1 in
      if r land 1 = 1 then begin
        Bytes.blit_string v 0 b (off t b i + t.kl) t.vl;
        Pager.write t.pg ~page:p ~data:b
      end else raise Not_found
    end else go (child_at t b (child_index t b key)) in
  go t.root

(* ---- deletion ---- *)

(* Fixes the underflowing child ci of the inner node b (page p): borrows from
   a sibling or merges with it. Writes the pages; [b] is modified in memory
   (the caller writes it). *)
let fix_child t b ci =
  (* work on the pair (left, right) of children around a separator *)
  let sep_i, li, ri =
    if ci + 1 < cnt b then (ci + 1, ci, ci + 1)   (* with the right sibling *)
    else (ci, ci - 1, ci) in                  (* last child: with the left *)
  (* sep_i is the entry of b whose key separates child li and child ri *)
  let lp = child_at t b li and rp = child_at t b ri in
  let l = load t lp and r = load t rp in
  let k = kind l in
  let es = esz t l in
  let nl = cnt l and nr = cnt r in
  let sep_idx = sep_i in
  ignore sep_idx;
  let e_idx = ri in                       (* entry of b: key of child ri *)
  if k = leaf then begin
    if nl + nr <= cap t leaf then begin
      (* merge r into l *)
      Bytes.blit r hsz l (off t l nl) (nr * es);
      set_cnt l (nl + nr);
      set_link l (link r);
      Pager.write t.pg ~page:lp ~data:l;
      Pager.free t.pg ~page:rp;
      remove_entry t b e_idx
    end else if nl < nr then begin
      (* borrow the first entry of r *)
      insert_entry t l nl (entry t r 0);
      remove_entry t r 0;
      Pager.write t.pg ~page:lp ~data:l; Pager.write t.pg ~page:rp ~data:r;
      Bytes.blit_string (key_at t r 0) 0 b (off t b e_idx) t.kl
    end else begin
      (* borrow the last entry of l *)
      insert_entry t r 0 (entry t l (nl - 1));
      remove_entry t l (nl - 1);
      Pager.write t.pg ~page:lp ~data:l; Pager.write t.pg ~page:rp ~data:r;
      Bytes.blit_string (key_at t r 0) 0 b (off t b e_idx) t.kl
    end
  end else begin
    let skey = key_at t b e_idx in
    if nl + nr + 1 <= cap t inner then begin
      (* merge: l, separator (with the leftmost child of r), r *)
      let e = Bytes.create (t.kl + 2) in
      Bytes.blit_string skey 0 e 0 t.kl; set16 e t.kl (link r);
      insert_entry t l nl (Bytes.to_string e);
      Bytes.blit r hsz l (off t l (nl + 1)) (nr * es);
      set_cnt l (nl + 1 + nr);
      Pager.write t.pg ~page:lp ~data:l;
      Pager.free t.pg ~page:rp;
      remove_entry t b e_idx
    end else if nl < nr then begin
      (* rotate left: separator goes down to l, first key of r goes up *)
      let e = Bytes.create (t.kl + 2) in
      Bytes.blit_string skey 0 e 0 t.kl; set16 e t.kl (link r);
      insert_entry t l nl (Bytes.to_string e);
      Bytes.blit_string (key_at t r 0) 0 b (off t b e_idx) t.kl;
      set_link r (get16 r (off t r 0 + t.kl));
      remove_entry t r 0;
      Pager.write t.pg ~page:lp ~data:l; Pager.write t.pg ~page:rp ~data:r
    end else begin
      (* rotate right *)
      let e = Bytes.create (t.kl + 2) in
      Bytes.blit_string skey 0 e 0 t.kl; set16 e t.kl (link r);
      insert_entry t r 0 (Bytes.to_string e);
      set_link r (get16 l (off t l (nl - 1) + t.kl));
      Bytes.blit_string (key_at t l (nl - 1)) 0 b (off t b e_idx) t.kl;
      remove_entry t l (nl - 1);
      Pager.write t.pg ~page:lp ~data:l; Pager.write t.pg ~page:rp ~data:r
    end
  end

(* returns (found, underflow) *)
let rec del t p key =
  let b = load t p in
  if kind b = leaf then begin
    let r = search t b key in
    let i = r lsr 1 in
    if r land 1 = 1 then begin
      remove_entry t b i;
      Pager.write t.pg ~page:p ~data:b;
      (true, cnt b < minf t leaf)
    end else (false, false)
  end else begin
    let ci = child_index t b key in
    let (found, under) = del t (child_at t b ci) key in
    if under then begin
      fix_child t b ci;
      Pager.write t.pg ~page:p ~data:b;
      (found, cnt b < minf t inner)
    end else (found, false)
  end

let delete t ~key =
  if String.length key <> t.kl then invalid_arg "Btree.delete";
  let (found, _) = del t t.root key in
  (* a root inner node without keys: its only child becomes the root *)
  let b = Pager.read t.pg ~page:t.root in
  if kind b = inner && cnt b = 0 then begin
    let old = t.root in
    t.root <- link b;
    Pager.free t.pg ~page:old;
    write_header t
  end;
  found

(* ---- destroy / check ---- *)

let destroy t =
  let rec go p =
    let b = load t p in
    if kind b = inner then begin
      go (link b);
      for i = 0 to cnt b - 1 do go (get16 b (off t b i + t.kl)) done
    end;
    Pager.free t.pg ~page:p in
  go t.root;
  Pager.free t.pg ~page:t.hdr

let check t =
  let ok = ref true in
  let prev_leaf = ref 0 in
  ignore prev_leaf;
  (* every key in [lo, hi) *)
  let rec go p lo hi is_root =
    let b = load t p in
    let n = cnt b in
    let k = kind b in
    if k <> leaf && k <> inner then ok := false;
    if not is_root && n < minf t k then ok := false;
    if n > cap t k then ok := false;
    for i = 0 to n - 1 do
      let key = key_at t b i in
      if i > 0 && key_at t b (i - 1) >= key then ok := false;
      (match lo with Some l when key < l -> ok := false | _ -> ());
      (match hi with Some h when key >= h -> ok := false | _ -> ())
    done;
    if k = inner then begin
      if n = 0 then ok := false;
      go (link b) lo (if n > 0 then Some (key_at t b 0) else hi) false;
      for i = 0 to n - 1 do
        let lo' = Some (key_at t b i) in
        let hi' = if i + 1 < n then Some (key_at t b (i + 1)) else hi in
        go (get16 b (off t b i + t.kl)) lo' hi' false
      done
    end in
  go t.root None None true;
  (* the leaves, by the links, give all the keys in order *)
  let last = ref None in
  iter_from t ~from:(String.make t.kl '\000') ~f:(fun k _ ->
      (match !last with Some l when l >= k -> ok := false | _ -> ());
      last := Some k; true);
  !ok
