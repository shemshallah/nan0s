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
.str "extern \"C\" int printf(const char*,...);\nint gi = 1; int *const pi = &gi;\nstruct S { static int **(*fp)(int); };\nint *const *(*S::fp)(int) = 0;\nint main(){ return 0; }\n"
