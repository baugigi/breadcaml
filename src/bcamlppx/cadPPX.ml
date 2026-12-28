(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 20-Dec-2026 Piero Furiesi

   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.

   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)
(* CAD-style commands for the scene of C64.Vec, evaluated at compile time:

     let e1 = [%cad "LINE 0,0 100,0 CLOSE"]
     let e2 = [%cad "POINT MID(:e e1)"]
     let e3 = [%cad "LINE END(:e e1,1) @30<45 PER(:e e1)"]

   The text is read here, on the host.  Every point of the command is computed
   with floating point numbers, rounded to an integer only at the end, and the
   command becomes calls of C64_vec.load with a table of constant vertices (see
   compact_calls), or a sequence of C64_vec.add calls with constant arguments:
   the C64 program contains no parser, no trigonometry and no geometry.  The
   value of the expression is the index of the first segment of the entity
   (C64_vec.add and C64_vec.load return it); a LINE of n points makes n-1 segments (n with
   CLOSE), a POINT one degenerate segment.

   Commands:   POINT|PO p        LINE|L p p {p} [CLOSE|C]
               ARC|A p p p [NSEG n]                       (3 points)
               ARC|A C c S p E p | C c S p A ang | S p C c A ang | S p C c E p
               CIRCLE|CI [C] c [R] r | [C] c D d | 3P p p p | 2P p p
               SPLINE|SP p p p {p} [CLOSE|C] [NSEG n]
               RECTANGLE|REC p p [R r] [NSEG n]
               POLYGON|POL n [C] c r [I|C] [ANGLE a]   |   POLYGON|POL n EDGE p p
               ELLIPSE|EL [C] c p d|RATIO k   |   ELLIPSE|EL AXIS p p d|RATIO k
               COPY e BY dx,dy | FROM p TO p        ROTATE e ABOUT p angle
               SCALE e ABOUT p factor               MIRROR e p p
               ARRAY R e rows cols dx,dy            ARRAY P e c n angle
   (e is :e name: the commands make a new entity and leave e as it is)
               BOUNDARY|BO p IN :e a {:e b} | IN ALL     the closed area around p
               UNION :e a :e b {:e c}   INTERSECT :e a :e b {:e c}
               SUBTRACT :e a :e b {:e c}                  (a minus the others)
               HATCH|HA e [ANGLE a] [SPACING s] [CROSS]
   HIDDEN command    computes the entity (it can be named and used in snaps) but
                     adds nothing to the scene; the value is ()
   Points p:   x,y   @dx,dy   @dist<angle   .X p y   .Y p x
               MID(e) NOD(e) END(e[,k]) INT(e,e[,k]) APP(e,e[,k])
               PER(e[,p]) NEA(e[,p]) M2P(p;p) FROM(p,@rel) TK(p{,@rel})
               CEN(e) QUA(e,k) TAN(e[,p][,k])
   An arc or a circle is flattened here into segments: the step is chosen so
   that the distance between the chord and the arc is at most half a pixel, with
   at least 4 segments per quarter of a turn; NSEG n sets the number of segments
   (of the whole circle or of the arc).  An arc goes from the start to the end
   counterclockwise on the screen, like in AutoCAD (and a positive A angle is
   counterclockwise, a negative one clockwise), whereas the angles of
   @dist<angle are clockwise.
   A SPLINE is the uniform cubic B-spline of the points as control points (C2),
   flattened in the same way: it starts at the first point and ends at the last
   one, tangent to the first and to the last leg of the polygon (the end
   conditions come from the mirror images of the second and the last but one
   point); with CLOSE it is periodic.  Its other control points are not on the
   curve.  NSEG n gives the number of segments of each span (one span per leg).
   RECTANGLE: opposite corners; with R the corners are rounded with arcs of radius
   r (NSEG n: segments of each corner).  POLYGON: n sides (3..64) regular; the
   first form has the centre, the radius of the circle in which it is inscribed
   (I, default) or about which it is circumscribed (C), and the angle of the
   first vertex (of the middle of the first side if circumscribed), counterclockwise
   from the right (ANGLE, default 0); the second is built on the side p p, on the
   left looking from the first point to the second.  ELLIPSE: the centre, the end
   of a semi-axis and the length of the other semi-axis (or its ratio to the
   first one); AXIS gives the two ends of an axis instead of the centre and the
   end.  All of them are closed lines.  The vertices of RECTANGLE and POLYGON
   may be :i(...) numbers if there are no arcs (no R).
   COPY moves a copy of e by the displacement (or from the first point to the
   second, which may be snaps); ROTATE turns it counterclockwise on the screen
   (as the A angle of ARC), SCALE multiplies it about a point (factor > 0), MIRROR
   reflects it about the line through two points.  Arcs and circles stay arcs and
   circles (an arc copied again is flattened with the automatic number of
   segments, not the NSEG of the original); lines, splines and ellipses are copied
   vertex by vertex, so a big SCALE shows the facets.  ARRAY R makes rows x cols
   copies (the first one at the place of e: use HIDDEN for the model if e must not
   be drawn twice), the columns dx apart along x and the rows dy apart along y;
   ARRAY P makes n copies turned about c, all around if the angle is 360 (every
   angle/n), else spaced angle/(n-1) from e to the last.  An array is not an
   entity for the snaps; its value is the index of its first segment.  COPY of a
   line with :i(...) points works at run time (only sums); the others need
   constants.

   BOUNDARY, UNION, INTERSECT and SUBTRACT make a region: one or more closed
   loops (an inner loop is a hole) that is a new entity.  They work on the
   polygons that are drawn, with the vertices rounded to the pixel; lines
   closer than half a pixel are taken as joined.  BOUNDARY cuts all the entities
   of the list at their crossings and takes the cell that contains the point (an
   error, with the loose ends found near it, if the point is not inside a closed
   area); the operands of the other three are closed entities or regions with
   constant points.  A region can be used with the snaps (INT, PER, NEA, END, MID
   on the vertices in order) but not copied or transformed.  Like any entity it
   is drawn, as closed lines, unless it is HIDDEN.

   HATCH fills a closed entity (or a region) with parallel lines: ANGLE a
   (degrees, counterclockwise on the screen, 0 = horizontal; default 45), SPACING
   s (pixels between lines, at least 1, default 4), CROSS adds the lines at 90
   degrees.  The lines are clipped to the area (holes stay empty) and lie on the
   multiples of s from the origin, so two adjacent hatches fit together; the
   boundary itself is not drawn by HATCH (and a line that would lie on it is
   left out).  Like an array it is a group of
   contiguous segments (its value is the first one) and has no snaps.

   Entities:  :e name  stands for the entity bound by  let name = [%cad "..."]
   earlier in the same file; the entities are found by name in the order of the
   source (a later let with the same name replaces the earlier one).  The
   reference is to the entity as it was defined: a later C64_vec.transform does
   not move the point that the compiler already computed.
   Numbers computed by the program:  :i(expr)  or  :i name  is an int expression
   for any number (not the angle or the distance of a polar coordinate).  A
   point with such numbers is computed at run time, with the operations that
   need no trigonometry or division: absolute and relative cartesian
   coordinates, .X, .Y, M2P, FROM, TK, and MID, END, NOD of any entity (read from
   the scene with C64_vec.coord).  INT, APP, PER and NEA need constant points
   and entities (an error says so).

   Relative coordinates (@...) and the optional point of PER and NEA are
   relative to the previous point of the same command (an error if there is
   none).  The angles are in degrees and, like those of C64.Vec, turn clockwise
   on the screen (the y axis points down).  MID(e) needs a line of one segment
   (an error otherwise); END(e,k) is the vertex k of the entity (0 is the
   start); INT(e,e,k) is the k-th intersection (0 if omitted) in the order of the
   segments of the first entity then of the second; APP uses the infinite lines
   of the segments; the real intersection must lie inside both segments.
   On an arc or a circle INT, PER and NEA work on its flattened segments (what is
   drawn); APP does not accept them.  END(arc,0) and END(arc,1) are the start and
   the end of an arc (a circle has no END); MID(arc) is its middle point; CEN(e)
   the centre of an arc or a circle; QUA(e,k) the k-th of the quadrant points
   that lie on the arc, in the order right, down, left, up (of a circle all four);
   TAN(e,p,k) the point of tangency of the line from p (by default the previous
   point of the command) to the circle of e: k = 0 is the one on the left looking
   from p to the centre, k = 1 the other; it must lie on the arc.  Arcs and
   circles need constant points (no :i(...)). *)

open Parsetree
open Ast_mapper

exception Error of int * string
let err p msg = raise (Error (p, msg))

(* ------------------------------ lexer ------------------------------ *)
type tok =
  | Id of string
  | Num of float
  | Sym of string
  | Ph of char * string               (* :i(text)  :i name  :e name  :e(name) *)
  | Eof

let is_letter c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
let is_digit c = c >= '0' && c <= '9'
let up = String.uppercase_ascii

