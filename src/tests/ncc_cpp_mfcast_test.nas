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
.str "extern \"C\" int printf(const char*,...);\nclass C {\npublic:\n  int x;\n  C(): x(5) {}\n  int add(int a){ return x + a; }\n  int add(int a, int b){ return x + a + b; }\n  static int s_add(int a){ return a + 100; }\n  static int s_add(int a, int b){ return a + b + 200; }\n  int get(){ return x; }\n};\nint main(){\n  C c;\n  int (C::*p)(int) = static_cast<int (C::*)(int)>(&C::add);\n  int (C::*q)(int,int) = static_cast<int (C::*)(int,int)>(&C::add);\n  int (*sf)(int) = static_cast<int (*)(int)>(&C::s_add);\n  int (*sf2)(int,int) = static_cast<int (*)(int,int)>(&C::s_add);\n  int (C::*cp)(int) = (int (C::*)(int))&C::add;\n  int (*cs)(int) = (int (*)(int))&C::s_add;\n  int (C::*r)() = static_cast<int (C::*)()>(&C::get);\n  printf(\"%d %d %d %d %d %d %d\\n\", (c.*p)(3), (c.*q)(1,2), (c.*cp)(4), (c.*r)(), sf(5), sf2(6,7), cs(8));\n  return 0;\n}\n"
