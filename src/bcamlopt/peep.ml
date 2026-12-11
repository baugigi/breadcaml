(* peep: peephole optimizer of the text assembly of bcamlopt (-O size):
   redundancies of the code generator.  The rules are tried in order on every
   instruction, until none applies any more.  Environment: BCAMLPEEP_OFF is a
   string of letters, the rules (A..O) to disable. *)
open Util

let poff = match Sys.getenv_opt "BCAMLPEEP_OFF" with Some s -> s | None -> ""
let enabled c = not (String.contains poff c)

let re_zp = Str.regexp "^\\$\\([0-9A-Fa-f][0-9A-Fa-f]\\)\\(\\+\\([0-9]+\\)\\)?$"

(* the zero page address of "$2F" or "$2F+1" *)
let zpnum a =
  if re_match re_zp a then
    Some (int_of_string ("0x" ^ Str.matched_group 1 a) + (match grp a 3 with Some n -> int_of_string n | None -> 0))
  else None

let is_zp a = zpnum a <> None

let re_safe_load = Str.regexp
    "^\\(#.*\\|\\$[0-9A-Fa-f][0-9A-Fa-f]\\(\\+[0-9]+\\)?\\|(SP),y\\|(\\$[0-9A-Fa-f][0-9A-Fa-f]\\(\\+[0-9]+\\)?),y\\)$"
let safe_load a = re_match re_safe_load a

let a_writers = [ "lda"; "pla"; "txa"; "tya" ]
let nz_overwrite = [ "lda"; "and"; "ora"; "eor"; "cmp"; "adc"; "sbc"; "pla"; "txa"; "tya"; "tax"; "tay"; "ldx"; "ldy"; "cpx"; "cpy" ]
let skip_ok = [ "iny"; "dey"; "clc"; "sec"; "ldy"; "ldx" ]
let br = [ "bcc"; "bcs"; "beq"; "bne"; "bmi"; "bpl"; "bvc"; "bvs" ]

let range_end l i limit = min (blen l) (i + limit)

(* A is overwritten before being read, in the straight line from line i *)
let a_dead l i =
  let r = ref None in
  let k = ref i in
  let e = range_end l i 6 in
  while !r = None && !k < e do
    (match bins l !k with
     | None -> r := Some false
     | Some (op, _) ->
       if List.mem op a_writers then r := Some true
       else if List.mem op [ "clc"; "sec"; "ldy"; "iny"; "dey"; "ldx"; "inx"; "dex" ] then ()
       else r := Some false);
    incr k
  done;
  match !r with Some b -> b | None -> false

(* the carry flag is not read before being rewritten, from line i *)
let c_dead l i =
  let r = ref None in
  let k = ref i in
  let e = range_end l i 12 in
  while !r = None && !k < e do
    (match bins l !k with
     | None ->
       let s = strip (bget l !k) in
       if starts_with "." s || s = "" then () else r := Some false
     | Some (op, _) ->
       if List.mem op [ "clc"; "sec"; "cmp"; "cpx"; "cpy"; "asl"; "lsr"; "jsr"; "rts" ] then r := Some true
       else if List.mem op [ "lda"; "ldx"; "ldy"; "sta"; "stx"; "sty"; "iny"; "dey"; "inx"; "dex"; "tax"; "tay"; "txa"; "tya";
                             "pha"; "and"; "ora"; "eor"; "inc"; "dec" ] then ()
       else r := Some false);
    incr k
  done;
  match !r with Some b -> b | None -> false

(* N, Z, C are overwritten (or not read) before any reader, from line i *)
let flags_dead l i =
  let cset = ref false in
  let r = ref None in
  let k = ref i in
  let e = range_end l i 6 in
  while !r = None && !k < e do
    (match bins l !k with
     | None -> r := Some false
     | Some (op, _) ->
       if op = "jsr" then r := Some true
       else if op = "clc" || op = "sec" then cset := true
       else if op = "adc" || op = "sbc" then r := Some !cset
       else if op = "rol" || op = "ror" then r := Some false
       else if List.mem op [ "lda"; "ldy"; "ldx"; "and"; "ora"; "eor"; "cmp"; "cpx"; "cpy"; "pla"; "tax"; "tay"; "txa"; "tya";
                             "iny"; "dey"; "inx"; "dex"; "asl"; "lsr" ] then r := Some (!cset || c_dead l !k)
       else if List.mem op [ "sta"; "stx"; "sty"; "pha" ] then ()
       else r := Some false);
    incr k
  done;
  match !r with Some b -> b | None -> false

