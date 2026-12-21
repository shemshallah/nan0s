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
.str "extern \"C\" int printf(const char*,...);\nstruct X { int v; X():v(0){} operator int(){ return v; } };\nint operator+(const X& a, int y){ return 500 + a.v + y; }\nint operator-(int y, const X& a){ return 600 + y + a.v; }\nstruct M { int v; M():v(0){} operator int(){ return v; } int operator+(int y){ return 100 + v + y; } int operator-(int y){ return 200 + v + y; } };\nstruct Y { int v; Y():v(0){} operator int(){ return v; } };\nint operator-(const Y& a, const Y& b){ return 600 + a.v * 10 + b.v; }\nstruct A { int v; A():v(0){} operator int(){ return v; } };\nstruct D { double d; D():d(0.0){} operator double(){ return d; } };\nstruct L { long long l; L():l(0){} operator long long(){ return l; } };\nstruct B { int x; B():x(0){} operator int(){ return x > 0; } };\nstruct Q { int q; Q(int a):q(a){} };\nint operator&&(const Q& a, const Q& b){ return 700 + a.q * 10 + b.q; }\nint main(){\n  X x; x.v = 4;\n  printf(\"a %d %d\\n\", x + 3, 7 - x);\n  M m; m.v = 5;\n  printf(\"b %d %d\\n\", m + 3, m - 3);\n  Y y1; Y y2; y1.v = 2; y2.v = 7;\n  printf(\"c %d %d\\n\", y1 - y2, y1 * y2);\n  A a; a.v = 7;\n  printf(\"d %d %d %d %d\\n\", a + 3, 3 + a, a + a, a * 2);\n  D d; d.d = 2.5;\n  printf(\"e %d %d\\n\", (int)(d + 1.5), (int)(1.0 + d));\n  L l; l.l = 9;\n  printf(\"f %lld\\n\", l + 4);\n  int z = 10; z += a; printf(\"g %d\\n\", z);\n  int z2 = 10; z2 *= a; printf(\"h %d\\n\", z2);\n  B b0; B b1; b1.x = 5;\n  int c = 0; if (b0 && 1) c = 1;\n  printf(\"i %d %d %d\\n\", c, (b1 && 1), (b1 || 0));\n  Q q1(3); Q q2(4);\n  printf(\"j %d\\n\", q1 && q2);\n  return 0;\n}\n"
