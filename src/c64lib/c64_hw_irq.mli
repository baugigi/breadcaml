(* ——————————————————————————————————————————————————————————————————————
   The BreadCaml Project / Progetto BreadCaml
   Copyright (C) 12-Dec-2026 Piero Furiesi
   
   This program is  free software; you can redistribute  it and/or modify
   it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
   as specified in the LICENSE-en file in the project root folder.
   
   Questo  programma  è software  libero;  può  essere ridistribuito  e/o
   modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
   2, come specificato nel file  LICENZA-it nella cartella principale del
   progetto.
   —————————————————————————————————————————————————————————————————————— *)

(** This is the module {!C64_hw.Irq}: use it with that name.

    Interrupt handlers (IRQ) written in assembly. The NMI sources (the CIA 2 timers)
    are in {!C64_hw.Nmi}.

    The program gives a routine of its own, written in an assembly file linked
    with it, to be called by an interrupt source; the interrupt stub of the
    library takes care of finding out which source has fired, of acknowledging
    it and of going on to the Kernal handler (keyboard scan, clock).

    {[
      let () = [%irq "my_irq"] C64.Hw.Irq.Raster
    ]}

    [[%irq "label"]] (a syntax extension of the BreadCaml preprocessor) stands
    for the registering function of the routine [label]: it has type
    [source -> unit]. The label is not looked up by OCaml: the compiler adds the
    routine that stores its address, and the assembler resolves it, so the name
    must be a label of an assembly file given to [bcamlc]/[bcamlnat]/[bcamlopt].

    The routine is called with [JSR] in interrupt context (the I flag is set) and
    ends with [RTS]. It may change A, X and Y. It must not touch the heap, the
    OCaml values and the memory used by the runtime, nor take long: it delays the
    main program and the other interrupts. To give data to the program, it writes
    them in an area of its own that the program reads with an assembly primitive
    that masks the interrupts for the time of the reading (multi-byte data), or
    uses a flag as a semaphore.

    The library does not program the hardware: the interrupt must also be enabled
    in the CIA ([C64.Hw.Cia1], [C64.Hw.Cia2]: timers and ICR mask) or in the VIC
    ($D01A, raster line, ...). An interrupt of the VIC or of the CIA that is
    enabled while no routine is registered is never acknowledged, and blocks the
    machine. [clear] only takes the routine off the source: mask the interrupt
    first. The vectors are put back when the program ends. *)

type source =
  | Cia1_a        (** CIA1 timer A: the system tick, 60/50 Hz (IRQ) *)
  | Cia1_b        (** CIA1 timer B (IRQ) *)
  | Raster        (** VIC raster line (IRQ) *)
  | Sprite_bg     (** VIC collision sprite - background (IRQ) *)
  | Sprite_sprite (** VIC collision sprite - sprite (IRQ) *)
  | Light_pen     (** VIC light pen (IRQ) *)

val code : source -> int
(** The number of the source in the runtime (0..5). Used by [[%irq]]. *)

val clear : source -> unit
(** [clear s]: the source has no routine any more. *)
