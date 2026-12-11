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

(** Symbolic derivative of a function of x.

    A small recursive descent parser reads an expression with [+ - * / ^],
    unary minus, parentheses, the variable [x], integer constants and the
    functions [sin], [cos], [exp], [ln]; the derivative is computed
    symbolically, simplified, printed and evaluated at some points.

    The expression is a tree of small blocks, which is how OCaml is meant to
    be used; the allocations are not a concern here (see the Guide, section
    3.10, for the cases where they are). *)

type e =
  | Num of int
  | X
  | Add of e * e
  | Sub of e * e
  | Mul of e * e
  | Div of e * e
  | Pow of e * int
  | Neg of e
  | Sin of e
  | Cos of e
  | Exp of e
  | Ln of e

(* ——— parser ——— *)

exception Syntax of string

let parse s =
  let n = String.length s in
  let i = ref 0 in
  let peek () = if !i < n then s.[!i] else '\000' in
  let skip () = while peek () = ' ' do incr i done in
  let eat c = skip (); if peek () = c then (incr i; true) else false in
  let rec expr () =
    let t = ref (term ()) in
    let go = ref true in
    while !go do
      if eat '+' then t := Add (!t, term ())
      else if eat '-' then t := Sub (!t, term ())
      else go := false
    done; !t
  and term () =
    let t = ref (power ()) in
    let go = ref true in
    while !go do
      if eat '*' then t := Mul (!t, power ())
      else if eat '/' then t := Div (!t, power ())
      else go := false
    done; !t
  and power () =
    let b = atom () in
    if eat '^' then begin
      skip ();
      let k = ref 0 in
      while peek () >= '0' && peek () <= '9' do
        k := !k * 10 + Char.code (peek ()) - Char.code '0'; incr i
      done;
      Pow (b, !k)
    end else b
  and atom () =
    skip ();
    let c = peek () in
    if c = '-' then (incr i; Neg (atom ()))
    else if c = '(' then begin
      incr i;
      let e = expr () in
      if not (eat ')') then raise (Syntax "missing )"); e
    end
    else if c >= '0' && c <= '9' then begin
      let k = ref 0 in
      while peek () >= '0' && peek () <= '9' do
        k := !k * 10 + Char.code (peek ()) - Char.code '0'; incr i
      done;
      Num !k
    end
    else if c = 'x' then (incr i; X)
    else if c >= 'a' && c <= 'z' then begin
      let j = !i in
      while peek () >= 'a' && peek () <= 'z' do incr i done;
      let name = String.sub s j (!i - j) in
      if not (eat '(') then raise (Syntax "missing (");
      let e = expr () in
      if not (eat ')') then raise (Syntax "missing )");
      match name with
      | "sin" -> Sin e | "cos" -> Cos e | "exp" -> Exp e | "ln" -> Ln e
      | _ -> raise (Syntax name)
    end
    else raise (Syntax "unexpected character")
  in
  let e = expr () in
  skip ();
  if !i < n then raise (Syntax "garbage at the end");
  e

(* ——— simplifier ——— *)

let rec simp e =
  match e with
  | Add (a, b) ->
    (match simp a, simp b with
     | Num 0, b -> b | a, Num 0 -> a
     | Num p, Num q -> Num (p + q)
     | a, b -> Add (a, b))
  | Sub (a, b) ->
    (match simp a, simp b with
     | a, Num 0 -> a
     | Num 0, b -> Neg b
     | Num p, Num q -> Num (p - q)
     | a, b -> Sub (a, b))
  | Mul (a, b) ->
    (match simp a, simp b with
     | Num 0, _ | _, Num 0 -> Num 0
     | Num 1, b -> b | a, Num 1 -> a
     | Num p, Num q -> Num (p * q)
     | Neg a, b -> Neg (simp (Mul (a, b)))
     | a, Neg b -> Neg (simp (Mul (a, b)))
     | a, b -> Mul (a, b))
  | Div (a, b) ->
    (match simp a, simp b with
     | Num 0, _ -> Num 0
     | a, Num 1 -> a
     | a, b -> Div (a, b))
  | Pow (a, k) ->
    (match simp a, k with
     | _, 0 -> Num 1
     | a, 1 -> a
     | a, k -> Pow (a, k))
  | Neg a -> (match simp a with Neg b -> b | Num 0 -> Num 0 | a -> Neg a)
  | Sin a -> Sin (simp a)
  | Cos a -> Cos (simp a)
  | Exp a -> Exp (simp a)
  | Ln a -> Ln (simp a)
  | Num _ | X -> e

