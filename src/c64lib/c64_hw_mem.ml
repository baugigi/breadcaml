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

(* The submodule [Mem] of [C64_hw], in a unit of its own: [C64_hw.Mem] is an alias of it, so
   that a program that does not use it does not link it. *)

external peek_view : int -> int = "caml_nonstd_hw_peek"
external peek_ram : int -> int = "caml_nonstd_hw_peek_ram"
external peek_at_view : int -> int -> int = "caml_nonstd_hw_peek_at"
external peek_at_ram : int -> int -> int = "caml_nonstd_hw_peek_at_ram"
external poke : int -> int -> unit = "caml_nonstd_hw_poke"
external unsafe_poke : int -> int -> unit = "caml_nonstd_hw_unsafe_poke"
external poke_at : int -> int -> int -> unit = "caml_nonstd_hw_poke_at"
external unsafe_poke_at : int -> int -> int -> unit
  = "caml_nonstd_hw_unsafe_poke_at"

external peek8_view : int -> Smallint.t = "caml_nonstd_hw_peek8" "caml_nonstd_hw_peek"
external peek8_ram : int -> Smallint.t = "caml_nonstd_hw_peek_ram8" "caml_nonstd_hw_peek_ram"
external peek8_at_view : int -> int -> Smallint.t = "caml_nonstd_hw_peek_at8" "caml_nonstd_hw_peek_at"
external peek8_at_ram : int -> int -> Smallint.t
  = "caml_nonstd_hw_peek_at_ram8" "caml_nonstd_hw_peek_at_ram"
external poke8 : int -> Smallint.t -> unit = "caml_nonstd_hw_poke8" "caml_nonstd_hw_poke"
external unsafe_poke8 : int -> Smallint.t -> unit
  = "caml_nonstd_hw_unsafe_poke8" "caml_nonstd_hw_unsafe_poke"
external poke8_at : int -> int -> Smallint.t -> unit
  = "caml_nonstd_hw_poke_at8" "caml_nonstd_hw_poke_at"
external unsafe_poke8_at : int -> int -> Smallint.t -> unit
  = "caml_nonstd_hw_unsafe_poke_at8" "caml_nonstd_hw_unsafe_poke_at"
external fill8_at : int -> int -> int -> Smallint.t -> unit
  = "caml_nonstd_hw_fill_at8" "caml_nonstd_hw_fill_at"
external unsafe_fill8_at : int -> int -> int -> Smallint.t -> unit
  = "caml_nonstd_hw_unsafe_fill_at8" "caml_nonstd_hw_unsafe_fill_at"

external fill_at : int -> int -> int -> int -> unit
  = "caml_nonstd_hw_fill_at"
external unsafe_fill_at : int -> int -> int -> int -> unit
  = "caml_nonstd_hw_unsafe_fill_at"
external blit_at : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_hw_blit_at"
external unsafe_blit_at : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_hw_unsafe_blit_at"
external blit_at_ram : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_hw_blit_at_ram"
external unsafe_blit_at_ram : int -> int -> int -> int -> int -> unit
  = "caml_nonstd_hw_unsafe_blit_at_ram"

let fill a len v = fill_at ((a asr 8) land 255) (a land 255) len v
let unsafe_fill a len v =
  unsafe_fill_at ((a asr 8) land 255) (a land 255) len v
let blit src dst len =
  blit_at ((src asr 8) land 255) (src land 255)
          ((dst asr 8) land 255) (dst land 255) len
let unsafe_blit src dst len =
  unsafe_blit_at ((src asr 8) land 255) (src land 255)
                 ((dst asr 8) land 255) (dst land 255) len

let blit_ram src dst len =
  blit_at_ram ((src asr 8) land 255) (src land 255)
              ((dst asr 8) land 255) (dst land 255) len
let unsafe_blit_ram src dst len =
  unsafe_blit_at_ram ((src asr 8) land 255) (src land 255)
                     ((dst asr 8) land 255) (dst land 255) len

let peek ?(ram = false) a = if ram then peek_ram a else peek_view a
let peek_at ?(ram = false) p o =
  if ram then peek_at_ram p o else peek_at_view p o
