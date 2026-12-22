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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int v; B():v(0){} B(int x):v(x){} };\nstruct A { int v; A(int x):v(x){} operator int(){ return v + 1; } operator double(){ return v + 0.5; } };\nstruct Ref { int v; Ref(int x):v(x){} operator int&(){ return v; } };\nstruct Ext { int v; Ext(int x):v(x){} operator int(); };\nExt::operator int(){ return v * 10; }\nstruct ToB { int a; ToB(int x):a(x){} operator B(){ return B(a + 5); } };\nstruct Ptr { int *p; Ptr(int *q):p(q){} operator int*(){ return p; } };\nstruct VB { int b; VB():b(1){} virtual operator int(){ return 10 + b; } };\nstruct VD : VB { int d; VD():d(2){} operator int(){ return 20 + d; } };\nstruct InhBase { int x; InhBase():x(4){} operator int(){ return 30 + x; } };\nstruct InhDer : InhBase { InhDer(){ x = 5; } };\nstruct Unq {\n  int v;\n  Unq(int x):v(x){}\n  int operator()(int x){ return v + x; }\n  int operator[](int i){ return v * i; }\n  int operator+(int x){ return v + x * 10; }\n  operator int(){ return v; }\n  int go(){ return operator()(3) + operator[](2) + operator+(4) + operator int(); }\n};\nint main(){\n  A a(10);\n  printf(\"a %d %g\\n\", a.operator int(), a.operator double());\n  A &r = a; A *p = &a;\n  printf(\"b %d %d %d %d\\n\", r.operator int(), p->operator int(), (*p).operator int(), A(7).operator int());\n  Ref rf(3); rf.operator int&() = 9;\n  printf(\"c %d\\n\", rf.v);\n  Ext e(4);\n  printf(\"d %d\\n\", e.operator int());\n  ToB tb(7); B b = tb.operator B();\n  printf(\"e %d\\n\", b.v);\n  int z = 12; Ptr pt(&z); int *q = pt.operator int*();\n  printf(\"f %d\\n\", *q);\n  VD d; VB *bp = &d; VB &br = d;\n  printf(\"g %d %d %d %d\\n\", d.operator int(), bp->operator int(), br.operator int(), (*bp).operator int());\n  InhDer ih;\n  printf(\"h %d\\n\", ih.operator int());\n  Unq u(5);\n  printf(\"i %d\\n\", u.go());\n  return 0;\n}\n"