let lex s =
  let n = String.length s in
  let toks = ref [] in
  let add p t = toks := (p, t) :: !toks in
  let i = ref 0 in
  while !i < n do
    let c = s.[!i] and p = !i in
    if c = ' ' || c = '\t' || c = '\r' || c = '\n' then incr i
    else if is_letter c then begin
      let j = ref !i in
      while !j < n && (is_letter s.[!j] || is_digit s.[!j] || s.[!j] = '_') do incr j done;
      add p (Id (String.sub s !i (!j - !i))); i := !j
    end else if is_digit c then begin
      let j = ref !i in
      while !j < n && is_digit s.[!j] do incr j done;
      if !j + 1 < n && s.[!j] = '.' && is_digit s.[!j + 1] then begin
        incr j;
        while !j < n && is_digit s.[!j] do incr j done
      end;
      add p (Num (float_of_string (String.sub s !i (!j - !i)))); i := !j
    end else if c = '.' && !i + 1 < n && (up (String.make 1 s.[!i + 1]) = "X" || up (String.make 1 s.[!i + 1]) = "Y") then begin
      add p (Sym ("." ^ up (String.make 1 s.[!i + 1]))); i := !i + 2
    end else if c = ':' && !i + 1 < n && (s.[!i + 1] = 'i' || s.[!i + 1] = 'e') then begin
      let kind = s.[!i + 1] in
      let j = ref (!i + 2) in
      if !j < n && s.[!j] = '(' then begin
        (* the text of an OCaml expression, up to the matching parenthesis *)
        let depth = ref 1 in
        let st = !j + 1 in
        incr j;
        while !depth > 0 do
          if !j >= n then err p "unterminated :x(...)";
          (match s.[!j] with
           | '(' -> incr depth
           | ')' -> decr depth
           | '"' ->
             incr j;
             while !j < n && s.[!j] <> '"' do (if s.[!j] = '\\' then incr j); incr j done
           | _ -> ());
          incr j
        done;
        add p (Ph (kind, String.sub s st (!j - st - 1))); i := !j
      end else begin
        while !j < n && s.[!j] = ' ' do incr j done;
        let st = !j in
        while !j < n && (is_letter s.[!j] || is_digit s.[!j] || s.[!j] = '_' || s.[!j] = '\'') do incr j done;
        if !j = st then err p "a name or (expression) is expected after :i or :e";
        add p (Ph (kind, String.sub s st (!j - st))); i := !j
      end
    end else begin
      (match c with
       | ',' | '@' | '<' | '(' | ')' | ';' | '-' | '+' -> add p (Sym (String.make 1 c))
       | _ -> err p (Printf.sprintf "unexpected character '%c'" c));
      incr i
    end
  done;
  add n Eof;
  List.rev !toks

(* ------------------------------ values ------------------------------ *)
(* A coordinate is a constant (a float, rounded at the end) or the text of an
   OCaml int expression computed by the program. *)
type v = C of float | D of string
type pt = v * v

(* An entity: its vertices are known (geom) if all of them are constants; if
   not, they are read from the scene through the variable [var] (the index of
   its first segment) *)
type ent = { var : string; point : bool; closed : bool; nseg : int;
             geom : (float * float) array option;
             group : bool;                    (* an array: only its first index *)
             loops : (float * float) array list;
             (* a region (BOUNDARY, UNION...): its loops, an inner one is a hole;
                geom is all of them one after the other.  [] for the others *)
             arc : (float * float * float * float * float) option }
             (* arc = centre x, y, radius, start angle, sweep (radians, the angle
                grows clockwise on the screen; a circle has sweep 2 pi) *)

let env : (string, ent) Hashtbl.t = Hashtbl.create 16

let itxt n = if n < 0 then Printf.sprintf "(%d)" n else string_of_int n

let round_int p f =
  let r = Float.round f in
  if r < -16384. || r > 16383. then err p "coordinate out of range (-16384..16383)"
  else int_of_float r

let vtxt p = function C f -> itxt (round_int p f) | D t -> t

let add_v p a b = match a, b with
  | C x, C y -> C (x +. y)
  | D t, C 0. | C 0., D t -> D t
  | D t, C y | C y, D t -> D (Printf.sprintf "(%s + %s)" t (itxt (round_int p y)))
  | D s, D t -> D (Printf.sprintf "(%s + %s)" s t)

let neg_v = function C f -> C (-. f) | D t -> D (Printf.sprintf "(- %s)" t)

(* average, without overflow of the 15 bit int of the program *)
let avg_v p a b = match a, b with
  | C x, C y -> C ((x +. y) /. 2.)
  | _ ->
    let a = vtxt p a and b = vtxt p b in
    D (Printf.sprintf "((%s asr 1) + (%s asr 1) + (%s land %s land 1))" a b a b)

let st p = function
  | C f -> f
  | D _ -> err p "this operation needs constant points: no :i(...) here"

(* ------------------------------ parser ------------------------------ *)
let toks = ref []
let lets = ref []                        (* (variable, text) of the :i(...) *)
let peek () = match !toks with (_, t) :: _ -> t | [] -> Eof
let pos () = match !toks with (p, _) :: _ -> p | [] -> 0
let next () = match !toks with (_, t) :: r -> toks := r; t | [] -> Eof
let sym s = match peek () with Sym k when k = s -> ignore (next ()); true | _ -> false
let expect_sym s = if not (sym s) then err (pos ()) ("expected '" ^ s ^ "'")
let kw s = match peek () with Id k when up k = s -> ignore (next ()); true | _ -> false

let int_ph text =
  (* a name is used as it is; any other text becomes a variable evaluated once *)
  let simple = text <> "" && (match text.[0] with 'a'..'z' | '_' -> true | _ -> false)
               && (let ok = ref true in
                   String.iter (fun c -> if not (is_letter c || is_digit c || c = '_' || c = '\'')
                                 then ok := false) text; !ok) in
  if simple then D text
  else begin
    let name = Printf.sprintf "__cad_i%d" (List.length !lets + 1) in
    lets := (name, text) :: !lets; D name
  end

let rec number () =
  let p = pos () in
  match next () with
  | Sym "-" -> neg_v (number ())
  | Sym "+" -> number ()
  | Num f -> C f
  | Ph ('i', t) -> int_ph t
  | _ -> err p "number expected"

let integer () =
  let p = pos () in
  match next () with
  | Num f when Float.is_integer f && f >= 0. -> int_of_float f
  | _ -> err p "index (non-negative integer) expected"

let entity () =
  let p = pos () in
  match next () with
  | Ph ('e', name) ->
    (match Hashtbl.find_opt env name with
     | Some e when e.group -> err p (Printf.sprintf "%s is an array: it has no points of its own" name)
     | Some e -> e
     | None -> err p (Printf.sprintf
                        "entity %s is unknown: it must be bound before by  let %s = [%%cad \"...\"]" name name))
  | _ -> err p "entity expected: write :e name"

let nverts e = if e.point then 1 else if e.closed then e.nseg else e.nseg + 1

let vertex p e i : pt =
  if i < 0 || i >= nverts e then err p "vertex index out of range";
  match e.geom with
  | Some g -> let (x, y) = g.(i) in (C x, C y)
  | None ->
    let idx, k = if e.point || i < e.nseg then (i, 0) else (e.nseg - 1, 2) in
    let s = if idx = 0 then e.var else Printf.sprintf "(%s + %d)" e.var idx in
    (D (Printf.sprintf "(C64_vec.coord %s %d)" s k),
     D (Printf.sprintf "(C64_vec.coord %s %d)" s (k + 1)))

(* the segments of a closed loop of vertices *)
let loop_edges (l : (float * float) array) =
  let n = Array.length l in
  List.init n (fun i -> (l.(i), l.((i + 1) mod n)))

(* the segments of a constant entity *)
let segments p e =
  match e.geom with
  | None -> err p "this operation needs constant entities (no :i(...) in them)"
  | Some _ when e.loops <> [] -> List.concat_map loop_edges e.loops
  | Some g ->
    let nv = Array.length g in
    List.init e.nseg (fun i -> (g.(i), g.((i + 1) mod nv)))

let eps = 1e-9

(* intersections of two segments: Some (point) *)
let inter ~real ((x1, y1), (x2, y2)) ((x3, y3), (x4, y4)) =
  let dx1 = x2 -. x1 and dy1 = y2 -. y1 and dx2 = x4 -. x3 and dy2 = y4 -. y3 in
  let d = dx1 *. dy2 -. dy1 *. dx2 in
  if Float.abs d < 1e-12 then None
  else begin
    let t = ((x3 -. x1) *. dy2 -. (y3 -. y1) *. dx2) /. d in
    let u = ((x3 -. x1) *. dy1 -. (y3 -. y1) *. dx1) /. d in
    let inside f = f >= -. eps && f <= 1. +. eps in
    if (not real) || (inside t && inside u) then Some (x1 +. t *. dx1, y1 +. t *. dy1)
    else None
  end

let dedupe l =
  let rec go prev = function
    | [] -> []
    | (x, y) :: r ->
      (match prev with
       | Some (a, b) when Float.abs (x -. a) < 1e-6 && Float.abs (y -. b) < 1e-6 -> go prev r
       | _ -> (x, y) :: go (Some (x, y)) r) in
  go None l

let intersection p ~real e1 e2 k =
  let s1 = segments p e1 and s2 = segments p e2 in
  let all = List.concat_map (fun a -> List.filter_map (fun b -> inter ~real a b) s2) s1 in
  let all = dedupe all in
  match List.nth_opt all k with
  | Some (x, y) -> (C x, C y)
  | None -> err p (Printf.sprintf "%s: no intersection number %d (there are %d)"
                     (if real then "INT" else "APP") k (List.length all))

(* the foot of the perpendicular and the nearest point *)
let foot_t (x1, y1) (x2, y2) (px, py) =
  let dx = x2 -. x1 and dy = y2 -. y1 in
  let l = dx *. dx +. dy *. dy in
  if l = 0. then None else Some (((px -. x1) *. dx +. (py -. y1) *. dy) /. l)

let along (x1, y1) (x2, y2) t = (x1 +. t *. (x2 -. x1), y1 +. t *. (y2 -. y1))

let perpendicular p e (px, py) =
  let segs = segments p e in
  let inside = List.find_map (fun (a, b) ->
      match foot_t a b (px, py) with
      | Some t when t >= -. eps && t <= 1. +. eps -> Some (along a b t)
      | _ -> None) segs in
  match inside, segs with
  | Some (x, y), _ -> (C x, C y)
  | None, [ (a, b) ] ->
    (match foot_t a b (px, py) with
     | Some t -> let (x, y) = along a b t in (C x, C y)
     | None -> err p "PER: the segment has length 0")
  | None, _ -> err p "PER: the perpendicular does not fall on any segment"

let nearest p e (px, py) =
  let best = ref None in
  List.iter (fun (a, b) ->
      let t = match foot_t a b (px, py) with
        | Some t -> Float.max 0. (Float.min 1. t) | None -> 0. in
      let (x, y) = along a b t in
      let d = (x -. px) *. (x -. px) +. (y -. py) *. (y -. py) in
      match !best with
      | Some (bd, _) when bd <= d -> ()
      | _ -> best := Some (d, (x, y))) (segments p e);
  match !best with Some (_, (x, y)) -> (C x, C y) | None -> err p "NEA: empty entity"

