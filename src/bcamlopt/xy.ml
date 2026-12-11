(* xy: promotion of short-lived zero page cells to the X and Y registers.

   A byte cell Z of the register file that is written by `sta Z`, read only by
   `lda Z` and dead afterwards, can live in X (or Y) instead:
       sta Z -> tax        lda Z -> txa
   (1 byte and 1 cycle less for each of them).  The conditions, checked on the
   control flow graph of the function (liveness of every cell, of X and of Y):
   - Z is a register cell (not a runtime cell like ACCU, which the routines
     called by `jsr` read), only `lda Z` reads the value, Z is dead afterwards;
   - X (Y) is dead after the `sta` and nothing touches it up to the last read
     (a `jsr` touches everything);
   - the flags N/Z, which `tax` sets and `sta` does not, are not needed.
   Intervals using the same register must not overlap (greedy by end). *)
open Util

let zp = [| 0x2F; 0x31; 0x33; 0x35; 0x37; 0x39; 0x3B; 0x3D; 0x3F; 0x41; 0x43;
            0x45; 0x03; 0x05; 0x08; 0x0A; 0x0E; 0x10; 0x13; 0x15; 0x17; 0x19;
            0x1B; 0x1D; 0x1F |]

let regcells =
  Array.fold_left (fun s z -> IS.add z (IS.add (z + 1) s)) IS.empty zp

(* the pseudo cells of the registers X and Y *)
let cx = 1000
let cy = 1001
let xy_set = IS.of_list [ cx; cy ]

let names = [ "ACCU", 0xFB; "SP", 0xFD; "ENV", 0x2B; "TRAPSP", 0x2D;
              "HEAP", 0x49; "BLK", 0x4B; "TMP", 0x4D ]

let args = IS.of_list (List.init 8 (fun i -> 0x2F + i))

let read_ops = SS.of_list [ "adc"; "sbc"; "and"; "ora"; "eor"; "cmp"; "cpx"; "cpy"; "bit"; "lda"; "ldx"; "ldy" ]
let rmw = SS.of_list [ "inc"; "dec"; "asl"; "lsr"; "rol"; "ror" ]
let write_ops = SS.of_list [ "sta"; "stx"; "sty" ]
let nzw = SS.of_list [ "lda"; "ldx"; "ldy"; "and"; "ora"; "eor"; "adc"; "sbc"; "cmp"; "cpx"; "cpy"; "inc";
                       "dec"; "asl"; "lsr"; "rol"; "ror"; "tax"; "tay"; "txa"; "tya"; "inx"; "iny"; "dex";
                       "dey"; "bit"; "pla" ]
let nzr = SS.of_list [ "beq"; "bne"; "bmi"; "bpl"; "php" ]
let br = SS.of_list [ "beq"; "bne"; "bcc"; "bcs"; "bpl"; "bmi"; "bvc"; "bvs" ]
let known =
  List.fold_left (fun s x -> SS.union s x) SS.empty
    [ read_ops; rmw; write_ops; br;
      SS.of_list [ "tax"; "tay"; "txa"; "tya"; "inx"; "iny"; "dex"; "dey"; "clc"; "sec"; "jsr";
                   "jmp"; "rts"; "pha"; "pla"; "php"; "plp"; "cld"; "sei"; "cli"; "nop" ] ]

let outlined = Str.regexp "^caml_\\(ol\\|tm\\)[0-9]+$"

let re_cell_hex = Str.regexp "^\\$\\([0-9A-Fa-f][0-9A-Fa-f]?\\)\\([ \t]*\\+[ \t]*\\([0-9]+\\)\\)?$"
let re_cell_name = Str.regexp "^\\([A-Z]+\\)\\([ \t]*\\+[ \t]*\\([0-9]+\\)\\)?$"

let cell a =
  let a = strip a in
  if re_match re_cell_hex a then
    Some (int_of_string ("0x" ^ Str.matched_group 1 a)
          + (match grp a 3 with Some n -> int_of_string n | None -> 0))
  else if re_match re_cell_name a then begin
    let nm = Str.matched_group 1 a in
    match List.assoc_opt nm names with
    | Some v -> Some (v + (match grp a 3 with Some n -> int_of_string n | None -> 0))
    | None -> None
  end else None

let re_indy = Str.regexp "^(\\(.*\\))[ \t]*,[ \t]*y$"
let re_x = Str.regexp ",[ \t]*x$"
let re_y = Str.regexp ",[ \t]*y$"
let re_xy = Str.regexp ",[ \t]*[xy]$"

