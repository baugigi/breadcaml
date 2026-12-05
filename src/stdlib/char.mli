(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 21-Apr-2026 Piero Furiesi

                   3RD PARTY SOFTWARE / SOFTWARE DI TERZI
           OCaml Core System - (C) 1996 INRIA <https://ocaml.org>

   Modifications / Modifiche: 21-Apr-2026 Piero Furiesi

   This file  is distributed under  the terms  of the GNU  LESSER GENERAL
   PUBLIC LICENSE  (LGPL) version 2.1,  with the exception stated  in the
   LICENSE  file.
   Modifications:  (*-- and  --*)  enclose original  code  that has  been
   commented out; (*++  and ++*) delimit new code sections;  new notes in
   OCamldoc comments are marked with {i {b BreadCaml Note} text…  }.

   Questo file è distribuito nei  termini della GNU LESSER GENERAL PUBLIC
   LICENSE (LGPL) versione 2.1, con l’eccezione indicata nel file LICENSE
   (in inglese).
   Modifiche: il codice originale  escluso tramite commentatura è incluso
   tra (*-- e --*); (*++ e  ++*) delimitano il nuovo codice; il marcatore
   {i {b BreadCaml Note} testo…  } indica note ai commenti di OCamldoc.
   —————————————————————————————————————————————————————————————————————— *)
(**************************************************************************)
(*                                                                        *)
(*                                 OCaml                                  *)
(*                                                                        *)
(*             Xavier Leroy, projet Cristal, INRIA Rocquencourt           *)
(*                                                                        *)
(*   Copyright 1996 Institut National de Recherche en Informatique et     *)
(*     en Automatique.                                                    *)
(*                                                                        *)
(*   All rights reserved.  This file is distributed under the terms of    *)
(*   the GNU Lesser General Public License version 2.1, with the          *)
(*   special exception on linking described in the file LICENSE.          *)
(*                                                                        *)
(**************************************************************************)

(** Character operations. *)

(*++ *)
(** Characters are the elements of [string] and [bytes] values; they represent
    bytes (8-bit integers), that is, each [char] value corresponds one-to-one to
    an integer between 0 and 255. The integer represented by a [char] value is
    its "character code". BreadCaml runtime and library functions use the
    {b PETSCII encoding}, unless otherwise specified.

    {1 Pre-processing of character literals}

    The Breadcaml preprocessor translates [char] literals to PETSCII, according
    to the following rules:
    - Letters are translated to the {{!classify} typeable} PETSCII characters
    with the corresponding glyphs of the {{!charset} shifted character set};
    - The characters ['_'] and ['|'] are translated to ['\164'] «[▁]» and
    ['\221'] «[│]», respectively;
    - Other characters are mapped to themselves.

    The following definitions apply:
    
    {1:charset PETSCII character sets}
      
    - {b Unshifted set:} the Commodore 64 startup character set, also called
    "Uppercase/Graphics". When this set is active, pressing an alphabetic key
    displays a capital letter, while pressing it along with «SHIFT» displays the
    graphic glyph shown on the right on the front face of the key.
    - {b Shifted set:} the character set that is obtained by pressing the
    SHIFT+CBM key combination once when the unshifted set is active, also called
    "Lowercase/Uppercase". When this set is active, pressing an alphabetic key
    displays a lowercase letter, while pressing it along with «SHIFT» displays
    an uppercase letter. {b This is the default character set for the BreadCaml
    runtime environment and library functions.}

    {1:classify PETSCII character classification}

    - {b Control character:} a character with a code in the ranges 0-31 or
    128-159.  Control characters have no associated glyphs (although they can be
    represented by "reverse" glyphs when the Commodore 64 is in "quote mode" or
    "insert mode").
    - {b Letter:} a character whose glyph is a letter.
    - {b Digit:} a character whose glyph is a decimal digit.
    - {b Whitespace:} the space character [' '] and the control character
    ['\r'].
    
    - {b Symbol:} a character with a code in the ranges
    {ul
    {- 33-47 (['!'], ['"'], ['#'], ['$'], ['%'], ['&'], ['\''], ['('], [')'],
    ['*'], ['+'], [','], ['-'], ['.'], ['/']),}
    {- 58-64 ([':'], [';'], ['<'], ['='], ['>'], ['?'], ['\@']),}
    {- 91-95 (['\['], ['\092'] «[£]», ['\]'], ['\094'] «[↑]», ['\095'] «[←]»).}}
    - {b Graphic character:} any other character different from the preceding
    ones.
    - {b Printable character:} a character associated with a glyph, even if
    empty. All characters are printable, except for control characters.
    - {b Duplicate character:} a character whose code is in the ranges {b
    96-127} or {b 224-255}. Duplicate characters display the same glyphs as the
    corresponding characters in the ranges {b 192-223} and {b 160-190}.
    Notably, ['\126'] and ['\255'] are both duplicates of ['\222'] («[🮖]», or
    «[π]» in the unshifted set).
    - {b Typeable character:} a character which can be generated from the
    Commodore 64 keyboard. All characters are typeable, except for duplicate
    ones.
*)

