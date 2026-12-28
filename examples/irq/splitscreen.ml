(* splitscreen.ml - an adventure game screen: graphics on top, text prompt below.

   The raster interrupt routine is in splitscreen.asm (see the comments there).

     bcamlopt -O size -mem 0x7FFF -lib c64 -o splitscreen.prg splitscreen.ml splitscreen.asm
     bcamlnat -O size -mem 0x7FFF -o splitscreen.prg c64lib.cma splitscreen.ml splitscreen.asm
     bcamlc   -mem 0x7FFF -o splitscreen.prg c64lib.cma splitscreen.ml splitscreen.asm

   (-mem 0x7FFF keeps the heap below $8000: the VIC bank 2 is used by the picture)
   Commands: "look", "castle", "quit". *)

module G = C64.Gfx
module Hw = C64.Hw

(* The text area uses the character ROM image at $9000 of the bank, that is
   the UPPERCASE/GRAPHICS set (see splitscreen.asm).  In that set the capital
   letters of a string literal, which the preprocessor translates to the
   shifted-set codes (PETSCII $C1-$DA), are graphic symbols: the messages
   below are written in lowercase (PETSCII $41-$5A), which show as capitals.
   The keys echoed by the Kernal are right already (unshifted keys give
   $41-$5A). *)

(* the text matrix of splitscreen.asm and the first raster line of the text *)
let text_matrix = 0x88   (* page: $8800 *)

(* the visible part of the bitmap is 320 x 160 (rows 0..19) *)
let picture () =
  G.clear ();
  G.colors ~ink:1 ~paper:14;            (* white on light blue *)
  G.pen 1;
  G.fill_circle 270 28 14;              (* the moon *)
  G.rect 90 70 230 150;                 (* the castle *)
  G.rect 70 50 100 150;                 (* towers *)
  G.rect 220 50 250 150;
  G.hline 70 100 50;
  for k = 0 to 4 do                     (* battlements *)
    G.rect (70 + k * 7) 44 (73 + k * 7) 50;
    G.rect (220 + k * 7) 44 (223 + k * 7) 50
  done;
  G.rect 145 105 175 150;               (* the gate *)
  G.line 160 105 160 150;
  G.hline 0 319 150                     (* the ground *)

let print_line s = print_string s; print_newline ()

let () =
  (* graphics *)
  G.init (G.BmapA000 G.Scr0000);
  Hw.Vic.poke 0x20 0;                   (* black border *)
  picture ();
  (* text: the Kernal prints into the matrix $8800 (cursor, scrolling, input) *)
  Hw.Mem.unsafe_poke 0x288 text_matrix;   (* Kernal screen base (system area) *)
  C64.Screen.background 0;
  C64.Screen.text_color 5;              (* green *)
  C64.Screen.clear ();
  C64.Screen.locate 0 24;               (* the last row: the others scroll up *)
  (* the interrupt: Kernal tick (CIA 1 timer) off, raster on, line 205 *)
  [%irq "split_irq"] C64.Hw.Irq.Raster;
  Hw.Cia1.poke 0x0D 0x7F;
  Hw.Vic.poke 0x12 205;      (* IRQ_TOP of splitscreen.asm *)
  Hw.Vic.poke 0x1A 1;
  print_line "you are in front of a castle.";
  let rec loop () =
    print_string "what now? ";
    let cmd = String.lowercase_ascii (read_line ()) in
    if cmd <> "quit" then begin
      (match cmd with
       | "look" -> print_line "a gate, two towers and the moon."
       | "castle" -> print_line "it looks empty. or not."
       | _ -> print_line "i do not understand.");
      loop ()
    end in
  loop ();
  (* back to normal *)
  Hw.Vic.poke 0x1A 0;
  C64.Hw.Irq.clear C64.Hw.Irq.Raster;
  Hw.Cia1.poke 0x0D 0x81;
  Hw.Mem.unsafe_poke 0x288 4;
  G.exit ()
