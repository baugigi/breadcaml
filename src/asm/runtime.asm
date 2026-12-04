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
;;                              RUNTIME SUPPORT
;; -----------------------------------------------------------------------------
;; Indentation matters!
;;      XXX...         Code for native code executables (caml_INTERP = <undef>)
;;          XXX...     Code for both native code ex. and bytecode interpretation
;;              XXX... Code for bytecode interpretation (caml_INTERP = 1)
;; -----------------------------------------------------------------------------
;; The native-code and common-code sections of the following routines are
;; annotated with (sort of!) Hoare Triples to highlight which conditions must be
;; met at entry by the CPU register and status flags, and which will stand at
;; exit (beware of Y<>0 in postconditions, see the comment at caml_init in
;; loader.asm).
;; -----------------------------------------------------------------------------

!zone caml_RUNTIME {
caml_runtime

.dummy = $1234                          ;dummy arg. for self-modifying code
                                        ;(SMC in comments)

!macro caml_NEXT {                      ;process next instruction
  !ifdef caml_INTERP {
                JMP caml_interp_fetch
  } else {
        RTS
}}

!macro caml_JMP_CODEPTR .code {         ;jump to .code pointer
  !ifdef caml_INTERP {
                JMP caml_interp_fetch
  } else {
        JMP (.code)
}}

!macro caml_grow_stack .w {             ;Increase stack by .w<128 words
            LDA SP
  !if .w = 1 {
            BNE +
            DEC SP + 1
            LDA SP + 1
            CMP # >caml_stack_start
            BCS +
            JMP caml_stack_overflow
+           DEC SP
            DEC SP
  } else {
            SEC
            SBC # 2 * .w
            STA SP
            BCS +
            DEC SP + 1
            LDA SP + 1
            CMP # >caml_stack_start
            BCS +
            JMP caml_stack_overflow
+ }}

!ifdef caml_gen_APPLY   { !set caml_gen_ENTERCLOS = 1 }
!ifdef caml_gen_APPTRM1 { !set caml_gen_ENTERCLOS = 1 }
!ifdef caml_gen_RETURN  { !set caml_gen_ENTERCLOS = 1 }

                                        ;Same, in a shared subroutine if -O cmn-growstk
!macro caml_grow_stack_sh .w {          ;(the callers don't need A, C, Z)
  !ifdef caml_O_CMNGROWSTK {
            LDA # 2 * .w
            JSR caml_GROWSTK
            !set caml_GROWSTK_used = 1
  } else {
            +caml_grow_stack .w
  }
}

!macro caml_stk2blk_routine {
;; STK2BLK (-O cmn-stk2blk): copy X > 0 words from the stack SP[0].. to the
;; block fields from (BLK), then pop them. Y = 0 at entry and at exit.
!ifdef caml_STK2BLK_used {
caml_STK2BLK
-           LDA (SP),Y
            STA (BLK),Y
            INY
            LDA (SP),Y
            STA (BLK),Y
            INY
            BNE +
            INC SP + 1
            INC BLK + 1
+           DEX
            BNE -
            TYA
            BEQ +
            CLC
            ADC SP
            STA SP
            BCC ++
            INC SP + 1
++          LDY # 0
+           RTS
}
}

caml_stack_overflow
            +caml_raise Stack_overflow

caml_ACCH
!ifdef caml_gen_ACCH {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                STA TMP
                JSR caml_interp_getarg
                LDY TMP
  }                                     ; {A = >2n, Y = <2n}
            LDX SP + 1                  ;Save SP+1
            CLC                         ;Prepare ADC
            ADC SP + 1                  ;Add >2n to SP+1
            STA SP + 1                  ;Save result
            LDA (SP),Y                  ;Read SP[n], lo byte
            STA ACCU                    ;and save it in ACCU
            INY                         ;Increment index
            LDA (SP),Y                  ;Read SP[n], hi byte
            STA ACCU + 1                ;and save it in ACCU+1
            LDY # 0                     ;Reset Y
            STX SP + 1                  ;Restore SP+1
            +caml_NEXT                  ;{Y = 0}
}

caml_ACCL
!ifdef caml_gen_ACCL {                  ;{Y = <2n}
            LDA (SP),Y                  ;Read SP[n], lo byte
            STA ACCU                    ;and save it in ACCU
            INY                         ;Increment index
            LDA (SP),Y                  ;Read SP[n], hi byte
            STA ACCU + 1                ;and save it in ACCU+1
            LDY # 0                     ;Reset Y
            +caml_NEXT                  ;{Y = 0}
}

caml_PUSH
!ifdef caml_gen_PUSH {                  ;{Y = 0}
  !ifdef caml_O_CMNGROWSTK {
            LDA # 2
            JSR caml_GROWSTK
            !set caml_GROWSTK_used = 1
            LDA ACCU                    ;SP[0] := ACCU
            STA (SP),Y
            INY
            LDA ACCU + 1
            STA (SP),Y
            DEY
            RTS                         ;{X = x, Y = 0}
  } else {
            LDA SP                      ;Read the stack pointer, lo
            BNE +                       ;If zero then
            DEC SP + 1                  ;decrement the stack ptr, hi
            LDA SP + 1
            CMP # >caml_stack_start
            BCS +
            JMP caml_stack_overflow
+           DEC SP                      ;Decrement the stack pointer, lo
            LDA ACCU + 1                ;Copy ACCU + 1
            STA (SP),Y                  ;to SP[0], hi byte
            DEC SP                      ;Decrement the stack pointer, lo
            LDA ACCU                    ;Copy ACCU
            STA (SP),Y                  ;to SP[0], lo byte
            ;; No +caml_NEXT here! Always called by JSR
            RTS                         ;{X = x, Y = 0}
  }
}

;; PUSHACC n and PUSHENVACC n for n < 128, in one subroutine each (native code
;; only). The value to load into ACCU is read first, since the push needs Y = 0.
;; PUSHACC n reads SP[n] of the stack that results from the push.
!ifndef caml_INTERP {
caml_PHACCL
!ifdef caml_gen_PHACCL {                ;{Y = <2n, n > 0}
  !ifdef caml_O_CMNGROWSTK {
            LDA # 2                     ;Make room for the old ACCU
            JSR caml_GROWSTK
            !set caml_GROWSTK_used = 1
  } else {
            LDA SP                      ;Read the stack pointer, lo
            BNE +                       ;If zero then
            DEC SP + 1                  ;decrement the stack ptr, hi
            LDA SP + 1
            CMP # >caml_stack_start
            BCS +
            JMP caml_stack_overflow
+           DEC SP                      ;Make room for the old ACCU
            DEC SP
  }
            LDA (SP),Y                  ;Read SP[n], lo byte
            TAX
            INY
            LDA (SP),Y                  ;Read SP[n], hi byte
            STA TMP
            LDY # 1
            LDA ACCU + 1                ;Copy ACCU + 1
            STA (SP),Y                  ;to SP[0], hi byte
            DEY
            LDA ACCU                    ;Copy ACCU
            STA (SP),Y                  ;to SP[0], lo byte
            STX ACCU                    ;Load the new ACCU
            LDA TMP
            STA ACCU + 1
            RTS                         ;{Y = 0}
}

caml_PHENV
!ifdef caml_gen_PHENV {                 ;{Y = <2n}
            LDA (ENV),Y                 ;Read ENV[n], lo byte
            TAX
            INY
            LDA (ENV),Y                 ;Read ENV[n], hi byte
            STA TMP
            LDY # 0
  !ifdef caml_O_CMNGROWSTK {
            LDA # 2                     ;Push the old ACCU
            JSR caml_GROWSTK
            !set caml_GROWSTK_used = 1
            LDA ACCU
            STA (SP),Y
            INY
            LDA ACCU + 1
            STA (SP),Y
            DEY
  } else {
            LDA SP                      ;Read the stack pointer, lo
            BNE +                       ;If zero then
            DEC SP + 1                  ;decrement the stack ptr, hi
            LDA SP + 1
            CMP # >caml_stack_start
            BCS +
            JMP caml_stack_overflow
+           DEC SP                      ;Push the old ACCU
            LDA ACCU + 1
            STA (SP),Y
            DEC SP
            LDA ACCU
            STA (SP),Y
  }
            STX ACCU                    ;Load the new ACCU
            LDA TMP
            STA ACCU + 1
            RTS                         ;{Y = 0}
}
} ;ifndef caml_INTERP

caml_PHACC
!ifdef caml_gen_PHACC {
                JSR caml_PUSH
                JMP caml_ACCH
}

caml_POP1
!ifdef caml_gen_POP1 {                  ;{Y = y}
  !ifndef caml_INTERP {
        INC SP                          ;Increment stack pointer, lo
        INC SP                          ;twice (n.b. word aligned)
        BNE +                           ;If page has been crossed
        INC SP + 1                      ;then increment pointer, hi
+       +caml_NEXT                      ;{Y = y}
}}

caml_POPN
!ifdef caml_gen_POPN {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                TAX
                JSR caml_interp_getarg
                TAY
                TXA
  }                                     ;{A = <2n, Y = >2n}
            CLC                         ;Prepare ADC
            ADC SP                      ;Increment the stack pointer, lo
            STA SP                      ;by <2n
            TYA                         ;Set A to >2n
            ADC SP + 1                  ;Increment the stackpointer, hi
            STA SP + 1                  ;by >2n
            LDY # 0                     ;Reset Y
            +caml_NEXT                  ;{Y = 0}
}

caml_ASSIGNH
!ifdef caml_gen_ASSIGNH {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                STA TMP
                JSR caml_interp_getarg
                LDY TMP
  }                                     ;{A = >2n, Y = <2n, SP+1 = s}
            LDX SP + 1                  ;Save SP+1, caller will restore it
            CLC                         ;Prepare ADC
            ADC SP + 1                  ;Add >2n to SP+1
            STA SP + 1                  ;and save it
            ;; fallthrough caml_ASSIGNL
}                                       ;{X = s, Y = <2n, SP+1 = s + >2n}

caml_ASSIGNL
!ifdef caml_gen_ASSIGNL {               ;{X = s, Y = <2n}
            LDA ACCU                    ;Copy ACCU
            STA (SP),Y                  ;to SP[n], lo byte
            INY                         ;Increment index
            LDA ACCU + 1                ;Copy ACCU+1
            STA (SP),Y                  ;to SP[n], hi byte
            LDA # <Val_unit             ;Set ACCU
            STA ACCU                    ;to Val_unit, lo byte
            LDY # 0                     ;Set ACCU+1
            STY ACCU + 1                ;to Val_unit, hi byte
  !ifdef caml_INTERP {
                STX SP + 1
  }
            +caml_NEXT                  ;{X = s, Y = 0}
}

caml_ENVACC
!ifdef caml_gen_ENVACC {                ;{Y = <2n}
            LDA (ENV),Y
            STA ACCU
            INY
            LDA (ENV),Y
            STA ACCU + 1
            LDY # 0
            +caml_NEXT                  ;{Y = 0}
}

;; PUSHRETADDR and caml_APPLY n, APPLY1, APPLY2, APPLY3:
;;
;; A closure application to n arguments is usually compiled by ocamlc by
;; emitting a PUSHRETADDR (which pushes the return address onto the stack),
;; followed by instructions that compute and push the arguments, and finally an
;; APPLY n instruction that jump to the closure code; but when n < 4, ocamlc
;; skips the PUSHRETADDR: its work is left up to APPLY1 (or APPLY2, or APPLY3).

caml_PHRET
!ifdef caml_gen_PHRET {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                STA TMP
                JSR caml_interp_getarg
                TAX
  } else {                              ;{A = <adr, X = >adr, Y = 0}
        STA TMP
  }
            +caml_grow_stack_sh 3
            LDA TMP
            STA (SP),Y                  ;STACK[0] := return address
            INY
            TXA
            STA (SP),Y
  !ifdef caml_O_CMNFRAME {
            LDX # 2                     ;STACK[1] := ENV, STACK[2] := XARGS
            LDY # 4                     ;  (ENV and XARGS are adjacent)
-           LDA ENV,X
            STA (SP),Y
            DEY
            DEX
            BPL -
  } else {
            INY
            LDA ENV                     ;STACK[1] := ENV
            STA (SP),Y
            INY
            LDA ENV + 1
            STA (SP),Y
            INY
            LDA XARGS                   ;STACK[2] := XARGS
            STA (SP),Y
  }
            LDY # 0
            +caml_NEXT                  ;{Y = 0}
}

caml_APPLY13
!ifdef caml_gen_APPLY13 {
  !ifdef caml_INTERP {
                SBC # $41 -1            ;-1 as C=0; A:=2n-1=2*opc-$41
                TAY
  }                                     ;{Y = 2n-1}
            @SP = TMP
            @N2M1 = TMP + 2
            STY @N2M1
            LDA SP                      ;Save current SP value
            STA @SP
            LDA SP + 1
            STA @SP + 1
            +caml_grow_stack_sh 3
-           LDA (@SP),Y                 ;Slide n arguments by 3 slots (it's safe
            STA (SP),Y                  ;to copy backwards because n <= 3)
            DEY
            BPL -
            LDY @N2M1
            INY
  !ifdef caml_INTERP {
                LDA PC
  } else {
        PLA                             ;get return address from hw stack
        CLC
        ADC # 1
  }
            STA (SP),Y                  ;STACK[n] := return address
            INY
  !ifdef caml_INTERP {
                LDA PC + 1
  } else {
        PLA
        ADC # 0
  }
            STA (SP),Y
            INY
            LDA ENV                     ;STACK[n+1] := ENV
            STA (SP),Y
            INY
            LDA ENV + 1
            STA (SP),Y
            INY
            LDA XARGS                   ;STACK[n+2] := XARGS
            STA (SP),Y
            LDY @N2M1                   ;{Y = 2n-1}
            ;; fallthrough caml_APPLY
}

caml_APPLY
!ifdef caml_gen_APPLY {                 ;{Y = 2n-1}
            STY XARGS                   ;XARGS := Val_Int(n-1)
            LDY # 0
            ;; fallthrough caml_ENTERCLOS
}

;; ENTERCLOS: give control to the closure in ACCU, that is ENV := ACCU and jump
;; to its code pointer, Code(ACCU). Shared by APPLY (it falls into it), APPTRM1
;; and RETURN.
caml_ENTERCLOS
!ifdef caml_gen_ENTERCLOS {             ;{Y = 0}
  !ifdef caml_INTERP {
                @PC = PC
  } else {
        @PC = TMP
  }
            LDA ACCU                    ;ENV := ACCU (&closure)
            STA ENV
            LDA ACCU + 1
            STA ENV + 1
            LDA (ACCU),Y                ;@PC := Code(ACCU)
            STA @PC
            INY
            LDA (ACCU),Y
            STA @PC + 1
            DEY
            +caml_JMP_CODEPTR @PC       ;{Y = 0}
}

