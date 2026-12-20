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
.str "extern \"C\" int printf(const char*,...);\nint logv = 0;\nstruct R {\n  int v;\n  R(int x):v(x){}\n  ~R(){ logv = logv * 10 + v; }\n  int get(){ return v; }\n};\nstruct W {\n  int x;\n  W(int a):x(a){}\n  R operator-(){ return R(x + 10); }\n};\nstruct V {\n  int x;\n  V(int a):x(a){}\n  int operator+(){ return 10 + x; }\n  int operator+(int y){ return 20 + x + y; }\n  int operator+(float y){ return 30 + x + (int)y; }\n  int operator-();\n  int operator-(int y);\n  int operator!(){ return 50 + x; }\n  int operator~(){ return 60 + x; }\n};\nint V::operator-(){ return 45 + x; }\nint V::operator-(int y){ return 25 + x - y; }\nstruct D : V { D(int a):V(a){} };\nstruct B1 { int p; B1():p(9){} };\nstruct B2 {\n  int x;\n  B2(int a):x(a){}\n  int operator-(){ return 100 + x; }\n  int operator+(int y){ return 200 + x + y; }\n};\nstruct DD : B1, B2 { DD(int a):B2(a){} };\nint main(){\n  V v(6);\n  int w = 3;\n  printf(\"u %d %d %d %d\\n\", +v, -v, !v, ~v);\n  printf(\"b %d %d\\n\", v+3, v-2);\n  float f = 2.0f;\n  printf(\"ov %d %d %d\\n\", v+f, v+2, v+w);\n  printf(\"prec %d %d\\n\", !v + 2, -v * 2);\n  D d(5);\n  printf(\"der %d %d %d\\n\", +d, -d, !d);\n  W ww(7);\n  logv = 0;\n  int uq = (-ww).get();\n  printf(\"tmp %d %d\\n\", uq, logv);\n  DD dd(4);\n  printf(\"mb %d %d\\n\", -dd, dd + 3);\n  return 0;\n}\n"
