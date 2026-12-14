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

type ty = Int | Char of int
type value = I of int | S of string
type col = string * ty
type rowid = int * int
exception Error of string

external get16 : bytes -> int -> int = "caml_nonstd_db_get16"
external set16 : bytes -> int -> int -> unit = "caml_nonstd_db_set16"

type index = {
  cols : int list;               (* column numbers *)
  uniq : bool;
  mutable bt : Btree.t;
  hdr : int;
}

type t = {
  pg : Pager.t;
  desc : int;
  tname : string;
  cl : col array;
  offs : int array;              (* offset of each column in the row *)
  rowlen : int;
  mutable heap_all : int;
  mutable heap_free : int;
  mutable nrows : int;
  mutable idx : index list;
}

(* ---- layout of the pages ---- *)
let k_heap = 3
let k_desc = 4
let k_cat = 5
let hh = 6                         (* heap page header *)
let c_col0 = 20
let c_idx0 = 184
let max_cols = 16
let max_idx = 10

(* [build_list n f] = [f 0; ...; f (n-1)], evaluated in this order, like
   List.init.  Here and not List.init because nothing else of the library
   uses List.init: its three functions (about 205 bytes) are not linked and
   this one costs about 45 (-100 bytes on the whole program) *)
let rec build_from i n f = if i >= n then [] else let x = f i in x :: build_from (i + 1) n f
let build_list n f = build_from 0 n f

let tsize = function Int -> 2 | Char n -> n
let slot_size t = t.rowlen + 1
let slots t = (256 - hh) / slot_size t

let pad_name s =
  let n = String.length s in
  if n = 0 || n > 8 then raise (Error "name must be 1..8 characters");
  s ^ String.make (8 - n) ' '
let unpad s =
  let n = ref (String.length s) in
  while !n > 0 && s.[!n - 1] = ' ' do decr n done;
  String.sub s 0 !n

(* ---- encoding of the values (order-preserving) ---- *)
let enc_col ty v =
  match ty, v with
  | Int, I x ->
    if x < -16384 || x > 16383 then raise (Error "integer out of range");
    let u = (x + 8192) + 8192 in
    String.init 2 (fun i -> Char.chr (if i = 0 then u lsr 8 else u land 255))
  | Char n, S s ->
    let l = String.length s in
    if l > n then raise (Error "string too long");
    s ^ String.make (n - l) ' '
  | _ -> raise (Error "type mismatch")

let sort_key = enc_col

let dec_col ty s =
  match ty with
  | Int -> I (((Char.code s.[0] lsl 8) lor Char.code s.[1]) - 8192 - 8192)
  | Char _ -> S (unpad s)

let encode t row =
  if Array.length row <> Array.length t.cl then raise (Error "wrong number of values");
  let b = Bytes.make t.rowlen ' ' in
  Array.iteri (fun i (_, ty) ->
      let e = enc_col ty row.(i) in
      Bytes.blit_string e 0 b t.offs.(i) (String.length e)) t.cl;
  Bytes.to_string b

let decode t s =
  (* Array.init instead of Array.mapi: same order (indices 0..n-1) and same
     result, but Array.init is linked anyway, so Array.mapi (339 B of code,
     used nowhere else) drops out of the program: -408 B on t_sql02 *)
  Array.init (Array.length t.cl)
    (fun i -> let (_, ty) = t.cl.(i) in dec_col ty (String.sub s t.offs.(i) (tsize ty)))

let key_of t ix s =
  String.concat "" (List.map (fun c -> String.sub s t.offs.(c) (tsize (snd t.cl.(c)))) ix.cols)

let rid_str (p, s) = String.init 3 (fun i ->
    if i = 0 then Char.chr (p land 255) else if i = 1 then Char.chr (p lsr 8) else Char.chr s)
let rid_of s = (Char.code s.[0] lor (Char.code s.[1] lsl 8), Char.code s.[2])

(* the key of the index entry: for a non-unique one the rowid is appended *)
let ikey t ix s rid = if ix.uniq then key_of t ix s else key_of t ix s ^ rid_str rid
let ival ix rid = if ix.uniq then rid_str rid else "\000"
let ikl t ix = List.fold_left (fun a c -> a + tsize (snd t.cl.(c))) 0 ix.cols + (if ix.uniq then 0 else 3)
let _ = ikl

