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
.str "extern \"C\" int printf(const char*,...);\nint inc(int x){ return x + 1; }\nint dbl(double x){ return (int)(x * 2.0); }\nint f1(int (*p)(int)){ return 100 + p(5); }\nint f1(int (*p)(double)){ return 200 + p(5.0); }\nint f2(int (*p)(double)){ return 300 + p(2.0); }\nint f2(int (*p)(int)){ return 400 + p(2); }\nint h1(int (*p)(int), int y){ return 1000 + p(y); }\nint h1(int (*p)(double), int y){ return 2000 + p(y); }\nint call(int (*p)(int), int x){ return p(x); }\ntypedef int (*IntFn)(int);\nint apply(IntFn p, int x){ return p(x); }\nint (*pick())(int){ return &inc; }\nint main(){\n  int (*p)(int) = &inc;\n  int (*q)(int) = p;\n  int (*r)(int) = reinterpret_cast<int (*)(int)>(&dbl);\n  int (*s)(int) = (int (*)(int))&dbl;\n  int (*n)(int) = 0;\n  long bits = reinterpret_cast<long>(&inc);\n  printf(\"a %d %d %d %d\\n\", f1(&inc), f1(&dbl), f2(&inc), f2(&dbl));\n  printf(\"b %d %d\\n\", h1(&inc, 3), h1(&dbl, 3));\n  printf(\"c %d %d %d\\n\", call(&inc, 4), apply(&inc, 4), pick()(4));\n  printf(\"d %d %d %d %d\\n\", p ? 1 : 0, q ? 1 : 0, r ? 1 : 0, s ? 1 : 0);\n  printf(\"e %d %d %d\\n\", bits != 0, n ? 1 : 0, p(10));\n  return 0;\n}\n"
