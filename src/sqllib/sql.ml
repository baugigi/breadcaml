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

open Table

exception Error of string
let err s = raise (Error s)

type t = { pg : Pager.t; mutable explicit : bool }

type cref = Sql_ast.cref = { table : string option; column : string }
(** column, optionally qualified by the table name *)

let col ?table column = { table; column }

type expr = Sql_ast.expr =
  | Col of cref
  | Lit of value
  | Add of expr * expr
  | Sub of expr * expr

type cmp = Sql_ast.cmp = Eq | Ne | Lt | Le | Gt | Ge

type cond = Sql_ast.cond =
  | Cmp of cmp * expr * expr
  | Like of expr * string          (* % any string, _ any character *)
  | And of cond * cond
  | Or of cond * cond
  | Not of cond

type agg = Sql_ast.agg = Count | Sum of cref | Min of cref | Max of cref
type item = Sql_ast.item = All | Field of cref | Agg of agg

type join = { table : string; left : cref; right : cref }     (* JOIN table ON left = right *)
type order = { column : cref; descending : bool }

type select = {
  items : item list;
  table : string;
  join : join option;
  where : cond option;
  order : order option;
  limit : int option }

type stmt =
  | Create_table of { table : string; columns : col list }
  | Create_index of { table : string; unique : bool; columns : string list }
  | Drop_table of { table : string }
  | Insert of { table : string; row : value list }
  | Select of select
  | Update of { table : string; set : (string * expr) list; where : cond option }
  | Delete of { table : string; where : cond option }
  | Begin | Commit | Rollback

(* ------------------------------ evaluation ------------------------------ *)
(* a row of the query: the tables (alias = name) with their current rows *)
type src = { tn : string; tb : Table.t; mutable row : value array; mutable rid : rowid }

(* an item of the output of a SELECT: a column of a source, or an aggregate.
   An ordinary variant and not a polymorphic one: matching on polymorphic
   variants compares the 16-bit hash of the tag, which costs about 120 bytes
   of code in [do_select] *)
type out_item = OC of string * src * int | OA of agg

let mk_src pg n = { tn = n; tb = Table.open_ pg ~name:n; row = [||]; rid = (0, 0) }

let find_col srcs { table = tq; column = cn } =
  let found = ref None in
  List.iter (fun s ->
      if tq = None || tq = Some s.tn then
        List.iteri (fun i (n, _) ->
            if n = cn then begin
              if !found <> None then err ("ambiguous column " ^ cn);
              found := Some (s, i)
            end) (Table.columns s.tb)) srcs;
  match !found with Some r -> r | None -> err ("no column " ^ cn)

let rec ev srcs = function
  | Lit v -> v
  | Col r -> let (s, i) = find_col srcs r in s.row.(i)
  | Add (a, b) | Sub (a, b) as e ->
    (match ev srcs a, ev srcs b with
     | I x, I y -> I (match e with Add _ -> x + y | _ -> x - y)
     | _ -> err "arithmetic on strings")

let compare_v a b =
  match a, b with
  | I x, I y -> compare x y
  | S x, S y -> compare x y
  | _ -> err "comparing an integer with a string"

(* LIKE: % any string, _ any character *)
let like s p =
  let ls = String.length s and lp = String.length p in
  let rec m i j =
    if j = lp then i = ls
    else if p.[j] = '%' then (let rec any k = k <= ls && (m k (j + 1) || any (k + 1)) in any i)
    else i < ls && (p.[j] = '_' || p.[j] = s.[i]) && m (i + 1) (j + 1) in
  m 0 0

let rec test srcs = function
  | Cmp (o, a, b) ->
    let c = compare_v (ev srcs a) (ev srcs b) in
    (match o with
     | Eq -> c = 0 | Ne -> c <> 0 | Lt -> c < 0 | Le -> c <= 0
     | Gt -> c > 0 | Ge -> c >= 0)
  | Like (a, p) -> (match ev srcs a with S s -> like s p | _ -> err "LIKE needs a string")
  | And (a, b) -> test srcs a && test srcs b
  | Or (a, b) -> test srcs a || test srcs b
  | Not a -> not (test srcs a)

let rec conjuncts = function
  | And (a, b) -> conjuncts a @ conjuncts b
  | c -> [c]

(* ------------------------------ access paths ------------------------------ *)
(* the rows of [s] that can satisfy [where] (other tables' columns already
   bound in [srcs]): through an index when the conditions allow, else scan *)
let refers_only_to s srcs_bound e =
  (* the expression uses columns of [s] only through literals: true if it does
     not mention [s] *)
  let rec go = function
    | Lit _ -> true
    | Col r ->
      (try let (x, _) = find_col srcs_bound r in x != s with Error _ -> false)
    | Add (a, b) | Sub (a, b) -> go a && go b in
  go e

