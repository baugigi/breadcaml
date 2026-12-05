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

(** B+-tree on the pages of a {!Pager}: unique fixed-length keys (compared
    byte by byte) with fixed-length values. The data are in the leaves, that
    are linked in key order. All the changes need an open transaction of the
    pager. *)

type t

exception Duplicate

val create : Pager.t -> klen:int -> vlen:int -> int
(** Creates an empty tree and returns the page that identifies it (to keep in
    the catalog). [klen + vlen <= 100]. *)

val open_ : Pager.t -> header:int -> t

val klen : t -> int
val vlen : t -> int

val find : t -> key:string -> string option

val insert : t -> key:string -> value:string -> unit
(** Raises {!Duplicate} if the key is present. *)

val replace : t -> key:string -> value:string -> unit
(** Changes the value of a key that is present (raises [Not_found] if not). *)

val delete : t -> key:string -> bool
(** [false] if the key was not present. *)

val iter_from : t -> from:string -> f:(string -> string -> bool) -> unit
(** [iter_from t k f]: calls [f key value] for the keys [>= k] in ascending
    order, while [f] returns [true]. *)

val first : t -> (string * string) option
val count : t -> int
(** Number of keys (it scans the leaves). *)

val destroy : t -> unit
(** Frees all the pages of the tree, header included. *)

val check : t -> bool
(** Verifies the structure (order of the keys, fill, links): for the tests. *)
