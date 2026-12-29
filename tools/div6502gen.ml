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
(*
  Generatore di routine Assembly 6502 per divisione unsigned A / D (D in 2..32)
  Ottimizzazione: 1) Cicli di clock (caso peggiore), 2) Occupazione in byte

  Ingresso: A = dividendo, X = qualsiasi, Y = 0, flags = qualsiasi
  Uscita:   A = quoziente, X = qualsiasi, Y = 0, flags = qualsiasi
  Usa: A, X (scratch), Y (come costante 0), TMP (1 byte in ZP)

  Tecnica: ricerca esaustiva, per cicli crescenti, di sequenze
     STA TMP ; item* con item in { LSR ; ADC TMP,ROR ; CLC,ADC TMP,ROR ;
     SEC,SBC TMP,ROR ; SBC TMP,ROR ; ADC #k }, al piu' NK costanti ADC #k.
  Ogni candidato e' verificato su tutti i 256 dividendi e carry 0|1 (prima in una
  versione veloce con i casi critici in testa, poi con l'emulatore completo).
  Una routine ottima per cicli e poi per byte e' quella emessa.
 *)

type instr =
  | LSR | ASL | ROR | ROL | CLC | SEC | TAX | TXA | TYA
  | STA_TMP | LDA_TMP | ADC_TMP | SBC_TMP | LSR_TMP | ASL_TMP | ROR_TMP
  | ADC_IMM of int | SBC_IMM of int | ORA_IMM of int | AND_IMM of int
  | EOR_IMM of int | CMP_IMM of int
  | BCS of string | LABEL of string

let cycles = function
  | LABEL _ -> 0
  | STA_TMP | LDA_TMP | ADC_TMP | SBC_TMP | BCS _ -> 3
  | LSR_TMP | ASL_TMP | ROR_TMP -> 5
  | _ -> 2

let bytes = function
  | LABEL _ -> 0
  | LSR | ASL | ROR | ROL | CLC | SEC | TAX | TXA | TYA -> 1
  | _ -> 2

let format_instr = function
  | LSR -> "\tLSR"
  | ASL -> "\tASL"
  | ROR -> "\tROR"
  | ROL -> "\tROL"
  | CLC -> "\tCLC"
  | SEC -> "\tSEC"
  | TAX -> "\tTAX"
  | TXA -> "\tTXA"
  | TYA -> "\tTYA"
  | STA_TMP -> "\tSTA temp"
  | LDA_TMP -> "\tLDA temp"
  | ADC_TMP -> "\tADC temp"
  | SBC_TMP -> "\tSBC temp"
  | LSR_TMP -> "\tLSR temp"
  | ASL_TMP -> "\tASL temp"
  | ROR_TMP -> "\tROR temp"
  | ADC_IMM v -> Printf.sprintf "\tADC #$%02X" (v land 0xFF)
  | SBC_IMM v -> Printf.sprintf "\tSBC #$%02X" (v land 0xFF)
  | ORA_IMM v -> Printf.sprintf "\tORA #$%02X" (v land 0xFF)
  | AND_IMM v -> Printf.sprintf "\tAND #$%02X" (v land 0xFF)
  | EOR_IMM v -> Printf.sprintf "\tEOR #$%02X" (v land 0xFF)
  | CMP_IMM v -> Printf.sprintf "\tCMP #$%02X" (v land 0xFF)
  | BCS l -> "\tBCS " ^ l
  | LABEL l -> l