let col_of_src s = function
  | Col { table = t; column = c } ->
    if (t = None || t = Some s.tn) && List.mem_assoc c (Table.columns s.tb)
    then Some c else None
  | _ -> None

(* how to read [s] given [where] and the sources already positioned: the
   equalities  col = expr  (expr independent of [s]) and the index covering the
   longest prefix of them *)
let plan s bound where =
  let cs = match where with Some w -> conjuncts w | None -> [] in
  (* List.concat_map with lists of 0 or 1 element instead of List.filter_map,
     List.find with an exception instead of List.find_opt, List.partition as
     two concat_map, List.for_all on pairs instead of List.for_all2: same
     results and same order, but these functions have no other use in the
     library, while List.concat_map is used anyway; about -190 bytes *)
  let eqs = List.concat_map (fun x -> match x with
      | Cmp (Eq, a, b) ->
        (match col_of_src s a with
         | Some c when refers_only_to s bound b -> [(c, b)]
         | _ ->
           (match col_of_src s b with
            | Some c when refers_only_to s bound a -> [(c, a)]
            | _ -> []))
      | _ -> []) cs in
  let idx_cols = List.map fst (Table.indexes s.tb) in
  let best = ref None and bestn = ref 0 in
  List.iter (fun ic ->
      let rec pre l n = match l with
        | c :: r when List.exists (fun (e, _) -> e = c) eqs -> pre r (n + 1)
        | _ -> n in
      let n = pre ic 0 in
      if n > !bestn then (best := Some ic; bestn := n)) idx_cols;
  (eqs, idx_cols, !best, !bestn)

(* rows to read from [s]: 1 for a whole unique key, else a guess *)
let estimate s bound where =
  let n = Table.count s.tb in
  let (_, _, best, k) = plan s bound where in
  match best with
  | None -> n
  | Some ic ->
    if k = List.length ic && List.mem (ic, true) (Table.indexes s.tb) then 1
    else max 1 (n / 8)

(* iterate the rows of [s]; [bound] are the sources already positioned *)
let iter_rows s bound where order_col (f : unit -> bool) =
  let srcs = s :: bound in
  let (eqs, idx_cols, best, bestn) = plan s bound where in
  let wrap g rid row = s.row <- row; s.rid <- rid;
    if (match where with Some w -> test srcs w | None -> true) then g () else true in
  match best with
  | Some ic ->
    let k = bestn in
    let cols = List.filteri (fun i _ -> i < k) ic in
    let cvs = List.map (fun c ->
        let (_, e) = List.find (fun (e, _) -> e = c) eqs in
        (c, ev bound e)) cols in
    let vals = List.map snd cvs in
    (* lookup works on the exact columns of an index: use range + prefix test *)
    let ok_prefix row =
      List.for_all (fun (c, v) ->
          let i = ref 0 in
          List.iteri (fun j (n, _) -> if n = c then i := j) (Table.columns s.tb);
          compare_v row.(!i) v = 0) cvs in
    Table.range s.tb ~columns:ic ~values:vals ~f:(fun rid row ->
        if ok_prefix row then wrap f rid row else false)
  | None ->
    (* order by an indexed column: walk the index *)
    let ordered = match order_col with
      | Some oc -> (try Some (List.find (fun ic -> (List.hd ic) = oc) idx_cols) with Not_found -> None)
      | None -> None in
    (match ordered with
     | Some ic -> Table.range s.tb ~columns:ic ~values:[] ~f:(fun rid row -> wrap f rid row)
     | None -> Table.scan s.tb ~f:(fun rid row -> wrap f rid row))

(* ------------------------------ statements ------------------------------ *)
let agg_name = function
  | Count -> "COUNT" | Sum _ -> "SUM" | Min _ -> "MIN" | Max _ -> "MAX"

