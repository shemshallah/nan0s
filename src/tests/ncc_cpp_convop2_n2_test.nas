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
.str "class E {\npublic:\n  int x;\n  E(int a): x(a) {}\n  explicit operator int(){ return x; }\n};\nint take(int a){ return a; }\nint main(){ E e(3); return take(e); }\n"
