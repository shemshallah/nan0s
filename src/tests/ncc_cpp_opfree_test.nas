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
.str "extern \"C\" int printf(const char*,...);\nint logv = 0;\nstruct R {\n  int v;\n  R(int a):v(a){}\n  ~R(){ logv = logv * 10 + v; }\n};\nstruct V {\n  int x;\n  V(int a):x(a){}\n  int get(){ return x; }\n};\nint operator+(const V& a, int y){ return a.x + y + 100; }\nint operator+(int y, const V& a){ return y + a.x + 200; }\nint operator-(V a, V b){ return a.x - b.x + 50; }\nint operator-(const V& a){ return 300 + a.x; }\nint operator*(const V& a, int y);\nint operator*(const V& a, int y){ return a.x * y; }\nint operator==(const V& a, const V& b){ return 40 + (a.x == b.x); }\nint operator!=(const V& a, int y){ return 50 + (a.x != y); }\nint operator!(const V& a){ return 60 + a.x; }\nint operator~(const V& a){ return 70 + a.x; }\nstruct U {\n  int x;\n  U(int a):x(a){}\n};\nint operator+(const U& a, int y){ return 10 + a.x + y; }\nint operator+(const U& a, float y){ return 20 + a.x + (int)y; }\nstruct M {\n  int x;\n  M(int a):x(a){}\n  int operator+(int y){ return 100 + x + y; }\n};\nint operator+(int y, const M& m){ return 200 + y + m.x; }\nstruct W {\n  int x;\n  W(int a):x(a){}\n};\nR operator+(const W& a, int y){ return R(a.x + y); }\nstruct F {\nprivate:\n  int x;\npublic:\n  F(int a):x(a){}\n  friend int operator-(const F& a, int y){ return a.x - y + 500; }\n  friend int operator*(const F& a, int y);\n};\nint operator*(const F& a, int y){ return a.x * y; }\nint main(){\n  V v(5);\n  V w(2);\n  printf(\"a %d %d\\n\", v + 3, 4 + v);\n  printf(\"b %d %d\\n\", v - w, -v);\n  printf(\"c %d %d %d %d\\n\", v * 4, v == w, v != 5, !v);\n  printf(\"d %d %d\\n\", ~v, v + 2 + 1);\n  U u(5);\n  float f = 3.0f;\n  printf(\"u %d %d %d\\n\", u + 2, u + 2.0f, u + f);\n  M m(7);\n  printf(\"m %d %d\\n\", m + 3, 4 + m);\n  logv = 0;\n  W ww(8);\n  int q = (ww + 4).v;\n  printf(\"r %d %d\\n\", q, logv);\n  F ff(9);\n  printf(\"f %d %d\\n\", ff - 2, ff * 3);\n  return 0;\n}\n"
