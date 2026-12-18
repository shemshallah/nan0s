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
.str "extern \"C\" int printf(const char*,...);\nclass B {\npublic:\n  int b;\n  B(): b(1) {}\n  virtual ~B() {}\n  virtual int f(){ return 10; }\n};\nclass M : public B {\npublic:\n  int m;\n  M(): m(2) {}\n  int f(){ return 20; }\n};\nclass N : public B {\npublic:\n  int n;\n  N(): n(3) {}\n};\nint main(){\n  M m; B* bp = &m; B& br = m;\n  M& r1 = dynamic_cast<M&>(br);\n  M& r2 = dynamic_cast<M&>(*bp);\n  B& r3 = dynamic_cast<B&>(m);\n  N n; B& bn = n;\n  B& r4 = dynamic_cast<B&>(n);\n  printf(\"%d %d %d %d %d %d %d\\n\", r1.m, r1.f(), r2.m, r2.f(), r3.f(), r4.b, br.b);\n  return 0;\n}\n"
