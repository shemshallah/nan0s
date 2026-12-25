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
.str "extern \"C\" int printf(const char*,...);\nstruct Inner { int x; };\nstruct A {\n  int v;\n  Inner in;\n  static int sv;\n  A(int q):v(q){ in.x = q + 10; }\n};\nint A::sv = 3;\nint readp(const A* p){ return p->v * 100 + p->in.x; }\nconst A* addc(A* p){ return p; }\nint main(){\n  A a(5);\n  A* p = &a;\n  const A* cp = &a;\n  const A* const* cpp = &p;\n  const A& r = a;\n  printf(\"a %d %d %d %d\\n\", p->v, cp->v, (*cp).v, cp->in.x);\n  printf(\"b %d %d %d %d\\n\", r.v, readp(&a), readp(cp), addc(p)->v);\n  printf(\"c %d %d %d\\n\", cp->sv, (*cpp)->v, (*cpp)->in.x);\n  cp->sv = 9;\n  printf(\"d %d\\n\", A::sv);\n  A* q = (A*)cp;\n  q->v = 7;\n  A* z = const_cast<A*>(cp);\n  z->in.x = 8;\n  printf(\"e %d %d\\n\", a.v, a.in.x);\n  return 0;\n}\n"