let eval_routine code input_a init_c =
  let a = ref (input_a land 0xFF) in
  let x = ref 0xAA in
  let y = ref 0x00 in
  let c = ref init_c in
  let temp = ref 0x55 in
  let labels = Hashtbl.create 8 in
  List.iteri (fun idx ins -> match ins with
                             | LABEL l -> Hashtbl.add labels l idx
                             | _ -> ()) code;
  let arr = Array.of_list code in
  let pc = ref 0 in
  while !pc < Array.length arr do
    begin match arr.(!pc) with
    | LSR -> c := !a land 1; a := !a lsr 1
    | ASL -> c := (!a lsr 7) land 1; a := (!a lsl 1) land 0xFF
    | ROR -> let nc = !a land 1 in
             a := (!a lsr 1) lor (!c lsl 7); c := nc
    | ROL -> let nc = (!a lsr 7) land 1 in
             a := ((!a lsl 1) lor !c) land 0xFF; c := nc
    | CLC -> c := 0
    | SEC -> c := 1
    | TAX -> x := !a
    | TXA -> a := !x
    | TYA -> a := !y
    | STA_TMP -> temp := !a
    | LDA_TMP -> a := !temp
    | ADC_TMP -> let sum = !a + !temp + !c in
                 c := if sum > 255 then 1 else 0; a := sum land 0xFF
    | SBC_TMP -> let diff = !a - !temp - (1 - !c) in
                 c := if diff >= 0 then 1 else 0; a := diff land 0xFF
    | LSR_TMP -> c := !temp land 1; temp := !temp lsr 1
    | ASL_TMP -> c := (!temp lsr 7) land 1; temp := (!temp lsl 1) land 0xFF
    | ROR_TMP -> let nc = !temp land 1 in
                 temp := (!temp lsr 1) lor (!c lsl 7); c := nc
    | ADC_IMM v -> let sum = !a + (v land 0xFF) + !c in
                   c := if sum > 255 then 1 else 0; a := sum land 0xFF
    | SBC_IMM v -> let diff = !a - (v land 0xFF) - (1 - !c) in
                   c := if diff >= 0 then 1 else 0; a := diff land 0xFF
    | ORA_IMM v -> a := !a lor (v land 0xFF)
    | AND_IMM v -> a := !a land (v land 0xFF)
    | EOR_IMM v -> a := !a lxor (v land 0xFF)
    | CMP_IMM v -> c := if !a >= (v land 0xFF) then 1 else 0
    | BCS l -> if !c = 1 then pc := Hashtbl.find labels l
    | LABEL _ -> ()
    end;
    incr pc
  done;
  assert (!y = 0);
  !a

let verify d code =
  let rec loop n =
    if n > 255 then true
    else let q = n / d in
         if eval_routine code n 0 <> q || eval_routine code n 1 <> q then false
         else loop (n + 1) in
  loop 0


(* ---- Ricerca ---------------------------------------------------------- *)

(* Gli item della ricerca.  K, CK, KO, KE, KS portano una costante (kv).
     L   LSR                         R   ROR
     H   ADC TMP; ROR                HC  CLC; ADC TMP; ROR
     S   SEC; SBC TMP; ROR           SH  SBC TMP; ROR
     K   ADC #k                      CK  CLC; ADC #k
     KO  ORA #k   KE  EOR #k         KS  SBC #k
     STA STA TMP (una volta)         TAX TAX (una volta)    TXA  TXA
     AD  ADC TMP    SU  SBC TMP    SS  SEC; SBC TMP   (senza ROR)
     CL  CLC   SE  SEC   (da soli: il riporto serve anche a istruzioni non adiacenti)
   TMP e X sono i due registri di appoggio consentiti dal contratto (X e' in
   ingresso/uscita qualsiasi); Y resta 0 e non viene toccato. *)
type item = L | R | H | HC | S | SH | K | CK | KO | KE | KS | STA | TAX | TXA
          | AD | SU | SS | CL | SE

let item_cycles = function
  | L | R | TAX | TXA | K | KO | KE | KS | CL | SE -> 2
  | H | SH -> 5 | HC | S -> 7 | CK -> 4 | STA | AD | SU -> 3 | SS -> 5
let item_bytes = function
  | L | R | TAX | TXA | CL | SE -> 1
  | K | KO | KE | KS -> 2
  | H | SH -> 3 | HC | S -> 4 | CK -> 3 | STA | AD | SU -> 2 | SS -> 3
let item_code kv = function
  | L -> [LSR] | R -> [ROR]
  | H -> [ADC_TMP; ROR] | HC -> [CLC; ADC_TMP; ROR]
  | S -> [SEC; SBC_TMP; ROR] | SH -> [SBC_TMP; ROR]
  | K -> [ADC_IMM kv] | CK -> [CLC; ADC_IMM kv]
  | KO -> [ORA_IMM kv] | KE -> [EOR_IMM kv] | KS -> [SBC_IMM kv]
  | STA -> [STA_TMP] | TAX -> [TAX] | TXA -> [TXA]
  | AD -> [ADC_TMP] | SU -> [SBC_TMP] | SS -> [SEC; SBC_TMP]
  | CL -> [CLC] | SE -> [SEC]

let to_code items = List.concat_map (fun (it, kv) -> item_code kv it) items

