; xlate64_smpcache.nas - two immutable blocks for the per-core cache gate.
;
; Block 0 (PC 0) adds 1 to r1; block 1 (PC 1) adds 2.  Both store through the
; per-core r2/r3 into shared guest words and halt.  The native gate places
; the emitted bytes once at 0x51000/0x51100 and dispatches them through a
; shared PC->code table; each CPU keeps only a one-entry cache in its private
; 0x50000 state page.
.org 0
JMP @main
.include "../translate/x64_block.nas"
main:
MOVI r13,1
MOVI r14,0x7000
LA r1,@p0
MOVI r2,4
LA r3,0x20000
MOVI r4,0
CALL @x64_block
LA r1,@p1
MOVI r2,4
LA r3,0x20200
MOVI r4,1
CALL @x64_block
LA r1,@p1b
MOVI r2,4
LA r3,0x20400
MOVI r4,1
CALL @x64_block
HALT

p0:
ADDI r1,r1,1
ST r1,r2,0
ST r1,r3,0
HALT

p1:
ADDI r1,r1,2
ST r1,r2,0
ST r1,r3,0
HALT

p1b:
ADDI r1,r1,3
ST r1,r2,0
ST r1,r3,0
HALT