(* (reads, writes) over cells and the pseudo cells X, Y *)
let rw op arg =
  if (op = "jsr" || op = "jmp") && re_match outlined arg then
    (IS.union regcells xy_set, IS.empty)
  else if op = "jsr" then
    (IS.union args xy_set, IS.of_list [ 0x2F; 0x30; cx; cy ])
  else begin
    let r = ref IS.empty and w = ref IS.empty in
    (match op with
     | "tax" -> w := IS.add cx !w
     | "tay" -> w := IS.add cy !w
     | "txa" -> r := IS.add cx !r
     | "tya" -> r := IS.add cy !r
     | "inx" | "dex" -> r := IS.add cx !r; w := IS.add cx !w
     | "iny" | "dey" -> r := IS.add cy !r; w := IS.add cy !w
     | "ldx" -> w := IS.add cx !w
     | "ldy" -> w := IS.add cy !w
     | "stx" -> r := IS.add cx !r
     | "sty" -> r := IS.add cy !r
     | "cpx" -> r := IS.add cx !r
     | "cpy" -> r := IS.add cy !r
     | _ -> ());
    if re_match re_indy arg then begin
      r := IS.add cy !r;
      (match cell (Str.matched_group 1 arg) with
       | Some c -> r := IS.add c (IS.add (c + 1) !r)
       | None -> ());
      (!r, !w)
    end else begin
      if re_search re_x arg then r := IS.add cx !r;
      if re_search re_y arg then r := IS.add cy !r;
      if starts_with "#" arg || arg = "" then (!r, !w)
      else
        match cell (Str.global_replace re_xy "" arg) with
        | None -> (!r, !w)
        | Some c ->
          if SS.mem op read_ops then r := IS.add c !r
          else if SS.mem op rmw then (r := IS.add c !r; w := IS.add c !w)
          else if SS.mem op write_ops then w := IS.add c !w;
          (!r, !w)
    end
  end

(* [(start, end)] of the functions (global label .. next global label) *)
let split_functions (lines : string array) =
  let is_label l =
    starts_with "caml" l &&
    (let n = String.length l in
     let i = ref 4 in
     while !i < n && is_word l.[!i] do incr i done;
     while !i < n && is_space l.[!i] do incr i done;
     !i = n || l.[!i] = ';')
  in
  let res = ref [] and cur = ref None in
  Array.iteri (fun i l ->
      if is_label l then begin
        (match !cur with Some c -> res := (c, i) :: !res | None -> ());
        cur := Some i
      end) lines;
  (match !cur with Some c -> res := (c, Array.length lines) :: !res | None -> ());
  List.rev !res

type item = L of string * int | I of string * string * int

let re_case = Str.regexp "<(\\(\\.[A-Za-z0-9_]+\\)-1)"
let re_gcm = Str.regexp "^!byte[ \t]+\\([0-9]+\\),\\([0-9]+\\),\\([0-9]+\\),\\([0-9]+\\),\\([0-9]+\\)$"

(* candidates of the function lines[a:b]:
   (block, i, last, [read lines], sta line, savings, X-free, Y-free) *)
