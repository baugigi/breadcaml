;; ——————————————————————————————————————————————————————————————————————
;; The BreadCaml Project / Progetto BreadCaml
;; Copyright (C) 12-Dec-2026 Piero Furiesi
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
;; -----------------------------------------------------------------------------
;;                  C64.Hw.Irq and C64.Hw.Nmi - interrupt handlers written in assembly
;; -----------------------------------------------------------------------------
;; The program registers assembly routines (labels of its own .asm files, see
;; [%irq "label"] and [%nmi "label"] in c64_hw_irq.mli and c64_hw_nmi.mli) for the interrupt sources below. One stub,
;; chained to the IRQ vector (CINV) and one chained to the NMI vector (NMINV),
;; finds out which sources have fired and calls the routine registered for each
;; (JSR: it ends with RTS).
;;
;;   source  0  CIA1 timer A (the system tick, 60/50 Hz)       IRQ, ICR bit 0
;;           1  CIA1 timer B                                   IRQ, ICR bit 1
;;           2  VIC raster                                     IRQ, $D019 bit 0
;;           3  VIC sprite - background collision              IRQ, $D019 bit 1
;;           4  VIC sprite - sprite collision                  IRQ, $D019 bit 2
;;           5  VIC light pen                                  IRQ, $D019 bit 3
;;           6  CIA2 timer A                                   NMI, ICR bit 0
;;           7  CIA2 timer B                                   NMI, ICR bit 1
;;
;; The stub acknowledges the sources it serves (reads the ICR of the CIA, writes
;; the bits of $D019) and then goes on to the old handler (the Kernal's: the
;; keyboard scan and the clock keep working). Enabling the interrupt in the
;; hardware (ICR mask of the CIA, $D01A of the VIC, the timers) is up to the
;; program, with the C64.Hw modules: the stub does not do it.
;;
;; The routine runs in interrupt context (I flag set) and may change A, X, Y.
;; It must not touch the heap or the OCaml values, nor the zero page used by the
;; runtime (the program can use its own memory, see C64.Hw.Mem, or the zero page
;; of the runtime that is not used by the compiler it is linked to: check the
;; chapter on assembly primitives). Data shared with the OCaml program: write
;; primitives that read them with the interrupts masked (SEI/CLI), or use a flag.
;;
;; The interrupt handlers go on being linked also if the program no longer uses
;; the source: caml_end puts back the vectors.

!zone caml_C64_IRQ {

!ifdef caml_PRIM__caml_nonstd_irq_clear { !set caml_IRQ_ANY = 1 }

!ifdef caml_IRQ_ANY {

caml_irq_vlo    !fill 8, 0              ;address - 1 of the routine of each source
caml_irq_vhi    !fill 8, 0              ;(vhi = 0: none)
.ic             !byte 0                 ;CIA1 ICR
.iv             !byte 0                 ;$D019, only the bits that we serve
.in             !byte 0                 ;CIA2 ICR
.vm             !byte 0                 ;mask of the VIC bits that we serve
                !align 1, 0, 0          ;.old and .oldn are read by JMP (ind): on the NMOS 6502/6510
                                        ; a vector at $xxFF takes its high byte from $xx00, not from
                                        ; $(xx+1)00. An even address puts both bytes in the same page
.old            !word 0                 ;previous CINV
.oldn           !word 0                 ;previous NMINV
.hooked         !byte 0                 ;bit 0: CINV, bit 1: NMINV
.tl             !byte 0
.th             !byte 0
.bits           !byte 0, 0, 1, 2, 4, 8  ;VIC bit of the sources 2..5

        ;; call the routine of the source X (RTS jumps there; its RTS comes back)
caml_irq_call   LDA caml_irq_vhi,X
        PHA
        LDA caml_irq_vlo,X
        PHA
        RTS

!macro caml_irq_try .byte, .mask, .src {        ;if the bit is set and there's a routine
        LDA .byte
        AND # .mask
        BEQ +
        LDX # .src
        LDA caml_irq_vhi + .src
        BEQ +
        JSR caml_irq_call
+
}

        ;; The IRQ stub (CINV). The Kernal has pushed A, X, Y.
caml_irq_stub
        LDA C64_CIA1_ICR                ;reading acknowledges
        STA .ic
        LDA C64_VIC_IRQST
        AND .vm
        STA .iv
        BEQ +
        STA C64_VIC_IRQST               ;acknowledge ours
+       +caml_irq_try .ic, 1, 0
        +caml_irq_try .ic, 2, 1
        +caml_irq_try .iv, 1, 2
        +caml_irq_try .iv, 2, 3
        +caml_irq_try .iv, 4, 4
        +caml_irq_try .iv, 8, 5
        JMP (.old)

        ;; The NMI stub (NMINV). Nothing has been pushed but P and the return
        ;; address. If the ICR is empty the NMI comes from the RESTORE key: the
        ;; old handler is given control as it was. Otherwise it is a CIA2
        ;; interrupt: the old handler would take it for a RESTORE, so we return
        ;; ourselves.
caml_irq_nmi
        PHA
        TXA
        PHA
        TYA
        PHA
        LDA C64_CIA2_ICR
        STA .in
        BEQ @restore
        +caml_irq_try .in, 1, 6
        +caml_irq_try .in, 2, 7
        PLA
        TAY
        PLA
        TAX
        PLA
        RTI
@restore
        PLA
        TAY
        PLA
        TAX
        PLA
        JMP (.oldn)

        ;; caml_irq_install: X,Y = address of the routine, ACCU = source as an
        ;; OCaml int. (Called by the routines generated by bcamlc/bcamlopt for
        ;; [%irq "label"].)
caml_irq_install
        STX .tl
        STY .th
        LDA ACCU
        LSR
        CMP # 8
        BCS .ret
        TAX
        PHP
        SEI
        SEC
        LDA .tl
        SBC # 1
        STA caml_irq_vlo,X
        LDA .th
        SBC # 0
        STA caml_irq_vhi,X
        JSR .setup
        PLP
        JMP .ret

        ;; caml_nonstd_irq_clear: source -> unit. No more routine for the source.
caml_nonstd_irq_clear
        LDA ACCU
        LSR
        CMP # 8
        BCS .ret
        TAX
        PHP
        SEI
        LDA # 0
        STA caml_irq_vhi,X
        JSR .setup
        PLP

.ret    LDA # <Val_unit
        STA ACCU
        LDA # >Val_unit
        STA ACCU + 1
        LDY # 0
        RTS

        ;; recompute the VIC mask and chain the vectors the first time (I set)
.setup  LDA # 0
        STA .vm
        LDX # 5
-       LDA caml_irq_vhi,X
        BEQ +
        LDA .vm
        ORA .bits,X
        STA .vm
+       DEX
        CPX # 2
        BCS -
        ;; chain
        LDA .hooked
        AND # 1
        BNE +
        LDA C64_CINV
        STA .old
        LDA C64_CINV + 1
        STA .old + 1
        LDA # <caml_irq_stub
        STA C64_CINV
        LDA # >caml_irq_stub
        STA C64_CINV + 1
        INC .hooked
+       LDA caml_irq_vhi + 6
        ORA caml_irq_vhi + 7
        BEQ +
        LDA .hooked
        AND # 2
        BNE +
        LDA C64_NMINV
        STA .oldn
        LDA C64_NMINV + 1
        STA .oldn + 1
        LDA # <caml_irq_nmi
        STA C64_NMINV
        LDA # >caml_irq_nmi
        STA C64_NMINV + 1
        LDA .hooked
        ORA # 2
        STA .hooked
+       RTS
}

}
