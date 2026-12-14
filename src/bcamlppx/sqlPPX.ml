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
(* SQL syntax for the abstract syntax of the Sql module (the DBMS library):

     [%sql "SELECT title FROM books WHERE year >= :i(y) ORDER BY year DESC"]

   The text is read here, at compile time on the host, and replaced by the
   expression that builds the statement with the functions of Sql (a value of
   type Sql.stmt): the C64 program does not contain any parser.

   Statements:
     CREATE TABLE t (c INT, d CHAR(20), ...)
     CREATE [UNIQUE] INDEX ON t (c, ...)
     DROP TABLE t
     INSERT INTO t VALUES (v, ...)
     SELECT * | item, ... FROM t [JOIN u ON a = b] [WHERE cond]
            [ORDER BY col [ASC|DESC]] [LIMIT n]
       item: col | COUNT( * ) | SUM(col) | MIN(col) | MAX(col)
     UPDATE t SET c = expr, ... [WHERE cond]
     DELETE FROM t [WHERE cond]
     BEGIN | COMMIT | ROLLBACK
   Expressions: integers, 'strings', columns (c or t.c), + and -.
   Conditions: = <> < <= > >=, LIKE 'pattern', AND, OR, NOT, parentheses.
   Keywords are not case sensitive; names are.

   Values computed by the program: :i(e) is an int expression e, :s(e) a
   string expression e, :v(e) an expression e of type Table.value; they stand
   for a literal (:i or :s also for the number after LIMIT and the pattern of
   LIKE respectively). *)

open Parsetree
open Ast_mapper

exception Error of int * string        (* position in the text, message *)
let err pos s = raise (Error (pos, s))

(* ------------------------------ lexer ------------------------------ *)
type tok =
  | Id of string
  | Num of int
  | Str of string
  | Sym of string
  | Ph of char * string                 (* :i(...) :s(...) :v(...) *)
  | Eof

let up = String.uppercase_ascii
let is_letter c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c = '_'
let is_digit c = c >= '0' && c <= '9'

let lex s =
  let n = String.length s in
  let toks = ref [] in
  let add p t = toks := (p, t) :: !toks in
  let i = ref 0 in
  while !i < n do
    let c = s.[!i] in
    let p = !i in
    if c = ' ' || c = '\t' || c = '\r' || c = '\n' then incr i
    else if is_letter c then begin
      let j = ref !i in
      while !j < n && (is_letter s.[!j] || is_digit s.[!j]) do incr j done;
      add p (Id (String.sub s !i (!j - !i))); i := !j
    end else if is_digit c then begin
      let j = ref !i and v = ref 0 in
      while !j < n && is_digit s.[!j] do
        v := !v * 10 + (Char.code s.[!j] - 48);
        if !v > 16384 then err p "number out of range";
        incr j
      done;
      add p (Num !v); i := !j
    end else if c = '\'' then begin
      let b = Buffer.create 16 in
      let j = ref (!i + 1) and fin = ref false in
      while not !fin do
        if !j >= n then err p "unterminated string"
        else if s.[!j] = '\'' then
          (if !j + 1 < n && s.[!j + 1] = '\'' then (Buffer.add_char b '\''; j := !j + 2)
           else (fin := true; incr j))
        else (Buffer.add_char b s.[!j]; incr j)
      done;
      add p (Str (Buffer.contents b)); i := !j
    end else if c = ':' && !i + 2 < n && (s.[!i + 1] = 'i' || s.[!i + 1] = 's' || s.[!i + 1] = 'v')
                && s.[!i + 2] = '(' then begin
      (* the text of an OCaml expression, up to the matching parenthesis *)
      let kind = s.[!i + 1] in
      let depth = ref 1 and j = ref (!i + 3) in
      while !depth > 0 do
        if !j >= n then err p "unterminated :x(...)";
        (match s.[!j] with
         | '(' -> incr depth
         | ')' -> decr depth
         | '"' ->                          (* skip an OCaml string *)
           incr j;
           while !j < n && s.[!j] <> '"' do (if s.[!j] = '\\' then incr j); incr j done
         | _ -> ());
        incr j
      done;
      add p (Ph (kind, String.sub s (!i + 3) (!j - !i - 4))); i := !j
    end else if (c = '<' || c = '>') && !i + 1 < n
                && (s.[!i + 1] = '=' || (c = '<' && s.[!i + 1] = '>')) then begin
      add p (Sym (String.sub s !i 2)); i := !i + 2
    end else begin
      (match c with
       | '(' | ')' | ',' | '*' | '=' | '<' | '>' | '.' | '+' | '-' | ';' ->
         add p (Sym (String.make 1 c))
       | _ -> err p (Printf.sprintf "unexpected character '%c'" c));
      incr i
    end
  done;
  add n Eof;
  List.rev !toks

