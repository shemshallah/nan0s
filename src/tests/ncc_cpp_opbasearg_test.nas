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
.str "extern \"C\" int printf(const char*,...);\nstruct Mix { int m; Mix(int a):m(a){} };\nstruct Base { int b; Base(int a):b(a){} };\nstruct D : Mix, Base { int d; D(int a):Mix(a+100),Base(a),d(a){} };\nint operator+(const Base& x, int y){ return 100 + x.b + y; }\nint operator+(int y, const Base& x){ return 200 + y + x.b; }\nint operator-(const Base& x){ return 300 + x.b; }\nint main(){\n  D d(7);\n  int z = 3;\n  printf(\"a %d %d %d\\n\", d + z, z + d, -d);\n  Base& rb = d;\n  printf(\"b %d\\n\", rb.b);\n  return 0;\n}\n"