(* ---- arcs and circles ---- *)
let two_pi = 2. *. Float.pi
(* angle in [0, 2pi) *)
let norm a = let r = Float.rem a two_pi in if r < 0. then r +. two_pi else r
let apoint (cx, cy, r, a0, sw) t = let a = a0 +. sw *. t in (cx +. r *. cos a, cy +. r *. sin a)
let angle_of (cx, cy) (x, y) = Float.atan2 (y -. cy) (x -. cx)
let is_full sw = Float.abs sw >= two_pi -. 1e-12

(* does the angle a lie on the arc? *)
let on_arc (_, _, _, a0, sw) a =
  if is_full sw then true
  else begin
    let d = if sw > 0. then norm (a -. a0) else norm (a0 -. a) in
    let d = if d > two_pi -. 1e-9 then 0. else d in
    d <= Float.abs sw +. 1e-9
  end

(* drop the vertices that round to the same pixel as the previous one (and, in a
   closed line, the last if it rounds to the first) *)
let dedupe_round ~closed pts =
  let rd (x, y) = (Float.round x, Float.round y) in
  let rec go prev = function
    | [] -> []
    | q :: r -> if Some (rd q) = prev then go prev r else q :: go (Some (rd q)) r in
  let pts = go None pts in
  match List.rev pts, pts with
  | last :: (_ :: _ as rest), first :: _ when closed && rd last = rd first -> List.rev rest
  | _ -> pts

(* the number of segments of an arc of radius r and sweep sw *)
let arc_count r sw =
  let step = if r > 0.5 then 2. *. Float.acos (1. -. 0.5 /. r) else Float.pi /. 2. in
  let byflecca = int_of_float (Float.ceil (Float.abs sw /. step)) in
  let min4 = int_of_float (Float.ceil (Float.abs sw *. 8. /. Float.pi -. 1e-9)) in
  max byflecca min4

(* the flattened points: n segments *)
let flatten p ?nseg ((_, _, r, _, sw) as a) =
  let full = is_full sw in
  let n = match nseg with Some n -> n | None -> arc_count r sw in
  if n < 1 || (full && n < 3) then err p "NSEG: too few segments";
  let pts = List.init (if full then n else n + 1) (fun i -> apoint a (float i /. float n)) in
  let pts = dedupe_round ~closed:full pts in
  if List.length pts < (if full then 3 else 2) then err p "the arc or circle is too small to be drawn";
  pts

let circle3 p (ax, ay) (bx, by) (cx, cy) =
  let d = 2. *. (ax *. (by -. cy) +. bx *. (cy -. ay) +. cx *. (ay -. by)) in
  if Float.abs d < 1e-9 then err p "the three points are on a line";
  let a2 = ax *. ax +. ay *. ay and b2 = bx *. bx +. by *. by and c2 = cx *. cx +. cy *. cy in
  let ux = (a2 *. (by -. cy) +. b2 *. (cy -. ay) +. c2 *. (ay -. by)) /. d
  and uy = (a2 *. (cx -. bx) +. b2 *. (ax -. cx) +. c2 *. (bx -. ax)) /. d in
  (ux, uy, Float.hypot (ax -. ux) (ay -. uy))

(* ---- B-splines ---- *)
(* a span of the uniform cubic B-spline of the control points a b c d, as a Bezier
   curve *)
let bezier (ax, ay) (bx, by) (cx, cy) (dx, dy) =
  ((( ax +. 4. *. bx +. cx) /. 6., (ay +. 4. *. by +. cy) /. 6.),
   ((2. *. bx +. cx) /. 3., (2. *. by +. cy) /. 3.),
   ((bx +. 2. *. cx) /. 3., (by +. 2. *. cy) /. 3.),
   ((bx +. 4. *. cx +. dx) /. 6., (by +. 4. *. cy +. dy) /. 6.))

let lerp (x1, y1) (x2, y2) t = (x1 +. t *. (x2 -. x1), y1 +. t *. (y2 -. y1))

(* the points of a flattened Bezier curve after its first point: adaptive, the
   control polygon is at most 2/3 of a pixel from the chord (the curve is then at
   most half a pixel from it), or n equal steps of the parameter *)
let flat_bezier ?nseg (p0, p1, p2, p3) =
  match nseg with
  | Some n ->
    List.init n (fun i ->
        let t = float (i + 1) /. float n in
        let a = lerp p0 p1 t and b = lerp p1 p2 t and c = lerp p2 p3 t in
        lerp (lerp a b t) (lerp b c t) t)
  | None ->
    let dist (x0, y0) (x1, y1) (px, py) =
      let dx = x1 -. x0 and dy = y1 -. y0 in
      let l = Float.hypot dx dy in
      if l = 0. then Float.hypot (px -. x0) (py -. y0)
      else Float.abs (dx *. (py -. y0) -. dy *. (px -. x0)) /. l in
    let rec go depth (p0, p1, p2, p3) =
      if depth >= 12 || Float.max (dist p0 p3 p1) (dist p0 p3 p2) <= 2. /. 3. then [ p3 ]
      else begin
        let a = lerp p0 p1 0.5 and b = lerp p1 p2 0.5 and c = lerp p2 p3 0.5 in
        let d = lerp a b 0.5 and e = lerp b c 0.5 in
        let m = lerp d e 0.5 in
        go (depth + 1) (p0, a, d, m) @ go (depth + 1) (m, e, c, p3)
      end in
    go 0 (p0, p1, p2, p3)

let spline p ?nseg ~closed (ctl : (float * float) list) =
  let pts = Array.of_list ctl in
  let n = Array.length pts in
  (* the control points of the spans: the mirror images of the second and of the
     last but one point at the ends of an open spline, the cyclic sequence of a
     closed one *)
  let q =
    if closed then Array.init (n + 3) (fun i -> pts.(i mod n))
    else begin
      let (x0, y0) = pts.(0) and (x1, y1) = pts.(1)
      and (xl, yl) = pts.(n - 1) and (xm, ym) = pts.(n - 2) in
      Array.concat [ [| (2. *. x0 -. x1, 2. *. y0 -. y1) |]; pts;
                     [| (2. *. xl -. xm, 2. *. yl -. ym) |] ]
    end in
  let spans = Array.length q - 3 in
  let start = let (a, _, _, _) = bezier q.(0) q.(1) q.(2) q.(3) in a in
  let rest = List.concat (List.init spans (fun i ->
      flat_bezier ?nseg (bezier q.(i) q.(i + 1) q.(i + 2) q.(i + 3)))) in
  let all = dedupe_round ~closed (start :: rest) in
  if List.length all < (if closed then 3 else 2) then err p "the spline is too small to be drawn";
  all

let arc_of p e = match e.arc with
  | Some a -> a
  | None -> err p "this operation needs an arc or a circle"

let osnap_kw = [ "MID"; "CEN"; "NOD"; "END"; "QUA"; "INT"; "APP"; "PER"; "TAN"; "NEA";
                 "M2P"; "MTP"; "FRO"; "FROM"; "TK" ]

let rec point ~prev : pt =
  let p = pos () in
  match peek () with
  | Sym "@" ->
    ignore (next ());
    (match prev with
     | None -> err p "a relative coordinate needs a previous point in the command"
     | Some b -> rel ~base:b)
  | Sym ".X" -> ignore (next ()); let q = point ~prev in let y = number () in (fst q, y)
  | Sym ".Y" -> ignore (next ()); let q = point ~prev in let x = number () in (x, snd q)
  | Num _ | Sym "-" | Sym "+" | Ph ('i', _) ->
    let x = number () in
    expect_sym ",";
    let y = number () in
    (x, y)
  | Id k when List.mem (up k) osnap_kw -> ignore (next ()); osnap p (up k) ~prev
  | _ -> err p "point expected"

(* after the '@': dx,dy  or  dist<angle, relative to [base] *)
and rel ~base : pt =
  let p = pos () in
  let a = number () in
  if sym "," then begin
    let b = number () in
    (add_v p (fst base) a, add_v p (snd base) b)
  end else if sym "<" then begin
    let g = number () in
    let d = st p a and g = st p g *. Float.pi /. 180. in
    (add_v p (fst base) (C (d *. cos g)), add_v p (snd base) (C (d *. sin g)))
  end else err p "',' or '<' expected"

