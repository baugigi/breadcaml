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
;;               SQL LIBRARY - PRIMITIVES FOR THE PAGES AND THE B+-TREE NODES
;; -----------------------------------------------------------------------------

!ifdef caml_PRIM__caml_nonstd_db_node_search {
caml_nonstd_db_node_search
        ;; external node_search : bytes -> string -> int -> int -> int
        ;;   ACCU  = node (256 bytes: byte 1 = number of entries n, the entries
        ;;           start at offset 4, sorted by key)
        ;;   SP[0] = key (string, kl bytes)
        ;;   SP[1] = entry size es   (3 <= es <= 100)
        ;;   SP[2] = key length kl   (1 <= kl <= es)
        ;; The first kl bytes of each entry are its key.
        ;; Result: 2 * i + e, where i = index of the first entry whose key is
        ;; >= the given key (n if none) and e = 1 if that key is equal.
        ;; Small: es and kl < 128, so their tagged value fits in the low byte
        ;; (2 * v + 1); at most 84 entries, so i < 128. ACCU is the pointer to
        ;; the entry being compared (no allocation here: it is not a root).
@KEY    = TMP                           ;address of the key
@ES     = TMP + 2
@KL     = TMP + 3
@N      = TMP + 4
        LDY # 0
        LDA (SP),Y
        STA @KEY
        INY
        LDA (SP),Y
        STA @KEY + 1                    ;KEY := key
        LDA (ACCU),Y                    ;Y = 1
        STA @N                          ;N := number of entries
        LDY # 2
        LDA (SP),Y
        LSR
        STA @ES                         ;ES := int_val(SP[1])
        LDY # 4
        LDA (SP),Y
        LSR
        STA @KL                         ;KL := int_val(SP[2])
        CLC
        LDA ACCU
        ADC # 4
        STA ACCU
        BCC +
        INC ACCU + 1                    ;ACCU := first entry
+       LDX # 0                         ;X := index of the entry
@next   CPX @N
        BEQ @out
        LDY # 0
-       LDA (ACCU),Y
        CMP (@KEY),Y
        BNE @diff
        INY
        CPY @KL
        BNE -
        SEC                             ;equal: e = 1
        BCS @done
@diff   BCS @out                        ;entry key > key: not equal
        CLC                             ;entry key < key: next entry
        LDA ACCU
        ADC @ES
        STA ACCU
        BCC +
        INC ACCU + 1
+       INX
        BNE @next
@out    CLC                             ;not equal: e = 0
@done   TXA
        ROL                             ;A := 2 * i + e
        SEC
        ROL                             ;A := tagged int, C := its bit 8
        STA ACCU
        LDA # 0
        ROL
        STA ACCU + 1
        LDY # 0
        RTS
}

!ifdef caml_PRIM__caml_nonstd_db_get16 {
caml_nonstd_db_get16
        ;; external get16 : bytes -> int -> int
        ;; little-endian 16-bit word at offset o (as 15-bit int: bit 15 lost)
        LDY # 0
        LDA (SP),Y
        STA TMP
        INY
        LDA (SP),Y
        LSR
        STA TMP + 1
        ROR TMP                         ;TMP := o
        CLC
        LDA TMP
        ADC ACCU
        STA TMP
        LDA TMP + 1
        ADC ACCU + 1
        STA TMP + 1                     ;TMP := address
        LDY # 0
        LDA (TMP),Y                     ;low byte
        ASL                             ;C := its bit 7
        ORA # 1                         ;tag
        STA ACCU
        INY
        LDA (TMP),Y                     ;high byte
        ROL                             ;2 * high + C
        STA ACCU + 1
        LDY # 0
        RTS
}

!ifdef caml_PRIM__caml_nonstd_db_set16 {
caml_nonstd_db_set16
        ;; external set16 : bytes -> int -> int -> unit
        ;;   ACCU = b, SP[0] = o, SP[1] = v: low byte of v at b+o, then bits
        ;;   8..14 of v at b+o+1
        LDY # 0
        LDA (SP),Y
        STA TMP
        INY
        LDA (SP),Y
        LSR
        STA TMP + 1
        ROR TMP                         ;TMP := o
        CLC
        LDA TMP
        ADC ACCU
        STA TMP
        LDA TMP + 1
        ADC ACCU + 1
        STA TMP + 1                     ;TMP := address
        LDY # 3
        LDA (SP),Y                      ;tagged v, high byte
        LSR
        TAX                             ;X := bits 8..14 of v; C := bit 7
        DEY
        LDA (SP),Y                      ;tagged v, low byte
        ROR                             ;A := low byte of v
        LDY # 0
        STA (TMP),Y
        INY
        TXA
        STA (TMP),Y
        LDA # <Val_unit
        STA ACCU
        LDY # 0
        STY ACCU + 1
        RTS
}