;;
;; BEGIN 'bcamlopt -O direct-call' SECTION
;;
        
;; DIRECT CALLS. The callee is statically known and its arity equals n:
;; - APPLYD/APPTERMD: the callee is the enclosing function itself (ENV is
;;   already right);
;; - APPLYG/APPTERMG: the callee is the closure in ACCU (ENV := ACCU), whose
;;   code address is known at compile time.
;; The code pointer is not read and GRAB is skipped (so XARGS := Val_Int(0) for
;; APPLY, XARGS unchanged for APPTERM). The macro is JSR routine : JMP .t, so
;; the frame's return address is that of the JSR + 4 (over the JMP).

!macro caml_applyd_body .setenv {       ;{Y = 2n-1, n <= 3}
        @SP = TMP
        @N2M1 = TMP + 2
        STY @N2M1
        LDA SP                          ;Save current SP value
        STA @SP
        LDA SP + 1
        STA @SP + 1
        +caml_grow_stack 3
-       LDA (@SP),Y                     ;Slide n arguments by 3 slots
        STA (SP),Y
        DEY
        BPL -
        LDY @N2M1
        INY
        TSX                             ;peek return address on hw stack
        LDA $0101,X
        CLC
        ADC # 4                         ;over JMP .t (3 bytes) + 1 (JSR)
        STA (SP),Y                      ;STACK[n] := return address
        INY
        LDA $0102,X
        ADC # 0
        STA (SP),Y
        INY
        LDA ENV                         ;STACK[n+1] := ENV
        STA (SP),Y
        INY
        LDA ENV + 1
        STA (SP),Y
        INY
        LDA XARGS                       ;STACK[n+2] := XARGS
        STA (SP),Y
  !if .setenv {
        LDA ACCU                        ;ENV := ACCU (closure)
        STA ENV
        LDA ACCU + 1
        STA ENV + 1
  }
        LDA # 1
        STA XARGS                       ;XARGS := Val_Int(0) (GRAB skipped)
        LDY # 0
        RTS                             ;to JMP .t   {Y = 0}
}

!macro caml_apptrmd_body .setenv {      ;{X = 2(s-n), Y = 2n-1}
        LDA SP
        STA TMP
        LDA SP + 1
        STA TMP + 1                     ;save stack pointer
        TXA
        CLC
        ADC SP                          ;Pop s elements, push n
        STA SP
        BCC +
        INC SP + 1
+:-     LDA (TMP),Y                     ;move n elements from old top
        STA (SP),Y                      ;to new one
        DEY
        BNE -
        LDA (TMP),Y
        STA (SP),Y
  !if .setenv {
        LDA ACCU                        ;ENV := ACCU (closure)
        STA ENV
        LDA ACCU + 1
        STA ENV + 1
  }
        RTS                             ;to JMP .t   {Y = 0}
}

caml_APPLYD     !ifdef caml_gen_APPLYD  { +caml_applyd_body 0 }
caml_APPLYG     !ifdef caml_gen_APPLYG  { +caml_applyd_body 1 }
caml_APPTRMD    !ifdef caml_gen_APPTRMD { +caml_apptrmd_body 0 }
caml_APPTRMG    !ifdef caml_gen_APPTRMG { +caml_apptrmd_body 1 }

;;
;; END 'bcamlopt -O direct-call' SECTION
;;

caml_APPTRMN
!ifdef caml_gen_APPTRMN {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                TAX
                JSR caml_interp_getarg
  }                                     ;{A=2(n-1), X=2(s-n)}
            TAY
            INY                         ;Y=2n-1
            CLC
            ADC XARGS                   ;XARGS :=
            STA XARGS                   ;  Val_Int(Int_Val(XARGS)+n-1)
            ;; fallthrough caml_APPTRM1
}

caml_APPTRM1
!ifdef caml_gen_APPTRM1 {
            LDA SP                      ;{X=2(s-n), Y=2n-1}
            STA TMP
            LDA SP + 1
            STA TMP + 1                 ;save stack pointer
            TXA                         ;A := 2 * (.s - .n)
            CLC
            ADC SP                      ;Pop s elements, push n
            STA SP
            BCC +
            INC SP + 1
+:-         LDA (TMP),Y                 ;move n elements from old top
            STA (SP),Y                  ;to new one
            DEY
            BNE -
            LDA (TMP),Y
            STA (SP),Y
            JMP caml_ENTERCLOS          ;{Y = 0}
}

;; RESTART and GRAB:
;;
;; GRAB checks that the caller passed enough arguments onto the stack. If not,
;; it creates a closure, stores all the available arguments in it, points the
;; closure code to the instruction just before GRAB (which is assumed to be a
;; RESTART), then returns to the caller, as if executing a RETURN instruction.
;; When the new closure is called, RESTART will push the arguments onto the
;; stack again and fallthrough GRAB.

caml_RESTART
!ifdef caml_gen_RESTART {               ;{}
            @ENV0 = TMP
            LDA ENV                     ;@ENV0 := ENV
            STA @ENV0
            LDA ENV + 1
            STA @ENV0 + 1
            LDY # 2
            LDA (@ENV0),Y               ;ENV := ENV[1]
            STA ENV
            INY
            LDA (@ENV0),Y
            STA ENV + 1
            LDY # -1
            DEC @ENV0 + 1
            LDA (@ENV0),Y               ;Get size(@ENV0)
            SEC
            SBC # 2                     ;A := size(@ENV0)-2
            BCC +
            BNE @pharg                  ;push args
+           INY                         ;Exit if size(@ENV0)-2 <= 0
            +caml_NEXT                  ;{Y = 0}
@pharg      INC @ENV0 + 1
            ASL
            TAY                         ;Y := 2 * (size(@ENV0)-2)
            ;CLC                        ;(C clear as size(@ENV0)-2<128)
            ADC XARGS                   ;Incr. XARGS by size(@ENV0)-2
            STA XARGS
  !ifdef caml_O_CMNGROWSTK {
            TYA
            JSR caml_GROWSTK            ;SP := SP - 2 * (size(@ENV0)-2)
            !set caml_GROWSTK_used = 1
  } else {
            LDA SP
            STY SP
            SEC
            SBC SP
            STA SP                      ;SP := SP - 2 * (size(@ENV0)-2)
            BCS +
            DEC SP + 1
            LDA SP + 1
            CMP # >caml_stack_start
            BCS +
            JMP caml_stack_overflow
+ }
            CLC
            LDA # 4                     ;@ENV0 := &Field(@ENV0, 2)
            ADC @ENV0
            STA @ENV0
            BCC +
            INC @ENV0 + 1
+           DEY
-           LDA (@ENV0),Y               ;push args onto the stack
            STA (SP),Y
            DEY
            BNE -
            LDA (@ENV0),Y
            STA (SP),Y
            +caml_NEXT                  ;{Y = 0}
}

caml_GRAB
!ifdef caml_gen_GRAB {
            @offset = caml_restart_len + caml_grab_len
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
  }                                     ;{A = v = 2n+1, Y = 0}
            EOR # $FF
            SEC
            ADC XARGS                   ;A := XARGS - v = ~A + 1 + XARGS
            BCC @mkclos                 ;C=0 <=> XARGS < v (use C, not N: N is
                                        ; wrong if |XARGS-v| >= 128); else
            ORA # 1                     ; set XARGS's lsb
            STA XARGS                   ; XARGS := XARGS - v and exit
            +caml_NEXT                  ;{Y = 0}
@mkclos     LDA XARGS                   ;Compute size = Int_Val(XARGS)
            LSR                         ; + 3wo (CODE, ENV, and Arg1)
            ADC # 3 -1                  ; (-1 as carry set by LSR)
            TAX
            LDA # Closure_tag           ;BLK := new closure
            JSR caml_alloc
  !ifdef caml_INTERP {
                LDA PC                  ;Compute previous RESTART addr
                SEC                     ; as PC - (RESTART len + GRAB len).
                SBC # @offset
  } else {
        PLA                             ;Compute previous RESTART addr
        SEC                             ; from the ret addr on hw stack
        SBC # @offset - 1               ; (-1 because of how JSR works).
  }
            STA (BLK),Y                 ;Field(BLK,0) := CODE
  !ifdef caml_INTERP {
                LDA PC + 1
                SBC # 0                 ;propagate the borrow (C from SBC above)
  } else {
        PLA
        SBC # 0
  }
            INY
            STA (BLK),Y
            INY
            LDA ENV                     ;Field(BLK,1) := ENV
            STA (BLK),Y
            INY
            LDA ENV + 1
            STA (BLK),Y
            JSR caml_load_newblk        ;ACCU := BLK
            CLC                         ;BLK := &Field(BLK,2)
            ADC # 4
            STA BLK
            BCC +
            INC BLK + 1
+ !ifdef caml_O_CMNSTK2BLK {
            LDA XARGS                   ;X := Int_Val(XARGS) + 1
            LSR
            TAX
            INX
            LDY # 0                     ;Field(ACCU, i+2) := SP[i],
            JSR caml_STK2BLK            ;  0 <= i <= XARGS, and pop them
            !set caml_STK2BLK_used = 1  ;{Y = 0}
  } else {
            LDY XARGS                   ;Y := 2 * Int_Val(XARGS) + 1
-           LDA (SP),Y                  ;Field(ACCU, i+2) := SP[i],
            STA (BLK),Y                 ;  0 <= i <= XARGS
            DEY
            BNE -
            LDA (SP),Y
            STA (BLK),Y
            LDA SP                      ;pop XARGS + 1 elements
            SEC                         ;  (SEC = +1)
            ADC XARGS
            STA SP
            BCC +
            INC SP + 1                  ;{Y = 0}
+ }
            ;; fallthrough caml_GORETURN
}

caml_GORETURN
!ifdef caml_gen_GORETURN {
  !ifdef caml_INTERP {
                @PC = PC
  } else {                              ;{}
        @PC = TMP
  }
            LDY # 4                     ;get return frame:
  !ifdef caml_O_CMNFRAME {
            LDX # 2                     ;XARGS := STACK[2], ENV := STACK[1]
-           LDA (SP),Y
            STA ENV,X
            DEY
            DEX
            BPL -                       ;{Y = 1}
  } else {
            LDA (SP),Y
            STA XARGS                   ;XARGS := STACK[2]
            DEY
            LDA (SP),Y                  ;ENV := STACK[1]
            STA ENV + 1
            DEY
            LDA (SP),Y
            STA ENV
            DEY
  }
            LDA (SP),Y                  ;@PC := STACK[0] = ret.addr.
            STA @PC + 1
            DEY
            LDA (SP),Y
            STA @PC
            LDA # 6                     ;pop 3 elements
            CLC
            ADC SP
            STA SP
            BCC +
            INC SP + 1
+           +caml_JMP_CODEPTR @PC
}

;; RETURN:
;;
;; A function might be called with more arguments on the stack than expected. If
;; there is any extra argument, RETURN does not give control back to the caller:
;; instead, it assumes that there is a closure in the accumulator and gives it
;; immediate control.

caml_RETURN
!ifdef caml_gen_RETURN {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                TAX                     ;set Z flag according to A
               ;CLC
                BEQ +
  } else {                              ;{A = 2n}
        CLC
        BEQ +
  }
            ADC SP                      ;pop n elements
            STA SP
            BCC +
            INC SP + 1
            CLC
+           LDA XARGS                   ;If XARGS - Val_one < Val_zero
            SBC # 2 -1                  ; (-1 as C is clear)
            BCC caml_GORETURN           ;then get return frame
            STA XARGS                   ;else XARGS := XARGS - Val_one
            JMP caml_ENTERCLOS          ;and enter the closure in ACCU
}

caml_CLOSURE
!ifdef caml_gen_CLOSURE {
            @CODE   = TMP
            @NM1    = TMP + 2
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                TAX
                JSR caml_interp_getarg
                STA @CODE
                JSR caml_interp_getarg
                STA @CODE + 1
  } else {                              ;{X = n, A = <ptr, Y = >ptr}
        STA @CODE                       ;save code pointer
        STY @CODE + 1
  }
            INX                         ;allocate a closure block with n + 1
            LDA # Closure_tag           ;fields
            JSR caml_alloc
            LDA @CODE                   ;Field(BLK,0) := code pointer
            STA (BLK),Y                 ;Y=0 by caml_alloc
            INY
            LDA @CODE + 1
            STA (BLK),Y
            DEX                         ;X := n
            BEQ +                       ;if n > 0 then
            INY
            LDA ACCU                    ; Field(BLK,1) := ACCU
            STA (BLK),Y
            INY
            LDA ACCU + 1
            STA (BLK),Y
+           JSR caml_load_newblk        ;ACCU := block address, A:=BLK
            CPX # 2
            BCC ++                      ;If n <= 1 then exit
            ADC # 4 - 1                 ;(-1 as carry is set)
            STA BLK                     ;BLK := &Field(BLK,2)
            BCC +
            INC BLK + 1
+           DEX
  !ifdef caml_O_CMNSTK2BLK {
            LDY # 0                     ;for i := 0 to n - 2
            JSR caml_STK2BLK            ; Field(BLK,2+i) := SP[i],
            !set caml_STK2BLK_used = 1  ;then pop n - 1 elements
  } else {
            STX @NM1
            LDY # 0                     ;for i := 0 to n - 2
-           LDA (SP),Y                  ; Field(BLK,2+i) := SP[i]
            STA (BLK),Y
            INY
            LDA (SP),Y
            STA (BLK),Y
            INY
            DEX
            BNE -
            LDA @NM1                    ;Pop n - 1 elements
            ASL
            ;CLC                        ;C clear as 2*@NM1 < 256
            ADC SP
            STA SP
            BCC ++
            INC SP + 1
  }
++          LDY # 0
            +caml_NEXT                  ;{Y = 0}
}