and osnap p k ~prev : pt =
  expect_sym "(";
  let r =
    match k with
    | "MID" ->
      let e = entity () in
      if e.point then err p "MID: a point has no middle point";
      (match e.arc with
       | Some ((_, _, _, _, sw) as a) ->
         if is_full sw then err p "MID: a circle has no middle point";
         let (x, y) = apoint a 0.5 in (C x, C y)
       | None ->
         if e.nseg <> 1 then err p "MID needs a line of one segment (it is ambiguous otherwise)";
         let (x0, y0) = vertex p e 0 and (x1, y1) = vertex p e 1 in
         (avg_v p x0 x1, avg_v p y0 y1))
    | "NOD" ->
      let e = entity () in
      if not e.point then err p "NOD needs a POINT entity";
      vertex p e 0
    | "END" ->
      let e = entity () in
      if e.arc <> None then begin
        let a = arc_of p e in
        let (_, _, _, _, sw) = a in
        if is_full sw then err p "END: a circle has no end points";
        if not (sym ",") then err p "END of an arc needs END(e,0) (start) or END(e,1) (end)";
        let k = integer () in
        if k > 1 then err p "END of an arc: the index is 0 (start) or 1 (end)";
        let (x, y) = apoint a (float k) in (C x, C y)
      end
      else if sym "," then vertex p e (integer ())
      else if e.point then vertex p e 0
      else err p "END of a line needs the index of the vertex: END(e,0) is the start"
    | "CEN" ->
      let e = entity () in
      let (cx, cy, _, _, _) = arc_of p e in (C cx, C cy)
    | "QUA" ->
      let e = entity () in
      let ((cx, cy, r, _, _) as a) = arc_of p e in
      expect_sym ",";
      let k = integer () in
      let qs = List.filter (fun q -> on_arc a (float q *. Float.pi /. 2.)) [ 0; 1; 2; 3 ] in
      (match List.nth_opt qs k with
       | Some q -> let g = float q *. Float.pi /. 2. in (C (cx +. r *. cos g), C (cy +. r *. sin g))
       | None -> err p (Printf.sprintf "QUA: no quadrant number %d (the arc has %d)" k (List.length qs)))
    | "TAN" ->
      let e = entity () in
      let ((cx, cy, r, _, _) as a) = arc_of p e in
      let q = ref None and k = ref 0 in
      if sym "," then begin
        (match !toks with
         | (_, Num _) :: (_, Sym ")") :: _ -> k := integer ()
         | _ ->
           q := Some (point ~prev);
           if sym "," then k := integer ())
      end;
      let q = match !q, prev with
        | Some q, _ | None, Some q -> q
        | None, None -> err p "TAN needs a point: TAN(e,p), or a previous point in the command" in
      let (px, py) = (st p (fst q), st p (snd q)) in
      let d = Float.hypot (cx -. px) (cy -. py) in
      if d <= r +. 1e-9 then err p "TAN: the point is not outside the circle";
      if !k > 1 then err p "TAN: the index is 0 (the tangent on the left looking at the centre) or 1";
      let phi = Float.atan2 (cy -. py) (cx -. px) and del = Float.asin (r /. d) in
      let g = if !k = 0 then phi -. del else phi +. del in
      let len = Float.sqrt (d *. d -. r *. r) in
      let (tx, ty) = (px +. len *. cos g, py +. len *. sin g) in
      if not (on_arc a (angle_of (cx, cy) (tx, ty))) then err p "TAN: the point of tangency is not on the arc";
      (C tx, C ty)
    | "INT" | "APP" ->
      let e1 = entity () in
      expect_sym ",";
      let e2 = entity () in
      if k = "APP" && (e1.arc <> None || e2.arc <> None) then
        err p "APP needs lines, not arcs or circles";
      let n = if sym "," then integer () else 0 in
      intersection p ~real:(k = "INT") e1 e2 n
    | "PER" | "NEA" ->
      let e = entity () in
      let q =
        if sym "," then point ~prev
        else match prev with
          | Some q -> q
          | None -> err p (k ^ " needs a point: PER(e,p), or a previous point in the command") in
      let q = (st p (fst q), st p (snd q)) in
      if k = "PER" then perpendicular p e q else nearest p e q
    | "M2P" | "MTP" ->
      let a = point ~prev in
      expect_sym ";";
      let b = point ~prev in
      (avg_v p (fst a) (fst b), avg_v p (snd a) (snd b))
    | "FRO" | "FROM" ->
      let b = point ~prev in
      expect_sym ",";
      expect_sym "@";
      rel ~base:b
    | _ (* TK *) ->
      let cur = ref (point ~prev) in
      while sym "," do
        expect_sym "@";
        cur := rel ~base:!cur
      done;
      !cur in
  expect_sym ")";
  r

let starts_point () =
  match peek () with
  | Num _ | Sym "-" | Sym "+" | Sym "@" | Sym ".X" | Sym ".Y" | Ph ('i', _) -> true
  | Id k -> List.mem (up k) osnap_kw
  | _ -> false

(* ------------------------------ translation ------------------------------ *)
let kwl l = match peek () with
  | Id k when List.mem (up k) l -> ignore (next ()); true
  | _ -> false

(* ARC and CIRCLE: constant points only; the result is the arc (centre, radius,
   start angle, sweep) and the number of segments, if given *)
let arc_command p ~circle =
  let prev = ref None in
  let cpt () =
    let q = point ~prev:!prev in
    let f = (st p (fst q), st p (snd q)) in
    prev := Some (C (fst f), C (snd f)); f in
  let num () = st p (number ()) in
  let a =
    if circle then begin
      match !toks with
      | (_, Num n) :: (_, Id k) :: _ when (n = 3. || n = 2.) && up k = "P" ->
        ignore (next ()); ignore (next ());
        if n = 3. then begin
          let a = cpt () in let b = cpt () in let c = cpt () in
          let (cx, cy, r) = circle3 p a b c in (cx, cy, r, 0., two_pi)
        end else begin
          let (x1, y1) = cpt () in let (x2, y2) = cpt () in
          (( x1 +. x2) /. 2., (y1 +. y2) /. 2., Float.hypot (x2 -. x1) (y2 -. y1) /. 2., 0., two_pi)
        end
      | _ ->
        ignore (kwl [ "C"; "CE"; "CENTER" ]);
        let (cx, cy) = cpt () in
        let r = if kwl [ "D"; "DIAMETER" ] then num () /. 2.
          else (ignore (kwl [ "R"; "RADIUS" ]); num ()) in
        (cx, cy, r, 0., two_pi)
    end else begin
      (* the arc goes from the start to the end counterclockwise on the screen:
         with the angle of the atan2 (y down) that is the decreasing direction *)
      let with_end (cx, cy) (sx, sy) =
        let r = Float.hypot (sx -. cx) (sy -. cy) in
        let a0 = angle_of (cx, cy) (sx, sy) in
        if kwl [ "E" ] then begin
          let e = cpt () in
          let d = norm (a0 -. angle_of (cx, cy) e) in
          if d < 1e-9 then err p "ARC: the end is on the ray of the start";
          (cx, cy, r, a0, -. d)
        end else if kwl [ "A"; "ANGLE" ] then begin
          let g = num () *. Float.pi /. 180. in
          if g = 0. || Float.abs g > two_pi then err p "ARC: the angle must be between 0 and 360 degrees";
          (cx, cy, r, a0, -. g)
        end else err p "E (end point) or A (angle) expected" in
      if kwl [ "C"; "CE"; "CENTER" ] then begin
        let c = cpt () in
        if not (kwl [ "S"; "ST"; "START" ]) then err p "S (start point) expected";
        let s0 = cpt () in with_end c s0
      end else if kwl [ "S"; "ST"; "START" ] then begin
        let s0 = cpt () in
        if not (kwl [ "C"; "CE"; "CENTER" ]) then err p "C (centre) expected";
        let c = cpt () in with_end c s0
      end else begin
        let a = cpt () in let b = cpt () in let c = cpt () in
        let (cx, cy, r) = circle3 p a b c in
        let a0 = angle_of (cx, cy) a in
        let pb = norm (angle_of (cx, cy) b -. a0) and pc = norm (angle_of (cx, cy) c -. a0) in
        if pc < 1e-9 || pb < 1e-9 || Float.abs (pb -. pc) < 1e-9 then err p "ARC: two of the three points coincide";
        (* clockwise through b if b comes before c, counterclockwise otherwise *)
        (cx, cy, r, a0, if pb < pc then pc else pc -. two_pi)
      end
    end in
  let (_, _, r, _, _) = a in
  if r <= 0. then err p "the radius must be positive";
  let nseg = if kwl [ "NSEG" ] then Some (integer ()) else None in
  (a, flatten p ?nseg a)

(* a piece of a command: a point, a line or a closed line *)
type piece = { pts : pt array; closed : bool; is_point : bool }
(* the result of a command: its pieces (more than one only for an array), the arc
   or circle, if it is one, whether it is HIDDEN and whether it is an array *)
type cmd = { pieces : piece list; carc : (float * float * float * float * float) option;
             hidden : bool; cgroup : bool;
             cregion : (float * float) array list   (* the loops, if it is a region *) }

let poly ?(closed = false) pts = { pts = Array.of_list pts; closed; is_point = false }
let fpts l = List.map (fun (x, y) -> (C x, C y)) l

(* a point with constant coordinates *)
let cpoint p ~prev =
  let q = point ~prev:!prev in
  let f = (st p (fst q), st p (snd q)) in
  prev := Some (C (fst f), C (snd f)); f

let dist_seg (x0, y0) (x1, y1) (px, py) =
  let dx = x1 -. x0 and dy = y1 -. y0 in
  let l = dx *. dx +. dy *. dy in
  let t = if l = 0. then 0. else Float.max 0. (Float.min 1. (((px -. x0) *. dx +. (py -. y0) *. dy) /. l)) in
  Float.hypot (px -. x0 -. t *. dx) (py -. y0 -. t *. dy)

let rectangle p =
  let prev = ref None in
  let q1 = point ~prev:None in
  prev := Some q1;
  let q2 = point ~prev:!prev in
  let r = if kwl [ "R" ] then Some (st p (number ())) else None in
  let nseg = if kw "NSEG" then Some (integer ()) else None in
  match r with
  | None ->
    let (x1, y1) = q1 and (x2, y2) = q2 in
    poly ~closed:true [ (x1, y1); (x2, y1); (x2, y2); (x1, y2) ]
  | Some r ->
    let (x1, y1) = (st p (fst q1), st p (snd q1)) and (x2, y2) = (st p (fst q2), st p (snd q2)) in
    let xl = Float.min x1 x2 and xr = Float.max x1 x2 and yt = Float.min y1 y2 and yb = Float.max y1 y2 in
    if xr -. xl < 1e-9 || yb -. yt < 1e-9 then err p "RECTANGLE: the corners are on a line";
    if r <= 0. then err p "RECTANGLE: the radius must be positive";
    if 2. *. r > Float.min (xr -. xl) (yb -. yt) +. 1e-9 then
      err p "RECTANGLE: the radius is larger than half of the shorter side";
    let q = Float.pi /. 2. in
    let n = match nseg with Some n -> n | None -> arc_count r q in
    if n < 1 then err p "NSEG: at least one segment per corner";
    let corner cx cy a0 = List.init (n + 1) (fun i -> apoint (cx, cy, r, a0, q) (float i /. float n)) in
    let pts = corner (xr -. r) (yt +. r) (-. q) @ corner (xr -. r) (yb -. r) 0.
              @ corner (xl +. r) (yb -. r) q @ corner (xl +. r) (yt +. r) (2. *. q) in
    poly ~closed:true (fpts (dedupe_round ~closed:true pts))

