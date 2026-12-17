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
.str "extern \"C\" int printf(const char*,...);\nclass V {\npublic:\n  int x;\n  V(int a): x(a) {}\n  operator int();\n  operator double();\n};\nV::operator int(){ return x + 10; }\nV::operator double(){ return (double)x + 0.25; }\nclass VB {\npublic:\n  int b;\n  VB(): b(1) {}\n  virtual operator int();\n};\nVB::operator int(){ return b + 20; }\nclass VD : public VB {\npublic:\n  operator int(){ return b + 30; }\n};\nclass E {\npublic:\n  int x;\n  E(int a): x(a) {}\n  explicit operator int(){ return x + 50; }\n  explicit operator double();\n};\nE::operator double(){ return (double)x + 0.5; }\nclass Plain {\npublic:\n  int x;\n  Plain(int a): x(a) {}\n  operator int(){ return x + 100; }\n};\nclass EC {\npublic:\n  int y;\n  explicit EC(int v): y(v) {}\n  int get(){ return y; }\n};\nint take(int a){ return a * 2; }\nint main(){\n  V v(5);\n  int i = v;\n  double d = v;\n  printf(\"%d %.2f %d %.2f\\n\", i, d, take(v), (double)v);\n  i = v; d = v;\n  printf(\"%d %.2f\\n\", i, d);\n  VD vd; VB& rb = vd;\n  int iv = vd; int ir = rb;\n  printf(\"%d %d\\n\", iv, ir);\n  E e(7);\n  int ei = (int)e;\n  int es = static_cast<int>(e);\n  double ed = static_cast<double>(e);\n  double ec = (double)e;\n  printf(\"%d %d %.1f %.1f\\n\", ei, es, ed, ec);\n  Plain p(9);\n  int pi = p;\n  printf(\"%d\\n\", pi);\n  EC ecobj(12);\n  printf(\"%d\\n\", ecobj.get());\n  return 0;\n}\n"
