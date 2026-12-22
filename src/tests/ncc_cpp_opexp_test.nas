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
.str "extern \"C\" int printf(const char*,...);\nstruct Ops {\n  int b;\n  Ops(int x):b(x){}\n  int operator()(int x){ return b + x; }\n  int operator()(int x, int y){ return b + x * y; }\n  int& operator[](int i){ return b; }\n  int operator+(int x){ return b * 10 + x; }\n  int operator-(){ return -b; }\n  int operator+=(int x){ b = b + x; return b; }\n  int operator++(){ b = b + 1; return b; }\n  int foo(int x){ return b - x; }\n  int go(){ return this->operator()(3); }\n};\nstruct Ext {\n  int b;\n  Ext(int x):b(x){}\n  int operator()(int x);\n};\nint Ext::operator()(int x){ return b * 10 + x; }\nstruct VBase {\n  int b;\n  VBase():b(1){}\n  virtual int operator()(int x){ return 10 + b + x; }\n  virtual int operator[](int i){ return 100 + i; }\n};\nstruct VDer : VBase {\n  int d;\n  VDer():d(2){}\n  int operator()(int x){ return 20 + d + x; }\n  int operator[](int i){ return 200 + i; }\n};\nstruct RefRet {\n  int x;\n  RefRet():x(3){}\n  int& operator()(){ return x; }\n};\nint main(){\n  Ops o(10);\n  printf(\"a %d\\n\", o.operator()(5));\n  printf(\"b %d\\n\", o.operator()(3,4));\n  printf(\"c %d\\n\", o.operator[](0));\n  o.operator[](0) = 7;\n  printf(\"d %d\\n\", o.b);\n  printf(\"e %d\\n\", o.operator+(2));\n  printf(\"f %d\\n\", o.operator-());\n  printf(\"g %d\\n\", o.operator+=(5));\n  printf(\"h %d\\n\", o.operator++());\n  printf(\"i %d\\n\", o.foo(1));\n  printf(\"j %d\\n\", o.go());\n  Ops &r = o;\n  Ops *p = &o;\n  printf(\"k %d %d %d\\n\", r.operator()(2), (*p).operator()(4), p->operator()(5));\n  printf(\"l %d\\n\", Ops(30).operator()(1));\n  Ext e(4);\n  printf(\"m %d\\n\", e.operator()(3));\n  RefRet rr;\n  rr.operator()() = 8;\n  printf(\"n %d\\n\", rr.x);\n  VDer d;\n  VBase *bp = &d;\n  VBase &br = d;\n  printf(\"o %d %d %d %d\\n\", d.operator()(5), bp->operator()(5), br.operator()(5), (*bp).operator()(5));\n  printf(\"p %d %d %d\\n\", d.operator[](1), bp->operator[](1), br.operator[](1));\n  return 0;\n}\n"
