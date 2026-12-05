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

(* The submodule [Q] of [Sql], in a unit of its own: [Sql.Q] is an alias of it, so
   that a program that does not use it does not link it. *)

open Table
open Sql_ast

let col ?table column = Col { table; column }
let i n = Lit (I n)
let s x = Lit (S x)
let ( +: ) a b = Add (a, b)
let ( -: ) a b = Sub (a, b)
let ( = ) a b = Cmp (Eq, a, b)
let ( <> ) a b = Cmp (Ne, a, b)
let ( < ) a b = Cmp (Lt, a, b)
let ( <= ) a b = Cmp (Le, a, b)
let ( > ) a b = Cmp (Gt, a, b)
let ( >= ) a b = Cmp (Ge, a, b)
let like a p = Like (a, p)
let ( && ) a b = And (a, b)
let ( || ) a b = Or (a, b)
let not a = Not a
let all = All
let fld ?table column = Field { table; column }
let count = Agg Count
let sum ?table column = Agg (Sum { table; column })
let min_ ?table column = Agg (Min { table; column })
let max_ ?table column = Agg (Max { table; column })
