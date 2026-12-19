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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int v; B():v(0){} B(int x):v(x){} };\nstruct A { int x; A():x(11){} operator B(){ return B(7); } };\nint gsink = 0;\nvoid sink(B b){ gsink = b.v; }\nB makeB(){ A a; return a; }\nint main(){\n  A a;\n  B b = a;\n  B c; c = a;\n  sink(a);\n  B d = makeB();\n  printf(\"%d %d %d %d\\n\", b.v, c.v, gsink, d.v);\n  return 0;\n}\n"
