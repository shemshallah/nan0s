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
.str "class E {\npublic:\n  int x;\n  E(int a): x(a) {}\n  explicit operator int(){ return x; }\n};\nclass M {\npublic:\n  int take(int v){ return v; }\n};\nint main(){ E e(3); M m; return m.take(e); }\n"
