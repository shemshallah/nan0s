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
.str "extern \"C\" int printf(const char*,...);\nstruct X { int v; int w; X():v(5),w(9){} operator int&(){ return w; } };\nvoid inc(int& r){ r = r + 3; }\nint& getref(X& x){ return x; }\nstruct T {\n  void add(int& r){ r = r + 6; }\n  int& get(X& x){ return x; }\n};\nstruct Y { int& r; Y(X& x):r(x){} };\nX gx;\nint& gr = gx;\nint main(){\n  X x;\n  int& r = x; r = 3;\n  printf(\"a %d %d %d\\n\", x.v, x.w, r);\n  X y; inc(y);\n  printf(\"b %d %d\\n\", y.v, y.w);\n  X z; int& r2 = getref(z); r2 = 4;\n  printf(\"c %d %d %d\\n\", z.v, z.w, r2);\n  X q; T t; t.add(q);\n  printf(\"d %d %d\\n\", q.v, q.w);\n  int plain = 2; t.add(plain);\n  printf(\"m %d\\n\", plain);\n  X c; Y yy(c); yy.r = 4;\n  printf(\"y %d %d\\n\", c.v, c.w);\n  int val = x; double dv = x;\n  printf(\"e %d %d\\n\", val, (int)dv);\n  gr = 7;\n  printf(\"g %d %d\\n\", gx.v, gx.w);\n  return 0;\n}\n"
