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
(** ASCII to PETSCII conversion for the bcamlppx preprocessor. *)

module CtlChar = struct
  
  (** {1 cursor movements} *)
  
  (** up *)		let up = '\145'
  (** down *)		let dn = '\017'
  (** left *)		let lf = '\157'
  (** right *)		let rt = '\029'
  
  (** {1 colours} *)
  
  (** black *)		let blk = '\144'
  (** white *)		let wht = '\005'
  (** red *)		let red = '\028'
  (** cyan *)		let cyn = '\159'
  (** purple *)		let pur = '\156'
  (** green *)		let grn = '\030'
  (** blue *)		let blu = '\031'
  (** yellow *)		let yel = '\158'
  (** orange *)		let org = '\129'
  (** brown *)		let brn = '\149'
  (** pink *)		let pnk = '\150'
  (** light green *)	let lgrn = '\153'
  (** light blue *)	let lblu = '\154'
  (** dark grey *)	let dgry = '\151'
  (** medium grey *)	let mgry = '\152'
  (** light grey *)	let lgry = '\155'

  (** {1 charsets} *)
  
  (** enable reverse mode *)			let rvson = '\018'
  (** disable reverse mode *)			let rvsoff = '\146'
  (** enable SHT+CBM for charset switching *)	let swon = '\009'
  (** disable SHT+CBM for charset switching *)	let swoff = '\008'
  (** select the lowercase charset *)		let lcase = '\014'
  (** select the uppercase charset *)		let ucase = '\142'

  (** {1 function keys} *)
  
  (** F1 *)		let f1 = '\133'
  (** F2 (SHT+F1) *)	let f2 = '\137'
  (** F3 *)		let f3 = '\134'
  (** F4 (SHT+F3) *)	let f4 = '\138'
  (** F5 *)		let f5 = '\135'
  (** F6 (SHT+F5) *)	let f6 = '\139'
  (** F7 *)		let f7 = '\136'
  (** F8 (SHT+F7) *)	let f8 = '\140'
  
  (** {1 other keys} *)
  
  (** RUN/STOP *)	let stop    = '\003'
  (** SHT+RUN/STOP *)	let run	    = '\131'
  (** RETURN *) 	let cr	    = '\013'
  (** CLR/HOME *)	let home    = '\019'
  (** SHT+CLR/HOME *)	let clr	    = '\147'
  (** INST/DEL *)	let del	    = '\020'
  (** SHT+INST/DEL *)	let inst    = '\148'
  (** SHT+SPACE BAR *)	let shf_spc = '\160'
  (** SHT+RETURN *)	let shf_cr  = '\141'
  (** CTL+LEFT ARROW *)	let ctl_larw  = '\006'
  (** CTL+UP ARROW *)	let ctl_uarw  = grn
  (** CTL+POUND *)  	let ctl_pound = red

  (** {1 misc} *)

  (** NULL *)		let nul = '\000'

end


(** Char constants for graphic glyphs available in both uppercase/graphic and
    lowercase/uppercase PETSCII character sets. *)