(* ---- descriptor ---- *)
let write_desc t =
  let b = Bytes.make 256 '\000' in
  Bytes.set b 0 (Char.chr k_desc);
  Bytes.blit_string (pad_name t.tname) 0 b 1 8;
  Bytes.set b 9 (Char.chr (Array.length t.cl));
  set16 b 10 t.heap_all; set16 b 12 t.heap_free; set16 b 14 t.nrows;
  Bytes.set b 16 (Char.chr (List.length t.idx));
  Array.iteri (fun i (n, ty) ->
      let o = c_col0 + 10 * i in
      Bytes.blit_string (pad_name n) 0 b o 8;
      (match ty with
       | Int -> Bytes.set b (o + 8) '\001'; Bytes.set b (o + 9) '\002'
       | Char l -> Bytes.set b (o + 8) '\002'; Bytes.set b (o + 9) (Char.chr l))) t.cl;
  List.iteri (fun i ix ->
      let o = c_idx0 + 7 * i in
      set16 b o ix.hdr;
      Bytes.set b (o + 2) (if ix.uniq then '\001' else '\000');
      Bytes.set b (o + 3) (Char.chr (List.length ix.cols));
      List.iteri (fun j c -> Bytes.set b (o + 4 + j) (Char.chr c)) ix.cols) t.idx;
  Pager.write t.pg ~page:t.desc ~data:b

let layout cl =
  let n = Array.length cl in
  let offs = Array.make n 0 in
  let o = ref 0 in
  Array.iteri (fun i (_, ty) -> offs.(i) <- !o; o := !o + tsize ty) cl;
  (offs, !o)

let load_desc pg desc =
  let b = Bytes.copy (Pager.read pg ~page:desc) in
  if Char.code (Bytes.get b 0) <> k_desc then raise (Error "bad table descriptor");
  let nc = Char.code (Bytes.get b 9) in
  let cl = Array.init nc (fun i ->
      let o = c_col0 + 10 * i in
      let n = unpad (Bytes.sub_string b o 8) in
      let ty = if Bytes.get b (o + 8) = '\001' then Int
        else Char (Char.code (Bytes.get b (o + 9))) in
      (n, ty)) in
  let (offs, rowlen) = layout cl in
  let ni = Char.code (Bytes.get b 16) in
  let idx = build_list ni (fun i ->
      let o = c_idx0 + 7 * i in
      let hdr = get16 b o in
      let k = Char.code (Bytes.get b (o + 3)) in
      { cols = build_list k (fun j -> Char.code (Bytes.get b (o + 4 + j)));
        uniq = Bytes.get b (o + 2) = '\001';
        bt = Btree.open_ pg ~header:hdr; hdr }) in
  { pg; desc; tname = unpad (Bytes.sub_string b 1 8); cl; offs; rowlen;
    heap_all = get16 b 10; heap_free = get16 b 12; nrows = get16 b 14; idx }

(* ---- catalog ---- *)
let cat_max = 24

let init pg =
  let p = Pager.alloc pg in
  let b = Bytes.make 256 '\000' in
  Bytes.set b 0 (Char.chr k_cat);
  Pager.write pg ~page:p ~data:b;
  Pager.set_root pg ~slot:0 ~page:p

let cat_page pg =
  let p = Pager.root pg ~slot:0 in
  if p = 0 then raise (Error "no catalog");
  p

let cat_list pg =
  let b = Pager.read pg ~page:(cat_page pg) in
  let n = Char.code (Bytes.get b 1) in
  build_list n (fun i ->
      (unpad (Bytes.sub_string b (2 + 10 * i) 8), get16 b (2 + 10 * i + 8)))

let cat_write pg l =
  let b = Bytes.make 256 '\000' in
  Bytes.set b 0 (Char.chr k_cat);
  Bytes.set b 1 (Char.chr (List.length l));
  List.iteri (fun i (n, p) ->
      Bytes.blit_string (pad_name n) 0 b (2 + 10 * i) 8;
      set16 b (2 + 10 * i + 8) p) l;
  Pager.write pg ~page:(cat_page pg) ~data:b

let tables pg = List.map fst (cat_list pg)

let find_desc pg name =
  try List.assoc name (cat_list pg)
  with Not_found -> raise (Error ("no table " ^ name))

let open_ pg ~name = load_desc pg (find_desc pg name)

