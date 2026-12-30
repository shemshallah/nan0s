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
.str "extern \"C\" int printf(const char*,...);\nconst int ci = 1; int gi = 2;\nconst int *rc(int x){ return &ci; }\nint *rm(int x){ return &gi; }\nstruct S { static const int *(*fp)(int); };\nint *(*S::fp)(int) = rm;\nint main(){ return 0; }\n"