(* `,x\b` in the operand *)
let has_comma_x a =
  let n = String.length a in
  let r = ref false in
  for i = 0 to n - 2 do
    if a.[i] = ',' && a.[i + 1] = 'x' && (i + 2 >= n || not (is_word a.[i + 2])) then r := true
  done;
  !r

(* caml[A-Z] | caml_(t?leave|enter)\b at the start *)
let call_target_ok a =
  let n = String.length a in
  (n >= 5 && starts_with "caml" a && a.[4] >= 'A' && a.[4] <= 'Z')
  || List.exists (fun w ->
      let p = "caml_" ^ w in
      starts_with p a && (String.length p >= n || not (is_word a.[String.length p])))
    [ "leave"; "tleave"; "enter" ]

let leave_target_ok a =
  List.exists (fun w ->
      let p = "caml_" ^ w in
      starts_with p a && (String.length p >= String.length a || not (is_word a.[String.length p])))
    [ "leave"; "tleave" ]

(* X is not read before being written, in the code that follows line i
   (control flow ignored: the compiler uses X only between an ldx and the
   call that consumes it; the OCaml functions never take X as an argument) *)
let x_dead l i =
  let r = ref None in
  let k = ref i in
  let e = range_end l i 90 in
  while !r = None && !k < e do
    (match bins l !k with
     | None -> if is_func (bget l !k) then r := Some true
     | Some (op, a) ->
       if op = "ldx" || op = "tax" || op = "tsx" then r := Some true
       else if has_comma_x a || List.mem op [ "stx"; "txa"; "inx"; "dex"; "cpx"; "txs" ] then r := Some false
       else if op = "jsr" then r := Some (call_target_ok a)
       else if op = "rts" then r := Some true
       else if op = "jmp" then r := Some (leave_target_ok a));
    incr k
  done;
  match !r with Some b -> b | None -> false

