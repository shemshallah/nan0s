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
.str "extern \"C\" int printf(const char*,...);\nstruct A {\n  int v;\n  A(int q):v(q){}\n};\nstruct B {\n  int v;\n  B(int q):v(q){}\n};\nclass P {\npublic:\n  int p;\n  P():p(1){}\n  virtual ~P(){}\n};\nclass D : public P {\npublic:\n  int d;\n  D():d(2){}\n};\nclass C {\npublic:\n  int x;\n  C():x(3){}\n  int get() const { return x + 10; }\n  int get(){ return x + 20; }\n};\nint main(){\n  A a(1);\n  A* p = &a;\n  const A* cp = &a;\n  A** pp = &p;\n  const A* const* cpp = static_cast<const A* const*>(pp);\n  const A* add1 = static_cast<const A*>(p);\n  const A* add2 = reinterpret_cast<const A*>(p);\n  const B* add3 = reinterpret_cast<const B*>(p);\n  A* q1 = const_cast<A*>(cp);\n  A* q2 = (A*)cp;\n  B* q3 = (B*)cp;\n  const A* q4 = const_cast<const A*>(p);\n  const A& cr = a;\n  A& r1 = const_cast<A&>(cr);\n  A& r2 = (A&)cr;\n  const A& r3 = static_cast<const A&>(a);\n  const A& r4 = const_cast<const A&>(a);\n  const A& r5 = (const A&)a;\n  q1->v = 7;\n  r1.v = 8;\n  r2.v = 9;\n  printf(\"a %d %d %d %d %d %d\\n\", add1->v, add2->v, add3->v, q4->v, (*cpp)->v, r3.v);\n  printf(\"b %d %d %d %d\\n\", r4.v, r5.v, a.v, q3->v);\n  D d;\n  P* bp = &d;\n  const D* dp = dynamic_cast<const D*>(bp);\n  P& br = d;\n  const D& dr = dynamic_cast<const D&>(br);\n  printf(\"c %d %d %d %d\\n\", dp ? 1 : 0, dr.d, dp->d, dr.p);\n  C c;\n  int (C::*mp)() const = &C::get;\n  int (C::*mr)() = reinterpret_cast<int (C::*)()>(mp);\n  int (C::*mc)() = (int (C::*)())mp;\n  int (C::*ms)() const = static_cast<int (C::*)() const>(&C::get);\n  printf(\"d %d %d %d %d\\n\", (c.*mp)(), (c.*mr)(), (c.*mc)(), (c.*ms)());\n  const A& nr = const_cast<A&>(static_cast<const A&>(cr));\n  printf(\"e %d\\n\", nr.v);\n  return 0;\n}\n"
