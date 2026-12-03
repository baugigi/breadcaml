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
;;                                   HASHING
;; -----------------------------------------------------------------------------

;; THE MIXER.
;; The hash state is a 16-bit word H (in TMP, TMP+1); every 16-bit item w of
;; the data to be hashed (a tagged integer, two bytes of a string, a header...)
;; is mixed in with:
;;
;;     H := H xor w;  H += H >> 1;  H += H << 9;  H += H >> 7
;;
;; No multiplications: the shifts by 9 and 7 are almost free on the 6502 (a
;; shift by 8, that is a byte move, plus a shift by 1), and the additions
;; make the step non-linear. A purely xor/shift mixer (xorshift) is cheaper
;; but it is linear over GF(2): keys that differ in a few bits (digits at the
;; end of a string, small ints in a list) fill only a sub-space of the table
;; (e.g. 128 buckets out of 256 for 512 lists of 3 small integers, 44 out of
;; 128 for the strings "key0".."key199"). With the additions the buckets used
;; on the same keys are 238 and 105: as many as a random hash would fill.
;; The step costs about 100 cycles per item. The constants were chosen by
;; searching over the xor/add-shift steps of up to 3 operations, for the
;; fill of the buckets on a set of regular keys (ints with strides, pairs,
;; triples, lists, strings with common prefixes or numbers, Int32, Int64),
;; and confirmed on another set of keys not used in the search.
;; The initial value, a non-zero 16-bit constant, is combined with the seed.
;;
;; THE CALLERS:
;;  - caml_hash (the primitive behind Hashtbl.hash & co.), see below;
;;  - caml_i_hash (stdlib_integers.asm): Int32 and Int64 custom hash.

