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
.str "extern \"C\" int printf(const char*,...);\nclass Base { public: int b; Base():b(1){printf(\"B\");} virtual ~Base(){printf(\"~B\");} virtual int who(){return 10;} virtual int calc(){return b;} };\nclass Mix1 { public: int m1; Mix1():m1(2){printf(\"M1\");} ~Mix1(){printf(\"~M1\");} int get1(){return m1+100;} };\nclass Mix2 { public: int m2; Mix2():m2(3){printf(\"M2\");} ~Mix2(){printf(\"~M2\");} int get2(){return m2+200;} };\nclass D : public Base, public Mix1, public Mix2 {\n public: int d;\n D():d(4){printf(\"D\");}\n ~D(){printf(\"~D\");}\n int who() override { return 20; }\n int calc() override { return b+m1+m2+d; }\n virtual int extra(){ return d*10; }\n int mix(){ return get1()+get2(); }\n};\nclass VMix : public Mix1, public Mix2 {\n public: int v;\n VMix():v(5){printf(\"V\");}\n ~VMix(){printf(\"~V\");}\n virtual int tag(){return v;}\n int total(){return get1()+get2()+v;}\n};\nint main(){\n  D d;\n  Base* pb = &d;\n  printf(\"|%d %d %d %d|\", pb->who(), pb->calc(), d.who(), d.calc());\n  printf(\"%d %d %d|\", d.extra(), d.get1(), d.mix());\n  D* pd = dynamic_cast<D*>(pb);\n  printf(\"%d %d %d|\", pd == &d, pd != 0, d.m2);\n  Base* pn = new D();\n  printf(\"%d|\", pn->who());\n  delete pn;\n  printf(\"|\");\n  VMix vm;\n  printf(\"%d %d %d|\", vm.tag(), vm.total(), vm.get2());\n  return 0;\n}\n"
