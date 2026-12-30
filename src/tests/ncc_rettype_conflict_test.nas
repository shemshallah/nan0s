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
.str "extern \"C\" int printf(const char*,...);\ntypedef int I;\ntypedef int *IP;\nint gi = 3;\nconst int ci = 4;\nstruct S { int x; };\nstruct C {\n  const int *cm();\n  int mo(int x) { return x + 10; }\n  double mo(double x) { return x * 2; }\n  static int sm();\n};\nstruct D { int m(); };\nI tf();\nint tf(){ return 1; }\nIP tp();\nint *tp(){ return &gi; }\nconst int *tcp();\nconst int *tcp(){ return &ci; }\nS ts();\nstruct S ts(){ struct S s; s.x = 2; return s; }\nint fo(int x){ return x; }\ndouble fo(double x){ return x; }\nconst int *C::cm(){ return &ci; }\nint C::sm(){ return 7; }\nint D::m(){ return 8; }\nint main(){\n  C c; D d;\n  printf(\"a %d %d %d %d\\n\", tf(), *tp(), *tcp(), ts().x);\n  printf(\"b %d %d %d %d\\n\", fo(2), (int)fo(2.5), c.mo(3), (int)c.mo(2.5));\n  printf(\"c %d %d %d\\n\", *c.cm(), C::sm(), d.m());\n  return 0;\n}\n"
