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
.str "extern \"C\" int printf(const char*,...);\nstruct Outer {\n  struct Inner {\n    int x;\n    int f(int k) { return x + k; }\n    int fc(int k) const { return x + k + 10; }\n  };\n};\nstruct G { int gv; int gx; int gm(int k){return gv+k;} };\nstruct Fields {\n  int (G::*mp)(int);\n  int (G::**pmp)(int);\n  int G::* dp;\n  int G::* *pdp;\n  int (Outer::Inner::*qmp)(int);\n  int (Outer::Inner::**qqmp)(int);\n  int Outer::Inner::*qdp;\n  int (Outer::Inner::*qcm)(int) const;\n};\ntypedef int Outer::Inner::*QDP;\nusing QMF = int (Outer::Inner::*)(int);\nint main(){\n  G g; g.gv=5; g.gx=7;\n  Outer::Inner oi; oi.x=11;\n  Fields f;\n  f.mp=&G::gm; f.pmp=&f.mp;\n  f.dp=&G::gx; f.pdp=&f.dp;\n  f.qmp=&Outer::Inner::f; f.qqmp=&f.qmp;\n  f.qdp=&Outer::Inner::x; f.qcm=&Outer::Inner::fc;\n  printf(\"a %d %d %d %d %d\\n\", (g.*f.mp)(2), (g.**f.pmp)(3), g.*f.dp, g.**f.pdp, (g.*f.mp)(4));\n  printf(\"b %d %d %d %d %d\\n\", (oi.*f.qmp)(6), (oi.**f.qqmp)(7), oi.*f.qdp, (oi.*f.qcm)(8), (oi.*f.qmp)(9));\n  int (G::**lmp)(int) = &f.mp;\n  int G::* *ldp = &f.dp;\n  printf(\"c %d %d\\n\", (g.**lmp)(10), g.**ldp);\n  QDP qd = &Outer::Inner::x;\n  QMF qm = &Outer::Inner::f;\n  printf(\"d %d %d\\n\", oi.*qd, (oi.*qm)(12));\n  const Outer::Inner coi = oi;\n  printf(\"e %d\\n\", (coi.*f.qcm)(13));\n  return 0;\n}\n"