let analyze (lines : string array) a b =
  let items = ref [] in           (* reversed *)
  let gcm = Hashtbl.create 8 in   (* line of a `jsr caml_gcm` -> mask of the Val cells it reads *)
  let cases = Hashtbl.create 8 in
  let exception Unknown in
  try
    for n = a + 1 to b - 1 do
      let l = rstrip (nocomment lines.(n)) in
      if l <> "" then begin
        if not (starts_with "\t" l) then items := L (strip l, n) :: !items
        else begin
          let t = strip l in
          if starts_with "!" t then begin
            let pos = ref 0 in
            (try
               while true do
                 let p = Str.search_forward re_case t !pos in
                 Hashtbl.replace cases (Str.matched_group 1 t) ();
                 pos := p + 1
               done
             with Not_found -> ());
            if not (starts_with "!byte" t) then raise Unknown;
            if re_match re_gcm t then
              (match !items with
               | I ("jsr", "caml_gcm", ln) :: _ ->
                 let g k = int_of_string (Str.matched_group k t) in
                 let mask = ref 0 in
                 for k = 0 to 3 do mask := !mask + (g (k + 2) lsl (8 * k)) done;
                 Hashtbl.replace gcm ln !mask
               | _ -> ())
          end else begin
            let op, arg = split_word t in
            if not (SS.mem op known) || starts_with "+" t then raise Unknown;
            items := I (op, arg, n) :: !items
          end
        end
      end
    done;
    let items = List.rev !items in
    (* basic blocks *)
    let blocks = ref [] and cur = ref [] in
    List.iter (fun it ->
        match it with
        | L _ ->
          if !cur <> [] then blocks := List.rev !cur :: !blocks;
          cur := [ it ]
        | I (op, _, _) ->
          cur := it :: !cur;
          if SS.mem op br || op = "jmp" || op = "rts" then begin
            blocks := List.rev !cur :: !blocks; cur := []
          end) items;
    if !cur <> [] then blocks := List.rev !cur :: !blocks;
    let blocks = Array.of_list (List.rev !blocks) in
    let nb = Array.length blocks in
    let label_of = Hashtbl.create 16 in
    Array.iteri (fun bi bl ->
        List.iter (function
            | L (nm, _) ->
              let nm = if ends_with ":" nm then String.sub nm 0 (String.length nm - 1) else nm in
              (* rstrip(':') strips every trailing colon *)
              let nm = let n = ref (String.length nm) in
                while !n > 0 && nm.[!n - 1] = ':' do decr n done; String.sub nm 0 !n in
              Hashtbl.replace label_of nm bi
            | _ -> ()) bl) blocks;
    let case_blocks =
      Hashtbl.fold (fun c () acc -> match Hashtbl.find_opt label_of c with
          | Some bi -> bi :: acc | None -> acc) cases [] in
    let last_of bl = List.nth bl (List.length bl - 1) in
    let succ = Array.mapi (fun bi bl ->
        let s = ref [] and ft = ref true in
        (match last_of bl with
         | I (op, arg, _) ->
           if SS.mem op br then
             (match Hashtbl.find_opt label_of arg with Some x -> s := !s @ [ x ] | None -> ())
           else if op = "jmp" then begin
             ft := false;
             match Hashtbl.find_opt label_of arg with Some x -> s := !s @ [ x ] | None -> ()
           end else if op = "rts" then begin
             ft := false;
             s := !s @ case_blocks     (* switch: jump through the tables *)
           end
         | L _ -> ());
        if !ft && bi + 1 < nb then s := !s @ [ bi + 1 ];
        !s) blocks in
    let routine =
      let l0 = strip (nocomment lines.(a)) in
      re_match outlined l0 && starts_with "caml_ol" (strip lines.(a)) in
    let all_regs = IS.union regcells xy_set in
    let exit_reads bi =
      let bl = blocks.(bi) in
      let res =
        match last_of bl with
        | I (op, arg, _) ->
          if op = "rts" then Some (if routine then all_regs else args)
          else if op = "jmp" && not (Hashtbl.mem label_of arg) then
            Some (if re_match outlined arg then all_regs else args)
          else if SS.mem op br || op = "jmp" then None
          else if bi + 1 >= nb then Some all_regs else None
        | L _ -> if bi + 1 >= nb then Some all_regs else None
      in
      res
    in
    let rwi it =
      match it with
      | I (op, arg, n) ->
        let r, w = rw op arg in
        (match Hashtbl.find_opt gcm n with
         | Some mask ->
           let r = ref r in
           for z = 0 to 24 do
             if (mask lsr z) land 1 = 1 then begin
               let c = zp.(z) in r := IS.add c (IS.add (c + 1) !r)
             end
           done;
           (!r, w)
         | None -> (r, w))
      | L _ -> assert false
    in
    let insns = Array.map (fun bl ->
        Array.of_list (List.filter (function I _ -> true | L _ -> false) bl)) blocks in
    let info = Array.map (fun ins -> Array.map rwi ins) insns in
    let use = Array.make nb IS.empty and kill = Array.make nb IS.empty in
    for bi = 0 to nb - 1 do
      let u = ref IS.empty and k = ref IS.empty in
      Array.iter (fun (r, w) -> u := IS.union !u (IS.diff r !k); k := IS.union !k w) info.(bi);
      use.(bi) <- !u; kill.(bi) <- !k
    done;
    let livein = Array.make nb IS.empty and liveout = Array.make nb IS.empty in
    let ch = ref true in
    while !ch do
      ch := false;
      for bi = nb - 1 downto 0 do
        let o = ref IS.empty in
        List.iter (fun s -> o := IS.union !o livein.(s)) succ.(bi);
        (match exit_reads bi with
         | Some er when not (IS.is_empty er) -> o := IS.union !o er
         | _ -> ());
        let ni = IS.union use.(bi) (IS.diff !o kill.(bi)) in
        if not (IS.equal !o liveout.(bi)) || not (IS.equal ni livein.(bi)) then begin
          liveout.(bi) <- !o; livein.(bi) <- ni; ch := true
        end
      done
    done;
    let res = ref [] in
    for bi = 0 to nb - 1 do
      let insn = insns.(bi) and inf = info.(bi) in
      let n = Array.length insn in
      let la = Array.make n IS.empty in
      let cl = ref liveout.(bi) in
      for i = n - 1 downto 0 do
        la.(i) <- !cl;
        let r, w = inf.(i) in
        cl := IS.union (IS.diff !cl w) r
      done;
      let opa i = match insn.(i) with I (o, a, _) -> (o, a) | L _ -> assert false in
      let ln i = match insn.(i) with I (_, _, l) -> l | L _ -> assert false in
      for i = 0 to n - 1 do
        let op, arg = opa i in
        if op = "sta" then begin
          match cell arg with
          | None -> ()
          | Some z ->
            if IS.mem z regcells && not (String.contains arg '(') && not (String.contains arg ',') then begin
              let reads = ref [] and ok = ref true in
              (try
                 for j = i + 1 to n - 1 do
                   let r, w = inf.(j) in
                   let o, a2 = opa j in
                   if IS.mem z r then begin
                     if o = "lda" && not (String.contains a2 ',') && cell a2 = Some z
                     then reads := j :: !reads
                     else (ok := false; raise Exit)
                   end;
                   if IS.mem z w then raise Exit
                 done
               with Exit -> ());
              let reads = List.rev !reads in
              if !ok && reads <> [] then begin
                let last = List.nth reads (List.length reads - 1) in
                (* Z dead after the last read *)
                let dead = ref true in
                (try
                   for x = last + 1 to n - 1 do
                     let r, w = inf.(x) in
                     if IS.mem z r then (dead := false; raise Exit);
                     if IS.mem z w then raise Exit
                   done;
                   if IS.mem z liveout.(bi) then dead := false
                 with Exit -> ());
                if !dead then begin
                  let fl = ref true in
                  (try
                     for x = i + 1 to last do
                       let o = fst (opa x) in
                       if SS.mem o nzr then (fl := false; raise Exit);
                       if SS.mem o nzw then raise Exit
                     done
                   with Exit -> ());
                  if !fl then begin
                    let free r =
                      if IS.mem r la.(i) then false
                      else begin
                        let ok = ref true in
                        for x = i + 1 to last do
                          let rr, ww = inf.(x) in
                          if IS.mem r rr || IS.mem r ww then ok := false
                        done;
                        !ok
                      end in
                    res := (bi, i, last, List.map ln reads, ln i, 1 + List.length reads,
                            free cx, free cy) :: !res
                  end
                end
              end
            end
        end
      done
    done;
    Some (List.rev !res)
  with Unknown -> None

