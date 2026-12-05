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

(** Relational queries on {!Table} as an OCaml data type: the abstract syntax
    of SQL (no text, no parser). Names are case sensitive.

    The statements can also be written in SQL, inside the program, with the
    preprocessor [bcamlppx]: [[%sql "SELECT title FROM books WHERE year >=
    :i(y)"]] is translated at compile time into the calls of this module
    (the program has no parser); [:i(e)], [:s(e)] and [:v(e)] insert an [int],
    a [string] or a {!Table.value} computed by the program. Syntax: see the
    notes of the preprocessor (CAVEATS-LIMITATIONS-NOTES.md).

    A data base lives on a disk image mounted in a drive (D64 or D81); it is
    used by one program at a time, one transaction at a time. Each call of
    {!exec} is one statement.

    {b Limits of the implementation}
    - Values: no NULL. [Int] is a 15-bit integer (-16384..16383); [Char n] is
      a string of 1..60 characters, padded with spaces on disk (trailing
      spaces are lost). Sums are not checked for overflow.
    - Names of tables and columns: 1..8 characters. A table has at most 16
      columns and rows of at most 200 bytes (fixed length: a row takes the
      same space whatever its content). At most 24 tables per data base.
    - Indexes: at most 10 per table, on 1..3 columns, with keys of at most 40
      bytes; unique or not.
    - Queries: one table, or the join of two tables on one equality; no
      GROUP BY, HAVING, DISTINCT, subqueries, outer joins or views. An
      aggregate select cannot also give plain columns. Expressions are
      [+], [-] on integers, columns and literals; [LIKE] on strings.
    - Order: an ascending order on one table can use an index; any other is
      sorted in a temporary B+-tree on the disk (see {!exec}).
    - Transactions: no concurrency, no nesting. A transaction can change at
      most about 100 pages of 256 bytes (the journal): a larger one is
      rolled back and raises {!Error} ("transaction too large"). The pager
      keeps only 3 pages in memory, so every access goes to the disk.
    - Size: 664 pages of 256 bytes on a D64 (about 560 for the data, about
      140 KB), 3120 on a D81.

    {[
      let db = Sql.format ~kind:Pager.D64 () in
      ignore (Sql.exec db ~f:(fun _ _ -> ())
        (Sql.insert ~table:"books" ~row:[I 1; S "Il nome della rosa"]));
      ignore (Sql.exec db ~f:(fun _ row -> print_row row)
        (Sql.select ~table:"books" ~where:Sql.Q.(col "id" = i 1) ()))
    ]} *)

open Table

type t
(** An open data base. *)

exception Error of string
(** Any error of the data base: a wrong statement (unknown table or column,
    type mismatch, duplicate key in a unique index, a limit exceeded, ...) or
    a disk error (the text begins with ["disk: "]). The statement that raised
    it has been rolled back. *)

type cref = Sql_ast.cref = { table : string option; column : string }
(** column, optionally qualified by the table name *)

val col : ?table:string -> string -> cref
(** [col ~table "name"] is the column [name] of [table]; without [~table] the
    column is looked for in all the tables of the query, and it is an error if
    two have it ("ambiguous column"). *)

type expr = Sql_ast.expr =
  | Col of cref                    (** the value of a column in the current row *)
  | Lit of value                   (** a constant *)
  | Add of expr * expr             (** integers only *)
  | Sub of expr * expr             (** integers only *)

type cmp = Sql_ast.cmp = Eq | Ne | Lt | Le | Gt | Ge
(** Strings are compared by their characters, integers as numbers; comparing
    an integer with a string is an error. *)

type cond = Sql_ast.cond =
  | Cmp of cmp * expr * expr
  | Like of expr * string          (** [%] any string, [_] any character *)
  | And of cond * cond
  | Or of cond * cond
  | Not of cond

type agg = Sql_ast.agg = Count | Sum of cref | Min of cref | Max of cref
(** [Count] counts the rows; [Sum] works on integer columns only; [Min] and
    [Max] on any column. With no row selected an aggregate is 0. *)

type item = Sql_ast.item = All | Field of cref | Agg of agg
(** An element of the select list: all the columns (those of the first table,
    then those of the joined one), one column, or an aggregate. *)

type join = { table : string; left : cref; right : cref }
(** [JOIN table ON left = right] *)

type order = { column : cref; descending : bool }
(** [ORDER BY column], ascending or descending; one column only. *)

type select = {
  items : item list;
  table : string;               (** the (first) table *)
  join : join option;
  where : cond option;
  order : order option;
  limit : int option }          (** at most this number of rows (not for aggregates) *)

type stmt =
  | Create_table of { table : string; columns : col list }
  | Create_index of { table : string; unique : bool; columns : string list }
      (** the rows already present are indexed *)
  | Drop_table of { table : string }
  | Insert of { table : string; row : value list }
      (** one value per column, in the order of the table *)
  | Select of select
  | Update of { table : string; set : (string * expr) list; where : cond option }
      (** [set] gives the new value of some columns; an expression can use the
          old values of the row *)
  | Delete of { table : string; where : cond option }
  | Begin | Commit | Rollback
      (** explicit transaction: statements between [Begin] and [Commit] (or
          [Rollback]) are one unit *)

(** {2 Building the tree}
    Functions with labelled arguments that give the statement. *)

val create_table : table:string -> columns:col list -> stmt
(** [Create_table]; the columns are [(name, Int)] or [(name, Char n)]. *)

val create_index : ?unique:bool -> table:string -> columns:string list -> unit -> stmt
(** [Create_index]; [unique] defaults to [false]. *)

val drop_table : table:string -> stmt
(** [Drop_table]: the table and its indexes disappear. *)

val insert : table:string -> row:value list -> stmt
(** [Insert] one row. *)

val select : ?items:item list -> ?join:join -> ?where:cond -> ?order:order ->
  ?limit:int -> table:string -> unit -> stmt
(** [Select]. [items] defaults to [[All]]; without [where] every row is read. *)

val update : table:string -> set:(string * expr) list -> ?where:cond -> unit -> stmt
(** [Update] the rows that satisfy [where] (all without it). *)

val delete : table:string -> ?where:cond -> unit -> stmt
(** [Delete] the rows that satisfy [where] (all without it). *)

val join : table:string -> left:cref -> right:cref -> join
(** The join record for [~join] of {!select}. *)

val asc : cref -> order
(** Ascending order on a column. *)

val desc : cref -> order
(** Descending order on a column. *)

(** Operators on expressions and conditions; open it locally:
    [Sql.Q.(col "year" >= i 1920 && col "author" = s "Eco")]. Inside the
    parentheses [=], [<], [&&], [||], [not] are those of the conditions. *)
module Q = Sql_q

val format : ?dev:int -> kind:Pager.kind -> unit -> t
(** Initializes a new data base on the disk in the drive [dev] (erases the
    disk). *)

val open_ : ?dev:int -> kind:Pager.kind -> unit -> t
(** Opens the data base of the disk in the drive [dev] (default: the current
    device of {!C64.Disk}); {!Error} if the disk is not a data base. If a
    transaction was interrupted (power off, reset) the changes of the
    journal are undone. *)

val close : t -> unit
(** Closes the data base. An open transaction is rolled back. *)

val exec : t -> stmt -> f:(string list -> value array -> unit) -> int
(** [exec db stmt ~f] runs a statement. For a [Select], [f cols row] is called
    for each row of the result; an aggregate select gives one row. The result
    is the number of rows selected, or changed by Insert, Update and Delete.
    The access path is chosen by the optimizer: an index for the equalities
    of the condition (and for the inner table of a join), the index of the
    order column, else a scan; for a join the cheaper of the two orders of
    the tables is chosen, using the conditions on one table only to restrict
    it. An order that the indexes do not give (descending, on a join, on any
    column) is sorted in a temporary B+-tree on the disk: its pages count in
    the journal of the transaction (about 100 pages), so the number of rows
    that can be sorted depends on the size of the keys (in the order of a
    thousand with short keys). Without [Begin] each statement is a transaction; an error rolls it
    back (the one in progress too) and raises {!Error}. *)
