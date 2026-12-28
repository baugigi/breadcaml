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

(** Low level hardware access. Nothing here is portable and little is safe. *)


(** Raw memory access.

    Addresses are 16 bit, OCaml ints are 15 bit, so two encodings exist:
    - {b short}: [a] in [0 .. 0x3FFF] is address [a]; [a] in
      [-0x4000 .. -1] is address [a + 0x10000] ([0xC000 .. 0xFFFF]).
      Use [0xD020 - 0x10000] to write [0xD020] (the preprocessor computes
      the expression at compile time).
    - {b page}: [peek_at page off] is address [page * 256 + off],
      with [page] and [off] in [0 .. 255]. Reaches the whole 64 KB.

    Values written are masked to 8 bits. Arguments are never validated. *)
module Mem = C64_hw_mem

(** The Smallint variants of {!Mem} with optional arguments, or that need a
    loop, as ordinary functions. They are in a module of their own, so that the
    programs that use only the primitives of {!Mem} do not pay for them. *)
module Mem8 = C64_hw_mem8

(** Blocking of the non maskable interrupt. *)
module Nmi = C64_hw_nmi

(** IRQ handlers in assembly, see {!C64_hw_irq}. *)
module Irq = C64_hw_irq

(** Chip registers. [peek off] / [poke off v] access the register at offset
    [off] from the chip base (0..127); [v] is masked to 8 bits. No checks. *)

(** VIC-II, base [$D000]. *)
module Vic = C64_hw_vic

(** SID, base [$D400]. Most registers are write-only. *)
module Sid = C64_hw_sid

(** Register offsets shared by the two CIAs. *)
module Cia = C64_hw_cia

(** CIA 1, base [$DC00] (keyboard, joysticks, IRQ). Reading [Cia.icr]
    clears the interrupt flags. *)
module Cia1 = C64_hw_cia1

(** CIA 2, base [$DD00] (serial bus, user port, VIC bank, NMI). *)
module Cia2 = C64_hw_cia2

(** User port (CIA 2 port B, PA2, /FLAG2). The pins PB0..PB7 are the port B
    bits; PB6 and PB7 can also be driven by the CIA 2 timers (see
    {!Mcu.Tone}). Pin masks are 8 bit (bit [n] = PB[n]); values are masked.
    Direction bits: 1 = output. Reset state: all inputs.

    {b Hardware warning.} The user port is wired DIRECTLY to CIA 2 (a
    6526, no longer made, often soldered, which also drives the IEC bus and
    the VIC bank through port A): there is no buffering, no current limiting
    and no ESD protection. Pins are 5 V TTL/CMOS levels, sink/source only a
    few mA, and must never see a voltage below 0 V or above ~5.25 V. Never
    connect the 9 V AC pins to anything. Read the "User port: hardware
    safety" notes (userport.md) before connecting anything; use series
    resistors, buffers and level shifters, plug only with the power off.

    {b Caveats.} The bit operations ([set_bits], [clear_bits], [toggle_bits],
    [dir_out], [dir_in]) are read-modify-write: [set_bits] etc. read the
    {e pins}, so a heavily loaded output can read back wrong and corrupt the
    other bits. PA2 shares port A with the VIC bank and the serial bus: only
    bit 2 is ever modified. [flag2] reads the CIA 2 interrupt register, which
    clears {e all} its flags and is incompatible with {!Nmi.block}.
    The timing primitives of {!Mcu} use timer B (the tone generator and UART
    use timer A and PB6/PB7): do not mix them with {!Nmi.block} or
    {!Cia2.poke} on the timer registers. *)
module Userport = C64_hw_userport

(** Kernal I/O routines (through the jump table), one primitive per
    routine, for the serial bus (disk drives, SD2IEC). Low level: nothing is
    checked and no exception is raised.

    Functions that can fail return the Kernal error code ([0] = no error).
    Most {e DOS} errors (file not found on [open_file], disk full, ...) are
    not reported by the Kernal but by the drive error channel (logical file
    15, secondary address 15) and, partly, by {!readst}.

    Logical file numbers [lfn] are 1..255 and unique among the open files (at
    most 10 files can be open together); [dev] is the device number (8 is the
    first disk drive); [sa] is the secondary address (the drive channel,
    0..15; 255 = none). File names and commands are at most 255 characters
    (longer ones are truncated) and are used in place, so they are read while
    the Kernal runs, with no allocation.

    {b Current channels.} After {!chkin}/{!chkout} the standard input/output
    (keyboard, screen: [print_string], [read_line], {!Key}...) is redirected
    to the file until {!clrchn} is called. Always call {!clrchn} before
    returning to normal I/O. Files are not closed by the end of the program
    (use {!close} or {!clall}); a drive keeps its file open with the LED on.

    Addresses are in the {e page form} [page off] (see {!Mem}): the 16 bit
    address [page * 256 + off] with both values in [0..255]. *)
module Kernal = C64_hw_kernal

(** Color RAM, base [$D800]: offsets 0..999; [peek] returns the low nybble. *)
module Color = C64_hw_color
