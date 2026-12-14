(* out: outlining of repeated instruction sequences (bcamlopt -O size).

   After the dead code elimination the whole program is text.  Straight-line
   sequences of instructions (no labels, branches, local-label operands or
   stack tricks) that occur at least twice are moved into a subroutine, and
   every occurrence becomes a `jsr`.  A sequence of L bytes occurring k times
   saves k*(L-3) - (L+1) bytes.  The choice is greedy, the best candidate
   first (lazily re-evaluated: the occurrences of the already outlined code
   are gone). *)
open Util

let plain = SS.of_list [ "lda"; "ldx"; "ldy"; "sta"; "stx"; "sty"; "adc"; "sbc"; "and"; "ora";
                         "eor"; "cmp"; "cpx"; "cpy"; "inc"; "dec"; "asl"; "lsr"; "rol"; "ror";
                         "tax"; "tay"; "txa"; "tya"; "inx"; "iny"; "dex"; "dey"; "clc"; "sec";
                         "bit" ]

(* Runtime primitives allowed inside an outlined routine: plain subroutines
   (JSR/RTS, tail JMP to another subroutine; no return address inspected, no
   inline data after the call, no stack tricks), checked in the asm sources.
   They may raise: caml_RAISE resets the hardware stack, so the extra return
   address of the outlined routine is simply discarded.  Calls whose result
   depends on the return address (caml_gcm and its inline bytes, ...) are
   not in the list. *)
let call_ok =
  Str.regexp ("^\\(caml_\\(sp_sub\\|sp_add\\|alloc_n\\|alloc_h\\|bcamlopt_mul\\|"
              ^ "bcamlopt_div\\|bcamlopt_mod\\|nf_[A-Za-z0-9_]+\\|modify\\|initialize\\|"
              ^ "load_newblk\\|create_bytes\\|make_vect\\|blit_string\\|blit_bytes\\|"
              ^ "fresh_oo_id\\|nonstd_db_get16\\|nonstd_db_set16\\)\\|caml_ol[0-9]+\\|caml_tm[0-9]+\\)$")

(* Calls to OCaml functions inside an outlined routine are allowed only if the
   callee can never install an exception handler.  caml_RAISE resets the
   hardware stack to its base (all the return addresses of OCaml code live in
   the software stack), so a handler that catches an exception inside the
   callee would also discard the return address of the outlined routine.
   [trap_free] is the set of such callees (None: no restriction, used by the
   tail merging, which has no extra return address). *)
let ocaml_call = Str.regexp "^caml[A-Z][A-Za-z0-9_]*$"
let trap_free : SS.t option ref = ref None

(* the name of a global label of an OCaml function at the start of [l]:
   "camlFoo__bar_12:" or "camlFoo__bar_12" (alone, or with a comment) *)
let ocaml_label l =
  let n = String.length l in
  if n > 5 && starts_with "caml" l && l.[4] >= 'A' && l.[4] <= 'Z' then begin
    let i = ref 5 in
    while !i < n && is_word l.[!i] do incr i done;
    let name = String.sub l 0 !i in
    if !i < n && l.[!i] = ':' then Some name
    else begin
      let j = ref !i in
      while !j < n && is_space l.[!j] do incr j done;
      if !j = n || l.[!j] = ';' then Some name else None
    end
  end else None

(* OCaml functions that, directly or through calls, never push a trap
   frame (nor call an unknown closure or an unknown label). *)