external code : char -> int = "%identity"
(** [code c] is the 8-bit integer associated with the character [c]. *)

val chr : int -> char
(** [chr i] is the character associated with the integer [i].
    @raise Invalid_argument if the argument is outside the range 0-255. *)

val is_control: char -> bool
(** [is_control c] is [true] if and only if [c] is a {{!classify} control
    character}. *)

val is_letter: char -> bool
(** [is_letter c] is [true] if and only if [c] is a {{!classify} letter}. *)

val is_upper: char -> bool
(** [is_upper c] is [true] if and only if [c] is an uppercase {{!classify}
    letter}. *)

val is_lower: char -> bool
(** [is_lower c] is [true] if and only if [c] is a lowercase {{!classify}
    letter}. *)

val is_digit: char -> bool
(** [is_digit c] is [true] if and only if [c] is a {{!classify} digit}. *)

val is_alphanum: char -> bool
(** [is_alphanum c] is [true] if and only if [c] is a {{!classify} letter} or a
    {{!classify} digit}. *)

val is_white: char -> bool
(** [is_white c] is [true] if and only if [c] is a {{!classify} whitespace
    character}. *)

val is_symbol: char -> bool
(** [is_symbol c] is [true] if and only if [c] is a {{!classify} symbol}. *)

val is_graphic: char -> bool
(** [is_graphic c] is [true] if and only if [c] is a {{!classify} graphic
    character}. *)

val is_print: char -> bool
(** [is_print c] is [true] if and only if [c] is a {{!classify} printable
    character}. *)

val is_type: char -> bool
(** [is_type c] is [true] if and only if [c] is a {{!classify} typeable
    character}. *)

val is_dup: char -> bool
(** [is_dup c] is [true] if and only if [c] is a {{!classify} duplicate
    character}. *)

val dup: char -> char option
(** [dup c] is [Some d] if [d] is the {{!classify} duplicate} of [c], else
    [None]. If [c] is ['\222'], which has two duplicates ['\126'] and ['\255'],
    [dup c] returns [Some '\126']. *)

val org: char -> char option
(** [org d] is [Some c] if [d] is a {{!classify} duplicate} of [c], else
    [None]. *)

val lowercase_petscii : char -> char
(** [lowercase_petscii c] is the character corresponding to the {{!classify}
    letter} [c] converted to lowercase; if [c] is not a letter, then
    [lowercase_petscii c] is [c]. *)

val uppercase_petscii : char -> char
(** [uppercase_petscii c] is the {{!classify} typeable character} corresponding
    to the {{!classify} letter} [c] converted to uppercase; if [c] is not a
    letter, then [uppercase_petscii c] is [c].

    Note that [uppercase_petscii(lowercase_petscii c)] <> [c] if and only if [c]
    is a duplicate letter character. *)

(** {1 Deprecated functions}

    These functions are here only for compatibility with the original OCaml
    [Char] module.
*)

