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
.str "extern \"C\" int printf(const char*,...);\nint logv = 0;\nstruct C {\n  int v;\n  C(int a):v(a){}\n  C& operator++();\n  C& operator--(){ v = v - 1; return *this; }\n  C operator++(int d){ C old(v); v = v + 1; return old; }\n  C operator--(int d){ C old(v); v = v - 1; return old; }\n};\nC& C::operator++(){ v = v + 1; return *this; }\nstruct D : C { D(int a):C(a){} };\nstruct S {\n  int x;\n  S(int a):x(a){}\n  int& operator*(){ return x; }\n  int operator*(int y){ return 100 + x + y; }\n};\nstruct P {\n  int v;\n  P(int a):v(a){}\n  ~P(){ logv = logv * 10 + v; }\n  P operator++(int d){ P old(v); v = v + 1; return old; }\n};\nint main(){\n  C c(5);\n  ++c;\n  printf(\"a %d\\n\", c.v);\n  c++;\n  printf(\"b %d\\n\", c.v);\n  int x = (c++).v;\n  printf(\"c %d %d\\n\", c.v, x);\n  int y = (--c).v;\n  printf(\"d %d %d\\n\", c.v, y);\n  int z = (c--).v;\n  printf(\"e %d %d\\n\", c.v, z);\n  C& r = ++c;\n  printf(\"f %d %d\\n\", c.v, r.v);\n  D dd(10);\n  ++dd; dd++;\n  printf(\"der %d\\n\", dd.v);\n  S s(7);\n  *s = 9;\n  printf(\"u %d %d\\n\", *s, s * 2);\n  int i = 1;\n  i++; ++i; i--; --i;\n  printf(\"scalar %d\\n\", i);\n  P p(4);\n  logv = 0;\n  int q = (p++).v;\n  printf(\"tmp %d %d %d\\n\", p.v, q, logv);\n  return 0;\n}\n"