let polygon p =
  let n = integer () in
  if n < 3 || n > 64 then err p "POLYGON: the number of sides is between 3 and 64";
  let prev = ref None in
  let fn = float n in
  let pts =
    if kwl [ "EDGE" ] then begin
      let (ax, ay) = cpoint p ~prev in
      let (bx, by) = cpoint p ~prev in
      let sd = Float.hypot (bx -. ax) (by -. ay) in
      if sd = 0. then err p "POLYGON: the side has length 0";
      (* the centre is on the left of the side, as seen on the screen *)
      let ap = sd /. (2. *. Float.tan (Float.pi /. fn)) in
      let cx = (ax +. bx) /. 2. +. (by -. ay) /. sd *. ap
      and cy = (ay +. by) /. 2. -. (bx -. ax) /. sd *. ap in
      List.init n (fun k ->
          let f = -. 2. *. Float.pi *. float k /. fn in
          let wx = ax -. cx and wy = ay -. cy in
          (cx +. cos f *. wx -. sin f *. wy, cy +. sin f *. wx +. cos f *. wy))
    end else begin
      ignore (kwl [ "C"; "CE"; "CENTER" ]);
      let (cx, cy) = cpoint p ~prev in
      let r = st p (number ()) in
      if r <= 0. then err p "POLYGON: the radius must be positive";
      let circ = kwl [ "C" ] in
      ignore (kwl [ "I" ]);
      let a0 = if kwl [ "ANGLE" ] then -. st p (number ()) *. Float.pi /. 180. else 0. in
      let rad = if circ then r /. Float.cos (Float.pi /. fn) else r in
      let t0 = if circ then a0 -. Float.pi /. fn else a0 in
      List.init n (fun k ->
          let t = t0 -. 2. *. Float.pi *. float k /. fn in
          (cx +. rad *. cos t, cy +. rad *. sin t))
    end in
  poly ~closed:true (fpts pts)

let ellipse p =
  let prev = ref None in
  let (cx, cy), (px, py) =
    if kwl [ "AXIS" ] then begin
      let (ax, ay) = cpoint p ~prev in
      let (bx, by) = cpoint p ~prev in
      (((ax +. bx) /. 2., (ay +. by) /. 2.), (ax, ay))
    end else begin
      ignore (kwl [ "C"; "CE"; "CENTER" ]);
      let c = cpoint p ~prev in
      let e = cpoint p ~prev in
      (c, e)
    end in
  let ux = px -. cx and uy = py -. cy in
  let a = Float.hypot ux uy in
  if a = 0. then err p "ELLIPSE: the axis has length 0";
  let b = if kwl [ "RATIO" ] then a *. st p (number ()) else st p (number ()) in
  if b <= 0. then err p "ELLIPSE: the other semi-axis must be positive";
  let nseg = if kw "NSEG" then Some (integer ()) else None in
  let vx = -. uy *. b /. a and vy = ux *. b /. a in
  let at t = (cx +. ux *. cos t +. vx *. sin t, cy +. uy *. cos t +. vy *. sin t) in
  let ok n =
    let good = ref true in
    for i = 0 to n - 1 do
      let t0 = 2. *. Float.pi *. float i /. float n and t1 = 2. *. Float.pi *. float (i + 1) /. float n in
      if dist_seg (at t0) (at t1) (at ((t0 +. t1) /. 2.)) > 0.5 then good := false
    done;
    !good in
  let n = match nseg with
    | Some n -> if n < 3 then err p "NSEG: an ellipse needs at least 3 segments" else n
    | None -> let n = ref 16 in while !n < 1024 && not (ok !n) do n := 2 * !n done; !n in
  let pts = dedupe_round ~closed:true (List.init n (fun i -> at (2. *. Float.pi *. float i /. float n))) in
  if List.length pts < 3 then err p "the ellipse is too small to be drawn";
  poly ~closed:true (fpts pts)

(* ---- regions: the planar arrangement of closed lines ---- *)
(* A region is a list of loops of vertices (even-odd rule: a loop inside another
   one is a hole).  BOUNDARY, UNION, INTERSECT and SUBTRACT work on the polygons
   that are drawn, so all vertices are first rounded to the pixel grid.  The
   segments are cut at their crossings and at the end points that lie on them;
   nodes closer than [tol] are one node, so gaps and slivers of less than half a
   pixel are closed.  The cells (faces) of the resulting planar graph are then
   selected, and the boundary between the selected cells is the result: a cell
   boundary shared by two selected cells cancels out.  This also makes the
   coincident edges and the touching shapes ordinary cases. *)
let tol = 0.5
let rpt (x, y) = (Float.round x, Float.round y)

(* even-odd test of a point against loops *)
let in_loops loops (px, py) =
  let c = ref false in
  List.iter (fun l ->
      List.iter (fun ((x1, y1), (x2, y2)) ->
          if (y1 > py) <> (y2 > py) then begin
            let x = x1 +. (py -. y1) *. (x2 -. x1) /. (y2 -. y1) in
            if x > px then c := not !c
          end) (loop_edges l)) loops;
  !c

(* a cell: the outer cycle of nodes and the cycles of the components inside it *)
type face = { outer : int array; holes : int array list }
type graph = { xy : (float * float) array; nbr : int array array; faces : face list;
               dangling : (float * float) list }

let index_of a x = let r = ref (-1) in Array.iteri (fun i y -> if y = x then r := i) a; !r

let arrangement (segs : ((float * float) * (float * float)) list) : graph =
  let segs = Array.of_list (List.filter (fun (a, b) -> a <> b) segs) in
  let ns = Array.length segs in
  let pts = Hashtbl.create 64 and np = ref 0 in
  let node (qx, qy) =
    let best = ref (-1) and bd = ref infinity in
    for i = 0 to !np - 1 do
      let (a, b) = Hashtbl.find pts i in
      let d = Float.hypot (a -. qx) (b -. qy) in
      if d <= tol && d < !bd then begin best := i; bd := d end
    done;
    if !best >= 0 then !best else begin Hashtbl.add pts !np (qx, qy); incr np; !np - 1 end in
  let ends = Array.map (fun (a, b) -> let na = node a in let nb = node b in (na, nb)) segs in
  (* the nodes on each segment, with their parameter along it *)
  let splits = Array.init ns (fun i -> let (a, b) = ends.(i) in ref [ (0., a); (1., b) ]) in
  for i = 0 to ns - 1 do
    for j = i + 1 to ns - 1 do
      let ((x1, y1), (x2, y2)) = segs.(i) and ((x3, y3), (x4, y4)) = segs.(j) in
      let dx1 = x2 -. x1 and dy1 = y2 -. y1 and dx2 = x4 -. x3 and dy2 = y4 -. y3 in
      let d = dx1 *. dy2 -. dy1 *. dx2 in
      if Float.abs d > 1e-12 then begin
        let t = ((x3 -. x1) *. dy2 -. (y3 -. y1) *. dx2) /. d in
        let u = ((x3 -. x1) *. dy1 -. (y3 -. y1) *. dx1) /. d in
        if t > -1e-9 && t < 1. +. 1e-9 && u > -1e-9 && u < 1. +. 1e-9 then begin
          let k = node (x1 +. t *. dx1, y1 +. t *. dy1) in
          splits.(i) := (t, k) :: !(splits.(i));
          splits.(j) := (u, k) :: !(splits.(j))
        end
      end
    done
  done;
  (* an end point of another segment that lies on this one (a T, or an overlap) *)
  for i = 0 to ns - 1 do
    let ((x1, y1), (x2, y2)) = segs.(i) in
    let dx = x2 -. x1 and dy = y2 -. y1 in
    let l2 = dx *. dx +. dy *. dy in
    for j = 0 to ns - 1 do
      if j <> i then begin
        let (ja, jb) = ends.(j) in
        List.iter (fun k ->
            let (px, py) = Hashtbl.find pts k in
            let t = ((px -. x1) *. dx +. (py -. y1) *. dy) /. l2 in
            if t > 0. && t < 1. then begin
              let fx = x1 +. t *. dx and fy = y1 +. t *. dy in
              if Float.hypot (px -. fx) (py -. fy) <= tol then splits.(i) := (t, k) :: !(splits.(i))
            end) [ ja; jb ]
      end
    done
  done;
  let edges = Hashtbl.create 64 in
  Array.iter (fun sp ->
      let rec go = function
        | (_, a) :: ((_, b) :: _ as r) ->
          if a <> b then Hashtbl.replace edges (min a b, max a b) ();
          go r
        | _ -> () in
      go (List.sort (fun (a, _) (b, _) -> compare a b) !sp)) splits;
  let n = !np in
  let adj = Array.make n [] in
  Hashtbl.iter (fun (a, b) () -> adj.(a) <- b :: adj.(a); adj.(b) <- a :: adj.(b)) edges;
  let xy = Array.init n (fun i -> Hashtbl.find pts i) in
  (* the loose ends, then the removal of the dangling chains: they are no cell *)
  let dangling = ref [] in
  for v = 0 to n - 1 do if List.length adj.(v) = 1 then dangling := xy.(v) :: !dangling done;
  let alive = Array.make n true in
  let changed = ref true in
  while !changed do
    changed := false;
    for v = 0 to n - 1 do
      if alive.(v) && List.length adj.(v) <= 1 then begin
        alive.(v) <- false; changed := true;
        List.iter (fun w -> adj.(w) <- List.filter (fun x -> x <> v) adj.(w)) adj.(v);
        adj.(v) <- []
      end
    done
  done;
  (* the neighbours of each node by increasing angle *)
  let nbr = Array.init n (fun v ->
      let (x, y) = xy.(v) in
      let ang w = let (wx, wy) = xy.(w) in Float.atan2 (wy -. y) (wx -. x) in
      Array.of_list (List.sort (fun a b -> compare (ang a) (ang b)) adj.(v))) in
  (* the cycles of the half edges: after u->v comes, at v, the first edge clockwise
     from v->u; the cell is then always at the same side *)
  let next u v =
    let a = nbr.(v) in
    let m = Array.length a in
    a.((index_of a u - 1 + m) mod m) in
  let seen = Hashtbl.create 64 in
  let cycles = ref [] in
  for u = 0 to n - 1 do
    Array.iter (fun v ->
        if not (Hashtbl.mem seen (u, v)) then begin
          let cyc = ref [] and a = ref u and b = ref v in
          while not (Hashtbl.mem seen (!a, !b)) do
            Hashtbl.add seen (!a, !b) ();
            cyc := !a :: !cyc;
            let c = next !a !b in
            a := !b; b := c
          done;
          cycles := Array.of_list (List.rev !cyc) :: !cycles
        end) nbr.(u)
  done;
  let area c =
    let m = Array.length c in
    let s = ref 0. in
    for i = 0 to m - 1 do
      let (x1, y1) = xy.(c.(i)) and (x2, y2) = xy.(c.((i + 1) mod m)) in
      s := !s +. (x1 *. y2 -. x2 *. y1)
    done;
    !s /. 2. in
  (* the cycles of positive area bound a cell; each connected component has one
     of negative area, the outline of its outside *)
  let bounded = Array.of_list (List.filter (fun c -> area c > 1e-9) !cycles) in
  let outers = List.filter (fun c -> area c < -1e-9) !cycles in
  let comp = Array.make n (-1) in
  let nc = ref 0 in
  for v = 0 to n - 1 do
    if alive.(v) && comp.(v) < 0 then begin
      let stack = ref [ v ] in
      comp.(v) <- !nc;
      while !stack <> [] do
        (match !stack with
         | u :: r ->
           stack := r;
           List.iter (fun w -> if comp.(w) < 0 then begin comp.(w) <- !nc; stack := w :: !stack end) adj.(u)
         | [] -> ())
      done;
      incr nc
    end
  done;
  (* a component inside a cell of another one is a hole of the smallest such cell *)
  let nb = Array.length bounded in
  let areas = Array.map area bounded in
  let holes = Array.make nb [] in
  List.iter (fun o ->
      let oc = comp.(o.(0)) and v = xy.(o.(0)) in
      let best = ref (-1) and ba = ref infinity in
      Array.iteri (fun i c ->
          if comp.(c.(0)) <> oc && areas.(i) < !ba
             && in_loops [ Array.map (fun k -> xy.(k)) c ] v then begin best := i; ba := areas.(i) end) bounded;
      if !best >= 0 then holes.(!best) <- o :: holes.(!best)) outers;
  { xy; nbr; dangling = !dangling;
    faces = Array.to_list (Array.mapi (fun i c -> { outer = c; holes = holes.(i) }) bounded) }

