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
.str "extern \"C\" int printf(const char*,...);\nstruct A {\n  int v;\n  A(int x):v(x){}\n  int get(){ return 10 + v; }\n  int get() const { return 20 + v; }\n  int add(int x){ return 30 + v + x; }\n  int add(int x) const { return 40 + v + x; }\n  int bare(){ return get(); }\n  int cbare() const { return get(); }\n  int operator+(int x){ return 50 + v + x; }\n  int operator+(int x) const { return 60 + v + x; }\n  int operator()(int x){ return 70 + v + x; }\n  int operator()(int x) const { return 80 + v + x; }\n  static int sf(){ return 90; }\n};\nstruct B {\n  int b;\n  B(int x):b(x){}\n  virtual int f(){ return 100 + b; }\n  virtual int f() const { return 200 + b; }\n};\nstruct D : B {\n  D(int x):B(x){}\n  int f() override { return 300 + b; }\n  int f() const override { return 400 + b; }\n};\nstruct E {\n  int e;\n  E(int x):e(x){}\n  int g(int y);\n  int g(int y) const;\n};\nint E::g(int y){ return 500 + e + y; }\nint E::g(int y) const { return 600 + e + y; }\nstruct F {\n  int h;\n  F(int x):h(x){}\n  virtual int k();\n  virtual int k() const;\n};\nint F::k(){ return 700 + h; }\nint F::k() const { return 800 + h; }\nint main(){\n  A a(3); const A& ca=a; const A cb(4); A& ra=a;\n  printf(\"a %d %d %d %d\\n\", a.get(), ca.get(), cb.get(), ra.get());\n  printf(\"b %d %d %d %d\\n\", a.bare(), ca.cbare(), a.add(1), ca.add(1));\n  printf(\"c %d %d %d %d\\n\", a.operator+(2), ca.operator+(2), a(2), ca(2));\n  E e(5); const E& ce=e;\n  printf(\"d %d %d\\n\", e.g(1), ce.g(1));\n  D d(7); B& b=d; const B& cbd=d; B b0(2); const B& cb0=b0;\n  printf(\"e %d %d %d %d %d\\n\", d.f(), b.f(), cbd.f(), b0.f(), cb0.f());\n  F f(8); const F& cf=f;\n  printf(\"f %d %d\\n\", f.k(), cf.k());\n  printf(\"g %d %d %d\\n\", a.sf(), ca.sf(), A::sf());\n  return 0;\n}\n"
