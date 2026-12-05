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

(* Implementation of the submodule [Control] of the unit char: it is a unit of its own,
   and [Char.Control] is an alias of it, so that a program that does not use it does
   not carry it along. *)

let up = '\145'
let dn = '\017'
let lf = '\157'
let rt = '\029'
let blk = '\144'
let wht = '\005'
let red = '\028'
let cyn = '\159'
let pur = '\156'
let grn = '\030'
let blu = '\031'
let yel = '\158'
let org = '\129'
let brn = '\149'
let pnk = '\150'
let lgrn = '\153'
let lblu = '\154'
let dgry = '\151'
let mgry = '\152'
let lgry = '\155'
let rvson = '\018'
let rvsoff = '\146'
let swon = '\009'
let swoff = '\008'
let lcase = '\014'
let ucase = '\142'
let f1 = '\133'
let f2 = '\137'
let f3 = '\134'
let f4 = '\138'
let f5 = '\135'
let f6 = '\139'
let f7 = '\136'
let f8 = '\140'
let stop = '\003'
let run = '\131'
let cr = '\013'
let home = '\019'
let clr = '\147'
let del = '\020'
let inst = '\148'
let shf_spc = '\160'
let shf_cr = '\141'
let ctl_larw = '\006'
let ctl_uarw = grn
let ctl_pound = red
let nul = '\000'
