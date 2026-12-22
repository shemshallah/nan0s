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
.str "extern \"C\" int printf(const char*,...);\nstruct C { int v; C(int x):v(x){ printf(\"c %d\\n\", v); } ~C(){ printf(\"d %d\\n\", v); } };\nconst int& gr = 9;\nconst double& gd = 3.25;\nint main(){\n  { const int& ri = 5; printf(\"a %d\\n\", ri); }\n  { const double& rd = 2.5; printf(\"b %g\\n\", rd); }\n  { const long long& rl = 7LL; const bool& rb = 1; const char& rc = 'A'; printf(\"c %lld %d %d\\n\", rl, rb, rc); }\n  int x = 3; int *px = &x; const int* const& rp = px;\n  printf(\"d %d\\n\", *rp);\n  { long long y = 9; const long long& r = y + 1; printf(\"e %lld\\n\", r); }\n  int lv = 5; int& lr = lv; lr = 7; const int& clr = lv;\n  printf(\"f %d %d\\n\", lv, clr);\n  { const int& a = 2.9; printf(\"g %d\\n\", a); }\n  { const C& c = 7; printf(\"h %d\\n\", c.v); }\n  { C&& rr = 8; printf(\"i %d\\n\", rr.v); }\n  for (int i = 0; i < 2; i++) { const C& c = 10 + i; printf(\"j %d\\n\", c.v); }\n  const C& fc = C(12);\n  printf(\"k %d\\n\", fc.v);\n  printf(\"l %d %g\\n\", gr, gd);\n  return 0;\n}\n"
