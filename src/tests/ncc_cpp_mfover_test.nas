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
.str "extern \"C\" int printf(const char*,...);\nclass C {\npublic:\n  int x;\n  C(): x(10) {}\n  int add(int a){ return x + a; }\n  int add(int a, int b){ return x + a + b; }\n  int mul(int a){ return x * a; }\n  int get(){ return x; }\n  static int s_add(int a){ return a + 100; }\n  static int s_add(int a, int b){ return a + b + 200; }\n  static int s_sub(int a){ return a - 1; }\n};\nint (C::*gp)(int) = &C::add;\nint (C::*gp2)(int,int) = &C::add;\nint (*gsp)(int) = &C::s_add;\nint take_mp(int (C::*pm)(int), C& c, int k){ return (c.*pm)(k); }\nint take_sf(int (*f)(int), int v){ return f(v); }\nint call_arg(){\n  C c;\n  return take_mp(&C::add, c, 4) + take_mp(&C::mul, c, 2) + take_sf(&C::s_add, 5);\n}\nint (*pick_sf())(int){ return &C::s_sub; }\nint main(){\n  C c;\n  int (C::*p)(int) = &C::add;\n  int (C::*q)(int,int) = &C::add;\n  int (C::*r)() = &C::get;\n  int (C::*m)(int);\n  m = &C::mul;\n  int (*sf)(int) = &C::s_add;\n  int (*sf2)(int,int) = &C::s_add;\n  int (*sub)(int) = pick_sf();\n  sf = &C::s_add;\n  int (*sf3)(int) = 0;\n  sf3 = &C::s_add;\n  printf(\"%d %d %d %d\\n\", (c.*p)(5), (c.*q)(1,2), (c.*r)(), (c.*m)(3));\n  printf(\"%d %d %d %d\\n\", (c.*gp)(4), (c.*gp2)(1,1), take_mp(&C::add, c, 6), call_arg());\n  printf(\"%d %d %d %d %d %d\\n\", sf(5), sf2(3,4), sf3(7), gsp(1), sub(8), take_sf(&C::s_add, 9));\n  return 0;\n}\n"
