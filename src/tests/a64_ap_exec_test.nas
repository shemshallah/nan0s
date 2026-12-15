; a64_ap_exec_test.nas - AP guest execution: the BSP dispatches a small
; NaN task to AP 1 through the experimental OUTL 0x4E10 port (descriptor
; {ap, pc, sp, status}); the AP interprets it with its own register file,
; writes the result to guest memory and HALTs (status 1 goes to
; descriptor+3).  Needs -smp >= 2; prints "O" on success, "S" on a
; single-CPU run, "F" on a wrong result.
.org 0
JMP @main
.org 0x100
main:
MOVI r13,1
MOVI r1,0x4E0F
INL r2,r1
MOVI r3,2
CMP r2,r3
JMP[LT] @single
LA r1,@desc
MOVI r2,0x4E10
OUTL r1,r2
waitlp:
LA r4,@desc
LD r5,r4,3
CMP r5,r0
JMP[EQ] @waitlp
LA r6,@ap_out
LD r7,r6,0
MOVI r8,42
CMP r7,r8
JMP[NE] @fail
MOVI r1,79
PUTC r1
MOVI r1,10
PUTC r1
HALT
single:
MOVI r1,83
PUTC r1
MOVI r1,10
PUTC r1
HALT
fail:
MOVI r1,70
PUTC r1
MOVI r1,10
PUTC r1
HALT
.org 0x400
desc:
.word 1,@task,0x7000,0
.org 0x420
ap_out:
.word 0
.org 0x500
task:
MOVI r13,1
MOVI r1,7
MOVI r2,6
MUL r3,r1,r2
LA r4,@ap_out
ST r3,r4,0
HALT