let is_const = function K | CK | KO | KE | KS -> true | _ -> false

(* Stato di una corsia: A, C, TMP, X.  Applica un item; restituisce il nuovo
   (a, c, t, x) tramite i riferimenti. *)
let step it kv a c t x =
  match it with
  | L -> c := !a land 1; a := !a lsr 1
  | R -> let nc = !a land 1 in a := (!a lsr 1) lor (!c lsl 7); c := nc
  | H | HC | S | SH ->
     let s =
       match it with
       | H -> !a + !t + !c
       | HC -> !a + !t
       | S -> !a - !t
       | _ -> !a - !t - (1 - !c) in
     let cy = match it with
       | H | HC -> if s > 255 then 1 else 0
       | _ -> if s >= 0 then 1 else 0 in
     let s = s land 0xFF in
     a := (s lsr 1) lor (cy lsl 7); c := s land 1
  | K -> let s = !a + kv + !c in c := s lsr 8; a := s land 0xFF
  | CK -> let s = !a + kv in c := s lsr 8; a := s land 0xFF
  | KO -> a := !a lor kv
  | KE -> a := !a lxor kv
  | KS -> let s = !a - kv - (1 - !c) in
          c := (if s >= 0 then 1 else 0); a := s land 0xFF
  | AD -> let s = !a + !t + !c in c := s lsr 8; a := s land 0xFF
  | SU -> let s = !a - !t - (1 - !c) in
          c := (if s >= 0 then 1 else 0); a := s land 0xFF
  | SS -> let s = !a - !t in
          c := (if s >= 0 then 1 else 0); a := s land 0xFF
  | CL -> c := 0
  | SE -> c := 1
  | STA -> t := !a
  | TAX -> x := !a
  | TXA -> a := !x

(* Ordine di verifica: prima i casi in cui un errore e' piu' probabile
   (ultimi valori, multipli di d e loro predecessori), cosi' un candidato
   sbagliato cade quasi sempre dopo pochi casi. *)
let lane_order d =
  let crit n = n >= 250 || n mod d = 0 || n mod d = d - 1 in
  let l = ref [] in
  for pass = 1 downto 0 do
    for n = 0 to 255 do
      if (pass = 1) = crit n then l := n :: !l
    done
  done;
  Array.of_list (List.rev !l)

let run_items items n c0 =
  let a = ref n and c = ref c0 and t = ref 0 and x = ref 0 in
  List.iter (fun (it, kv) -> step it kv a c t x) items;
  !a

let verify_items d order items =
  let ok = ref true and i = ref 0 in
  let m = Array.length order in
  while !ok && !i < m do
    let n = order.(!i) in
    let q = n / d in
    if run_items items n 0 <> q || run_items items n 1 <> q then ok := false;
    incr i
  done;
  !ok

(* Ricerca in profondita' con limite di cicli (branch and bound): trova la
   sequenza migliore (cicli, poi byte) con cicli <= budget e al piu' max_k
   costanti, strettamente migliore di [bound] se dato.  Gli stati di poche
   corsie "rapide" sono aggiornati in modo incrementale, e solo se tutte
   danno il risultato giusto si fa la verifica completa.
   Restituisce (migliore, nodi, completa) con completa = false se si e'
   raggiunto max_nodes. *)
let kset_add = List.init 127 (fun i -> i + 1)
let kset_logic = [1; 2; 3; 4; 6; 8; 16; 32; 64; 128;
                  0xFF; 0x7F; 0x3F; 0x1F; 0x0F; 0xBF; 0xDF; 0xEF; 0xF7; 0xFB; 0xFD; 0xFE]
let kset_sub = [1; 2; 3; 4; 8]