let compute_trap_free texts =
  let funcs : (string, bool ref * SS.t ref) Hashtbl.t = Hashtbl.create 1024 in
  let cur = ref None in
  List.iter (fun t ->
      List.iter (fun l ->
          if l <> "" && not (is_space l.[0]) && l.[0] <> ';' then begin
            match ocaml_label l with
            | Some nm ->
              cur := Some nm;
              if not (Hashtbl.mem funcs nm) then Hashtbl.add funcs nm (ref false, ref SS.empty)
            | None -> if not (starts_with "." l) then cur := None
          end else
            match !cur with
            | None -> ()
            | Some c ->
              let b, cs = Hashtbl.find funcs c in
              let n = String.length l in
              let word_end k = k >= n || not (is_word l.[k]) in
              List.iter (fun op ->
                  let p = "\t" ^ op ^ " TRAPSP" in
                  if starts_with p l && word_end (String.length p) then b := true)
                [ "sta"; "stx"; "sty"; "inc"; "dec" ];
              let target =
                if starts_with "\tjsr " l || starts_with "\tjmp " l then begin
                  let j = ref 5 in
                  while !j < n && not (is_space l.[!j]) do incr j done;
                  if !j > 5 then Some (String.sub l 5 (!j - 5)) else None
                end else None in
              (match target with
               | Some tgt ->
                 if re_match ocaml_call tgt then cs := SS.add tgt !cs
                 else if tgt = "caml_icall" || tgt = "caml_PHTRP" || starts_with "caml_icall" tgt then b := true
               | None -> ()))
        (split_lines t)) texts;
  let bad = ref SS.empty in
  Hashtbl.iter (fun f (b, _) -> if !b then bad := SS.add f !bad) funcs;
  let changed = ref true in
  while !changed do
    changed := false;
    Hashtbl.iter (fun f (_, cs) ->
        if not (SS.mem f !bad)
        && SS.exists (fun c -> SS.mem c !bad || not (Hashtbl.mem funcs c)) !cs then begin
          bad := SS.add f !bad; changed := true
        end) funcs
  done;
  Hashtbl.fold (fun f _ acc -> if SS.mem f !bad then acc else SS.add f acc) funcs SS.empty

(* a local label ('.L12') in an operand *)
let is_local arg =
  let n = String.length arg in
  let r = ref false in
  for i = 0 to n - 2 do
    if arg.[i] = '.' && is_alpha arg.[i + 1]
       && (i = 0 || not (is_word arg.[i - 1] || arg.[i - 1] = '$' || arg.[i - 1] = '#'))
    then r := true
  done;
  !r

let re_size_hex = Str.regexp "\\$\\([0-9A-Fa-f]+\\)[ \t]*\\(\\+[ \t]*[0-9]+\\)?\\(,[xy]\\)?$"
let re_size_name = Str.regexp "\\(ACCU\\|SP\\|ENV\\|TRAPSP\\|HEAP\\|BLK\\|TMP\\)\\([ \t]*\\+[ \t]*[0-9]+\\)?$"
let re_size_zp = Str.regexp "\\$[0-9A-Fa-f][0-9A-Fa-f]\\(\\+[0-9]+\\)?$"

(* size in bytes of an instruction *)
let size op arg =
  if List.mem op [ "tax"; "tay"; "txa"; "tya"; "inx"; "iny"; "dex"; "dey"; "clc"; "sec" ]
  || (List.mem op [ "asl"; "lsr"; "rol"; "ror" ] && arg = "") then 1
  else if op = "jsr" then 3
  else if starts_with "#" arg || starts_with "(" arg then 2
  else if re_match re_size_hex arg
       && String.length (Str.matched_group 1 arg) <= 2
       && grp arg 2 = None && grp arg 3 = None then 2
  else if re_match re_size_name arg || re_match re_size_zp arg then 2
  else 3

(* an instruction that can be moved into a routine: (op, arg) *)
let eligible line =
  match parse_insn line with
  | None -> None
  | Some (op, arg) ->
    if is_local arg then None
    else if SS.mem op plain then Some (op, arg)
    else if op = "jsr" && re_match call_ok arg then Some (op, arg)
    else if op = "jsr" && re_match ocaml_call arg
         && (match !trap_free with None -> true | Some s -> SS.mem arg s) then Some (op, arg)
    else None

let key_of (op, arg) = op ^ " " ^ arg

(* a sequence of keys as one string: the order of these strings is the order
   of the tuples of strings *)
let seq_key keys = String.concat "" (List.map (fun k -> k ^ "\n") keys)
let seq_keys s =
  match List.rev (split_lines s) with
  | "" :: r -> List.rev r
  | l -> List.rev l

