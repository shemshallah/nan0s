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
.str "extern \"C\" int printf(const char*,...);\nstruct V {\n  int x;\n  V(int a):x(a){}\n  int operator&&(int y){ return 100 + x + y; }\n  int operator||(int y){ return 200 + x + y; }\n};\nint operator&&(const V& a, const V& b){ return 300 + a.x * 10 + b.x; }\nint operator||(const V& a, const V& b){ return 400 + a.x * 10 + b.x; }\nstruct B {\n  int x;\n  B(int a):x(a){}\n  operator int(){ return x > 0; }\n};\nint calls = 0;\nint side(){ calls = calls + 1; return 1; }\nint main(){\n  V v(2);\n  V w(3);\n  printf(\"a %d %d\\n\", v && 4, v || 4);\n  printf(\"b %d %d\\n\", v && w, v || w);\n  printf(\"c %d %d\\n\", (v && 4) + 1, (v || w) + 1);\n  B b(5);\n  B b0(0);\n  printf(\"d %d %d %d\\n\", b && 1, 0 || b, b0 && 1);\n  calls = 0;\n  0 && side();\n  printf(\"e %d\\n\", calls);\n  1 || side();\n  printf(\"f %d\\n\", calls);\n  1 && side();\n  printf(\"g %d\\n\", calls);\n  calls = 0;\n  if(b || side()) { calls = calls + 10; }\n  printf(\"h %d\\n\", calls);\n  return 0;\n}\n"
