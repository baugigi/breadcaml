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

(** Pages of 256 bytes on the blocks of a D64/D81 disk, with an undo journal
    for atomic transactions (COMMIT / ABORT, recovery after a crash).

    Page 0 is the superblock, page 1 the journal header, pages 2..101 the
    journal slots; the data pages start at {!first_data_page}. The blocks of
    the directory track of the disk are never used. *)

type kind = D64 | D81
type t

exception Error of string

val first_data_page : int

val format : ?dev:int -> kind:kind -> unit -> t
(** Initializes the disk (ERASES the pages) and opens it. *)

val open_ : ?dev:int -> kind:kind -> unit -> t
(** Opens an initialized disk; if a transaction was left open (crash), it is
    undone. *)

val abandon : t -> unit
(** Closes the disk leaving an open transaction as it is (to simulate a
    crash in the tests). *)

val close : t -> unit
(** Ends an open transaction with ABORT and closes the disk. *)

val num_pages : t -> int
(** Total pages (the data pages are [first_data_page .. num_pages - 1]). *)

(** {2 Transactions}
    Only one transaction at a time; at most 100 distinct pages can be
    modified in it. *)

val begin_ : t -> unit
val commit : t -> unit
val abort : t -> unit

(** {2 Pages} *)

val read : t -> page:int -> bytes
(** The 256 bytes of the page. The buffer belongs to the cache: it is valid
    only until the next call of [read], [alloc] or [write]; do not modify it
    (copy it, then {!write} the copy). *)

val write : t -> page:int -> data:bytes -> unit
(** Writes the page (256 bytes), saving its old content in the journal the
    first time in the transaction. Requires an open transaction. *)

val alloc : t -> int
(** A free page, with undefined content; requires an open transaction. *)

val free : t -> page:int -> unit
(** Gives back a page; requires an open transaction. *)

(** {2 Application root}
    Two 16-bit values in the superblock for the user of the pager. *)

val root : t -> slot:int -> int
val set_root : t -> slot:int -> page:int -> unit
(** [set_root t ~slot ~page], [slot] = 0 or 1; requires an open transaction. *)
