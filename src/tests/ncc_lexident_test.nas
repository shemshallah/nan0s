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
.str "#include <stddef.h>\nint printf(const char*,...);\nstruct L1 { int x; int L2; };\nenum E { L0 = 2, L4 = 5 };\nint L5 = 3;\nint funcL1(int L6) { return L6 + L5 + L4; }\nint main(void) {\n  struct L1 L7 = { 4, 6 };\n  int L8[3] = { 1, 2, 3 };\n  int L9x = L0 + L8[2];\n  wchar_t w[] = L\"hi\";\n  int wl = (int)L'Z';\n  printf(\"%d %d %d %d %d %d %d\\n\", L7.x, L7.L2, funcL1(5), L9x, (int)w[0], (int)w[2], wl);\n  return 0;\n}\n"
