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
.str "extern \"C\" int printf(const char*,...);\nconst int ci=1; int gi=2;\nint main(){ const int *a=&ci, *b=&gi; *b=5; return 0; }\n"
