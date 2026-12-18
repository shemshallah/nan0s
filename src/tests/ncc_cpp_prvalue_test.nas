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
.str "extern \"C\" int printf(const char*,...);\nclass C {\npublic:\n  int v;\n  C(int x): v(x) {}\n  C(): v(7) {}\n  int f() & { return v + 10; }\n  int f() && { return v + 20; }\n  int g(int d) & { return v + d; }\n  int g(int d) && { return v + d + 100; }\n};\nC make(int x) { return C(x); }\nstruct Inner {\n  int x;\n  int h() & { return x + 1; }\n  int h() && { return x + 2; }\n};\nstruct Outer {\n  Inner i;\n  int y;\n  Outer(): y(0) {}\n};\nOuter makeo(int x) { Outer o; o.i.x = x; return o; }\nint main() {\n  C c(5);\n  printf(\"%d %d %d\\n\", c.f(), C(8).f(), C().f());\n  printf(\"%d %d\\n\", c.g(1), C(9).g(1));\n  printf(\"%d\\n\", make(3).f());\n  printf(\"%d\\n\", C(C(2).f()).f());\n  printf(\"%d\\n\", makeo(4).i.h());\n  Outer o; o.i.x = 6;\n  Outer* p = &o;\n  printf(\"%d %d %d\\n\", o.i.h(), std::move(o).i.h(), static_cast<Outer&&>(o).i.h());\n  printf(\"%d\\n\", p->i.h());\n  C&& r = std::move(c);\n  printf(\"%d %d\\n\", r.f(), r.g(2));\n  return 0;\n}\n"
