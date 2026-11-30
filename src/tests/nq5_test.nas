; nq5_test.nas - exact Q5_0/Q5_1 dequant, dot and GEMV (5-bit loader slice).
;
; Q5_0 block A: d=0.5, qh bits 0 and 31 set, qs[0]=0xF1, qs[15]=0xFF.
;   q0=17 -> 0.5, q15=15 -> -0.5, q16=15 -> -0.5, q31=31 -> 7.5.
;   acts only at 0,16,31 (1,2,4) -> dot = 0.5 - 1.0 + 30.0 = 29.5.
; Q5_1 block A: d=0.25, m=1.0, same qh/qs.
;   q0=17 -> 5.25, q15=15 -> 4.75, q16=15 -> 4.75, q31=31 -> 8.75.
;   dot = 5.25 + 9.5 + 35.0 = 49.75.
; GEMV repeats each block twice and must emit the same value twice, so a
; wrong 6/7-word stride is caught.
.org 0
JMP @main
.include "../lib/nq4.nas"

main:
MOVI r13,1
MOVI r14,0x7000

; ---- dequant lanes ----
MOVI r1,49
CALL @mark
LA r1,@q5a
MOVI r2,0
CALL @nq5_0_dequant
LA r2,0x3F000000
CMP r1,r2
JMP[NE] @fail
LA r1,@q5a
MOVI r2,15
CALL @nq5_0_dequant
LA r2,0xBF000000
CMP r1,r2
JMP[NE] @fail
LA r1,@q5a
MOVI r2,16
CALL @nq5_0_dequant
LA r2,0xBF000000
CMP r1,r2
JMP[NE] @fail
LA r1,@q5a
MOVI r2,31
CALL @nq5_0_dequant
LA r2,0x40F00000
CMP r1,r2
JMP[NE] @fail

LA r1,@q51a
MOVI r2,0
CALL @nq5_1_dequant
LA r2,0x40A80000
CMP r1,r2
JMP[NE] @fail
LA r1,@q51a
MOVI r2,15
CALL @nq5_1_dequant
LA r2,0x40980000
CMP r1,r2
JMP[NE] @fail
LA r1,@q51a
MOVI r2,16
CALL @nq5_1_dequant
LA r2,0x40980000
CMP r1,r2
JMP[NE] @fail
LA r1,@q51a
MOVI r2,31
CALL @nq5_1_dequant
LA r2,0x410C0000
CMP r1,r2
JMP[NE] @fail

; ---- 32-element dots ----
MOVI r1,50
CALL @mark
LA r1,@q5a
LA r2,@acts
CALL @nq5_0_dot32
LA r5,@dotdbg
ST r1,r5,0
LA r2,0x41EC0000
CMP r1,r2
JMP[NE] @fail
LA r1,@q51a
LA r2,@acts
CALL @nq5_1_dot32
LA r5,@dotdbg
ST r1,r5,1
LA r2,0x42470000
CMP r1,r2
JMP[NE] @fail

; ---- 2-row GEMV, repeated block catches stride ----
MOVI r1,51
CALL @mark
LA r1,@q5a
MOVI r2,2
LA r3,@acts
LA r4,@out
CALL @nq5_0_gemv
CMP r1,r0
JMP[NE] @fail
LA r5,@out
LD r1,r5,0
LA r2,0x41EC0000
CMP r1,r2
JMP[NE] @fail
LD r1,r5,1
LA r2,0x41EC0000
CMP r1,r2
JMP[NE] @fail

LA r1,@q51a
MOVI r2,2
LA r3,@acts
LA r4,@out
CALL @nq5_1_gemv
CMP r1,r0
JMP[NE] @fail
LA r5,@out
LD r1,r5,0
LA r2,0x42470000
CMP r1,r2
JMP[NE] @fail
LD r1,r5,1
LA r2,0x42470000
CMP r1,r2
JMP[NE] @fail

MOVI r1,79
PUTC r1
HALT

fail:
LA r2,@stage
LD r1,r2,0
PUTC r1
MOVI r1,70
PUTC r1
HALT

mark:
LA r2,@stage
ST r1,r2,0
RET

.org 0x9000
q5a:
.word 0x3F000000, 0x80000001, 0x000000F1, 0, 0, 0xFF000000
q5a2:
.word 0x3F000000, 0x80000001, 0x000000F1, 0, 0, 0xFF000000
q51a:
.word 0x3E800000, 0x3F800000, 0x80000001, 0x000000F1, 0, 0, 0xFF000000
q51a2:
.word 0x3E800000, 0x3F800000, 0x80000001, 0x000000F1, 0, 0, 0xFF000000
acts:
.word 0x3F800000,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0
.word 0x40000000,0,0,0,0,0,0,0
.word 0,0,0,0,0,0,0,0x40800000
out:
.word 0,0
stage:
.word 0
dotdbg:
.word 0,0
