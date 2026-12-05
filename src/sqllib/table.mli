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

(** Tables of fixed-length rows in heap pages, with unique and non-unique
    indexes (B+-trees), and the catalog. All the changes need an open
    transaction of the pager. Columns are never NULL. *)

type ty = Int | Char of int
(** [Int]: 15-bit integer (-16384..16383); [Char n]: string of up to [n]
    characters, [n] in 1..60 (padded with spaces; trailing spaces are lost) *)

type value = I of int | S of string

type col = string * ty
(** name (up to 8 characters) and type *)

type t
type rowid = int * int
(** heap page, slot *)

exception Error of string

val init : Pager.t -> unit
(** Creates the empty catalog in a new data base (page [Pager.root 0]). *)

val tables : Pager.t -> string list

val create : Pager.t -> name:string -> columns:col list -> t
(** At most 16 columns, a row of at most 200 bytes. *)

val open_ : Pager.t -> name:string -> t
(** Raises {!Error} if the table does not exist. *)

val drop : Pager.t -> name:string -> unit

val name : t -> string
val columns : t -> col list
val count : t -> int

val create_index : ?unique:bool -> t -> columns:string list -> unit
(** Index on up to 3 columns (key of at most 40 bytes). The rows already
    present are indexed ([unique] fails with {!Error} if they repeat a
    key). *)

val indexes : t -> (string list * bool) list
(** The indexed columns and whether each index is unique. *)

val insert : t -> row:value array -> rowid
val delete : t -> rowid:rowid -> unit
val update : t -> rowid:rowid -> row:value array -> unit
val get : t -> rowid:rowid -> value array

val scan : t -> f:(rowid -> value array -> bool) -> unit
(** All the rows, in storage order, while the function returns [true]. *)

val lookup : t -> columns:string list -> values:value list -> f:(rowid -> value array -> bool) -> unit
(** The rows whose columns (exactly those of an index) have the values given,
    through the index. Raises {!Error} if there is no such index. *)

val range : t -> columns:string list -> values:value list -> f:(rowid -> value array -> bool) -> unit
(** The rows in ascending order of the indexed columns, from the first whose
    key is [>=] the values given (a prefix of the index columns is enough:
    the rest is taken as the smallest). *)

val sort_key : ty -> value -> string
(** The value as bytes that compare like the values (for sorting). *)

val index_for : t -> columns:string list -> bool
(** Is there an index whose first columns are those given. *)
