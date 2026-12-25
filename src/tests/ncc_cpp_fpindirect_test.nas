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
.str "extern \"C\" int printf(const char*,...);\ntypedef int (*FN)(int);\nint g(int x){ return x + 1; }\nint h1(int x){ return x + 100; }\nint h(FN cb){ return cb(2) + 10; }\nint h2(int (*cb)(int), int x){ return cb(x) + 20; }\nint call_ref(int (*&rp)(int)){ return rp(3); }\nint main(){\n  int (*p)(int) = &g;\n  int (*&r)(int) = p;\n  printf(\"a %d %d\\n\", r(2), call_ref(p));\n  r(3);\n  printf(\"b %d %d\\n\", r(4), (*r)(5));\n  int (*fp)(FN) = &h;\n  printf(\"c %d %d\\n\", fp(&g), fp(p));\n  int (*fp2)(int (*)(int),int) = &h2;\n  printf(\"d %d %d\\n\", fp2(&g,4), fp2(p,5));\n  r = &h1;\n  printf(\"e %d %d\\n\", r(2), p(2));\n  int (**pp)(int) = &p;\n  int (**&rr)(int) = pp;\n  printf(\"f %d\\n\", (**rr)(6));\n  return 0;\n}\n"