let search ?(sta_first = false) ?(dedupe = true) ?(ql = 8) d ~items ~budget ~max_k ~max_nodes ~bound =
  let order = lane_order d in
  let nl = 2 * ql in
  let maxdepth = 24 in
  let sa = Array.make_matrix (maxdepth + 1) nl 0
  and sc = Array.make_matrix (maxdepth + 1) nl 0
  and st = Array.make_matrix (maxdepth + 1) nl 0
  and sx = Array.make_matrix (maxdepth + 1) nl 0 in
  for l = 0 to nl - 1 do
    sa.(0).(l) <- order.(l / 2); sc.(0).(l) <- l land 1
  done;
  let want = Array.init nl (fun l -> order.(l / 2) / d) in
  let best = ref bound and nodes = ref 0 and complete = ref true in
  let better (c, b) = match !best with
    | None -> true
    | Some ((c0, b0), _) -> c < c0 || (c = c0 && b < b0) in
  let path = Array.make (maxdepth + 1) (L, 0) in
  let seen : (string, int * int * int) Hashtbl.t = Hashtbl.create 100_000 in
  let key = Bytes.create (4 * nl + 2) in
  let ra = ref 0 and rc = ref 0 and rt = ref 0 and rx = ref 0 in
  let rec dfs depth cyc byt nk tmp_set x_set =
    incr nodes;
    (* stati equivalenti (stessi valori in tutte le corsie rapide) raggiunti
       con costo non migliore sono scartati: euristica di potatura (le
       soluzioni sono sempre verificate per intero) *)
    let dominated =
      if depth = 0 || not dedupe then false
      else begin
        for l = 0 to nl - 1 do
          Bytes.unsafe_set key (4 * l) (Char.unsafe_chr sa.(depth).(l));
          Bytes.unsafe_set key (4 * l + 1) (Char.unsafe_chr sc.(depth).(l));
          Bytes.unsafe_set key (4 * l + 2) (Char.unsafe_chr st.(depth).(l));
          Bytes.unsafe_set key (4 * l + 3) (Char.unsafe_chr sx.(depth).(l))
        done;
        Bytes.unsafe_set key (4 * nl) (if tmp_set then 'T' else 't');
        Bytes.unsafe_set key (4 * nl + 1) (if x_set then 'X' else 'x');
        let k = Bytes.to_string key in
        match Hashtbl.find_opt seen k with
        | Some (c0, b0, k0) when c0 <= cyc && b0 <= byt && k0 <= nk -> true
        | _ ->
           if Hashtbl.length seen > 4_000_000 then Hashtbl.reset seen;
           Hashtbl.replace seen k (cyc, byt, nk); false
      end in
    if !nodes > max_nodes then complete := false
    else if dominated then ()
    else begin
      if depth > 0 && better (cyc, byt) then begin
        let ok = ref true and l = ref 0 in
        while !ok && !l < nl do
          if sa.(depth).(!l) <> want.(!l) then ok := false; incr l
        done;
        if !ok then begin
          let its = List.init depth (fun i -> path.(i)) in
          if verify_items d order its then best := Some ((cyc, byt), its)
        end
      end;
      if depth < maxdepth then
        List.iter (fun it ->
            let cy = cyc + item_cycles it in
            let allowed =
              cy <= budget
              && (not sta_first || tmp_set || it = L || it = STA)
              && (match it with
                  | H | HC | S | SH | AD | SU | SS -> tmp_set
                  | STA -> not tmp_set
                  | TAX -> not x_set
                  | TXA -> x_set
                  | _ -> true)
              && (not (is_const it) || nk < max_k) in
            if allowed then begin
              let ks = match it with
                | K | CK -> kset_add | KO | KE -> kset_logic
                | KS -> kset_sub | _ -> [0] in
              List.iter (fun kv ->
                  for l = 0 to nl - 1 do
                    ra := sa.(depth).(l); rc := sc.(depth).(l);
                    rt := st.(depth).(l); rx := sx.(depth).(l);
                    step it kv ra rc rt rx;
                    sa.(depth + 1).(l) <- !ra; sc.(depth + 1).(l) <- !rc;
                    st.(depth + 1).(l) <- !rt; sx.(depth + 1).(l) <- !rx
                  done;
                  path.(depth) <- (it, kv);
                  dfs (depth + 1) cy (byt + item_bytes it)
                    (if is_const it then nk + 1 else nk)
                    (tmp_set || it = STA) (x_set || it = TAX))
                ks
            end)
          items
    end in
  dfs 0 0 0 0 false false;
  (!best, !nodes, !complete)

(* Item della fase 1 (la catena di Horner) *)
let basic_items = [STA; L; H; HC; SH; S; K]

(* Potenze di 2: solo LSR *)
let pow2_code d =
  let rec lg v = if v = 1 then 0 else 1 + lg (v lsr 1) in
  List.init (lg d) (fun _ -> LSR)

let score code =
  (List.fold_left (fun acc i -> acc + cycles i) 0 code,
   List.fold_left (fun acc i -> acc + bytes i) 0 code)


