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
.str "extern \"C\" int printf(const char*,...);\nstruct S {\n  int __func__x;\n  int x__func__;\n  int f(){ const char *p = __func__; return p[0] + __func__[1] + (int)sizeof(__func__); }\n  static int g(){ return __func__[0]; }\n};\nint __func__2 = 4;\nint freefn(){ const char *q = __func__; return q[0] + (int)sizeof(__func__); }\nint main(){\n  S s;\n  printf(\"a %d %d %d %d\\n\", s.f(), S::g(), __func__2, freefn());\n  return 0;\n}\n"
