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
.str "extern \"C\" int printf(const char*,...);\nstruct A { int v; A(int x):v(x){} };\nint pref1(A a){ return a.v; }\nint pref1(long long x){ return 100 + (int)x; }\nint pref2(long long x){ return 100 + (int)x; }\nint pref2(A a){ return a.v; }\nint mixA(A a){ return 1; }\nint mixA(int x){ return 100 + x; }\nstruct M {\n  int m(A a){ return 1; }\n  int m(long long x){ return 200 + (int)x; }\n};\nstruct C {\n  int t;\n  C(A a){ t=1; }\n  C(long long x){ t = 200 + (int)x; }\n};\nint ex(double x){ return 1; }\nint ex(int x){ return 2; }\nint rf(int& r){ return 1; }\nint rf(double x){ return 2; }\nint main(){\n  int v = 5;\n  printf(\"%d %d\\n\", pref1(7), pref2(7));\n  printf(\"%d\\n\", mixA(2.5));\n  M m;\n  printf(\"%d\\n\", m.m(7));\n  C c(7);\n  printf(\"%d\\n\", c.t);\n  printf(\"%d %d\\n\", ex(3), ex(3.5));\n  printf(\"%d\\n\", rf(v));\n  return 0;\n}\n"
