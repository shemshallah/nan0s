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
.str "extern \"C\" int printf(const char*,...);\nstruct M {\n  int v;\n  int operator*(int k);\n  int operator*(const M& o) const;\n  int operator*();\n  M& operator*=(int k);\n};\nint M::operator*(int k) { return v * k; }\nint M::operator*(const M& o) const { return v * o.v; }\nint M::operator*() { return v + 100; }\nM& M::operator*=(int k) { v = v * k; return *this; }\nstruct Outer {\n  struct In {\n    int w;\n    int operator*(int k);\n  };\n};\nint Outer::In::operator*(int k) { return w * k + 1; }\nstruct PR { int x; int* operator*(int k); };\nint* PR::operator*(int k) { return &x; }\nstruct RR { int z; };\nstruct MR { int v; RR operator*(int k); };\nRR MR::operator*(int k) { RR r; r.z = v * k; return r; }\nint main(){\n  M m; m.v = 3;\n  M n; n.v = 4;\n  printf(\"a %d %d %d\\n\", m * 5, m * n, *m);\n  m *= 2;\n  printf(\"b %d\\n\", m.v);\n  Outer::In in; in.w = 6;\n  printf(\"c %d\\n\", in * 7);\n  PR pr; pr.x = 9;\n  printf(\"d %d\\n\", *(pr * 2));\n  MR mr; mr.v = 5;\n  printf(\"e %d\\n\", (mr * 6).z);\n  return 0;\n}\n"