module CommonGlyph = struct
  
  (** {1 one-pixel-wide lines} *)

  (** underscore *)	let under = '\164'
  (** upperscore *)	let upper = '\163'

  (** {1 two-pixel-wide lines} *)

  (** top horizontal line *)		let thl = '\183'
  (** central horizontal line *)	let chl = '\192'
  (** bottom horizontal line *)		let bhl = '\175'
  (** left vertical line *)		let lvl = '\165'
  (** central vertical line *)		let cvl = '\221'
  (** right vertical line *)		let rvl = '\167'

  (** {i alternate characters} *)

  (** same glyph as {!lvl} *)		let lvl_ = '\180'
  (** same glyph as {!rvl} *)		let rvl_ = '\170'
  

  (** {1 blocks} *)
                                                     
  (** top block, 1 pixel wide *)	let tb1 = upper
  (** top block, 2 pixel wide *)	let tb2 = thl
  (** top block, 3 pixel wide *)	let tb3 = '\184'
  (** bottom block, 1 pixel wide *)	let bb1 = under
  (** bottom block, 2 pixel wide *)	let bb2 = bhl
  (** bottom block, 3 pixel wide *)	let bb3 = '\185'
  (** bottom block, 4 pixel wide *)	let bb4 = '\162'
  (** left block, 2 pixel wide *)	let lb2 = lvl
  (** left block, 3 pixel wide *)	let lb3 = '\181'
  (** left block, 4 pixel wide *)	let lb4 = '\161'
  (** right block, 2 pixel wide *)	let rb2 = rvl
  (** right block, 3 pixel wide *)	let rb3 = '\182'

  (** {1 corners} *)
  
  (** top left corner *)		let tlc = '\176'
  (** top right corner *)		let trc = '\174'
  (** bottom left corner *)		let blc = '\173'
  (** bottom right corner *)		let brc = '\189'
  
  (** {1 junctions} *)
  
  (** upward pointing T-junction *) 	let utj = '\177'
  (** downward pointing T-junction *)	let dtj = '\178'
  (** left pointing T-junction *)	let ltj = '\179'
  (** right-pointing T-junction *)	let rtj = '\171'
  (** four-way junction (big '+') *)	let fwj = '\219'

  (** {1 quadrants} *)
  
  (** top-left quadrant *)		let tlq = '\190'
  (** top-right quadrant *)		let trq = '\188'
  (** bottom-left quadrant *)		let blq = '\187'
  (** bottom-right quadrant *)		let brq = '\172'
  (** top-left, bottom-right quads *)	let tlbrq = '\191'
  
  (** {1 checker shades} *)
  
  (** checker *)			let chk  = '\166'
  (** left half checker *)		let lchk = '\220'
  (** bottom half checker *)		let bchk = '\168'

  (** {1 misc} *)
  
  (** British Pound sign *)		let pound = '\092'
  (** up arrow *)			let uarw  = '\094'
  (** left arrow *)			let larw  = '\095'
end


(** Char constants for graphic glyphs available only in the PETSCII
    uppercase/graphics characher set. *)
module UcaseGlyph = struct

  (** {1 card suits} *)

  (** spades *) 	let spd = '\193'
  (** hearts *) 	let hea = '\211'
  (** clubs *)  	let clb = '\216'
  (** diamonds *)	let dmd = '\218'

  (** {1 two-pixel-wide lines} *)

  (** horizontal line, at bottom edge *)	let hl0 = CommonGlyph.bhl
  (** horizontal line, 1 px from bottom edge *)	let hl1 = '\210'
  (** horizontal line, 2 px from bottom edge *)	let hl2 = '\198'
  (** horizontal line, 3 px from bottom edge *)	let hl3 = CommonGlyph.chl
  (** horizontal line, 4 px from bottom edge *)	let hl4 = '\196'
  (** horizontal line, 5 px from bottom edge *)	let hl5 = '\197'
  (** horizontal line, 6 px from bottom edge *)	let hl6 = CommonGlyph.thl
  (** vertical line, at left edge *)    	let vl0 = CommonGlyph.lvl
  (** vertical line, 1 px from left edge *)	let vl1 = '\212'
  (** vertical line, 2 px from left edge *)	let vl2 = '\199'
  (** vertical line, 3 px from left edge *)	let vl3 = CommonGlyph.cvl
  (** vertical line, 4 px from left edge *)	let vl4 = '\200'
  (** vertical line, 5 px from left edge *)	let vl5 = '\217'
  (** vertical line, 6 px from left edge *)	let vl6 = CommonGlyph.rvl

  (** {1 edge corners} *)

  (** top left edge corner *)   	let tlec = '\207'
  (** top right edge corner *)  	let trec = '\208'
  (** bottom left edge corner *)	let blec = '\204'
  (** bottom right edge corner *)	let brec = '\250'

  (** {1 rounded corners} *)
  
  (** top left rounded corner *)   	let tlrc = '\213'
  (** top right rounded corner *)   	let trrc = '\201'
  (** bottom left rounded corner *)   	let blrc = '\202'
  (** bottom right rounded corner *)   	let brrc = '\203'

  (** {1 triangles} *)
  
  (** top left triangle *)		let tlt = '\169'
  (** top right triangle *)		let trt = '\223'

  (** {1 diagonal lines} *)

  (** ascending diagonal line *)	let adl = '\205'
  (** descending diagonal line *)	let ddl = '\206'
  (** diagonal cross (big 'X') *)	let cross = '\214'		

  (** {1 circular glyphs} *)

  (** disk, solid circle *)		let disk = '\209'
  (** ring, hollow circle *)		let ring = '\215'

  (** {1 misc} *)

  (** Greek small letter PI *)		let pi = '\222'