val escaped : char -> string
  [@@ocaml.deprecated "Use [Char.Ascii.escaped] instead."]
(** Return a string representing the given character, with special characters
    escaped following the lexical conventions of OCaml. All characters outside
    the ASCII printable range (32..126) are escaped, as well as backslash, and
    single-quote.
    @deprecated Use the functions in the {!Ascii} module to operate on
      the ASCII character set. *)

val lowercase : char -> char
  [@@ocaml.deprecated "Use [lowercase_petscii] instead."]
(** [lowercase] is an alias for {!lowercase_petscii}.
    @deprecated Use the functions in the {!Ascii} module to operate on
      the ASCII character set. *)

val uppercase : char -> char
  [@@ocaml.deprecated "Use [uppercase_petscii] instead."]
(** [uppercase] is an alias for {!uppercase_petscii}.
    @deprecated Use the functions in the {!Ascii} module to operate on
      the ASCII character set. *)

val lowercase_ascii : char -> char
  [@@ocaml.deprecated "Use [lowercase_petscii] instead."]
(** [lowercase_ascii] is an alias for {!lowercase_petscii}.
    @deprecated Use the functions in the {!Ascii} module to operate on
      the ASCII character set. *)

val uppercase_ascii : char -> char
  [@@ocaml.deprecated "Use [uppercase_petscii] instead."]
(** [uppercase_ascii] is an alias for {!uppercase_petscii}.
    @deprecated Use the functions in the {!Ascii} module to operate on
      the ASCII character set. *)

(** {1 Operations on the ASCII and Latin-1 character sets} *)

(** Operations on the US-ASCII and ISO Latin-1 (8859-1) character sets.

    Useful for data conversion and communication outside the Commodore 64
    world. *)
module Ascii = CamlinternalCharAscii

(** {1 PETSCII memonic constants} *)

(** The following modules define several mnemonic constants to easily reference
    PETSCII characters and their associated glyphs:
    - {!Shifted} and {!Unshifted} modules provide mmnemonics for the {{!charset}
    shifted} and {{!charset} unshifted} character sets, respectively;
    - {!Control} is the subset of mnemonics referencing {{!classify} control
    characters};
    - {!ShiftedOnly} and {!UnshiftedOnly} modules are the subsets of mnemonics
    referencing glyphs available in the {{!charset} shifted} or {{!charset}
    unshifted} character sets only;
    - {!Common} is the subsets of mnemonics referencing glyphs available in both
    the {{!charset} shifted} and {{!charset} unshifted} character sets.
 *)

(** Mnemonic constants for PETSCII control characters *)
module Control = CamlinternalControl

(** Mnemonic constants for glyphs available in both character sets *)
module Common = CamlinternalCommon

(** Mnemonic constants for glyphs available only in the shifted set *)
module ShiftedOnly = CamlinternalShiftedOnly

(** Mnemonic constants for glyphs available only in the unshifted set *)
module UnshiftedOnly = CamlinternalUnshiftedOnly

(** Mnemonic constants for the shifted character set *)
module Shifted = CamlinternalShifted

(** Mnemonic constants for the unshifted character set *)
module Unshifted = CamlinternalUnshifted



(** {1 Comparison and equality} *)
(* ++*)
(*--
val lowercase_ascii : char -> char
(** Convert the given character to its equivalent lowercase character,
   using the US-ASCII character set.
   @since 4.03.0 *)

val uppercase_ascii : char -> char
(** Convert the given character to its equivalent uppercase character,
   using the US-ASCII character set.
   @since 4.03.0 *)
--*)

type t = char

(** An alias for the type of characters. *)

val compare: t -> t -> int
(** The comparison function for characters, with the same specification as
    {!Stdlib.compare}.  Along with the type [t], this function [compare]
    allows the module [Char] to be passed as argument to the functors
    {!Set.Make} and {!Map.Make}. *)

val equal: t -> t -> bool
(** The equal function for chars.
    @since 4.03.0 *)

(**/**)

(* The following is for system use only. Do not call directly. *)

external unsafe_chr : int -> char = "%identity"