let do_select db sel (out : string list -> value array -> unit) =
  let s1 = mk_src db.pg sel.table in
  let s2 = match sel.join with
    | Some { table = u } -> Some (mk_src db.pg u)
    | None -> None in
  let all = match s2 with Some s -> [s; s1] | None -> [s1] in
  let pos r = find_col all r in
  (* output: OC (name, source, column) or OA aggregate *)
  let items = List.concat_map (function
      | All -> List.concat_map (fun s ->
          List.mapi (fun i (n, _) -> OC (n, s, i)) (Table.columns s.tb)) (List.rev all)
      | Field r -> let (s, i) = pos r in [OC (r.column, s, i)]
      | Agg a -> [OA a]) sel.items in
  let names = List.map (function OC (n, _, _) -> n | OA a -> agg_name a) items in
  let has_agg = List.exists (function OA _ -> true | _ -> false) items in
  if has_agg && List.exists (function OC _ -> true | _ -> false) items then
    err "columns and aggregates cannot be mixed";
  let acc = List.map (function
      | OA a -> (a, ref None, (match a with Count -> None | Sum r | Min r | Max r -> Some (pos r)))
      | OC _ -> (Count, ref None, None)) items in
  let count = ref 0 in
  let emit () =
    if has_agg then begin
      List.iter (fun (a, r, c) ->
          match a, c with
          | Count, _ -> r := Some (I (match !r with Some (I n) -> n + 1 | _ -> 1))
          | _, Some (s, i) ->
            let v = s.row.(i) in
            r := Some (match a, !r with
                | _, None -> v
                | Sum _, Some (I x) -> (match v with I y -> I (x + y) | _ -> err "SUM of strings")
                | Min _, Some x -> if compare_v v x < 0 then v else x
                | Max _, Some x -> if compare_v v x > 0 then v else x
                | _ -> err "bad aggregate")
          | _ -> ()) acc;
      true
    end else begin
      out names (Array.of_list (List.map (function
          | OC (_, s, i) -> s.row.(i) | OA _ -> I 0) items));
      incr count;
      (match sel.limit with Some l -> !count < l | None -> true)
    end in
  (* ORDER BY: an ascending order on one table is read from an index starting
     with the column, if there is one; any other order goes through a
     temporary B+-tree on the disk *)
  let sort = match sel.order with
    | Some { column = cr; descending } when not has_agg ->
      let (os, oi) = find_col all cr in
      let indexed = s2 = None && not descending && os == s1 &&
        List.exists (fun (ic, _) -> List.hd ic = fst (List.nth (Table.columns s1.tb) oi))
          (Table.indexes s1.tb) in
      if indexed then None else Some (os, oi, descending)
    | _ -> None in
  let order_col = match sel.order with
    | Some { column = cr } when sort = None && not has_agg ->
      Some (fst (List.nth (Table.columns s1.tb) (snd (find_col [s1] cr))))
    | _ -> None in
  let produce g =
    match sel.join, s2 with
    | Some { left = a; right = b }, Some other ->
      (* conditions that mention one table only are applied when that table is
         read; the others (and the join condition) when the inner is read.
         The outer table is the one that gives the cheaper plan. *)
      let jc = Cmp (Eq, Col a, Col b) in
      let rec srcs_e = function
        | Lit _ -> []
        | Col r -> [fst (find_col all r)]
        | Add (x, y) | Sub (x, y) -> srcs_e x @ srcs_e y in
      let rec srcs_c = function
        | Cmp (_, x, y) -> srcs_e x @ srcs_e y
        | Like (x, _) -> srcs_e x
        | And (x, y) | Or (x, y) -> srcs_c x @ srcs_c y
        | Not x -> srcs_c x in
      let cs = match sel.where with Some w -> conjuncts w | None -> [] in
      let conj l = match l with
        | [] -> None
        | x :: r -> Some (List.fold_left (fun acc c -> And (acc, c)) x r) in
      let split o =
        let is_mine c = List.for_all (fun x -> x == o) (srcs_c c) in
        let mine = List.concat_map (fun c -> if is_mine c then [c] else []) cs
        and rest = List.concat_map (fun c -> if is_mine c then [] else [c]) cs in
        (conj mine, conj (jc :: rest)) in
      let cost o i =
        let (wo, wi) = split o in
        let eo = estimate o [] wo in
        eo + eo * estimate i [o] wi in
      let (o, i) = if cost other s1 < cost s1 other then (other, s1) else (s1, other) in
      let (wo, wi) = split o in
      let go = ref true in
      iter_rows o [] wo None (fun () ->
          iter_rows i [o] wi None (fun () -> go := g (); !go);
          !go)
    | _ -> iter_rows s1 [] sel.where order_col g in
  (match sort with
   | None -> produce emit
   | Some (os, oi, desc) ->
     let ty = snd (List.nth (Table.columns os.tb) oi) in
     let kw = (match ty with Int -> 2 | Char n -> n) in
     let nsrc = List.length all in
     let bt = Btree.open_ db.pg ~header:(Btree.create db.pg ~klen:(kw + 2) ~vlen:(3 * nsrc)) in
     let seq = ref 0 in
     let rid_s (p, sl) = String.init 3 (fun i ->
         Char.chr (if i = 0 then p land 255 else if i = 1 then p lsr 8 else sl)) in
     let rid_of v o = (Char.code v.[o] lor (Char.code v.[o + 1] lsl 8), Char.code v.[o + 2]) in
     produce (fun () ->
         let k = Table.sort_key ty os.row.(oi) in
         let k = if desc then String.map (fun c -> Char.chr (255 - Char.code c)) k else k in
         let sq = String.init 2 (fun i -> Char.chr (if i = 0 then !seq lsr 8 else !seq land 255)) in
         incr seq;
         Btree.insert bt ~key:(k ^ sq) ~value:(String.concat "" (List.map (fun s -> rid_s s.rid) all));
         true);
     Btree.iter_from bt ~from:(String.make (kw + 2) '\000') ~f:(fun _ v ->
         List.iteri (fun j s ->
             let rid = rid_of v (3 * j) in
             s.rid <- rid; s.row <- Table.get s.tb ~rowid:rid) all;
         emit ());
     Btree.destroy bt);
  if has_agg then begin
    out names (Array.of_list (List.map (fun (_, r, _) ->
        match !r with Some v -> v | None -> I 0) acc));
    1
  end else !count

