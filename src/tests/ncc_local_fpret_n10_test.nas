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
.str "extern \"C\" int printf(const char*,...);\nint gi=1;\nint *f(int x){return &gi;} int *const cpf(){return &gi;}\nint main(){ int *const (*p)(int)=f; return 0; }\n"
