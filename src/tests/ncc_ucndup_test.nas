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
.str "#define CAT(a,\\u03b1) a ## \\u03b1\n#define CAT2(\\u03b1,\\u03b2) \\u03b1 ## \\u03b2\n#define SUM(\\u03b1,\\u03b2) ((\\u03b1) + (\\u03b2))\n#define MIX(café,\\u00e8) ((café) * (\\u00e8))\n#define STR(\\u03b1) #\\u03b1\n#if 0\n#define BAD(x,x) x\n#endif\n#define TEMP(x,y) ((x)-(y))\n#undef TEMP\n#define TEMP(a,b,c) ((a)+(b)+(c))\nextern \"C\" int printf(const char*,...);\nint xy = 12;\nint foobar = 34;\nint pre_mid = 56;\nint main(){\n  int café = 7;\n  int è = 3;\n  printf(\"a %d %d %d\\n\", CAT(x,y), CAT2(foo,bar), CAT(pre,_mid));\n  printf(\"b %d %d %s\\n\", SUM(20,22), MIX(café,è), STR(hello));\n  printf(\"c %d\\n\", TEMP(1,2,3));\n  return 0;\n}\n"
