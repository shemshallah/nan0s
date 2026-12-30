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
.str "extern \"C\" int printf(const char*,...);\nstruct S16 { char16_t v[3]; };\nchar g1[] = \"a\" \"b\";\nchar16_t g16[] = \"a\" u\"b\";\nchar32_t g32[] = \"a\" U\"b\";\nwchar_t gw[] = L\"a\" \"b\";\nchar gu8[] = \"a\" u8\"b\";\nstruct S16 gs = { \"a\" u\"b\" };\nint main(){\n  const char *p = \"a\" u8\"b\";\n  const char16_t *q = \"a\" u\"b\";\n  const char32_t *r = \"a\" U\"b\";\n  const wchar_t *s = \"a\" L\"b\";\n  char l1[] = \"x\" \"y\";\n  char16_t l16[] = \"x\" u\"y\";\n  char16_t l16b[] = u\"x\" \"y\";\n  char32_t l32b[] = U\"x\" \"y\";\n  wchar_t lwb[] = L\"x\" \"y\";\n  struct S16 ls = { \"m\" u\"n\" };\n  char u8l[] = u8\"a\" \"b\";\n  char16_t e16[] = u\"a\" \"\\U0001F600\";\n  printf(\"a %d %d %d %d %d\\n\", (int)sizeof(\"a\" u\"b\"), (int)sizeof(\"a\" U\"b\"), (int)sizeof(\"a\" L\"b\"), (int)sizeof(\"a\" u8\"b\"), (int)sizeof(g1));\n  printf(\"b %d %d %d %d %d %d\\n\", (int)sizeof(g16), (int)sizeof(g32), (int)sizeof(gw), (int)sizeof(gu8), (int)sizeof(l1), (int)sizeof(l16));\n  printf(\"c %d %d %d %d %d %d\\n\", (int)p[0], (int)p[1], (int)p[2], (int)q[0], (int)q[1], (int)q[2]);\n  printf(\"d %d %d %d %d %d %d\\n\", (int)r[0], (int)r[1], (int)r[2], (int)s[0], (int)s[1], (int)s[2]);\n  printf(\"e %d %d %d %d %d %d\\n\", (int)g16[0], (int)g16[2], (int)g32[1], (int)gw[2], (int)gu8[1], (int)l1[1]);\n  printf(\"f %d %d %d %d %d %d\\n\", (int)l16[1], (int)ls.v[0], (int)ls.v[2], (int)gs.v[0], (int)gs.v[2], (int)u8l[1]);\n  printf(\"g %d %d %d %d %d %d\\n\", (int)sizeof(l16b), (int)l16b[1], (int)sizeof(l32b), (int)l32b[1], (int)sizeof(lwb), (int)lwb[1]);\n  printf(\"h %d %d %d %d %d\\n\", (int)sizeof(e16), (int)e16[0], (int)e16[1], (int)e16[2], (int)e16[3]);\n  return 0;\n}\n"
