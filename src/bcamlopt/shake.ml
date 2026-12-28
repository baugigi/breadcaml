(* shake: dead-code elimination on the assembler files of ocamlopt (6502).

   The units of the native stdlib are big and a program uses a small part of
   it.  A unit is split into nodes: functions (the code between two global
   labels), and data blocks (header word + label + fields).  Starting from the
   startup file and the `entry` function of every unit, only the reachable
   nodes are kept.

   The module block of a unit (`camlM`) is filled by the entry code, one store
   per top-level closure.  Those stores are not references: a field of the
   module block is live only if some reachable code reads it
   (`lda #<camlM ... ldy #off ... lda (zp),y`) or takes the address of the
   whole block in another way. *)
open Util

let env name = Sys.getenv_opt name <> None

(* ---- regular expressions on the text of the entry code ---- *)

let w = "[A-Za-z0-9_]"
let cam = "caml" ^ w ^ "+"
let zpc = "\\$" ^ w ^ "+"

(* one store of a static closure into the module block, as emitted by the
   6502 back end: load the address in two zero page cells, then `ldy #off` and
   the two stores through the pointer to the module block.
   Groups: 1 symbol, 2 and 3 cells, 4 optional load of the module block (5 its
   symbol, 6 and 7 cells), 8 offset, 9 base cell *)
let re_store = Str.regexp (
    "\tlda #<\\(" ^ cam ^ "\\)\n\tsta \\(" ^ zpc ^ "\\)\n\tlda #>\\1\n\tsta \\(" ^ zpc ^ "\\)\n"
    ^ "\\(\tlda #<\\(" ^ cam ^ "\\)\n\tsta \\(" ^ zpc ^ "\\)\n\tlda #>\\5\n\tsta \\(" ^ zpc ^ "\\)\n\\)?"
    ^ "\tldy #\\([0-9]+\\)\n\tlda \\2\n\tsta (\\(" ^ zpc ^ "\\)),y\n\tiny\n\tlda \\3\n\tsta (\\9),y\n")

(* `let x = prim ()` in the entry code of a module, prim without side effects
   (the program arguments, the name of the program): the call goes away with
   the store when nothing reads the field.
   Groups: 1, 2 cells, 3 prim, 4 module, 5 pointer cell, 6 cell, 7 offset *)
let re_primstore = Str.regexp (
    "\tlda #1\n\tsta \\(" ^ zpc ^ "\\)\n\tlda #0\n\tsta \\(" ^ zpc ^ "\\)\n\tlda \\1\n\tsta ACCU\n"
    ^ "\tlda \\2\n\tsta ACCU\\+1\n\tldy #0\n\tjsr \\(caml_nonstd_sys_argv\\|caml_nonstd_get_exec_name\\)\n"
    ^ "\tlda ACCU\n\tsta \\1\n\tlda ACCU\\+1\n\tsta \\2\n"
    ^ "\tlda #<\\(" ^ cam ^ "\\)\n\tsta \\(" ^ zpc ^ "\\)\n\tlda #>\\4\n\tsta \\(" ^ zpc ^ "\\)\n"
    ^ "\tldy #\\([0-9]+\\)\n\tlda \\1\n\tsta (\\5),y\n\tiny\n\tlda \\2\n\tsta (\\5),y\n")

(* the further stores of a group of mutually recursive closures (one static
   block, the other closures are infix pointers derived from the address held
   in the two cells A, B).  Groups: 1 A, 2 delta, 3 cell, 4 B, 5 cell,
   6 offset, 7 base *)
let re_group_mid = Str.regexp (
    "\tclc\n\tlda \\(" ^ zpc ^ "\\)\n\tadc #\\([0-9]+\\)\n\tsta \\(" ^ zpc ^ "\\)\n\tlda \\(" ^ zpc
    ^ "\\)\n\tadc #0\n\tsta \\(" ^ zpc ^ "\\)\n"
    ^ "\tldy #\\([0-9]+\\)\n\tlda \\3\n\tsta (\\(" ^ zpc ^ "\\)),y\n\tiny\n\tlda \\5\n\tsta (\\7),y\n")
(* groups: 1 A, 2 delta, 3 label, 4 B, 5 base *)
let re_group_last = Str.regexp (
    "\tclc\n\tlda \\(" ^ zpc ^ "\\)\n\tadc #\\([0-9]+\\)\n\tsta \\1\n\tbcc \\(\\." ^ w ^ "+\\)\n\tinc \\("
    ^ zpc ^ "\\)\n\\3\n"
    ^ "\tiny\n\tlda \\1\n\tsta (\\(" ^ zpc ^ "\\)),y\n\tiny\n\tlda \\4\n\tsta (\\5),y\n")
let re_load = Str.regexp
    ("\tlda #<\\(" ^ cam ^ "\\)\n\tsta \\(" ^ zpc ^ "\\)\n\tlda #>\\1\n\tsta \\(" ^ zpc ^ "\\)\n")
let re_read = Str.regexp
    ("\tlda #<\\(" ^ cam ^ "\\)\n\tsta \\(" ^ zpc ^ "\\)\n\tlda #>\\1\n\tsta \\(" ^ zpc ^ "\\)\n"
     ^ "\tldy #\\([0-9]+\\)\n\tlda (\\2),y\n")

(* a match: its extent and its groups *)
type mt = { ms : int; me : int; g : string option array }

let capture re txt ngroups =
  { ms = Str.match_beginning (); me = Str.match_end ();
    g = Array.init (ngroups + 1) (fun i -> if i = 0 then Some (Str.matched_string txt) else grp txt i) }

let gs m i = match m.g.(i) with Some s -> s | None -> ""

(* all the matches (non overlapping, from left to right) *)
let find_all re ngroups txt =
  let res = ref [] and pos = ref 0 in
  (try
     while !pos <= String.length txt do
       let p = Str.search_forward re txt !pos in
       let m = capture re txt ngroups in
       res := m :: !res;
       pos := if m.me > p then m.me else p + 1
     done
   with Not_found -> ());
  List.rev !res

(* a match anchored at [pos] *)
let match_at re ngroups txt pos =
  if Str.string_match re txt pos then Some (capture re txt ngroups) else None

(* ---- units and their nodes ---- *)

(* also the alias "label = caml_atom0" that the back end emits for the empty
   array literal [||] (the one atom of the runtime): a data node without body *)
let re_label = Str.regexp ("^\\(caml" ^ w ^ "*\\)\\([ \t]*=[ \t]*caml_atom0\\)?[ \t\r\n]*$")
let label_of_line l = if re_match re_label l then Some (Str.matched_group 1 l) else None

(* kind: 'f' function, 'd' data, 'x' other text *)
type node = { kind : char; sym : string; lines : string array }

type unit_ = { name : string; ulines : string array; prefix : string option; nodes : node array }

let sub a i j = if j <= i then [||] else Array.sub a i (j - i)

let index_of a x =
  let r = ref (-1) in
  (try Array.iteri (fun i l -> if l = x then (r := i; raise Exit)) a with Exit -> ());
  !r

let re_code_begin = Str.regexp ("^\\(caml" ^ w ^ "+\\)__code_begin[ \t\r\n]*$")

let make_unit name text =
  let l = Array.of_list (split_lines text) in
  let prefix = ref None in
  (try Array.iter (fun x ->
       if re_match re_code_begin x then (prefix := Some (Str.matched_group 1 x); raise Exit)) l
   with Exit -> ());
  match !prefix with
  | None -> { name; ulines = l; prefix = None; nodes = [| { kind = 'x'; sym = ""; lines = l } |] }
  | Some p ->
    let find s = let i = index_of l s in if i < 0 then raise Not_found else i in
    let cb = find (p ^ "__code_begin") and ce = find (p ^ "__code_end")
    and db = find (p ^ "__data_begin") and de = find (p ^ "__data_end") in
    let nodes = ref [] in
    let add n = nodes := n :: !nodes in
    add { kind = 'x'; sym = ""; lines = sub l 0 (cb + 1) };
    (* functions *)
    let cur = ref None in           (* (sym, lines reversed) of the current function *)
    let flush () = (match !cur with Some (s, ls) -> add { kind = 'f'; sym = s; lines = Array.of_list (List.rev ls) } | None -> ()); cur := None in
    for i = cb + 1 to ce - 1 do
      let x = l.(i) in
      match label_of_line x with
      | Some s when not (starts_with "." x) ->
        flush (); cur := Some (s, [ x ])
      | _ ->
        (match !cur with
         | None ->
           (* text before the first function: appended to the previous 'x' node *)
           (match !nodes with
            | n :: rest -> nodes := { n with lines = Array.append n.lines [| x |] } :: rest
            | [] -> ())
         | Some (s, ls) -> cur := Some (s, x :: ls))
    done;
    flush ();
    add { kind = 'x'; sym = ""; lines = sub l ce (db + 1) };
    (* data: header = last line before a label *)
    let seg = sub l (db + 1) de in
    let idx = ref [] in
    Array.iteri (fun i x -> if label_of_line x <> None then idx := i :: !idx) seg;
    let idx = Array.of_list (List.rev !idx) in
    if Array.length idx > 0 then begin
      (* start of the node of the label at seg[i]: its header word, and the
         marker line (;;D / ;;T) that the back end puts before each item *)
      let start i =
        if i >= 1 && starts_with ";;" seg.(i - 1) then i - 1
        else if i >= 2 && starts_with ";;D" seg.(i - 2) then i - 2
        else max (i - 1) 0 in
      let starts = Array.map start idx in
      add { kind = 'x'; sym = ""; lines = sub seg 0 starts.(0) };
      Array.iteri (fun k i ->
          let e = if k + 1 < Array.length idx then starts.(k + 1) else Array.length seg in
          let s = match label_of_line seg.(i) with Some s -> s | None -> "" in
          add { kind = 'd'; sym = s; lines = sub seg starts.(k) e }) idx
    end else add { kind = 'x'; sym = ""; lines = seg };
    add { kind = 'x'; sym = ""; lines = sub l de (Array.length l) };
    { name; ulines = l; prefix = Some p; nodes = Array.of_list (List.rev !nodes) }