caml_CLOSREC
!ifdef caml_gen_CLOSREC {
            @NVAR   = TMP               ;{A=.f, X:Y = .data, TMP=.v}
            @NFUN   = TMP + 1
            @ADR    = TMP + 2
  !ifdef caml_INTERP {                  ;$2c .v .f .data
                @DATA = PC
                JSR caml_interp_getarg
                STA @NVAR
                JSR caml_interp_getarg  ;Now @DATA=PC points to .data
                STA @NFUN
  } else {
        @DATA = TMP + 4
        STY @DATA
        STX @DATA + 1                   ;Now @DATA points to .data
        STA @NFUN
  }
            ASL                         ;Compute the size of the closure block
            CLC                         ; as 2f + v - 1 words
            ADC @NVAR
            TAX                         ; (here X=A=0 if f=128 & v=0)
            DEX                         ; (last step, X=255 if f=128 & v=0)
            LDA # Closure_tag           ;Load appropriate tag
            JSR caml_alloc              ; and allocate the closure
            LDA @NVAR                   ;If @NVAR>0 then push ACCU on the stack
            BEQ +                       ; (it'll be popped out and inserted into
            JSR caml_PUSH               ; the closure)
+           LDA BLK
            STA ACCU                    ;ACCU := closure address
            STA @ADR                    ;@ADR := closure address
            LDA BLK + 1
            STA ACCU + 1
            STA @ADR + 1
            LDX @NFUN                   ;Set loop counter
            BNE @code                   ;JMP @code (loop entry)
@ifx        LDA # Infix_tag             ; Put an infix tag in lo byte of
            STA (BLK),Y                 ;  Field(BLK,2i-1), i=@NFUN-X+1
            INY
            TYA                         ; Compute the offset: Y is odd,
            LSR                         ;  LSR:ADC is (Y+1)/2="distance"
            ADC # 0                     ;  in word from main closure;
            STA (BLK),Y                 ;  write it into hi byte.
            INY                         ; An Y overflow may occur here:
            BNE +                       ;  if so,
            INC BLK + 1                 ;  increment hi bytes of
            INC @DATA + 1               ;  both pointers.
+           LDA @DATA                   ; Decrement DATA by 2 as only 2 bytes
            SEC                         ;  from the .t tab will be copied
            SBC # 2                     ;  every 4 increments of Y index.
            STA @DATA
            BCS @code
            DEC @DATA + 1
@code       LDA (@DATA),Y               ;Loop entry: populate fun fields
            STA (BLK),Y                 ; Load code ptr, lo by; store it in
            INY                         ; Field(BLK,2i-2),i=@NFUN-X+1
            LDA (@DATA),Y
            STA (BLK),Y                 ; As above, hi byte
            INY
            DEX                         ; Decrement loop counter (i++)
            BNE @ifx                    ;Loop until X = 0 (i > @NFUN)
  !ifdef caml_INTERP {
                TYA
                CLC
                ADC PC
                STA PC                  ;PC:=@DATA+Y=PC+Y=.data+2*f
                BCC +
                INC PC + 1
+ }
            TYA                         ;Set BLK to point to next field
            CLC
            ADC BLK
            STA BLK
            BCC +
            INC BLK + 1
+           LDX @NVAR
            BEQ @grwstk                 ;If @NVAR = 0 then exit
            LDY # 0
  !ifdef caml_O_CMNSTK2BLK {
            JSR caml_STK2BLK            ;Copy vars from stack to Fld(2f-1),
            !set caml_STK2BLK_used = 1  ; ..., Fld(2f+v-2), and pop them
  } else {
@vars       LDA (SP),Y                  ;Loop: copy vars from stack to
            STA (BLK),Y                 ; Fld(2f-1), ..., Fld(2f+v-2)
            INY
            LDA (SP),Y
            STA (BLK),Y
            INY
            BNE +
            INC SP + 1
            INC BLK + 1
+           DEX
            BNE @vars
            TYA                         ;Pop @NVAR elts
            CLC
            ADC SP
            STA SP
            BCC @grwstk
            INC SP + 1
  }
@grwstk     LDA @NFUN
            ASL
            TAY
            BCS +                       ;branch if @NFUN=128
            EOR # $FF
            SEC
            ADC SP
            STA SP                      ;SP := SP-2*@NFUN
            BCS ++
+           DEC SP + 1
            LDA SP + 1
            CMP # >caml_stack_start
            BCS ++
            JMP caml_stack_overflow
++          DEY                         ;Init counter: Y=2*@NFUN-1
@pshadr     LDA @ADR + 1                ;Loop: push onto the stack each function
            STA (SP),Y                  ; address; the 1st one is in @ADR,
            DEY                         ; the others are 4 bytes far each other,
            BEQ +
            LDA @ADR
            STA (SP),Y
            DEY
            CLC
            ADC # 4                     ; so add 4 to @ADR at each step
            STA @ADR
            BCC @pshadr
            INC @ADR + 1
            BCS @pshadr                 ;JMP @pshadr
+           LDA @ADR                    ;Last byte
            STA (SP),Y
            +caml_NEXT                  ;{Y = 0}
}

caml_OFSCL0
!ifdef caml_gen_OFSCL0 {
            LDA ENV                     ;{Y = 0}
            STA ACCU
            LDA ENV + 1
            STA ACCU + 1                ;ACCU := ENV
            +caml_NEXT                  ;{Y = 0}
}

caml_OFSCLN
!ifdef caml_gen_OFSCLN {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
  }                                     ;{A = <2n, Y = >2n}
            CLC                         ;ACCU := ENV + 2 * .n (signed)
            ADC ENV
            STA ACCU
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
  } else {
        TYA
        LDY # 0
  }
            ADC ENV + 1
            STA ACCU + 1
            +caml_NEXT                  ;{Y = 0}
}

caml_SETGLB
!ifdef caml_gen_SETGLB {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                STA TMP
                JSR caml_interp_getarg
                STA TMP + 1
  } else {                              ;{A = <&global, X = >&global, Y = 0}
        STA TMP
        STX TMP + 1
  }
            LDA ACCU
            STA (TMP),Y
            INY
            LDA ACCU + 1
            STA (TMP),Y
            LDA # <Val_unit
            STA ACCU
            DEY
            STY ACCU + 1
            +caml_NEXT                  ;{Y = 0}
}

caml_MKBLK
!ifdef caml_gen_MKBLK {                 ;{A = tag, X = size, Y = 0}
            JSR caml_alloc
            LDA ACCU
            STA (BLK),Y
            INY
            LDA ACCU + 1
            STA (BLK),Y                 ;Field(newblock,0) := ACCU
            DEY                         ;Y := 0
            JSR caml_load_newblk        ;ACCU := newblock
            DEX
            BEQ ++
            INC BLK                     ;BLK -> Field(newblock,1)
            INC BLK
            BNE +
            INC BLK + 1
+ !ifdef caml_O_CMNSTK2BLK {
            JSR caml_STK2BLK            ;copy .sz-1 elts from stack to the
            !set caml_STK2BLK_used = 1  ;newblock's fields, and pop them
  } else {
-           LDA (SP),Y                  ;copy .sz-1 elts from stack
            STA (BLK),Y
            INY
            LDA (SP),Y
            STA (BLK),Y
            INY
            BNE +
            INC SP + 1
            INC BLK + 1
+           DEX                         ;to newblock's fields
            BNE -
            TYA                         ;and pop them
            BEQ ++
            CLC
            ADC SP
            STA SP
            BCC +
            INC SP + 1
+           LDY # 0
  }
++          +caml_NEXT                  ;{Y = 0}
}

caml_MKFBLK
!ifdef caml_gen_MKFBLK {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                TAX
  }                                     ;{X = wosize, Y = 0}
            LDA # Double_array_tag      ;set tag and allocate new block
            JSR caml_alloc
            +caml_move_float ACCU, BLK  ;Float(BLK):=Float(ACCU)
            JSR caml_load_newblk        ;ACCU := newblock
            ;; Field(ACCU,1+i...3+i):=Float(SP[i]), 0 <= i < size/Double_wosize
-           TXA
            SEC
            SBC # Double_wosize
            BEQ ++                      ;no elements to pop
            TAX
            LDA BLK                     ;TMP := addr of next float field
            CLC
            ADC # Double_wosize * 2
            STA BLK
            BCC +
            INC BLK + 1
+           LDA (SP),Y
            STA TMP
            INC SP
            LDA (SP),Y
            STA TMP + 1                 ;pop from stack
            INC SP
            BNE +
            INC SP + 1
+           +caml_move_float TMP, BLK   ;Float(BLK):=Float(TMP)
            JMP -
++          +caml_NEXT                  ;{Y = 0}
}

caml_GETFLDN
!ifdef  caml_gen_GETFLDN {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
  }                                     ;{A = n}
            ASL
            BCC +
            INC ACCU + 1
+           TAY                         ;{Y = <2n}
            ;; fallthrough caml_GETFLD0
}

caml_GETFLD0
!ifdef caml_gen_GETFLD0 {               ;{Y = <2n}
            LDA (ACCU),Y
            TAX
            INY
            LDA (ACCU),Y
            STX ACCU
            STA ACCU + 1
            LDY # 0
            +caml_NEXT                  ;{Y = 0}
}

caml_SETFLDN
!ifdef caml_gen_SETFLDN {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
  }                                     ;{A = n, Y = 0}
            ASL
            BCC +
            INC ACCU + 1
            CLC
+           ADC ACCU
            STA ACCU
            BCC caml_SETFLD0
            INC ACCU + 1
            ;; fallthrough caml_SETFLD0
}

caml_SETFLD0
!ifdef caml_gen_SETFLD0 {               ;{Y = 0}
            LDA (SP),Y
            STA (ACCU),Y
            INY
            LDA (SP),Y
            STA (ACCU),Y
            DEY
            INC SP
            INC SP
            BNE +
            INC SP + 1
+           LDA # <Val_unit
            STA ACCU
            STY ACCU + 1
            +caml_NEXT                  ;{Y = 0}
}

caml_GETFFLDN
!ifdef caml_gen_GETFFLDN {
  !ifndef caml_INTERP {                 ;{A = n * Double_wosize, Y = y}
        STA TMP
  }
            LDX # Double_wosize
            LDA # Double_tag
            JSR caml_alloc              ;address of new block in BLK
  !ifndef caml_INTERP {
        LDA TMP
  } else {
                JSR caml_interp_getarg
                TAX                     ;set flags according to A
                BEQ .mov
  }
            ASL
            BCC +
            INC ACCU + 1
            CLC
+           ADC ACCU
            STA ACCU
            BCC .mov
            INC ACCU + 1
.mov        +caml_move_float ACCU, BLK  ;Float(BLK):=Float(ACCU)
            JSR caml_load_newblk        ;ACCU := BLK
            +caml_NEXT                  ;{Y = 0}
  !ifndef caml_INTERP {
caml_GETFFLDN__zero                     ;entrypoint for native code when n=0
        LDX # Double_wosize
        LDA # Double_tag
        JSR caml_alloc                  ;address of new block in BLK
        JMP .mov
  }
}

caml_SETFFLDN
!ifdef caml_gen_SETFFLDN {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                TAX                     ;set flags according to A
                BEQ caml_SETFFLD0
                ASL
                BCC +
                INC ACCU + 1
+ }                                     ;{A=<2n, ACCU+1= >&Fld(ACCU,n), Y=0}
            CLC
            ADC ACCU
            STA ACCU                    ;ACCU := &Field(ACCU, n)
            BCC caml_SETFFLD0
            INC ACCU + 1                ;{ACCU+1:ACCU = &Fld(ACCU,n), Y=0}
            ;; fallthrough caml_SETFFLD0
}

caml_SETFFLD0
!ifdef caml_gen_SETFFLD0 {              ;{ACCU+1:ACCU = &Fld(ACCU,n), Y=0}
            LDA (SP),Y
            STA TMP
            INC SP
            LDA (SP),Y
            STA TMP + 1                 ;TMP := SP[0]
            INC SP
            BNE +
            INC SP + 1
+           +caml_move_float TMP, ACCU  ;Float(ACCU):=Float(TMP)
            LDA # <Val_unit             ;ACCU := ()
            STA ACCU
            STY ACCU + 1
            +caml_NEXT                  ;{ACCU+1:ACCU=Fld(ACCU,n), Y=0}
}

caml_VECLEN
!ifdef caml_gen_VECLEN {                ;{}
            LDY # -2
            DEC ACCU + 1
            LDA (ACCU),Y                ;load Tag(ACCU)
            TAX
            INY
            LDA (ACCU),Y                ;load size(ACCU)
            INY                         ;reset Y
            CPX # Double_array_tag      ;float array?
            BEQ @floats
  !if caml_BE = 0 {
            SEC                         ;  no: ACCU := Val_Int(size)
            ROL
            STA ACCU
            STY ACCU + 1
            ROL ACCU + 1
  } else {
            STA ACCU + 1                ;  no: ACCU := Val_Int(size) = [1][size]
            LDA # 1
            STA ACCU
  }
            +caml_NEXT                  ;{Y = 0}
@floats     STA ACCU                    ;  yes: compute A := A/3
            LSR                         ;    (start of A/3)
            ADC # 21
            LSR
            ADC ACCU
            ROR
            LSR
            ADC ACCU
            ROR
            LSR
            ADC ACCU
            ROR
  !if caml_BE = 0 {
           ;LSR                         ;    (end of A/3)
           ;ASL                         ;    ACCU := Val_Int(size/3)
            ORA # 1                     ;    = 2 * A/3 + 1
            STA ACCU
            STY ACCU + 1
  } else {
            LSR                         ;    (end of A/3)
            STA ACCU + 1                ;    ACCU := [1][size/3]
            LDA # 1
            STA ACCU
  }
            +caml_NEXT                  ;{Y = 0}
}

caml_GETVEC
!ifdef caml_gen_GETVEC {                ;{Y = 0}
  !if caml_BE = 0 {
            LDA (SP),Y                  ;Val_Int(index), lo
            STA TMP
            INC SP
            LDA (SP),Y                  ;Val_Int(index), hi
            BEQ +                       ;index >= 128: array page + 1
            INC ACCU + 1
+           INC SP
            BNE +
            INC SP + 1
+           LDY TMP
  } else {                              ;Val_Int(index) = [1][index]
            INY
            LDA (SP),Y
            SEC
            ROL                         ;A = 2 * index + 1, C = index >= 128
            TAY
            BCC +                       ;index >= 128: array page + 1
            INC ACCU + 1
+           INC SP
            INC SP
            BNE +
            INC SP + 1
+
  }
            LDA (ACCU),Y                ;array[index], hi
            TAX
            DEY
            LDA (ACCU),Y                ;array[index], lo
            STA ACCU
            STX ACCU + 1
            LDY # 0
            +caml_NEXT                  ;{Y = 0}
}

caml_SETVEC
!ifdef caml_gen_SETVEC {                ;{Y = 0}
  !if caml_BE = 0 {
            LDA (SP),Y                  ;Val_Int(index), lo
            STA TMP
            INC SP
            LDA (SP),Y                  ;Val_Int(index), hi
            BEQ +                       ;index >= 128: array page + 1
            INC ACCU + 1
+           INC SP
            BNE +
            INC SP + 1
+
  } else {
            INY
            LDA (SP),Y
            SEC
            ROL                         ;A = 2 * index + 1, C = index >= 128
            STA TMP
            BCC +                       ;index >= 128: array page + 1
            INC ACCU + 1
+           INC SP
            INC SP
            BNE +
            INC SP + 1
+           DEY
  }
            LDA (SP),Y                  ;value, lo
            TAX
            INC SP
            LDA (SP),Y                  ;value, hi
            INC SP
            BNE +
            INC SP + 1
+           LDY TMP
            STA (ACCU),Y                ;set array[index], hi
            DEY
            TXA
            STA (ACCU),Y                ;set array[index], lo
            LDY # 0                     ;reset Y
            LDA # <Val_unit             ;ACCU := ()
            STA ACCU
            STY ACCU + 1
            +caml_NEXT                  ;{Y = 0}
}

