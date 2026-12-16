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
.str "extern \"C\" int printf(const char*,...);\nstruct BPub {\nprotected:\n  int p;\npublic:\n  int a;\n  BPub(int v): p(v+1), a(v) {}\n  int f(){ return a; }\n  int getp(){ return p; }\n};\nclass CDer : public BPub {\npublic:\n  CDer(int v): BPub(v) {}\n  int use(){ return a + f() + p; }\n};\nclass CProt : protected BPub {\npublic:\n  CProt(int v): BPub(v) {}\n  int use(){ return a + f() + p; }\n};\nclass CProt2 : public CProt {\npublic:\n  CProt2(int v): CProt(v) {}\n  int use2(){ return a + f() + p; }\n};\nclass CPriv : private BPub {\npublic:\n  CPriv(int v): BPub(v) {}\n  int use(){ return a + f() + p; }\n};\nstruct SDef : BPub {\n  SDef(int v): BPub(v) {}\n  int use(){ return a + f() + p; }\n};\nclass DefDer : BPub {\npublic:\n  DefDer(int v): BPub(v) {}\n  int use(){ return a + f() + p; }\n};\nstruct Base2 { public: int z; Base2():z(9){} };\nstruct SD2 : Base2 { public: int w; SD2():w(1){} };\nint getz(Base2* b){ return b->z; }\nint main(){\n  CDer d(2); d.a = 10;\n  printf(\"%d %d %d %d\\n\", d.use(), d.getp(), d.f(), d.a);\n  CProt cp(3); printf(\"%d\\n\", cp.use());\n  CProt2 cp2(4); printf(\"%d\\n\", cp2.use2());\n  CPriv pr(5); printf(\"%d\\n\", pr.use());\n  SDef sd(6); sd.a = 20; printf(\"%d %d\\n\", sd.use(), sd.a);\n  DefDer dd(7); printf(\"%d\\n\", dd.use());\n  SD2 s2; Base2* bp = &s2; printf(\"%d %d\\n\", bp->z, getz(&s2));\n  return 0;\n}\n"
