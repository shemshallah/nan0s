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
.str "extern \"C\" int printf(const char*,...);\nint caf\\u00e9 = 5;\nint \\u03b1\\u03b2 = 3;\nint main(){\n  const char *s = \"a\\u263Ab\";\n  const char *t = \"\\u0041\\u00e9\";\n  const char *u = \"\\U0001F600\";\n  wchar_t w[] = L\"x\\u263Ay\";\n  wchar_t wf[6] = L\"\\u263A\";\n  const char *raw = \"café\";\n  int \\u03bb = 7;\n  int n = (int)sizeof(\"\\u263A\");\n  int wc = (int)L'\\u263A';\n  int cc = (int)'\\u0041';\n  printf(\"a %d %d %d %d %d\\n\", caf\\u00e9, café, \\u03b1\\u03b2, \\u03bb, (int)sizeof(\"é\"));\n  printf(\"b %d %d %d %d %d %d\\n\", (int)(unsigned char)s[1], (int)(unsigned char)s[2], (int)(unsigned char)s[3], (int)w[1], (int)(unsigned char)u[0], (int)(unsigned char)u[3]);\n  printf(\"c %d %d %d %d %d %d %d %d %d %s %s\\n\", n, wc, cc, (int)sizeof(w), (int)w[0], (int)w[2], (int)w[3], (int)sizeof(wf), (int)wf[0], t, raw);\n  return 0;\n}\n"
