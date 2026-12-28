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

(** This is the module {!C64_hw.Nmi}: use it with that name. *)

external block : unit -> unit = "caml_nonstd_hw_nmi_block"
(** Makes NMIs (RESTORE key included) harmless: required before
    [peek ~ram:true] / [peek_at ~ram:true] outside [$A000-$BFFF] (there only the
    BASIC ROM goes off, and it is not needed), which switch all ROMs off for a
    few cycles. The state is cleared by {!unblock} or at program exit. *)

external unblock : unit -> unit = "caml_nonstd_hw_nmi_unblock"
(** Restores the Kernal NMI vector and re-enables NMIs. *)
