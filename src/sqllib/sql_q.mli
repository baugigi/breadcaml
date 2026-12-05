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

(** This is the module {!Sql.Q}: use it with that name. *)

open Sql_ast

val col : ?table:string -> string -> expr    (** a column *)
val i : int -> expr                         (** an integer constant *)
val s : string -> expr                      (** a string constant *)
val ( +: ) : expr -> expr -> expr           (** [Add] *)
val ( -: ) : expr -> expr -> expr           (** [Sub] *)
val ( = ) : expr -> expr -> cond            (** [Cmp (Eq, _, _)] *)
val ( <> ) : expr -> expr -> cond           (** [Cmp (Ne, _, _)] *)
val ( < ) : expr -> expr -> cond            (** [Cmp (Lt, _, _)] *)
val ( <= ) : expr -> expr -> cond           (** [Cmp (Le, _, _)] *)
val ( > ) : expr -> expr -> cond            (** [Cmp (Gt, _, _)] *)
val ( >= ) : expr -> expr -> cond           (** [Cmp (Ge, _, _)] *)
val like : expr -> string -> cond           (** [Like]: [%] any string, [_] any character *)
val ( && ) : cond -> cond -> cond           (** [And] *)
val ( || ) : cond -> cond -> cond           (** [Or] *)
val not : cond -> cond                      (** [Not] *)
val all : item                              (** [*] *)
val fld : ?table:string -> string -> item   (** a column of the result *)
val count : item                            (** [Agg Count] *)
val sum : ?table:string -> string -> item   (** [Agg (Sum _)] of a column *)
val min_ : ?table:string -> string -> item  (** [Agg (Min _)] of a column *)
val max_ : ?table:string -> string -> item  (** [Agg (Max _)] of a column *)
