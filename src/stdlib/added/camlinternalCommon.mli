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

(** This is the module {!Char.Common}: use it with that name. *)

(** {2 one-pixel-wide lines} *)

(** [▁] underscore *)	
val under : char

(** [▔] upperscore *)	
val upper : char

(** {2 two-pixel-wide lines} *)

(** [🮂] top horizontal line *)		
val thl : char

(** [🭲] central horizontal line *)	
val chl : char

(** [▂] bottom horizontal line *)		
val bhl : char

(** [▏] left vertical line *)		
val lvl : char

(** [🭲] central vertical line *)		
val cvl : char

(** [🮇] right vertical line *)		
val rvl : char

(** {i alternate characters} *)

(** same glyph as {!lvl} *)		
val lvl_ : char

(** same glyph as {!rvl} *)		
val rvl_ : char

(** {2 blocks} *)

(** [▔] top block, 1 pixel wide *)	
val tb1 : char

(** [🮂] top block, 2 pixel wide *)	
val tb2 : char

(** [🮃] top block, 3 pixel wide *)	
val tb3 : char

(** [▁] bottom block, 1 pixel wide *)	
val bb1 : char

(** [▂] bottom block, 2 pixel wide *)	
val bb2 : char

(** [▃] bottom block, 3 pixel wide *)	
val bb3 : char

(** [▄] bottom block, 4 pixel wide *)	
val bb4 : char

(** [▎] left block, 2 pixel wide *)	
val lb2 : char

(** [▍] left block, 3 pixel wide *)	
val lb3 : char

(** [▌] left block, 4 pixel wide *)	
val lb4 : char

(** [🮇] right block, 2 pixel wide *)	
val rb2 : char

(** [🮈] right block, 3 pixel wide *)	
val rb3 : char

(** {2 corners} *)

(** [┌] top left corner *)		
val tlc : char

(** [┐] top right corner *)		
val trc : char

(** [└] bottom left corner *)		
val blc : char

(** [┘] bottom right corner *)		
val brc : char

(** {2 junctions} *)

(** [┴] upward pointing T-junction *) 	
val utj : char

(** [┬] downward pointing T-junction *)	
val dtj : char

(** [┤] left pointing T-junction *)	
val ltj : char

(** [├] right-pointing T-junction *)	
val rtj : char

(** [┼] four-way junction (big '+') *)	
val fwj : char

(** {2 quadrants} *)

(** [▘] top-left quadrant *)		
val tlq : char

(** [▝] top-right quadrant *)		
val trq : char

(** [▖] bottom-left quadrant *)		
val blq : char

(** [▗] bottom-right quadrant *)		
val brq : char

(** [▚] top-left, bottom-right quads *)	
val tlbrq : char

(** {2 checker shades} *)

(** [🮕] checker *)			
val chk : char

(** [🮌] left half checker *)		
val lchk : char

(** [🮏] bottom half checker *)		
val bchk : char

(** {2 misc} *)

(** [£] British Pound sign *)		
val pound : char

(** [↑] up arrow *)			
val uarw : char

(** [←] left arrow *)			
val larw : char
