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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  int v;\n  C(int a):v(a){}\n};\nC& operator++(C& o){ o.v = o.v + 1; return o; }\nC operator++(C& o, int d){ C old(o.v); o.v = o.v + 1; return old; }\nC& operator--(C& o){ o.v = o.v - 1; return o; }\nC operator--(C& o, int d){ C old(o.v); o.v = o.v - 1; return old; }\nC& operator+=(C& o, int y){ o.v = o.v + y; return o; }\nC& operator-=(C& o, float y){ o.v = o.v - (int)y; return o; }\nC& operator*=(C& o, int y);\nC& operator*=(C& o, int y){ o.v = o.v * y; return o; }\nstruct F {\n  int v;\n  F(int a):v(a){}\n  friend F& operator+=(F& o, int y){ o.v = o.v + y * 2; return o; }\n  friend F& operator/=(F& o, int y);\n};\nF& operator/=(F& o, int y){ o.v = o.v / y; return o; }\nint main(){\n  C c(5);\n  ++c;\n  printf(\"a %d\\n\", c.v);\n  int x = (c++).v;\n  printf(\"b %d %d\\n\", c.v, x);\n  --c;\n  int y = (c--).v;\n  printf(\"c %d %d\\n\", c.v, y);\n  c += 4;\n  printf(\"d %d\\n\", c.v);\n  float f = 2.0f;\n  c -= f;\n  printf(\"e %d\\n\", c.v);\n  int z = (c *= 3).v;\n  printf(\"f %d %d\\n\", c.v, z);\n  F ff(10);\n  ff += 3;\n  printf(\"g %d\\n\", ff.v);\n  ff /= 4;\n  printf(\"h %d\\n\", ff.v);\n  return 0;\n}\n"