caml_GETCHR
!ifdef caml_gen_GETCHR {                ;{Y = 0}
  !if caml_BE = 0 {
            INY
            LDA (SP),Y
            LSR
            TAX
            DEY
            LDA (SP),Y
            ROR
            TAY                         ;Y := <Int_Val(SP[0])
            TXA
            CLC
            ADC ACCU + 1
            STA ACCU + 1                ;ACCU + 1 += >Int_Val(SP[0])
            LDA (ACCU),Y                ;A := Char
            SEC
            ROL
            STA ACCU
            LDY # 0
            TYA
            ROL
            STA ACCU + 1                ;ACCU := Val_char(Char)
  } else {                              ;Val_Int(index) = [h|1][l]
            LDA (SP),Y
            LSR
            CLC
            ADC ACCU + 1                ;ACCU + 1 += >Int_Val(SP[0])
            STA ACCU + 1
            INY
            LDA (SP),Y
            TAY                         ;Y := <Int_Val(SP[0])
            LDA (ACCU),Y                ;A := Char
            STA ACCU + 1
            LDA # 1
            STA ACCU                    ;ACCU := Val_char(Char) = [1][Char]
            LDY # 0
  }
            INC SP                      ;pop
            INC SP
            BNE +
            INC SP + 1
+           +caml_NEXT                  ;{Y = 0}
}

caml_SETCHR
!ifdef caml_gen_SETCHR {                ;{Y = 0}
  !if caml_BE = 0 {
            LDY # 3
            LDA (SP),Y
            LSR
            DEY
            LDA (SP),Y
            ROR
            STA TMP                     ;TMP := Char_val(SP[1])
            DEY
            LDA (SP),Y
            LSR
            TAX
            DEY
            LDA (SP),Y
            ROR
            TAY                         ;Y := <Int_Val(SP[0])
            TXA
            CLC
            ADC ACCU + 1
            STA ACCU + 1                ;ACCU + 1 += >Int_Val(SP[0])
  } else {
            LDY # 3
            LDA (SP),Y
            STA TMP                     ;TMP := Char_val(SP[1])
            LDY # 0
            LDA (SP),Y
            LSR
            CLC
            ADC ACCU + 1
            STA ACCU + 1                ;ACCU + 1 += >Int_Val(SP[0])
            INY
            LDA (SP),Y
            TAY                         ;Y := <Int_Val(SP[0])
  }
            LDA TMP
            STA (ACCU),Y                ;*ACCU := TMP
            LDA # <Val_unit
            STA ACCU
            LDY # 0
            STY ACCU + 1                ;ACCU := ()
            LDA # 4                     ;pop(2)
            CLC
            ADC SP
            STA SP
            BCC +
            INC SP + 1
+           +caml_NEXT                  ;{Y = 0}
}

caml_SWITCHP
!ifdef caml_gen_SWITCHP {
  !ifdef caml_INTERP {
                @adr = PC
  } else {
        @adr = @jmp + 1
  }                                     ;{A = <p, X = >p}
            STA TMP                     ;X:A is adr + 2n
            DEC ACCU + 1
            LDY # -2
            LDA (ACCU),Y                ;Tag(ACCU) is i
            INC ACCU + 1
            ASL                         ;compute adr + 2n + 2i
            BCC +
            INX
            CLC
+           ADC TMP
            STA @adr                    ;and save it as JMP() arg
            BCC +
            INX
+           STX @adr + 1
            LDY # 0                     ;reset Y
  !ifdef caml_INTERP {
                JMP caml_BRANCH         ;PC := *PC (table item)
  } else {
@jmp    JMP (.dummy)                    ;SMC: JMP (adr + 2n + 2i)
  }
}                                       ;{Y = 0}

caml_SWITCHI
!ifdef caml_gen_SWITCHI {
  !ifdef caml_INTERP {
                @adr = PC
  } else {
        @adr = @jmp + 1
  }                                     ;{A = <p, X = >p, Y = y}
  !if caml_BE = 0 {
            CLC                         ;X:A = adr-1, compute adr+2i
            ADC ACCU                    ;(ACCU is 2i+1)
            STA @adr                    ;and save it as JMP() arg
            TXA
            ADC ACCU + 1
            STA @adr + 1
  } else {                              ;X:A = adr (bytecode: adr-1), ACCU = [1][i]
            STA @adr
            STX @adr + 1
            LDA ACCU + 1
            ASL                         ;A = 2i mod 256, C = i >= 128
            BCC +
            INC @adr + 1
+
    !ifdef caml_INTERP {
            SEC                         ;bytecode: + 1
    } else {
            CLC
    }
            ADC @adr                    ;compute adr+2i
            STA @adr                    ;and save it as JMP() arg
            BCC +
            INC @adr + 1
+
  }
  !ifdef caml_INTERP {
                JMP caml_BRANCH         ;PC := *PC (table item)
  } else {
@jmp    JMP (.dummy)                    ;SMC: JMP (adr+2i)
  }
}                                       ;{Y = y}

caml_BOOLNOT
!ifdef caml_gen_BOOLNOT {               ;{Y = y}
  !if caml_BE = 0 {
            LDA ACCU
            EOR # %00000010             ;Invert bit #1
            STA ACCU
  } else {                              ;Val_true = [1][1], Val_false = [1][0]
            LDA ACCU + 1
            EOR # 1
            STA ACCU + 1
  }
            +caml_NEXT                  ;{Y = y}
}

caml_PHTRP
!ifdef caml_gen_PHTRP {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                STA TMP
                JSR caml_interp_getarg
                STA TMP + 1
  } else {                              ;{A = <ptr, X = >ptr}
        STA TMP                         ;save address
        STX TMP + 1
  }
            +caml_grow_stack_sh 4
            LDY # 6
  !ifdef caml_O_CMNFRAME {
            LDX # 4                     ;push trap frame on stack:
-           LDA TRAPSP,X                ;SP[1] := TRAPSP, SP[2] := ENV,
            STA (SP),Y                  ;SP[3] := XARGS (they are adjacent)
            DEY
            DEX
            BPL -                       ;{Y = 1}
  } else {
            LDA XARGS                   ;push trap frame on stack:
            STA (SP),Y                  ;SP[3] := XARGS
            DEY
            LDA ENV + 1
            STA (SP),Y
            DEY
            LDA ENV
            STA (SP),Y                  ;SP[2] := ENV
            DEY
            LDA TRAPSP + 1
            STA (SP),Y
            DEY
            LDA TRAPSP
            STA (SP),Y                  ;SP[1] := TRAPSP
            DEY
  }
            LDA TMP + 1
            STA (SP),Y
            DEY
            LDA TMP
            STA (SP),Y                  ;SP[0] := address
            LDA SP + 1
            STA TRAPSP + 1
            LDA SP
            STA TRAPSP                  ;TRAPSP := SP
            +caml_NEXT                  ;{Y = 0}
}

caml_POPTRP
!ifdef caml_gen_POPTRP {                ;{}
            LDY # 2
            LDA (SP),Y
            STA TRAPSP
            INY
            LDA (SP),Y
            STA TRAPSP + 1              ;get TRAPSP from SP[1]
            LDA # 8                     ;POP trap frame
            CLC
            ADC SP
            STA SP
            BCC +
            INC SP + 1
+           LDY # 0                     ;reset Y
            +caml_NEXT                  ;{Y = 0}
}

caml_RAISE
!ifdef caml_INTERP {
                @PC = PC
} else {                                ;{}
        @PC = TMP
}
caml_hw_stack_ptr = * + 1
            LDX # <.dummy
            TXS                         ;Clean exit from all JSRs
            LDA TRAPSP
            BIT caml_is_block           ;is TRAPSP a pointer?
            BEQ +
            JMP caml_uncaught_exn       ;no: failure - exit
+           STA SP                      ;yes: restore stack pointer
            LDA TRAPSP + 1
            STA SP + 1
            LDY # 6                     ;ignore hi byte
  !ifdef caml_O_CMNFRAME {
            LDX # 4                     ;get XARGS, ENV and TRAPSP from stack
-           LDA (SP),Y                  ;  (they are adjacent)
            STA TRAPSP,X
            DEY
            DEX
            BPL -                       ;{Y = 1}
  } else {
            LDA (SP),Y                  ;get XARGS from stack
            STA XARGS
            DEY
            LDA (SP),Y
            STA ENV + 1
            DEY
            LDA (SP),Y
            STA ENV                     ;get ENV from stack
            DEY
            LDA (SP),Y
            STA TRAPSP + 1
            DEY
            LDA (SP),Y
            STA TRAPSP                  ;get TRAPSP from stack
            DEY
  }
            LDA (SP),Y
            STA @PC + 1
            DEY
            LDA (SP),Y
            STA @PC                     ;get address from stack
            CLC
            LDA # 8                     ;pop 4 elements
            ADC SP
            STA SP
            BCC +
            INC SP + 1
+           +caml_JMP_CODEPTR @PC       ;{Y = 0 or HALT}

