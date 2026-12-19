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
.str "extern \"C\" int printf(const char*,...);\nstruct ToInt { int n; ToInt(int x):n(x){} operator int(){ return n; } };\nstruct ToDouble { operator double(){ return 2.5; } };\nstruct ToLL { operator long long(){ return 123456; } };\nstruct ToShort { operator short(){ return 42; } };\nstruct Base { operator int(){ return 5; } };\nstruct Derived : Base { };\ndouble take(double d){ return d; }\ndouble retDouble(){ ToInt t(6); return t; }\nint main(){\n  ToInt a(7);\n  double d = a;\n  long long l = a;\n  int x = 99; x = a;\n  printf(\"a %d %d %d %d\\n\", (int)d, (int)l, x, (int)take(a));\n  ToDouble b;\n  int i = b;\n  printf(\"b %d\\n\", i);\n  ToLL c;\n  int ci = c;\n  printf(\"c %d\\n\", ci);\n  ToShort s;\n  int si = s;\n  printf(\"s %d\\n\", si);\n  Derived dv;\n  double dd = dv;\n  printf(\"base %d\\n\", (int)dd);\n  double rd = retDouble();\n  printf(\"ret %d\\n\", (int)rd);\n  return 0;\n}\n"