let face_loops g f =
  let pts c = Array.map (fun k -> g.xy.(k)) c in
  pts f.outer :: List.map pts f.holes

(* a point inside a cell: the middle of the first interval of the scan line in the
   middle of the widest gap between the y of the vertices *)
let sample_point loops =
  let ys = List.sort_uniq compare (List.concat_map (fun l -> Array.to_list (Array.map snd l)) loops) in
  let rec gaps = function a :: (b :: _ as r) -> (b -. a, (a +. b) /. 2.) :: gaps r | _ -> [] in
  match List.sort (fun (a, _) (b, _) -> compare b a) (gaps ys) with
  | [] -> None
  | (_, y) :: _ ->
    let xs = List.sort compare (List.concat_map (fun l ->
        List.filter_map (fun ((x1, y1), (x2, y2)) ->
            if (y1 > y) <> (y2 > y) then Some (x1 +. (y -. y1) *. (x2 -. x1) /. (y2 -. y1)) else None)
          (loop_edges l)) loops) in
    (match xs with a :: b :: _ -> Some ((a +. b) /. 2., y) | _ -> None)

(* a loop without repeated, collinear or spike vertices; [] if nothing is left *)
let clean_loop l =
  let l = dedupe_round ~closed:true (List.map rpt l) in
  let rec pass l =
    let a = Array.of_list l in
    let n = Array.length a in
    if n < 3 then []
    else begin
      let keep = List.filter (fun i ->
          let (px, py) = a.((i + n - 1) mod n) and (cx, cy) = a.(i) and (nx, ny) = a.((i + 1) mod n) in
          let cr = (cx -. px) *. (ny -. cy) -. (cy -. py) *. (nx -. cx) in
          let dot = (cx -. px) *. (nx -. cx) +. (cy -. py) *. (ny -. cy) in
          not (Float.abs cr < 1e-9 && dot > 0.)) (List.init n Fun.id) in
      if List.length keep = n then l else pass (List.map (fun i -> a.(i)) keep)
    end in
  let l = pass l in
  if List.length l < 3 then [] else l

(* the boundary of the selected cells, as loops; a half edge that has its twin in
   a selected cell too is inside the result and goes away *)
let merge_faces p g (sel : face list) =
  let h = Hashtbl.create 64 in
  let add c =
    let m = Array.length c in
    for i = 0 to m - 1 do Hashtbl.replace h (c.(i), c.((i + 1) mod m)) () done in
  List.iter (fun f -> add f.outer; List.iter add f.holes) sel;
  let rem = Hashtbl.create 64 in
  Hashtbl.iter (fun (u, v) () -> if not (Hashtbl.mem h (v, u)) then Hashtbl.replace rem (u, v) ()) h;
  let keys = List.sort compare (Hashtbl.fold (fun k () a -> k :: a) rem []) in
  let loops = ref [] in
  List.iter (fun (u0, v0) ->
      if Hashtbl.mem rem (u0, v0) then begin
        let cyc = ref [] and a = ref u0 and b = ref v0 and ok = ref true in
        while !ok && Hashtbl.mem rem (!a, !b) do
          Hashtbl.remove rem (!a, !b);
          cyc := !a :: !cyc;
          let arr = g.nbr.(!b) in
          let m = Array.length arr in
          let k = index_of arr !a in
          let rec pick i =
            if i >= m then None
            else begin
              let w = arr.((k - 1 - i + 2 * m) mod m) in
              if Hashtbl.mem rem (!b, w) then Some w else pick (i + 1)
            end in
          (match pick 0 with Some w -> a := !b; b := w | None -> ok := false)
        done;
        loops := List.rev !cyc :: !loops
      end) keys;
  let loops = List.filter_map (fun l ->
      match clean_loop (List.map (fun k -> g.xy.(k)) l) with
      | [] -> None
      | c -> Some (Array.of_list c)) (List.rev !loops) in
  if loops = [] then err p "the result is empty";
  loops

(* the loops of a closed entity with constant points, or of a region *)
let region_loops p e =
  if e.loops <> [] then e.loops
  else match e.geom with
    | Some g when e.closed && not e.point -> [ Array.map rpt g ]
    | _ -> err p "this operation needs closed entities with constant points (no :i(...))"

(* UNION, INTERSECT, SUBTRACT: [keep] tells from the "inside the operand i" flags
   whether a cell is in the result *)
let region_op p (ops : (float * float) array list list) keep =
  let g = arrangement (List.concat_map (List.concat_map loop_edges) ops) in
  let sel = List.filter (fun f ->
      match sample_point (face_loops g f) with
      | None -> false
      | Some q -> keep (Array.of_list (List.map (fun loops -> in_loops loops q) ops))) g.faces in
  merge_faces p g sel

(* BOUNDARY: the cell that contains the point, bounded by all these entities *)
let boundary p q (es : ent list) =
  let g = arrangement (List.concat_map (fun e ->
      List.map (fun (a, b) -> (rpt a, rpt b)) (segments p e)) es) in
  match List.filter (fun f -> in_loops (face_loops g f) q) g.faces with
  | f :: _ -> merge_faces p g [ f ]
  | [] ->
    let near = List.filteri (fun i _ -> i < 3) (List.sort (fun (x1, y1) (x2, y2) ->
        compare (Float.hypot (x1 -. fst q) (y1 -. snd q)) (Float.hypot (x2 -. fst q) (y2 -. snd q))) g.dangling) in
    err p ("BOUNDARY: the point is not inside a closed area"
           ^ (if near = [] then ""
              else "; loose ends near " ^ String.concat " " (List.map (fun (x, y) -> Printf.sprintf "%g,%g" x y) near)))

(* the entities of a command: any number of :e names, or ALL (every entity with
   constant points known until now, HIDDEN ones too) *)
let ent_names p ~all =
  if all && kw "ALL" then
    Hashtbl.fold (fun _ e a -> if e.geom <> None && (not e.group) && not e.point then e :: a else a) env []
  else begin
    let l = ref [] in
    while (match peek () with Ph ('e', _) -> true | _ -> false) do l := entity () :: !l done;
    if !l = [] then err p ":e name expected";
    List.rev !l
  end

let boundary_cmd p =
  let prev = ref None in
  let q = cpoint p ~prev in
  if not (kw "IN") then err p "IN :e name ... (or IN ALL) expected";
  boundary p q (ent_names p ~all:true)

