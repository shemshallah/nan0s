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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  int x;\n  C();\n  C(int v);\n  ~C();\n  int f();\n  int f(int y);\n  int cf() const;\n  static int sf();\n  operator int();\n};\nstruct R { int g() &; int g() &&; };\nstruct I {\n  int a() { return 1; }\n  int a(int y) { return y + 2; }\n  int a() const { return 3; }\n};\nC::C(){ x = 1; }\nC::C(int v){ x = v; }\nC::~C(){}\nint C::f(){ return x + 10; }\nint C::f(int y){ return x + y; }\nint C::cf() const { return x * 2; }\nint C::sf(){ return 7; }\nC::operator int(){ return x + 100; }\nint R::g() & { return 3; }\nint R::g() && { return 4; }\nint main(){\n  C a; C b(5); const C cc(3); R r; I i; const I ci = i;\n  printf(\"%d %d %d %d %d %d %d %d %d\\n\", a.f(), b.f(4), cc.cf(), C::sf(), (int)b, r.g(), i.a(), i.a(4), ci.a());\n  return 0;\n}\n"
