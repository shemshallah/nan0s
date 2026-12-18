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
.str "class C {\npublic:\n  int v;\n  C(int x): v(x) {}\n  int f() & { return v; }\n};\nint main(){ return C(5).f(); }\n"