caml_CCALL
!ifdef caml_gen_CCALL {
  !ifdef caml_INTERP {
                SBC # $BA -1            ;-1 as C=0; A:=2(n-1)=2*opc-$BA
                LSR                     ;A:=n-1
                CMP # 5
                BCC +
                JSR caml_interp_getarg  ;if caml_CCALL n, get n - 1
+               PHA                     ;save #args_on_stack
                JSR caml_interp_getarg  ;get prim.idx
                TAX
  } else {                              ;{A=#args_on_stack, X=prim.idx, Y=0}
        PHA                             ;save #args_on_stack
  }
            LDA caml_externals_lo,X     ;get routine's address, lo by.
            STA @jsr + 1                ;write following JSR operand
            LDA caml_externals_hi,X     ;as above, hi by.
            STA @jsr + 2
@jsr        JSR .dummy                  ;SMC: JSR &routine
            LDY # 0                     ;better safe than sorry
            CLD                         ;better safe than sorry
            PLA                         ;reload #args
            BEQ ++
            ASL
            BCC +
            INC SP + 1
            CLC
+           ADC SP                      ;pop args from stack
            STA SP
            BCC ++
            INC SP + 1
++          +caml_NEXT                  ;{Y = 0}
}

caml_NEGINT
        ;; Val_Int(-n) = Val_Int(0) + 1 - Val_Int(n)
!ifdef caml_gen_NEGINT {                ;{Y = 0}
  !if caml_BE = 0 {
            LDA # Val_zero + 1          ;Load <Val_Int(0)+1 in A
            SEC                         ;Prepare SBC
            SBC ACCU                    ;Subtract ACCU from A
            STA ACCU                    ;Save result in ACCU
            TYA                         ;Load >Val_Int(0)+1=0 in A
            SBC ACCU + 1                ;Subtract ACCU+1 from A
            STA ACCU + 1                ;Save result in ACCU+1
  } else {                              ;-[h|1][l] = [-h-b|1][-l], b=borrow:
            SEC                         ; 1 - (2h+1) - b = -2h - b, whose
            TYA                         ; bit 0 is b (set by the borrow, or
            SBC ACCU + 1                ; set by the ORA below)
            STA ACCU + 1
            LDA # 1
            SBC ACCU
            ORA # 1
            STA ACCU
  }
            +caml_NEXT                  ;{Y = 0}
}

;; Macro for ADDINT, SUBINT, ANDINT, ORINT, XORINT
!macro caml_ALU_op .OP {                ;{Y = 0}
  !if caml_BE = 0 {
            LDA ACCU
    !if    .OP = '+' { AND # $FE : CLC : ADC (SP),Y
    } elif .OP = '-' { SEC : SBC (SP),Y : ORA # 1
    } elif .OP = '&' { AND (SP),Y
    } elif .OP = '|' { ORA (SP),Y
    } elif .OP = 'X' { EOR (SP),Y : ORA # 1
    } else {!serious "caml_ALU_op: Invalid argument"}
            STA ACCU
            INC SP
            LDA ACCU + 1
    !if    .OP = '+' { ADC (SP),Y
    } elif .OP = '-' { SBC (SP),Y
    } elif .OP = '&' { AND (SP),Y
    } elif .OP = '|' { ORA (SP),Y
    } elif .OP = 'X' { EOR (SP),Y
    } else {!serious "caml_ALU_op: Invalid argument"}
            STA ACCU + 1
            INC SP
  } else {
        ;; [h|1][l]: the low byte is the second one. A carry/borrow out of it
        ;; enters bit 0 of the first byte (the tag), where it is added to
        ;; (resp. subtracted from) the tag of the operand: the lsb is then
        ;; fixed by the final ORA # 1.
            INY
            LDA ACCU + 1
    !if    .OP = '+' { CLC : ADC (SP),Y
    } elif .OP = '-' { SEC : SBC (SP),Y
    } elif .OP = '&' { AND (SP),Y
    } elif .OP = '|' { ORA (SP),Y
    } elif .OP = 'X' { EOR (SP),Y
    } else {!serious "caml_ALU_op: Invalid argument"}
            STA ACCU + 1
            DEY
            LDA ACCU
    !if    .OP = '+' { AND # $FE : ADC (SP),Y : ORA # 1
    } elif .OP = '-' { SBC (SP),Y : ORA # 1
    } elif .OP = '&' { AND (SP),Y
    } elif .OP = '|' { ORA (SP),Y
    } elif .OP = 'X' { EOR (SP),Y : ORA # 1
    }
            STA ACCU
            INC SP
            INC SP
  }
            BNE +
            INC SP + 1
+           +caml_NEXT                  ;{Y = 0}
}

caml_ADDINT  !ifdef caml_gen_ADDINT { +caml_ALU_op '+' }

;; SMADD, SMSUB: ADDINT, SUBINT with the result modulo 256 (Smallint). A smallint
;; is the Caml value 2n+1, 0 <= n <= 255, hence only the bit 0 of the hi byte
;; has to be kept: ADDINT, ANDINT, ORINT, XORINT give the right result
!macro caml_SM_op .OP {                 ;{Y = 0}
  !if caml_BE = 0 {
            LDA ACCU
    !if    .OP = '+' { AND # $FE : CLC : ADC (SP),Y
    } else           { SEC : SBC (SP),Y : ORA # 1
    }
            STA ACCU
            INC SP
            LDA ACCU + 1
    !if    .OP = '+' { ADC (SP),Y
    } else           { SBC (SP),Y
    }
            AND # 1
            STA ACCU + 1
            INC SP
  } else {                              ;a smallint is [1][n]: only n changes
            INY
            LDA ACCU + 1
    !if    .OP = '+' { CLC : ADC (SP),Y
    } else           { SEC : SBC (SP),Y
    }
            STA ACCU + 1
            DEY
            INC SP
            INC SP
  }
            BNE +
            INC SP + 1
+           +caml_NEXT                  ;{Y = 0}
}
caml_SMADD   !ifdef caml_gen_SMADD  { +caml_SM_op '+' }
caml_SMSUB   !ifdef caml_gen_SMSUB  { +caml_SM_op '-' }
caml_SMNEG                              ;Val_Int(-n) = 2 - Val_Int(n) mod 512
!ifdef caml_gen_SMNEG {                 ;{Y = 0}
  !if caml_BE = 0 {
            SEC
            LDA # 2
            SBC ACCU
            STA ACCU
            TYA
            SBC ACCU + 1
            AND # 1
            STA ACCU + 1
  } else {
            TYA
            SEC
            SBC ACCU + 1
            STA ACCU + 1
  }
            +caml_NEXT                  ;{Y = 0}
}
caml_SMSUCC                             ;Val_Int(n+1) = Val_Int(n) + 2 mod 512
!ifdef caml_gen_SMSUCC {                ;{Y = 0}
  !if caml_BE = 0 {
            LDA ACCU
            CLC
            ADC # 2
            STA ACCU
            BCC +
            LDA ACCU + 1
            EOR # 1
            STA ACCU + 1
+
  } else {
            INC ACCU + 1
  }
            +caml_NEXT                  ;{Y = 0}
}
caml_SMPRED                             ;Val_Int(n-1) = Val_Int(n) - 2 mod 512
!ifdef caml_gen_SMPRED {                ;{Y = 0}
  !if caml_BE = 0 {
            LDA ACCU
            SEC
            SBC # 2
            STA ACCU
            BCS +
            LDA ACCU + 1
            EOR # 1
            STA ACCU + 1
+
  } else {
            DEC ACCU + 1
  }
            +caml_NEXT                  ;{Y = 0}
}
caml_SMMSB                              ;bool of the bit 7 of n
!ifdef caml_gen_SMMSB {                 ;{Y = 0}
  !if caml_BE = 0 {
            LDA ACCU + 1
            ASL
            ORA # 1
            STA ACCU
            STY ACCU + 1
  } else {                              ;Val_true = [1][1], Val_false = [1][0]
            LDA ACCU + 1
            ROL
            TYA
            ROL
            STA ACCU + 1
  }
            +caml_NEXT                  ;{Y = 0}
}

caml_SUBINT  !ifdef caml_gen_SUBINT { +caml_ALU_op '-' }
caml_ANDINT  !ifdef caml_gen_ANDINT { +caml_ALU_op '&' }
caml_ORINT   !ifdef caml_gen_ORINT  { +caml_ALU_op '|' }
caml_XORINT  !ifdef caml_gen_XORINT { +caml_ALU_op 'X' }

;; Macro for LSLINT, LSRINT, ASRINT
!macro caml_SHF_op .OP {                ;{Y = 0}
  !if caml_BE = 0 {
            LDA (SP),Y                  ;load Val_Int(b)
            INC SP                      ;pop(1)
            INC SP
            BNE +
            INC SP + 1
+           LSR                         ;compute b from Val_Int(b)
            AND # $0F                   ;extract lo nibble
            BEQ +                       ;=0? nothing to be shifted
            TAX                         ;bit counter
            LDA ACCU
    !if    .OP = "<<"  { AND # $FE }    ;clear lsb
-   !if    .OP = "<<"  { ASL : ROL ACCU + 1
    } elif .OP = ">>"  { LSR ACCU + 1 : ROR
    } elif .OP = "~>>" { SEC : ROR ACCU + 1 : ROR
    } else {!serious "caml_SHF_op: Invalid argument"}
            DEX
            BNE -
            ORA # 1
            STA ACCU
+           +caml_NEXT                  ;{Y = 0}
  } else {                              ;shift the 15 bits n = H:L, H = ACCU >> 1
            INY
            LDA (SP),Y                  ;load b, low byte of Val_Int(b)
            DEY
            INC SP                      ;pop(1)
            INC SP
            BNE +
            INC SP + 1
+           AND # $0F                   ;extract lo nibble
            BEQ +                       ;=0? nothing to be shifted
            TAX                         ;bit counter
            LDA ACCU
    !if    .OP = "~>>" { CMP # $80 : ROR       ;A := H sign-extended
    } else { LSR }                      ;A := H (7 bits)
-   !if    .OP = "<<"  { ASL ACCU + 1 : ROL
    } elif .OP = ">>"  { LSR : ROR ACCU + 1
    } elif .OP = "~>>" { CMP # $80 : ROR : ROR ACCU + 1
    } else {!serious "caml_SHF_op: Invalid argument"}
            DEX
            BNE -
            ASL                         ;back to [H|1]
            ORA # 1
            STA ACCU
+           +caml_NEXT                  ;{Y = 0}
  }
}

caml_LSLINT  !ifdef caml_gen_LSLINT { +caml_SHF_op "<<" }
caml_LSRINT  !ifdef caml_gen_LSRINT { +caml_SHF_op ">>" }
caml_ASRINT
!ifdef caml_gen_ASRINT {
  !if caml_BE = 0 {
            BIT ACCU + 1                ;test sign
            BPL caml_LSRINT             ;+: do caml_LSRINT
  }
            +caml_SHF_op "~>>"          ;-: shift preserving sign
}

caml_MULINT
        ;; Val_Int(m * n) = (Val_Int(m) >> 1) * (Val_Int(n) - 1) + 1
!ifdef caml_gen_MULINT {                ;{Y = 0}
  !if caml_BE = 1 {
        ;; m * n mod 2^15 on the plain 15 bit values (lo = 2nd byte, hi = 1st
        ;; byte >> 1): shift and add, the multiplier is shifted out until zero
            @MR     = TMP               ;Multiplier
            @MD     = TMP + 2           ;Multiplicand
            @P      = TMP + 4           ;Product
            LDA ACCU
            LSR
            STA @MR + 1
            LDA ACCU + 1
            STA @MR
            LDA (SP),Y                  ;pop the stack operand into MD
            LSR
            STA @MD + 1
            INY
            LDA (SP),Y
            STA @MD
            LDY # 0
            STY @P
            STY @P + 1
            INC SP
            INC SP
            BNE +
            INC SP + 1
+
        ;; FAST PATH - ASSEMBLED ONLY WITH -O fast-path (not for 'bcamlc')
        ;; make MR the smaller operand (fewer iterations)
!ifdef caml_O_FASTPATH { !ifndef caml_INTERP {
            LDA @MD + 1
            CMP @MR + 1
            BCS @loop
            LDX @MR                     ;swap MR <-> MD
            LDA @MD
            STA @MR
            STX @MD
            LDX @MR + 1
            LDA @MD + 1
            STA @MR + 1
            STX @MD + 1
}}
@loop       LSR @MR + 1
            ROR @MR
            BCC +
            CLC                         ;P += MD
            LDA @P
            ADC @MD
            STA @P
            LDA @P + 1
            ADC @MD + 1
            STA @P + 1
+           LDA @MR
            ORA @MR + 1
            BEQ @done                   ;no more multiplier bits
            ASL @MD
            ROL @MD + 1
            JMP @loop
@done       LDA @P + 1                  ;ACCU := Val_Int(P)
            ASL
            ORA # 1
            STA ACCU
            LDA @P
            STA ACCU + 1
            +caml_NEXT                  ;{Y = 0}
  } else {
            @N      = TMP               ;Multiplicator
            @P      = TMP + 2           ;P+1:P:ACCU+1:ACCU=Product
            STY @P
            STY @P + 1
            LDA (SP),Y                  ;pop the stack operand into N
            STA @N
            INC SP
            LDA (SP),Y
            STA @N + 1
            INC SP
            BNE +
            INC SP + 1
+
        ;; FAST PATH - ASSEMBLED ONLY WITH -O fast-path (not for 'bcamlc')
        ;; make ACCU the smaller operand
!ifdef caml_O_FASTPATH { !ifndef caml_INTERP {
        CMP ACCU + 1                    ;(A = high byte of the stack operand)
        BCS +
        LDX ACCU                        ;swap ACCU <-> N
        LDA @N
        STA ACCU
        STX @N
        LDX ACCU + 1
        LDA @N + 1
        STA ACCU + 1
        STX @N + 1
+
}}
            LDA @N
            AND # $FE                   ;N := Val_Int(n) - 1
            STA @N
            LSR ACCU + 1                ;ACCU := Val_Int(m) >> 1
            ROR ACCU
            ;; Compute only the two least significative bytes of the product
            LSR ACCU + 1                ;prepare ACCU_0 test
            ROR ACCU
            LDX # 8                     ;repeat 8 times {
-           BCC +                       ;       if ACCU_0 was 1
            CLC                         ;       then    P += N
            LDA @N
            ADC @P
            STA @P
            LDA @N + 1
            ADC @P + 1
            STA @P + 1
+           LSR @P + 1                  ;       P:ACCU >>1
            ROR @P
            ROR ACCU + 1
            ROR ACCU
            DEX
            BNE -                       ;}
        ;; FAST PATH - ASSEMBLED ONLY WITH -O fast-path (not for 'bcamlc')
        ;; exit if multiplier < 256
!ifdef caml_O_FASTPATH { !ifndef caml_INTERP {
        BCS @full
        LDA ACCU
        BNE @full
        LDA ACCU + 1                    ;product = P_lo:ACCU+1
        LDX @P
        STX ACCU + 1
        STA ACCU
        INC ACCU                        ;Add 1 (set LSB)
        +caml_NEXT                      ;{Y = 0}
}}
@full       LDX # 8                     ;repeat 8 times {
-           BCC +                       ;       if ACCU_0 was 1
            CLC                         ;       then    Plo += Nlo
            LDA @P
            ADC @N
            STA @P
+           LSR @P                      ;       Plo:ACCU >>1
            ROR ACCU + 1
            ROR ACCU
            DEX
            BNE -                       ;}
            INC ACCU                    ;Add 1 (set LSB)
            +caml_NEXT                  ;{Y = 0}
  }
}

