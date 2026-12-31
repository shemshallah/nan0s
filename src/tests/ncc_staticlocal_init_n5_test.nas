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
.str "extern \"C\" int printf(const char*,...);\nint g=3; const int ci=4; struct S{int a; int b;};\nstruct T{const int x;}; int main(){ static T t={1}; t.x=2; return 0; }\n"
