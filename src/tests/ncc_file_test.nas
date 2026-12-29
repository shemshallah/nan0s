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
.str "#line 1 \"ncc_input.c\"\nextern \"C\" int printf(const char*,...);\nint main(){\n  printf(\"a %s %d %d\\n\", __FILE__, (int)sizeof(__FILE__), __FILE__[0]);\n  char arr[] = __FILE__;\n  const char *p = __FILE__;\n  printf(\"b %s %d %s\\n\", arr, (int)sizeof(arr), p);\n#line 42 \"virtual/path.c\"\n  printf(\"c %s %d %d\\n\", __FILE__, __LINE__, (int)sizeof(__FILE__));\n  printf(\"d %s %d\\n\", __FILE__ + 8, __LINE__);\n#line 20\n  printf(\"e %s %d\\n\", __FILE__, __LINE__);\n  printf(\"f %s %d\\n\", __FILE__ \"!\", (int)sizeof(__FILE__ \"!\"));\n#line 30 \"x\\\"y.c\"\n  printf(\"g %s %d\\n\", __FILE__, __LINE__);\n  return 0;\n}\n"
