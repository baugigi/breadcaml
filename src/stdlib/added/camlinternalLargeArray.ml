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

(* A large array is an array of chunks (arrays) of 64 elements each; only the
   last chunk may be shorter. The chunk size is a power of two, so the chunk
   and the offset of an index are computed with a shift and a mask (no
   division), and it does not exceed [Sys.max_floatarray_length] (85), so the
   chunks can be unboxed float arrays: the structure of a large array does not
   depend on the type of its elements.  The outer array has at most
   [Sys.max_array_length] (255) chunks. *)

let mod_name_dot = "LargeArray."
let invalid_arg s = invalid_arg (mod_name_dot ^ s)

type 'a largearray = 'a array array

let shift = 6
let chunk = 1 lsl shift                 (* 64 *)
let mask = chunk - 1
let max_length = 255 * chunk            (* Sys.max_array_length * chunk *)

(* unsafe get and set, not in interface *)
let ( .!() ) a n =
  Array.unsafe_get (Array.unsafe_get a (n lsr shift)) (n land mask)

let ( .!()<- ) a n elt =
  Array.unsafe_set (Array.unsafe_get a (n lsr shift)) (n land mask) elt

(* [chunks n mk] is the array of the chunks of a large array of length [n];
   [mk c len] makes chunk number [c], of length [len]. *)
let chunks n mk =
  let nc = (n + mask) lsr shift in
  Array.init nc (fun c -> mk c (if c < nc - 1 then chunk else n - (c lsl shift)))


let empty = [||]

let length a = match Array.length a with
  | 0 -> 0
  | nc -> ((nc - 1) lsl shift) + Array.length (Array.unsafe_get a (nc - 1))

let get a n =
  if n < 0 || n >= length a then invalid_arg "get"
  else a.!(n)

let set a n elt =
  if n < 0 || n >= length a then invalid_arg "set"
  else a.!(n)<-elt

let ( .$()   ) = get
let ( .$()<- ) = set

let make n elt =
  if n < 0 || n > max_length then invalid_arg "make"
  else chunks n (fun _ len -> Array.make len elt)

let init n f =
  if n < 0 || n > max_length then invalid_arg "init"
  else chunks n (fun c len ->
      let base = c lsl shift in
      Array.init len (fun i -> f (base + i)))

let copy a =          Array.map Array.copy a
let exists p =        Array.exists (Array.exists p)
let for_all p =       Array.for_all (Array.for_all p)
let fold_left f =     Array.fold_left (Array.fold_left f)
let fold_left_map f = Array.fold_left_map (Array.fold_left_map f)
let fold_right f =    Array.fold_right (Array.fold_right f)
let iter f =          Array.iter (Array.iter f)
let map f =           Array.map (Array.map f)
let mem x =           Array.exists (Array.mem x)
let memq x =          Array.exists (Array.memq x)

(* Two large arrays of the same length have the same structure. *)
let same_length name a b =
  if length a <> length b then invalid_arg name

let iter2 f a b =     same_length "iter2" a b; Array.iter2 (Array.iter2 f) a b
let map2 f a b =      same_length "map2" a b; Array.map2 (Array.map2 f) a b
let for_all2 p a b =  same_length "for_all2" a b;
                      Array.for_all2 (Array.for_all2 p) a b
let exists2 p a b =   same_length "exists2" a b;
                      Array.exists2 (Array.exists2 p) a b

let iteri f a =
  Array.iteri (fun c ch ->
      let base = c lsl shift in
      Array.iteri (fun i x -> f (base + i) x) ch) a

let mapi f a =
  Array.mapi (fun c ch ->
      let base = c lsl shift in
      Array.mapi (fun i x -> f (base + i) x) ch) a

let make_matrix sx sy init =
  let res = make sx [||] in
  for x = 0 to pred sx do res.!(x) <- make sy init done;
  res

(* Copy [len] elements, taking care of the chunk boundaries and, if [a1 == a2],
   of the overlapping of the source and destination. *)
