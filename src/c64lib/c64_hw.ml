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

module Mem = C64_hw_mem

(* the closures of the Smallint variants are in their own module, so that the
   programs that do not use them do not link them with Mem *)
module Mem8 = C64_hw_mem8

module Nmi = C64_hw_nmi

module Irq = C64_hw_irq

module Vic = C64_hw_vic

module Sid = C64_hw_sid

module Cia = C64_hw_cia

module Cia1 = C64_hw_cia1

module Cia2 = C64_hw_cia2

module Userport = C64_hw_userport

module Kernal = C64_hw_kernal

module Color = C64_hw_color