(* no bvc/bvs soon after line i (the removed adc/sbc #0 also cleared V) *)
let v_free l i =
  let r = ref true in
  for k = i to range_end l i 4 - 1 do
    match bins l k with Some (("bvc" | "bvs"), _) -> r := false | _ -> ()
  done;
  !r

let zpreg a = match zpnum a with Some n when n >= 0x2F && n <= 0x40 -> Some n | _ -> None

let re_ind_access = Str.regexp "^(\\(\\$[A-Za-z0-9_]+\\(\\+[0-9]+\\)?\\)\\(,x\\)?)\\(,y\\)?$"
let re_zp_plain = Str.regexp "^\\$[0-9A-Fa-f][0-9A-Fa-f]\\(\\+[0-9]+\\)?\\(,[xy]\\)?$"

(* (reads, writes) of zero page cell z by the instruction *)
let zp_access (op, a) z =
  if re_match re_ind_access a then begin
    match zpnum (Str.matched_group 1 a) with
    | Some b -> (z = b || z = b + 1), false
    | None -> false, false
  end else begin
    let n = if re_match re_zp_plain a then zpnum a else None in
    match n with
    | None -> false, false
    | Some n ->
      if List.mem op [ "sta"; "stx"; "sty" ] then false, n = z
      else n = z, (n = z && List.mem op [ "inc"; "dec"; "asl"; "lsr"; "rol"; "ror" ])
  end

(* the zero page cell z is overwritten before being read, in the straight line
   code that follows line i; any branch, call or return makes it live *)
let zp_dead l i z =
  let r = ref None in
  let k = ref (i + 1) in
  let e = range_end l i 60 in
  while !r = None && !k < e do
    (match bins l !k with
     | None -> if is_func (bget l !k) then r := Some false
     | Some ((op, _) as x) ->
       if List.mem op br || List.mem op [ "jsr"; "jmp"; "rts"; "rti"; "brk" ] then r := Some false
       else begin
         let rd, wr = zp_access x z in
         if rd then r := Some false else if wr then r := Some true
       end);
    incr k
  done;
  match !r with Some b -> b | None -> false

let stat : (string, int) Hashtbl.t = Hashtbl.create 16
let count k = Hashtbl.replace stat k (1 + try Hashtbl.find stat k with Not_found -> 0)

(* the result of a rule: it did not apply / it changed the text (and the
   position advances by n) / it only moves the position *)
type res = NoMatch | Changed of int | Advance of int

let imm_num a =
  (* #\d+ *)
  if starts_with "#" a && all_digits (String.sub a 1 (String.length a - 1)) then
    Some (int_of_string (String.sub a 1 (String.length a - 1)))
  else None

let tab_inst op a = if a = "" then "\t" ^ op else "\t" ^ op ^ " " ^ a

(* one step of the peephole at line i of l *)
let step l i =
  match bins l i with
  | None -> Advance 1
  | Some (op, a) ->
    let len = blen l in
    let n1 = bins l (i + 1) in
    let n1_op = match n1 with Some (o, _) -> o | None -> "" in
    let n1_arg = match n1 with Some (_, x) -> x | None -> "" in
    let rules : (unit -> res) list = [
      (* A: ldy #N followed by iny / dey *)
      (fun () ->
         if enabled 'A' && op = "ldy" then
           match imm_num a with
           | Some v0 ->
             let v = ref v0 and k = ref (i + 1) in
             while !k < len && (match bins l !k with Some (("iny" | "dey") as o, "") -> v := !v + (if o = "iny" then 1 else -1); true | _ -> false) do incr k done;
             if !k > i + 1 && !v >= 0 && !v <= 255 then begin
               splice l i !k [ Printf.sprintf "\tldy #%d" !v ]; count "ldy"; Changed 0
             end else NoMatch
           | None -> NoMatch
         else NoMatch);
      (* B: dead load of A *)
      (fun () ->
         if enabled 'B' && op = "lda" && safe_load a && n1 <> None && List.mem n1_op a_writers then
           (bdel l i; count "deadlda"; Changed 0)
         else NoMatch);
      (* C: sta M ... lda M *)
      (fun () ->
         if enabled 'C' && op = "sta" && is_zp a then begin
           let m = zpnum a in
           let k = ref (i + 1) in
           let stop = ref false in
           while not !stop && !k < len do
             match bins l !k with
             | None -> stop := true
             | Some (yo, ya) ->
               if List.mem yo skip_ok || ((yo = "stx" || yo = "sty") && is_zp ya && zpnum ya <> m) then incr k
               else stop := true
           done;
           match (if !k < len then bins l !k else None) with
           | Some ("lda", ya) when zpnum ya = m ->
             (match bins l (!k + 1) with
              | Some (zo, _) when List.mem zo nz_overwrite -> bdel l !k; count "reload"; Changed 0
              | _ -> NoMatch)
           | _ -> NoMatch
         end else NoMatch);
      (* D: clc / lda X / adc #0 [/ sta B [/ bcs|bcc L / dec|inc H / L]] *)
      (fun () ->
         if enabled 'D' && op = "clc" && n1_op = "lda" then begin
           if bins l (i + 2) = Some ("adc", "#0") then begin
             let x = n1_arg in
             let n3 = bins l (i + 3) in
             let full = ref None in
             (match n3 with
              | Some ("sta", t) when t = x && is_zp x ->
                let b = bins l (i + 4) and h = bins l (i + 5) in
                let lab = if i + 6 < len then strip (bget l (i + 6)) else "" in
                (match b, h with
                 | Some (bo, bt), Some (ho, hx) when (bo = "bcs" || bo = "bcc") && bt = lab && starts_with "." lab
                                                     && ((bo = "bcs" && ho = "dec") || (bo = "bcc" && ho = "inc")) && is_zp hx ->
                   full := Some (bo, hx)
                 | _ -> ())
              | _ -> ());
             let n3_sta = (match n3 with Some ("sta", _) -> true | _ -> false) in
             let j = if !full <> None then i + 7 else if n3_sta then i + 4 else i + 3 in
             if not (v_free l j) then Advance 1
             else begin
               let cread = not (c_dead l j) in
               let clc = if cread then [ "\tclc" ] else [] in
               (match !full with
                | Some (bo, hx) ->
                  splice l i (i + 6) ((if bo = "bcs" then [ "\tdec " ^ hx ] else []) @ clc)
                | None ->
                  if n3_sta then splice l i (i + 4) ([ bget l (i + 1); bget l (i + 3) ] @ clc)
                  else splice l i (i + 3) ([ bget l (i + 1) ] @ clc));
               count "add0"; Changed 0
             end
           end else NoMatch
         end else NoMatch);
      (* L: lda Z / sta Z  (nothing changes) *)
      (fun () ->
         if enabled 'L' && op = "lda" && is_zp a && n1_op = "sta" && n1_arg = a && a_dead l (i + 2) && flags_dead l (i + 2)
         then (splice l i (i + 2) []; count "nop"; Changed 0) else NoMatch);
      (* M: clc / lda Z / adc #1 / sta Z  ->  inc Z  (A, C and V dead) *)
      (fun () ->
         if enabled 'M' && op = "clc" && n1_op = "lda" && is_zp n1_arg then begin
           let n2 = bins l (i + 2) and n3 = bins l (i + 3) in
           if n2 = Some ("adc", "#1") && n3 = Some ("sta", n1_arg) && a_dead l (i + 4) && c_dead l (i + 4) && v_free l (i + 4)
           then (splice l i (i + 4) [ "\tinc " ^ n1_arg ]; count "inc"; Changed 0) else NoMatch
         end else NoMatch);
      (* N: sta Z overwritten before being read *)
      (fun () ->
         if enabled 'N' && op = "sta" then
           match zpreg a with
           | Some z when zp_dead l i z -> bdel l i; count "deadsta"; Changed 0
           | _ -> NoMatch
         else NoMatch);
      (* O: lda X / iny|dey|ldy # / lda Y : the first load is dead *)
      (fun () ->
         if enabled 'O' && op = "lda" && safe_load a && List.mem n1_op [ "iny"; "dey"; "inx"; "dex" ] && i + 2 < len then begin
           match bins l (i + 2) with
           | Some (o2, _) when List.mem o2 a_writers -> bdel l i; count "deadlda"; Changed 0
           | _ -> NoMatch
         end else NoMatch);
      (* E: lda S / sta D / lsr D x k  (k = 5..7) *)
      (fun () ->
         if enabled 'E' && op = "lda" && is_zp a && n1_op = "sta" && is_zp n1_arg then begin
           let d = n1_arg in
           let k = ref 0 in
           while i + 2 + !k < len && bins l (i + 2 + !k) = Some ("lsr", d) do incr k done;
           if !k >= 5 && !k <= 7 && zpnum d <> zpnum a then begin
             match bins l (i + 2 + !k) with
             | Some (nxo, _) when flags_dead l (i + 2 + !k) ->
               let m = 8 - !k in
               let nw = [ "\tlda " ^ a; "\tasl" ]
                        @ (if m = 1 then [ "\tlda #0"; "\trol" ]
                           else List.init m (fun _ -> "\trol") @ [ Printf.sprintf "\tand #%d" ((1 lsl m) - 1) ])
                        @ [ "\tsta " ^ d ]
                        @ (if not (List.mem nxo a_writers) then [ "\tlda " ^ a ] else []) in
               splice l i (i + 2 + !k) nw; count "lsr"; Changed 0
             | _ -> NoMatch
           end else NoMatch
         end else NoMatch);
      (* F: (asl P / rol P+1) x 7 or 8 -> byte moves *)
      (fun () ->
         if enabled 'F' && op = "asl" && is_zp a && n1_op = "rol"
            && (match zpnum n1_arg, zpnum a with Some x, Some y -> x = y + 1 | _ -> false) then begin
           let k = ref 0 in
           while i + 2 * !k + 1 < len && bins l (i + 2 * !k) = Some ("asl", a) && bins l (i + 2 * !k + 1) = Some ("rol", n1_arg) do incr k done;
           if !k >= 7 && a_dead l (i + 2 * !k) && flags_dead l (i + 2 * !k) then begin
             let hi = n1_arg in
             if !k = 7 then
               splice l i (i + 14) [ "\tlsr " ^ hi; "\tlda " ^ a; "\tror"; "\tsta " ^ hi; "\tlda #0"; "\tror"; "\tsta " ^ a ]
             else
               splice l i (i + 16) [ "\tlda " ^ a; "\tsta " ^ hi; "\tlda #0"; "\tsta " ^ a ];
             count "shl16"; Changed 0
           end else NoMatch
         end else NoMatch);
      (* G: (asl P / rol P+1) x k, k >= 4 -> loop on X, when X is free *)
      (fun () ->
         if enabled 'G' && op = "asl" && is_zp a && n1_op = "rol"
            && (match zpnum n1_arg, zpnum a with Some x, Some y -> x = y + 1 | _ -> false) then begin
           let k = ref 0 in
           while i + 2 * !k + 1 < len && bins l (i + 2 * !k) = Some ("asl", a) && bins l (i + 2 * !k + 1) = Some ("rol", n1_arg) do incr k done;
           if !k >= 4 && x_dead l (i + 2 * !k) && flags_dead l (i + 2 * !k) then begin
             let lab = fresh "SL" in
             splice l i (i + 2 * !k) [ Printf.sprintf "\tldx #%d" !k; lab; "\tasl " ^ a; "\trol " ^ n1_arg; "\tdex"; "\tbne " ^ lab ];
             count "shlloop"; Changed 6
           end else NoMatch
         end else NoMatch);
      (* I: (lsr P+1 / ror P) x k, 16 bit logical shift right *)
      (fun () ->
         if enabled 'I' && op = "lsr" && is_zp a && n1_op = "ror" && is_zp n1_arg
            && (match zpnum a, zpnum n1_arg with Some x, Some y -> x = y + 1 | _ -> false) then begin
           let hi = a and lo = n1_arg in
           let k = ref 0 in
           while i + 2 * !k + 1 < len && bins l (i + 2 * !k) = Some ("lsr", hi) && bins l (i + 2 * !k + 1) = Some ("ror", lo) do incr k done;
           let e = i + 2 * !k in
           if !k = 7 && a_dead l e && flags_dead l e then begin
             splice l i e [ "\tlda " ^ lo; "\tasl"; "\tlda " ^ hi; "\trol"; "\tsta " ^ lo; "\tlda #0"; "\trol"; "\tsta " ^ hi ];
             count "shr16"; Changed 0
           end else if !k = 8 && a_dead l e && flags_dead l e then begin
             splice l i e [ "\tlda " ^ hi; "\tsta " ^ lo; "\tlda #0"; "\tsta " ^ hi ];
             count "shr16"; Changed 0
           end else if !k >= 4 && !k <= 6 && x_dead l e && flags_dead l e then begin
             let lab = fresh "SR" in
             splice l i e [ Printf.sprintf "\tldx #%d" !k; lab; "\tlsr " ^ hi; "\tror " ^ lo; "\tdex"; "\tbne " ^ lab ];
             count "shr16loop"; Changed 6
           end else NoMatch
         end else NoMatch);
      (* K: bound check against a zero minuend: 0 < B  <=>  B != 0 *)
      (fun () ->
         if enabled 'K' && op = "sec" && i + 8 < len && i >= 3 then begin
           let q = Array.init 5 (fun j -> bins l (i + j + 1)) in
           let z = [| bins l (i - 3); bins l (i - 2); bins l (i - 1) |] in
           match z.(0), z.(1), z.(2), q.(0), q.(1), q.(2), q.(3), q.(4) with
           | Some ("lda", "#0"), Some ("sta", z1), Some ("sta", z2), Some ("lda", q0), Some ("sbc", q1), Some ("lda", q2),
             Some ("sbc", q3), Some ("bcc", q4)
             when (match zpnum z1, zpnum z2 with Some x, Some y -> y = x + 1 | _ -> false)
               && q0 = z1 && is_zp q1 && q2 = z2
               && (match zpnum q3, zpnum q1 with Some x, Some y -> x = y + 1 | _ -> false)
               && (match bins l (i + 6) with Some ("jmp", _) -> true | _ -> false)
               && strip (bget l (i + 7)) = q4 && a_dead l (i + 8) && c_dead l (i + 8) ->
             splice l i (i + 6) [ "\tlda " ^ q1; "\tora " ^ q3; "\tbne " ^ q4 ];
             count "boundzero"; Changed 0
           | _ -> NoMatch
         end else NoMatch);
      (* H: sec / lda X / sbc #0 [/ sta B [/ bcs|bcc L / dec|inc H / L]] *)
      (fun () ->
         if enabled 'H' && op = "sec" && n1_op = "lda" && not (starts_with "#" n1_arg) then begin
           if bins l (i + 2) = Some ("sbc", "#0") then begin
             let x = n1_arg in
             let n3 = bins l (i + 3) in
             let full = ref None in
             (match n3 with
              | Some ("sta", t) when t = x && is_zp x ->
                let b = bins l (i + 4) and h = bins l (i + 5) in
                let lab = if i + 6 < len then strip (bget l (i + 6)) else "" in
                (match b, h with
                 | Some (bo, bt), Some (ho, hx) when (bo = "bcs" || bo = "bcc") && bt = lab && starts_with "." lab
                                                     && ((bo = "bcs" && ho = "dec") || (bo = "bcc" && ho = "inc")) && is_zp hx ->
                   full := Some (bo, hx)
                 | _ -> ())
              | _ -> ());
             let n3_sta = (match n3 with Some ("sta", _) -> true | _ -> false) in
             let j = if !full <> None then i + 7 else if n3_sta then i + 4 else i + 3 in
             if not (v_free l j) then Advance 1
             else begin
               let cl = not (c_dead l j) in
               match !full with
               | Some (bo, hx) ->
                 splice l i (i + 6) ((if bo = "bcc" then [ "\tinc " ^ hx ] else []) @ (if cl then [ "\tsec" ] else []));
                 count "sbc0"; Changed 0
               | None ->
                 let keep = if cl then [ "\tsec" ] else [] in
                 if n3_sta then splice l i (i + 4) (keep @ [ bget l (i + 1); bget l (i + 3) ])
                 else begin
                   (* A is read afterwards unless the next instruction overwrites it *)
                   let nx = bins l (i + 3) in
                   splice l i (i + 3)
                     (keep @ (match nx with Some (o, _) when List.mem o a_writers -> [] | _ -> [ bget l (i + 1) ]))
                 end;
                 count "sbc0"; Changed 0
             end
           end else NoMatch
         end else NoMatch);
    ] in
    let rec go = function
      | [] -> Advance 1
      | r :: rest -> (match r () with NoMatch -> go rest | x -> x) in
    go rules

(* the whole text of a unit *)
let peep_func (l : buf) =
  let changed = ref true in
  while !changed do
    changed := false;
    let i = ref 0 in
    while !i < blen l do
      match step l !i with
      | Advance k -> i := !i + k
      | Changed k -> changed := true; i := !i + k
      | NoMatch -> incr i
    done
  done

let peephole ?(verbose = false) texts =
  Hashtbl.reset stat;
  let out = List.map (fun t ->
      let l = buf_of_list (split_lines t) in
      peep_func l;
      join_lines (Array.to_list l.a)) texts in
  if verbose then begin
    prerr_string "peephole: {";
    Hashtbl.iter (fun k v -> Printf.eprintf "'%s': %d, " k v) stat;
    prerr_string "}\n"
  end;
  out