let blit_unchecked a1 ofs1 a2 ofs2 len =
  if a1 != a2 || ofs1 > ofs2 then begin    (* forward *)
    let i1 = ref ofs1 and i2 = ref ofs2 and rem = ref len in
    while !rem > 0 do
      let o1 = !i1 land mask and o2 = !i2 land mask in
      let k = chunk - (if o1 > o2 then o1 else o2) in
      let k = if k > !rem then !rem else k in
      Array.blit (Array.unsafe_get a1 (!i1 lsr shift)) o1
        (Array.unsafe_get a2 (!i2 lsr shift)) o2 k;
      i1 := !i1 + k; i2 := !i2 + k; rem := !rem - k
    done
  end else if ofs1 < ofs2 then begin       (* backward *)
    let e1 = ref (ofs1 + len) and e2 = ref (ofs2 + len) and rem = ref len in
    while !rem > 0 do
      let k1 = ((!e1 - 1) land mask) + 1 and k2 = ((!e2 - 1) land mask) + 1 in
      let k = if k1 < k2 then k1 else k2 in
      let k = if k > !rem then !rem else k in
      e1 := !e1 - k; e2 := !e2 - k; rem := !rem - k;
      Array.blit (Array.unsafe_get a1 (!e1 lsr shift)) (!e1 land mask)
        (Array.unsafe_get a2 (!e2 lsr shift)) (!e2 land mask) k
    done
  end                                      (* a1 == a2 && ofs1 = ofs2 *)

let blit a1 ofs1 a2 ofs2 len =
  if len < 0 || ofs1 < 0 || ofs2 < 0 || ofs1 > length a1 - len
     || ofs2 > length a2 - len then invalid_arg "blit"
  else blit_unchecked a1 ofs1 a2 ofs2 len

let fill a ofs len v =
  if ofs < 0 || len < 0 || ofs > length a - len then invalid_arg "fill"
  else begin
    let i = ref ofs and rem = ref len in
    while !rem > 0 do
      let o = !i land mask in
      let k = chunk - o in
      let k = if k > !rem then !rem else k in
      Array.fill (Array.unsafe_get a (!i lsr shift)) o k v;
      i := !i + k; rem := !rem - k
    done
  end

let sub a ofs len =
  if ofs < 0 || len < 0 || ofs > length a - len then invalid_arg "sub"
  else if len = 0 then [||]
  else begin
    let r = make len a.!(ofs) in
    blit_unchecked a ofs r 0 len;
    r
  end

let append a1 a2 = match length a1, length a2 with
  | 0, 0 -> [||]
  | 0, _ -> copy a2
  | _, 0 -> copy a1
  | l1, l2 ->
    if l1 > max_length - l2 then invalid_arg "append"
    else begin
      let r = make (l1 + l2) a1.!(0) in
      blit_unchecked a1 0 r 0 l1;
      blit_unchecked a2 0 r l1 l2;
      r
    end

let concat lst =
  let sum_length accu a =
    let l = length a in
    if accu > max_length - l then invalid_arg "concat" else accu + l in
  let size = List.fold_left sum_length 0 lst in
  if size = 0 then [||]
  else begin
    let first = List.find (fun a -> length a > 0) lst in
    let r = make size first.!(0) in
    ignore (List.fold_left (fun ofs a ->
        let l = length a in blit_unchecked a 0 r ofs l; ofs + l) 0 lst);
    r
  end

let to_list a = fold_right (fun x l -> x :: l) a []

let of_list = function
  | [] -> [||]
  | hd :: tl as l ->
    let n = List.length l in
    if n > max_length then invalid_arg "of_list"
    else begin
      let a = make n hd in
      let rec fill i = function
        | [] -> a
        | hd :: tl -> a.!(i) <- hd; fill (succ i) tl in
      fill 1 tl
    end

let of_rev_list = function
  | [] -> [||]
  | hd :: tl as l ->
    let n = List.length l in
    if n > max_length then invalid_arg "of_rev_list"
    else begin
      let a = make n hd in
      let rec fill i = function
        | [] -> a
        | hd :: tl -> a.!(i) <- hd; fill (pred i) tl in
      fill (n - 2) tl
    end