end

(** Char constants for graphic glyphs available only in the PETSCII
    lowercase/uppercase character set. *)
module LcaseGlyph = struct

  (** {1 checker shades} *)

  (** inverse checker shade *)		let ichk = '\222'

  (** {1 diagonal hatches} *)
  
  (** ascending diagonal hatch *) 	let adh = '\223'
  (** descending diagonal hatch *) 	let ddh = '\169'
  
  (** {1 misc} *)
  
  (** check mark, tick *)		let cmk = '\186'
end



(** [translate_char ch] is the PETSCII character corresponding to the ASCII
    character [ch], according to the following mapping:
    - if [ch] is a letter, it is mapped to the PETSCII character with the
    corresponding glyph from the lowercase/uppercase set (Note: uppercase
    letters are mapped to PETSCII codes 193 to 218, not to codes 97 to 122,
    which are duplicates of the previous ones but cannot be produced using the
    C64 keyboard);
    - if [ch] is ['_'] or ['|'], it is mapped to the PETSCII character with code
    164, 221, or 92, respectively;
    - otherwise, [ch] is mapped to the PETSCII character with the same code. *)
let translate_char ch = match ch with
  | 'A' .. 'Z' -> (Char.(chr (code ch + 0x80)))	(* 65..90 -> 193..218 *)
  | 'a' .. 'z' -> (Char.(chr (code ch - 0x20)))	(* 97..122 -> 65..90 *)
  | '_' -> CommonGlyph.under
  | '|' -> CommonGlyph.cvl
  | _ -> ch


