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
.str "int before = __LINE__;\n#if 0\n#line bad\n#line 999\n#error skipped\n#if 1\n#error nested skipped\n#endif\n#endif\nint after = __LINE__;\n#line 40\nint line_after = __LINE__;\n#line 100 \"virtual.c\"\nenum E { ENUM_LINE = __LINE__ };\nint arr[__LINE__ - 99];\n#line 500\nint printf(const char*,...);\nint main(void) {\n  unsigned long long probe = 7ULL;\n#line 600 \"named.c\"\n  int a = __LINE__;\n  int b = __LINE__;\n  printf(\"%d %d %d %d %d %d %d %d %d\\n\", before, after, line_after, ENUM_LINE, (int)sizeof(arr), a, b, (int)__LINE__, (int)probe);\n  return 0;\n}\n"
