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

(** A small home library with [Sqllib].

    The database lives in a D64 disk image (drive 9 here: an SD2IEC or an
    emulated drive with a blank, formatted disk); the program formats the
    disk, creates two tables with their indexes, inserts a few rows in a
    transaction and runs some queries.  The SQL statements are not strings:
    they are OCaml values built with the functions of [Sql] (and the operators
    of [Sql.Q] for the conditions), so there is nothing to parse on the C64.

    Build with:  bcamlc -o books.prg c64lib.cma sqllib.cma books.ml *)

open Table
open Sql

let print_row r =
  Array.iter (function
      | I n -> print_int n; print_char ' '
      | S s -> print_string s; print_string " | ") r;
  print_string "\r"

let query db title stmt =
  print_string title; print_string "\r";
  ignore (exec db stmt ~f:(fun _ r -> print_string "  "; print_row r))

let () =
  C64.Disk.default_device := 9;
  let db = Sql.format ~kind:Pager.D64 () in
  let run s = ignore (exec db s ~f:(fun _ _ -> ())) in
  run (create_table ~table:"authors" ~columns:["aid", Int; "name", Char 12]);
  run (create_table ~table:"books"
         ~columns:["id", Int; "title", Char 20; "author", Int; "year", Int]);
  run (create_index ~unique:true ~table:"authors" ~columns:["aid"] ());
  run (create_index ~unique:true ~table:"books" ~columns:["id"] ());
  run Begin;                                   (* all or nothing *)
  List.iter (fun (a, n) -> run (insert ~table:"authors" ~row:[I a; S n]))
    [1, "Calvino"; 2, "Eco"; 3, "Levi"];
  List.iter (fun (id, t, a, y) ->
      run (insert ~table:"books" ~row:[I id; S t; I a; I y]))
    [1, "Il barone rampante", 1, 1957;
     2, "Il nome della rosa", 2, 1980;
     3, "Se questo e' un uomo", 3, 1947;
     4, "Le cosmicomiche", 1, 1965;
     5, "Il pendolo di Foucault", 2, 1988;
     6, "La tregua", 3, 1963];
  run Commit;
  query db "all the books, by year:"
    (select ~items:Q.[fld "year"; fld "title"] ~table:"books"
       ~order:(asc (col "year")) ());
  query db "books after 1960 and their author:"
    (select ~items:Q.[fld ~table:"books" "title"; fld ~table:"authors" "name"]
       ~table:"books"
       ~join:(join ~table:"authors" ~left:(col ~table:"books" "author")
                ~right:(col ~table:"authors" "aid"))
       ~where:Q.(col ~table:"books" "year" > i 1960) ());
  query db "number of books and first year per author:"
    (select ~items:Q.[count; min_ "year"] ~table:"books"
       ~where:Q.(col "author" = i 1) ());
  query db "titles starting with Il:"
    (select ~items:Q.[fld "title"] ~table:"books"
       ~where:Q.(like (col "title") "Il %") ());
  run (update ~table:"books" ~set:["year", Q.(col "year" +: i 1)]
         ~where:Q.(col "id" = i 6) ());
  run (delete ~table:"books" ~where:Q.(col "id" = i 4) ());
  query db "after update and delete:"
    (select ~items:Q.[count] ~table:"books" ());
  Sql.close db
