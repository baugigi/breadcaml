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

(** This is the module {!C64_hw.Nmi}: use it with that name.

    NMI handlers written in assembly, and the blocking of the NMIs.

    {b Handlers.} As the IRQ ones of {!C64_hw.Irq} (same interrupt stub, same rules for
    the routine: [JSR] in interrupt context, ends with [RTS], may change A, X and Y, no
    heap, no OCaml values), but for the two interrupts that the CIA 2 raises on the NMI
    line. [[%nmi "label"]] (a syntax extension of the BreadCaml preprocessor) stands
    for the registering function of the routine [label], of type [source -> unit]:

    {[
      let () = [%nmi "my_nmi"] C64.Hw.Nmi.Cia2_a
    ]}

    The stub tells a CIA 2 interrupt from the RESTORE key (empty ICR), which it passes
    to the old handler. The library does not program the CIA 2: timers and ICR mask
    are up to the program ({!C64_hw.Cia2}). An NMI that is enabled while no routine is
    registered is acknowledged by nobody and, since an NMI is edge triggered, the next
    ones are lost. [clear] only takes the routine off the source: mask the interrupt
    first. The vectors are put back when the program ends. *)

type source =
  | Cia2_a        (** CIA2 timer A (NMI) *)
  | Cia2_b        (** CIA2 timer B (NMI) *)

val code : source -> int
(** The number of the source in the runtime (6 or 7). Used by [[%nmi]]. *)

val clear : source -> unit
(** [clear s]: the source has no routine any more. *)

external block : unit -> unit = "caml_nonstd_hw_nmi_block"
(** Makes NMIs (RESTORE key included) harmless: required before
    [peek ~ram:true] / [peek_at ~ram:true] outside [$A000-$BFFF] (there only the
    BASIC ROM goes off, and it is not needed), which switch all ROMs off for a
    few cycles. It uses CIA 2 timer A and disables {e all} the CIA 2 interrupts: the
    NMI handlers registered with [[%nmi]] are not called until {!unblock}, and the
    program must enable their interrupts again afterwards. The NMI vector that was in
    use (the Kernal's, or the stub of the handlers) is saved and put back by
    {!unblock}. Do not use it while a music player or another CIA 2 NMI source is
    running. The state is cleared by {!unblock} or at program exit. *)

external unblock : unit -> unit = "caml_nonstd_hw_nmi_unblock"
(** Puts back the NMI vector that {!block} found (the Kernal's if {!block} was not
    called) and disables the CIA 2 interrupts. *)
