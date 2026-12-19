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
.str "extern \"C\" int printf(const char*,...);\ntypedef int I;\ntypedef int* IP;\nint main(){\n  double d = 3.7;\n  int i = 7;\n  printf(\"cast %d %d %d %d\\n\", int(d), int(-2.9), int(double(i)), int(float(3.9)));\n  printf(\"nested %d\\n\", int(double(int(3.9))));\n  long long big = (long long)123456;\n  printf(\"ll %d\\n\", (int)big == 123456);\n  I alias = I(d);\n  double dz = double();\n  printf(\"alias %d %d %d\\n\", alias, int(), (int)dz);\n  printf(\"narrow %d %d %d\\n\", (int)char(65), (int)(unsigned char)(255), (int)short(123));\n  int v = 9;\n  IP p = IP(&v);\n  printf(\"ptr %d\\n\", *p);\n  unsigned long ul = (unsigned long)70000;\n  printf(\"ul %d\\n\", (int)ul);\n  return 0;\n}\n"
