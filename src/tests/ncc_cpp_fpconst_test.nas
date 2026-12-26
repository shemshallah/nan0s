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
.str "extern \"C\" int printf(const char*,...);\nint g(int x){ return x + 1; }\nint (*const gp)(int) = &g;\nint apply(int (*const cb)(int), int x){ return cb(x) + 10; }\nstruct C {\n  int v;\n  C():v(3){}\n  int f() const { return v + 20; }\n};\nint main(){\n  int (*const p)(int) = &g;\n  printf(\"a %d %d\\n\", p(2), p == &g);\n  printf(\"b %d %d\\n\", gp(3), apply(&g,4));\n  C c;\n  int (C::*const mp)() const = &C::f;\n  printf(\"c %d\\n\", (c.*mp)());\n  int (*q)(int) = p;\n  int (*r)(int) = static_cast<int (*const)(int)>(q);\n  printf(\"d %d\\n\", r(5));\n  int (*const& rp)(int) = q;\n  printf(\"e %d\\n\", rp(6));\n  return 0;\n}\n"
