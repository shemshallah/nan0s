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
.str "#define X 99\n#define RSTR R\"(X #define Y 1 )\"\n#define H(x) R\"(x)\"\n#define I(x) R\"d(a\"x)b)d\"\n#define TAKE(a,b) ((int)sizeof(a) + (b))\nextern \"C\" int printf(const char*,...);\nstruct S { char s[4]; };\nchar g[] = R\"(hi)\";\nchar16_t gw[] = uR\"(aé)\";\nchar32_t g32[] = UR\"(aé😀)\";\nchar g8[] = u8R\"(hé)\";\nint main(){\n  int R = 5; int uR = 6;\n  const char *a = H(5);\n  const char *b = I(7);\n  int c = TAKE(R\"d(a\"b,c)d\", 3);\n  const char *d = R\"a\"b(q\"z)a\"b\";\n  const char *e = R\"(line1\r\nline2)\";\n  const char *f = R\"(\\u0041\\\\n)\";\n  struct S s = { R\"(abc)\" };\n  printf(\"a [%s]\\n\", a);\n  printf(\"b [%s]\\n\", b);\n  printf(\"c %d %d %d %d\\n\", c, X, R, uR);\n  printf(\"d [%s]\\n\", d);\n  printf(\"e %d %d %d %d\\n\", (int)sizeof(R\"(line1\r\nline2)\"), (int)e[5], (int)e[6], (int)e[7]);\n  printf(\"f [%s] %d\\n\", f, (int)sizeof(f));\n  printf(\"g %d %s %d %d\\n\", (int)sizeof(g), g, (int)sizeof(gw), (int)gw[3]);\n  printf(\"h %d %d %d %d %d\\n\", (int)sizeof(g32), (int)g32[0], (int)g32[1], (int)g32[2], (int)g32[3]);\n  printf(\"i %d %d %d %d\\n\", (int)sizeof(g8), (int)(unsigned char)g8[0], (int)(unsigned char)g8[1], (int)(unsigned char)g8[2]);\n  printf(\"j %s\\n\", RSTR);\n  printf(\"k [%s]\\n\", s.s);\n  return 0;\n}\n"