let setop_cmd p which =
  let first = entity () in
  let rest = ent_names p ~all:false in
  let ops = List.map (region_loops p) (first :: rest) in
  region_op p ops (fun f ->
      match which with
      | `Union -> Array.exists Fun.id f
      | `Inter -> Array.for_all Fun.id f
      | `Sub -> f.(0) && not (Array.exists Fun.id (Array.sub f 1 (Array.length f - 1))))

(* ---- HATCH ---- *)
(* Parallel lines at the angle [angle] (counterclockwise on the screen, 0 =
   horizontal) a perpendicular [spacing] apart, clipped to the loops with the
   even-odd rule, so the holes stay empty.  The lines are those through the
   multiples of [spacing] from the origin, so the hatches of two adjacent areas
   fit together.  A scan line at the height of a vertex counts the vertex as
   above it (the same rule as the inside test), so the result is the same
   whichever way the polygon goes.  The end points are rounded to the pixel. *)
let hatch_lines p loops ~angle ~spacing =
  let phi = -. angle *. Float.pi /. 180. in
  let dx = cos phi and dy = sin phi in
  let nx = -. dy and ny = dx in
  let proj (x, y) = x *. nx +. y *. ny and along (x, y) = x *. dx +. y *. dy in
  let edges = List.concat_map loop_edges loops in
  let cs = List.concat_map (fun (a, b) -> [ proj a; proj b ]) edges in
  let lo = List.fold_left Float.min infinity cs and hi = List.fold_left Float.max neg_infinity cs in
  if (hi -. lo) /. spacing > 20000. then err p "HATCH: too many lines (increase SPACING)";
  let k0 = int_of_float (Float.ceil (lo /. spacing)) and k1 = int_of_float (Float.floor (hi /. spacing)) in
  let out = ref [] in
  for k = k0 to k1 do
    let c = float k *. spacing in
    let ts = List.sort compare (List.filter_map (fun (a, b) ->
        let pa = proj a and pb = proj b in
        if (pa > c) <> (pb > c) then begin
          let u = (c -. pa) /. (pb -. pa) in
          Some (along (fst a +. u *. (fst b -. fst a), snd a +. u *. (snd b -. snd a)))
        end else None) edges) in
    let rec pairs = function t1 :: t2 :: r -> (t1, t2) :: pairs r | _ -> [] in
    List.iter (fun (t1, t2) ->
        let pt t = (c *. nx +. t *. dx, c *. ny +. t *. dy) in
        let a = rpt (pt t1) and b = rpt (pt t2) in
        (* a line that lies on an edge is not drawn: the boundary does it *)
        let on_edge = List.exists (fun (e1, e2) ->
            dist_seg e1 e2 a <= 0.5 && dist_seg e1 e2 b <= 0.5) edges in
        if a <> b && not on_edge then out := (a, b) :: !out) (pairs ts)
  done;
  List.rev !out

let hatch_cmd p =
  let e = entity () in
  let loops = region_loops p e in
  let angle = ref 45. and spacing = ref 4. and cross = ref false in
  let more = ref true in
  while !more do
    if kw "ANGLE" then angle := st p (number ())
    else if kw "SPACING" then spacing := st p (number ())
    else if kw "CROSS" then cross := true
    else more := false
  done;
  if !spacing < 1. then err p "HATCH: SPACING is at least 1 pixel";
  let l1 = hatch_lines p loops ~angle:!angle ~spacing:!spacing in
  let l2 = if !cross then hatch_lines p loops ~angle:(!angle +. 90.) ~spacing:!spacing else [] in
  let segs = l1 @ l2 in
  if segs = [] then err p "HATCH: no line falls inside the area (is SPACING too large?)";
  if List.length segs > 7281 then err p "HATCH: more than 7281 segments, the most that the arena can hold";
  List.map (fun (a, b) -> poly (fpts [ a; b ])) segs

(* ---- copies of entities ---- *)
let piece_of_ent p e =
  if e.loops <> [] then
    err p "a region cannot be copied, turned, scaled or mirrored: transform the entities and build it again";
  { pts = Array.init (nverts e) (vertex p e); closed = e.closed; is_point = e.point }

(* the affine map x' = a x + b y + tx, y' = c x + d y + ty (a similarity) *)
let xform_ent p e (a, b, c, d, tx, ty) =
  let f (x, y) = (a *. x +. b *. y +. tx, c *. x +. d *. y +. ty) in
  match e.arc with
  | Some ((cx, cy, r, _, sw) as arc) ->
    let (cx', cy') = f (cx, cy) in
    let det = a *. d -. b *. c in
    let start' = f (apoint arc 0.) in
    let arc' = (cx', cy', r *. Float.sqrt (Float.abs det), angle_of (cx', cy') start',
                (if det > 0. then sw else -. sw)) in
    (poly ~closed:(is_full sw) (fpts (flatten p arc')), Some arc')
  | None ->
    let pc = piece_of_ent p e in
    ({ pc with pts = Array.map (fun (x, y) -> let (x', y') = f (st p x, st p y) in (C x', C y')) pc.pts }, None)

let translate_ent p e (dx, dy) =
  match e.arc with
  | Some _ -> xform_ent p e (1., 0., 0., 1., st p dx, st p dy)
  | None ->
    let pc = piece_of_ent p e in
    ({ pc with pts = Array.map (fun (x, y) -> (add_v p x dx, add_v p y dy)) pc.pts }, None)

(* a rotation counterclockwise on the screen (the y axis points down) *)
let rotation (cx, cy) deg =
  let f = -. deg *. Float.pi /. 180. in
  let co = cos f and si = sin f in
  (co, -. si, si, co, cx -. co *. cx +. si *. cy, cy -. si *. cx -. co *. cy)

let copy_cmd p =
  let e = entity () in
  let (dx, dy) =
    if kwl [ "BY" ] then begin
      let x = number () in expect_sym ","; let y = number () in (x, y)
    end else if kwl [ "FROM" ] then begin
      let a = point ~prev:None in
      if not (kwl [ "TO" ]) then err p "TO expected";
      let b = point ~prev:(Some a) in
      (add_v p (fst b) (neg_v (fst a)), add_v p (snd b) (neg_v (snd a)))
    end else err p "BY dx,dy or FROM p TO p expected" in
  translate_ent p e (dx, dy)

let about p =
  if not (kwl [ "ABOUT" ]) then err p "ABOUT p expected";
  let prev = ref None in
  cpoint p ~prev

let rotate_cmd p =
  let e = entity () in
  let c = about p in
  let deg = st p (number ()) in
  xform_ent p e (rotation c deg)

let scale_cmd p =
  let e = entity () in
  let (cx, cy) = about p in
  let f = st p (number ()) in
  if f <= 0. then err p "SCALE: the factor must be positive";
  xform_ent p e (f, 0., 0., f, cx -. f *. cx, cy -. f *. cy)

let mirror_cmd p =
  let e = entity () in
  let prev = ref None in
  let (x1, y1) = cpoint p ~prev in
  let (x2, y2) = cpoint p ~prev in
  let l = Float.hypot (x2 -. x1) (y2 -. y1) in
  if l = 0. then err p "MIRROR: the line has length 0";
  let ux = (x2 -. x1) /. l and uy = (y2 -. y1) /. l in
  let a = 2. *. ux *. ux -. 1. and b = 2. *. ux *. uy and d = 2. *. uy *. uy -. 1. in
  xform_ent p e (a, b, b, d, x1 -. a *. x1 -. b *. y1, y1 -. b *. x1 -. d *. y1)

let array_cmd p =
  let polar = if kwl [ "R" ] then false else if kwl [ "P" ] then true
    else err p "ARRAY R (rectangular) or ARRAY P (polar) expected" in
  let e = entity () in
  if not polar then begin
    let rows = integer () in
    let cols = integer () in
    if rows < 1 || cols < 1 || rows * cols > 4096 then err p "ARRAY: rows and columns between 1 and 4096 in all";
    let dx = st p (number ()) in
    expect_sym ",";
    let dy = st p (number ()) in
    List.concat (List.init rows (fun i -> List.init cols (fun j ->
        fst (translate_ent p e (C (float j *. dx), C (float i *. dy))))))
  end else begin
    let prev = ref None in
    let c = cpoint p ~prev in
    let n = integer () in
    let ang = st p (number ()) in
    if n < 1 || n > 4096 then err p "ARRAY P: the number of items is between 1 and 4096";
    let full = Float.abs ang >= 360. -. 1e-9 in
    if n < 2 && not full then err p "ARRAY P: at least 2 items unless the angle is 360";
    let step = if full then ang /. float n else ang /. float (n - 1) in
    List.init n (fun k -> fst (xform_ent p e (rotation c (step *. float k))))
  end

(* the pieces, the arc, the array flag *)
let command () =
  let hidden = kw "HIDDEN" in
  let p = pos () in
  let mk ?arc ?(group = false) pieces = { pieces; carc = arc; hidden; cgroup = group; cregion = [] } in
  let mk_region loops =
    { pieces = List.map (fun l -> poly ~closed:true (fpts (Array.to_list l))) loops;
      carc = None; hidden; cgroup = false; cregion = loops } in
  match next () with
  | Id k when up k = "POINT" || up k = "PO" ->
    let q = point ~prev:None in
    mk [ { pts = [| q |]; closed = false; is_point = true } ]
  | Id k when up k = "LINE" || up k = "L" ->
    let pts = ref [] and prev = ref None in
    while starts_point () do
      let q = point ~prev:!prev in
      pts := q :: !pts; prev := Some q
    done;
    let closed = kw "CLOSE" || kw "C" in
    let pts = List.rev !pts in
    if List.length pts < 2 then err p "LINE needs at least two points";
    if closed && List.length pts < 3 then err p "CLOSE needs at least three points";
    mk [ poly ~closed pts ]
  | Id k when up k = "ARC" || up k = "A" ->
    let (a, pts) = arc_command p ~circle:false in
    mk ~arc:a [ poly (fpts pts) ]
  | Id k when up k = "SPLINE" || up k = "SP" ->
    let pts = ref [] and prev = ref None in
    while starts_point () do
      let q = point ~prev:!prev in
      let f = (st p (fst q), st p (snd q)) in
      pts := f :: !pts; prev := Some (C (fst f), C (snd f))
    done;
    let closed = kw "CLOSE" || kw "C" in
    let nseg = if kw "NSEG" then Some (integer ()) else None in
    let pts = List.rev !pts in
    if List.length pts < 3 then err p "SPLINE needs at least three points (use LINE for two)";
    (match nseg with Some n when n < 1 -> err p "NSEG: at least one segment per span" | _ -> ());
    mk [ poly ~closed (fpts (spline p ?nseg ~closed pts)) ]
  | Id k when up k = "CIRCLE" || up k = "CI" ->
    let (a, pts) = arc_command p ~circle:true in
    mk ~arc:a [ poly ~closed:true (fpts pts) ]
  | Id k when up k = "RECTANGLE" || up k = "REC" -> mk [ rectangle p ]
  | Id k when up k = "POLYGON" || up k = "POL" -> mk [ polygon p ]
  | Id k when up k = "ELLIPSE" || up k = "EL" -> mk [ ellipse p ]
  | Id k when up k = "COPY" -> let (pc, a) = copy_cmd p in mk ?arc:a [ pc ]
  | Id k when up k = "ROTATE" -> let (pc, a) = rotate_cmd p in mk ?arc:a [ pc ]
  | Id k when up k = "SCALE" -> let (pc, a) = scale_cmd p in mk ?arc:a [ pc ]
  | Id k when up k = "MIRROR" -> let (pc, a) = mirror_cmd p in mk ?arc:a [ pc ]
  | Id k when up k = "ARRAY" -> mk ~group:true (array_cmd p)
  | Id k when up k = "BOUNDARY" || up k = "BO" -> mk_region (boundary_cmd p)
  | Id k when up k = "UNION" -> mk_region (setop_cmd p `Union)
  | Id k when up k = "INTERSECT" -> mk_region (setop_cmd p `Inter)
  | Id k when up k = "SUBTRACT" -> mk_region (setop_cmd p `Sub)
  | Id k when up k = "HATCH" || up k = "HA" -> mk ~group:true (hatch_cmd p)
  | _ -> err p "POINT, LINE, ARC, CIRCLE, SPLINE, RECTANGLE, POLYGON, ELLIPSE, COPY, ROTATE, SCALE, MIRROR, ARRAY, BOUNDARY, UNION, INTERSECT, SUBTRACT or HATCH expected"

