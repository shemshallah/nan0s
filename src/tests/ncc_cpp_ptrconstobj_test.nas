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
.str "extern \"C\" int printf(const char*,...);\nint gx = 5;\nint gy = 7;\nint* const gp = &gx;\nint apply(int* const p){ *p = *p + 10; return *p; }\nint read_const_ref(int* const& r){ return *r; }\nint main(){\n  int x = 3;\n  int y = 4;\n  int* const p = &x;\n  *p = 8;\n  int* q = p;\n  q = &y;\n  int* const& r = p;\n  const int* cp = &x;\n  cp = &y;\n  printf(\"a %d %d %d %d\\n\", *p, *q, *r, *cp);\n  printf(\"b %d %d\\n\", apply(&x), *gp);\n  *gp = 11;\n  printf(\"c %d %d\\n\", gx, gy);\n  printf(\"d %d\\n\", read_const_ref(p));\n  int* const* cpp = &p;\n  printf(\"e %d\\n\", **cpp);\n  const int* const cp2 = &x;\n  printf(\"f %d\\n\", *cp2);\n  return 0;\n}\n"
