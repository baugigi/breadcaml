;; ----------------------------------------------------------------------------
;; splitscreen.asm - raster interrupt handler for a split screen:
;; hires bitmap on top, text on the bottom (the layout of the adventure games)
;; ----------------------------------------------------------------------------
;; The VIC sees the 16 KB of bank 2 ($8000-$BFFF), the one used by C64.Gfx.bank2:
;;
;;      $8000  bitmap colors (screen matrix of the bitmap)
;;      $8800  screen matrix of the TEXT area (this file switches to it)
;;      $9000  the VIC sees here the character ROM (offset $1000 of the bank)
;;      $A000  bitmap
;;
;; The bitmap shows the first 20 character rows (raster lines 51..210); from the
;; line 211 (row 20, the first badline after them) the VIC shows the text matrix:
;; 5 rows of text. Two interrupts per frame, one handler (it alternates):
;;
;;   state 0  at line IRQ_TOP: wait for the end of the last bitmap line (210)
;;            and switch to text with two writes ($D018, $D011);
;;   state 1  at line IRQ_BOT (in the bottom border): back to the bitmap, for
;;            the next frame.
;;
;; THE SWITCH TO TEXT. The VIC reads the screen matrix (c-accesses) at the badline
;; of the line 211, from the cycle 15; the bitmap shows data up to the cycle 54 of
;; each line. So $D018 and $D011 must change between the cycle 55 of the line 210
;; and the cycle 14 of the line 211: a window of ~22 cycles. The routine polls
;; $D012 until the line 210 (the jitter is the length of the polling loop: 9
;; cycles), then burns a fixed number of cycles, so that the two writes fall at the
;; cycles 57..65 and 63..71 of the line 210 counting from its start, that is up to
;; the cycle 8 of the line 211. The interrupt is asked 6 lines before: the Kernal
;; IRQ stub and this chain need about 2 lines to get here (measured on VICE 3.10),
;; so the routine always starts before the line 210. (PAL: 63 cycles per line, NTSC:
;; 64 or 65: the window is the same.) If it starts late it does not wait: the first
;; line of the text may be wrong, but nothing hangs.
;;
;; The CIA 1 timer interrupt (the Kernal tick) must be off, as the example program
;; does: a Kernal IRQ lasts more than 20 raster lines and may delay this one. The
;; Kernal handler still runs after this routine (keyboard, cursor, TI clock), at
;; each raster interrupt: that is twice per frame, so the clock TI goes twice as
;; fast. Sprites: the pointers of the two matrices are at $83F8 and at $8BF8:
;; set both, and do not use the blocks 32..47 ($8800-$8BFF) for data.
;;
;; The routine is registered with [%irq "split_irq"] (see the Guide, 10.6).

SPLIT_LINE      = 211           ;first raster line of the text (row 20, badline)
IRQ_TOP         = SPLIT_LINE - 6   ;the stub takes ~2 lines to call us (measured)
IRQ_BOT         = 251           ;border: no precision needed

VIC_CR1         = $D011
VIC_RASTER      = $D012
VIC_MEM         = $D018

;; D011: bit 5 BMM, bit 4 DEN, bit 3 RSEL (25 rows), bits 0-2 yscroll = 3
;; (the badlines are the lines where raster and 7 = 3: 203, 211...)
CR1_BITMAP      = %00111011
CR1_TEXT        = %00011011
;; D018: matrix offset * 16 + charset offset / 2 (+8: bitmap at $2000)
MEM_BITMAP      = $08           ;matrix $8000, bitmap $A000
MEM_TEXT        = $28           ;matrix $8800, character ROM at $9000

split_state     !byte 0

split_irq
        LDA split_state
        BNE split_bottom
        ;; --- state 0: wait for the line SPLIT_LINE - 1, then switch to text
-       LDA VIC_RASTER
        CMP # SPLIT_LINE - 1
        BCC -                   ;7 cycles per turn while the line is lower
        LDX # 9                 ;2 + 8 * 5 + 4 = 46 cycles
-       DEX
        BNE -
        LDA # MEM_TEXT
        STA VIC_MEM             ;cycle 57..65 of the line 210
        LDA # CR1_TEXT
        STA VIC_CR1             ;cycle 63..71 (= cycle 0..8 of the line 211)
        LDA # IRQ_BOT
        STA VIC_RASTER
        INC split_state
        RTS
split_bottom ;; --- state 1: bottom border, back to the bitmap
        LDA # CR1_BITMAP
        STA VIC_CR1
        LDA # MEM_BITMAP
        STA VIC_MEM
        LDA # IRQ_TOP
        STA VIC_RASTER
        LDA # 0
        STA split_state
        RTS