(* Compact emission.  A command whose points are all constants is not a
   sequence of C64_vec.add calls (about 25 bytes of code each with bcamlc, much
   more with bcamlnat) but one or more calls  C64_vec.load "table" n  that an
   assembler primitive decodes straight into the scene.  The table is a list of
   records  [nv + 128 * closed] [nv vertices, each (x + 16384, y + 16384) as
   two 16 bit little endian numbers]; a record is the segments v1-v2, ...,
   v(nv-1)-vnv, and vnv-v1 if it is closed (a POINT is a closed record of one
   vertex: its degenerate segment).  The segments are in the order of the
   add calls, so the index of the first one, which is the value of the
   expression, does not change.  A record has at most 127 vertices and a string
   at most 509 bytes (the limit of the literals of bcamlc and bcamlnat): a longer
   closed polyline is made open by repeating its first vertex and cut, the cuts
   sharing the vertex.  The literal is written with %ascii: it must not be
   converted to PETSCII.  Commands with fewer than compact_min segments stay
   as add calls, which are not longer than a call to load with its string. *)
let compact_min = 2

let compact_calls pieces =
  let enc_vertex b (x, y) =
    List.iter (fun v ->
        let u = round_int 0 v + 16384 in
        Buffer.add_char b (Char.chr (u land 255));
        Buffer.add_char b (Char.chr (u lsr 8))) [ x; y ] in
  (* the records of a piece: (closed, vertices) *)
  let records pc =
    let pts = Array.to_list (Array.map (function C x, C y -> (x, y) | _ -> (0., 0.)) pc.pts) in
    let closed = pc.closed || pc.is_point in
    let pts, closed =
      if closed && List.length pts > 127 then (pts @ [ List.hd pts ], false) else (pts, closed) in
    let rec cut pts =
      if List.length pts <= 127 then [ (closed, pts) ]
      else begin
        let head = List.filteri (fun i _ -> i < 127) pts in
        let rest = List.filteri (fun i _ -> i >= 126) pts in     (* shares the vertex 127 *)
        (false, head) :: cut rest
      end in
    cut pts in
  let recs = List.concat_map records pieces in
  (* the records, in strings of at most 509 bytes, with the number of
     segments of each *)
  let chunks = ref [] and cur = Buffer.create 64 and cur_n = ref 0 in
  let flush () =
    if Buffer.length cur > 0 then begin
      chunks := (Buffer.contents cur, !cur_n) :: !chunks;
      Buffer.clear cur; cur_n := 0
    end in
  List.iter (fun (closed, pts) ->
      let nv = List.length pts in
      let r = Buffer.create 16 in
      Buffer.add_char r (Char.chr (nv lor (if closed then 128 else 0)));
      List.iter (enc_vertex r) pts;
      if Buffer.length cur + Buffer.length r > 509 then flush ();
      Buffer.add_buffer cur r;
      cur_n := !cur_n + (if closed then nv else nv - 1)) recs;
  flush ();
  List.rev_map (fun (str, n) ->
      let lit = Buffer.create 64 in
      String.iter (fun c -> Printf.bprintf lit "\\x%02x" (Char.code c)) str;
      Printf.sprintf "C64_vec.load [%%ascii \"%s\"] %d" (Buffer.contents lit) n) !chunks

(* the segments emitted by the commands, counted once each *)
let emitted = ref 0
let registered = ref false

let piece_nseg pc =
  let nv = Array.length pc.pts in
  if pc.is_point then 1 else if pc.closed then nv else nv - 1

(* the OCaml source text; [name] is the variable that the entity is bound to *)
let translate ?name text =
  toks := lex text; lets := [];
  let cmd = command () in
  if peek () <> Eof then err (pos ()) "unexpected text at the end";
  let is_const (x, y) = match x, y with C _, C _ -> true | _ -> false in
  let nseg_total = List.fold_left (fun n pc -> n + piece_nseg pc) 0 cmd.pieces in
  (match cmd.pieces with
   | _ when cmd.cregion <> [] ->
     (match name with
      | Some var ->
        let all = Array.concat cmd.cregion in
        Hashtbl.replace env var
          { var; point = false; closed = true; nseg = Array.length all; group = false;
            geom = Some all; arc = None; loops = cmd.cregion }
      | None -> if cmd.hidden then err 0 "HIDDEN: bind the entity with  let name = [%cad \"...\"]")
   | [ pc ] when not cmd.cgroup ->
     (match name with
      | Some var ->
        let consts = Array.for_all is_const pc.pts in
        if cmd.hidden && not consts then err 0 "HIDDEN needs constant points (no :i(...))";
        Hashtbl.replace env var
          { var; point = pc.is_point; closed = pc.closed; nseg = nseg_total; group = false; loops = [];
            geom = if consts then Some (Array.map (function C x, C y -> (x, y) | _ -> (0., 0.)) pc.pts)
              else None;
            arc = cmd.carc }
      | None -> if cmd.hidden then err 0 "HIDDEN: bind the entity with  let name = [%cad \"...\"]")
   | _ ->
     if cmd.hidden then err 0 "HIDDEN is not allowed in an array or a hatch";
     (match name with
      | Some var ->
        Hashtbl.replace env var
          { var; point = false; closed = false; nseg = nseg_total; geom = None; group = true; arc = None;
            loops = [] }
      | None -> ()));
  if cmd.hidden then "()"
  else begin
    emitted := !emitted + nseg_total;
    if not !registered then begin
      registered := true;
      at_exit (fun () ->
          if !emitted > 0 then
            Printf.eprintf
              "bcamlppx: [%%cad] adds %d segment(s) to the scene (each command counted once): \
               Vec.init ~segments must be at least that\n%!" !emitted)
    end;
    let all_const = !lets = [] && List.for_all (fun pc -> Array.for_all is_const pc.pts) cmd.pieces in
    let segs =
      if all_const && nseg_total >= compact_min then compact_calls cmd.pieces
      else List.concat_map (fun pc ->
        let nv = Array.length pc.pts in
        let coords = Array.map (fun (x, y) -> (vtxt 0 x, vtxt 0 y)) pc.pts in
        List.init (piece_nseg pc) (fun i ->
            let (x1, y1) = coords.(i) and (x2, y2) = coords.((i + 1) mod nv) in
            Printf.sprintf "C64_vec.add %s %s %s %s" x1 y1 x2 y2)) cmd.pieces in
    let b = Buffer.create 128 in
    Buffer.add_char b '(';
    List.iter (fun (n, t) -> Printf.bprintf b "let %s = (%s) in " n t) (List.rev !lets);
    (match segs with
     | [ one ] -> Buffer.add_string b one
     | first :: rest ->
       Printf.bprintf b "let __cad_f = %s in " first;
       List.iter (fun sg -> Printf.bprintf b "ignore (%s); " sg) rest;
       Buffer.add_string b "__cad_f"
     | [] -> Buffer.add_string b "0");
    Buffer.add_char b ')';
    Buffer.contents b
  end

(* ------------------------------ mapper ------------------------------ *)
let cad_text e = match e.pexp_desc with
  | Pexp_extension
      ({ txt = "cad"; _ },
       PStr [{ pstr_desc =
                 Pstr_eval ({ pexp_desc = Pexp_constant (Pconst_string (text, _, _));
                              pexp_loc = sloc; _ }, _); _ }]) -> Some (text, sloc)
  | _ -> None

let expand ?name e (text, sloc) =
  let loc = e.pexp_loc in
  let code =
    try translate ?name text
    with Error (p, msg) ->
      emitted := 0;                   (* no summary after an error *)
      Location.raise_errorf ~loc:sloc "[%%cad] at character %d: %s" p msg in
  let lexbuf = Lexing.from_string code in
  Location.init lexbuf sloc.Location.loc_start.Lexing.pos_fname;
  lexbuf.Lexing.lex_curr_p <- sloc.Location.loc_start;
  let parsed = try Parse.expression lexbuf
    with Syntaxerr.Error _ | Lexer.Error _ ->
      Location.raise_errorf ~loc:sloc "[%%cad]: an OCaml expression in :i(...) is not valid" in
  { parsed with pexp_loc = loc; pexp_attributes = e.pexp_attributes }

(* a binding  let name = [%cad "..."]  registers the entity under that name *)
let value_binding_hook vb =
  match vb.pvb_pat.ppat_desc, cad_text vb.pvb_expr with
  | Ppat_var { txt = name; _ }, Some t -> { vb with pvb_expr = expand ~name vb.pvb_expr t }
  | _ -> vb

let mapper =
  { default_mapper with
    value_binding = (fun m vb -> default_mapper.value_binding m (value_binding_hook vb));
    expr = (fun m e ->
        match cad_text e, e.pexp_desc with
        | Some t, _ -> expand e t
        | None, Pexp_let (rf, vbs, body) ->
          (* the bindings first, in order, then the body: the default mapper
             evaluates its arguments right to left, and the body would not
             find the entities of the bindings *)
          let vbs = List.map (m.value_binding m) vbs in
          let body = m.expr m body in
          { e with pexp_desc = Pexp_let (rf, vbs, body) }
        | None, _ -> default_mapper.expr m e) }
