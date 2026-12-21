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
.str "extern \"C\" int printf(const char*,...);\nstruct V {\n  int x;\n  V(int a):x(a){}\n};\nint operator&&(int a, const V& b){ return 100 + a * 10 + b.x; }\nint operator&&(double a, const V& b){ return 200 + (int)a * 10 + b.x; }\nint operator&&(const V& a, int b){ return 600 + a.x * 10 + b; }\nint operator||(int a, const V& b){ return 400 + a * 10 + b.x; }\nint operator||(const V& a, int b){ return 700 + a.x * 10 + b; }\nstruct W { int x; W(int a):x(a){} };\nstruct Mix { int m; Mix(int a):m(a){} };\nstruct DV : Mix, W { int d; DV(int a):Mix(a+100),W(a),d(a){} };\nint operator&&(int a, const W& b){ return 800 + a * 10 + b.x; }\nstruct B { int x; B(int a):x(a){} operator int(){ return x > 0; } };\nint calls = 0;\nV makeV(){ calls = calls + 1; return V(4); }\nint main(){\n  V v(3);\n  printf(\"a %d %d\\n\", 2 && v, 2.5 && v);\n  printf(\"b %d %d\\n\", 2 || v, v && 2);\n  printf(\"c %d %d\\n\", v || 2, (2 && v) + 1);\n  DV dv(6);\n  printf(\"d %d\\n\", 3 && dv);\n  calls = 0;\n  int r1 = 0 && makeV();\n  printf(\"e %d %d\\n\", r1, calls);\n  calls = 0;\n  int r2 = 5 || makeV();\n  printf(\"f %d %d\\n\", r2, calls);\n  B b(5);\n  B b0(0);\n  printf(\"g %d %d %d\\n\", b && 1, 0 || b, b0 && 1);\n  double d = 2.5;\n  long long ll = 3;\n  printf(\"h %d %d %d\\n\", d && b, d || b0, 0.0 || b);\n  printf(\"i %d %d\\n\", 1.5 && 0.0, ll && b);\n  printf(\"j %d\\n\", 2 && (v.x > 1));\n  printf(\"k %d\\n\", (2 && v) && v);\n  printf(\"l %d\\n\", 2 && (0 || v));\n  printf(\"m %d\\n\", (2 && v) || v);\n  printf(\"n %d\\n\", 2 && (3 && v));\n  return 0;\n}\n"
