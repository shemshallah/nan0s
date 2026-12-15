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
.str "extern \"C\" int printf(const char*,...);\nint live = 0;\nclass P {\npublic:\n  int x;\n  P(int a){ x = a; live = live + 1; }\n  P(){ x = 0; live = live + 1; }\n  ~P(){ x = 0; live = live - 1; }\n  int get(){ return x; }\n};\nclass Q {\npublic:\n  int v;\n  Q(int a);\n  ~Q();\n  int get();\n};\nQ::Q(int a){ v = a; live = live + 1; }\nQ::~Q(){ live = live - 1; }\nint Q::get(){ return v; }\nint scope_probe(){ P p(11); return live; }\nint main(){\n  P a(5); P b;\n  Q q(9);\n  printf(\"%d %d %d %d\\n\", a.get(), b.get(), q.get(), live);\n  int r = scope_probe();\n  printf(\"%d %d\\n\", r, live);\n  {\n    P c(8);\n    printf(\"%d %d\\n\", c.get(), live);\n  }\n  printf(\"%d\\n\", live);\n  P *h = new P(7);\n  Q *hq = new Q(12);\n  printf(\"%d %d %d\\n\", h->get(), hq->get(), live);\n  delete h; delete hq;\n  printf(\"%d\\n\", live);\n  P *z = new P;\n  printf(\"%d %d\\n\", z->get(), live);\n  delete z;\n  return 0;\n}\n"