(* ---- identical functions ---- *)

(* a local label ('.L12') at position i: not preceded by a word char or one
   of $ # < > *)
let local_at s i =
  let n = String.length s in
  s.[i] = '.' && i + 1 < n && is_alpha s.[i + 1]
  && (i = 0 || not (is_word s.[i - 1] || s.[i - 1] = '$' || s.[i - 1] = '#' || s.[i - 1] = '<' || s.[i - 1] = '>'))

(* the text of a function with its own name and its local labels renamed in
   order of appearance: equal keys = identical code *)
let canon_body sym (lines : string array) =
  let names = Hashtbl.create 16 in
  let nnames = ref 0 in
  let out = ref [] in
  let m = String.length sym in
  Array.iteri (fun idx l ->
      if idx >= 1 then begin
        let l = rstrip (nocomment l) in
        if l <> "" then begin
          let n = String.length l in
          let buf = Buffer.create n in
          (* own name as a whole word *)
          let i = ref 0 in
          let l1 =
            (while !i < n do
               if m > 0 && !i + m <= n && String.sub l !i m = sym
                  && (!i = 0 || not (is_word l.[!i - 1]))
                  && (!i + m = n || not (is_word l.[!i + m])) then begin
                 Buffer.add_string buf "@SELF"; i := !i + m
               end else (Buffer.add_char buf l.[!i]; incr i)
             done;
             Buffer.contents buf) in
          (* local labels *)
          let n = String.length l1 in
          let buf = Buffer.create n in
          let i = ref 0 in
          while !i < n do
            if local_at l1 !i then begin
              let j = ref (!i + 1) in
              while !j < n && is_word l1.[!j] do incr j done;
              let nm = String.sub l1 !i (!j - !i) in
              let r =
                match Hashtbl.find_opt names nm with
                | Some r -> r
                | None -> let r = Printf.sprintf ".#%d" !nnames in
                  Hashtbl.add names nm r; incr nnames; r in
              Buffer.add_string buf r; i := !j
            end else (Buffer.add_char buf l1.[!i]; incr i)
          done;
          out := Buffer.contents buf :: !out
        end
      end) lines;
  String.concat "\n" (List.rev !out)

(* ---- zero page cells ---- *)

let names_zp = [ "ACCU", 0xFB; "ACC2", 0xBE; "SP", 0xFD; "TMP", 0x4D; "HEAP", 0x2B; "BLK", 0x2D ]

let re_cz = Str.regexp "^\\$\\([0-9A-Fa-f][0-9A-Fa-f]\\)\\(\\+\\([0-9]+\\)\\)?$"
let re_cn = Str.regexp "^\\([A-Z0-9]+\\)\\(\\+\\([0-9]+\\)\\)?$"

let zcell a =
  if re_match re_cz a then
    Some (int_of_string ("0x" ^ Str.matched_group 1 a) + (match grp a 3 with Some n -> int_of_string n | None -> 0))
  else if re_match re_cn a then
    (match List.assoc_opt (Str.matched_group 1 a) names_zp with
     | Some v -> Some (v + (match grp a 3 with Some n -> int_of_string n | None -> 0))
     | None -> None)
  else None

(* Python's t.partition(' '): text before the first space, rest *)
let partition_sp t =
  match String.index_opt t ' ' with
  | None -> (t, "")
  | Some i -> (String.sub t 0 i, String.sub t (i + 1) (String.length t - i - 1))

(* ---- the base register of a store holds the module block ---- *)

let re_lab_pas = Str.regexp "^\\.[PAS][0-9]+[ \t\r\n]*$"
let re_jmp_a = Str.regexp "^jmp \\.A[0-9]+$"

(* the base register of the store holds the address of the module block: its
   last assignment is a load of that address, with no label or call between
   it and the store *)
let holds_module txt (m : mt) prefix =
  let base = gs m 9 in
  if m.g.(4) <> None && gs m 5 = prefix && m.g.(7) <> None && gs m 7 <> "" && gs m 6 = base then true
  else begin
    let head = String.sub txt 0 m.ms in
    let pat = "\tsta " ^ base ^ "\n" in
    (* rfind *)
    let rec rfind from =
      if from < 0 then -1
      else if from + String.length pat <= String.length head && String.sub head from (String.length pat) = pat then from
      else rfind (from - 1) in
    let i = rfind (String.length head - String.length pat) in
    if i < 0 then false
    else begin
      let pre = String.sub head 0 i in
      (* pre.rstrip('\n') *)
      let k = ref (String.length pre) in
      while !k > 0 && pre.[!k - 1] = '\n' do decr k done;
      let pre = String.sub pre 0 !k in
      if not (ends_with ("\tlda #<" ^ prefix) pre) then false
      else begin
        let between = split_lines (String.sub head i (String.length head - i)) in
        let cb = zcell base in
        let hi = match cb with Some c -> Some (Printf.sprintf "$%02X" (c + 1)) | None -> None in
        let prev = ref "" in
        let ok = ref true in
        (try
           List.iteri (fun idx l ->
               if idx >= 1 then begin
                 let pl = !prev in
                 prev := strip l;
                 if starts_with "." l then begin
                   if not (re_match re_lab_pas l) then (ok := false; raise Exit)
                 end else begin
                   let t = strip (nocomment l) in
                   if starts_with "jmp " t && not (re_match re_jmp_a t) then (ok := false; raise Exit);
                   if starts_with "sta " t || starts_with "stx " t || starts_with "sty " t then begin
                     let o = strip (snd (let a, b = partition_sp t in (a, b))) in
                     if o = base || Some o = hi then begin
                       let want = match hi with Some h -> "sta " ^ h | None -> "sta None" in
                       if not (t = want && pl = "lda #>" ^ prefix) then (ok := false; raise Exit)
                     end
                   end;
                   if starts_with "jsr " t then begin
                     let a = strip (String.sub t 4 (String.length t - 4)) in
                     if a <> "caml_gcm" && not (starts_with "caml_alloc" a) then (ok := false; raise Exit)
                   end
                 end
               end) between
         with Exit -> ());
        !ok
      end
    end
  end

(* ---------------------------------------------------------------------------
   Dead code in the entry code of a module: the statements that only compute
   fields of the module block that nobody reads (aliases of the fields of other
   modules, copies of own fields, constants).  The straight-line code at the
   start of the entry is interpreted symbolically (which module block each
   zero page pointer holds, the value of Y) and a backward liveness analysis
   removes the instructions whose results are not used. *)

type value = U | Lo of string | Hi of string | N of int

(* what an instruction reads or writes *)
type res = RA | RX | RY | RC | RAllMem | RAllCells | RCell of int | RMem of int
module RS = Set.Make (struct type t = res let compare = compare end)

let re_imm_lo = Str.regexp ("^#<\\(" ^ cam ^ "\\)$")
let re_imm_hi = Str.regexp ("^#>\\(" ^ cam ^ "\\)$")
let re_imm_n = Str.regexp "^#\\([0-9]+\\)$"

let imm a =
  if re_match re_imm_lo a then Lo (Str.matched_group 1 a)
  else if re_match re_imm_hi a then Hi (Str.matched_group 1 a)
  else if re_match re_imm_n a then N (int_of_string (Str.matched_group 1 a))
  else U

let re_ind = Str.regexp ("^(\\(" ^ zpc ^ "\\)),y$")
let is_ind a = re_match re_ind a

let re_lab_a = Str.regexp "^\\.A[0-9]+[ \t\r\n]*$"
let re_lab_l = Str.regexp "^\\.L[0-9]+[ \t\r\n]*$"
let re_bcc = Str.regexp ("^\tbcc \\(\\." ^ w ^ "+\\)")
let re_jmp_a2 = Str.regexp "^\tjmp \\.A[0-9]+"
(* the allocation of the time mode (no inline collection stub): `bcs .Gn` right
   after the call; the stub `.Gn: jsr caml_gcm ...` is after the entry code *)
let re_bcs_g = Str.regexp "^\tbcs \\.G[0-9]+[ \t\r\n]*$"
let re_lab_p = Str.regexp "^\\.P[0-9]+$"
let re_incdec = Str.regexp ("^\t\\(inc\\|dec\\) \\(" ^ zpc ^ "\\)[ \t\r\n]*$")

let branch_ops = [ "bne"; "beq"; "bcc"; "bcs"; "bpl"; "bmi"; "bvc"; "bvs" ]

(* lines of the entry function; field_live(off) says if the field of the own
   module block at byte offset off // 2 * 2 is live *)
let dce_entry (lines : string array) prefix (field_live : int -> bool) ?(intfold : (string * int, int) Hashtbl.t option) () =
  let n = Array.length lines in
  (* (line index, op, arg) *)
  let ins = ref [] in
  let i = ref 0 in
  while !i < n && not (starts_with "\t" lines.(!i)) do incr i done;
  let start = !i in
  let end_ = ref n in
  let j = ref start in
  let last_ins () = match !ins with x :: _ -> Some x | [] -> None in
  (try
     while !j < n do
       let l = lines.(!j) in
       if not (starts_with "\t" l) then begin
         if re_match re_lab_a (strip l) then incr j
         else if re_match re_lab_l (strip l)
              && (match last_ins () with Some (_, "call", ("caml_enter" | "caml_sp_sub")) -> true | _ -> false) then incr j
         else (end_ := !j; raise Exit)
       end else begin
         let t = strip (nocomment l) in
         let op, arg = partition_sp t in
         let arg = strip arg in
         let handled = ref false in
         if op = "ldy" && arg = "#1" && !j + 7 < n
            && List.for_all2 (fun k e -> strip (nocomment lines.(!j + k)) = e) [ 1; 2; 3; 4; 5; 7 ]
                 [ "lda (SP),y"; "pha"; "dey"; "lda (SP),y"; "pha"; "jmp caml_sp_add" ]
            && starts_with "lda #" (strip (nocomment lines.(!j + 6))) then (end_ := !j; raise Exit);
         let sp8 = [ "jsr caml_sp_sub"; "pla"; "ldy #0"; "sta (SP),y"; "pla"; "iny"; "sta (SP),y" ] in
         if op = "lda" && starts_with "#" arg && !j + 7 < n
            && List.for_all2 (fun k e -> strip (nocomment lines.(!j + k)) = e) [ 1; 2; 3; 4; 5; 6; 7 ] sp8 then begin
           (* -O time: the prologue of an entry with calls (the frame holding
              the return address, `lda #N / jsr caml_sp_sub / pla ...`) as one
              instruction with an effect: before, the analysis ended right
              there and the entry code of the time mode was never reduced *)
           ins := (!j, "call", "caml_sp_sub") :: !ins; j := !j + 8; handled := true
         end else
         if op = "jsr" then begin
           handled := true;
           let alloc = ref false in
           if (arg = "caml_alloc_n" || arg = "caml_alloc_h") && !j + 3 < n then begin
             if re_match re_bcc lines.(!j + 1) then begin
               let tl = Str.matched_group 1 lines.(!j + 1) in
               if !j + 5 < n && strip lines.(!j + 2) = "jsr caml_gcm" && starts_with "\t!byte" lines.(!j + 3)
                  && re_match re_jmp_a2 lines.(!j + 4) && strip lines.(!j + 5) = tl then begin
                 ins := (!j, "alloc", arg) :: !ins; j := !j + 6; alloc := true
               end else if starts_with "\tjmp .G" lines.(!j + 2) && strip lines.(!j + 3) = tl then begin
                 ins := (!j, "alloc", arg) :: !ins; j := !j + 4; alloc := true
               end
             end
             else if re_match re_bcs_g lines.(!j + 1) then begin
               (* -O time: the peephole turned `bcc ok / jmp .Gn` into `bcs .Gn`
                  and the stub is placed after the code of the entry.  Before
                  this case the analysis stopped at the first allocation, so
                  the rest of the entry was never reduced (dead copies of
                  fields read as live, with their closures). *)
               ins := (!j, "alloc", arg) :: !ins; j := !j + 2; alloc := true
             end
           end;
           if not !alloc then (ins := (!j, "call", arg) :: !ins; incr j)
         end else if (op = "bcc" || op = "bcs") && !j + 2 < n && re_match re_lab_p arg then begin
           let l1 = if starts_with "\t" lines.(!j + 1) then rstrip (nocomment lines.(!j + 1)) else "" in
           if re_match re_incdec l1 then begin
             let cell = Str.matched_group 2 l1 in
             if strip lines.(!j + 2) = arg && zcell cell <> None then begin
               ins := (!j, "condinc", cell) :: !ins; j := !j + 3; handled := true
             end
           end
         end;
         if not !handled then begin
           let ok =
             if List.mem op [ "lda"; "ldx"; "ldy" ] then starts_with "#" arg || zcell arg <> None || is_ind arg
             else if List.mem op [ "sta"; "stx"; "sty" ] then zcell arg <> None || is_ind arg
             else if List.mem op [ "adc"; "sbc" ] then starts_with "#" arg || zcell arg <> None
             else if List.mem op [ "inc"; "dec" ] then zcell arg <> None
             else List.mem op [ "tax"; "tay"; "txa"; "tya"; "iny"; "dey"; "inx"; "dex"; "clc"; "sec" ] in
           if not ok then (end_ := !j; raise Exit);
           ins := (!j, op, arg) :: !ins; incr j
         end
       end
     done;
     end_ := n
   with Exit -> ());
  let end_ = !end_ in
  let ins = ref (List.rev !ins) in
  if end_ < n then begin
    let t = strip (nocomment lines.(end_)) in
    let first = match String.index_opt t ' ' with Some i -> String.sub t 0 i | None -> t in
    if List.mem first branch_ops then begin
      (* a branch reads the flags: leave the last instructions alone *)
      let keep = max 0 (List.length !ins - 6) in
      ins := List.filteri (fun k _ -> k < keep) !ins
    end
  end;
  if !ins = [] then lines
  else begin
    let ins = Array.of_list !ins in
    let cellv : (int, value) Hashtbl.t = Hashtbl.create 16 in
    let reg = Hashtbl.create 4 in
    Hashtbl.replace reg 'A' U; Hashtbl.replace reg 'X' U; Hashtbl.replace reg 'Y' U;
    let getv c = match Hashtbl.find_opt cellv c with Some v -> v | None -> U in
    let info = ref [] in             (* (R, W, effect), reversed *)
    let ninfo = ref 0 in
    let ptr a =
      if not (re_match re_ind a) then failwith "ptr";
      match zcell (Str.matched_group 1 a) with Some c -> c | None -> failwith "ptr: no cell" in
    (* (module, byte offset) for an indirect operand *)
    let loc a =
      let c = ptr a in
      let lo = getv c and hi = getv (c + 1) in
      match lo, hi, Hashtbl.find reg 'Y' with
      | Lo a, Hi b, N y when a = b -> Some (a, y)
      | _ -> None in
    let mwrites : (int, (int * value) list) Hashtbl.t = Hashtbl.create 8 in
    let regname = function "lda" | "sta" -> 'A' | "ldx" | "stx" -> 'X' | _ -> 'Y' in
    let rcode = function 'A' -> RA | 'X' -> RX | _ -> RY in
    Array.iter (fun (_, op, arg) ->
        let r = ref RS.empty and wr = ref RS.empty and eff = ref false in
        (match op with
         | "lda" | "ldx" | "ldy" ->
           let d = regname op in
           wr := RS.add (rcode d) !wr;
           if starts_with "#" arg then Hashtbl.replace reg d (imm arg)
           else if ends_with ",y" arg then begin
             let c = ptr arg in
             r := RS.union !r (RS.of_list [ RCell c; RCell (c + 1); RY ]);
             (match loc arg with
              | None -> r := RS.add RAllMem !r
              | Some (m, off) -> if m = prefix then r := RS.add (RMem off) !r);
             Hashtbl.replace reg d U
           end else begin
             let c = match zcell arg with Some c -> c | None -> -1 in
             r := RS.add (RCell c) !r;
             Hashtbl.replace reg d (getv c)
           end
         | "sta" | "stx" | "sty" ->
           let s = regname op in
           r := RS.add (rcode s) !r;
           if ends_with ",y" arg then begin
             let c = ptr arg in
             r := RS.union !r (RS.of_list [ RCell c; RCell (c + 1); RY ]);
             match loc arg with
             | Some (m, off) when m = prefix ->
               wr := RS.add (RMem off) !wr;
               let prev = try Hashtbl.find mwrites off with Not_found -> [] in
               Hashtbl.replace mwrites off (prev @ [ (!ninfo, Hashtbl.find reg s) ])
             | _ -> eff := true
           end else begin
             let c = match zcell arg with Some c -> c | None -> -1 in
             wr := RS.add (RCell c) !wr;
             Hashtbl.replace cellv c (Hashtbl.find reg s)
           end
         | "tax" | "tay" | "txa" | "tya" ->
           let a, b = (match op with "tax" -> ('A', 'X') | "tay" -> ('A', 'Y') | "txa" -> ('X', 'A') | _ -> ('Y', 'A')) in
           r := RS.add (rcode a) !r; wr := RS.add (rcode b) !wr;
           Hashtbl.replace reg b (Hashtbl.find reg a)
         | "iny" | "dey" | "inx" | "dex" ->
           let d = if op.[2] = 'y' then 'Y' else 'X' in
           r := RS.add (rcode d) !r; wr := RS.add (rcode d) !wr;
           (match Hashtbl.find reg d with
            | N v -> Hashtbl.replace reg d (N ((v + (if op.[0] = 'i' then 1 else -1)) land 255))
            | _ -> Hashtbl.replace reg d U)
         | "clc" | "sec" -> wr := RS.add RC !wr
         | "adc" | "sbc" ->
           r := RS.union !r (RS.of_list [ RA; RC ]); wr := RS.union !wr (RS.of_list [ RA; RC ]);
           if not (starts_with "#" arg) then
             r := RS.add (RCell (match zcell arg with Some c -> c | None -> -1)) !r;
           Hashtbl.replace reg 'A' U
         | "inc" | "dec" ->
           let c = match zcell arg with Some c -> c | None -> -1 in
           r := RS.add (RCell c) !r; wr := RS.add (RCell c) !wr; Hashtbl.replace cellv c U
         | "condinc" ->
           let c = match zcell arg with Some c -> c | None -> -1 in
           r := RS.union !r (RS.of_list [ RC; RCell c ]); wr := RS.add (RCell c) !wr; Hashtbl.replace cellv c U
         | "alloc" ->
           (* the block is allocated (effect): BLK, A and C are written; the
              header is written through BLK by caml_alloc_h *)
           r := RS.add RX !r;
           if arg = "caml_alloc_h" then r := RS.add RA !r;
           wr := RS.union !wr (RS.of_list [ RA; RC; RCell 0x2D; RCell 0x2E ]);
           eff := true;
           Hashtbl.replace reg 'A' U; Hashtbl.remove cellv 0x2D; Hashtbl.remove cellv 0x2E
         | "call" ->
           (* unknown routine: reads and writes anything *)
           r := RS.union !r (RS.of_list [ RA; RX; RY; RC; RAllCells ]);
           wr := RS.union !wr (RS.of_list [ RA; RX; RY; RC ]);
           eff := true;
           Hashtbl.replace reg 'A' U; Hashtbl.replace reg 'X' U; Hashtbl.replace reg 'Y' U;
           Hashtbl.clear cellv
         | _ -> ());
        info := (!r, !wr, !eff) :: !info; incr ninfo) ins;
    let info = Array.of_list (List.rev !info) in
    (* static integers: a word of the own module block written once with a
       constant, never read before in the straight code, becomes the initial
       value of the field in the data and the stores go away *)
    let forced_dead = Hashtbl.create 8 in
    (match intfold with
     | Some tbl when not (Array.exists (fun (r, _, _) -> RS.mem RAllMem r) info) ->
       let offs = List.sort compare (Hashtbl.fold (fun k _ acc -> k :: acc) mwrites []) in
       List.iter (fun off ->
           if off mod 2 = 0 then begin
             let lo = try Hashtbl.find mwrites off with Not_found -> []
             and hi = try Hashtbl.find mwrites (off + 1) with Not_found -> [] in
             match lo, hi with
             | [ (li, N lv) ], [ (hi_i, N hv) ] ->
               if not (Array.exists (fun (r, _, _) -> RS.mem (RMem off) r || RS.mem (RMem (off + 1)) r) info) then begin
                 Hashtbl.replace tbl (prefix, off) (lv lor (hv lsl 8));
                 Hashtbl.replace forced_dead li (); Hashtbl.replace forced_dead hi_i ()
               end
             | _ -> ()
           end) offs
     | _ -> ());
    (* backward liveness *)
    let all_cells = let s = ref RS.empty in for c = 0 to 255 do s := RS.add (RCell c) !s done; !s in
    let live = ref (RS.union (RS.of_list [ RA; RX; RY; RC ]) all_cells) in
    (* -O time: the entry gives the frame back with `ldy #1 / lda (SP),y / pha /
       dey / lda (SP),y / pha / lda #N / jmp caml_sp_add`: it returns to the
       startup code as well, so the same cells are live at that point *)
    let exit_seq =
      end_ + 7 < n
      && List.for_all2 (fun k e -> strip (nocomment lines.(end_ + k)) = e) [ 0; 1; 2; 3; 4; 5; 7 ]
           [ "ldy #1"; "lda (SP),y"; "pha"; "dey"; "lda (SP),y"; "pha"; "jmp caml_sp_add" ]
      && starts_with "lda #" (strip (nocomment lines.(end_ + 6))) in
    if end_ < n && (strip (nocomment lines.(end_)) = "rts" || exit_seq) then
      (* the entry returns to the startup code, which reads nothing but (by
         convention) Y; only the result in ACCU is kept *)
      live := RS.of_list [ RY; RCell 0x2F; RCell 0x30 ];
    let allmem = ref false in
    let keep = Array.make (Array.length ins) false in
    let mem_live off = !allmem || RS.mem (RMem off) !live || field_live off in
    for k = Array.length ins - 1 downto 0 do
      let r, wr, eff = info.(k) in
      if not (Hashtbl.mem forced_dead k) then begin
        let need = ref eff in
        RS.iter (fun x ->
            match x with
            | RMem off -> if mem_live off then need := true
            | _ -> if RS.mem x !live then need := true) wr;
        if !need then begin
          keep.(k) <- true;
          RS.iter (fun x -> live := RS.remove x !live) wr;
          RS.iter (fun x ->
              match x with
              | RAllMem -> allmem := true
              | RAllCells -> live := RS.union !live all_cells
              | _ -> live := RS.add x !live) r
        end
      end
    done;
    let drop = Hashtbl.create 16 in
    Array.iteri (fun k (j, _, _) -> if not keep.(k) then Hashtbl.replace drop j ()) ins;
    Array.of_list (List.filteri (fun j _ -> not (Hashtbl.mem drop j)) (Array.to_list lines))
  end

(* ---- helpers on the text of the entry ---- *)

let branch_jmp = [ "bne"; "beq"; "bcc"; "bcs"; "bpl"; "bmi"; "bvc"; "bvs"; "jmp" ]

(* the code at txt[a:b] is executed exactly once, unconditionally, when the
   entry code runs: no forward branch is open at a, no backward branch (loop)
   goes over it, no exception handler is active (the retry label of the
   allocations, `.A`, does not count) *)
let top_level txt a b =
  let pending = Hashtbl.create 16 and defined = Hashtbl.create 16 in
  let result = ref true in
  (try
     List.iter (fun l ->
         if strip l <> "" then begin
           if not (starts_with "\t" l) then begin
             let lab = strip (nocomment l) in
             Hashtbl.remove pending lab; Hashtbl.replace defined lab ()
           end else begin
             let op, arg = partition_sp (strip (nocomment l)) in
             let arg = strip arg in
             if contains "TRAPSP" arg || contains "trap" arg then (result := false; raise Exit);
             if List.mem op branch_jmp && starts_with "." arg && not (starts_with ".A" arg)
                && not (Hashtbl.mem defined arg) then Hashtbl.replace pending arg ()
           end
         end) (split_lines (String.sub txt 0 a));
     if Hashtbl.length pending > 0 then (result := false; raise Exit);
     List.iter (fun l ->
         if starts_with "\t" l then begin
           let op, arg = partition_sp (strip (nocomment l)) in
           let arg = strip arg in
           if List.mem op branch_jmp && Hashtbl.mem defined arg && not (starts_with ".A" arg) then
             (result := false; raise Exit)
         end) (split_lines (String.sub txt b (String.length txt - b)))
   with Exit -> ());
  !result

(* The reads of a module block through its pointer (the two zero page cells
   zlo/zhi loaded with `lda #<camlM ... sta zlo`) when Y is not set by an
   `ldy #N` right before the access: the second byte of a field is read after
   `iny`, and the back end also reuses the Y left by an access through another
   pointer (`ldy #0 / lda (p),y / iny / ... / iny / lda (zlo),y`).  Y is
   followed through the straight code (ldy #k, iny, dey; the skip labels `.P`
   of the pointer increments keep it when every branch to them agrees) and the
   pointer through its loads, calls and writes.  Result: the offsets read, and
   true when an access happens with Y unknown (any field may be read).
   Without this the store of a field read this way was taken for dead and
   removed from the entry code of the module. *)
let ptr_reads_y t zlo zhi s =
  let y = ref None and zpm = ref false and prev = ref "" in
  let ytab : (string, int option) Hashtbl.t = Hashtbl.create 16 in
  let ztab : (string, bool) Hashtbl.t = Hashtbl.create 16 in
  let offs = ref [] and unk = ref false in
  (* state (Y, pointer valid) at the labels already passed: a branch back to
     one of them with another state is a loop the straight-line walk did not
     see, so Y is taken as unknown *)
  let seen : (string, int option * bool) Hashtbl.t = Hashtbl.create 16 in
  let ind = "(" ^ zlo ^ "),y" in
  let lo_s = "#<" ^ s in
  List.iter (fun l ->
      if l = "" then ()
      else if l.[0] <> '\t' then begin
        let lab = strip (nocomment l) in
        if re_match re_lab_p lab then begin
          (match Hashtbl.find_opt ytab lab with
           | Some v when v = !y -> ()
           | _ -> y := None);
          if Hashtbl.mem ztab lab && Hashtbl.find ztab lab then zpm := true
        end else begin
          y := None;
          if not (starts_with "." lab) then zpm := false
          else if Hashtbl.mem ztab lab && Hashtbl.find ztab lab then zpm := true
        end;
        Hashtbl.replace seen lab (!y, !zpm);
        prev := ""
      end else begin
        let tl = strip (nocomment l) in
        let op, arg = partition_sp tl in
        let arg = strip arg in
        (match op with
         | "ldy" -> y := (if re_match re_imm_n arg then Some (int_of_string (Str.matched_group 1 arg)) else None)
         | "iny" -> y := (match !y with Some v -> Some (v + 1) | None -> None)
         | "dey" -> y := (match !y with Some v -> Some (v - 1) | None -> None)
         | "tay" -> y := None
         | "jsr" ->
           (* the allocation routines keep the zero page pointers of the
              code (the back end relies on it, and dce_entry above takes them
              as only writing BLK and ACCU): the module pointer stays valid
              across the allocations of the entry code, where the closure
              fields are copied to the block of a submodule long after the
              pointer was loaded.  Y is not kept. *)
           y := None;
           if not (arg = "caml_alloc_n" || arg = "caml_alloc_h" || arg = "caml_gcm") then zpm := false
         | _ -> ());
        if List.mem op branch_ops || op = "jmp" then begin
          if starts_with "." arg then begin
            (match Hashtbl.find_opt seen arg with
             | Some (ly, lz) -> if (ly <> None && ly <> !y) || (!zpm && not lz) then unk := true
             | None -> ());
            (match Hashtbl.find_opt ytab arg with
             | Some v when v <> !y -> Hashtbl.replace ytab arg None
             | Some _ -> ()
             | None -> Hashtbl.replace ytab arg !y);
            if !zpm then Hashtbl.replace ztab arg true
          end;
          if op = "jmp" then y := None
        end;
        if op = "sta" && arg = zlo && !prev = "lda " ^ lo_s then zpm := true
        else if (op = "sta" || op = "stx" || op = "sty" || op = "inc" || op = "dec") && (arg = zlo || arg = zhi) then
          (if not (op = "sta" && arg = zhi && !zpm) then zpm := false);
        if !zpm && arg = ind && op <> "sta" then begin
          match !y with
          | Some v -> offs := v :: !offs
          | None -> unk := true
        end;
        prev := tl
      end) (split_lines t);
  (!offs, !unk)

(* highest Y value reached by an indirect access `(zp),y` in the straight code
   of the entry (ldy #k, iny, dey followed); None if an access happens with Y
   unknown (the module block could be addressed anywhere) *)
let entry_max_off (lines : string array) =
  let y = ref None and mx = ref 0 in
  let res = ref (Some 0) in
  (try
     Array.iter (fun l ->
         if not (starts_with "\t" l) then y := None
         else begin
           let t = strip (nocomment l) in
           let op, arg = partition_sp t in
           let arg = strip arg in
           (match op with
            | "ldy" -> y := (if re_match re_imm_n arg then Some (int_of_string (Str.matched_group 1 arg)) else None)
            | "iny" -> y := (match !y with Some v -> Some (v + 1) | None -> None)
            | "dey" -> y := (match !y with Some v -> Some (v - 1) | None -> None)
            | "jsr" | "tay" | "jmp" | "bne" | "beq" | "bcc" | "bcs" | "bpl" | "bmi" | "bvc" | "bvs" -> y := None
            | _ -> ());
           if is_ind arg then begin
             match !y with
             | None -> res := None; raise Exit
             | Some v -> if v < 250 then mx := max !mx v
           end
         end) lines;
     res := Some !mx
   with Exit -> ());
  !res

(* the cells still hold the closure address after the store: is one of them
   read before being overwritten? *)
let cells_read_after txt pos cells =
  let cells = ref cells in
  let alnum c = is_alpha c || is_digit c in
  let mentions c arg =
    let n = String.length arg and m = String.length c in
    let r = ref false in
    let from = ref 0 in
    (try
       while true do
         match find_sub ~from:!from c arg with
         | None -> raise Exit
         | Some i ->
           if i + m >= n || not (alnum arg.[i + m]) then (r := true; raise Exit);
           from := i + 1
       done
     with Exit -> ());
    !r in
  let result = ref false in
  (try
     List.iter (fun l ->
         if strip l <> "" then begin
           if not (starts_with "\t" l) then (result := false; raise Exit);
           let op, arg = partition_sp (strip l) in
           if (op = "sta" || op = "stx" || op = "sty") && SS.mem arg !cells then begin
             cells := SS.remove arg !cells;
             if SS.is_empty !cells then (result := false; raise Exit)
           end else begin
             if SS.exists (fun c -> mentions c arg) !cells then (result := true; raise Exit);
             (* a call of an OCaml function (camlM__f, not a runtime caml_
                routine) takes its arguments in the zero page cells (the second
                one in $31/$32): the cells that still hold the closure address
                may be read by the callee, so the store must stay with the
                load of the cells (bug: `let s = "x"` then `f ~a s` lost s) *)
             if (op = "jsr" || op = "jmp") && starts_with "caml" arg && String.length arg > 4 && arg.[4] <> '_' then (result := true; raise Exit);
             if op = "rts" || op = "jmp" || op = "jsr" then (result := false; raise Exit)
           end
         end) (split_lines (String.sub txt pos (String.length txt - pos)))
   with Exit -> ());
  !result

(* the stores of a module: (prefix, offset) -> (symbol or "" for the prim
   stores, span, load of the module block) *)
type store = { ssym : string option; span : int * int; modload : string }
type stores = (string * int, store) Hashtbl.t

let stores_prefixes (st : stores) =
  Hashtbl.fold (fun (p, _) _ acc -> SS.add p acc) st SS.empty

let spans_of (st : stores) prefix =
  Hashtbl.fold (fun (p, _) v acc -> if p = prefix then v.span :: acc else acc) st []

let substr s a b = if b <= a then "" else String.sub s a (b - a)

(* the entry text without the statements of the module stores *)
let strip_stores txt prefix (st : stores) =
  let spans = List.sort_uniq compare (spans_of st prefix) in
  let buf = Buffer.create (String.length txt) in
  let pos = ref 0 in
  List.iter (fun (a, b) -> Buffer.add_string buf (substr txt !pos a); pos := b) spans;
  Buffer.add_string buf (substr txt !pos (String.length txt));
  Buffer.contents buf

let rstrip_nl s =
  let n = ref (String.length s) in
  while !n > 0 && s.[!n - 1] = '\n' do decr n done;
  String.sub s 0 !n

let rewrite_entry (lines : string array) prefix (st : stores) live_fields keep_all fold =
  let txt = String.concat "\n" (Array.to_list lines) ^ "\n" in
  let groups : ((int * int), ((string * int) * store) list) Hashtbl.t = Hashtbl.create 16 in
  Hashtbl.iter (fun ((p, _) as k) v ->
      if p = prefix then
        Hashtbl.replace groups v.span ((try Hashtbl.find groups v.span with Not_found -> []) @ [ (k, v) ])) st;
  let gl = List.sort (fun (a, _) (b, _) -> compare a b) (Hashtbl.fold (fun k v acc -> (k, v) :: acc) groups []) in
  let buf = Buffer.create (String.length txt) in
  let pos = ref 0 in
  List.iter (fun ((a, b), members) ->
      let modload = (snd (List.hd members)).modload in
      if List.for_all (fun ((p, off) as k, _) ->
          (not (Hashtbl.mem live_fields (p, off) || SS.mem p keep_all) || Hashtbl.mem fold k)) members
      then begin
        Buffer.add_string buf (substr txt !pos a);
        Buffer.add_string buf modload;
        pos := b
      end) gl;
  Buffer.add_string buf (substr txt !pos (String.length txt));
  Array.of_list (split_lines (rstrip_nl (Buffer.contents buf)))

(* ---- the shake ---- *)

let symbols_in (t : string) =
  (* every `\bcaml[A-Za-z0-9_]*` of t, with its position *)
  let n = String.length t in
  let res = ref [] in
  let i = ref 0 in
  while !i < n do
    if t.[!i] = 'c' && !i + 4 <= n && String.sub t !i 4 = "caml"
       && (!i = 0 || not (is_word t.[!i - 1])) then begin
      let j = ref (!i + 4) in
      while !j < n && is_word t.[!j] do incr j done;
      res := (!i, String.sub t !i (!j - !i)) :: !res;
      i := !j
    end else incr i
  done;
  List.rev !res

let re_word_int = Str.regexp "^\t!word -?[0-9]+[ \t\r\n]*$"
let re_word_num = Str.regexp "^\t!word \\([0-9]+\\)$"

let ends_with_entry s = ends_with "__entry" s
let chop_entry s = String.sub s 0 (String.length s - 7)

(* texts[0] is the startup file (kept entirely); the others are units.
   [prunable]: the names of the units that are precompiled (the others are
   modules of the program); [icf]: merge the identical functions *)
let shake ?(verbose = false) ?prunable ?(icf = false) (texts : string list) (names : string list) =
  let startup = List.hd texts in
  let units = Array.of_list (List.map2 (fun n t -> make_unit n t) (List.tl names) (List.tl texts)) in
  let nunits = Array.length units in
  let su = make_unit "startup" startup in
  let has_startup_nodes = su.prefix <> None in
  let all_units = (if has_startup_nodes then [ su ] else []) @ Array.to_list units in
  (* symbol -> (unit, node) *)
  let node : (string, unit_ * node) Hashtbl.t = Hashtbl.create 4096 in
  List.iter (fun u ->
      Array.iter (fun n -> if n.kind = 'f' || n.kind = 'd' then Hashtbl.replace node n.sym (u, n))
        u.nodes) (Array.to_list units @ (if has_startup_nodes then [ su ] else []));
  let modsym : (string, unit_) Hashtbl.t = Hashtbl.create 64 in
  Array.iter (fun u -> match u.prefix with Some p -> Hashtbl.replace modsym p u | None -> ()) units;
  let in_modsym s = Hashtbl.mem modsym s in
  let last_prefix = if nunits > 0 then units.(nunits - 1).prefix else None in
  (* entry code: statements that store closures into the module block *)
  let stores : stores = Hashtbl.create 256 in
  let raw_entry : (string, string) Hashtbl.t = Hashtbl.create 64 in
  Array.iter (fun u ->
      match u.prefix with
      | None -> ()
      | Some up ->
        match Hashtbl.find_opt node (up ^ "__entry") with
        | None -> ()
        | Some (_, e) ->
          let txt = String.concat "\n" (Array.to_list e.lines) ^ "\n" in
          List.iter (fun (m : mt) ->
              let sym = gs m 1 in
              if m.g.(5) <> None && gs m 5 <> up then ()
              else if not (((starts_with (up ^ "__") sym || (in_modsym sym && sym <> up))
                            && (match Hashtbl.find_opt node sym with Some (_, nd) -> nd.kind = 'd' | None -> false))
                           || starts_with "caml_exn_" sym) then ()
              else if not (holds_module txt m up) then ()
              else begin
                let offs = ref [ int_of_string (gs m 8) ] in
                let fin = ref m.me in
                let skip = ref false in
                if cells_read_after txt m.me (SS.of_list [ gs m 2; gs m 3 ]) then begin
                  (* infix pointers derived from it (`adc #8`): a group of
                     mutually recursive closures, stored all together or not
                     at all *)
                  let a = gs m 2 and b = gs m 3 and mp = gs m 9 in
                  let continue_ = ref true in
                  while !continue_ do
                    (match match_at re_group_mid 7 txt !fin with
                     | Some g when gs g 1 = a && gs g 4 = b && gs g 7 = mp ->
                       offs := !offs @ [ int_of_string (gs g 6) ]; fin := g.me
                     | _ ->
                       (match match_at re_group_last 5 txt !fin with
                        | Some g when gs g 1 = a && gs g 4 = b && gs g 5 = mp ->
                          offs := !offs @ [ List.nth !offs (List.length !offs - 1) + 2 ]; fin := g.me
                        | _ -> ());
                       continue_ := false)
                  done;
                  if List.length !offs < 2 || cells_read_after txt !fin (SS.of_list [ a; b ]) then skip := true
                end;
                if not !skip then begin
                  let span = (m.ms, !fin) in
                  List.iter (fun o ->
                      Hashtbl.replace stores (up, o)
                        { ssym = Some sym; span; modload = (match m.g.(4) with Some s -> s | None -> "") }) !offs
                end
              end) (find_all re_store 9 txt);
          List.iter (fun (m : mt) ->
              if gs m 4 = up then
                Hashtbl.replace stores (up, int_of_string (gs m 7))
                  { ssym = None; span = (m.ms, m.me); modload = "" }) (find_all re_primstore 7 txt);
          Hashtbl.replace raw_entry up txt) units;
  let stores_of p = Hashtbl.fold (fun (q, _) v acc -> if q = p then v :: acc else acc) stores [] in
  (* reads / live fields *)
  let live : (string, unit) Hashtbl.t = Hashtbl.create 4096 in
  let work = ref [] in
  let keep_all = ref SS.empty in
  let live_fields : (string * int, unit) Hashtbl.t = Hashtbl.create 256 in
  let mark sym =
    if Hashtbl.mem node sym && not (Hashtbl.mem live sym) then (Hashtbl.replace live sym (); work := sym :: !work) in
  let rec mark_store sym =
    (* a store that is live: a module alias (`module A = B`) makes all the
       fields of B live *)
    (match sym with
     | None -> ()
     | Some sym ->
       if in_modsym sym && not (SS.mem sym !keep_all) then begin
         keep_all := SS.add sym !keep_all;
         List.iter (fun v -> mark_store v.ssym) (stores_of sym)
       end;
       mark sym) in
  let noptrreads = env "BCAMLSHAKE_NOPTRREADS" in
  (* references in a piece of text *)
  let scan text uprefix entry =
    let t = text in
    let covered = Bytes.make (String.length t + 1) '\000' in
    List.iter (fun (m : mt) ->
        let s = gs m 1 in
        if in_modsym s then begin
          let fld = (s, int_of_string (gs m 4)) in
          Bytes.fill covered m.ms (m.me - m.ms) '\001';
          if not (Hashtbl.mem live_fields fld) then begin
            Hashtbl.replace live_fields fld ();
            match Hashtbl.find_opt stores fld with
            | Some st -> mark_store st.ssym
            | None -> ()
          end
        end) (find_all re_read 4 t);
    (* the pointer to a module block stays in its zp pair: every
       `ldy #N / lda (zp),y` of the text with that pair is a read of field N,
       even when the load of the pointer is not next to it *)
    if not noptrreads then
      List.iter (fun (m : mt) ->
          let s = gs m 1 in
          (* Own block in the entry code of its unit: the entry copies fields
             of the module block (closures of the functions of a submodule,
             `module S = struct ... end`) into blocks that are not tracked
             (the block of the submodule), through a zero page pointer loaded
             long before the access.  Those reads are not adjacent to the
             load of the pointer, so without this the closure stores of the
             fields read that way were taken for dead and removed while the
             copy stayed: the submodule got uninitialised closures (a call
             through one jumped to garbage) and the functions they pointed
             to were dropped as unreachable.  Before, only the last unit
             (the main program) was analysed this way.  For the own block
             only the flow-following analysis below is used (the pointer
             pair is known to hold that block); the textual `ldy #N / lda
             (zp),y` match would also count the reads through the same pair
             of the blocks it holds later (the destination blocks), keeping
             fields alive for nothing.
             The same analysis now runs on the code of every unit, not only
             the last one and the entries: a function of a library module
             (C64.Vec.init, reading the `ref` cells of its module block) may
             read a field with Y set long before the access, so the store of
             that field in the entry code was taken for dead and removed
             (the program then stored through a null pointer).  Being
             conservative, the analysis can only keep more fields alive. *)
          if in_modsym s then begin
            let re = Str.regexp ("\tldy #\\([0-9]+\\)\n\tlda (" ^ Str.quote (gs m 2) ^ "),y\n") in
            List.iter (fun (m2 : mt) ->
                let f2 = (s, int_of_string (gs m2 1)) in
                if not (Hashtbl.mem live_fields f2) then begin
                  Hashtbl.replace live_fields f2 ();
                  match Hashtbl.find_opt stores f2 with
                  | Some st -> mark_store st.ssym
                  | None -> ()
                end) (if Some s = last_prefix then find_all re 1 t else []);
            (* reads with Y not set right before the access *)
            let offs, unk = ptr_reads_y t (gs m 2) (gs m 3) s in
            List.iter (fun o ->
                let f2 = (s, o land (lnot 1)) in
                if not (Hashtbl.mem live_fields f2) then begin
                        Hashtbl.replace live_fields f2 ();
                  match Hashtbl.find_opt stores f2 with
                  | Some st -> mark_store st.ssym
                  | None -> ()
                end) offs;
            if unk && not (SS.mem s !keep_all) then begin
              keep_all := SS.add s !keep_all;
              List.iter (fun v -> mark_store v.ssym) (stores_of s)
            end
          end) (find_all re_load 3 t);
    List.iter (fun (pos, s) ->
        if Bytes.get covered pos = '\001' then ()
        else if Some s = uprefix && in_modsym s && entry then ()
        else if in_modsym s && not (SS.mem s !keep_all) then begin
          (* any other use of the module block: all its fields are live *)
          keep_all := SS.add s !keep_all;
          List.iter (fun v -> mark_store v.ssym) (stores_of s)
        end else mark s) (symbols_in t) in
  if has_startup_nodes then begin
    Array.iter (fun n -> if n.kind = 'd' || n.sym = "caml_program" then mark n.sym) su.nodes;
    Array.iter (fun n -> if n.kind = 'x' then scan (String.concat "\n" (Array.to_list n.lines)) None false) su.nodes
  end else scan startup None false;
  Array.iter (fun u ->
      match u.prefix with
      | None -> ()
      | Some p ->
        mark (p ^ "__entry"); mark p;
        (match prunable with
         | Some pr when not (SS.mem u.name pr)
                        && (not (u == units.(nunits - 1)) || env "BCAMLSHAKE_NOLASTPRUNE") ->
           (* a module of the program, but not the last one (the main one,
              that nobody reads): all its fields are results *)
           keep_all := SS.add p !keep_all;
           List.iter (fun v -> mark_store v.ssym) (stores_of p)
         | _ -> ())) units;
  let nodce = env "BCAMLSHAKE_NODCE" in
  let fl p off = SS.mem p !keep_all || Hashtbl.mem live_fields (p, off land (lnot 1)) in
  let empty_fold : (string * int, string) Hashtbl.t = Hashtbl.create 1 in
  (* the entry code is scanned without the field stores of closures *)
  let entry_text s (n : node) =
    let txt = ref (String.concat "\n" (Array.to_list n.lines) ^ "\n") in
    let p = chop_entry s in
    let has_stores = SS.mem p (stores_prefixes stores) in
    if has_stores then txt := strip_stores !txt p stores;
    if (not nodce) && in_modsym p then begin
      (* reads that only feed dead stores do not count: the entry code is
         scanned as it will be emitted *)
      try
        let lines = if has_stores then rewrite_entry n.lines p stores live_fields !keep_all empty_fold else n.lines in
        let r = dce_entry lines p (fl p) () in
        txt := String.concat "\n" (Array.to_list r) ^ "\n"
      with e -> if env "BCAMLSHAKE_DBG" then prerr_endline ("dce_entry: " ^ Printexc.to_string e ^ Printexc.get_backtrace ())
    end;
    !txt in
  (* the data of a module block without the initial values (static closures)
     of the fields that nobody reads *)
  let data_text s (n : node) =
    let l = n.lines in
    let whole () = String.concat "\n" (Array.to_list l) ^ "\n" in
    if (not (in_modsym s)) || SS.mem s !keep_all || n.kind <> 'd' || env "BCAMLSHAKE_NODEADINIT" then whole ()
    else begin
      let li = index_of l s in
      if li < 0 then whole ()
      else begin
        let out = ref [] in
        Array.iteri (fun i x ->
            let k = i - li - 1 in
            if k >= 0 && starts_with "\t!word " x && not (re_match re_word_int x)
               && not (Hashtbl.mem live_fields (s, 2 * k)) then ()
            else out := x :: !out) l;
        String.concat "\n" (List.rev !out) ^ "\n"
      end
    end in
  let is_entry_scan s (n : node) = ends_with_entry s || n.kind = 'd' in
  let finished = ref false in
  while not !finished do
    while !work <> [] do
      let s = List.hd !work in
      work := List.tl !work;
      let u, n = Hashtbl.find node s in
      let txt = if ends_with_entry s then entry_text s n else data_text s n in
      scan txt u.prefix (is_entry_scan s n)
    done;
    let before = (Hashtbl.length live, Hashtbl.length live_fields, SS.cardinal !keep_all) in
    let sorted_live pred =
      List.sort compare (Hashtbl.fold (fun x () acc -> if pred x then x :: acc else acc) live []) in
    List.iter (fun s ->
        let u, n = Hashtbl.find node s in
        scan (entry_text s n) u.prefix true)
      (sorted_live (fun x -> ends_with_entry x && Hashtbl.mem node x));
    List.iter (fun s ->
        let u, n0 = Hashtbl.find node s in
        scan (data_text s n0) u.prefix true)
      (sorted_live (fun x -> in_modsym x && Hashtbl.mem node x && (snd (Hashtbl.find node x)).kind = 'd'));
    if (Hashtbl.length live, Hashtbl.length live_fields, SS.cardinal !keep_all) = before && !work = [] then
      finished := true
  done;
  (* static initialisation: a live store of the address of a static block into
     a field of the own module block, executed unconditionally at the top
     level of the entry code, becomes the initial value of the field in the
     data (no code at all) *)
  let fold : (string * int, string) Hashtbl.t = Hashtbl.create 64 in
  if not (env "BCAMLSHAKE_NOFOLD") then
    Hashtbl.iter (fun (p, off) st ->
        match st.ssym with
        | None -> ()
        | Some sym ->
          if Hashtbl.mem raw_entry p && Hashtbl.mem live (p ^ "__entry")
             && (SS.mem p !keep_all || Hashtbl.mem live_fields (p, off))
             && List.length (List.filter (fun v -> v.span = st.span) (stores_of p)) = 1
             && top_level (Hashtbl.find raw_entry p) (fst st.span) (snd st.span) then begin
            match Hashtbl.find_opt node p with
            | Some (_, d) when d.kind = 'd' ->
              let l = d.lines in
              let li = index_of l p in
              if li >= 0 then begin
                let idx = li + 1 + off / 2 in
                if off mod 2 = 0 && idx < Array.length l && strip l.(idx) = "!word 1"
                   && not (let bad = ref false in
                           for k = li + 1 to min (li + 1 + off / 2) (Array.length l - 1) do
                             if not (starts_with "\t!word" l.(k)) then bad := true
                           done; !bad) then
                  Hashtbl.replace fold (p, off) sym
              end
            | _ -> ()
          end) stores;
  (* entry code: final text of each live entry *)
  let final_entry : (string, string array) Hashtbl.t = Hashtbl.create 64 in
  let intfold : (string * int, int) Hashtbl.t = Hashtbl.create 64 in
  Array.iter (fun u ->
      match u.prefix with
      | None -> ()
      | Some p ->
        let sym = p ^ "__entry" in
        if Hashtbl.mem live sym then begin
          let lines = ref (snd (Hashtbl.find node sym)).lines in
          if SS.mem p (stores_prefixes stores) then
            lines := rewrite_entry !lines p stores live_fields !keep_all fold;
          if not nodce then
            (try lines := dce_entry !lines p (fl p) ~intfold ()
             with e -> if env "BCAMLSHAKE_DBG" then prerr_endline ("dce_entry: " ^ Printexc.to_string e ^ Printexc.get_backtrace ()));
          Hashtbl.replace final_entry p !lines
        end) units;
  (* trailing fields of a module block that nobody reads or writes: cut them
     (the offsets of the others do not change); the header size is updated *)
  let trunc : (string, int * int * int) Hashtbl.t = Hashtbl.create 16 in
  if not (env "BCAMLSHAKE_NOTRUNC") then
    Hashtbl.iter (fun p _ ->
        match Hashtbl.find_opt node p with
        | Some (_, d) when d.kind = 'd' && Hashtbl.mem live p && not (SS.mem p !keep_all) ->
          let l = d.lines in
          let li = index_of l p in
          if li >= 0 then begin
            let nf = Array.length l - li - 1 in
            let all_words = ref true in
            for k = li + 1 to Array.length l - 1 do
              if not (starts_with "\t!word" l.(k)) then all_words := false
            done;
            if li >= 1 && nf >= 1 && !all_words && re_match re_word_num l.(li - 1)
               && (int_of_string (Str.matched_group 1 l.(li - 1))) lsr 8 = nf then begin
              let hv = int_of_string (Str.matched_group 1 l.(li - 1)) in
              let offs = ref [] in
              Hashtbl.iter (fun (q, o) () -> if q = p then offs := o :: !offs) live_fields;
              Hashtbl.iter (fun (q, o) _ -> if q = p then offs := o :: !offs) fold;
              Hashtbl.iter (fun (q, o) _ -> if q = p then offs := o :: !offs) intfold;
              let go = ref true in
              if Hashtbl.mem live (p ^ "__entry") && Hashtbl.mem final_entry p then begin
                match entry_max_off (Hashtbl.find final_entry p) with
                | None -> go := false
                | Some mo -> offs := mo :: !offs
              end else if Hashtbl.mem live (p ^ "__entry") then go := false;
              if !go then begin
                let need = if !offs = [] then 0 else (List.fold_left max min_int !offs) / 2 + 1 in
                if need < nf then Hashtbl.replace trunc p (li, need, hv)
              end
            end
          end
        | _ -> ()) modsym;
  (* module block: the initial value of a field that nobody reads (an address
     of a static closure) becomes 1 *)
  let deadfix (n : node) =
    let l = Array.copy n.lines in
    let p = n.sym in
    if (not (in_modsym p)) || SS.mem p !keep_all || env "BCAMLSHAKE_NODEADINIT" then l
    else begin
      let li = index_of l p in
      if li < 0 then l
      else begin
        for i = li + 1 to Array.length l - 1 do
          let k = i - li - 1 in
          if starts_with "\t!word " l.(i) && not (re_match re_word_int l.(i))
             && not (Hashtbl.mem live_fields (p, 2 * k)) && not (Hashtbl.mem fold (p, 2 * k))
             && not (Hashtbl.mem intfold (p, 2 * k)) then l.(i) <- "\t!word 1"
        done;
        l
      end
    end in
  (* modules with nothing left to initialise and whose block nobody uses *)
  let dead_mods = ref SS.empty in
  if not (env "BCAMLSHAKE_NOMODDEL") then begin
    let trivial lines =
      let r = ref true in
      Array.iter (fun l ->
          if starts_with "\t" l then begin
            let t = strip (nocomment l) in
            let op = match String.index_opt t ' ' with Some i -> String.sub t 0 i | None -> t in
            if List.mem op ([ "jsr"; "jmp" ] @ branch_ops) || starts_with "!" t then r := false;
            if (op = "sta" || op = "stx" || op = "sty") && ends_with ",y" t then r := false
          end) lines;
      !r in
    let live_field_prefixes = Hashtbl.fold (fun (q, _) () acc -> SS.add q acc) live_fields SS.empty in
    let cands = Hashtbl.fold (fun p l acc ->
        if trivial l && not (SS.mem p !keep_all) && not (SS.mem p live_field_prefixes) then SS.add p acc else acc)
        final_entry SS.empty in
    (* nothing else may mention the module block *)
    let mentions = Hashtbl.create 16 in
    List.iter (fun u ->
        Array.iter (fun n ->
            if n.kind = 'x' || Hashtbl.mem live n.sym then begin
              let body =
                if n.sym <> "" && ends_with_entry n.sym && Hashtbl.mem final_entry (chop_entry n.sym)
                then Hashtbl.find final_entry (chop_entry n.sym) else n.lines in
              Array.iter (fun l ->
                  List.iter (fun (_, s) ->
                      if SS.mem s cands && not (n.sym = s) then
                        if not (n.sym <> "" && n.sym = s ^ "__entry") then
                          Hashtbl.replace mentions s (1 + try Hashtbl.find mentions s with Not_found -> 0))
                    (symbols_in l)) body
            end) u.nodes) all_units;
    dead_mods := SS.filter (fun p -> not (Hashtbl.mem mentions p)) cands
  end;
  let dead_mods = !dead_mods in
  (* rebuild *)
  let saved = ref 0 and merged = ref 0 in
  let seen_bodies : (string, string) Hashtbl.t = Hashtbl.create 256 in
  let dead_calls = SS.fold (fun p acc -> SS.add ("\tjsr " ^ p ^ "__entry") acc) dead_mods SS.empty in
  let outs = List.map (fun u ->
      let o = ref [] in
      let emit a = Array.iter (fun x -> o := x :: !o) a in
      Array.iter (fun n ->
          let n =
            if u == su && has_startup_nodes && not (SS.is_empty dead_calls) && (n.kind = 'x' || Hashtbl.mem live n.sym)
            then { n with lines = Array.of_list (List.filter (fun l -> not (SS.mem l dead_calls)) (Array.to_list n.lines)) }
            else n in
          if n.kind = 'x' then emit n.lines
          else if Hashtbl.mem live n.sym then begin
            if SS.mem n.sym dead_mods || (ends_with_entry n.sym && SS.mem (chop_entry n.sym) dead_mods) then
              saved := !saved + Array.length n.lines
            else if ends_with_entry n.sym && Hashtbl.mem final_entry (chop_entry n.sym) then
              emit (Hashtbl.find final_entry (chop_entry n.sym))
            else if icf && n.kind = 'f' && not (ends_with_entry n.sym) then begin
              let key = canon_body n.sym n.lines in
              match Hashtbl.find_opt seen_bodies key with
              | Some s ->
                o := (n.sym ^ " = " ^ s) :: !o;
                incr merged; saved := !saved + Array.length n.lines
              | None -> Hashtbl.replace seen_bodies key n.sym; emit n.lines
            end else if n.kind = 'd' && Hashtbl.mem trunc n.sym then begin
              let li, need, hv = Hashtbl.find trunc n.sym in
              let l = deadfix n in
              Hashtbl.iter (fun (p, off) sym ->
                  if p = n.sym && off / 2 < need then l.(li + 1 + off / 2) <- "\t!word " ^ sym) fold;
              Hashtbl.iter (fun (p, off) v ->
                  if p = n.sym && off / 2 < need then l.(li + 1 + off / 2) <- Printf.sprintf "\t!word %d" v) intfold;
              l.(li - 1) <- Printf.sprintf "\t!word %d" ((need lsl 8) lor (hv land 255));
              emit (sub l 0 (li + 1 + need))
            end else if n.kind = 'd'
                     && (Hashtbl.fold (fun (p, _) _ acc -> acc || p = n.sym) fold false
                         || Hashtbl.fold (fun (p, _) _ acc -> acc || p = n.sym) intfold false) then begin
              let l = deadfix n in
              let li = index_of l n.sym in
              Hashtbl.iter (fun (p, off) sym -> if p = n.sym then l.(li + 1 + off / 2) <- "\t!word " ^ sym) fold;
              Hashtbl.iter (fun (p, off) v -> if p = n.sym then l.(li + 1 + off / 2) <- Printf.sprintf "\t!word %d" v) intfold;
              emit l
            end else if n.kind = 'd' then emit (deadfix n)
            else emit n.lines
          end else saved := !saved + Array.length n.lines) u.nodes;
      String.concat "\n" (List.rev !o)) all_units in
  let outs = if has_startup_nodes then outs else startup :: outs in
  if verbose then Printf.printf "shake: dropped %d lines, %d identical functions merged\n" !saved !merged;
  outs
