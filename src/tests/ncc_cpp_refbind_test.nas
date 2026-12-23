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
.str "extern \"C\" int printf(const char*,...);\nint pick(int& x){ return 1; }\nint pick(const int& x){ return 2; }\nint pick(int&& x){ return 3; }\nstruct C { int v; C(int x):v(x){} };\nint cpick(C& c){ return 1; }\nint cpick(const C& c){ return 2; }\nint cpick(C&& c){ return 3; }\nvoid bump(int& x){ x = x + 10; }\nint show(const int& x){ return x; }\nint takeR(int&& x){ return x + 5; }\nstruct H { int v; H(int& x):v(x){ x = x + 1; } };\nstruct K { int v; K(const int& x):v(x + 2){} };\nstruct CR { int v; CR(const int& r):v(r + 10){} };\nstruct X {\n  int t;\n  X(int& r):t(1){}\n  X(const int& r):t(2){}\n  X(int&& r):t(3){}\n};\nstruct M {\n  int pick(int& x){ return 1; }\n  int pick(const int& x){ return 2; }\n  int pick(int&& x){ return 3; }\n};\nstruct I { int v; I(int&& r):v(r){} };\nint mix(int& a, int b){ return 10 + a + b; }\nint mix(const int& a, int b){ return 20 + a + b; }\nint main(){\n  const int& a = 7;\n  const int& b = 3.5;\n  int x = 5;\n  const int& c = x;\n  const double& d = 4;\n  printf(\"a %d %d %d %g\\n\", a, b, c, d);\n  bump(x);\n  int& lr = x;\n  lr = lr + 1;\n  printf(\"l %d %d %d\\n\", x, show(9), takeR(4));\n  int&& rr = 8;\n  double dv = 2.5;\n  int&& rconv = dv;\n  const int&& crr = 6;\n  printf(\"r %d %d %d %d\\n\", rr, rconv, crr, takeR(static_cast<int&&>(x)));\n  printf(\"p %d %d %d\\n\", pick(x), pick(7), pick(static_cast<int&&>(x)));\n  M m;\n  printf(\"m %d %d %d\\n\", m.pick(x), m.pick(7), m.pick(static_cast<int&&>(x)));\n  H h(x);\n  K k(7);\n  CR cr(5);\n  I i(7);\n  printf(\"h %d %d %d %d %d\\n\", h.v, x, k.v, cr.v, i.v);\n  X x1(x);\n  X x2(7);\n  X x3(static_cast<int&&>(x));\n  printf(\"x %d %d %d\\n\", x1.t, x2.t, x3.t);\n  X y1 = x;\n  X y2 = 7;\n  printf(\"y %d %d\\n\", y1.t, y2.t);\n  C c1(5);\n  const C& cc = c1;\n  printf(\"c %d %d %d %d\\n\", cpick(c1), cpick(C(7)), cpick(static_cast<C&&>(c1)), cpick(cc));\n  const int cx = 5;\n  const int& crx = cx;\n  printf(\"q %d %d %d\\n\", pick(cx), pick(crx), show(cx));\n  printf(\"mix %d %d\\n\", mix(x, 2), mix(7, 3));\n  return 0;\n}\n"
