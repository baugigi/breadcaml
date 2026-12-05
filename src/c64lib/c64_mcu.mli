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

(** {1 Microcontroller layer}

    Arduino-like services built on {!Hw.Userport}: GPIO, delays, pulses, SPI,
    serial (UART), I2C and tone generation. Pins are numbered [0..7] = PB0..PB7
    and [8] = PA2 (GPIO only; every other service needs a PB pin). The pins
    have passive pull-ups; the levels are 3.3-5 V CMOS/TTL and the CIA can only
    source/sink a few mA: use buffers for anything but logic signals.

    {b Time.} Durations are in CPU cycles (or us, converted with the video
    standard found in [$02A6], 0 = NTSC / 1 = PAL: 1 us = 1.0227 / 0.9852
    cycles). OCaml integers are 15 bit: a single wait/pulse is at most 16383
    cycles (~16 ms). The loops of the bit-banging services run in assembly;
    calls from OCaml add their own overhead (about 100-300 cycles).

    {b Timers.} {!Time}, {!Pulse} and the receive timeouts use CIA 2 timer B;
    {!Uart} and {!Tone} (PB6) use timer A; [Tone] on PB7 uses timer B.
    [Sound.frame_cycles] uses timer B as well. They are not reentrant and are
    incompatible with {!Hw.Nmi.block}.

    {b Interrupts.} A UART frame is sent/received with interrupts disabled
    (about 1 ms at 9600 baud); there is no buffering, so the sender must wait
    for the receiver. *)

module Hw = C64_hw


(** General purpose I/O. *)
module Gpio = C64_mcu_gpio

(** Delays and a free running clock. *)
module Time = C64_mcu_time

(** Single pulses. [pin] is a PB pin, already an output for [out]. *)
module Pulse = C64_mcu_pulse

(** SPI master (bit banged, MSB first). Chip select is up to the caller
    ({!Gpio}). A bit takes about 50-100 cycles (about 10 kHz) at [delay = 0];
    each unit of [delay] adds 10 cycles per bit. *)
module Spi = C64_mcu_spi

(** Serial port, 8N1, bit banged with timer A (no flow control, no buffer).
    Best up to 9600 baud. Bytes are sent as they are: a string literal is
    PETSCII (see the BreadCaml preprocessor). *)
module Uart = C64_mcu_uart

(** I2C master, bit banged over open drain pins (pin low = driven low,
    high = input): add external pull-ups (4.7k to +5V) for reliable use.
    Slow (a few kHz). Addresses are 7 bit. *)
module I2c = C64_mcu_i2c

(** Square wave by hardware: PB6 (timer A) or PB7 (timer B), 8..16383 Hz
    (the resolution is 1 cycle of the half period). *)
module Tone = C64_mcu_tone
