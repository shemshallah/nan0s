; ncc_far_test.nas - ncc above the 64K cart slot, called with far CALLs.
.org 0
JMP @main
main:
MOVI r13,1
LA r2,@my_out
LA r3,@ncc_out
ST r2,r3,0
LA r1,@c_src
CALL @ncc_compile
CALL @ncc_run
HALT
my_out:
PUTC r1
RET
c_src:
.str "int main(void){ printf(\"far ncc ok %d\\n\", 42); return 0; }\n"
.org 0x80000
.include "../lib/ncc.nas"