(* ------------------------------ parser ------------------------------ *)
(* Each function returns the text of the OCaml expression that it stands for. *)
let toks = ref []
let peek () = match !toks with (_, t) :: _ -> t | [] -> Eof
let pos () = match !toks with (p, _) :: _ -> p | [] -> 0
let next () = match !toks with (_, t) :: r -> toks := r; t | [] -> Eof
let kw s = match peek () with Id k when up k = s -> ignore (next ()); true | _ -> false
let expect_kw s = if not (kw s) then err (pos ()) ("expected " ^ s)
let sym s = match peek () with Sym k when k = s -> ignore (next ()); true | _ -> false
let expect_sym s = if not (sym s) then err (pos ()) ("expected '" ^ s ^ "'")
let ident () = match next () with Id s -> s | _ -> err (pos ()) "name expected"
let q = Printf.sprintf "%S"

(* a column: (table option, name) *)
let colref () =
  let a = ident () in
  if sym "." then (let b = ident () in (Some a, b)) else (None, a)
(* The statements are built with the constructors and the records of Sql, not
   with its functions ([Sql.select ?where ...]): the code of the program is
   smaller (no call, no optional argument; the constant parts become static
   data) and the functions are not linked if nothing else uses them.  The
   values are the same ones that the functions build. *)
let col_code (t, c) =
  match t with
  | Some t -> Printf.sprintf "({ Sql.table = Some %s; Sql.column = %s } : Sql.cref)" (q t) (q c)
  | None -> Printf.sprintf "({ Sql.table = None; Sql.column = %s } : Sql.cref)" (q c)

(* an expression: its Sql.expr code, and its Table.value code when it is a
   literal *)
type e = { code : string; lit : string option }
let lit v = { code = Printf.sprintf "(Sql.Lit (%s))" v; lit = Some v }
let int_lit n = lit (Printf.sprintf "Table.I (%d)" n)

let rec primary () =
  let p = pos () in
  match next () with
  | Num n -> if n > 16383 then err p "number out of range" else int_lit n
  | Str s -> lit (Printf.sprintf "Table.S %s" (q s))
  | Ph ('i', e) -> lit (Printf.sprintf "Table.I (%s)" e)
  | Ph ('s', e) -> lit (Printf.sprintf "Table.S (%s)" e)
  | Ph (_, e) -> lit (Printf.sprintf "(%s)" e)
  | Sym "-" ->
    (match next () with
     | Num n -> int_lit (- n)
     | _ -> err p "number expected")
  | Sym "(" -> let e = expr () in expect_sym ")"; e
  | Id s ->
    toks := (p, Id s) :: !toks;
    { code = Printf.sprintf "(Sql.Col %s)" (col_code (colref ())); lit = None }
  | _ -> err p "expression expected"
and expr () =
  let e = ref (primary ()) in
  let go = ref true in
  while !go do
    if sym "+" then
      (let b = primary () in e := { code = Printf.sprintf "(Sql.Add (%s, %s))" !e.code b.code; lit = None })
    else if sym "-" then
      (let b = primary () in e := { code = Printf.sprintf "(Sql.Sub (%s, %s))" !e.code b.code; lit = None })
    else go := false
  done;
  !e

let rec cond_or () =
  let c = ref (cond_and ()) in
  while kw "OR" do c := Printf.sprintf "(Sql.Or (%s, %s))" !c (cond_and ()) done;
  !c
and cond_and () =
  let c = ref (cond_not ()) in
  while kw "AND" do c := Printf.sprintf "(Sql.And (%s, %s))" !c (cond_not ()) done;
  !c