caml_DIVMOD
!ifdef caml_gen_DIVMOD {                ;{Y = 0}
            .REM    = TMP               ;Remainder. SHARED W/caml_MODINT
            @DSR    = TMP + 2           ;Divisor. Dividend in ACCU.
            @SIGNS  = TMP + 4           ;bit 7,6 = quot,rem signs flags
  !if caml_BE = 1 {                     ;plain 15 bit magnitudes in DV, DSR
            caml_DIVMOD_DV = TMP + 5    ;Dividend, then quotient. Shared w/DIVINT
            LDA ACCU + 1                ;DV := 2n = [(b0 & $FE) + bit 7 of
            ASL                         ; the 2nd byte][2nd byte << 1]
            STA caml_DIVMOD_DV
            LDA ACCU
            AND # $FE
            ADC # 0
            STA caml_DIVMOD_DV + 1
            ORA caml_DIVMOD_DV          ;set N,Z as dividend value
            BNE @not0                   ;Dividend = 0?
            INC SP                      ;Yes: pop divisor out
            INC SP
            BNE +
            INC SP + 1
+           CLC                         ;and exit returning C = 0
            RTS
@not0       STY .REM                    ;No: init Remainder
            STY .REM + 1
            LDX # %00......             ;unset quot & rem signs flags
            LDA caml_DIVMOD_DV + 1
            BPL @lddsr
            LDX # %11......             ;-: set quot & rem signs flags
            SEC                         ;   and negate the dividend
            TYA                         ;A := 0 (Y = 0)
            SBC caml_DIVMOD_DV
            STA caml_DIVMOD_DV
            TYA                         ;A := 0 (Y = 0)
            SBC caml_DIVMOD_DV + 1
            STA caml_DIVMOD_DV + 1
@lddsr      LDA (SP),Y                  ;load divisor, 1st byte
            CMP # $80
            ROR
            STA @DSR + 1                ;hi byte, sign extended
            INY
            LDA (SP),Y
            STA @DSR                    ;lo byte
            LDY # 0
            INC SP                      ;pop
            INC SP
            BNE +
            INC SP + 1
+           BIT @DSR + 1                ;check divisor sign
            BMI @negdsr
            LDA @DSR
            ORA @DSR + 1                ;+: divisor = 0?
            BNE @divide                 ;   no: start division
            +caml_raise Division_by_zero;   yes: raise exception
@negdsr     TXA                         ;-: invert quotient sign flag
            EOR # %10......
            TAX
            SEC                         ;   and negate the divisor
            TYA                         ;A := 0 (Y = 0)
            SBC @DSR
            STA @DSR
            TYA                         ;A := 0 (Y = 0)
            SBC @DSR + 1
            STA @DSR + 1
        ;; Division routine: 15 bits, start from dividend's MSB
@divide     STX @SIGNS                  ;save flags in S.
            LDX # 15
        ;; FAST PATH - ASSEMBLED ONLY WITH -O fast-path (not for 'bcamlc')
        ;; divisor <= 255, 8-bit remainder (about 2x faster per iteration)
!ifdef caml_O_FASTPATH { !ifndef caml_INTERP {
        LDA @DSR + 1
        BNE @slow
-       ASL caml_DIVMOD_DV              ;skip all initial 0s of dividend
        ROL caml_DIVMOD_DV + 1
        BCS +
        DEX
        BNE -
        BRK                             ;NOT REACHED as the dividend <> 0
-       ASL caml_DIVMOD_DV              ;quotient bit := 0
        ROL caml_DIVMOD_DV + 1
+       ROL                             ;A = remainder, C = bit 8 of it
        BCS @sub                        ;>= 256 => surely >= divisor
        CMP @DSR
        BCC +
@sub    SBC @DSR                        ;C = 1 here
        INC caml_DIVMOD_DV              ;record a 1 in the quotient
+       DEX
        BNE -
        STA .REM                        ;.REM+1 = 0 already (Y = 0)
        JMP @fin
}}
@slow
-           ASL caml_DIVMOD_DV          ;shortcut: skip all initial 0s
            ROL caml_DIVMOD_DV + 1      ; of dividend
            BCS +                       ;first 1 found: enter div loop
            DEX
            BNE -                       ;check next bit
            BRK                         ;NOT REACHED as the dividend <> 0
-           ASL caml_DIVMOD_DV          ;quotient bit := 0, shift the
            ROL caml_DIVMOD_DV + 1      ;   highest bit into R
+           ROL .REM
            ROL .REM + 1
            SEC
            LDA .REM
            SBC @DSR                    ;  Try subtraction R - N
            TAY
            LDA .REM + 1
            SBC @DSR + 1
            BCC +
            STA .REM + 1                ;  If subtraction succeeds
            STY .REM                    ;   then save result in R
            INC caml_DIVMOD_DV          ;   and record a 1 in the quotient
+           DEX
            BNE -                       ;Continue loop
@fin        LDY # 0                     ;reset Y
            BIT @SIGNS                  ;return N = Q sign, V = R sign,
            SEC                         ;C = 1 (Dividend <> 0),
            RTS                         ;{.REM=|Remainder|, DV=|Quotient|}
  } else {
            LDA ACCU
            LSR
            ORA ACCU + 1                ;set N,Z as dividend value
            BNE @not0                   ;Dividend = 0?
            INC SP                      ;Yes: pop divisor out
            INC SP
            BNE +
            INC SP + 1
+           CLC                         ;and exit returning C = 0
            RTS
@not0       STY .REM                    ;No: init Remainder
            STY .REM + 1
            BMI @negdvd                 ;Check dividend sign:
            LDX # %00......             ;+: unset quot & rem signs flags
            BEQ @lddsr                  ;   and JMP to divisor section
@negdvd     LDX # %11......             ;-: set quot & rem signs flags
            SEC                         ;   and negate the dividend:
            LDA # 2
            SBC ACCU
            STA ACCU
            LDA # 0
            SBC ACCU + 1
            STA ACCU + 1                ;   Val_Int(-n) = 2 - Val_Int(n)
@lddsr      LDA (SP),Y                  ;load divisor, lo byte
            STA @DSR                    ;and save it
            INC SP                      ;pop
            LDA (SP),Y                  ;load hi byte
            PHP                         ;save CPU status for later
            BPL @intval                 ;check divisor sign
            EOR # $FF                   ;-: negate hi byte
@intval     LSR                         ;Compute |Int_Val(divisor)|:
            STA @DSR + 1                ;save shifted hi byte
            ROR @DSR                    ;shift lo byte
            INC SP
            BNE +
            INC SP + 1                  ;pop
+           PLP                         ;get saved CPU status
            BMI @negdsr                 ;and check divisor sign again:
            ORA @DSR                    ;+: divisor = 0?
            BNE @divide                 ;   no: start division
            +caml_raise Division_by_zero;   yes: raise exception
@negdsr     TXA                         ;-: get quot & rem signs flags
            EOR # %10......             ;   invert quotient sign flag
            TAX                         ;   save flags in X
            LDA @DSR                    ;   negate divisor's lo byte
            EOR # $7F                   ;   (bits 6-0 only, as bit7 was
            STA @DSR                    ;   negated and RORed before)
            INC @DSR                    ;   add 1 to get the 2's
            BNE @divide                 ;   complement of divisor
            INC @DSR + 1                ;   (adj. hi byte if necessary)
        ;; Division routine: 15 bits, start from dividend's MSB
@divide     STX @SIGNS                  ;save flags in S.
            LDX # 15
        ;; FAST PATH - ASSEMBLED ONLY WITH -O fast-path (not for 'bcamlc')
        ;; divisor <= 255, 8-bit remainder (about 2x faster per iteration)
!ifdef caml_O_FASTPATH { !ifndef caml_INTERP {
        LDA @DSR + 1
        BNE @slow
-       ASL ACCU                        ;skip all initial 0s of dividend
        ROL ACCU + 1
        BCS +
        DEX
        BNE -
        BRK                             ;NOT REACHED as ACCU <> Val_zero
-       ASL ACCU                        ;ACCU_0 := 0
        ROL ACCU + 1
+       ROL                             ;A = remainder, C = bit 8 of it
        BCS @sub                        ;>= 256 => surely >= divisor
        CMP @DSR
        BCC +
@sub    SBC @DSR                        ;C = 1 here
        INC ACCU                        ;record a 1 in the quotient
+       DEX
        BNE -
        STA .REM                        ;.REM+1 = 0 already (Y = 0)
        JMP @fin
}}
@slow
-           ASL ACCU                    ;shortcut: skip all initial 0s
            ROL ACCU + 1                ; of dividend
            BCS +                       ;first 1 found: enter div loop
            DEX
            BNE -                       ;check next bit
            BRK                         ;NOT REACHED as ACCU <> Val_zero
-           ASL ACCU                    ;ACCU_0 := 0, shift the
            ROL ACCU + 1                ;   highest bit of ACCU into
+           ROL .REM                    ;   R and make room in ACCU
            ROL .REM + 1                ;   for next quotient's bit
            SEC
            LDA .REM
            SBC @DSR                    ;  Try subtraction R - N
            TAY
            LDA .REM + 1
            SBC @DSR + 1
            BCC +
            STA .REM + 1                ;  If subtraction succeeds
            STY .REM                    ;   then save result in R
            INC ACCU                    ;   and record a 1 in ACCU
+           DEX
            BNE -                       ;Continue loop
@fin        LDY # 0                     ;reset Y
            BIT @SIGNS                  ;return N = Q sign, V = R sign,
            SEC                         ;C = 1 (Dividend <> 0),
            RTS                         ;{.REM=|Remainder|, CNV=flags, Y=0,
  }
}                                       ;      ACCU=|Quotient|}

caml_DIVINT
!ifdef caml_gen_DIVINT {                ;{Y = 0}
  !if caml_BE = 1 {
            JSR caml_DIVMOD             ;Compute Q = |A| div |B|
            BCC @end                    ;ACCU=Dividend=Val_zero, exit
            BMI @neg                    ;Need to negate Quotient?
            LDA caml_DIVMOD_DV + 1      ;no: ACCU := Val_Int(Q)
            ASL
            ORA # 1
            STA ACCU
            LDA caml_DIVMOD_DV
            STA ACCU + 1
@end        +caml_NEXT                  ;{Y = 0}
@neg        SEC                         ;yes: ACCU := Val_Int(-Q)
            TYA                         ;A := 0 (Y = 0)
            SBC caml_DIVMOD_DV
            STA ACCU + 1
            TYA                         ;A := 0 (Y = 0)
            SBC caml_DIVMOD_DV + 1
            ASL
            ORA # 1
            STA ACCU
            +caml_NEXT                  ;{Y = 0}
  } else {
            JSR caml_DIVMOD             ;Compute Q = |A| div |B|
            BCC ++                      ;ACCU=Dividend=Val_zero, exit
            BMI +                       ;Need to negate Quotient?
            ;SEC                        ;no: ACCU := Val_Int(Q) = 2Q+1
            ROL ACCU
            ROL ACCU + 1
            +caml_NEXT                  ;{Y = 0}
+           ASL ACCU                    ;yes: ACCU := Val_Int(-Q) = 1-2Q
            ROL ACCU + 1
            SEC
            LDA # 1
            SBC ACCU
            STA ACCU
            TYA                         ;A := 0 (Y = 0)
            SBC ACCU + 1
            STA ACCU + 1
++          +caml_NEXT                  ;{Y = 0}
  }
}

caml_MODINT
!ifdef caml_gen_MODINT {                ;{Y = 0}
  !if caml_BE = 1 {
            JSR caml_DIVMOD             ;Compute R = |A| mod |B|
            BCC @end                    ;ACCU=Dividend=Val_zero, exit
            BVS @neg                    ;Need to negate Remainder?
            LDA .REM + 1                ;no: ACCU := Val_Int(R)
            ASL
            ORA # 1
            STA ACCU
            LDA .REM
            STA ACCU + 1
@end        +caml_NEXT                  ;{Y = 0}
@neg        SEC                         ;yes: ACCU := Val_Int(-R)
            TYA                         ;A := 0 (Y = 0)
            SBC .REM
            STA ACCU + 1
            TYA                         ;A := 0 (Y = 0)
            SBC .REM + 1
            ASL
            ORA # 1
            STA ACCU
            +caml_NEXT                  ;{Y = 0}
  } else {
            ;.REM = TMP                 ;Remainder. SHARED W/caml_DIVMOD
            JSR caml_DIVMOD             ;Compute R = |A| mod |B|
            BCC ++                      ;ACCU=Dividend=Val_zero, exit
            BVS +                       ;Need to negate Remainder?
            LDA .REM                    ;no: ACCU := Val_Int(R) = 2R+1
            ;SEC
            ROL
            STA ACCU
            LDA .REM + 1
            ROL
            STA ACCU + 1
            +caml_NEXT                  ;{Y = 0}
+           ASL .REM                    ;yes: ACCU := Val_Int(-R) = 1-2R
            ROL .REM + 1
            SEC
            LDA # 1
            SBC .REM
            STA ACCU
            TYA                         ;A := 0 (Y = 0)
            SBC .REM + 1
            STA ACCU + 1
++          +caml_NEXT                  ;{Y = 0}
  }
}

caml_EQ
!ifdef caml_gen_EQ {                    ;{Y = 0}
  !if caml_BE = 0 {
            LDA (SP),Y
            INC SP
            CMP ACCU
            BNE caml_CMP_RES_F
            LDA (SP),Y
            CMP ACCU + 1
  } else {                              ;caml_CMP_RES pops the 2 bytes
            LDA (SP),Y
            CMP ACCU
            BNE caml_CMP_RES_F
            INY
            LDA (SP),Y
            DEY
            CMP ACCU + 1
  }
            BNE caml_CMP_RES_F
            BEQ caml_CMP_RES_T
}                                       ;{Y = 0}

caml_NEQ
!ifdef caml_gen_NEQ {                   ;{Y = 0}
  !if caml_BE = 0 {
            LDA (SP),Y
            INC SP
            CMP ACCU
            BNE caml_CMP_RES_T
            LDA (SP),Y
            CMP ACCU + 1
  } else {
            LDA (SP),Y
            CMP ACCU
            BNE caml_CMP_RES_T
            INY
            LDA (SP),Y
            DEY
            CMP ACCU + 1
  }
            BNE caml_CMP_RES_T
            BEQ caml_CMP_RES_F
}                                       ;{Y = 0}

;; Macro for LTINT, GEINT, LEINT, GEINT
!macro caml_CMP .CMP  {                 ;{Y = 0}
  !if caml_BE = 0 {
    !if .CMP = "<" | .CMP = ">=" {
            LDA ACCU
            CMP (SP),Y
            INC SP
            LDA ACCU + 1
            SBC (SP),Y
    } elif .CMP = "<=" | .CMP = ">" {
            LDA (SP),Y
            CMP ACCU
            INC SP
            LDA (SP),Y
            SBC ACCU + 1
    } else {!serious "caml_CMP: invalid arg"}
  } else {                              ;low byte (2nd) first, then the tagged
    !if .CMP = "<" | .CMP = ">=" {      ; 1st byte: (2h+1)-(2k+1)-b = 2(h-k)-b
            INY
            LDA ACCU + 1
            CMP (SP),Y
            DEY
            LDA ACCU
            SBC (SP),Y
    } elif .CMP = "<=" | .CMP = ">" {
            INY
            LDA (SP),Y
            CMP ACCU + 1
            DEY
            LDA (SP),Y
            SBC ACCU
    } else {!serious "caml_CMP: invalid arg"}
  }
            BVC +
            EOR # $80
+ !if .CMP = "<" | .CMP = ">" {
            BMI caml_CMP_RES_T
            BPL caml_CMP_RES_F
  } else {
            BPL caml_CMP_RES_T
            BMI caml_CMP_RES_F
  }
}                                       ;{Y = 0}

caml_LTINT  !ifdef caml_gen_LTINT { +caml_CMP "<" }
caml_GEINT  !ifdef caml_gen_GEINT { +caml_CMP ">=" }
caml_LEINT  !ifdef caml_gen_LEINT { +caml_CMP "<=" }
caml_GTINT  !ifdef caml_gen_GTINT { +caml_CMP ">" }

;; tail for EQINT, NEQINT, [LG][ET]INT
caml_CMP_RES
!ifdef caml_gen_CMP_RES {               ;{Y = 0}
  !if caml_BE = 0 {
caml_CMP_RES_T
            LDA # Val_true
            BNE +                       ;JMP +
caml_CMP_RES_F
            LDA # Val_false
+           STA ACCU
            STY ACCU + 1
            INC SP
  } else {                              ;Val_true = [1][1], Val_false = [1][0]
caml_CMP_RES_T
            LDA # 1
            BNE +                       ;JMP +
caml_CMP_RES_F
            TYA
+           STA ACCU + 1
            LDA # 1
            STA ACCU
            INC SP                      ;pop(1)
            INC SP
  }
            BNE +
            INC SP + 1
+           +caml_NEXT                  ;{Y = 0}
}

;; Subroutines of the fused compare-and-branch and of EQI, NEQI (native code
;; only). EQF, LTF and GTF compare ACCU with *SP, pop it and return the result
;; in the carry flag, which INC and RTS preserve: C = 1 if ACCU <> *SP, if
;; ACCU < *SP (signed), if ACCU > *SP (signed), respectively.
!ifndef caml_INTERP {
caml_EQF
!ifdef caml_gen_EQF {                   ;{Y = 0}
            LDA (SP),Y
            EOR ACCU
            BNE +
            INY
            LDA (SP),Y
            EOR ACCU + 1
            LDY # 0
+           CMP # 1                     ;C = 1 iff the difference is not zero
            INC SP                      ;pop(1)
            INC SP
            BNE +
            INC SP + 1
+           RTS                         ;{Y = 0}
}

;; Macro for LTF, GTF
!macro caml_CMPF .CMP {                 ;{Y = 0}
  !if caml_BE = 0 {
    !if .CMP = "<" {
            LDA ACCU
            CMP (SP),Y
            INC SP
            LDA ACCU + 1
            SBC (SP),Y
    } else {
            LDA (SP),Y
            CMP ACCU
            INC SP
            LDA (SP),Y
            SBC ACCU + 1
    }
  } else {
    !if .CMP = "<" {
            INY
            LDA ACCU + 1
            CMP (SP),Y
            DEY
            LDA ACCU
            SBC (SP),Y
    } else {
            INY
            LDA (SP),Y
            CMP ACCU + 1
            DEY
            LDA (SP),Y
            SBC ACCU
    }
  }
            BVC +
            EOR # $80
+           CMP # $80                   ;C = N
  !if caml_BE = 1 {
            INC SP
  }
            INC SP                      ;pop(1)
            BNE +
            INC SP + 1
+           RTS                         ;{Y = 0}
}
caml_LTF  !ifdef caml_gen_LTF { +caml_CMPF "<" }
caml_GTF  !ifdef caml_gen_GTF { +caml_CMPF ">" }

;; EQI0, EQI: ACCU = (ACCU = v) as a boolean, with A = <v and X = >v (EQI0:
;; >v = 0). NEQI0, NEQI: ACCU = (ACCU <> v).
caml_EQI0
!ifdef caml_gen_EQI {                   ;{A = <v, Y = 0}
            LDX # 0
}
caml_EQI
!ifdef caml_gen_EQI {                   ;{A = <v, X = >v, Y = 0}
            CMP ACCU
            BNE caml_EQI_F
            CPX ACCU + 1
            BNE caml_EQI_F
  !if caml_BE = 0 {
            LDA # Val_true
            BNE +
caml_EQI_F  LDA # Val_false
+           STA ACCU
            STY ACCU + 1
  } else {
            LDX # 1
            BNE +
caml_EQI_F  LDX # 0
+           STX ACCU + 1
            LDA # 1
            STA ACCU
  }
            RTS                         ;{Y = 0}
}
caml_NEQI0
!ifdef caml_gen_NEQI {                  ;{A = <v, Y = 0}
            LDX # 0
}
caml_NEQI
!ifdef caml_gen_NEQI {                  ;{A = <v, X = >v, Y = 0}
            CMP ACCU
            BNE caml_NEQI_T
            CPX ACCU + 1
            BNE caml_NEQI_T
  !if caml_BE = 0 {
            LDA # Val_false
            BNE +
caml_NEQI_T LDA # Val_true
+           STA ACCU
            STY ACCU + 1
  } else {
            LDX # 0
            BEQ +
caml_NEQI_T LDX # 1
+           STX ACCU + 1
            LDA # 1
            STA ACCU
  }
            RTS                         ;{Y = 0}
}
} ;ifndef caml_INTERP