let of_seq i =
  let l = Seq.fold_left (fun acc x -> x :: acc) [] i in
  of_rev_list l

let find_opt p a =
  let n = length a in
  let rec loop i =
    if i = n then None
    else let x = a.!(i) in
      if p x then Some x
      else loop (succ i) in
  loop 0

let find_map f a =
  let n = length a in
  let rec loop i =
    if i = n then None
    else match f a.!(i) with
      | None -> loop (succ i)
      | Some _ as r -> r in
  loop 0

let findi_opt p a =
  let n = length a in
  let rec loop i =
    if i = n then None
    else let x = a.!(i) in
      if p x then Some (x, i)
      else loop (succ i) in
  loop 0

let findi_map f a =
  let n = length a in
  let rec loop i =
    if i = n then None
    else match f a.!(i) with
      | None -> loop (succ i)
      | Some x -> Some (x, i) in
  loop 0

let split x =
  let n = length x in
  if n = 0 then ([||], [||])
  else begin
    let a0, b0 = x.!(0) in
    let a = make n a0 in
    let b = make n b0 in
    for i = 1 to pred n do
      let ai, bi = x.!(i) in
      a.!(i) <- ai;
      b.!(i) <- bi
    done;
    a, b
  end

let combine a b =
  let n = length a in
  if n <> length b then invalid_arg "combine"
  else if n = 0 then [||]
  else begin
    let res = make n (a.!(0), b.!(0)) in
    for i = 1 to pred n do res.!(i) <- (a.!(i), b.!(i)) done;
    res
  end

(*--
exception Bottom of int
let sort cmp a =
  (* Heap Sort.
     Not a stable sorting algorythm, but it runs in constant heap space and
     (at most) logarithmic stack space. *)
  let ( << ) a b = cmp a b < 0 in
  let maxson l i =
    let i31 = succ (i * 3) in
    let i32 = succ i31 in
    let i33 = succ i32 in
    let x = ref i31 in
    if i33 < l then
      (if a.!(i31) << a.!(i32) then  x := i32;
       if a.!(!x)  << a.!(i33) then  x := i33;
       !x)
    else if i32 < l && a.!(i31) << a.!(i32) then i32
    else if i31 < l then i31
    else raise (Bottom i)
  in
  let rec trickledown l i e =
    let j = maxson l i in
    if e << a.!(j) then
      (a.!(i) <- a.!(j);
       trickledown l j e)
    else a.!(i) <- e
  in
  let rec trickleup i e =
    let father = pred i / 3 in
    assert (i <> father);
    if a.!(father) << e then
      (a.!(i) <- a.!(father);
       if father > 0 then trickleup father e else a.!(0) <- e)
    else a.!(i) <- e
  in
  let trickle l i e =
    try trickledown l i e with
    | Bottom i -> a.!(i) <- e
  in
  let rec bubbledown l i =
    let j = maxson l i in
    a.!(i) <- a.!(j);
    bubbledown l j
  in
  let bubble l i =
    try bubbledown l i with
    | Bottom i -> i
  in
  let l = length a in
  for i = pred (succ l / 3) downto 0 do
    trickle l i a.!(i)
  done;
  for i = pred l downto 2 do
    let e = a.!(i) in
    a.!(i) <- a.!(0);
    trickleup (bubble i 0) e
  done;
  if l > 1 then
    let e = a.!(1) in
    a.!(1) <- a.!(0);
    a.!(0) <- e

let cutoff = 5
let stable_sort cmp a =
  (* Merge Sort.
     It uses a temporary large array of length [n/2], where [n] is [length a].
     Usually faster than Heap Sort, but it doesn't run in constant heap space.
     It's a stable sorting algorithm (i.e. elements that compare equal are kept
     in their original order. *)
  let merge src1ofs src1len src2 src2ofs src2len dst dstofs =
    let src1r = src1ofs + src1len
    and src2r = src2ofs + src2len in
    let rec loop i1 s1 i2 s2 d =
      if cmp s1 s2 <= 0 then
        (dst.!(d) <- s1;
         let i1 = succ i1 in
         if i1 < src1r then loop i1 a.!(i1) i2 s2 (succ d)
         else blit_unchecked src2 i2 dst (succ d) (src2r - i2))
      else
        (dst.!(d) <- s2;
         let i2 = succ i2 in
         if i2 < src2r then loop i1 s1 i2 src2.!(i2) (succ d)
         else blit_unchecked a i1 dst (succ d) (src1r - i1))
    in
    loop src1ofs a.!(src1ofs) src2ofs src2.!(src2ofs) dstofs
  in
  let isortto srcofs dst dstofs len =
    for i = 0 to pred len do
      let e = a.!(srcofs + i) in
      let j = ref (pred (dstofs + i)) in
      while (!j >= dstofs && cmp dst.!(!j) e > 0) do
        dst.!(succ !j) <- dst.!(!j);
        decr j
      done;
      dst.!(succ !j) <- e
    done
  in
  let rec sortto srcofs dst dstofs len =
    if len <= cutoff then isortto srcofs dst dstofs len
    else
      let l1 = len / 2 in
      let l2 = len - l1 in
      sortto (srcofs + l1) dst (dstofs + l1) l2;
      sortto srcofs a (srcofs + l2) l1;
      merge (srcofs + l2) l1 dst (dstofs + l1) l2 dst dstofs
  in
  let l = length a in
  if l <= cutoff then isortto 0 a 0 l
  else
    let l1 = l / 2 in
    let l2 = l - l1 in
    let t = make l2 a.!(0) in
    sortto l1 t 0 l2;
    sortto 0 a l2 l1;
    merge l2 l1 t 0 l2 a 0
--*)
(*++ *)
let sort cmp a =
  (* Heap Sort (binary heap): the code is much smaller than the original one.
     Not a stable sorting algorithm, but it runs in constant heap space. *)
  let l = length a in
  let rec sift i n e =
    let c = i + i + 1 in
    if c < n then begin
      let c = if c + 1 < n && cmp (get a c) (get a (c + 1)) < 0
              then c + 1 else c in
      if cmp e (get a c) < 0 then (set a i (get a c); sift c n e)
      else set a i e
    end else set a i e in
  for i = l / 2 - 1 downto 0 do sift i l (get a i) done;
  for n = l - 1 downto 1 do
    let e = get a n in
    set a n (get a 0);
    sift 0 n e
  done