let promote ?(verbose = false) (texts : string list) =
  let saved = ref 0 and nint = ref 0 in
  let out = List.map (fun t ->
      let lines = Array.of_list (split_lines t) in
      List.iter (fun (a, b) ->
          match analyze lines a b with
          | None | Some [] -> ()
          | Some c ->
            (* group by block, in order of first appearance *)
            let order = ref [] in
            List.iter (fun ((bi, _, _, _, _, _, _, _) as x) ->
                if not (List.mem_assoc bi !order) then order := !order @ [ (bi, ref []) ];
                let l = List.assoc bi !order in l := !l @ [ x ]) c;
            List.iter (fun (_, l) ->
                let l = List.stable_sort (fun (_, _, a, _, _, _, _, _) (_, _, b, _, _, _, _, _) -> compare a b) !l in
                let busy_x = ref (-1) and busy_y = ref (-1) in
                List.iter (fun (_, i, last, rl, sl, s, fx, fy) ->
                    let try_reg busy f t1 t2 =
                      if f && !busy < i then begin
                        busy := last;
                        lines.(sl) <- "\t" ^ t1;
                        List.iter (fun rr -> lines.(rr) <- "\t" ^ t2) rl;
                        saved := !saved + s; incr nint; true
                      end else false in
                    if not (try_reg busy_x fx "tax" "txa") then
                      ignore (try_reg busy_y fy "tay" "tya")) l) !order) (split_functions lines);
      join_lines (Array.to_list lines)) texts in
  if verbose then Printf.eprintf "xy: %d intervals in X/Y, %d bytes\n" !nint !saved;
  out