let collect s w f =
  let l = ref [] in
  iter_rows s [] w None (fun () -> l := f () :: !l; true);
  !l

let do_exec db st out =
  match st with
  | Create_table { table; columns } -> ignore (Table.create db.pg ~name:table ~columns); 0
  | Create_index { table; unique; columns } ->
    Table.create_index ~unique (Table.open_ db.pg ~name:table) ~columns; 0
  | Drop_table { table } -> Table.drop db.pg ~name:table; 0
  | Insert { table; row } ->
    ignore (Table.insert (Table.open_ db.pg ~name:table) ~row:(Array.of_list row)); 1
  | Select sel -> do_select db sel out
  | Update { table = n; set = sets; where = w } ->
    let s = mk_src db.pg n in
    let t = s.tb in
    let cols = Table.columns t in
    let setl = List.map (fun (c, e) ->
        let rec idx i = function
          | [] -> err ("no column " ^ c)
          | (cn, _) :: r -> if cn = c then i else idx (i + 1) r in
        (idx 0 cols, e)) sets in
    (* first the rows, then the changes: the index being walked must not move *)
    let todo = collect s w (fun () -> (s.rid, s.row)) in
    List.iter (fun (rid, old) ->
        s.row <- old;
        let nw = Array.copy old in
        List.iter (fun (i, e) -> nw.(i) <- ev [s] e) setl;
        ignore (Table.update t ~rowid:rid ~row:nw)) todo;
    List.length todo
  | Delete { table = n; where = w } ->
    let s = mk_src db.pg n in
    let todo = collect s w (fun () -> s.rid) in
    List.iter (fun rowid -> Table.delete s.tb ~rowid) todo;
    List.length todo
  | Begin | Commit | Rollback -> 0

(* ---- sugar: building the syntax tree ---- *)
let create_table ~table ~columns = Create_table { table; columns }
let create_index ?(unique = false) ~table ~columns () = Create_index { table; unique; columns }
let drop_table ~table = Drop_table { table }
let insert ~table ~row = Insert { table; row }
let select ?(items = [All]) ?join ?where ?order ?limit ~table () =
  Select { items; table; join; where; order; limit }
let update ~table ~set ?where () = Update { table; set; where }
let delete ~table ?where () = Delete { table; where }
let join ~table ~left ~right = { table; left; right }
let asc column = { column; descending = false }
let desc column = { column; descending = true }

module Q = Sql_q

let format ?dev ~kind () =
  let pg = Pager.format ?dev ~kind () in
  Pager.begin_ pg; Table.init pg; Pager.commit pg;
  { pg; explicit = false }

let open_ ?dev ~kind () = { pg = Pager.open_ ?dev ~kind (); explicit = false }
let close db = (try if db.explicit then Pager.abort db.pg with _ -> ()); Pager.close db.pg

let exec db st ~f:out =
  match st with
  | Begin ->
    if db.explicit then err "transaction already open";
    Pager.begin_ db.pg; db.explicit <- true; 0
  | Commit ->
    if not db.explicit then err "no transaction";
    Pager.commit db.pg; db.explicit <- false; 0
  | Rollback ->
    if not db.explicit then err "no transaction";
    Pager.abort db.pg; db.explicit <- false; 0
  | _ ->
    let auto = not db.explicit in
    if auto then Pager.begin_ db.pg;
    (try
       let r = do_exec db st out in
       if auto then Pager.commit db.pg;
       r
     with e ->
       (try Pager.abort db.pg with _ -> ());
       db.explicit <- false;
       (match e with
        | Table.Error m | Error m -> raise (Error m)
        | Pager.Error m -> raise (Error ("disk: " ^ m))
        | e -> raise e))
