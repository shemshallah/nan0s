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
.str "extern \"C\" int printf(const char*,...);\nclass C {\npublic:\n  static int add(int a,int b){ return a+b; }\n  static int twice(int x);\n  static int val;\n  static int f(int a){ return a+1; }\n  static int f(int a,int b){ return a+b; }\n  static int get(){ return val + add(1,2); }\n  int inst(){ return add(3,4); }\nprivate:\n  static int secret(){ return 7; }\npublic:\n  int peek(){ return secret(); }\n};\nint C::twice(int x){ return x*2; }\nint C::val = 5;\nint main(){\n  C c; C *p = &c; C::val = 10;\n  printf(\"%d %d %d %d %d %d\\n\", C::add(2,3), C::twice(4), c.inst(), c.get(), p->add(1,1), C::val);\n  printf(\"%d %d %d\\n\", C::f(2), C::f(2,3), c.peek());\n  c.add(1,1);\n  printf(\"%d\\n\", p->twice(3));\n  return 0;\n}\n"
