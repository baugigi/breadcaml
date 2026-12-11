(* Small helpers shared by the passes of bcamlopt: the text of the assembly
   is handled line by line, as arrays or lists of strings. *)

module IS = Set.Make (Int)
module SS = Set.Make (String)
module SM = Map.Make (String)

let is_space c = c = ' ' || c = '\t' || c = '\r' || c = '\n' || c = '\012' || c = '\011'
let is_digit c = c >= '0' && c <= '9'
let is_alpha c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
let is_word c = is_alpha c || is_digit c || c = '_'
let is_hex c = is_digit c || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')

let starts_with p s = String.starts_with ~prefix:p s
let ends_with p s = String.ends_with ~suffix:p s

(* Python's str.strip / lstrip / rstrip (whitespace) *)
let lstrip s =
  let n = String.length s in
  let i = ref 0 in
  while !i < n && is_space s.[!i] do incr i done;
  String.sub s !i (n - !i)

let rstrip s =
  let n = ref (String.length s) in
  while !n > 0 && is_space s.[!n - 1] do decr n done;
  String.sub s 0 !n

let strip s = lstrip (rstrip s)

(* the text before the first ';' (the comment) *)
let nocomment s =
  match String.index_opt s ';' with
  | None -> s
  | Some i -> String.sub s 0 i

(* Python's s.split(None, 1): (first word, rest) ; rest = "" if absent *)
let split_word s =
  let s = lstrip s in
  let n = String.length s in
  let i = ref 0 in
  while !i < n && not (is_space s.[!i]) do incr i done;
  let w = String.sub s 0 !i in
  let j = ref !i in
  while !j < n && is_space s.[!j] do incr j done;
  (w, String.sub s !j (n - !j))

let split_lines s = String.split_on_char '\n' s
let join_lines l = String.concat "\n" l

(* index of the first occurrence of substring [sub] in [s] *)
let find_sub ?(from = 0) sub s =
  let n = String.length s and m = String.length sub in
  let rec go i =
    if i + m > n then None
    else if String.sub s i m = sub then Some i
    else go (i + 1)
  in
  if m = 0 then Some from else go from

let contains sub s = find_sub sub s <> None

(* all the non overlapping occurrences *)
let count_sub sub s =
  let m = String.length sub in
  let rec go from acc =
    match find_sub ~from sub s with
    | None -> acc
    | Some i -> go (i + m) (acc + 1)
  in
  if m = 0 then 0 else go 0 0

(* s.replace(a, b) *)
let replace_all a b s =
  let m = String.length a in
  let buf = Buffer.create (String.length s) in
  let rec go from =
    match find_sub ~from a s with
    | None -> Buffer.add_string buf (String.sub s from (String.length s - from))
    | Some i ->
      Buffer.add_string buf (String.sub s from (i - from));
      Buffer.add_string buf b;
      go (i + m)
  in
  if m = 0 then s else (go 0; Buffer.contents buf)

(* s.replace(a, b, 1) *)
let replace_first a b s =
  match find_sub a s with
  | None -> s
  | Some i ->
    String.sub s 0 i ^ b ^ String.sub s (i + String.length a) (String.length s - i - String.length a)

(* ---- regular expressions (Str): anchored match / search ---- *)

let re_match re s = Str.string_match re s 0

let re_search re s =
  try ignore (Str.search_forward re s 0); true with Not_found -> false

(* group [n] of the last match on [s] *)
let grp s n = try Some (Str.matched_group n s) with Not_found | Invalid_argument _ -> None

(* ---- instructions ---- *)

(* "\top arg ; comment" -> (op, arg) *)
let parse_insn line =
  let n = String.length line in
  if n >= 4 && line.[0] = '\t'
     && line.[1] >= 'a' && line.[1] <= 'z' && line.[2] >= 'a' && line.[2] <= 'z'
     && line.[3] >= 'a' && line.[3] <= 'z' then begin
    let op = String.sub line 1 3 in
    let r = String.sub line 4 (n - 4) in
    if r = "" then Some (op, "")
    else if r.[0] = ' ' then
      Some (op, rstrip (nocomment (String.sub r 1 (String.length r - 1))))
    else begin
      let r' = lstrip r in
      if r' = "" || r'.[0] = ';' then Some (op, "") else None
    end
  end else None


(* [ins l] is parse_insn; None for labels, data, comments *)
let ins = parse_insn

(* the labels created by the passes: .CP1, .KT2 ...; one counter for all *)
let uid = ref 0
let fresh prefix = incr uid; Printf.sprintf ".%s%d" prefix !uid

(* a mutable list of lines, with the slice operations of Python lists *)
type buf = { mutable a : string array }
let buf_of_list l = { a = Array.of_list l }
let blen b = Array.length b.a
let bget b i = b.a.(i)
(* b[i:j] = l *)
let splice b i j l =
  let n = Array.length b.a in
  let i = max 0 (min i n) and j = max 0 (min j n) in
  let j = max i j in
  b.a <- Array.concat [ Array.sub b.a 0 i; Array.of_list l; Array.sub b.a j (n - j) ]
let bdel b i = splice b i (i + 1) []
let bins b i = if i >= 0 && i < Array.length b.a then ins b.a.(i) else None

(* a global label of an OCaml function: ^caml[A-Z]\w*\s*$ *)
let is_func l =
  let n = String.length l in
  n >= 5 && starts_with "caml" l && l.[4] >= 'A' && l.[4] <= 'Z'
  && (let i = ref 5 in
      while !i < n && is_word l.[!i] do incr i done;
      while !i < n && is_space l.[!i] do incr i done;
      !i = n)

let all_digits s = s <> "" && String.for_all is_digit s
