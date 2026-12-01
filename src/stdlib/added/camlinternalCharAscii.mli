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

(** Operations on the US-ASCII and ISO Latin-1 (8859-1) character sets: this is
    the module {!Char.Ascii}, use it with that name.

    Useful for data conversion and communication outside the Commodore 64
    world. *)

val escaped : char -> string
(** Return a string representing the given character,
    with special characters escaped following the lexical conventions
    of OCaml.
    All characters outside the ASCII printable range (32..126) are
    escaped, as well as backslash, and single-quote. *)

val lowercase : char -> char
  [@@ocaml.deprecated"Use Char.Ascii.lowercase_ascii instead."]
(** Convert the given character to its equivalent lowercase character,
    using the ISO Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)
 
val uppercase : char -> char
 [@@ocaml.deprecated"Use Char.Ascii.uppercase_ascii instead."]
(** Convert the given character to its equivalent uppercase character,
    using the ISO Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)

val lowercase_ascii : char -> char
(** Convert the given character to its equivalent lowercase character,
    using the US-ASCII character set.
    @since 4.03.0 *)

val uppercase_ascii : char -> char
(** Convert the given character to its equivalent uppercase character,
    using the US-ASCII character set.
    @since 4.03.0 *)

val to_petscii : char -> char
(** Translate the argument from ASCII to PETSCII, according to the following
    mapping:
    - Letters are translated to the typeable PETSCII characters with the
    corresponding glyphs;
    - The characters ['_'] and ['|'] are translated to ['\164'] «[▁]» and
    ['\221'] «[│]», respectively;
    - Other ASCII characters and those with code from 128 to 255 are mapped to
    themselves. *)

val of_petscii : char -> char
(** Translate the argument from PETSCII to ASCII, according to the following
    mapping:
    - PETSCII letters (both typeable and duplicate characters) are translated
    to the ASCII characters with the corresponding glyphs;
    - The characters ['\164'] «[▁]» and ['\221'] «[│]» are translated to ['_']
    and ['|'], respectively;
    - Other characters are mapped to themselves. *)
