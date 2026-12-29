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
.str "extern \"C\" int printf(const char*,...);\nint inc(int x){return x+1;}\nstruct S { static int x; int go(){ return x(2); } }; int S::x=1;\nint main(){ S s; return s.go(); }\n"
