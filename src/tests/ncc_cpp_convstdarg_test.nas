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
.str "extern \"C\" int printf(const char*,...);\nstruct I { int v; I(int x):v(x){} };\nstruct L { long long v; L(long long x):v(x){} };\nstruct D { double v; D(double x):v(x){} };\nstruct Ch { char v; Ch(char x):v(x){} };\nstruct P { int *p; P(int *x):p(x){} };\nstruct O { int k; O(int x):k(x){} O(double x):k((int)x + 100){} };\nstruct RefD { int v; RefD(int x):v(x){ printf(\"c %d\\n\", v); } ~RefD(){ printf(\"d %d\\n\", v); } };\nvoid takeRef(const RefD& r){ printf(\"t %d\\n\", r.v); }\nint main(){\n  I i = 7.5;\n  printf(\"a %d\\n\", i.v);\n  const I& ri = 8.9;\n  printf(\"b %d\\n\", ri.v);\n  L l = 7;\n  printf(\"c %lld\\n\", l.v);\n  L l2 = 7.9;\n  printf(\"d %lld\\n\", l2.v);\n  const L& rl = 5;\n  printf(\"e %lld\\n\", rl.v);\n  D d = 7;\n  printf(\"f %g\\n\", d.v);\n  const D& rd = 5;\n  printf(\"g %g\\n\", rd.v);\n  Ch ch = 65;\n  printf(\"h %d\\n\", ch.v);\n  int z = 3; P p = &z;\n  printf(\"i %d\\n\", *p.p);\n  O o1 = 7.5; O o2 = 7;\n  printf(\"j %d %d\\n\", o1.k, o2.k);\n  const RefD& rr = 12.7;\n  printf(\"k %d\\n\", rr.v);\n  takeRef(9.2);\n  printf(\"end\\n\");\n  return 0;\n}\n"
