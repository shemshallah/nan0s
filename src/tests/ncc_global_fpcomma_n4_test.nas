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
.str "extern \"C\" int printf(const char*,...);\nconst int ca[2]={4,5};\nconst int (*a)[2]=&ca, (*b)[2]=&ca;\nint main(){ (*b)[0]=7; return 0; }\n"
