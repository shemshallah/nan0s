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
.str "#define T \"??=??/??'\"\nextern \"C\" int printf(const char*,...);\nint main(){\n  const char *s = \"??=??(??)??!??'??<??>??/??-\";\n  const char *u = u8\"??/??=\";\n  const char *r = R\"(??=??/??')\";\n  // comment trigraph ??/ at line end\n  int visible = 7;\n  /* block ??= ??/ ??' ??< */\n  printf(\"a [%s] %d %d\\n\", s, (int)sizeof(\"??=??/\"), visible);\n  printf(\"b [%s] [%s] [%s]\\n\", u, r, T);\n  return 0;\n}\n"