(* ---- Ricerca a stadi ----------------------------------------------------
   Cerca le routine con due operazioni su TMP separate da scorrimenti, nella
   forma  [LSR^p] STA TMP LSR^a op1 LSR^b [CLC|SEC] [K] op2 [ROR] [ADC #k2] LSR^c
   con op1, op2 in {ADC TMP, SBC TMP, SEC;SBC TMP, ...}, K una costante
   ADC/EOR/ORA #k enumerata, e k2 (l'ultima costante) *risolta* invece che
   enumerata: per ogni c si cercano i k2 coerenti con la prima corsia e poi si
   verificano le altre.  I limiti di cicli potano quasi tutto. *)
let staged d ~budget ~bound =
  let order = lane_order d in
  let ql = 4 in
  let nl = 2 * ql in
  let want = Array.init nl (fun l -> order.(l / 2) / d) in
  let best = ref bound in
  let better (c, b) = match !best with
    | None -> true
    | Some ((c0, b0), _) -> c < c0 || (c = c0 && b < b0) in
  let init = Array.init nl (fun l -> (order.(l / 2), l land 1, 0, 0)) in
  let apply it kv st =
    Array.map (fun (a, c, t, x) ->
        let ra = ref a and rc = ref c and rt = ref t and rx = ref x in
        step it kv ra rc rt rx; (!ra, !rc, !rt, !rx)) st in
  let finish rev cyc byt st =
    if better (cyc, byt) then begin
      let ok = ref true in
      Array.iteri (fun l (a, _, _, _) -> if a <> want.(l) then ok := false) st;
      if !ok then begin
        let its = List.rev rev in
        if verify_items d order its then best := Some ((cyc, byt), its)
      end
    end in
  let tz = let rec f v = if v land 1 = 1 then 0 else 1 + f (v lsr 1) in f d in
  (* corsie: cond. di arrivo per L^c finale con A prima delle shift = a: a lsr c = want *)
  let tail_const rev cyc byt st with_cc =
    (* cerca k2 per ADC #k2 (con il riporto corrente) seguita da LSR^c *)
    for c = 0 to 7 do
      let cy = cyc + 2 + 2 * c in
      if cy <= budget then begin
        let (a0, c0, _, _) = st.(0) in
        for k = 1 to 255 do
          let v = (a0 + k + c0) land 0xFF in
          if v lsr c = want.(0) then begin
            let ok = ref true in
            Array.iteri (fun l (a, cc, _, _) ->
                if !ok && (((a + k + cc) land 0xFF) lsr c <> want.(l)) then ok := false) st;
            if !ok then begin
              let rev' = ref ((K, k) :: rev) in
              for _ = 1 to c do rev' := (L, 0) :: !rev' done;
              let st' = ref (apply K k st) in
              for _ = 1 to c do st' := apply L 0 !st' done;
              finish !rev' cy (byt + 2 + c) !st'
            end
          end
        done
      end
    done;
    ignore with_cc in
  let tail_shifts rev cyc byt st =
    let st = ref st and rev = ref rev in
    for c = 0 to 7 do
      if cyc + 2 * c <= budget then finish !rev (cyc + 2 * c) (byt + c) !st;
      st := apply L 0 !st; rev := (L, 0) :: !rev
    done in
  let stage_c rev cyc byt st =
    (* senza ROR / con ROR, poi costante risolta o solo scorrimenti *)
    tail_shifts rev cyc byt st;
    tail_const rev cyc byt st false;
    if cyc + 2 <= budget then begin
      let st1 = apply R 0 st and rev1 = (R, 0) :: rev in
      tail_shifts rev1 (cyc + 2) (byt + 1) st1;
      tail_const rev1 (cyc + 2) (byt + 1) st1 false
    end in
  let stage_b rev cyc byt st =
    (* [CLC|SEC] [K enumerata] op2 *)
    let carry_opts = [ []; [CL]; [SE] ] in
    List.iter (fun co ->
        let cy0 = cyc + List.fold_left (fun a i -> a + item_cycles i) 0 co
        and by0 = byt + List.fold_left (fun a i -> a + item_bytes i) 0 co in
        if cy0 <= budget then begin
          let st0 = List.fold_left (fun s i -> apply i 0 s) st co in
          let rev0 = List.fold_left (fun r i -> (i, 0) :: r) rev co in
          let with_const cy1 by1 st1 rev1 =
            List.iter (fun op2 ->
                let cy2 = cy1 + item_cycles op2 in
                if cy2 <= budget then
                  stage_c ((op2, 0) :: rev1) cy2 (by1 + item_bytes op2) (apply op2 0 st1))
              [AD; SU; SS; H; HC; SH; S] in
          with_const cy0 by0 st0 rev0;
          List.iter (fun kind ->
              let cy1 = cy0 + 2 in
              if cy1 <= budget then
                for k = 1 to 255 do
                  with_const cy1 (by0 + 2) (apply kind k st0) ((kind, k) :: rev0)
                done)
            [KE; K; KO]
        end)
      carry_opts in
  let stage_a rev cyc byt st =
    (* LSR^a op1 LSR^b *)
    let sta = ref st and reva = ref rev in
    for a = 0 to 7 do
      let cya = cyc + 2 * a in
      if cya < budget then
        List.iter (fun op1 ->
            let cy1 = cya + item_cycles op1 in
            if cy1 < budget then begin
              let st1 = apply op1 0 !sta in
              let rev1 = (op1, 0) :: !reva in
              let stb = ref st1 and revb = ref rev1 in
              for b = 0 to 7 do
                let cyb = cy1 + 2 * b in
                if cyb < budget then
                  stage_b !revb cyb (byt + a + item_bytes op1 + b) !stb;
                stb := apply L 0 !stb; revb := (L, 0) :: !revb
              done
            end)
          [AD; SU; SS];
      sta := apply L 0 !sta; reva := (L, 0) :: !reva
    done in
  for p = 0 to tz do
    let st = ref init and rev = ref [] in
    for _ = 1 to p do st := apply L 0 !st; rev := (L, 0) :: !rev done;
    let st1 = apply STA 0 !st and rev1 = (STA, 0) :: !rev in
    stage_a rev1 (2 * p + 3) (p + 2) st1
  done;
  !best

(* Fase 1: catene di Horner, cicli crescenti, al piu' una costante ADC #k
   (la prima soluzione trovata e' ottima per cicli; a parita' la ricerca tiene
   la migliore per byte).
   Fase 2: ricerca a stadi (vedi sopra), con limite di cicli e byte dati dalla
   fase 1: trova solo soluzioni strettamente migliori.
   L'emulatore completo (eval_routine) e' l'arbitro di ogni soluzione. *)
let gen_routine d =
  if d land (d - 1) = 0 then Some (pow2_code d)
  else begin
    let result = ref None and budget = ref 8 in
    while !result = None && !budget <= 60 do
      (match search ~sta_first:true ~dedupe:false ~ql:3 d ~items:basic_items
               ~budget:!budget ~max_k:1 ~max_nodes:max_int ~bound:None with
       | Some (_, its), _, _ ->
          let code = to_code its in
          if verify d code then result := Some code
       | None, _, _ -> ());
      incr budget
    done;
    match !result with
    | None -> None
    | Some code1 ->
       let c1, b1 = score code1 in
       Printf.eprintf "  d=%d fase 1: %d cicli, %d byte\n%!" d c1 b1;
       (match staged d ~budget:c1 ~bound:(Some ((c1, b1), [])) with
        | Some (_, its) when its <> [] ->
           let code = to_code its in
           if verify d code && score code < score code1 then Some code
           else Some code1
        | _ -> Some code1)
  end

let emit_all lo hi =
  let missing = ref [] in
  for d = lo to hi do
    match gen_routine d with
    | None ->
       Printf.eprintf "div by %d: nessuna routine trovata\n%!" d;
       missing := d :: !missing
    | Some code ->
       let c, b = score code in
       Printf.eprintf "div by %d: %d cycles, %d bytes\n%!" d c b;
       Printf.printf "; div by %d: %d cycles, %d bytes\n" d c b;
       Printf.printf "!macro\tcaml_div_by_%d {\n" d;
       List.iter (fun ins -> print_endline (format_instr ins)) code;
       print_endline "}\n"
  done;
  if !missing <> [] then begin
    Printf.eprintf "Senza routine: %s\n"
      (String.concat " " (List.map string_of_int (List.rev !missing)));
    exit 1
  end

let () =
  match Sys.argv with
  | [| _; d |] -> emit_all (int_of_string d) (int_of_string d)
  | [| _; lo; hi |] -> emit_all (int_of_string lo) (int_of_string hi)
  | _ -> emit_all 2 32