let stable_sort cmp a =
  (* Merge Sort: the code is much smaller than the original one. *)
  let n = length a in
  if n > 1 then begin
    let t = make ((n + 1) / 2) (get a 0) in
    let rec msort lo hi =
      if hi - lo > 1 then begin
        let mid = (lo + hi) / 2 in
        msort lo mid;
        msort mid hi;
        blit a lo t 0 (mid - lo);
        let i = ref 0 and j = ref mid and k = ref lo in
        while !k < !j do
          if !j < hi && cmp (get a !j) (get t !i) < 0
          then (set a !k (get a !j); incr j)
          else (set a !k (get t !i); incr i);
          incr k
        done
      end in
    msort 0 n
  end
(* ++*)

let fast_sort = stable_sort

(*++ *)
external sort_int_ : int array array -> bool -> unit =
  "caml_nonstd_largearray_sort_int"
external sort_string_ : string array array -> bool -> unit =
  "caml_nonstd_largearray_sort_string"
external sort_float_ : float array array -> bool -> unit =
  "caml_nonstd_largearray_sort_float"
let sort_int ?(desc = false) a = sort_int_ a desc
let sort_string ?(desc = false) a = sort_string_ a desc
let sort_float ?(desc = false) a = sort_float_ a desc
(* ++*)

let to_seq a =
  let n = length a in
  let rec aux i () =
    if i < n then Seq.Cons (a.!(i), aux (succ i))
    else Seq.Nil in
  aux 0

let to_seqi a =
  let n = length a in
  let rec aux i () =
    if i < n then Seq.Cons ((i, a.!(i)), aux (succ i))
    else Seq.Nil in
  aux 0
