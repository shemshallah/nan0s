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
.str "#define F(\\u03b2) ((\\u03b2) + 1)\n#define G(β) ((\\u03b2) * 2 + β)\n#define H(\\u03b2) #\\u03b2\n#define I(β) #β\n#define J(\\u03b2) (#\\u03b2 \":x\")\n#define K(\\u03b2) ((\\u03b2) * 3)\n#define L(\\u03b1,\\u03b2) ((\\u03b1) * 10 + β)\nextern \"C\" int printf(const char*,...);\nint main(){\n  printf(\"a %d %d %d %d %d\\n\", F(3), G(4), F(5), K(6), L(1,2));\n  printf(\"b %s %s %s\\n\", H(hello), I(world), J(ok));\n  return 0;\n}\n"
