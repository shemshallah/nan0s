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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  int x;\n  C(int v);\n  C();\n  ~C();\n  int f();\n  int f(int y);\n  int cf() const;\n  static int sf(int y);\n  operator int();\n  operator double() const;\n};\nC::C(int v){ x = v; }\nC::C(){ x = 7; }\nC::~C(){}\nint C::f(){ return 1; }\nint C::f(int y){ return y + 2; }\nint C::cf() const { return x + 3; }\nint C::sf(int y){ return y * 2; }\nC::operator int(){ return x; }\nC::operator double() const { return (double)x + 0.5; }\nint main(){\n  C a(5); C b;\n  const C &cc = a;\n  printf(\"a %d %d %d %d\\n\", a.f(), a.f(3), a.cf(), C::sf(4));\n  printf(\"b %d %d %d\\n\", (int)a, (int)cc, b.x);\n  double d = (double)a;\n  printf(\"c %d\\n\", (int)d);\n  return 0;\n}\n"
