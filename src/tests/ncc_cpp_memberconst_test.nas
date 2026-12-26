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
.str "extern \"C\" int printf(const char*,...);\nint gv = 21;\nstruct B {\n  const int b;\n  int* const p;\n  B(int x, int* q):b(x),p(q){}\n  int read() const { return b; }\n};\nstruct D : B {\n  D(int x, int* q):B(x,q){}\n};\nstruct S {\n  const int v;\n  int* const p;\n  S(int x, int* q):v(x),p(q){}\n  int read() const { return v + 1; }\n  void bump(){ *p = *p + 1; }\n};\nstruct T {\n  static int* const sp;\n};\nint* const T::sp = &gv;\nint main(){\n  int x = 5;\n  S s(3, &x);\n  printf(\"a %d %d %d %d\\n\", s.v, *s.p, s.read(), s.p == &x);\n  s.bump();\n  *s.p = 9;\n  S* ps = &s;\n  printf(\"b %d %d %d\\n\", *s.p, *ps->p, x);\n  int y = 7;\n  D d(4, &y);\n  printf(\"c %d %d %d\\n\", d.b, *d.p, d.read());\n  *d.p = 12;\n  printf(\"d %d\\n\", y);\n  printf(\"e %d %d\\n\", *T::sp, *T::sp);\n  return 0;\n}\n"
