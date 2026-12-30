.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
CALL @ncc_run
HALT
c_src:
.str "#define HEX 0x10\n#line HEX \"x\"\nint main(){ return 0; }\n"
