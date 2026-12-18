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
.str "extern \"C\" int printf(const char*,...);\nclass Mut {\npublic:\n  int v;\n  Mut(): v(0) {}\n  Mut(int& x){ x = x + 5; v = x; }\n};\nvoid sinkv(Mut m) { }\nclass Taker {\npublic:\n  void take(Mut m) { }\n};\nstruct Holder { Mut m; };\nstruct StaticHolder { static Mut s; };\nint g1 = 1;\nint g2 = 2;\nMut globObj = g1;\nHolder globHold = {g2};\nint g3 = 3;\nint g4 = 4;\nMut globArr[2] = {g3, g4};\nint gs = 1;\nMut StaticHolder::s = gs;\nint globRet = 5;\nMut makeRet(){ return globRet; }\nint main(){\n  int a = 1;\n  sinkv(a);\n  printf(\"arg %d\\n\", a);\n  void (*fp)(Mut) = sinkv;\n  int b = 2;\n  fp(b);\n  printf(\"fp %d\\n\", b);\n  Taker t;\n  int c = 3;\n  t.take(c);\n  printf(\"meth %d\\n\", c);\n  int x1 = 1, x2 = 2;\n  Mut ar[2] = {x1, x2};\n  printf(\"arr %d %d %d %d\\n\", x1, x2, ar[0].v, ar[1].v);\n  int y = 3;\n  Holder h = {y};\n  printf(\"agg %d %d\\n\", y, h.m.v);\n  int z = 4;\n  Holder h2 = {{z}};\n  printf(\"nb %d %d\\n\", z, h2.m.v);\n  Mut r = makeRet();\n  printf(\"ret %d %d\\n\", globRet, r.v);\n  printf(\"glob %d %d %d %d %d %d\\n\", g1, globObj.v, g2, globHold.m.v, g3, g4);\n  printf(\"garr %d %d\\n\", globArr[0].v, globArr[1].v);\n  printf(\"stat %d %d\\n\", gs, StaticHolder::s.v);\n  return 0;\n}\n"
