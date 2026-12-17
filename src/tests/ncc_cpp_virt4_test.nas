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
.str "extern \"C\" int printf(const char*,...);\nstruct Member {\n  int id;\n  Member(): id(0) {}\n  Member(int v): id(v) {}\n  ~Member(){ printf(\"m%d\", id); }\n};\nclass Root {\npublic:\n  int r;\n  Root(): r(1) {}\n  virtual ~Root(){ printf(\"R\"); }\n  virtual int tag(){ return 10; }\n};\nclass Mid : public Root {\npublic:\n  Member mm;\n  Mid(): mm(2) {}\n  int tag() override { return 20; }\n};\nclass Leaf : public Mid {\npublic:\n  Member ll;\n  Leaf(): ll(3) {}\n  int tag() override { return 30; }\n};\nclass Plain {\npublic:\n  int x;\n  Plain(): x(7) {}\n  ~Plain(){ printf(\"P%d\", x); }\n};\nint main(){\n  Root* p = new Leaf();\n  printf(\"A%d \", p->tag());\n  delete p;\n  printf(\"|B\");\n  Leaf* l = new Leaf[2];\n  delete[] l;\n  printf(\"|C\");\n  Plain* a = new Plain[2];\n  delete[] a;\n  printf(\"|D\");\n  Root* ra = new Root[1];\n  delete[] ra;\n  printf(\"|E\");\n  Mid* q = new Mid();\n  delete q;\n  printf(\"\\n\");\n  return 0;\n}\n"
