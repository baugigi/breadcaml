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

(* Implementation of the submodule [Common] of the unit char: it is a unit of its own,
   and [Char.Common] is an alias of it, so that a program that does not use it does
   not carry it along. *)

let under = '\164'
let upper = '\163'
let thl = '\183'
let chl = '\192'
let bhl = '\175'
let lvl = '\165'
let cvl = '\221'
let rvl = '\167'
let lvl_ = '\180'
let rvl_ = '\170'
let tb1 = upper
let tb2 = thl
let tb3 = '\184'
let bb1 = under
let bb2 = bhl
let bb3 = '\185'
let bb4 = '\162'
let lb2 = lvl
let lb3 = '\181'
let lb4 = '\161'
let rb2 = rvl
let rb3 = '\182'
let tlc = '\176'
let trc = '\174'
let blc = '\173'
let brc = '\189'
let utj = '\177'
let dtj = '\178'
let ltj = '\179'
let rtj = '\171'
let fwj = '\219'
let tlq = '\190'
let trq = '\188'
let blq = '\187'
let brq = '\172'
let tlbrq = '\191'
let chk = '\166'
let lchk = '\220'
let bchk = '\168'
let pound = '\092'
let uarw = '\094'
let larw = [%ascii '\095']
