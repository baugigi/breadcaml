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
    the module {!String.Ascii} (and {!StringLabels.Ascii}), use it with that
    name.

    Useful for data conversion and communication outside the Commodore world. *)

val trim : string -> string
(** [trim s] is [s] without leading and trailing whitespace.  Whitespace
    characters are the ASCII characters [' '], ['\x0C'] (form feed),
    ['\n'], ['\r'], and ['\t']. *)

val escaped : string -> string
(** [escaped s] is [s] with special characters represented by escape
    sequences, following the lexical conventions of OCaml.

    All characters outside the US-ASCII printable range \[0x20;0x7E\] are
    escaped, as well as backslash (0x2F) and double-quote (0x22).

    The function {!Scanf.unescaped} is a left inverse of [escaped],
    i.e. [Scanf.unescaped (escaped s) = s] for any string [s] (unless
    [escaped s] fails).

    @raise Invalid_argument if the result is longer than
    {!Sys.max_string_length} bytes. *)

val uppercase : string -> string
[@@ocaml.deprecated
 "Use String.Ascii.uppercase_ascii/StringLabels.Ascii.uppercase_ascii instead."]
(** Return a copy of the argument, with all lowercase letters
    translated to uppercase, including accented letters of the ISO
    Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)

val lowercase : string -> string
[@@ocaml.deprecated
 "Use String.Ascii.lowercase_ascii/StringLabels.Ascii.lowercase_ascii instead."]
(** Return a copy of the argument, with all uppercase letters
    translated to lowercase, including accented letters of the ISO
    Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)

val capitalize : string -> string
[@@ocaml.deprecated
 "Use String.Ascii.capitalize_ascii/StringLabels.Ascii.capitalize_ascii instead."]
(** Return a copy of the argument, with the first character set to uppercase,
    using the ISO Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)

val uncapitalize : string -> string
[@@ocaml.deprecated
 "Use String.Ascii.uncapitalize_ascii/StringLabels.Ascii.uncapitalize_ascii instead."]
(** Return a copy of the argument, with the first character set to lowercase,
    using the ISO Latin-1 (8859-1) character set.
    @deprecated Functions operating on Latin-1 character set are deprecated. *)

val uppercase_ascii : string -> string
(** [uppercase_ascii s] is [s] with all lowercase letters
    translated to uppercase, using the US-ASCII character set.

    @since 4.03.0 (4.05.0 in StringLabels) *)

val lowercase_ascii : string -> string
(** [lowercase_ascii s] is [s] with all uppercase letters translated
    to lowercase, using the US-ASCII character set.

    @since 4.03.0 (4.05.0 in StringLabels) *)

val capitalize_ascii : string -> string
(** [capitalize_ascii s] is [s] with the first character set to
    uppercase, using the US-ASCII character set.

    @since 4.03.0 (4.05.0 in StringLabels) *)

val uncapitalize_ascii : string -> string
(** [uncapitalize_ascii s] is [s] with the first character set to lowercase,
    using the US-ASCII character set.

    @since 4.03.0 (4.05.0 in StringLabels) *)

val to_petscii: string -> string
(** [to_petscii s] is [s] with each character translated from the US-ASCII
    coding to the PETSCII one, according to the following mapping:
    - if the character is a letter, it is mapped to the {b typeable} character
    with the corresponding glyph;
    - if the character is ['_'], ['|'], or ['\163'] (Latin-1 Pound sign), it
    is mapped to ['\164'] (LOWER ONE EIGHTH BLOCK [▁]), ['\221'] (BOX DRAWINGS
    LIGHT VERTICAL [│]), or ['\092'] (POUND SIGN [£]), respectively;
    - otherwise, the character is mapped to itself. *)

val of_petscii: string -> string
(** [of_petscii s] is [s] with each character translated from the PETSCII
    coding to the US-ASCII one, according to the following mapping:
    - if the character is a letter, it is mapped to the ASCII character with
    the corresponding glyph;
    - if the character is ['\164'] (LOWER ONE EIGHTH BLOCK [▁]), ['\221']
    (BOX DRAWINGS LIGHT VERTICAL [│]), or ['\092'] (POUND SIGN [£]), it is
    mapped to ['_'], ['|'], or ['\163'] (Latin-1 Pound sign), respectively;
    - otherwise, the character is mapped to itself. *)
