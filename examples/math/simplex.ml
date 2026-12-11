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

(** Linear programming: the simplex method on a tableau.

    maximize  c.x   subject to  A x <= b,  x >= 0,  with b >= 0
    (so that the origin is a feasible starting point).

    The tableau has one row per constraint, plus the objective row at the
    bottom, and one column per variable, per slack variable, and the
    right-hand sides.  Each iteration picks the column with the most
    negative cost (Dantzig's rule), the row of the minimum ratio, and pivots.
    Floats are the 5-byte ones of the C64 BASIC ROM. *)

let eps = 1e-6

let solve a b c =
  let m = Array.length a and n = Array.length c in
  let w = n + m + 1 in
  let t = Array.make_matrix (m + 1) w 0.0 in
  for i = 0 to m - 1 do
    for j = 0 to n - 1 do t.(i).(j) <- a.(i).(j) done;
    t.(i).(n + i) <- 1.0;
    t.(i).(w - 1) <- b.(i)
  done;
  for j = 0 to n - 1 do t.(m).(j) <- -. c.(j) done;
  let basis = Array.init m (fun i -> n + i) in
  let steps = ref 0 in
  let continue = ref true in
  while !continue do
    (* entering column: the most negative cost *)
    let col = ref (-1) in
    for j = 0 to w - 2 do
      if t.(m).(j) < -. eps && (!col < 0 || t.(m).(j) < t.(m).(!col)) then col := j
    done;
    if !col < 0 then continue := false
    else begin
      (* leaving row: minimum ratio *)
      let row = ref (-1) in
      for i = 0 to m - 1 do
        if t.(i).(!col) > eps then begin
          let r = t.(i).(w - 1) /. t.(i).(!col) in
          if !row < 0 || r < t.(!row).(w - 1) /. t.(!row).(!col) then row := i
        end
      done;
      if !row < 0 then failwith "unbounded";
      (* pivot *)
      let p = t.(!row).(!col) in
      for j = 0 to w - 1 do t.(!row).(j) <- t.(!row).(j) /. p done;
      for i = 0 to m do
        if i <> !row then begin
          let f = t.(i).(!col) in
          if f <> 0.0 then
            for j = 0 to w - 1 do t.(i).(j) <- t.(i).(j) -. f *. t.(!row).(j) done
        end
      done;
      basis.(!row) <- !col;
      incr steps
    end
  done;
  let x = Array.make n 0.0 in
  Array.iteri (fun i v -> if v < n then x.(v) <- t.(i).(w - 1)) basis;
  x, t.(m).(w - 1), !steps

let show_vec v =
  Array.iteri (fun i x ->
      print_string "  x"; print_int (i + 1); print_string " = ";
      print_string (string_of_float x); print_string "\r") v

let () =
  (* a production plan: two products on three machines
       maximize 3 x1 + 5 x2
       x1          <= 4
            2 x2   <= 12
       3 x1 + 2 x2 <= 18      (the optimum is x1 = 2, x2 = 6, value 36) *)
  let a = [| [| 1.0; 0.0 |]; [| 0.0; 2.0 |]; [| 3.0; 2.0 |] |]
  and b = [| 4.0; 12.0; 18.0 |]
  and c = [| 3.0; 5.0 |] in
  let x, z, k = solve a b c in
  print_string "optimum:\r"; show_vec x;
  print_string "  value = "; print_string (string_of_float z); print_string "\r";
  print_string "  iterations = "; print_int k; print_string "\r"
