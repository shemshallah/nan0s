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
.str "extern \"C\" int printf(const char*,...);\ntypedef int (*FN)(int);\nint g(int x){ return x + 1; }\nint gd(double x){ return (int)x; }\nint h(FN cb, int x){ return cb(x) + 10; }\nint f_over(int (**pp)(int)){ return 100 + (**pp)(2); }\nint f_over(int (**pp)(double)){ return 200; }\nint main(){\n  int (*p)(int) = &g;\n  int (**pp)(int) = &p;\n  FN a = &g;\n  printf(\"a %d %d %d\\n\", p(2), (*pp)(3), (**pp)(4));\n  printf(\"b %d %d\\n\", pp == &p, (**pp)(5));\n  int (*fp)(FN,int) = &h;\n  int (*fp2)(int (*)(int),int) = &h;\n  printf(\"c %d %d\\n\", fp(a,2), fp2(a,3));\n  int (*fpc)(int (*)(int),int) = static_cast<int (*)(int (*)(int),int)>(&h);\n  printf(\"d %d\\n\", fpc(a,4));\n  int (*r)(int) = &g;\n  int (*&rp)(int) = r;\n  printf(\"e %d\\n\", (*rp)(6));\n  int (**&rpp)(int) = pp;\n  printf(\"f %d\\n\", (**rpp)(7));\n  int (*&rcast)(int) = const_cast<int (*&)(int)>(r);\n  printf(\"g %d\\n\", (*rcast)(8));\n  int (*dp)(double) = &gd;\n  int (**dpp)(double) = &dp;\n  printf(\"h %d %d\\n\", f_over(pp), f_over(dpp));\n  return 0;\n}\n"
