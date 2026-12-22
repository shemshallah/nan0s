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
.str "extern \"C\" int printf(const char*,...);\nstruct A {\n  int v;\n  A(int x):v(x){}\n  int get() const { return v; }\n  int add(int x) const noexcept { return v + x; }\n  int set(int x){ v = x; return v; }\n  operator int() const { return v + 100; }\n  virtual int vm() const { return v; }\n};\nstruct D : A {\n  D(int x):A(x){}\n  int vm() const { return v * 2; }\n};\nstruct O {\n  int v;\n  O(int x):v(x){}\n  int out(int y) const;\n  operator double() const;\n};\nint O::out(int y) const { return v + y; }\nO::operator double() const { return v + 0.5; }\nstruct P {\n  virtual int pv() const = 0;\n  virtual ~P(){}\n};\nstruct Q : P { int q; Q():q(4){} int pv() const { return q + 1; } };\nint main(){\n  A a(10);\n  const A &ca = a;\n  printf(\"a %d %d %d %d\\n\", a.get(), a.add(5), ca.get(), ca.add(7));\n  printf(\"b %d %d\\n\", (int)a, (int)ca);\n  a.set(20);\n  printf(\"c %d %d\\n\", a.get(), ca.get());\n  A *p = &a;\n  printf(\"d %d %d\\n\", p->get(), p->add(2));\n  O o(3);\n  const O &co = o;\n  int oi = co;\n  double od = co;\n  printf(\"e %d %d %d\\n\", o.out(4), co.out(5), oi);\n  printf(\"f %d\\n\", (int)od);\n  D d(6); A &ra = d;\n  printf(\"g %d %d\\n\", d.vm(), ra.vm());\n  Q q; P &rp = q;\n  printf(\"h %d\\n\", rp.pv());\n  return 0;\n}\n"
