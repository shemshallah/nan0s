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
.str "extern \"C\" int printf(const char*,...);\nstruct Inner {\n  int x;\n  Inner(int a):x(a){}\n  int get(){ return x; }\n};\nstruct Ptr {\n  Inner* p;\n  Ptr(Inner* q):p(q){}\n  Inner* operator->(){ return p; }\n};\nstruct O {\n  Inner* p;\n  O(Inner* q):p(q){}\n  Inner* operator->();\n};\nInner* O::operator->(){ return p; }\nstruct Ptr2 : Ptr { Ptr2(Inner* q):Ptr(q){} };\nstruct Addr {\n  int x;\n  Addr(int a):x(a){}\n  int* operator&(){ return &x; }\n};\nstruct FAddr {\n  int x;\n  FAddr(int a):x(a){}\n  friend int* operator&(FAddr& a){ return &a.x; }\n};\nstruct Plain { int y; };\nint main(){\n  Inner in(5);\n  Ptr p(&in);\n  printf(\"a %d %d\\n\", p->x, p->get());\n  O o(&in);\n  printf(\"b %d %d\\n\", o->x, o->get());\n  Ptr2 p2(&in);\n  printf(\"c %d\\n\", p2->x);\n  Addr a(7);\n  int* ap = &a;\n  printf(\"d %d %d\\n\", *ap, *(&a));\n  FAddr fa(9);\n  int* fp = &fa;\n  printf(\"f %d %d\\n\", *fp, *(&fa));\n  Plain pl;\n  pl.y = 8;\n  Plain* pp = &pl;\n  printf(\"e %d %d\\n\", pp->y, (&pl)->y);\n  return 0;\n}\n"
