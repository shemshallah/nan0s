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
.str "extern \"C\" int printf(const char*,...);\nint show(char *p){ return p[0]; }\nint showc(const char *p){ return p[0]; }\nint pick(char *p){ return 1; }\nint pick(const char *p){ return 2; }\nvoid allow_mut(char *p){ p[0] = 'X'; }\nint main(){\n  const char *cp = \"abc\";\n  char *mp = \"xyz\";\n  char arr[] = \"hello\";\n  arr[0] = 'H';\n  if (0) allow_mut(mp);\n  const wchar_t *wp = L\"ABCD\";\n  const char16_t *u16p = u\"EF\";\n  const char32_t *u32p = U\"GH\";\n  const char *u8p = u8\"IJ\";\n  printf(\"a %d %d %d %d\\n\", cp[1], *cp, \"klm\"[2], (\"nop\"+1)[1]);\n  printf(\"b %s %s %d %d\\n\", arr, mp, show(\"qrs\"), showc(\"tuv\"));\n  printf(\"c %d %d %d %d %d\\n\", pick(\"abc\"), pick(mp), (int)wp[2], (int)u16p[1], (int)u32p[0]);\n  printf(\"d %d %d %d %c\\n\", (int)sizeof(\"abc\"), (int)sizeof(u8\"xy\"), (int)u8p[0], (char)u8p[1]);\n  return 0;\n}\n"
