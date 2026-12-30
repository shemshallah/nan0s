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
.str "extern \"C\" int printf(const char*,...);\nint gi=1; const int ci=2;\nint *f(int x){return &gi;} const int *cf(int x){return &ci;}\ntypedef int *(*FP)(int);\nint main(){ FP p=cf; return 0; }\n"
