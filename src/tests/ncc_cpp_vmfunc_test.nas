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
.str "extern \"C\" int printf(const char*,...);\nclass Base {\npublic:\n  int x;\n  Base(): x(1) {}\n  virtual int val(){ return 10; }\n  virtual int add(int k){ return x + k; }\n  int plain(int k){ return x + k + 100; }\n};\nclass Derived : public Base {\npublic:\n  int y;\n  Derived(): y(2) {}\n  int val() override { return 20; }\n  int add(int k) override { return x + y + k; }\n};\nclass Deep : public Derived {\npublic:\n  int z;\n  Deep(): z(3) {}\n  int val() override { return 30; }\n  int add(int k) override { return x + y + z + k; }\n};\nclass Pad {\npublic:\n  int pad;\n  Pad(): pad(9) {}\n};\nclass Poly : public Pad {\npublic:\n  int pval;\n  Poly(): pval(4) {}\n  virtual int get(){ return pval; }\n  virtual int sum(int k){ return pad + pval + k; }\n};\nclass Poly2 : public Poly {\npublic:\n  int q;\n  Poly2(): q(5) {}\n  int get() override { return q; }\n  int sum(int k) override { return pad + pval + q + k; }\n};\nint callit(Base& b, int (Base::*pm)(int), int k){ return (b.*pm)(k); }\nint main(){\n  Base b; Derived d; Deep e;\n  int (Base::*pa)(int) = &Base::add;\n  int (Base::*pv)() = &Base::val;\n  int (Base::*pp)(int) = &Base::plain;\n  Base* pb = &d; Base* pe = &e;\n  printf(\"%d %d %d\\n\", (b.*pa)(5), (pb->*pa)(5), (pe->*pa)(5));\n  printf(\"%d %d %d\\n\", (b.*pv)(), (pb->*pv)(), (pe->*pv)());\n  printf(\"%d %d\\n\", (pe->*pa)(7), (pe->*pp)(1));\n  printf(\"%d %d\\n\", callit(b, pa, 2), callit(e, pa, 2));\n  printf(\"%d %d\\n\", (pe->*pp)(4), callit(e, pp, 4));\n  printf(\"%d\\n\", (pe->*pa)((pb->*pv)() + 1));\n  int (Base::*dyn)(int) = &Base::add;\n  printf(\"%d \", (pe->*dyn)(1));\n  dyn = &Base::plain;\n  printf(\"%d\\n\", (pe->*dyn)(1));\n  Poly2 p2; Poly* py = &p2;\n  int (Poly::*pg)() = &Poly::get;\n  int (Poly::*ps)(int) = &Poly::sum;\n  printf(\"%d %d\\n\", (py->*pg)(), (py->*ps)(1));\n  return 0;\n}\n"
