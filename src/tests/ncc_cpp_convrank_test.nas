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
.str "extern \"C\" int printf(const char*,...);\nstruct A { int v; A():v(7){} operator int(){ return v; } };\nstruct B { operator double(){ return 2.5; } };\nstruct C { operator long long(){ return 123; } };\nstruct E { int v; E():v(4){} operator int&(){ return v; } };\nint f(double x){ return 100; }\nint f(int x){ return 200 + x; }\nint g(int x){ return 1; }\nint g(double x){ return 2; }\nint h(int x){ return 10; }\nint h(long long x){ return 20 + (int)x; }\nint k(A a){ return 300 + a.v; }\nint k(double x){ return 2; }\nint m(int x){ return 400 + x; }\nint m(double x){ return 2; }\nstruct M {\n  int r(double x){ return 100; }\n  int r(int x){ return 200 + x; }\n};\nint main(){\n  A a; B b; C c; E e;\n  printf(\"%d %d %d %d %d\\n\", f(a), g(b), h(c), k(a), m(e));\n  M mm;\n  printf(\"%d\\n\", mm.r(a));\n  return 0;\n}\n"
