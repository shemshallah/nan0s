; a64_timer_stack_test.nas - timer SVCRET must be software-stack neutral.
; Arms the KABI timer at intervals 1 and 7 while user code runs nested
; CALLs with ST/ADD r14 frames and SUB/LD r15 epilogues (the wm_kcall shape).
; The kernel entry copies the 24-word trap frame to a slot with BCOPY and
; back (the nsch_sched_save_switch shape), checks frame[0] is the zero
; register, then SVCRETs.  User code checks r14 == base and r0 == 0 after
; every outer call, and the two phases must reach the same checksum.
; Prints 'P' or 'F'+digit (1=r14 drift, 2=r0 nonzero in user, 3=frame[0]
; nonzero at trap, 4=checksum phase mismatch, 5=no IRQs).
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  LA r14,0x9000
  MOVI r1,0x4E01
  LA r2,0x8000
  OUTL r2,r1
  MOVI r1,0x4E00
  LA r2,@kentry
  OUTL r2,r1
  MOVI r1,0x4E03
  LA r2,0xA000
  OUTL r2,r1
  LA r6,0x2100
  ST r0,r6,0
  LA r6,0x2120
  ST r0,r6,0
  LA r6,0x2110
  ST r0,r6,0
  LA r6,0x2114
  ST r0,r6,0
  LA r6,0x2130
  LA r8,0x2110
  ST r8,r6,0
  ; phase 1: interval 2 (IRQ before every second user instruction;
  ; interval 1 never progresses on either core: it re-fires before fetch)
  MOVI r1,0x4E02
  MOVI r2,2
  OUTL r2,r1
  LA r6,0x2100
  MOVI r5,600
  JMP @ph1_loop
ph1_body:
  LA r6,0x2104
  ST r5,r6,0
  CALL @work
  LA r6,0x9000
  CMP r14,r6
  JMP[NE] @fail1
  MOVI r6,0
  CMP r0,r6
  JMP[NE] @fail2
  SUB r5,r5,r13
  CMP r5,r0
  JMP[EQ] @ph1_done
ph1_loop:
  JMP @ph1_body
ph1_done:
  LA r6,0x2130
  LA r8,0x2114
  ST r8,r6,0
  MOVI r1,0x4E02
  MOVI r2,7
  OUTL r2,r1
  MOVI r5,600
  JMP @ph2_loop
ph2_body:
  LA r6,0x2104
  ST r5,r6,0
  CALL @work
  LA r6,0x9000
  CMP r14,r6
  JMP[NE] @fail1
  MOVI r6,0
  CMP r0,r6
  JMP[NE] @fail2
  SUB r5,r5,r13
  CMP r5,r0
  JMP[EQ] @ph2_done
ph2_loop:
  JMP @ph2_body
ph2_done:
  MOVI r1,0x4E02
  MOVI r2,0
  OUTL r2,r1
  CALL @check_failrec
  LA r6,0x2100
  LD r7,r6,0
  CMP r7,r0
  JMP[EQ] @fail5
  LA r6,0x2110
  LD r7,r6,0
  LA r6,0x2114
  LD r6,r6,0
  CMP r7,r6
  JMP[NE] @fail4
  MOVI r1,80
  JMP @out
fail1:
  MOVI r1,70
  JMP @out
fail2:
  MOVI r1,71
  JMP @out
fail4:
  MOVI r1,74
  JMP @out
fail5:
  MOVI r1,75
  JMP @out
out:
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
check_failrec:
  LA r6,0x2120
  LD r7,r6,0
  CMP r7,r0
  JMP[EQ] @cfr_ok
  MOVI r1,73
  JMP @out
cfr_ok:
  RET
; work: one software-stack slot like wm_kcall, epilogue SUB/LD/RET.
work:
  ST r15,r14,0
  ADD r14,r14,r13
  CALL @inner
  SUB r14,r14,r13
  LD r15,r14,0
  RET
; inner: two slots, deterministic checksum add, pops both, RET.
inner:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r15,r14,0
  ADD r14,r14,r13
  LA r6,0x2104
  LD r7,r6,0
  MOVI r8,3
  MUL r7,r7,r8
  MOVI r8,7
  ADD r7,r7,r8
  LA r6,0x2130
  LD r6,r6,0
  LD r9,r6,0
  ADD r9,r9,r7
  ST r9,r6,0
  SUB r14,r14,r13
  LD r15,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET
; kentry: frame[0] must be 0; BCOPY frame->slot->frame; count; SVCRET.
kentry:
  MOVI r1,0x4E01
  INL r10,r1
  LD r7,r10,0
  MOVI r0,0
  CMP r7,r0
  JMP[EQ] @ke_ok
  LA r6,0x2120
  MOVI r8,9
  ST r8,r6,0
ke_ok:
  LA r4,0x8200
  ADD r2,r10,r0
  MOVI r3,24
  BCOPY r4,r2,r3
  MOVI r3,24
  BCOPY r10,r4,r3
  LA r6,0x2100
  LD r7,r6,0
  MOVI r8,1
  ADD r7,r7,r8
  ST r7,r6,0
  SVCRET
