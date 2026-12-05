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

(* Implementation of the submodule [UnshiftedOnly] of the unit char: it is a unit of its own,
   and [Char.UnshiftedOnly] is an alias of it, so that a program that does not use it does
   not carry it along. *)

let spd = '\193'
let hea = '\211'
let clb = '\216'
let dmd = '\218'
let hl0 = CamlinternalCommon.bhl
let hl1 = '\210'
let hl2 = '\198'
let hl3 = CamlinternalCommon.chl
let hl4 = '\196'
let hl5 = '\197'
let hl6 = CamlinternalCommon.thl
let vl0 = CamlinternalCommon.lvl
let vl1 = '\212'
let vl2 = '\199'
let vl3 = CamlinternalCommon.cvl
let vl4 = '\200'
let vl5 = '\217'
let vl6 = CamlinternalCommon.rvl
let tlec = '\207'
let trec = '\208'
let blec = '\204'
let brec = '\250'
let tlrc = '\213'
let trrc = '\201'
let blrc = '\202'
let brrc = '\203'
let tlt = '\169'
let trt = '\223'
let adl = '\205'
let ddl = '\206'
let cross = '\214' 
let disk = '\209'
let ring = '\215'
let pi = '\222'
