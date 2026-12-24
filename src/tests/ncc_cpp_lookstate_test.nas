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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int b; B(int v):b(v){} };\nstruct Q { int q; Q(int v):q(v){} };\nstruct D : B { D(int v):B(v){} };\nstruct X { int x; X(int v):x(v){} operator B(){ return B(x+10); } };\nstruct MW {\n  int w;\n  MW(int v):w(v){}\n  int operator+(B b){ return 1000 + w*100 + b.b; }\n  int operator+(int r){ return 2000 + w*100 + r; }\n  int operator-(Q q){ return 3000 + w*100 + q.q; }\n  int operator-(double d){ return 4000 + w*100 + (int)d; }\n};\nstruct MW2 {\n  int w;\n  MW2(int v):w(v){}\n  int operator+(int r){ return 5000 + w*100 + r; }\n  int operator+(B b){ return 6000 + w*100 + b.b; }\n  int operator+(Q q){ return 7000 + w*100 + q.q; }\n};\nstruct MR {\n  int w;\n  MR(int v):w(v){}\n  int operator+(B b){ return 8000 + w*100 + b.b; }\n  int operator+(const Q& q){ return 9000 + w*100 + q.q; }\n};\nstruct CB {\n  int c;\n  CB(B b):c(100 + b.b){}\n  CB(int x):c(200 + x){}\n  CB(Q q):c(300 + q.q){}\n};\nstruct CBR {\n  int c;\n  CBR(int x):c(400 + x){}\n  CBR(B b):c(500 + b.b){}\n  CBR(Q q):c(600 + q.q){}\n};\nint main(){\n  MW mw(2); MW2 m2(3);\n  B b(5); Q q(6); D d(7); X x(4);\n  printf(\"a %d %d %d %d\\n\", mw + b, mw + 9, mw - q, mw - 2);\n  printf(\"b %d %d %d\\n\", m2 + b, m2 + 9, m2 + q);\n  printf(\"c %d %d %d\\n\", mw + x, m2 + x, m2 + d);\n  MR mr(4);\n  printf(\"f %d %d\\n\", mr + b, mr + q);\n  CB c1(b), c2(9), c3(q), c4(x), c5(d);\n  printf(\"d %d %d %d %d %d\\n\", c1.c, c2.c, c3.c, c4.c, c5.c);\n  CBR r1(b), r2(9), r3(q), r4(x), r5(d);\n  printf(\"e %d %d %d %d %d\\n\", r1.c, r2.c, r3.c, r4.c, r5.c);\n  return 0;\n}\n"
