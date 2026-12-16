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
.str "extern \"C\" int printf(const char*,...);\nclass C {\npublic:\n  int x;\n  C(): x(10) {}\n  int add(int a){ return x + a; }\n  int get(){ return x; }\n};\nint (C::*gp)(int) = &C::add;\nint apply(C& c, int (C::*pm)(int), int k){ return (c.*pm)(k); }\nint main(){\n  C c;\n  int (C::*p)(int) = &C::add;\n  int (C::*q)() = &C::get;\n  C* cp = &c;\n  printf(\"%d %d %d\\n\", (c.*p)(5), (cp->*p)(7), apply(c, p, 9));\n  c.x = 20;\n  printf(\"%d %d %d\\n\", (c.*p)(1), (c.*q)(), (c.*gp)(2));\n  C* hp = &c;\n  int (C::*r)(int) = p;\n  printf(\"%d\\n\", (hp->*r)(3));\n  return 0;\n}\n"
