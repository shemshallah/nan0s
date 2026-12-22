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
.str "extern \"C\" int printf(const char*,...);\nstruct B {\n  int v;\n  B(int x):v(x){}\n  operator bool(){ return v != 0; }\n};\nstruct I {\n  int v;\n  I(int x):v(x){}\n  operator int(){ return v; }\n};\nstruct EB {\n  int v;\n  EB(int x):v(x){}\n  explicit operator bool(){ return v != 0; }\n};\nstruct BI {\n  int v;\n  BI(int x):v(x){}\n  operator bool(){ return v != 0; }\n  operator int(){ return v == 0 ? 1 : 0; }\n};\nstruct BR {\n  bool b;\n  BR(bool x):b(x){}\n  operator bool&(){ return b; }\n  operator int(){ return 0; }\n};\nstruct P {\n  static int x;\n  operator int*(){ return &x; }\n};\nint P::x = 1;\nstruct PR {\n  static int x;\n  operator int*(){ return &x; }\n  operator int(){ return 0; }\n};\nint PR::x = 1;\nstruct D { operator double(){ return 0.0; } };\nstruct LL { operator long long(){ return 0; } };\nint main(){\n  B bt(1), bf(0);\n  int r1 = 0, r2 = 0;\n  if (bt) r1 = 1;\n  if (bf) r2 = 1;\n  printf(\"a %d %d %d %d %d %d\\n\", r1, r2, !bt, !bf, bt && 1, bf ? 7 : 8);\n  I iz(0), in(3);\n  int r3 = 0, r4 = 0;\n  if (iz) r3 = 1;\n  if (in) r4 = 1;\n  printf(\"b %d %d %d %d %d\\n\", r3, r4, !iz, !in, iz ? 10 : 20);\n  EB et(1), ef(0);\n  int r5 = 0, r6 = 0;\n  if (et) r5 = 1;\n  if (ef) r6 = 1;\n  printf(\"c %d %d %d %d %d %d\\n\", r5, r6, !et, !ef, et && 1, ef || 0);\n  BI bit(1), bif(0);\n  int r7 = 0, r8 = 0;\n  if (bit) r7 = 1;\n  if (bif) r8 = 1;\n  printf(\"d %d %d %d %d\\n\", r7, r8, !bit, !bif);\n  BR brt(true), brf(false);\n  int r9 = 0, r10 = 0;\n  if (brt) r9 = 1;\n  if (brf) r10 = 1;\n  printf(\"e %d %d %d %d\\n\", r9, r10, !brt, !brf);\n  P p; int rP = 0; if (p) rP = 1;\n  PR pr; int rPR = 0; if (pr) rPR = 1;\n  D d; int rD = 0; if (d) rD = 1;\n  LL ll; int rL = 0; if (ll) rL = 1;\n  printf(\"f %d %d %d %d %d\\n\", rP, rPR, rD, rL, !d);\n  int c = 0;\n  while (bf) c = 1;\n  do { c++; } while (bf);\n  for (; bt && c < 3; ) c++;\n  printf(\"g %d\\n\", c);\n  int q = 0;\n  if (EB(0)) q = 1;\n  printf(\"h %d %d\\n\", q, EB(1) ? 9 : 10);\n  return 0;\n}\n"