caml_OFSINT
!ifdef caml_gen_OFSINT {
  !ifdef caml_INTERP {
                JSR caml_interp_getarg
                TAX
                JSR caml_interp_getarg
                TAY
                TXA
  }                                     ;{A = <2n, Y = >2n}
  !if caml_BE = 0 {
            CLC
            ADC ACCU
            STA ACCU
            TYA
            ADC ACCU + 1
            STA ACCU + 1
  } else {                              ;{A = n & $FF, Y = Val_Int(n) & $FE}
            CLC
            ADC ACCU + 1
            STA ACCU + 1
            TYA
            ADC ACCU                    ;tag + carry: bit 0 fixed by ORA
            ORA # 1
            STA ACCU
  }
            LDY # 0
            +caml_NEXT                  ;{Y = 0}
}

caml_OFSREF
!ifdef caml_gen_OFSREF {
  !ifdef caml_INTERP {
            JSR caml_interp_getarg
            TAX
            JSR caml_interp_getarg
            STA TMP
            TXA
  } else {                              ;{A = <2n, Y = >2n}
            STY TMP
  }
            LDY # 0
  !if caml_BE = 0 {
            CLC
            ADC (ACCU),Y
            STA (ACCU),Y
            INY
            LDA TMP
            ADC (ACCU),Y
            STA (ACCU),Y
            DEY
  } else {                              ;{A = n & $FF, TMP = Val_Int(n) & $FE}
            INY
            CLC
            ADC (ACCU),Y
            STA (ACCU),Y
            DEY
            LDA TMP
            ADC (ACCU),Y
            ORA # 1
            STA (ACCU),Y
  }
            LDA # <Val_unit
            STA ACCU
            STY ACCU + 1
            +caml_NEXT                  ;{Y = 0}
}

caml_ISINT
!ifdef caml_gen_ISINT {                 ;{Y = 0}
  !if caml_BE = 0 {
            LDA ACCU
            AND # %00000001
            SEC
            ROL
            STA ACCU
            STY ACCU + 1
  } else {
            LDA ACCU
            AND # 1
            STA ACCU + 1
            LDA # 1
            STA ACCU
  }
            +caml_NEXT                  ;{Y = 0}
}

;; BEQ, BNEQ, BLTINT, BLEINT, BGTINT, BGEINT
;; native code: inlined
;; bytecode: see "BYTECODE INTERPRETER SPECIFIC" section below.

caml_CMP_SGN
        ;; Branches on signed-integer comparison - shared code
!ifdef caml_gen_CMP_SGN {               ;{A = <v, Y = >v}
  !if caml_BE = 0 {
            CMP ACCU                    ;Signed comparison, result is
            TYA                         ;N=1:>= / N=0:<
            LDY # 0
            SBC ACCU + 1
  } else {                              ;{A = 1st byte of v, Y = 2nd byte}
            CPY ACCU + 1                ;low byte first, then the tagged byte
            LDY # 0
            SBC ACCU
  }
            BVC +
            EOR # $80
+           RTS                         ;{Y = 0}
}

!macro caml_UCMP .CMP {                 ;{Y = 0}
  !if caml_BE = 0 {
            INY
  !if .CMP = "<" {
            LDA ACCU + 1
            CMP (SP),Y
  } elif .CMP = ">=" {
            LDA (SP),Y
            CMP ACCU + 1
  } else {!serious "caml_UCMP: invalid arg"}
            BCC ++
            BNE +
            DEY
            LDA ACCU
            CMP (SP),Y
  !if .CMP = "<" {
            BCC ++
  } else {
            BCS ++
  }
+           LDA # Val_false
            BNE +                       ;JMP +
++          LDA # Val_true
+           STA ACCU
            LDY # 0                     ;Y may be 1 here (hi bytes differ)
            STY ACCU + 1
  } else {                              ;the 1st byte is the most significant
    !if .CMP = "<" {
            LDA ACCU
            CMP (SP),Y
    } elif .CMP = ">=" {
            LDA (SP),Y
            CMP ACCU
    } else {!serious "caml_UCMP: invalid arg"}
            BCC ++
            BNE +
            INY
            LDA ACCU + 1
            CMP (SP),Y
    !if .CMP = "<" {
            BCC ++
    } else {
            BCS ++
    }
+           LDA # 0
            BEQ +                       ;JMP +
++          LDA # 1
+           STA ACCU + 1
            LDY # 0                     ;Y may be 1 here
            LDA # 1
            STA ACCU
  }
            INC SP
            INC SP
            BNE +
            INC SP + 1
+           +caml_NEXT                  ;{Y = 0}
}

caml_ULTINT  !ifdef caml_gen_ULTINT { +caml_UCMP "<" }
caml_UGEINT  !ifdef caml_gen_UGEINT { +caml_UCMP ">=" }

;; BULTINT, BUGEINT:
;; native code: inlined
;; bytecode: see "BYTECODE INTERPRETER SPECIFIC" section below.

caml_STOP = caml_end                    ;See loader.asm


;; ----------------------------------------------------------------------------
;;       BYTECODE INTERPRETER SPECIFIC ROUTINES
;; ----------------------------------------------------------------------------