(* ——— derivative ——— *)

let rec d e =
  match e with
  | Num _ -> Num 0
  | X -> Num 1
  | Add (a, b) -> Add (d a, d b)
  | Sub (a, b) -> Sub (d a, d b)
  | Mul (a, b) -> Add (Mul (d a, b), Mul (a, d b))
  | Div (a, b) -> Div (Sub (Mul (d a, b), Mul (a, d b)), Pow (b, 2))
  | Pow (a, k) -> Mul (Mul (Num k, Pow (a, k - 1)), d a)
  | Neg a -> Neg (d a)
  | Sin a -> Mul (Cos a, d a)
  | Cos a -> Neg (Mul (Sin a, d a))
  | Exp a -> Mul (Exp a, d a)
  | Ln a -> Div (d a, a)

(* ——— printer (the precedence says when parentheses are needed) ——— *)

let prec = function
  | Add _ | Sub _ -> 1
  | Mul _ | Div _ -> 2
  | Neg _ -> 3
  | Pow _ -> 4
  | _ -> 5

let rec show e =
  let sub p a = if prec a < p then "(" ^ show a ^ ")" else show a in
  match e with
  | Num k -> string_of_int k
  | X -> "x"
  | Add (a, b) -> sub 1 a ^ "+" ^ sub 2 b
  | Sub (a, b) -> sub 1 a ^ "-" ^ sub 3 b
  | Mul (a, b) -> sub 2 a ^ "*" ^ sub 3 b
  | Div (a, b) -> sub 2 a ^ "/" ^ sub 3 b
  | Pow (a, k) -> sub 5 a ^ "^" ^ string_of_int k
  | Neg a -> "-" ^ sub 4 a
  | Sin a -> "sin(" ^ show a ^ ")"
  | Cos a -> "cos(" ^ show a ^ ")"
  | Exp a -> "exp(" ^ show a ^ ")"
  | Ln a -> "ln(" ^ show a ^ ")"

(* ——— evaluation ——— *)

let rec eval x e =
  match e with
  | Num k -> float_of_int k
  | X -> x
  | Add (a, b) -> eval x a +. eval x b
  | Sub (a, b) -> eval x a -. eval x b
  | Mul (a, b) -> eval x a *. eval x b
  | Div (a, b) -> eval x a /. eval x b
  | Pow (a, k) ->
    let b = eval x a in
    let r = ref 1.0 in
    for _ = 1 to k do r := !r *. b done; !r
  | Neg a -> -. eval x a
  | Sin a -> sin (eval x a)
  | Cos a -> cos (eval x a)
  | Exp a -> exp (eval x a)
  | Ln a -> log (eval x a)

(* ——— main ——— *)

let () =
  List.iter (fun s ->
      print_string "f(x) = "; print_string s; print_string "\r";
      (try
         let f = simp (parse s) in
         let g = simp (d f) in
         print_string "f'(x) = "; print_string (show g); print_string "\r";
         List.iter (fun x ->
             print_string "  x="; print_string (string_of_float x);
             print_string " f="; print_string (string_of_float (eval x f));
             print_string " f'="; print_string (string_of_float (eval x g));
             print_string "\r") [1.0; 2.0]
       with Syntax m -> print_string "syntax error: "; print_string m; print_string "\r");
      print_string "\r")
    ["x^3-2*x+5"; "sin(x)*x"; "exp(2*x)/(x+1)"; "ln(x^2+1)"; "3*x^2+"]
