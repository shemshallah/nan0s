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
.str "extern \"C\" int printf(const char*,...);\nclass Root {\npublic:\n  int r;\n  Root(): r(1) {}\n  virtual Root* self(){ return this; }\n  virtual Root* pick(int x){ return this; }\n  virtual Root& ref(){ return *this; }\n  virtual int tag(){ return 10; }\n  int rootVal(){ return r; }\n};\nclass Mid : public Root {\npublic:\n  int m;\n  Mid(): m(5) {}\n  Mid* self() override { return this; }\n  Mid* pick(int x) override { return this; }\n  Mid& ref() override { return *this; }\n  int tag() override { return 20; }\n  int midVal(){ return m; }\n};\nclass Leaf : public Mid {\npublic:\n  int l;\n  Leaf(): l(9) {}\n  Leaf* self() override { return this; }\n  Leaf* pick(int x) override { return this; }\n  Leaf& ref() override { return *this; }\n  int tag() override { return 30; }\n  int leafVal(){ return l; }\n};\nint main(){\n  Leaf lf;\n  Root* r = &lf;\n  Mid* m = &lf;\n  Leaf* l = &lf;\n  printf(\"%d %d %d\\n\", r->tag(), m->tag(), l->tag());\n  printf(\"%d %d %d\\n\", r->self() == r, m->self() == m, l->self() == l);\n  printf(\"%d %d %d\\n\", r->self()->tag(), m->self()->tag(), l->self()->tag());\n  printf(\"%d %d %d\\n\", m->self()->midVal(), l->self()->leafVal(), l->self()->tag());\n  printf(\"%d %d\\n\", r->pick(1)->tag(), m->pick(2)->midVal());\n  Leaf* q = l->pick(3);\n  printf(\"%d %d\\n\", q->tag(), q->leafVal());\n  Leaf& lr = l->ref();\n  Mid& mr = m->ref();\n  Root& rr = r->ref();\n  printf(\"%d %d %d\\n\", lr.leafVal(), mr.tag(), rr.tag());\n  printf(\"%d %d\\n\", l->self()->leafVal(), lr.tag());\n  return 0;\n}\n"