!ifdef caml_INTERP {

caml_PHENVACC
!ifdef caml_gen_PHENVACC {
                JSR caml_PUSH
                ;; fallthrough caml_ENVACCN
}

caml_ENVACCN
!ifdef caml_gen_ENVACCN {
                JSR caml_interp_getarg
                ASL
                TAY
                BCC +
                INC ENV + 1
+               LDA (ENV),Y
                STA ACCU
                INY
                LDA (ENV),Y
                STA ACCU + 1
                BCC +
                DEC ENV + 1
+               LDY # 0
                +caml_NEXT
}

caml_PHENVACC14
!ifdef caml_gen_PHENVACC14 {
                SBC # $32 -1            ;-1 as C=0; A:=2n=2*opc-$32
                STA TMP
                JSR caml_PUSH
                LDY TMP
                JMP caml_ENVACC
}

caml_ENVACC14
!ifdef caml_gen_ENVACC14 {
                SBC # $28 -1            ;-1 as C=0; A:=2n=2*opc-$28
                TAY
                JMP caml_ENVACC
}

caml_APPLYN
!ifdef caml_gen_APPLYN {
                JSR caml_interp_getarg
                TAY
                JMP caml_APPLY
}

caml_APPTRM13
!ifdef caml_gen_APPTRM13 {
                SBC # $4A -1            ;-1 as C=0; A:=2(n-1)=2*opc-$4A
                PHA                     ;caml_interp_getarg needs Y=0, so
                JSR caml_interp_getarg  ; read the operand before setting Y
                TAX                     ;X:=2(s-n)
                PLA
                TAY                     ;Y:=2(n-1), Z set accordingly
                BEQ +
                CLC
                ADC XARGS               ;XARGS :=
                STA XARGS               ;  Val_Int(Int_Val(XARGS)+n-1)
+               INY                     ;Y:=2n-1
                JMP caml_APPTRM1
}

caml_PHOFSCLM2
!ifdef caml_gen_PHOFSCLM2 {
                JSR caml_PUSH
                CLC
                ;; fallthrough caml_OFSCLM2
}

caml_OFSCLM2
!ifdef caml_gen_OFSCLM2 {
                LDA ENV
                SBC # 4 -1              ;-1 as C=0
                STA ACCU
                LDA ENV + 1
                SBC # 0
                STA ACCU + 1
                +caml_NEXT
}

caml_PHOFSCL0
!ifdef caml_gen_PHOFSCL0 {
                JSR caml_PUSH
                JMP caml_OFSCL0
}

caml_PHOFSCL2
!ifdef caml_gen_PHOFSCL2 {
                JSR caml_PUSH
                CLC
                ;; fallthrough caml_OFSCL2
}

caml_OFSCL2
!ifdef caml_gen_OFSCL2 {
                LDA ENV
                ADC # 4                 ;C=0
                STA ACCU
                LDA ENV + 1
                ADC # 0
                STA ACCU + 1
                +caml_NEXT
}

caml_PHOFSCLN
!ifdef caml_gen_PHOFSCLN {
                JSR caml_PUSH
                JMP caml_OFSCLN
}

caml_PHGETGLB
!ifdef caml_gen_PHGETGLB {
                JSR caml_PUSH
                ;; fallthrough caml_GETGLB
}

caml_GETGLB
!ifdef caml_gen_GETGLB {
                JSR caml_GETGLBSUB
                +caml_NEXT
caml_GETGLBSUB                          ;called by [PH]caml_GETGLB[FLD]
                JSR caml_interp_getarg
                STA ACCU
                JSR caml_interp_getarg
                STA ACCU + 1
                CMP # >caml_glob_table  ;return if ACCU is an address
                BCC +                   ; of a standard exception blk
                INY                     ;else ACCU points to the global
                LDA (ACCU),Y            ; table: access it and get the
                TAX                     ; value
                DEY
                LDA (ACCU),Y
                STA ACCU
                STX ACCU + 1
+               RTS
}

caml_PHGETGLBFLD
!ifdef caml_gen_PHGETGLBFLD {
                JSR caml_PUSH
                ;; fallthrough caml_GETGLBFLD
}

caml_GETGLBFLD
!ifdef caml_gen_GETGLBFLD {
                JSR caml_GETGLBSUB
                JSR caml_interp_getarg
                ASL
                BCC +
                INC ACCU + 1
+               TAY
                LDA (ACCU),Y
                TAX
                INY
                LDA (ACCU),Y
                STX ACCU
                STA ACCU + 1
                LDY #0
                +caml_NEXT
}

caml_PHATOM0
!ifdef caml_gen_PHATOM0 {
                JSR caml_PUSH
                ;; fallthrough caml_ATOM0
}

caml_ATOM0
!ifdef caml_gen_ATOM0 {
                JSR caml_mkatom0
                +caml_NEXT
}

caml_MKBLKN
!ifdef caml_gen_MKBLKN {
                JSR caml_interp_getarg
                TAX                     ;X = size
                JSR caml_interp_getarg  ;A = tag
                JMP caml_MKBLK
}

caml_MKBLK13
!ifdef caml_gen_MKBLK13 {
                SBC # $7C -1            ;-1 as C=0; A:=2n=2*opc-$7C
                LSR
                TAX                     ;X = size
                JSR caml_interp_getarg  ;A = tag
                JMP caml_MKBLK
}

caml_GETFLD13
!ifdef caml_gen_GETFLD13 {
                SBC # $86 -1            ;-1 as C=0; A:=2n=2*opc-$86
                TAY
                JMP caml_GETFLD0
}

caml_SETFLD13
!ifdef caml_gen_SETFLD13 {
                SBC # $93 -1            ;-1 as C=0; A:=2n-1=2*opc-$93
                ADC ACCU                ;A:=2n-1+ACCU +1 as C=1
                STA ACCU                ;ACCU:=2n+ACCU
                BCC +
                INC ACCU + 1
+               JMP caml_SETFLD0
}

caml_BIF
!ifdef caml_gen_BIF {
                LDA ACCU
                LSR
                ORA ACCU + 1
                BEQ +
                JMP caml_BRANCH
+               CLC:JMP caml_interp_skip2or3by
}

caml_BIFNOT
!ifdef caml_gen_BIFNOT {
                LDA ACCU
                LSR
                ORA ACCU + 1
                BNE +
                JMP caml_BRANCH
+               CLC:JMP caml_interp_skip2or3by
}

caml_SWITCH
!ifdef caml_gen_SWITCH {
                LDA (PC),Y              ;A := n
                STA TMP
                BEQ @pptrs
                LDA ACCU
                AND # 1
                BEQ @pptrs
                LDA PC
                LDX PC + 1
                JMP caml_SWITCHI
@pptrs          LDX PC + 1
                ASL TMP
                BCC +
                INX
+               LDA PC
                SEC                     ;+1
                ADC TMP
                BCC +
                INX
+               JMP caml_SWITCHP
}

caml_PHCST03
!ifdef caml_gen_PHCST03 {
                SBC # $CF -1            ;-1 as C=0; A:=2n+1=2*opc-$CF
                TAX
                JSR caml_PUSH
  !if caml_BE = 0 {
                STX ACCU                ;ACCU:=Val_int(opcode-$CF)
                STY ACCU + 1
  } else {
                TXA
                LSR
                STA ACCU + 1            ;ACCU:=Val_int(opcode-$CF)=[1][n]
                LDA # 1
                STA ACCU
  }
                +caml_NEXT
}

caml_CST03
!ifdef caml_gen_CST03 {
                SBC # $C5 -1            ;-1 as C=0; A:=2n+1=2*opc-$C5
  !if caml_BE = 0 {
                STA ACCU                ;ACCU:=Val_int(opcode-$63)
                STY ACCU + 1
  } else {
                LSR
                STA ACCU + 1            ;ACCU:=Val_int(opcode-$63)=[1][n]
                LDA # 1
                STA ACCU
  }
                +caml_NEXT
}

caml_PHCSTN
!ifdef caml_gen_PHCSTN {
                TAX
                JSR caml_PUSH
                TXA
                ;; fallthrough caml_CSTN
}

caml_CSTN
!ifdef caml_gen_CSTN {
                JSR caml_interp_getarg
                STA ACCU
                JSR caml_interp_getarg
                STA ACCU + 1
                +caml_NEXT
}

;; "PAIRED OPCODES" DISAMBIGUATION ROUTINES.
;; Two opcodes are "paired" when their bits are equal but the msb, which is
;; assigned to the C flag by the fetch-exec routine.
;; N.b.: the routines placement below guarantees that most conditional branches
;; targets stay in range [-128, +127].

        ;; Pair: PUSH ($09), ULTINT ($89)
!set caml_PUSH_ULTINT = *
!ifdef caml_gen_PUSH_ULTINT {
  !ifdef caml_gen_PUSH {
    !ifdef caml_gen_ULTINT {
                BCS +
                JSR caml_PUSH
                +caml_NEXT
+               JMP caml_ULTINT
    } else {
                JSR caml_PUSH
                +caml_NEXT
    }
  } else { !set caml_PUSH_ULTINT = caml_ULTINT }
}
        ;; Pair: PUSHACC5 ($0F), STOP ($8F)
caml_PHACC5_STOP
!ifdef caml_gen_PHACC5_STOP {
                BCC caml_PHACC17
                JMP caml_STOP
}
caml_PHACC17                            ; PUSHACC1, ..., PUSHACC7
!ifdef caml_gen_PHACC17 {
                SBC # $14 -1            ;-1 as C=0; A:=2n=2*opc-$14
                STA TMP
                JSR caml_PUSH
                LDY TMP                 ;Y:=2n
                JMP caml_ACCL
}
        ;; Pair: ACC ($08), BGEINT ($88)
!set caml_ACC_BGEINT = *
!ifdef caml_gen_ACC_BGEINT {
  !ifdef caml_gen_ACCH {
    !ifdef caml_gen_BGTGEINT {
                BCS caml_BGTGEINT
                JMP caml_ACCH
    } else { !set caml_ACC_BGEINT = caml_ACCH }
  } else { !set caml_ACC_BGEINT = caml_BGTGEINT }
}
        ;; Pair: ACC7 ($07), BGTINT ($87)
!set caml_ACC7_BGTINT = *
!ifdef caml_gen_ACC7_BGTINT {
  !ifdef caml_gen_ACC07 {
    !ifdef caml_gen_BGTGEINT {
                BCC caml_ACC07
                ;; fallthrough caml_BGTGEINT
    } else { !set caml_ACC7_BGTINT = caml_ACC07 }
  } else { !set caml_ACC7_BGTINT = caml_BGTGEINT }
}
caml_BGTGEINT                           ;BGTINT and BGEINT
!ifdef caml_gen_BGTGEINT {
                JSR caml_interp_getarg
                TAX
                JSR caml_interp_getarg
                TAY
                TXA
                JSR caml_CMP_SGN
                BPL caml_BRANCH
                CLC:JMP caml_interp_skip2or3by  ;BCC would be out-of-range
}
        ;; Pair: PUSHACC1 ($0B), BULTINT ($8B)
!set caml_PHACC1_BULTINT = *
!ifdef caml_gen_PHACC1_BULTINT {
  !ifdef caml_gen_PHACC17 {
    !ifdef caml_gen_BULTINT {
                BCC caml_PHACC17
                ;; fallthrough caml_BULTINT
    } else { !set caml_PHACC1_BULTINT = caml_PHACC17 }
  } else { !set caml_PHACC1_BULTINT = caml_BULTINT }
}
caml_BULTINT
!ifdef caml_gen_BULTINT {
  !if caml_BE = 0 {
                JSR caml_interp_getarg
                CMP ACCU
                JSR caml_interp_getarg
                SBC ACCU + 1
  } else {                              ;1st byte is the most significant
                JSR caml_interp_getarg
                TAX
                JSR caml_interp_getarg
                CMP ACCU + 1
                TXA
                SBC ACCU
  }
                BCC caml_BRANCH
                CLC:BCC caml_interp_skip2or3by  ;OK: BCC +116
}
        ;; Pair: PUSHACC2 ($0C), BUGEINT ($8C)
!set caml_PHACC2_BUGEINT = *
!ifdef caml_gen_PHACC2_BUGEINT {
  !ifdef caml_gen_PHACC17 {
    !ifdef caml_gen_BUGEINT {
                BCC caml_PHACC17
                ;; fallthrough caml_BUGEINT
    } else { !set caml_PHACC2_BUGEINT = caml_PHACC17 }
  } else { !set caml_PHACC2_BUGEINT = caml_BUGEINT }
}
caml_BUGEINT
!ifdef caml_gen_BUGEINT {
  !if caml_BE = 0 {
                JSR caml_interp_getarg
                CMP ACCU
                JSR caml_interp_getarg
                SBC ACCU + 1
  } else {
                JSR caml_interp_getarg
                TAX
                JSR caml_interp_getarg
                CMP ACCU + 1
                TXA
                SBC ACCU
  }
                BCS caml_BRANCH
                CLC:BCC caml_interp_skip2or3by
}
        ;; Pair: ACC0 ($00), OFFSETREF ($80)
!set caml_ACC0_OFSREF = *
!ifdef caml_gen_ACC0_OFSREF {
  !ifdef caml_gen_ACC07 {
    !ifdef caml_gen_OFSREF {
                BCC caml_ACC07
                JMP caml_OFSREF
    } else { !set caml_ACC0_OFSREF = caml_ACC07 }
  } else { !set caml_ACC0_OFSREF = caml_OFSREF }
}
        ;; Pair: ACC1 ($01), ISINT ($81)
!set caml_ACC1_ISINT = *
!ifdef caml_gen_ACC1_ISINT {
  !ifdef caml_gen_ACC07 {
    !ifdef caml_gen_ISINT {
                BCC caml_ACC07
                JMP caml_ISINT
    } else { !set caml_ACC1_ISINT = caml_ACC07 }
  } else { !set caml_ACC1_ISINT = caml_ISINT }
}
        ;; Pair: ACC3 ($03), BEQ ($83)
!set caml_ACC3_BEQ = *
!ifdef caml_gen_ACC3_BEQ {
  !ifdef caml_gen_ACC07 {
    !ifdef caml_gen_BEQ {
                BCC caml_ACC07
                ;; fallthrough caml_BEQ
    } else { !set caml_ACC3_BEQ = caml_ACC07 }
  } else { !set caml_ACC3_BEQ = caml_BEQ }
}
caml_BEQ
!ifdef caml_gen_BEQ {
                JSR caml_interp_getarg
                CMP ACCU
                BEQ +
                SEC:BCS caml_interp_skip2or3by
+               JSR caml_interp_getarg
                CMP ACCU + 1
                BEQ caml_BRANCH
                CLC:BCC caml_interp_skip2or3by
}
        ;; Pair: ACC4 ($04), BNEQ ($84)
!set caml_ACC4_BNEQ = *
!ifdef caml_gen_ACC4_BNEQ {
  !ifdef caml_gen_ACC07 {
    !ifdef caml_gen_BNEQ {
                BCC caml_ACC07
                ;; fallthrough caml_BNEQ
    } else { !set caml_ACC4_BNEQ = caml_ACC07 }
  } else { !set caml_ACC4_BNEQ = caml_BNEQ }
}
caml_BNEQ
!ifdef caml_gen_BNEQ {
                JSR caml_interp_getarg
                CMP ACCU
                BEQ +
                JSR caml_interp_getarg  ;ignore hi byte
                JMP caml_BRANCH
+               JSR caml_interp_getarg
                CMP ACCU + 1
                BNE caml_BRANCH
                CLC:BCC caml_interp_skip2or3by
}
        ;; Pair: ACC5 ($05), BLTINT ($85)
!set caml_ACC5_BLTINT = *
!ifdef caml_gen_ACC5_BLTINT {
  !ifdef caml_gen_ACC07 {
    !ifdef caml_gen_BLTLEINT {
                BCS caml_BLTLEINT
                ;; fallthrough caml_ACC07
    } else { !set caml_ACC5_BLTINT = caml_ACC07 }
  } else { !set caml_ACC5_BLTINT = caml_BLTLEINT }
}
caml_ACC07
!ifdef caml_gen_ACC07 {
                TAY                     ;Y=2n
                JMP caml_ACCL
}
        ;; Pair: ACC6 ($06), BLEINT ($86)
!set caml_ACC6_BLEINT = *
!ifdef caml_gen_ACC6_BLEINT {
  !ifdef caml_gen_ACC07 {
    !ifdef caml_gen_BLTLEINT {
                BCC caml_ACC07
                ;; fallthrough caml_BLTLEINT
    } else { !set caml_ACC6_BLEINT = caml_ACC07 }
  } else { !set caml_ACC6_BLEINT = caml_BLTLEINT }
}
caml_BLTLEINT                           ;BLTINT and BLEINT
!ifdef caml_gen_BLTLEINT {
                JSR caml_interp_getarg
                TAX
                JSR caml_interp_getarg
                TAY
                TXA
                JSR caml_CMP_SGN
                BMI caml_BRANCH
                CLC:BCC caml_interp_skip2or3by
}
                ;; INTERPRETER ROUTINES: branches, arg. fetch, byte skip
caml_BRANCH     LDA (PC),Y              ;Branch to *PC
                TAX
                INC PC
                BNE +
                INC PC + 1
+               LDA (PC),Y
                ;; fallthrough caml_interp_start
caml_interp_start                       ;ENTRYPOINT: start interpreter
                STX PC
                STA PC + 1
                JMP caml_interp_fetch
caml_interp_skip2or3by                  ;Skip next 2 + Carry bytes
                LDA # 2
                ADC PC
                STA PC
                BCC +
                INC PC + 1
+               JMP caml_interp_fetch
caml_interp_getarg                      ;Fetch a 1-byte argument
                LDA (PC),Y
                INC PC
                BNE +
                INC PC + 1
+               RTS
caml_INVALID    JMP C64_RESET           ;invalid/unused opcode -> reset

                ;; OPCODES JUMPTABLE.
                ;; The table is page-aligned. The fetch-exec routine sets C=bit7
                ;; of fetched opcode, then accesses this table using 2*opcode as
                ;; an index.

                +caml_stk2blk_routine           ;here, in the room left by the alignment

                !align  $FF, $00
caml_interp_jmptbl
                ;; $00...$0F/$80...$8F  (UNUSED OPCODES: $0A, $82, $8D, $8E)
                !wo caml_ACC0_OFSREF, caml_ACC1_ISINT, caml_ACC07, caml_ACC3_BEQ
                !wo caml_ACC4_BNEQ, caml_ACC5_BLTINT, caml_ACC6_BLEINT
                !wo caml_ACC7_BGTINT, caml_ACC_BGEINT, caml_PUSH_ULTINT
                !wo caml_UGEINT, caml_PHACC1_BULTINT, caml_PHACC2_BUGEINT
                !wo caml_PHACC17, caml_PHACC17, caml_PHACC5_STOP
                ;; $10...$1F/$90...$94  (UNUSED OPCODES: $90...$94)
                !wo caml_PHACC17, caml_PHACC17, caml_PHACC, caml_POPN
                !wo caml_ASSIGNH, caml_ENVACC14, caml_ENVACC14, caml_ENVACC14
                !wo caml_ENVACC14, caml_ENVACCN, caml_PHENVACC14
                !wo caml_PHENVACC14, caml_PHENVACC14, caml_PHENVACC14
                !wo caml_PHENVACC, caml_PHRET
                ;; $20...$2F
                !wo caml_APPLYN, caml_APPLY13, caml_APPLY13, caml_APPLY13
                !wo caml_APPTRMN, caml_APPTRM13, caml_APPTRM13, caml_APPTRM13
                !wo caml_RETURN, caml_RESTART, caml_GRAB, caml_CLOSURE
                !wo caml_CLOSREC, caml_OFSCLM2, caml_OFSCL0, caml_OFSCL2
                ;; $30...$3F            (UNUSED OPCODES: $3B, $3D)
                !wo caml_OFSCLN, caml_PHOFSCLM2, caml_PHOFSCL0, caml_PHOFSCL2
                !wo caml_PHOFSCLN, caml_GETGLB, caml_PHGETGLB, caml_GETGLBFLD
                !wo caml_PHGETGLBFLD, caml_SETGLB, caml_ATOM0, caml_INVALID
                !wo caml_PHATOM0, caml_INVALID, caml_MKBLKN, caml_MKBLK13
                ;; $40...$4F
                !wo caml_MKBLK13, caml_MKBLK13, caml_MKFBLK, caml_GETFLD0
                !wo caml_GETFLD13, caml_GETFLD13, caml_GETFLD13, caml_GETFLDN
                !wo caml_GETFFLDN, caml_SETFLD0, caml_SETFLD13, caml_SETFLD13
                !wo caml_SETFLD13, caml_SETFLDN, caml_SETFFLDN, caml_VECLEN
                ;; $50...$5F            (UNUSED OPCODE: $5C)
                !wo caml_GETVEC, caml_SETVEC, caml_GETCHR, caml_SETCHR
                !wo caml_BRANCH, caml_BIF, caml_BIFNOT, caml_SWITCH
                !wo caml_BOOLNOT, caml_PHTRP, caml_POPTRP, caml_RAISE
                !wo caml_INVALID, caml_CCALL, caml_CCALL, caml_CCALL
                ;; $60...$6F
                !wo caml_CCALL, caml_CCALL, caml_CCALL, caml_CST03, caml_CST03
                !wo caml_CST03, caml_CST03, caml_CSTN, caml_PHCST03
                !wo caml_PHCST03, caml_PHCST03, caml_PHCST03, caml_PHCSTN
                !wo caml_NEGINT, caml_ADDINT, caml_SUBINT
                ;; $70...$7F
                !wo caml_MULINT, caml_DIVINT, caml_MODINT, caml_ANDINT
                !wo caml_ORINT, caml_XORINT, caml_LSLINT, caml_LSRINT
                !wo caml_ASRINT, caml_EQ, caml_NEQ, caml_LTINT, caml_LEINT
                !wo caml_GTINT, caml_GEINT, caml_OFSINT
} ;ifdef caml_INTERP

;; GROWSTK (-O cmn-growstk): SP := SP - A, with the stack overflow check; A is
;; an even number (2 * number of words), X and Y are preserved. It is placed
;; here, after all the code that uses it, to know whether it is needed.
!ifdef caml_GROWSTK_used {
caml_GROWSTK
            EOR # $FF
            SEC
            ADC SP
            STA SP
            BCS +
            DEC SP + 1
            LDA SP + 1
            CMP # >caml_stack_start
            BCS +
            JMP caml_stack_overflow
+           RTS
}

!ifndef caml_INTERP {
+caml_stk2blk_routine
}

caml_runtime_end
} ;zone caml_RUNTIME