!zone caml_HASH {

.H      = TMP                           ;word, hash state
;TMP + 2 is used by caml_i_hash
.NM     = TMP + 3                       ;byte, "meaningful" nodes still allowed
.NT     = TMP + 4                       ;byte, "total" nodes still allowed
.RD     = TMP + 5                       ;byte, queue: read offset
.WR     = TMP + 6                       ;byte, queue: write offset
.QN     = TMP + 7                       ;byte, queue: number of items
.CNT    = TMP + 8                       ;byte, fields (or words) still to scan
.TAG    = TMP + 9                       ;byte, tag of the current block
.T      = TMP + 10                      ;byte, scratch
.F      = TMP + 11                      ;word, pointer to Field(block, k)
.S      = TMP + 13                      ;word, pointer to the last word of a string
.LEN    = TMP + 15                      ;word, length of a string

.QSIZE  = 16                            ;capacity of the queue of blocks
.dummy  = $1234                         ;dummy address for SMC

!ifdef caml_AUX__caml_hash_mix {
caml_hash_mix__seed = $9E37             ;initial state (xor-ed with the user's seed)
caml_hash_mix                           ;{A = lo(w), X = hi(w)}: mix w into H
        ;; Y is preserved.
        EOR .H
        STA .H
        TXA
        EOR .H + 1
        STA .H + 1                      ;H := H xor w
        LSR                             ;H += H >> 1: its hi byte is hi >> 1,
        TAX                             ; its lo byte is lo >> 1 plus bit 0 of
        LDA .H                          ; hi in bit 7
        ROR
        CLC
        ADC .H
        STA .H
        TXA
        ADC .H + 1
        STA .H + 1
        LDA .H                          ;H += H << 9: adds lo << 1 to the hi byte
        ASL
        CLC
        ADC .H + 1
        STA .H + 1
        LDA .H                          ;H += H >> 7: its lo byte is hi << 1 plus
        ASL                             ; bit 7 of lo, its hi byte is bit 7 of hi
        LDA .H + 1
        ROL
        TAX
        LDA # 0
        ROL
        PHA
        TXA
        CLC
        ADC .H
        STA .H
        PLA
        ADC .H + 1
        STA .H + 1
        RTS
}

        ;; ------------------------------------------------------------------
        ;; caml_hash: the polymorphic hash function, as in OCaml
        ;;     external seeded_hash_param : int -> int -> int -> 'a -> int
        ;; ACCU = meaningful, SP[0] = total, SP[1] = seed, SP[2] = v.
        ;; Result: a non-negative integer of 14 bits, hash of v, such that
        ;; compare x y = 0 implies the same hash. Never allocates.
        ;;
        ;; The values are explored breadth-first, left to right, starting from
        ;; v; the visit stops when "meaningful" nodes (integers, strings,
        ;; floats and the elements of float arrays) or "total" nodes (those and
        ;; the blocks) have been seen, or there is nothing left to explore. This
        ;; is how only a few of the fields of a big structure are hashed.
        ;; Both limits are clamped to 0..255.
        ;;  - An integer field is mixed in at once. A block field goes in a queue
        ;;    of 16 items kept on the Caml stack; when it is full the other
        ;;    blocks found are not explored (so a wide tree is only partially
        ;;    hashed: that is the price of a fixed, small queue).
        ;;  - Ordinary block: its tag and size, then its fields as above.
        ;;  - String: its length, its first 4 words (8 chars), its last 2 words
        ;;    when it is longer, and its last char when the length is odd.
        ;;  - Float: its 6 bytes. A zero (exponent 0) hashes as a single 0, and
        ;;    inf and nan as the flag only, as their mantissas are meaningless.
        ;;  - Float array: its size, then the elements as floats.
        ;;  - Custom block (Int32, Int64): the result of its hash routine.
        ;;  - Closures, infix and lazy blocks, objects, abstract blocks: only
        ;;    their tag and size (the code pointers do not matter, the
        ;;    environments are not explored).
        ;;  - Forward blocks are followed: the value they point to is hashed.
        ;; Hash values are NOT the same as those of OCaml.
        ;; ------------------------------------------------------------------

!ifdef caml_PRIM__caml_hash {
caml_hash
        LDA ACCU                        ;.NM := clamp(meaningful)
        LDX ACCU + 1
        JSR @clamp
        STA .NM
        LDY # 1                         ;.NT := clamp(total)
        LDA (SP),Y
        TAX
        DEY
        LDA (SP),Y
        JSR @clamp
        STA .NT
  !if caml_BE = 0 {
        LDY # 2                         ;H := SEED xor seed
        LDA (SP),Y
        EOR # <caml_hash_mix__seed
        STA .H
        INY
        LDA (SP),Y
        EOR # >caml_hash_mix__seed
        STA .H + 1
  } else {
        LDY # 3                         ;H := SEED xor seed
        LDA (SP),Y
        TAX
        DEY
        LDA (SP),Y
        JSR @conv
        EOR # <caml_hash_mix__seed
        STA .H
        TXA
        EOR # >caml_hash_mix__seed
        STA .H + 1
        INY
  }
        LDA # 0                         ;scramble it, else H xor w would make
        TAX                             ; seed and value interchangeable
        JSR caml_hash_mix
        INY
        LDA (SP),Y                      ;ACCU := v
        STA ACCU
        INY
        LDA (SP),Y
        STA ACCU + 1
        +caml_grow_stack .QSIZE         ;the queue is at SP[0]..SP[QSIZE-1]
        LDA # 0
        STA .RD
        STA .WR
        STA .QN
        LDA ACCU
        LSR
        BCS @int                        ;v is an integer: mix it and finish
        LDY # 0                         ;v is a block: it is the 1st item
        LDA ACCU                        ; of the queue
        STA (SP),Y
        INY
        LDA ACCU + 1
        STA (SP),Y
        LDA # 2
        STA .WR
        INC .QN                         ;(never zero)
        BNE @loop                       ;BNE=JMP
  !if caml_BE = 0 {
@int    LDA ACCU
        LDX ACCU + 1
        JSR caml_hash_mix
  } else {
@int    LDA ACCU
        LDX ACCU + 1
        JSR @conv
        JSR caml_hash_mix
  }
@done   CLC                             ;pop the queue
        LDA SP
        ADC # 2 * .QSIZE
        STA SP
        BCC +
        INC SP + 1
  !if caml_BE = 0 {
+       LDA .H                          ;ACCU := Val_int(H and $3FFF)
        ASL
        ORA # 1
        STA ACCU
        LDA .H + 1
        AND # $3F
        ROL
        STA ACCU + 1
  } else {
+       LDA .H + 1                      ;ACCU := Val_int(H and $3FFF)
        AND # $3F
        ASL
        ORA # 1
        STA ACCU
        LDA .H
        STA ACCU + 1
  }
        LDY # 0
        RTS

  !if caml_BE = 0 {
@clamp  CPX # $80                       ;{A:X = tagged integer} => A := its value
        BCS @zero                       ; clamped to 0..255
        CPX # 2
        BCS @max
        STA .T
        TXA
        LSR                             ;C := bit 0 of hi byte
        LDA .T
        ROR
        RTS
  } else {
@clamp  CMP # $80                       ;{A:X = the 2 bytes of an integer}
        BCS @zero                       ; => A := its value, clamped to 0..255
        CMP # 2
        BCS @max
        TXA                             ;(1st byte = 1: n is in 0..255)
        RTS
        ;; {A:X = the bytes of an integer} => A := lo, X := hi of the classic
        ;; representation 2n+1 (so that the hash values do not depend on the
        ;; layout of the integers). Y is preserved.
@conv   CMP # $80
        ROR                             ;A := n >> 8
        STA .T
        TXA
        ASL                             ;C := bit 7 of the 2nd byte
        ORA # 1                         ;A := lo byte of 2n+1
        PHA
        LDA .T
        ROL
        TAX                             ;X := hi byte of 2n+1
        PLA
        RTS
  }
@zero   LDA # 0
        RTS
@max    LDA # 255
        RTS

@words  TAX                             ;{A = count, .F = address}: mix A words
        BEQ @wret                       ; read at .F, .F+2,... (A <= 127)
        STX .T
        LDY # 0
-       INY
        LDA (.F),Y
        TAX
        DEY
        LDA (.F),Y
        JSR caml_hash_mix
        INY
        INY
        DEC .T
        BNE -
@wret   RTS

@float  LDY # Float_flag                ;mix the float at .F
        LDA (.F),Y
        BEQ +
        LDX # $5A                       ;inf, nan: only the flag
        JMP caml_hash_mix
+       LDY # 0
        LDA (.F),Y
        BNE +
        TAX                             ;zero: mix 0
        JMP caml_hash_mix
+       LDA # 3                         ;other floats: the 3 words
        BNE @words                      ;BNE=JMP

@mixhdr LDA .TAG                        ;mix the header: tag in the lo byte,
        LDX .CNT                        ; size in the hi byte
        JMP caml_hash_mix

        ;; --- main loop: take the next block from the queue ---
@loop   LDA .QN
        BEQ @done
        LDA .NT
        BEQ @done
        LDA .NM
        BEQ @done
        DEC .NT                         ;it is a node
        DEC .QN
        LDY .RD
        SEC                             ;.F := block - 2 = address of the header
        LDA (SP),Y
        SBC # 2
        STA .F
        INY
        LDA (SP),Y
        SBC # 0
        STA .F + 1
        INY
        TYA
        AND # 2 * .QSIZE - 1
        STA .RD
@node   LDY # 0                         ;read the header, .F := &Field(block,0)
        LDA (.F),Y
        STA .TAG
        INY
        LDA (.F),Y
        STA .CNT
        CLC
        LDA .F
        ADC # 2
        STA .F
        BCC +
        INC .F + 1
+       LDA .TAG
        CMP # Lazy_tag
        BCC @plain                      ;ordinary block
        CMP # Forward_tag
        BEQ @fwd
        BCC @hdr                        ;lazy, closure, object, infix
        CMP # String_tag
        BEQ @gstr
        CMP # Double_tag
        BEQ @gdbl
        CMP # Double_array_tag
        BEQ @gdar
        CMP # Custom_tag
        BEQ @gcus
@hdr    JSR @mixhdr                     ;abstract & co.: only tag and size
        JMP @loop
@gstr   JMP @str                        ;(the handlers are out of branch range)
@gdbl   JMP @dbl
@gdar   JMP @dar
@gcus   JMP @cus

@plain  JSR @mixhdr                     ;ordinary block: header, then fields
        LDA .CNT
        BEQ @next                       ;(atom)
@fld    LDA .NM
        BEQ @stop
        LDA .NT
        BEQ @stop
        LDY # 1
        LDA (.F),Y
        TAX                             ;X := hi byte
        DEY
        LDA (.F),Y
        STA .T                          ;.T := lo byte
        LSR
        BCC @blk
  !if caml_BE = 0 {
        LDA .T                          ;integer: mix it
        JSR caml_hash_mix
  } else {
        LDA .T                          ;integer: mix it
        JSR @conv
        JSR caml_hash_mix
  }
        DEC .NM
        DEC .NT
        JMP @adv
@blk    LDA .QN                         ;block: queue it, if there is room
        CMP # .QSIZE
        BCS @adv
        LDY .WR
        LDA .T
        STA (SP),Y
        INY
        TXA
        STA (SP),Y
        INY
        TYA
        AND # 2 * .QSIZE - 1
        STA .WR
        INC .QN
@adv    INC .F                          ;next field
        INC .F
        BNE +
        INC .F + 1
+       DEC .CNT
        BNE @fld
@next   JMP @loop
@stop   JMP @done

@fwd    LDY # 1                         ;Forward_tag: continue with its value
        LDA (.F),Y
        TAX
        DEY
        LDA (.F),Y
        STA .T
        LSR
        BCC +
  !if caml_BE = 0 {
        LDA .T                          ;(an integer)
        JSR caml_hash_mix
  } else {
        LDA .T                          ;(an integer)
        JSR @conv
        JSR caml_hash_mix
  }
        DEC .NM
        JMP @loop
+       SEC                             ;(a block: .F := block - 2)
        LDA .T
        SBC # 2
        STA .F
        TXA
        SBC # 0
        STA .F + 1
        JMP @node

@dbl    JSR @float
        DEC .NM
        JMP @loop

@dar    LDA .CNT                        ;size
        LDX # 0
        JSR caml_hash_mix
@elem   LDA .NM
        BEQ @stop
        LDA .NT
        BEQ @stop
        JSR @float
        DEC .NM
        DEC .NT
        CLC
        LDA .F
        ADC # 6
        STA .F
        BCC +
        INC .F + 1
+       LDA .CNT
        SEC
        SBC # 3
        STA .CNT
        BNE @elem
        JMP @loop

@cus    LDY # 0                         ;Field(block,0) = custom operations,
        LDA (.F),Y                      ; whose 2nd word is the hash routine
        STA .S
        INY
        LDA (.F),Y
        STA .S + 1
        LDY # 2
        LDA (.S),Y
        STA @jsr + 1
        INY
        LDA (.S),Y
        STA @jsr + 2
        LDA .F                          ;ACCU := block
        STA ACCU
        LDA .F + 1
        STA ACCU + 1
        LDA .H + 1                      ;the routine clobbers TMP..TMP+2
        PHA
        LDA .H
        PHA
        LDY # 0
@jsr    JSR .dummy                      ;SMC: ACCU := its hash, a tagged integer
        PLA
        STA .H
        PLA
        STA .H + 1
  !if caml_BE = 0 {
        LDA ACCU
        LDX ACCU + 1
        JSR caml_hash_mix
        DEC .NM
        JMP @loop
  } else {
        LDA ACCU
        LDX ACCU + 1
        JSR @conv
        JSR caml_hash_mix
        DEC .NM
        JMP @loop
  }

@str    LDX .CNT                        ;string of .CNT words, the last one has
        DEX                             ; only the padding: n := .CNT - 1 full
        STX .CNT                        ; words, then 1 or 2 more bytes
        TXA
        ASL
        STA .LEN
        LDA # 0
        ROL
        STA .LEN + 1                    ;.LEN := 2n
        CLC
        LDA .F
        ADC .LEN
        STA .S
        LDA .F + 1
        ADC .LEN + 1
        STA .S + 1                      ;.S := address of the last word
        LDY # 1
        LDA (.S),Y                      ;padding byte: 0 => the last word
        BNE +                           ; contains a char
        INC .LEN                        ;length := 2n + 1
+       LDA .LEN
        LDX .LEN + 1
        JSR caml_hash_mix
        LDA .CNT                        ;1st words: min(n, 4)
        CMP # 5
        BCC +
        LDA # 4
+       JSR @words
        LDA .CNT
        CMP # 5
        BCC @last
        SEC                             ;n > 4: the last 2 full words
        LDA .S
        SBC # 4
        STA .F
        LDA .S + 1
        SBC # 0
        STA .F + 1
        LDA # 2
        JSR @words
@last   LDY # 1
        LDA (.S),Y
        BNE +
        DEY
        LDA (.S),Y                      ;the last char, if the length is odd
        LDX # 0
        JSR caml_hash_mix
+       DEC .NM
        JMP @loop
}

}       ;; !zone caml_HASH
