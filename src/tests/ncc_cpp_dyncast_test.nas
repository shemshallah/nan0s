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
.str "extern \"C\" int printf(const char*,...);\nclass Base { public: int b; Base():b(1){} virtual ~Base(){} virtual int tag(){return 1;} };\nclass Mid : public Base { public: int m; Mid():m(2){} int tag() override {return 2;} };\nclass Leaf : public Mid { public: int l; Leaf():l(3){} int tag() override {return 3;} };\nclass Other : public Base { public: int o; Other():o(4){} int tag() override {return 4;} };\nclass Pad { public: int pad; Pad():pad(9){} };\nclass P1 : public Pad { public: int p; P1():p(5){} virtual int get(){return p;} };\nclass P2 : public P1 { public: int q; P2():q(6){} int get() override {return q;} };\nint main(){\n  Mid m; Leaf l; Other o;\n  Base* pm = &m; Base* pl = &l; Base* po = &o;\n  Mid* qm = dynamic_cast<Mid*>(pm);\n  Leaf* ql = dynamic_cast<Leaf*>(pl);\n  Mid* qlm = dynamic_cast<Mid*>(pl);\n  Leaf* qlf = dynamic_cast<Leaf*>(pm);\n  Other* qof = dynamic_cast<Other*>(pl);\n  Other* qo = dynamic_cast<Other*>(po);\n  Base* up = dynamic_cast<Base*>(pl);\n  Base* pn = 0;\n  Leaf* qn = dynamic_cast<Leaf*>(pn);\n  printf(\"%d %d %d %d %d %d %d %d %d\\n\", qm!=0, ql!=0, qlm!=0, qlf==0, qof==0, qo!=0, up!=0, qn==0, qo->o);\n  if(qm) printf(\"m%d \", qm->m);\n  if(ql) printf(\"l%d t%d \", ql->l, ql->tag());\n  if(qlm) printf(\"lm%d \", qlm->m);\n  if(up) printf(\"u%d\\n\", up->tag());\n  P2 pp2; P1* pp1 = &pp2;\n  P2* qpp = dynamic_cast<P2*>(pp1);\n  P1* pp0 = new P1();\n  P2* qpf = dynamic_cast<P2*>(pp0);\n  printf(\"%d %d %d\\n\", qpp!=0, qpp->q, qpf==0);\n  return 0;\n}\n"