(**/**)

let mnemo_ht =
  CtlChar.[
    "UP",up; "DN",dn; "LF",lf; "RT",rt;
    "BLK",blk; "WHT",wht; "RED",red; "CYN",cyn; "PUR",pur; "GRN",grn;
    "LGRN",lgrn; "BLU",blu; "LBLU",lblu; "YEL",yel; "ORG",org; "BRN",brn;
    "PNK",pnk; "DGRY",dgry; "MGRY",mgry; "LGRY",lgry;
    "RVSON",rvson; "RVSOFF",rvsoff; "SWON",swon; "SWOFF",swoff;
    "LCASE",lcase; "UCASE",ucase;
    "F1",f1; "F2",f2; "F3",f3; "F4",f4; "F5",f5; "F6",f6; "F7",f7; "F8",f8;
    "STOP",stop; "RUN",run; "CR",cr; "HOME",home; "CLR",clr; "DEL",del;
    "INST",inst; "SHF_SPC",shf_spc; "SHF_CR",shf_cr; "CTL_LARW",ctl_larw;
    "CTL_UARW",ctl_uarw; "CTL_POUND",ctl_pound; "NUL",nul] @
  CommonGlyph.[
    "UNDER",under; "UPPER",upper;
    "BHL",bhl; "CHL",chl; "THL",thl; "LVL",lvl; "CVL",cvl; "RVL",rvl;
    "LVL_",lvl_; "RVL_",rvl_;
    "TB1",tb1; "TB2",tb2; "TB3",tb3; "BB1",bb1; "BB2",bb2; "BB3",bb3; "BB4",bb4;
    "LB2",lb2; "LB3",lb3; "LB4",lb4; "RB2",rb2; "RB3",rb3; "TLC",tlc; "TRC",trc;
    "BLC",blc; "BRC",brc; "UTJ",utj; "DTJ",dtj; "LTJ",ltj; "RTJ",rtj; "FWJ",fwj;
    "TLQ",tlq; "TRQ",trq; "BLQ",blq; "BRQ",brq; "TLBRQ",tlbrq;
    "CHK",chk; "BCHK",bchk; "LCHK",lchk;
    "POUND",pound; "UARW",uarw; "LARW",larw] @
  UcaseGlyph.[
    "SPD",spd; "HEA",hea; "CLB",clb; "DMD",dmd;
    "HL0",hl0; "HL1",hl1; "HL2",hl2; "HL3",hl3; "HL4",hl4; "HL5",hl5; "HL6",hl6;
    "VL0",vl0; "VL1",vl1; "VL2",vl2; "VL3",vl3; "VL4",vl4; "VL5",vl5; "VL6",vl6;
    "TLEC",tlec; "TREC",trec; "BLEC",blec; "BREC",brec;
    "TLRC",tlrc; "TRRC",trrc; "BLRC",blrc; "BRRC",brrc;
    "TLT",tlt; "TRT",trt; "DDL",ddl; "ADL",adl; "CROSS",cross;
    "DISK",disk; "RING",ring; "PI",pi] @
  LcaseGlyph.[
    "ICHK",ichk; "DDH",ddh; "ADH",adh; "CMK",cmk]
  |> List.to_seq
  |> Hashtbl.of_seq

let rec split_chars str = fun res pos ->
  if pos < 0 then res
  else split_chars str (str.[pos] :: res) (pos - 1)

let of_mnemo mnemo =
  let mnemo = String.uppercase_ascii mnemo in
  try
    Hashtbl.find mnemo_ht mnemo
  with Not_found ->
    begin match split_chars mnemo [] (String.length mnemo - 1) with
    | ['0'..'9' as d2; '0'..'9' as d1; '0'..'9' as d0] ->
       let dec dgt = Char.(code dgt - code '0') in
       Char.chr (100 * dec d2 + 10 * dec d1 + dec d0)
    | ['O';
       '0'..'3' as o2; '0'..'7' as o1; '0'..'7' as o0] ->
       let oct dgt = Char.(code dgt - code '0') in
       Char.chr (64 * oct o2 + 8 * oct o1 + oct o0)
    | ['X';
       ('0'..'9'|'A'..'F') as x1;
       ('0'..'9'|'A'..'F') as x0] ->
       let hex dgt = match dgt with
         | '0'..'9' -> Char.(code dgt - code '0')
         | _ -> 10 + Char.(code (uppercase_ascii dgt) - code 'A') in
       Char.chr (16 * hex x1 + hex x0)
    | ['C'; 'T'; 'L'; '_'; c ] ->
       begin match c with
       | 'A' .. 'Z' -> Char.(chr (1 + code c - code 'A'))
       | '0' .. '9' ->
          let i = Char.(code c - code '0') in
          CtlChar.[|rvsoff; blk; wht; red; cyn; pur; grn; blu; yel; rvson|].(i)
       | '@' -> '\000'
       | ':' -> '\027'
       | ';' -> '\029'
       | '=' -> '\031'
       | _ -> failwith "Petscii.translate_string"
       end
    | _ -> failwith "Petscii.translate_string"
    end

let rec parse status res splitted_str_lst = match status, splitted_str_lst with
  (* status = `In iif '{' parsed and closing '}' not parsed yet *)
  | `Out, Str.Text t   :: l -> parse `Out (String.map translate_char t :: res) l
  | `Out, Str.Delim "{":: l -> parse `In res l
  | `In,  Str.Text t   :: l -> parse `In (String.make 1 (of_mnemo t) :: res) l
  | `In,  Str.Delim "}":: l -> parse `Out res l
  | `Out, [] ->                String.concat "" (List.rev res)
  | _ -> failwith "Petscii.translate_string"

(**/**)


(** [translate_string str] is the string obtained from [str] by replacing all
    its substrings of the form ["{mnemonic}"] with the PETSCII character
    represented by [mnemonic].

    Valid mnemonics are case-insensitive strings as follows:
    - a string corresponding to an identifier defined in {!CtlChar},
    {!CommonGlyph}, {!UcaseGlyph}, or {!LcaseGlyph} modules represents the PETSCII
    char bound to that identifier;
    - [ddd], [oddd], or [xdd] (where [d] is a decimal, octal, or hexadecimal
    digit respectively) represents the PETSCII character with the corresponding
    code;
    - [ctl_c] (where [c] is a letter, a digit, [@], [:], [;], or [=]) represents
    the PETSCII character corresponding to the [CONTROL+c] key combination on
    the C64 keyboard.

    E.g., both ["{POUND}"] and ["{pound}"] are translated to the British Pound
    sign, bound to {!CommonGlyph.pound}; ["{X5E}"] and ["{UArw}"] are translated
    to the {!CommonGlyph.uarw} character; ["{Ctl_H}"] is translated to ['\008'].
    
    @raise Failure ["Petscii.translate_string"] if [str] contains nested or
      unbalanced [{] [}] or invalid mnemonics. *)
