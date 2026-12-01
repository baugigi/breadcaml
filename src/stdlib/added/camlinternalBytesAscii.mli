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

(** Operations on the ASCII character set and its Latin-1 extension: this is
    the module {!Bytes.Ascii} (and {!BytesLabels.Ascii}), use it with that
    name.

    Useful for data conversion and communication outside the Commodore world. *)

val trim : bytes -> bytes
(** Return a copy of the argument, without leading and trailing whitespace.
    The bytes regarded as whitespace are the ASCII characters [' '], ['\012'],
    ['\n'], ['\r'], and ['\t']. *)

val escaped : bytes -> bytes
(** Return a copy of the argument, with special characters represented by
    escape sequences, following the lexical conventions of OCaml.  All
    characters outside the ASCII printable range (32..126) are escaped, as
    well as backslash and double-quote.
    @raise Invalid_argument if the result is longer than
      {!Sys.max_string_length} bytes. *)

val uppercase : bytes -> bytes
[@@ocaml.deprecated
 "Use Bytes.Ascii.uppercase_ascii/BytesLabels.Ascii.uppercase_ascii instead."]
(** Return a copy of the argument, with all lowercase letters
    translated to uppercase, including accented letters of the ISO
    Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)

val lowercase : bytes -> bytes
[@@ocaml.deprecated
 "Use Bytes.Ascii.lowercase_ascii/BytesLabels.Ascii.lowercase_ascii instead."]
(** Return a copy of the argument, with all uppercase letters
    translated to lowercase, including accented letters of the ISO
    Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)

val capitalize : bytes -> bytes
[@@ocaml.deprecated
 "Use Bytes.Ascii.capitalize_ascii/BytesLabels.Ascii.capitalize_ascii instead."]
(** Return a copy of the argument, with the first character set to uppercase,
    using the ISO Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)

val uncapitalize : bytes -> bytes
[@@ocaml.deprecated
 "Use Bytes.Ascii.uncapitalize_ascii/BytesLabels.Ascii.uncapitalize_ascii instead."]
(** Return a copy of the argument, with the first character set to lowercase,
    using the ISO Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)

val uppercase_ascii : bytes -> bytes
(** Return a copy of the argument, with all lowercase letters
    translated to uppercase, using the US-ASCII character set.
    @since 4.03.0 (4.05.0 in BytesLabels) *)

val lowercase_ascii : bytes -> bytes
(** Return a copy of the argument, with all uppercase letters
    translated to lowercase, using the US-ASCII character set.
    @since 4.03.0 (4.05.0 in BytesLabels) *)

val capitalize_ascii : bytes -> bytes
(** Return a copy of the argument, with the first character set to uppercase,
    using the US-ASCII character set.
    @since 4.03.0 (4.05.0 in BytesLabels) *)

val uncapitalize_ascii : bytes -> bytes
(** Return a copy of the argument, with the first character set to lowercase,
    using the US-ASCII character set.
    @since 4.03.0 (4.05.0 in BytesLabels) *)

val to_petscii: bytes -> bytes
(** Return a copy of the argument, with each byte translated from the US-ASCII
    coding to the PETSCII one, according to the following mapping:
    - if the byte is a letter, it is mapped to the {b typeable} character with
    the corresponding glyph;
    - if the byte is ['_'], ['|'], or ['\163'] (Latin-1 Pound sign), it is
    mapped to ['\164'] (LOWER ONE EIGHTH BLOCK [▁]), ['\221'] (BOX DRAWINGS
    LIGHT VERTICAL [│], or ['\092'] (POUND SIGN [£]), respectively;
    - otherwise, the byte is mapped to itself. *)

val of_petscii: bytes -> bytes
(** Return a copy of the argument, with each byte translated from the US-ASCII
    coding to the PETSCII one, according to the following mapping:
    - if the byte is a letter, it is mapped to the ASCII character with the
    corresponding glyph;
    - if the byte is ['\164'] (LOWER ONE EIGHTH BLOCK [▁]), ['\221'] (BOX
    DRAWINGS LIGHT VERTICAL [│], or ['\092'] (POUND SIGN [£]), it is mapped to
    ['_'], ['|'], or ['\163'] (Latin-1 Pound sign), respectively;
    - otherwise, the byte is mapped to itself. *)
