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
.str "extern \"C\" int printf(const char*,...);\nint g(int x){ return x + 1; }\nint h(int x){ return x + 10; }\ntypedef int (*const *PCFP)(int);\nint apply(int (*const *pp)(int)){ return (**pp)(5); }\nint main(){\n  int (*p)(int) = &g;\n  int (*const *pp)(int) = &p;\n  printf(\"a %d %d\\n\", (**pp)(2), (*pp) == p);\n  int (**const qq)(int) = &p;\n  printf(\"b %d\\n\", (**qq)(3));\n  int (*const *const both)(int) = &p;\n  printf(\"c %d\\n\", (**both)(4));\n  PCFP alias = pp;\n  printf(\"d %d\\n\", (**alias)(2));\n  int (*const *cp)(int) = static_cast<int (*const *)(int)>(pp);\n  printf(\"e %d\\n\", (**cp)(3));\n  printf(\"f %d\\n\", apply(pp));\n  int (**mp)(int) = &p;\n  *mp = &h;\n  printf(\"g %d %d\\n\", p(2), (**pp)(3));\n  int (**const cur)(int) = &p;\n  printf(\"h %d\\n\", (**cur)(4));\n  return 0;\n}\n"