and cond_not () =
  if kw "NOT" then Printf.sprintf "(Sql.Not %s)" (cond_not ()) else cond_atom ()
and cond_atom () =
  (* a parenthesis may open a condition or an expression: try the condition *)
  let saved = !toks in
  if sym "(" then begin
    match (try Some (let c = cond_or () in expect_sym ")"; c) with Error _ -> None) with
    | Some c -> c
    | None -> toks := saved; cmp ()
  end else cmp ()
and cmp () =
  let a = expr () in
  if kw "LIKE" then
    let p = pos () in
    (match next () with
     | Str s -> Printf.sprintf "(Sql.Like (%s, %s))" a.code (q s)
     | Ph ('s', e) | Ph ('v', e) -> Printf.sprintf "(Sql.Like (%s, %s))" a.code e
     | _ -> err p "string expected")
  else begin
    let p = pos () in
    let op = match next () with
      | Sym "=" -> "Eq" | Sym "<>" -> "Ne" | Sym "<" -> "Lt"
      | Sym "<=" -> "Le" | Sym ">" -> "Gt" | Sym ">=" -> "Ge"
      | _ -> err p "comparison expected" in
    Printf.sprintf "(Sql.Cmp (Sql.%s, %s, %s))" op a.code (expr ()).code
  end

let parse_type () =
  let p = pos () in
  match up (ident ()) with
  | "INT" | "INTEGER" -> "Table.Int"
  | "CHAR" | "VARCHAR" ->
    expect_sym "(";
    let n = (match next () with Num n -> n | _ -> err p "length expected") in
    expect_sym ")"; Printf.sprintf "(Table.Char %d)" n
  | _ -> err p "type expected (INT, CHAR(n))"

let rec list_of f =
  let x = f () in
  if sym "," then x :: list_of f else [x]
let lst l = "[" ^ String.concat "; " l ^ "]"
let opt = function None -> "None" | Some c -> Printf.sprintf "(Some %s)" c
let where () = if kw "WHERE" then Some (cond_or ()) else None

