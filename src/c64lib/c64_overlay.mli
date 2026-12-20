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

(** Code overlays: the code of some functions lives in files on disk and is
    loaded, one at a time, in an area of RAM reserved by the compiler.  Only
    [bcamlc] and [bcamlnat] support them.

    {b Declaration.}  An overlay is a function [unit -> unit] defined with
    the extension [[%overlay "file" (fun () -> body)]], with [file] the name
    of the file (at most 16 characters of [A-Z a-z 0-9 . _ -], written in
    lowercase like the other file names of a program):

    {[ let draw = [%overlay "draw.ovl" (fun () -> ... )] ]}

    The expression has the type {!t} and can only be used with {!call}: there
    is no way to apply the function directly, so its code, which is not in
    memory when another overlay is loaded, is never jumped to by mistake.
    The parameters and the results travel through global variables (a [ref],
    an array...).

    {b What goes in the file.}  The code of the body of the function: the
    closures that the body creates ([fun], local [let rec], partial
    applications...) are in the resident code, so they can outlive the call
    and be called after another overlay has been loaded.  The area has the
    size of the largest overlay; [bcamlc] writes the files next to the
    program ([-o]) and they must be on the disk of {!Disk.default_device},
    which must be reachable by the Kernal ([Hw.Kernal.load_at]).  The load
    time is that of a PRG of the size of the overlay (a 1541 reads about
    300 bytes per second without a fast loader), so an overlay called again
    and again between other ones is better kept in the resident code: {!call}
    loads the file only if the overlay is not already in the area.

    {b Rules.}  An overlay cannot call another overlay (the program is the
    orchestrator): {!call} inside an overlay raises {!Error}.  The code of
    an overlay cannot be an interrupt handler (the area is in RAM but its
    content changes under the feet of the interrupts).  The files must come
    from the same compilation as the program; this is the developer's
    responsibility and is deliberately not checked (files of another build
    contain wrong absolute addresses).
    The extension is checked by the preprocessor: the argument must be
    [fun () -> ...] and the body cannot mention {!call}. *)

exception Error of string
(** A load failed (the message tells the file and the Kernal error code or
    the status), or an overlay called another one. *)

type t
(** An overlay. *)

val make : string -> (unit -> unit) -> t
(** [make file run] is what [[%overlay "file" (fun () -> ...)]] expands to,
    where the compiler places [run] in the file; do not use it directly. *)

val call : t -> unit
(** [call o] loads the file of [o] in the area, if [o] is not already there,
    and runs it.  Raises {!Error} if the load fails (the exceptions of the
    overlay are propagated). *)

val is_resident : t -> bool
(** Whether the code of [o] is in the area now. *)

val forget : unit -> unit
(** Considers the area as empty: the next {!call} loads the file again (after
    a disk change, for instance). *)
