;; ——————————————————————————————————————————————————————————————————————
;; The BreadCaml Project / Progetto BreadCaml
;; Copyright (C) 24-Dec-2026 Piero Furiesi
;;
;; This program is  free software; you can redistribute  it and/or modify
;; it under the terms of the  GNU GENERAL PUBLIC LICENSE (GPL) version 2,
;; as specified in the LICENSE-en file in the project root folder.
;;
;; Questo  programma  è software  libero;  può  essere ridistribuito  e/o
;; modificato nei termini della GNU GENERAL PUBLIC LICENSE (GPL) versione
;; 2, come specificato nel file  LICENZA-it nella cartella principale del
;; progetto.
;; ——————————————————————————————————————————————————————————————————————

;;; Music in the background with a player relocated by gt2reloc (GoatTracker 2).
;;;
;;; The glue is three routines of the program:
;;;
;;;   music_install  (primitive)  copies the tune from the program to MUSIC_BASE;
;;;   music_init     (primitive)  starts the subtune ACCU (0, 1, ...);
;;;   music_irq      (handler)    plays one frame, registered on Cia1_a (50/60 Hz)
;;;                               with [%irq "music_irq"].
;;;
;;; The tune lives in the program file as a block assembled for MUSIC_BASE
;;; (!pseudopc) and is copied there by music_install: this way the .prg is not
;;; padded up to $C000, and the heap and the stack of the program (-mem) stay
;;; below it.
;;;
;;; gt2reloc: the player (init: JSR MUSIC_BASE with A = subtune; play: JSR
;;; MUSIC_BASE + 3 once per frame; sound effects: MUSIC_BASE + 6) uses two
;;; consecutive zero page bytes, chosen with the relocator (-Z): $F7-$F8 (the
;;; RS-232 input buffer pointer of the Kernal) are used by neither the Kernal,
;;; unless the RS-232 channel is opened, nor the runtime of any of the three
;;; compilers (the zero page that the runtime saves is $02-$4D and $BE-$BF).
;;; The same two bytes are in MUSIC_ZP below.
;;;
;;; THE TUNE OF THIS FILE is a stand-in written for the example (a note every 16
;;; frames, from a table read through the zero page pointer), so that the example
;;; runs without a tune: to use a real one, delete the block between music_blob
;;; and music_blob_end and write
;;;
;;;         music_blob
;;;         !pseudopc MUSIC_BASE { !binary "mytune.bin",,2 }  ;skip the PRG address
;;;         music_blob_end
;;;
;;; with  gt2reloc mysong.sng mytune.prg -Z F7 -W C0  (the options are those of
;;; ltreloc, the relocator of the GoatTracker family: see its help), and check
;;; that MUSIC_BASE is the player address you gave (here $C000).

MUSIC_BASE      = $C000
MUSIC_ZP        = $F7           ;2 bytes, the same given to gt2reloc -Z

SID_V1_FREQ_LO  = $D400
SID_V1_FREQ_HI  = $D401
SID_V1_PW_HI    = $D403
SID_V1_CTRL     = $D404
SID_V1_AD       = $D405
SID_V1_SR       = $D406
SID_VOLUME      = $D418

;;; music_install: unit -> unit. Copies the blob to MUSIC_BASE.
music_install
        LDA # <music_blob
        STA MUSIC_ZP
        LDA # >music_blob
        STA MUSIC_ZP + 1
        LDA # <MUSIC_BASE
        STA MUSIC_ZP + 2        ;$F9-$FA: the destination (RS-232 output buffer
        LDA # >MUSIC_BASE       ;pointer, free like $F7-$F8)
        STA MUSIC_ZP + 3
        LDX # >(music_blob_end - music_blob + 255)      ;pages to copy
        LDY # 0
-       LDA (MUSIC_ZP),Y
        STA (MUSIC_ZP + 2),Y
        INY
        BNE -
        INC MUSIC_ZP + 1
        INC MUSIC_ZP + 3
        DEX
        BNE -
        LDA # 0
        STA MUSIC_ZP            ;the player sets them in its init
        STA MUSIC_ZP + 1
        JMP music_unit

;;; music_init: int -> unit. Starts the subtune (the interrupts are masked while the
;;; player initialises: it may be playing already).
music_init
        LSR ACCU + 1
        ROR ACCU                ;ACCU := Int_val(ACCU)
        LDA ACCU
        PHP
        SEI
        JSR MUSIC_BASE
        PLP
music_unit
        LDX # <Val_unit
        STX ACCU
        LDY # 0
        STY ACCU + 1
        RTS

;;; the handler: one frame of music, 50 or 60 times per second
music_irq
        JMP MUSIC_BASE + 3

;;; --- the stand-in tune ------------------------------------------------------
music_blob
!pseudopc MUSIC_BASE {
        JMP .init               ;MUSIC_BASE + 0: init, A = subtune
        JMP .play               ;MUSIC_BASE + 3: play, once per frame
        !fill $20 - 6, 0
.frames !word 0                 ;MUSIC_BASE + $20: the frame counter, read by the example
.init   STA .subtune
        LDA # <.notes
        STA MUSIC_ZP
        LDA # >.notes
        STA MUSIC_ZP + 1
        LDA # 0
        STA .step
        STA .frames
        STA .frames + 1
        STA SID_V1_FREQ_LO
        LDA # $08
        STA SID_V1_PW_HI
        LDA # $09
        STA SID_V1_AD
        LDA # $A9
        STA SID_V1_SR
        LDA # $0F
        STA SID_VOLUME
        RTS
.play   INC .frames
        BNE +
        INC .frames + 1
+       LDA .frames
        AND # $0F
        BNE .end
        LDA # $40               ;pulse, gate off for a frame between notes
        STA SID_V1_CTRL
        LDA .frames
        LSR
        LSR
        LSR
        LSR
        AND # 3                 ;a note every 16 frames, 4 notes
        TAY
        LDA (MUSIC_ZP),Y        ;the zero page pointer: this is what is tested
        CLC
        ADC .subtune            ;another subtune = another octave... sort of
        STA SID_V1_FREQ_HI
        LDA # $41
        STA SID_V1_CTRL
.end    RTS
.notes  !byte $11, $15, $19, $22
.subtune !byte 0
.step   !byte 0
}
music_blob_end
