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
.str "extern \"C\" int printf(const char*,...);\nint g = 10;\nint counter = 0;\nint bump(int a){ return a + 3; }\nint next(){ return g + 2; }\nint tick(){ counter = counter + 1; return counter; }\nclass A { public: int x = next(); int y = x + 1; };\nclass B { public: A a; int z = bump(g); };\nclass D { public: int x = next(); int y; D(int k): y(k) {} };\nclass E { public: int x = next(); int y = x + 5; E(){} };\nclass P { public: int* p = &g; };\nclass T { public: int id = tick(); };\nclass S { public: int v = g; int w = v + 1; };\nclass Br { public: int a{5}; int b{}; int c = {7}; int d{next()}; };\nclass G { public: int a{next()}; int b{}; G(){} };\nclass Inner {\npublic:\n  int v;\n  int tag;\n  Inner(): v(1), tag(0) {}\n  Inner(int k): v(k), tag(k+1) {}\n};\nclass Mid { public: Inner in{7}; int z{next()}; };\nclass Hold { public: Inner in{9}; int q; Hold(): q(3) {} };\nclass Two { public: int a; int b; Two(int x, int y): a(x), b(y) {} };\nclass Multi { public: Two t{4,5}; };\nBr gbr;\nMid gm;\nMid gmarr[2];\nA ga;\nT gt;\nint shadow(){\n  int g = 99;\n  int v = 88;\n  S s;\n  return s.v * 1000 + s.w;\n}\nint main(){\n  A la; B lb; D d(8); E e; P p; P gp;\n  A arr[2];\n  T t1; T t2; T ta[2];\n  printf(\"%d %d %d %d\\n\", la.x, la.y, ga.x, ga.y);\n  printf(\"%d %d %d %d\\n\", lb.a.x, lb.z, d.x, d.y);\n  printf(\"%d %d %d %d\\n\", e.x, e.y, *p.p, *gp.p);\n  printf(\"%d %d\\n\", arr[0].y, arr[1].y);\n  printf(\"%d %d %d %d %d %d\\n\", gt.id, t1.id, t2.id, ta[0].id, ta[1].id, counter);\n  printf(\"%d\\n\", shadow());\n  Br lbr; G lg;\n  printf(\"%d %d %d %d %d %d %d %d\\n\", lbr.a, lbr.b, lbr.c, lbr.d, gbr.a, gbr.b, gbr.c, gbr.d);\n  printf(\"%d %d\\n\", lg.a, lg.b);\n  Mid lm; Hold lh; Multi lm2; Mid lmarr[2];\n  printf(\"%d %d %d %d %d %d\\n\", gm.in.v, gm.in.tag, gm.z, lm.in.v, lm.in.tag, lh.in.v);\n  printf(\"%d %d %d %d\\n\", lh.q, lm2.t.a, lm2.t.b, gmarr[1].in.tag);\n  printf(\"%d %d\\n\", lmarr[1].in.v, lmarr[0].z);\n  return 0;\n}\n"
