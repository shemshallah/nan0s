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
.str "extern \"C\" int printf(const char*,...);\nint arr2[2]; int arr3[3];\nint main(){ int (*a)[2]=&arr2, (*b)[2]=&arr3; return 0; }\n"
