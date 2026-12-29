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
.str "#if 1\n#if 0\n#error no\n#endif\n#error yes\n#endif\nint main(void){return 0;}\n"
