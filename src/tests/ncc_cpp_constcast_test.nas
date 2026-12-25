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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  int x;\n  C(int a):x(a){}\n};\nint main(){\n  C c(3);\n  const C* cp = &c;\n  C* mp = const_cast<C*>(cp);\n  mp->x = 13;\n  int v = 7;\n  const int* vp = &v;\n  int* mv = const_cast<int*>(vp);\n  *mv = 17;\n  const int& cr = v;\n  int& mr = const_cast<int&>(cr);\n  mr = 19;\n  int* p = &v;\n  const int* ap = const_cast<const int*>(p);\n  const int& ar = const_cast<const int&>(v);\n  const void* cv = &v;\n  void* vv = const_cast<void*>(cv);\n  int* back = (int*)vv;\n  int C::*pm = &C::x;\n  int C::*qm = const_cast<int C::*>(pm);\n  printf(\"a %d %d %d\\n\", c.x, *mv, *back);\n  printf(\"b %d %d\\n\", *ap, ar);\n  printf(\"c %d\\n\", c.*qm);\n  return 0;\n}\n"
