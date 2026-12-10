; a64_timer_test.nas - KABI timer IRQ delivery on A64.
; Installs a kernel entry that counts interrupts, arms the timer, runs a
; busy loop and requires several IRQs, each costing the configured interval.
; Prints 'P' or 'F'.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  LA r14,0x80000
  ; frame + kernel entry
  MOVI r1,0x4E01
  LA r2,0x8000
  OUTL r2,r1
  MOVI r1,0x4E00
  LA r2,@kentry
  OUTL r2,r1
  ; clear the counter and arm the timer with a 0x20-instruction interval
  LA r6,0x2100
  ST r0,r6,0
  MOVI r1,0x4E02
  MOVI r2,0x20
  OUTL r2,r1
  ; 0x400 straight-line instructions: expect roughly 0x20 IRQs
  MOVI r5,0x400
tl:
  SUB r5,r5,r13
  CMP r5,r0
  JMP[NE] @tl
  ; disarm
  MOVI r1,0x4E02
  MOVI r2,0
  OUTL r2,r1
  ; the counter must have advanced, and not absurdly (one IRQ per interval)
  LA r6,0x2100
  LD r7,r6,0
  ; 0x400 loop iterations = 3072 instructions / 32 = 96 IRQs
  MOVI r8,90
  CMP r7,r8
  MOVI r1,70
  JMP[LT] @out
  MOVI r8,102
  CMP r7,r8
  MOVI r1,70
  JMP[GT] @out
  MOVI r1,80
out:
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
; kentry: count one IRQ, then resume
kentry:
  LA r6,0x2100
  LD r7,r6,0
  ADD r7,r7,r13
  ST r7,r6,0
  SVCRET
