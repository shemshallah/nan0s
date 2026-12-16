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
.str "extern \"C\" int printf(const char*,...);\nclass Shape {\npublic:\n  virtual int area() = 0;\n  virtual int tag(){ return 1; }\n  virtual int fixed() final { return 7; }\n  int common(){ return 3; }\n};\nclass Square : public Shape {\npublic:\n  int s;\n  Square(): s(4) {}\n  int area() override { return s*s; }\n  virtual int tag() override { return 2; }\n  int extra(){ return area()+1; }\n};\nint call_area(Shape* p){ return p->area(); }\nint main(){\n  Square q; Shape* sp = &q;\n  printf(\"%d %d %d %d %d %d\\n\", sp->area(), sp->tag(), sp->fixed(), call_area(&q), q.extra(), q.common());\n  return 0;\n}\n"
