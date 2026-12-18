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
.str "struct Inner {\n  int x;\n  int h() & { return x; }\n};\nstruct Outer { Inner i; };\nOuter make(){ Outer o; o.i.x = 1; return o; }\nint main(){ return make().i.h(); }\n"
