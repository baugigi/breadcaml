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
;;                      C64.Ui - CHARACTER USER INTERFACE
;; -----------------------------------------------------------------------------
;; Rectangle primitives on the 40x25 text screen (screen RAM at C64_HIBASE and
;; color RAM), the only part of C64.Ui that is worth writing in assembly:
;; windows, menus, dialogs and input fields are made of them in OCaml.
;;
;;   ui_fill    v x y w h   fill the rectangle with the screen code v & 255 and
;;                          the color v >> 8 (0..15; 16 = leave the color RAM)
;;   ui_xor     m x y w h   screen RAM := screen RAM xor m (m = 128: reverse
;;                          video, the highlight of a menu item or of a field)
;;   ui_save    b x y w h   the rectangle -> bytes b, row by row: w screen
;;                          codes, then w colors (2 * w * h bytes)
;;   ui_restore b x y w h   bytes b -> the rectangle
;;
;; The arguments are NOT checked here: C64_ui.ml guarantees 0 <= x, 0 <= y,
;; 1 <= w, 1 <= h, x + w <= 40, y + h <= 25 and, for save/restore, a bytes of
;; at least 2 * w * h bytes. The text itself is written with C64.Screen.
;; The ROM provides the graphics characters of the frames (screen codes
;; $40 $5D $70 $6E $6D $7D, the same in both character sets) and GETIN.
;;
;; Zero page: TMP = pointer to the screen RAM row, TMP+2 = pointer to the color
;; RAM row, TMP+4 = pointer into the bytes, TMP+6 = w, TMP+7 = h (rows left),
;; TMP+8.. = temporaries. No allocation, no GC: ACCU is the bytes' address.

!zone caml_C64_UI {

;; A := low 8 bits of Int_val(SP[.n])   {Y = 0}
!macro caml_ui_arg .n {
        LDY # .n * 2 + 1
        LDA (SP),Y
        LSR
        DEY
        LDA (SP),Y
        ROR
        LDY # 0
}

!macro caml_ui_ret_unit {               ;{Y = 0}
        LDX # <Val_unit
        STX ACCU
        STY ACCU + 1
}

;; both row pointers one row down (+40)
!macro caml_ui_next_row {
        LDA TMP
        CLC
        ADC # 40
        STA TMP
        LDA TMP + 1
        ADC # 0
        STA TMP + 1
        LDA TMP + 2
        CLC
        ADC # 40
        STA TMP + 2
        LDA TMP + 3
        ADC # 0
        STA TMP + 3
}

;; the bytes pointer advances by w
!macro caml_ui_buf_adv {
        LDA TMP + 4
        CLC
        ADC TMP + 6
        STA TMP + 4
        LDA TMP + 5
        ADC # 0
        STA TMP + 5
}

;; save (.save = 1) or restore (.save = 0) the rectangle; ACCU = bytes
!macro caml_ui_copy .save {
        LDA ACCU
        STA TMP + 4
        LDA ACCU + 1
        STA TMP + 5
.row    LDY TMP + 6
.scr    DEY
        !if .save = 1 {
        LDA (TMP),Y
        STA (TMP + 4),Y
        } else {
        LDA (TMP + 4),Y
        STA (TMP),Y
        }
        TYA
        BNE .scr
        +caml_ui_buf_adv
        LDY TMP + 6
.col    DEY
        !if .save = 1 {
        LDA (TMP + 2),Y
        AND # $0F                       ;the high nybble of the color RAM is junk
        STA (TMP + 4),Y
        } else {
        LDA (TMP + 4),Y
        STA (TMP + 2),Y
        }
        TYA
        BNE .col
        +caml_ui_buf_adv
        +caml_ui_next_row
        DEC TMP + 7
        BNE .row
        LDY # 0
        +caml_ui_ret_unit
        RTS
}

!ifdef caml_AUX__caml_ui_setup {
caml_ui_setup
        ;; SP[0] = x, SP[1] = y, SP[2] = w, SP[3] = h
        ;; out: TMP = screen RAM address of (x, y), TMP+2 = color RAM address,
        ;;      TMP+6 = w, TMP+7 = h     {Y = 0}
        +caml_ui_arg 2
        STA TMP + 6
        +caml_ui_arg 3
        STA TMP + 7
        +caml_ui_arg 1                  ;A := y
        STA TMP
        STY TMP + 1                     ;{Y = 0}
        ASL TMP
        ROL TMP + 1
        ASL TMP
        ROL TMP + 1
        ASL TMP
        ROL TMP + 1                     ;TMP := y * 8
        LDA TMP
        STA TMP + 2
        LDA TMP + 1
        STA TMP + 3
        ASL TMP
        ROL TMP + 1
        ASL TMP
        ROL TMP + 1                     ;TMP := y * 32
        LDA TMP
        CLC
        ADC TMP + 2
        STA TMP
        LDA TMP + 1
        ADC TMP + 3
        STA TMP + 1                     ;TMP := y * 40
        +caml_ui_arg 0                  ;A := x
        CLC
        ADC TMP
        STA TMP
        LDA TMP + 1
        ADC # 0
        STA TMP + 1                     ;TMP := y * 40 + x
        LDA TMP
        STA TMP + 2
        LDA TMP + 1
        CLC
        ADC # >C64_COLRAM
        STA TMP + 3                     ;color RAM address
        LDA TMP + 1
        CLC
        ADC C64_HIBASE
        STA TMP + 1                     ;screen RAM address
        RTS
}

!ifdef caml_PRIM__caml_nonstd_ui_fill {
caml_nonstd_ui_fill
        JSR caml_ui_setup
        LDA ACCU + 1
        LSR
        STA TMP + 9                     ;color (16 = none)
        LDA ACCU
        ROR
        STA TMP + 8                     ;screen code
@row    LDY TMP + 6
@col    DEY
        LDA TMP + 8
        STA (TMP),Y
        LDA TMP + 9
        CMP # 16
        BCS @nocol
        STA (TMP + 2),Y
@nocol  TYA
        BNE @col
        +caml_ui_next_row
        DEC TMP + 7
        BNE @row
        LDY # 0
        +caml_ui_ret_unit
        RTS
}

!ifdef caml_PRIM__caml_nonstd_ui_xor {
caml_nonstd_ui_xor
        JSR caml_ui_setup
        LDA ACCU + 1
        LSR
        LDA ACCU
        ROR
        STA TMP + 8                     ;mask
@row    LDY TMP + 6
@col    DEY
        LDA (TMP),Y
        EOR TMP + 8
        STA (TMP),Y
        TYA
        BNE @col
        +caml_ui_next_row
        DEC TMP + 7
        BNE @row
        LDY # 0
        +caml_ui_ret_unit
        RTS
}

!ifdef caml_PRIM__caml_nonstd_ui_save {
caml_nonstd_ui_save
        JSR caml_ui_setup
        +caml_ui_copy 1
}

!ifdef caml_PRIM__caml_nonstd_ui_restore {
caml_nonstd_ui_restore
        JSR caml_ui_setup
        +caml_ui_copy 0
}

}       ;; !zone caml_C64_UI
