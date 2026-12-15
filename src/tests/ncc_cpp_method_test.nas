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
.str "extern \"C\" int printf(const char*,...);\nclass Point {\npublic:\n  int x; int y;\n  int sum();\n  void set(int a, int b);\n  int scaled(int k){ return sum() * k; }\n  int fact(int n);\n};\nclass Box {\npublic:\n  Point p; int tag;\n  int score(){ return p.sum() + tag; }\n};\nint Point::sum(){ return x + y; }\nvoid Point::set(int a, int b){ this->x = a; this->y = b; }\nint Point::fact(int n){ if (n <= 1) return 1; return n * fact(n-1); }\nint main(){\n  Point a; a.set(3,4); Point *q=&a;\n  printf(\"%d %d %d %d\\n\", a.sum(), q->sum(), a.scaled(5), a.fact(5));\n  Box b; b.p.set(10,20); b.tag=7;\n  printf(\"%d %d\\n\", b.p.sum(), b.score());\n  printf(\"%d\\n\", b.p.scaled(2) + a.scaled(3));\n  int i; int t=0; for(i=0;i<4;i++) t = t + a.scaled(i);\n  printf(\"%d\\n\", t);\n  return 0;\n}\n"
