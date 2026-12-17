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
.str "extern \"C\" int printf(const char*,...);\nint live = 0;\nclass T {\npublic:\n  int x;\n  T(int v): x(v+10) { live = live + 1; }\n  T(const T& o): x(o.x+100) { live = live + 100; }\n  T& operator=(const T& o){ x = o.x + 1000; return *this; }\n  int get(){ return x; }\n};\nclass S {\npublic:\n  int x;\n  S(int v): x(v+20) {}\n  int get(){ return x; }\n};\nclass D {\npublic:\n  double d;\n  D(double v): d(v+0.5) {}\n};\nclass P {\npublic:\n  int* p;\n  P(int* q): p(q) {}\n};\nclass E {\npublic:\n  int x;\n  explicit E(int v): x(v+3) {}\n  int get(){ return x; }\n};\nT g = 9;\nint take(T t){ return t.x; }\nint takes(S s){ return s.x; }\nint main(){\n  T a = 5;\n  T b = a;\n  T c = 7;\n  printf(\"%d %d %d %d\\n\", a.x, b.x, c.x, g.x);\n  a = 8;\n  printf(\"%d\\n\", a.x);\n  S s(0); s = 6;\n  printf(\"%d %d\\n\", s.x, takes(4));\n  printf(\"%d %d\\n\", take(5), live);\n  D d = 2.5;\n  int z = 7; P p = &z;\n  printf(\"%.1f %d\\n\", d.d, *p.p);\n  E e(3);\n  printf(\"%d\\n\", e.get());\n  return 0;\n}\n"
