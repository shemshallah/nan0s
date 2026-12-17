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
.str "extern \"C\" int printf(const char*,...);\nint g = 0;\nint bump(int v){ g = g + v; printf(\"g%d\", g); return g; }\nstruct IA { int ia; IA():ia(1){printf(\"ia\");} ~IA(){printf(\"~ia\");} int fia(){return ia+10;} };\nstruct IB { int ib; IB():ib(2){printf(\"ib\");} ~IB(){printf(\"~ib\");} int fib(){return ib+20;} };\nstruct IC : IA, IB { int ic; };\nstruct A { int a; A():a(1){printf(\"A\");} ~A(){printf(\"~A\");} int fa(){return a+10;} };\nstruct B { int b; B():b(2){printf(\"B\");} ~B(){printf(\"~B\");} int fb(){return b+20;} };\nstruct C : A, B { int c; C():c(3){printf(\"C\");} ~C(){printf(\"~C\");} int fc(){return a+b+c;} };\nstruct D : C { int d; D():d(4){printf(\"D\");} ~D(){printf(\"~D\");} int fd(){return a+b+c+d;} };\nstruct PA { int pa; PA(int x):pa(x){printf(\"pa%d\",pa);} ~PA(){printf(\"~pa\");} };\nstruct PB { int pb; PB(int x):pb(x){printf(\"pb%d\",pb);} ~PB(){printf(\"~pb\");} };\nstruct PC : PA, PB { int pc; PC(): PB(bump(2)), PA(bump(1)), pc(30){printf(\"pc%d\",pc);} ~PC(){printf(\"~pc\");} };\nstruct BaseP { protected: int pv; public: BaseP():pv(8){} };\nstruct UseP : IB, BaseP { int getp(){ return pv + 1; } };\nint sumB(B& b){ return b.fb(); }\nB* asB(D* p){ return p; }\nC gc;\nint main(){\n  IC ic; ic.ic = 5;\n  printf(\"|%d %d %d|\", ic.ia, ic.ib, ic.ic);\n  D d;\n  B* pb = &d; C* pc = &d;\n  printf(\"%d %d %d %d|\", d.a, pb->fb(), pc->fc(), d.fd());\n  printf(\"%d %d|\", sumB(d), asB(&d)->fb());\n  C* n = new C();\n  printf(\"%d|\", n->fc());\n  delete n;\n  printf(\"|\");\n  PC q;\n  printf(\"|\");\n  UseP u;\n  printf(\"%d|\", u.getp());\n  return 0;\n}\n"
