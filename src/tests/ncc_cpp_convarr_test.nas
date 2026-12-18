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
.str "extern \"C\" int printf(const char*,...);\nclass T {\npublic:\n  int x;\n  T(int v): x(v+10) {}\n  int get(){ return x; }\n};\nclass P {\npublic:\n  int x;\n  P(int a): x(a) {}\n  operator int(){ return x + 100; }\n};\nclass M {\npublic:\n  int take(int v){ return v * 2; }\n  double dbl(double d){ return d + 0.5; }\n  int fromP(int v){ return v + 1; }\n  int takeT(T t){ return t.x; }\n};\nT garr[2] = {5, 6};\nint main(){\n  T arr[2] = {7, 8};\n  printf(\"%d %d %d %d\\n\", arr[0].x, arr[1].x, garr[0].x, garr[1].x);\n  M m; P p(9);\n  printf(\"%d %.1f %d %d\\n\", m.take(p), m.dbl(3), m.fromP(p), m.takeT(4));\n  return 0;\n}\n"
