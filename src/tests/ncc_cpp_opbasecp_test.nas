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
.str "extern \"C\" int printf(const char*,...);\nstruct Mix { int m; Mix(int a):m(a){} };\nstruct Base { int b; Base(int a):b(a){} };\nstruct D : Mix, Base { int d; D(int a):Mix(a+100),Base(a),d(a){} };\nBase& operator+=(Base& x, double y){ x.b = x.b + (int)(y * 2); return x; }\nBase& operator-=(Base& x, long long y){ x.b = x.b - (int)y; return x; }\nBase operator++(Base& x, int z){ Base old(x.b); x.b = x.b + 1; return old; }\nBase operator--(Base& x, int z){ Base old(x.b); x.b = x.b - 1; return old; }\nstruct MB {\n  int b;\n  MB(int a):b(a){}\n  MB& operator+=(double y){ b = b + (int)(y * 2); return *this; }\n  MB operator++(int z){ MB old(b); b = b + 1; return old; }\n};\nstruct MD : MB { int m; MD(int a):MB(a),m(a+10){} };\nD gd(7);\nint main(){\n  D d(7);\n  d += 2.5;\n  printf(\"a %d %d %d\\n\", d.m, d.b, d.d);\n  d -= 3LL;\n  printf(\"b %d\\n\", d.b);\n  int x = (d++).b;\n  printf(\"c %d %d\\n\", d.b, x);\n  int y = (d--).b;\n  printf(\"d %d %d\\n\", d.b, y);\n  Base& rb = d;\n  rb += 1.5;\n  printf(\"e %d %d\\n\", d.b, rb.b);\n  D& rd = d;\n  int r = (rd++).b;\n  printf(\"i %d %d\\n\", d.b, r);\n  gd += 1.5;\n  int h = (gd++).b;\n  printf(\"h %d %d %d\\n\", gd.b, gd.m, h);\n  Base bb(5);\n  bb += 1.5;\n  bb -= 2LL;\n  int z = (bb++).b;\n  printf(\"f %d %d\\n\", bb.b, z);\n  MD md(3);\n  md += 2.5;\n  int w = (md++).b;\n  printf(\"g %d %d %d\\n\", md.b, md.m, w);\n  return 0;\n}\n"
