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
.str "extern \"C\" int printf(const char*,...);\nclass T {\npublic:\n  int x;\n  T(int v): x(v+10) {}\n  int get(){ return x; }\n};\nclass R {\npublic:\n  int x;\n  R(const int& v): x(v+5) {}\n  int get(){ return x; }\n};\nclass M {\npublic:\n  int take(T t){ return t.x; }\n  int take2(T a, int b){ return a.x + b; }\n  int sum(int k, T t){ return k + t.x; }\n};\nint main(){\n  M m;\n  printf(\"%d %d %d\\n\", m.take(7), m.take2(8, 100), m.sum(3, 9));\n  R r1 = 10;\n  int k = 7;\n  R r2 = k;\n  printf(\"%d %d %d\\n\", r1.x, r2.x, m.take(12));\n  return 0;\n}\n"
