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
.str "extern \"C\" int printf(const char*,...);\nint ga[2][2];\nstruct S { static int *(*pa)[2]; };\nint (*S::pa)[2] = &ga;\nint main(){ return 0; }\n"
