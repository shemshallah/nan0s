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
.str "class P {\n  int x;\npublic:\n  P(): x(1) {}\nprivate:\n  operator int(){ return x; }\n};\nint main(){ P p; int i = p; return i; }\n"