let translate_string str =
  parse `Out [] Str.(full_split (regexp "[{}]") str)


(**/**)

(* Length of the printf/Format directive starting at [str.[i]] (a ['%'] or an
   ['@']), or 0 if there is none.  Syntax follows the OCaml format-string
   parser (CamlinternalFormat.fmt_ebb_of_string).  Unless [strict] is true
   (the literal is known to be the format of a Printf function), the space
   flag is accepted only if the conversion letter is not followed by a letter:
   "% d" and "% 5d|" are directives, "100% done" and "50% sure" are plain
   text. *)
let directive_len ?(strict=false) str i =
  let n = String.length str in
  let get j = if j < n then str.[j] else '\000' in
  let is_digit c = c >= '0' && c <= '9' in
  let skip_while p j = let j = ref j in while !j < n && p str.[!j] do incr j done; !j in
  (* closing ">" of an optional "<...>" starting at [j]; returns the position
     after it, or [j] if there is no well-formed "<...>" *)
  let angle j =
    if get j = '<' then
      (match String.index_from_opt str j '>' with
       | Some k -> k + 1
       | None -> j)
    else j in
  match str.[i] with
  | '%' ->
    let j = skip_while (function '-' | '0' | '+' | '#' | '_' | ' ' -> true | _ -> false) (i + 1) in
    let space = String.contains (String.sub str (i + 1) (j - i - 1)) ' ' in
    let j = if get j = '*' then j + 1 else skip_while is_digit j in
    let j =
      if get j = '.' then
        (if get (j + 1) = '*' then j + 2 else skip_while is_digit (j + 1))
      else j in
    let j =
      match get j, get (j + 1) with
      | ('l' | 'n' | 'L'), ('d' | 'i' | 'u' | 'x' | 'X' | 'o') -> j + 1
      | _ -> j in
    (match get j with
     | 'd' | 'i' | 'u' | 'x' | 'X' | 'o' | 's' | 'S' | 'c' | 'C'
     | 'f' | 'F' | 'e' | 'E' | 'g' | 'G' | 'h' | 'H' | 'b' | 'B'
     | 'a' | 't' | 'r' | 'n' | 'N' | 'l' | 'L'
     | '!' | '%' | '@' | ',' | '{' | '}' | '(' | ')' ->
       if space && not strict
          && (match get (j + 1) with 'a'..'z' | 'A'..'Z' -> true | _ -> false)
       then 0 else j + 1 - i
     | '[' ->                           (* scanf character set *)
       let k = if get (j + 1) = '^' then j + 2 else j + 1 in
       let k = if get k = ']' then k + 1 else k in
       let k = skip_while (fun c -> c <> ']') k in
       if k < n then k + 1 - i else 0
     | _ -> 0)
  | '@' ->
    (match get (i + 1) with
     | '[' | '{' | ';' -> angle (i + 2) - i
     | '<' -> let k = angle (i + 1) in if k > i + 1 then k - i else 0
     | ']' | '}' | ',' | ' ' | '.' | '?' | '@' | '%' | '\n' -> 2
     | _ -> 0)
  | _ -> 0

(** [translate_string_fmt str] is like {!translate_string}, except that the
    printf/Format directives that [str] contains ("%d", "%5.2f", "%-8s",
    "%%", "%{", "%(", "%[a-z]", "@[<hov 2>", "@]", "@;", ...) are copied
    unchanged, so that the OCaml compiler can still parse [str] as a format
    string.  The text between the directives is translated as usual.  See
    {!directive_len} for [strict]. *)
let translate_string_fmt ?(strict=false) str =
  let n = String.length str in
  let b = Buffer.create n in            (* output *)
  let text = Buffer.create n in         (* pending text, to be translated *)
  let flush () =
    if Buffer.length text > 0 then begin
      Buffer.add_string b (translate_string (Buffer.contents text));
      Buffer.clear text
    end in
  let i = ref 0 in
  while !i < n do
    let l = if str.[!i] = '%' || str.[!i] = '@' then directive_len ~strict str !i else 0 in
    if str.[!i] = '{' then begin        (* a PETSCII token: "{...}" (may contain "@") *)
      let k = try String.index_from str !i '}' + 1 with Not_found -> n in
      Buffer.add_string text (String.sub str !i (k - !i));
      i := k
    end else if l > 0 then begin
      flush ();
      Buffer.add_string b (String.sub str !i l);
      i := !i + l
    end else begin
      Buffer.add_char text str.[!i];
      incr i
    end
  done;
  flush ();
  Buffer.contents b
