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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nstruct C {\n  int x;\n  int (*m(int i))[3] { return &g[i]; }\n  int (*cm(int i) const)[3] { return &g[i]; }\n};\nstruct O { struct I { int (*m(int i))[3]; }; };\nint (*O::I::m(int i))[3]{ return &g[i]; }\nint (*(C::*gp)(int))[3] = &C::m;\nint (*(C::*gcp)(int) const)[3] = &C::cm;\ntypedef int (*(C::*PMF)(int))[3];\nusing UMF = int (*(C::*)(int))[3];\nusing UCMF = int (*(C::*)(int) const)[3];\nstruct S { int (*(C::*pm)(int))[3] = &C::m; };\nstruct DS : S {};\nstruct Ctor { int (*(C::*pm)(int))[3]; Ctor(): pm(&C::m) {} };\nint main(){\n  g[0][0]=1; g[0][1]=2; g[0][2]=3;\n  g[1][0]=4; g[1][1]=5; g[1][2]=6;\n  g[2][0]=7; g[2][1]=8; g[2][2]=9;\n  g[3][0]=10; g[3][1]=11; g[3][2]=12;\n  C c;\n  int (*(C::*lp)(int))[3] = &C::m;\n  int (*(C::*lcp)(int) const)[3] = &C::cm;\n  PMF tp = &C::m;\n  UMF up = &C::m;\n  UCMF ucp = &C::cm;\n  int (*(C::*castp)(int))[3] = static_cast<int (*(C::*)(int))[3]>(&C::m);\n  S s; S t = s; DS ds;\n  Ctor ct;\n  O::I oi;\n  int (*(O::I::*nip)(int))[3] = &O::I::m;\n  printf(\"a %d %d %d %d\\n\", (c.*gp)(1)[0][2], (c.*gcp)(2)[0][1], (c.*lp)(3)[0][0], (c.*lcp)(0)[0][2]);\n  printf(\"b %d %d %d %d\\n\", (c.*tp)(1)[0][0], (c.*up)(2)[0][2], (c.*ucp)(3)[0][1], (c.*castp)(0)[0][1]);\n  printf(\"c %d %d %d %d\\n\", (c.*s.pm)(1)[0][1], (c.*t.pm)(2)[0][0], (c.*ds.pm)(3)[0][2], (c.*ct.pm)(0)[0][0]);\n  printf(\"d %d\\n\", (oi.*nip)(2)[0][1]);\n  return 0;\n}\n"
