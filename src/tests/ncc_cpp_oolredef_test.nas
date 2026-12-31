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
.str "extern \"C\" int printf(const char*,...);\nint gd = 0;\nstruct C {\n  int x;\n  C();\n  C(int v);\n  ~C();\n  int f();\n  int f(int y);\n  int cf() const;\n  static int sf();\n  operator int();\n};\nC::C() { x = 1; }\nC::C(int v) { x = v; }\nC::~C() { gd = gd + 1; }\nint C::f() { return x + 10; }\nint C::f(int y) { return x + y; }\nint C::cf() const { return x * 2; }\nint C::sf() { return 7; }\nC::operator int() { return x + 100; }\nstruct I { int g() { return 9; } };\nint main() {\n  C a;\n  C b(5);\n  const C cc(3);\n  I i;\n  int r1 = a.f();\n  int r2 = b.f(4);\n  int r3 = cc.cf();\n  int r4 = C::sf();\n  int r5 = (int)b;\n  int r6 = i.g();\n  printf(\"%d %d %d %d %d %d\\n\", r1, r2, r3, r4, r5, r6);\n  return 0;\n}\n"
