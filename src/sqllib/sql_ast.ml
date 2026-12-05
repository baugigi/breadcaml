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

(* The types of the syntax of the expressions and conditions of {!Sql}, that
   are also needed by {!Sql_q}: they are in a unit of their own because Sql
   has Q as an alias of Sql_q, so Sql_q cannot depend on Sql. Sql re-exports
   them (with their documentation). *)

type cref = { table : string option; column : string }

type expr =
  | Col of cref
  | Lit of Table.value
  | Add of expr * expr
  | Sub of expr * expr

type cmp = Eq | Ne | Lt | Le | Gt | Ge

type cond =
  | Cmp of cmp * expr * expr
  | Like of expr * string
  | And of cond * cond
  | Or of cond * cond
  | Not of cond

type agg = Count | Sum of cref | Min of cref | Max of cref
type item = All | Field of cref | Agg of agg
