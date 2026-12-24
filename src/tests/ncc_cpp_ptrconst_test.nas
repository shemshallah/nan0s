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
.str "extern \"C\" int printf(const char*,...);\nstruct A {\n  int v;\n  A(int x):v(x){}\n  int get(){ return 10 + v; }\n  int get() const { return 20 + v; }\n  int add(int x){ return 30 + v + x; }\n  int add(int x) const { return 40 + v + x; }\n};\nstruct B {\n  int b;\n  B(int x):b(x){}\n  virtual int f(){ return 100 + b; }\n  virtual int f() const { return 200 + b; }\n};\nstruct D : B {\n  D(int x):B(x){}\n  int f() override { return 300 + b; }\n  int f() const override { return 400 + b; }\n};\nint fp(const A* p){ return p->add(1); }\nint fq(A* p){ return p->add(1); }\nint kind(const A* p){ return 10 + p->v; }\nint kind(A* p){ return 20 + p->v; }\nconst A* pickc(const A* p){ return p; }\nA* pickm(A* p){ return p; }\nint main(){\n  A a(3);\n  const A* p = &a;\n  A* q = &a;\n  A* const cp = &a;\n  const A** pp = &p;\n  const A ca(4);\n  const A* pc = &ca;\n  A arr[2] = {A(5), A(6)};\n  const A* pa = arr;\n  printf(\"a %d %d %d %d\\n\", p->get(), (*p).get(), q->get(), (*q).get());\n  printf(\"b %d %d %d %d\\n\", cp->get(), (*pp)->get(), pc->get(), (pa+1)->get());\n  printf(\"c %d %d %d %d\\n\", fp(&a), fq(&a), p->add(2), q->add(2));\n  printf(\"d %d %d %d %d\\n\", kind(&a), kind(p), kind((const A*)&a), kind(q));\n  printf(\"e %d %d\\n\", pickm(&a)->get(), pickc(&a)->get());\n  D d(7);\n  B* bp = &d;\n  const B* cbp = &d;\n  printf(\"f %d %d %d %d\\n\", bp->f(), (*bp).f(), cbp->f(), (*cbp).f());\n  return 0;\n}\n"