module Heap = Set.Make (struct
    type t = int * string
    let compare = compare
  end)

let outline_pass ?(verbose = false) ?(min_net = 2) texts first_id =
  let lines = Array.of_list (List.map (fun t -> Array.of_list (split_lines t)) texts) in
  (* blocks: (unit, [(line index, (op, arg))]) *)
  let blocks = ref [] in
  Array.iteri (fun ti l ->
      let cur = ref [] in
      Array.iteri (fun i line ->
          match eligible line with
          | Some e -> cur := (i, e) :: !cur
          | None ->
            let s = strip (nocomment line) in
            if s <> "" then begin
              if !cur <> [] then (blocks := (ti, Array.of_list (List.rev !cur)) :: !blocks; cur := [])
            end) l;
      if !cur <> [] then blocks := (ti, Array.of_list (List.rev !cur)) :: !blocks) lines;
  let blocks = Array.of_list (List.rev !blocks) in
  let keys = Array.map (fun (_, b) -> Array.map (fun (_, e) -> key_of e) b) blocks in
  let sz = Array.map (fun (_, b) -> Array.map (fun (_, (op, arg)) -> size op arg) b) blocks in
  let cand : (string, (int * int) list ref) Hashtbl.t = Hashtbl.create 100000 in
  let maxn = 40 in
  Array.iteri (fun bi k ->
      let n = Array.length k in
      for nn = 2 to min maxn n do
        for i = 0 to n - nn do
          let buf = Buffer.create 64 in
          for j = i to i + nn - 1 do Buffer.add_string buf k.(j); Buffer.add_char buf '\n' done;
          let key = Buffer.contents buf in
          match Hashtbl.find_opt cand key with
          | Some r -> r := (bi, i) :: !r
          | None -> Hashtbl.add cand key (ref [ (bi, i) ])
        done
      done) keys;
  let cand = Hashtbl.fold (fun k r acc -> (k, List.rev !r) :: acc) cand [] in
  let cand_t : (string, (int * int) list) Hashtbl.t = Hashtbl.create (List.length cand) in
  List.iter (fun (k, p) -> Hashtbl.replace cand_t k p) cand;
  let used = Array.map (fun k -> Array.make (Array.length k) false) keys in
  let evaluate g pos =
    let nn = List.length (seq_keys g) in
    let sel = ref [] and last = Hashtbl.create 8 in
    List.iter (fun (bi, i) ->
        let l = try Hashtbl.find last bi with Not_found -> -99 in
        if l + nn <= i then begin
          let free = ref true in
          for j = i to min (i + nn - 1) (Array.length used.(bi) - 1) do
            if used.(bi).(j) then free := false
          done;
          if !free then (sel := (bi, i) :: !sel; Hashtbl.replace last bi i)
        end) pos;
    let sel = List.rev !sel in
    if List.length sel < 2 then (0, sel, 0)
    else begin
      let bi, i = List.hd sel in
      let l = ref 0 in
      for j = i to i + nn - 1 do l := !l + sz.(bi).(j) done;
      (List.length sel * (!l - 3) - (!l + 1), sel, !l)
    end in
  let heap = ref Heap.empty in
  List.iter (fun (g, pos) ->
      if List.length pos >= 2 then begin
        let net, _, _ = evaluate g pos in
        if net >= min_net then heap := Heap.add (-net, g) !heap
      end) cand;
  let routines = ref [] and nroutines = ref 0 and total = ref 0 in
  let sites : (int * int, string option) Hashtbl.t = Hashtbl.create 1024 in
  while not (Heap.is_empty !heap) do
    let (negnet, g) as top = Heap.min_elt !heap in
    ignore negnet;
    heap := Heap.remove top !heap;
    let net, sel, _ = evaluate g (Hashtbl.find cand_t g) in
    if net >= min_net then begin
      if (not (Heap.is_empty !heap)) && net < - (fst (Heap.min_elt !heap)) then
        heap := Heap.add (-net, g) !heap
      else begin
        let name = Printf.sprintf "caml_ol%d" (first_id + !nroutines) in
        routines := (name, seq_keys g) :: !routines;
        incr nroutines;
        total := !total + net;
        let nn = List.length (seq_keys g) in
        List.iter (fun (bi, i) ->
            for j = i to i + nn - 1 do used.(bi).(j) <- true done;
            let ti, b = blocks.(bi) in
            Hashtbl.replace sites (ti, fst b.(i)) (Some name);
            for j = i + 1 to i + nn - 1 do Hashtbl.replace sites (ti, fst b.(j)) None done) sel
      end
    end
  done;
  let routines = List.rev !routines in
  (* rewrite *)
  let newl = Array.map (fun l -> Array.map (fun x -> Some x) l) lines in
  Hashtbl.iter (fun (ti, li) name ->
      newl.(ti).(li) <- (match name with None -> None | Some nm -> Some ("\tjsr " ^ nm))) sites;
  let out = Array.to_list (Array.map (fun l ->
      let res = ref [] in
      Array.iter (function
          | None -> ()
          | Some x ->
            (match !res with
             | prev :: rest when x = "\trts" && starts_with "\tjsr caml_ol" prev ->
               res := replace_all "jsr" "jmp" prev :: rest
             | _ -> res := x :: !res)) l;
      join_lines (List.rev !res)) newl) in
  let rt = ref [ ";; ---- outlined code (bcamlout)" ] in
  List.iter (fun (name, g) ->
      let body = List.map (fun x -> "\t" ^ x) g in
      let rbody = List.rev body in
      let body, tail =
        if starts_with "\tjsr " (List.hd rbody) then
          (List.rev (replace_all "jsr" "jmp" (List.hd rbody) :: List.tl rbody), [])
        else (body, [ "\trts" ]) in
      rt := List.rev_append (name :: (body @ tail)) !rt) routines;
  if verbose then
    Printf.eprintf "outline pass: %d routines, estimated saving %d bytes\n" !nroutines !total;
  (out @ [ join_lines (List.rev !rt) ], !nroutines, !total)

