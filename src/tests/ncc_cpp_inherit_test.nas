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
.str "extern \"C\" int printf(const char*,...);\nint live = 0;\nclass Base {\npublic:\n  int a;\n  Base(){ a = 10; live = live + 1; }\n  ~Base(){ live = live - 1; printf(\"B\"); }\n  int getA(){ return a; }\n  int add(int x){ return a + x; }\n};\nclass Mid : public Base {\npublic:\n  int b;\n  Mid(): b(20) {}\n  int sum(){ return getA() + b; }\n};\nclass Leaf : public Mid {\npublic:\n  int c;\n  Leaf(): c(3) {}\n  int total(){ return getA() + b + c; }\n};\nstruct DefBase { int d = 4; };\nstruct DefDer : DefBase { int e = 5; };\nstruct SideBase { int x; SideBase(){ x = 1; printf(\"T\"); } ~SideBase(){ printf(\"t\"); } };\nstruct SideDer : SideBase { int y; SideDer(){ y = 2; printf(\"D\"); } ~SideDer(){ printf(\"d\"); } };\nclass PB { protected: int p; public: PB(): p(4) {} int pub(){ return 1; } };\nclass PD : public PB { public: int getp(){ return p; } };\nstruct BP { int px; BP(): px(6) {} int getp(){ return px; } };\nstruct DP : BP { int py; DP(): py(7) {} };\nint usep(BP* p){ return p->getp(); }\nint user(BP& r){ return r.getp(); }\nDefDer gdef;\nSideDer gs;\nint main(){\n  {\n    Mid m; Mid* mp = &m;\n    printf(\"%d %d %d %d %d\\n\", m.a, m.b, m.getA(), m.sum(), mp->add(2));\n    m.a = 6; m.b = 7;\n    printf(\"%d %d\\n\", m.add(1), m.sum());\n  }\n  printf(\"live=%d\\n\", live);\n  { Leaf l; printf(\"%d %d %d %d\\n\", l.a, l.b, l.c, l.total()); }\n  printf(\"live=%d\\n\", live);\n  { DefDer d; printf(\"%d %d\\n\", d.d, d.e); }\n  { SideDer s; printf(\"(%d %d)\", s.x, s.y); SideBase* sp = &s; printf(\" %d\", sp->x); }\n  printf(\"\\n%d %d\\n\", gdef.d, gdef.e);\n  PD pd; printf(\"%d %d\\n\", pd.pub(), pd.getp());\n  DP dp; BP* bpp = &dp; BP& bpr = dp;\n  printf(\"%d %d %d %d\\n\", bpp->getp(), bpr.px, usep(&dp), user(dp));\n  return 0;\n}\n"
