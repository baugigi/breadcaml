;; ——————————————————————————————————————————————————————————————————————
;; The BreadCaml Project / Progetto BreadCaml
;; Copyright (C) 21-Apr-2026 Piero Furiesi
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

;; -----------------------------------------------------------------------------
;;      KERNAL OUT (bcamlopt -kernal-off)
;; -----------------------------------------------------------------------------
;; While the program runs the CPU port is C64_R6510_NOROM: no BASIC ROM, no
;; Kernal ROM, the I/O area visible. RAM is therefore readable in $A000-$BFFF
;; and $E000-$FFFF. The program switches a ROM in only for the duration of a
;; call to one of its routines (caml_JSR_BASROM, caml_JSR_KRN, caml_CHROUT,
;; caml_GETIN in loader.asm). Inside such a window the code touches only
;; registers, the zero page, low RAM and the heap.
;;
;; Interrupts. With the Kernal out the hardware vectors $FFFA-$FFFF are read
;; from RAM. The IRQ and NMI handlers below hand over to the Kernal's own
;; entry points ($FF48 and $FE43, hence its vectors $0314/$0316/$0318 and the
;; keyboard scan, the jiffy clock and the cursor blink keep working as usual)
;; with all ROMs switched in, after pushing a fake interrupt frame: the
;; Kernal's final RTI "returns" to a stub that switches the ROMs out again and
;; executes the real RTI. Everything here is below $A000 (the stubs run with
;; the BASIC ROM in).

!zone caml_KRNOUT {

caml_krn_on                             ;Kernal in (BASIC out). Keeps A, flags.
        PHP
        PHA
        LDA # C64_R6510_KRN
        STA C64_R6510
        PLA
        PLP
        RTS

caml_krn_off                            ;Kernal out. Keeps A, flags.
        PHP
        PHA
        LDA # C64_R6510_NOROM
        STA C64_R6510
        PLA
        PLP
        RTS

caml_krn_chrout                         ;CHROUT with A = char. Keeps A, X, Y.
        PHA
        LDA # C64_R6510_KRN
        STA C64_R6510
        PLA
        JSR C64_CHROUT
        PHA
        LDA # C64_R6510_NOROM
        STA C64_R6510
        PLA
        RTS

caml_krn_getin                          ;GETIN: A = char or 0, Z set if none.
        LDA # C64_R6510_KRN
        STA C64_R6510
        JSR C64_GETIN
        PHA
        LDA # C64_R6510_NOROM
        STA C64_R6510
        PLA
        RTS

        ;; IRQ: the hardware pushed P and the return address.
.sa     !byte 0
caml_krn_irq
        STA .sa
        LDA # >.ret                     ;Fake frame: return address (.ret), P=0;
        PHA                             ; it is the one the Kernal's RTI pops.
        LDA # <.ret
        PHA
        LDA # 0                         ;P=0: B clear, so $FF48 sees an IRQ
        PHA
        LDA # C64_R6510_ALLROM
        STA C64_R6510
        LDA .sa
        JMP $FF48                       ;Kernal IRQ entry

.ret    PHA                             ;Back from the Kernal: ROMs out again,
        LDA # C64_R6510_NOROM           ; then the real RTI (the interrupt frame
        STA C64_R6510                   ; is still on the stack).
        PLA
        RTI

        ;; NMI: same scheme.
.san    !byte 0
caml_krn_nmi
        STA .san
        LDA # >.nret
        PHA
        LDA # <.nret
        PHA
        LDA # 0
        PHA
        LDA # C64_R6510_ALLROM
        STA C64_R6510
        LDA .san
        JMP $FE43                       ;Kernal NMI entry (SEI; JMP ($0318))

.nret   PHA
        LDA # C64_R6510_NOROM
        STA C64_R6510
        PLA
        RTI

caml_krn_init                           ;Install the vectors (they are RAM
        LDA # <caml_krn_nmi             ; writes: the ROMs are still in).
        STA $FFFA
        LDA # >caml_krn_nmi
        STA $FFFB
        LDA # <$FCE2                    ;RESET: the Kernal's
        STA $FFFC
        LDA # >$FCE2
        STA $FFFD
        LDA # <caml_krn_irq
        STA $FFFE
        LDA # >caml_krn_irq
        STA $FFFF
        RTS

caml_krn_exit                           ;With the ROMs in again the hardware
        RTS                             ; vectors are the Kernal's: nothing to do.

} ;!zone caml_KRNOUT

!if * > C64_BASROM {
  !serious "ERROR: kernalout.asm must stay below the BASIC ROM ($A000)."
}
