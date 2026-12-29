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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint inc(int x){ return x + 1; }\nint dec(int x){ return x - 1; }\nint (*gp)[3] = &gm[0];\nint (* const gcp)[3] = &gm[1];\nint (* const gcp2)[3] = &gm[2];\nint (* const gfp)(int) = inc;\nint (* const gfp2)(int) = dec;\nstruct M { int v; M(): v(7) {} int get() const { return v; } };\nstruct F {\n  int (* const cp)[3] = &gm[0];\n  const int (* const ccp)[3] = &gm[1];\n  int (* const *pp)[3] = &gcp;\n  int (** const qq)[3] = &gp;\n  int (* const * const both)[3] = &gcp;\n  int (* const fp)(int) = inc;\n  int (* const *fp2)(int) = &gfp;\n  int (**mp)[3] = &gp;\n};\nstruct MF { int (M::* const mfp)() const = &M::get; };\nstruct Def {\n  int (* const p)[3] = &gm[1];\n  const int (* const cp)[3] = &gm[2];\n  int (* const f)(int) = inc;\n};\nstruct Ctor {\n  int (* const p)[3];\n  int (** const pp)[3];\n  Ctor(int (*q)[3], int (**qq)[3]) : p(q), pp(qq) {}\n};\nstruct Base { int (* const p)[3] = &gm[2]; };\nstruct Derived : Base {};\nstruct ArrField { int (* const a[2])[3]; };\nint main(){\n  gm[0][0]=1; gm[0][1]=2; gm[0][2]=3;\n  gm[1][0]=4; gm[1][1]=5; gm[1][2]=6;\n  gm[2][0]=7; gm[2][1]=8; gm[2][2]=9;\n  gm[3][0]=10; gm[3][1]=11; gm[3][2]=12;\n  F f;\n  Def d;\n  Ctor c(&gm[0], &gp);\n  F t = f;\n  Derived dv;\n  ArrField af = { { &gm[0], &gm[2] } };\n  M m;\n  MF mf;\n  const F cf = f;\n  printf(\"a %d %d %d %d\\n\", f.cp[1][2], f.ccp[2][1], (*f.pp)[0][1], (*f.qq)[1][0]);\n  printf(\"b %d %d %d %d\\n\", (*f.both)[2][1], f.fp(5), (*f.fp2)(7), (m.*mf.mfp)());\n  printf(\"c %d %d %d %d\\n\", (int)sizeof(F), t.cp[1][0], d.p[1][2], (*d.cp)[2]);\n  f.pp = &gcp2;\n  *f.mp = &gm[3];\n  *f.qq = &gm[2];\n  f.fp2 = &gfp2;\n  printf(\"d %d %d %d %d\\n\", (*f.pp)[0][1], (*f.mp)[0][2], (*f.qq)[0][1], (*f.fp2)(9));\n  printf(\"e %d %d %d %d\\n\", c.p[1][1], (*c.pp)[2][1], dv.p[1][0], d.f(4));\n  printf(\"f %d %d %d %d\\n\", af.a[0][0][1], af.a[1][0][2], cf.fp(2), (int)sizeof(ArrField));\n  af.a[0][0][1] = 77;\n  printf(\"g %d %d\\n\", gm[0][1], af.a[1][0][2]);\n  return 0;\n}\n"
