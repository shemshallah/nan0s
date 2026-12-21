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
.str "extern \"C\" int printf(const char*,...);\nstruct V {\n  int x;\n  V(int a):x(a){}\n  V operator+(const V& o){ return V(x + o.x); }\n  int operator-(const V& o){ return x - o.x; }\n  int operator==(const V& o){ return 40 + (x == o.x); }\n};\nstruct P {\n  int x;\n  P(int a):x(a){}\n  int operator+(P o){ return 100 + x + o.x; }\n};\nstruct Base { int b; Base(int a):b(a){} };\nstruct Mix { int m; Mix(int a):m(a){} };\nstruct D : Mix, Base { D(int a):Mix(a + 10),Base(a){} };\nstruct W {\n  int x;\n  W(int a):x(a){}\n  int operator+(const Base& b){ return 500 + x + b.b; }\n};\nint main(){\n  V a(5); V b(7);\n  int r = (a + b).x;\n  printf(\"a %d %d %d\\n\", r, a - b, a == b);\n  P p(8); P q(9);\n  printf(\"b %d\\n\", p + q);\n  W w(3); D d(6);\n  printf(\"c %d\\n\", w + d);\n  return 0;\n}\n"
