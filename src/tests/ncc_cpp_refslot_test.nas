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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  int v;\n  C(int x):v(x){ printf(\"C%d\\n\", v); }\n  ~C(){ printf(\"D%d\\n\", v); }\n};\nstruct M {\n  int v;\n  M(int x):v(x){ printf(\"M%d\\n\", v); }\n  ~M(){ printf(\"m%d\\n\", v); }\n};\nstruct N {\n  int v;\n  M m;\n  N(int x):v(x),m(x+1){ printf(\"N%d\\n\", v); }\n};\nC makeC(int x){ return C(x); }\nstruct X {\n  int x;\n  X(int q):x(q){}\n  operator C(){ return C(x+10); }\n};\nstruct Y {\n  int y;\n  Y(int q):y(q){}\n  operator N(){ return N(y); }\n};\nC g(1);\nconst C& r1 = C(2);\nconst C& r2 = makeC(3);\nconst C& r3 = 4;\nX gx(5);\nconst C& r4 = gx;\nY gy(30);\nconst N& r5 = gy;\nC&& r6 = makeC(11);\nint sf(){\n  static const C& r = makeC(6);\n  return r.v;\n}\nint sg(){\n  static X x(7);\n  static const C& r = x;\n  return r.v;\n}\nint sk(){\n  static Y y(40);\n  static const N& r = y;\n  return r.m.v;\n}\nint sh(){\n  static const N& r = N(8);\n  return r.m.v;\n}\nint cond(int take){\n  if(take){ static const C& r = makeC(10); return r.v; }\n  return 0;\n}\nint sr(){\n  static C&& r = makeC(12);\n  return r.v;\n}\nint main(){\n  printf(\"|glob %d %d %d %d %d %d\\n\", r1.v, r2.v, r3.v, r4.v, r5.m.v, r6.v);\n  printf(\"sf %d\\n\", sf());\n  printf(\"sf2 %d\\n\", sf());\n  printf(\"sg %d\\n\", sg());\n  printf(\"sg2 %d\\n\", sg());\n  printf(\"sk %d\\n\", sk());\n  printf(\"sk2 %d\\n\", sk());\n  printf(\"sh %d\\n\", sh());\n  printf(\"sh2 %d\\n\", sh());\n  printf(\"cond %d\\n\", cond(0));\n  printf(\"cond1 %d\\n\", cond(1));\n  printf(\"cond2 %d\\n\", cond(1));\n  printf(\"sr %d\\n\", sr());\n  printf(\"sr2 %d\\n\", sr());\n  printf(\"end\\n\");\n  return 0;\n}\n"
