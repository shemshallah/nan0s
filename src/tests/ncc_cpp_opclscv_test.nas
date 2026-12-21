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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int v; B(int a):v(a){} };\nstruct A { int a; A(int x):a(x){} operator B(){ return B(a+10); } };\nstruct V { int x; V(int a):x(a){} };\nint operator+(const V& v, const B& b){ return 100 + v.x + b.v; }\nint operator*(const V& v, B b){ return 200 + v.x + b.v; }\nstruct S { int s; S(int x):s(x){} };\nint operator-(const V& v, const S& s){ return 300 + v.x + s.s; }\nint operator/(const V& v, S s){ return 400 + v.x + s.s; }\nstruct W {\n  int w; W(int a):w(a){}\n  int operator+(const S& s){ return 500 + w + s.s; }\n  int operator*(S s){ return 600 + w + s.s; }\n  int operator-(const B& b){ return 700 + w + b.v; }\n  int operator/(B b){ return 800 + w + b.v; }\n};\nstruct CA {\n  int x; CA(int a):x(a){}\n  CA& operator+=(const S& s){ x = x + s.s; return *this; }\n  CA& operator*=(S s){ x = x * s.s; return *this; }\n};\nstruct FCA { int x; FCA(int a):x(a){} };\nFCA& operator+=(FCA& a, const S& s){ a.x = a.x + s.s; return a; }\nFCA& operator*=(FCA& a, S s){ a.x = a.x * s.s; return a; }\nstruct CW { int w; CW(int a):w(a){} CW& operator+=(const B& b){ w = w + b.v; return *this; } };\nstruct FCW { int x; FCW(int a):x(a){} };\nFCW& operator+=(FCW& a, const B& b){ a.x = a.x + b.v; return a; }\nint main(){\n  V v(5); A a(3); W w(2);\n  printf(\"a %d %d\\n\", v + a, v * a);\n  printf(\"b %d %d\\n\", v - 7, v / 8);\n  printf(\"c %d %d %d %d\\n\", w + 4, w * 6, w - a, w / a);\n  CA ca(10); ca += 4; ca *= 2; printf(\"d %d\\n\", ca.x);\n  FCA fa(5); fa += 3; fa *= 4; printf(\"e %d\\n\", fa.x);\n  CW cw(5); cw += a; printf(\"f %d\\n\", cw.w);\n  FCW fcw(7); fcw += a; printf(\"g %d\\n\", fcw.x);\n  return 0;\n}\n"
