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
.str "extern \"C\" int printf(const char*,...);\nstruct Inc {\n  int v;\n  Inc(int a):v(a){}\n};\nstruct Acc {\n  int x;\n  Acc(int a):x(a){}\n  Acc& operator+=(const Inc& i){ x = x + i.v; return *this; }\n  Acc& operator-=(Inc i){ x = x - i.v; return *this; }\n};\nstruct MBase { int b; MBase(int a):b(a){} };\nstruct MMix { int m; MMix(int a):m(a){} };\nstruct MDer : MMix, MBase { MDer(int a):MMix(a+10),MBase(a){} };\nstruct MAcc { int x; MAcc(int a):x(a){} MAcc& operator+=(const MBase& b){ x = x + b.b; return *this; } };\nstruct FAcc { int x; FAcc(int a):x(a){} };\nstruct Mix { int mix; Mix(int a):mix(a){} };\nstruct Base { int b; Base(int a):b(a){} };\nstruct DInc : Mix, Base { int d; DInc(int a):Mix(a+100),Base(a),d(a){} };\nFAcc& operator+=(FAcc& a, const Base& i){ a.x = a.x + i.b; return a; }\nFAcc& operator-=(FAcc& a, Base i){ a.x = a.x - i.b; return a; }\nint main(){\n  Acc a(10);\n  Inc i(3);\n  a += i;\n  printf(\"a %d\\n\", a.x);\n  a -= i;\n  printf(\"b %d\\n\", a.x);\n  int q = (a += Inc(4)).x;\n  printf(\"c %d %d\\n\", a.x, q);\n  a -= Inc(2);\n  printf(\"d %d\\n\", a.x);\n  MAcc ma(5);\n  MDer md(7);\n  ma += md;\n  printf(\"e %d\\n\", ma.x);\n  FAcc fa(10);\n  DInc di(6);\n  fa += di;\n  printf(\"f %d\\n\", fa.x);\n  Base bb(3);\n  fa += bb;\n  printf(\"g %d\\n\", fa.x);\n  fa -= bb;\n  printf(\"h %d\\n\", fa.x);\n  int fq = (fa += Base(5)).x;\n  printf(\"i %d %d\\n\", fa.x, fq);\n  return 0;\n}\n"
