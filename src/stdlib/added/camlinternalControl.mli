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

(** This is the module {!Char.Control}: use it with that name. *)

(** {2 cursor movements} *)

val up : char
val dn : char
val lf : char
val rt : char

(** {2 colours} *)

val blk : char
val wht : char
val red : char
val cyn : char
val pur : char
val grn : char
val blu : char
val yel : char
val org : char
val brn : char
val pnk : char
val lgrn : char
val lblu : char
val dgry : char
val mgry : char
val lgry : char

(** {2 character sets} *)

(** {3 enable/disable reverse mode} *)			

val rvson : char
val rvsoff : char

(** {3 enable/disable set switching} *)	

val swon : char
val swoff : char

(** {3 charset selection} *)		

val lcase : char
val ucase : char

(** {2 function keys} *)

val f1 : char
val f2 : char
val f3 : char
val f4 : char
val f5 : char
val f6 : char
val f7 : char
val f8 : char

(** {2 other keys} *)

(** RUN/STOP *)	
val stop : char

(** SHIFT+RUN/STOP *)	
val run : char

(** RETURN *) 	
val cr : char

(** CLR/HOME *)	
val home : char

(** SHIFT+CLR/HOME *)	
val clr : char

(** INST/DEL *)	
val del : char

(** SHIFT+INST/DEL *)	
val inst : char

(** SHIFT+SPACE BAR *)	
val shf_spc : char

(** SHIFT+RETURN *)	
val shf_cr : char

(** CTL+LEFT ARROW *)	
val ctl_larw : char

(** CTL+UP ARROW *)	
val ctl_uarw : char

(** CTL+POUND *)  	
val ctl_pound : char

(** {2 misc} *)

(** NULL *)		
val nul : char
