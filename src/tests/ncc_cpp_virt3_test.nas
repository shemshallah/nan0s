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
.str "extern \"C\" int printf(const char*,...);\nint live = 0;\nclass Base {\npublic:\n  int b;\n  Base(): b(1) {}\n  virtual int kind(){ return 1; }\n  virtual ~Base(){ live = live + 1; printf(\"B%d\", live); }\n};\nclass Derived : public Base {\npublic:\n  int d;\n  Derived(): d(2) {}\n  int kind() override { return 2; }\n  ~Derived(){ live = live + 10; printf(\"D%d\", live); }\n};\nclass PureBase {\npublic:\n  virtual int val() = 0;\n  virtual int tag(){ return 5; }\n};\nclass Concrete : public PureBase {\npublic:\n  int v;\n  Concrete(): v(7) {}\n  int val() override { return v; }\n};\nint main(){\n  Base* p = new Derived();\n  printf(\"%d \", p->kind());\n  delete p;\n  printf(\" live=%d\\n\", live);\n  Concrete* q = new Concrete();\n  PureBase* pb = q;\n  printf(\"%d %d\\n\", pb->val(), pb->tag());\n  delete q;\n  return 0;\n}\n"
