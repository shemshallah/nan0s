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
.str "int gm[2][3];\nint main(){ int (*rows[2])[3] = { &gm[0], &gm[1], &gm[0] }; return 0; }\n"