(* cross jumping: when several blocks end with the same instructions and the
   same terminator (rts / jmp), only one copy is kept and the others jump to
   it *)
let tail_merge ?(verbose = false) texts =
  let lines = Array.of_list (List.map (fun t -> Array.of_list (split_lines t)) texts) in
  (* a terminator: "\trts" or "\tjmp target" *)
  let term line =
    if starts_with "\trts" line then begin
      let r = lstrip (String.sub line 4 (String.length line - 4)) in
      if r = "" || r.[0] = ';' then Some ("rts", "") else None
    end else if starts_with "\tjmp " line then begin
      let arg = rstrip (nocomment (String.sub line 5 (String.length line - 5))) in
      if arg = "" then Some ("rts", "") else Some ("jmp", arg)
    end else None in
  let blocks = ref [] in
  Array.iteri (fun ti l ->
      let cur = ref [] in
      Array.iteri (fun i line ->
          match eligible line with
          | Some e -> cur := (i, e) :: !cur
          | None ->
            match term line with
            | Some e ->
              cur := (i, e) :: !cur;
              blocks := (ti, Array.of_list (List.rev !cur)) :: !blocks;
              cur := []
            | None ->
              let s = strip (nocomment line) in
              if s <> "" then cur := []) l) lines;
  let blocks = List.rev !blocks in
  let items = Array.of_list (List.filter_map (fun (ti, b) ->
      if Array.length b < 2 then None
      else Some (ti, b, Array.exists (fun (_, (_, a)) -> is_local a) b)) blocks) in
  let key bi d =
    let ti, b, local = items.(bi) in
    let n = Array.length b in
    let seq = ref [] in
    for j = n - d to n - 1 do seq := key_of (snd b.(j)) :: !seq done;
    ((if local then ti else -1), seq_key (List.rev !seq)) in
  let cand : (int * string, int list ref) Hashtbl.t = Hashtbl.create 10000 in
  Array.iteri (fun bi (_, b, _) ->
      for d = 2 to min (Array.length b) 40 do
        let k = key bi d in
        match Hashtbl.find_opt cand k with
        | Some r -> r := bi :: !r
        | None -> Hashtbl.add cand k (ref [ bi ])
      done) items;
  let cand = Hashtbl.fold (fun k r acc -> (k, List.rev !r) :: acc) cand [] in
  let cand_t = Hashtbl.create (List.length cand) in
  List.iter (fun (k, p) -> Hashtbl.replace cand_t k p) cand;
  let removed = Array.make (Array.length items) false in
  let esize (op, arg) = if op = "rts" then 1 else size op arg in
  let depth (_, s) = List.length (seq_keys s) in
  let net_of k pos =
    let d = depth k in
    let bi = List.hd pos in
    let _, b, _ = items.(bi) in
    let n = Array.length b in
    let l = ref 0 in
    for j = n - d to n - 1 do l := !l + esize (snd b.(j)) done;
    let cnt = List.length (List.filter (fun x -> not removed.(x)) pos) in
    ((cnt - 1) * (!l - 3), cnt) in
  let module H = Set.Make (struct
      type t = int * int * (int * string)
      let compare = compare
    end) in
  let heap = ref H.empty in
  List.iter (fun (k, pos) ->
      if List.length pos >= 2 then begin
        let net, _ = net_of k pos in
        if net > 0 then heap := H.add (-net, depth k, k) !heap
      end) cand;
  let labels : (int * int, string) Hashtbl.t = Hashtbl.create 64 in
  let repl : (int * int, string option) Hashtbl.t = Hashtbl.create 64 in
  let cnt = ref 0 and best_total = ref 0 in
  while not (H.is_empty !heap) do
    let ((_, d, k) as top) = H.min_elt !heap in
    heap := H.remove top !heap;
    let pos = Hashtbl.find cand_t k in
    let net, _ = net_of k pos in
    if net > 0 then begin
      let (hn, _, _) = if H.is_empty !heap then (min_int, 0, (0, "")) else H.min_elt !heap in
      if (not (H.is_empty !heap)) && net < - hn then heap := H.add (-net, d, k) !heap
      else begin
        let live = List.filter (fun x -> not removed.(x)) pos in
        let keep = List.hd live in
        let d = depth k in
        let ti, b, _ = items.(keep) in
        let name = Printf.sprintf "caml_tm%d" !cnt in
        incr cnt;
        Hashtbl.replace labels (ti, fst b.(Array.length b - d)) name;
        List.iter (fun x ->
            let tj, bj, _ = items.(x) in
            let n = Array.length bj in
            let first = fst bj.(n - d) in
            Hashtbl.replace repl (tj, first) (Some ("\tjmp " ^ name));
            for j = n - d + 1 to n - 1 do Hashtbl.replace repl (tj, fst bj.(j)) None done;
            removed.(x) <- true) (List.tl live);
        removed.(keep) <- true;
        best_total := !best_total + net
      end
    end
  done;
  let newl = Array.map (fun l -> Array.map (fun x -> Some x) l) lines in
  Hashtbl.iter (fun (ti, i) name ->
      match newl.(ti).(i) with
      | Some l -> newl.(ti).(i) <- Some (name ^ "\n" ^ l)
      | None -> ()) labels;
  Hashtbl.iter (fun (ti, i) t -> newl.(ti).(i) <- t) repl;
  if verbose then
    Printf.eprintf "tail merge: %d tails, estimated saving %d bytes\n" !cnt !best_total;
  Array.to_list (Array.map (fun l ->
      join_lines (List.filter_map (fun x -> x) (Array.to_list l))) newl)

(* repeated passes: the routines themselves are searched again *)
let outline ?(verbose = false) texts =
  let n = ref 0 in
  trap_free := Some (compute_trap_free texts);
  let texts = ref texts in
  (try
     for _ = 0 to 5 do
       let t, k, total = outline_pass ~verbose !texts !n in
       texts := t;
       n := !n + k;
       if total < 8 then raise Exit
     done
   with Exit -> ());
  trap_free := None;
  tail_merge ~verbose !texts
