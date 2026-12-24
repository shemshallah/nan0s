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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  int v;\n  C(int x):v(x){ printf(\"C%d \", v); }\n  ~C(){ printf(\"D%d\\n\", v); }\n};\nstruct M {\n  int v;\n  M(int x):v(x){ printf(\"M%d \", v); }\n  ~M(){ printf(\"m%d\\n\", v); }\n};\nstruct N {\n  int v;\n  M m;\n  N(int x):v(x),m(x+1){ printf(\"N%d \", v); }\n};\nC g(1);\nconst C& r1 = C(2);\nconst C& r2 = 3;\nconst C& r3 = C{4};\nconst C& rg = g;\nint calls = 0;\nint next(){ return 20 + ++calls; }\nint sf(){\n  static const C& r = C(5);\n  return r.v;\n}\nint sc(){\n  static const C& r = next();\n  return r.v;\n}\nint sb(){\n  static const C& r = C{6};\n  return r.v;\n}\nint sl(){\n  static int& r = calls;\n  return ++r;\n}\nint so(){\n  static const N& r = N(7);\n  return r.m.v;\n}\nint cond(int take){\n  if(take){ static const C& r = C(8); return r.v; }\n  return 0;\n}\nint main(){\n  printf(\"|glob %d %d %d %d %d\\n\", r1.v, r2.v, r3.v, rg.v, g.v);\n  printf(\"sf %d\\n\", sf());\n  printf(\"sf2 %d\\n\", sf());\n  printf(\"sc %d\\n\", sc());\n  printf(\"sc2 %d\\n\", sc());\n  printf(\"sb %d\\n\", sb());\n  printf(\"sb2 %d\\n\", sb());\n  printf(\"sl %d\\n\", sl());\n  printf(\"sl2 %d\\n\", sl());\n  printf(\"so %d\\n\", so());\n  printf(\"so2 %d\\n\", so());\n  printf(\"cond %d\\n\", cond(0));\n  printf(\"cond1 %d\\n\", cond(1));\n  printf(\"cond2 %d\\n\", cond(1));\n  printf(\"calls %d\\n\", calls);\n  printf(\"end\\n\");\n  return 0;\n}\n"
