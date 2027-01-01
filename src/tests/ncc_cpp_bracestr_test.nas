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
.str "extern \"C\" int printf(const char*,...);\nstruct F { char s[4] = {\"abc\"}; };\nstruct S { char s[4]; };\nchar g[4] = {\"abc\"};\nchar g2[4] = {\"ab\" \"c\"};\nchar g3[2][4] = {{\"abc\"}, {\"x\"}};\nchar g4[2][4] = {\"abc\", \"x\"};\nchar16_t gw[4] = {u\"abc\"};\nchar32_t gu[4] = {U\"abc\"};\nwchar_t gl[4] = {L\"abc\"};\nconst char* gp[2] = {\"abc\", \"def\"};\nchar gu1[] = {\"abc\"};\nchar gu2[] = {\"ab\" \"cd\"};\nint main(){\n  char l[4] = {\"abc\"};\n  static char sl[4] = {\"xyz\"};\n  char l2[4] = {\"ab\" \"c\"};\n  char l3[4] = {\"ab\",};\n  char lr[2][4] = {{\"abc\"}, {\"x\"}};\n  char le[2][4] = {\"abc\", \"x\"};\n  char16_t lw[4] = {u\"abc\"};\n  char z[4] = {};\n  char pz[4] = {0};\n  char lu[] = {\"wxyz\"};\n  int ai[] = {1,2};\n  int bi[2] = {5,6};\n  F f;\n  S x = {{\"abc\"}};\n  S y = {\"abc\"};\n  printf(\"%c%c%c|%c%c%c|%c%c%c|%c%c|%d,%d,%d,%d,%d,%d,%d,%d\\n\",\n    g[0],g[1],g[2], g2[0],g2[1],g2[2], g3[0][2],g4[0][1],g4[1][0],\n    (char)gw[1],(char)gu[2], g3[1][0], (int)gl[1], (int)(gp[1][1]=='e'),\n    z[0], (int)gw[0], (int)sizeof(gu1), (int)sizeof(gu2), pz[3]);\n  printf(\"%c%c%c|%c%c%c|%c%c%c|%c%c|%c%c|%c%c|%c%c|%c%c|%d,%d,%d,%d,%d,%d,%d\\n\",\n    l[0],l[1],l[2], sl[0],sl[1],sl[2], l2[0],l2[1],l2[2], l3[0],l3[1],\n    lr[0][2],le[0][1], le[1][0],(char)lw[1], f.s[0],f.s[2], x.s[1],y.s[2],\n    (int)lw[2], (int)gw[2], (int)gu[1], (int)sizeof(lu), ai[1], bi[0], bi[1]);\n  return 0;\n}\n"
