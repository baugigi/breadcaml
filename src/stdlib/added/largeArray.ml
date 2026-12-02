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

(* Thin façade: every function is an alias of the one in CamlinternalLargeArray.
   Do not use [include]: aliasing the values one by one lets the linker drop
   the functions that a program does not use (the module is large). *)

module I = CamlinternalLargeArray

type 'a largearray = 'a I.largearray

let empty = I.empty
let length = I.length
let get = I.get
let set = I.set
let ( .$()   ) = I.( .$() )
let ( .$()<- ) = I.( .$()<- )
let make = I.make
let init = I.init
let make_matrix = I.make_matrix
let append = I.append
let concat = I.concat
let sub = I.sub
let copy = I.copy
let fill = I.fill
let blit = I.blit
let to_list = I.to_list
let of_list = I.of_list
let iter = I.iter
let iteri = I.iteri
let map = I.map
let mapi = I.mapi
let fold_left = I.fold_left
let fold_left_map = I.fold_left_map
let fold_right = I.fold_right
let iter2 = I.iter2
let map2 = I.map2
let for_all = I.for_all
let exists = I.exists
let for_all2 = I.for_all2
let exists2 = I.exists2
let mem = I.mem
let memq = I.memq
let find_opt = I.find_opt
let findi_opt = I.findi_opt
let find_map = I.find_map
let findi_map = I.findi_map
let split = I.split
let combine = I.combine
let sort = I.sort
let stable_sort = I.stable_sort
let fast_sort = I.fast_sort
let sort_int = I.sort_int
let sort_string = I.sort_string
let sort_float = I.sort_float
let to_seq = I.to_seq
let to_seqi = I.to_seqi
let of_seq = I.of_seq
