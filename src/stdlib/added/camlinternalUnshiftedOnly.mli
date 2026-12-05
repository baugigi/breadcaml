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

(** This is the module {!Char.UnshiftedOnly}: use it with that name. *)

(** {2 card suits} *)

(** [♠] spade suit *) 	
val spd : char

(** [♥] heart suit *) 	
val hea : char

(** [♣] club suit *)  	
val clb : char

(** [♦] diamond suit *)	
val dmd : char

(** {2 two-pixel-wide lines} *)

(** [▂] horizontal line, at bottom edge *)	
val hl0 : char

(** [🭻] horizontal line, 1 px from bottom edge *)	
val hl1 : char

(** [🭺] horizontal line, 2 px from bottom edge *)	
val hl2 : char

(** [🭸] horizontal line, 3 px from bottom edge *)	
val hl3 : char

(** [🭷] horizontal line, 4 px from bottom edge *)	
val hl4 : char

(** [🭶] horizontal line, 5 px from bottom edge *)	
val hl5 : char

(** [🮂] horizontal line, 6 px from bottom edge *)	
val hl6 : char

(** [▎] vertical line, at left edge *)    	
val vl0 : char

(** [🭰] vertical line, 1 px from left edge *)	
val vl1 : char

(** [🭱] vertical line, 2 px from left edge *)	
val vl2 : char

(** [│] vertical line, 3 px from left edge *)	
val vl3 : char

(** [🭴] vertical line, 4 px from left edge *)	
val vl4 : char

(** [🭵] vertical line, 5 px from left edge *)	
val vl5 : char

(** [🮇] vertical line, 6 px from left edge *)	
val vl6 : char

(** {2 edge corners} *)

(** [🭽] top left edge corner *)   	
val tlec : char

(** [🭾] top right edge corner *)  	
val trec : char

(** [🭼] bottom left edge corner *)	
val blec : char

(** [🭿] bottom right edge corner *)	
val brec : char

(** {2 rounded corners} *)

(** [╭] top left rounded corner *)   	
val tlrc : char

(** [╮] top right rounded corner *)   	
val trrc : char

(** [╰] bottom left rounded corner *)   	
val blrc : char

(** [╯] bottom right rounded corner *)   	
val brrc : char

(** {2 triangles} *)

(** [◤] top left triangle *)		
val tlt : char

(** [◥] top right triangle *)		
val trt : char

(** {2 diagonal lines} *)

(** [╱] ascending diagonal line *)	
val adl : char

(** [╲] descending diagonal line *)	
val ddl : char

(** [╳] diagonal cross (big 'X') *)	
val cross : char

(** {2 circular glyphs} *)

(** [●] disk, solid circle *)		
val disk : char

(** [○] ring, hollow circle *)		
val ring : char

(** {2 misc} *)

(** [π] Greek small letter pi *)		
val pi : char