let create pg ~name ~columns:cols =
  if List.mem_assoc name (cat_list pg) then raise (Error ("table exists: " ^ name));
  let l = cat_list pg in
  if List.length l >= cat_max then raise (Error "too many tables");
  let cl = Array.of_list cols in
  if Array.length cl = 0 || Array.length cl > max_cols then raise (Error "1..16 columns");
  (* Array.iteri (index ignored) and not Array.iter: it is the only use of
     Array.iter (154 bytes), while Array.iteri is linked anyway *)
  Array.iteri (fun _ (n, ty) ->
      ignore (pad_name n);
      match ty with
      | Char k when k < 1 || k > 60 -> raise (Error "char length 1..60")
      | _ -> ()) cl;
  let (offs, rowlen) = layout cl in
  if rowlen > 200 then raise (Error "row too long");
  let desc = Pager.alloc pg in
  let t = { pg; desc; tname = name; cl; offs; rowlen; heap_all = 0; heap_free = 0;
            nrows = 0; idx = [] } in
  write_desc t;
  cat_write pg (l @ [(name, desc)]);
  t

let name t = t.tname
let columns t = Array.to_list t.cl
let count t = t.nrows

(* ---- heap ---- *)
let slot_off t s = hh + s * slot_size t

let new_heap_page t =
  let p = Pager.alloc t.pg in
  let b = Bytes.make 256 '\000' in
  Bytes.set b 0 (Char.chr k_heap);
  set16 b 2 t.heap_all;            (* next in the list of all the pages *)
  set16 b 4 t.heap_free;           (* next in the list of the pages with room *)
  Pager.write t.pg ~page:p ~data:b;
  t.heap_all <- p;
  t.heap_free <- p;
  p

let heap_insert t row =
  let p = if t.heap_free <> 0 then t.heap_free else new_heap_page t in
  let b = Bytes.copy (Pager.read t.pg ~page:p) in
  let ns = slots t in
  let s = ref 0 in
  while !s < ns && Bytes.get b (slot_off t !s) <> '\000' do incr s done;
  if !s >= ns then raise (Error "heap corrupt");
  let o = slot_off t !s in
  Bytes.set b o '\001';
  Bytes.blit_string row 0 b (o + 1) t.rowlen;
  (* is the page now full? then it leaves the list of the pages with room *)
  let full = ref true in
  for i = 0 to ns - 1 do if Bytes.get b (slot_off t i) = '\000' then full := false done;
  if !full then begin
    t.heap_free <- get16 b 4;
    set16 b 4 0
  end;
  Pager.write t.pg ~page:p ~data:b;
  (p, !s)

let heap_get t (p, s) =
  if p < Pager.first_data_page || p >= Pager.num_pages t.pg || s < 0 || s >= slots t
  then raise (Error "bad rowid");
  let b = Pager.read t.pg ~page:p in
  if Char.code (Bytes.get b 0) <> k_heap then raise (Error "bad rowid");
  let o = slot_off t s in
  if Bytes.get b o = '\000' then raise (Error "no such row");
  Bytes.sub_string b (o + 1) t.rowlen

let heap_delete t (p, s) =
  let b = Bytes.copy (Pager.read t.pg ~page:p) in
  let o = slot_off t s in
  let was_full = ref true in
  for i = 0 to slots t - 1 do if Bytes.get b (slot_off t i) = '\000' then was_full := false done;
  Bytes.fill b o (slot_size t) '\000';
  if !was_full then begin
    set16 b 4 t.heap_free;
    t.heap_free <- p
  end;
  Pager.write t.pg ~page:p ~data:b

let heap_set t (p, s) row =
  let b = Bytes.copy (Pager.read t.pg ~page:p) in
  Bytes.blit_string row 0 b (slot_off t s + 1) t.rowlen;
  Pager.write t.pg ~page:p ~data:b

(* ---- rows ---- *)
let index_add t ix rid s =
  try Btree.insert ix.bt ~key:(ikey t ix s rid) ~value:(ival ix rid)
  with Btree.Duplicate -> raise (Error "duplicate key")

let index_del t ix rid s =
  ignore (Btree.delete ix.bt ~key:(ikey t ix s rid))

let check_unique t s ignore_rid =
  List.iter (fun ix ->
      if ix.uniq then
        match Btree.find ix.bt ~key:(key_of t ix s) with
        | Some v when Some (rid_of v) <> ignore_rid -> raise (Error "duplicate key")
        | _ -> ()) t.idx

let insert t ~row =
  let s = encode t row in
  check_unique t s None;
  let rid = heap_insert t s in
  List.iter (fun ix -> index_add t ix rid s) t.idx;
  t.nrows <- t.nrows + 1;
  write_desc t;
  rid

let get t ~rowid:rid = decode t (heap_get t rid)

let delete t ~rowid:rid =
  let s = heap_get t rid in
  List.iter (fun ix -> index_del t ix rid s) t.idx;
  heap_delete t rid;
  t.nrows <- t.nrows - 1;
  write_desc t

