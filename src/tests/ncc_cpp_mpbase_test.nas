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
.str "extern \"C\" int printf(const char*,...);\nstruct A { int a; A():a(1){} int fa(){return a+10;} };\nstruct B { int b; B():b(2){} int fb(){return b+20;} };\nstruct C : A, B { int c; C():c(3){} int fc(){return c;} };\nint use(C& obj, int (B::*pm)(), int B::*mf){\n  return (obj.*pm)() + obj.*mf;\n}\nint main(){\n  C obj;\n  int B::*mb = &B::b;\n  int (B::*pfb)() = &B::fb;\n  int (A::*pfa)() = &A::fa;\n  printf(\"%d %d|\", (obj.*pfb)(), obj.*mb);\n  C* cp = &obj;\n  printf(\"%d %d|\", (cp->*pfb)(), cp->*mb);\n  B* bp = &obj;\n  printf(\"%d %d|\", (bp->*pfb)(), bp->*mb);\n  printf(\"%d %d\\n\", use(obj, pfb, mb), (obj.*pfa)());\n  return 0;\n}\n"