let parse_stmt () =
  let st =
    if kw "CREATE" then begin
      if kw "TABLE" then begin
        let n = ident () in
        expect_sym "(";
        let cols = list_of (fun () ->
            let c = ident () in
            Printf.sprintf "(%s, %s)" (q c) (parse_type ())) in
        expect_sym ")";
        Printf.sprintf "Sql.Create_table { table = %s; columns = %s }" (q n) (lst cols)
      end else begin
        let u = kw "UNIQUE" in
        expect_kw "INDEX"; expect_kw "ON";
        let n = ident () in
        expect_sym "(";
        let cs = list_of (fun () -> q (ident ())) in
        expect_sym ")";
        Printf.sprintf "Sql.Create_index { table = %s; unique = %b; columns = %s }" (q n) u (lst cs)
      end
    end else if kw "DROP" then
      (expect_kw "TABLE"; Printf.sprintf "Sql.Drop_table { table = %s }" (q (ident ())))
    else if kw "INSERT" then begin
      expect_kw "INTO";
      let n = ident () in
      expect_kw "VALUES"; expect_sym "(";
      let vs = list_of (fun () ->
          let p = pos () in
          match (expr ()).lit with Some v -> v | None -> err p "value expected") in
      expect_sym ")";
      Printf.sprintf "Sql.Insert { table = %s; row = %s }" (q n) (lst vs)
    end else if kw "SELECT" then begin
      let last = ref (0, "") in         (* position and name of the last column *)
      let item () =
        last := (0, "");
        if sym "*" then "Sql.All"
        else match peek () with
          | Id f when (match up f with "COUNT" | "SUM" | "MIN" | "MAX" -> true | _ -> false)
                      && (match !toks with _ :: (_, Sym "(") :: _ -> true | _ -> false) ->
            ignore (next ()); expect_sym "(";
            let a = if sym "*" then None else Some (colref ()) in
            expect_sym ")";
            (match up f, a with
             | "COUNT", _ -> "(Sql.Agg Sql.Count)"
             | "SUM", Some c -> Printf.sprintf "(Sql.Agg (Sql.Sum %s))" (col_code c)
             | "MIN", Some c -> Printf.sprintf "(Sql.Agg (Sql.Min %s))" (col_code c)
             | "MAX", Some c -> Printf.sprintf "(Sql.Agg (Sql.Max %s))" (col_code c)
             | _ -> err (pos ()) "column expected")
          | _ ->
            let p = pos () in
            let (t, c) = colref () in
            last := (p, c);
            Printf.sprintf "(Sql.Field %s)" (col_code (t, c)) in
      let items = list_of item in
      if not (kw "FROM") then begin
        let (p, c) = !last in
        if c = "" then err (pos ()) "expected FROM"
        else err (if up c = "FROM" then p else pos ())
            (Printf.sprintf "expected FROM after column '%s'" c)
      end;
      let from = ident () in
      let join =
        if kw "JOIN" then begin
          let u = ident () in
          expect_kw "ON";
          let a = colref () in
          expect_sym "=";
          let b = colref () in
          Some (Printf.sprintf "({ Sql.table = %s; Sql.left = %s; Sql.right = %s } : Sql.join)" (q u) (col_code a) (col_code b))
        end else None in
      let w = where () in
      let order =
        if kw "ORDER" then begin
          expect_kw "BY";
          let c = col_code (colref ()) in
          let d = kw "DESC" in
          if not d then ignore (kw "ASC");
          Some (Printf.sprintf "({ Sql.column = %s; Sql.descending = %b } : Sql.order)" c d)
        end else None in
      let limit =
        if kw "LIMIT" then begin
          let p = pos () in
          match next () with
          | Num n when n <= 16383 -> Some (string_of_int n)
          | Ph ('i', e) -> Some (Printf.sprintf "(%s)" e)
          | _ -> err p "number expected"
        end else None in
      Printf.sprintf "Sql.Select ({ Sql.items = %s; Sql.table = %s; Sql.join = %s; Sql.where = %s; Sql.order = %s; Sql.limit = %s } : Sql.select)"
        (lst items) (q from) (opt join) (opt w) (opt order) (opt limit)
    end else if kw "UPDATE" then begin
      let n = ident () in
      expect_kw "SET";
      let sets = list_of (fun () ->
          let c = ident () in
          expect_sym "=";
          Printf.sprintf "(%s, %s)" (q c) (expr ()).code) in
      let w = where () in
      Printf.sprintf "Sql.Update { table = %s; set = %s; where = %s }" (q n) (lst sets) (opt w)
    end else if kw "DELETE" then begin
      expect_kw "FROM";
      let n = ident () in
      let w = where () in
      Printf.sprintf "Sql.Delete { table = %s; where = %s }" (q n) (opt w)
    end else if kw "BEGIN" then "Sql.Begin"
    else if kw "COMMIT" then "Sql.Commit"
    else if kw "ROLLBACK" || kw "ABORT" then "Sql.Rollback"
    else err (pos ()) "unknown statement" in
  ignore (sym ";");
  if peek () <> Eof then err (pos ()) "unexpected text at the end";
  st

(* the OCaml source text of the statement, or Error *)
let translate text =
  toks := lex text;
  parse_stmt ()

(* ------------------------------ mapper ------------------------------ *)
let expr_rewriter mapper e = match e.pexp_desc with
  | Pexp_extension
      ({ txt = "sql"; _ },
       PStr [{ pstr_desc =
                 Pstr_eval ({ pexp_desc = Pexp_constant (Pconst_string (text, _, _));
                              pexp_loc = sloc; _ }, _); _ }]) ->
    let loc = e.pexp_loc in
    let code =
      try translate text
      with Error (p, msg) ->
        Location.raise_errorf ~loc:sloc "[%%sql] at character %d: %s" p msg in
    let lexbuf = Lexing.from_string code in
    Location.init lexbuf sloc.Location.loc_start.Lexing.pos_fname;
    lexbuf.Lexing.lex_curr_p <- sloc.Location.loc_start;
    let parsed = try Parse.expression lexbuf
      with Syntaxerr.Error _ | Lexer.Error _ ->
        Location.raise_errorf ~loc:sloc "[%%sql]: an OCaml expression in :i(...), :s(...) or :v(...) is not valid" in
    { parsed with pexp_loc = loc; pexp_attributes = e.pexp_attributes }
  | _ -> default_mapper.expr mapper e

let mapper = { default_mapper with expr = expr_rewriter }
