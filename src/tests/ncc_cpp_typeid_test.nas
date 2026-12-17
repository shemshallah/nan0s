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
.str "extern \"C\" int printf(const char*,...);\nclass B {\npublic:\n  int b;\n  B(): b(1) {}\n  virtual ~B() {}\n  virtual int f() { return 1; }\n};\nclass D : public B {\npublic:\n  int d;\n  D(): d(2) {}\n  int f() { return 2; }\n};\nclass M : public B {\npublic:\n  int m;\n  M(): m(3) {}\n};\nclass N {\npublic:\n  int n;\n  N(): n(4) {}\n};\nclass Mix : public B, public N {\npublic:\n  int x;\n  Mix(): x(5) {}\n  int f() { return 3; }\n};\nclass NB {\npublic:\n  int n;\n  NB(): n(8) {}\n};\nclass Q : public NB {\npublic:\n  int q;\n  Q(): q(9) {}\n  virtual ~Q() {}\n  virtual int f() { return 4; }\n};\nclass Holder {\npublic:\n  B b;\n  N n;\n  Holder() {}\n};\nint calls = 0;\nint bump() { calls = calls + 1; return 1; }\nB* pick(B* p) { calls = calls + 1; return p; }\nint main(){\n  B b; D d; M m; N n;\n  B* pb = &d;\n  B& rb = d;\n  printf(\"%d %d %d\\n\", typeid(b)==typeid(B), typeid(d)==typeid(D), typeid(d)==typeid(M));\n  printf(\"%d %d\\n\", typeid(*pb)==typeid(D), typeid(*pb)==typeid(B));\n  printf(\"%d %d\\n\", typeid(rb)==typeid(D), typeid(rb)==typeid(M));\n  printf(\"%d %d\\n\", typeid(pb)==typeid(B*), typeid(n)==typeid(N));\n  printf(\"%d %d\\n\", typeid(int)==typeid(int), typeid(double)==typeid(int));\n  printf(\"%d %d %d\\n\", typeid(const int)==typeid(int), typeid(int*)==typeid(int*), typeid(int*)==typeid(double*));\n  printf(\"%d %d\\n\", typeid(D*)==typeid(B*), typeid(D*)==typeid(D*));\n  Mix mx; B* mb = &mx; N* nb = &mx;\n  printf(\"%d %d %d\\n\", typeid(*mb)==typeid(Mix), typeid(*mb)==typeid(B), typeid(*nb)==typeid(N));\n  Q q; Q* pq = &q; NB* pqb = &q;\n  printf(\"%d %d %d\\n\", typeid(*pq)==typeid(Q), typeid(q)==typeid(Q), typeid(*pqb)==typeid(NB));\n  Holder h; B& hb = h.b;\n  printf(\"%d %d\\n\", typeid(hb)==typeid(B), typeid(h.n)==typeid(N));\n  printf(\"%d\\n\", typeid(bump())==typeid(int));\n  printf(\"%d %d\\n\", calls, typeid(*pick(&d))==typeid(D));\n  printf(\"%d\\n\", calls);\n  int same = (typeid(d) == typeid(D));\n  printf(\"%d %d\\n\", same, typeid(d) != typeid(M));\n  return 0;\n}\n"
