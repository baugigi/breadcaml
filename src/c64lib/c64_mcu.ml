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

(* ======================================================================== *)
(*                       MICROCONTROLLER LAYER                              *)
(* ======================================================================== *)

module Hw = C64_hw

module Gpio = C64_mcu_gpio

module Time = C64_mcu_time

module Pulse = C64_mcu_pulse

module Spi = C64_mcu_spi

module Uart = C64_mcu_uart

module I2c = C64_mcu_i2c

module Tone = C64_mcu_tone
