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
.str "#define LNO 77\n#define FNAME \"macro_file.c\"\n#define ID(x) x\n#define CATNAME \"cat.c\"\n#line ID(LNO) ID(FNAME)\nextern \"C\" int printf(const char*,...);\nint main(){\n  printf(\"a %s %d\\n\", __FILE__, __LINE__);\n#if 0\n#define SKIPNUM 999\n#line SKIPNUM \"skip.c\"\n#endif\n#line LNO CATNAME\n  printf(\"b %s %d\\n\", __FILE__, __LINE__);\n#line LNO\n  printf(\"c %s %d\\n\", __FILE__, __LINE__);\n  return 0;\n}\n"