let update t ~rowid:rid ~row =
  let old = heap_get t rid in
  let s = encode t row in
  check_unique t s (Some rid);
  List.iter (fun ix ->
      if key_of t ix old <> key_of t ix s then begin
        index_del t ix rid old;
        index_add t ix rid s
      end) t.idx;
  heap_set t rid s

let scan t ~f =
  let rec pages p =
    if p <> 0 then begin
      let b = Bytes.copy (Pager.read t.pg ~page:p) in
      let next = get16 b 2 in
      let rec slots_ i =
        if i >= slots t then true
        else if Bytes.get b (slot_off t i) = '\000' then slots_ (i + 1)
        else if f (p, i) (decode t (Bytes.sub_string b (slot_off t i + 1) t.rowlen))
        then slots_ (i + 1) else false in
      if slots_ 0 then pages next
    end in
  pages t.heap_all

(* ---- indexes ---- *)
let col_no t n =
  let r = ref (-1) in
  Array.iteri (fun i (c, _) -> if c = n then r := i) t.cl;
  if !r < 0 then raise (Error ("no column " ^ n));
  !r

let find_index t cols =
  let cs = List.map (col_no t) cols in
  let rec go = function
    | [] -> None
    | ix :: r -> if ix.cols = cs then Some ix else go r in
  go t.idx

let indexes t =
  List.map (fun ix -> (List.map (fun c -> fst t.cl.(c)) ix.cols, ix.uniq)) t.idx

let index_for t ~columns:cols =
  let cs = List.map (col_no t) cols in
  let rec prefix a b = match a, b with
    | [], _ -> true
    | x :: ra, y :: rb -> x = y && prefix ra rb
    | _ -> false in
  List.exists (fun ix -> prefix cs ix.cols) t.idx

let create_index ?(unique = false) t ~columns:cols =
  if List.length t.idx >= max_idx then raise (Error "too many indexes");
  if cols = [] || List.length cols > 3 then raise (Error "1..3 columns");
  let cs = List.map (col_no t) cols in
  let kl = List.fold_left (fun a c -> a + tsize (snd t.cl.(c))) 0 cs in
  if kl > 40 then raise (Error "index key too long");
  let vl = if unique then 3 else 1 in
  let hdr = Btree.create t.pg ~klen:(kl + (if unique then 0 else 3)) ~vlen:vl in
  let ix = { cols = cs; uniq = unique; bt = Btree.open_ t.pg ~header:hdr; hdr } in
  scan t ~f:(fun rid row ->
      ignore row;
      let s = heap_get t rid in
      index_add t ix rid s; true);
  t.idx <- t.idx @ [ix];
  write_desc t

(* the encoded prefix of the key from the values; [fill] completes it *)
let key_prefix t ix vals =
  let rec go cs vs acc = match cs, vs with
    | _, [] -> acc
    | c :: rc, v :: rv -> go rc rv (acc ^ enc_col (snd t.cl.(c)) v)
    | [], _ -> raise (Error "too many values") in
  go ix.cols vals ""

let ix_for_cols t cols =
  match find_index t cols with
  | Some ix -> ix
  | None -> raise (Error "no such index")

let lookup t ~columns:cols ~values:vals ~f =
  let ix = ix_for_cols t cols in
  let kp = key_prefix t ix vals in
  let kl = Btree.klen ix.bt in
  let start = kp ^ String.make (kl - String.length kp) '\000' in
  Btree.iter_from ix.bt ~from:start ~f:(fun k v ->
      if String.sub k 0 (String.length kp) <> kp then false
      else begin
        let rid = if ix.uniq then rid_of v else rid_of (String.sub k (kl - 3) 3) in
        f rid (get t ~rowid:rid)
      end)

let range t ~columns:cols ~values:vals ~f =
  let ix = ix_for_cols t cols in
  let kp = key_prefix t ix vals in
  let kl = Btree.klen ix.bt in
  let start = kp ^ String.make (kl - String.length kp) '\000' in
  Btree.iter_from ix.bt ~from:start ~f:(fun k v ->
      let rid = if ix.uniq then rid_of v else rid_of (String.sub k (kl - 3) 3) in
      f rid (get t ~rowid:rid))

let drop pg ~name =
  let t = open_ pg ~name in
  (* free the heap pages and the indexes *)
  let rec pages p =
    if p <> 0 then begin
      let next = get16 (Pager.read pg ~page:p) 2 in
      Pager.free pg ~page:p; pages next
    end in
  pages t.heap_all;
  List.iter (fun ix -> Btree.destroy ix.bt) t.idx;
  Pager.free pg ~page:t.desc;
  cat_write pg (List.remove_assoc name (cat_list pg))
