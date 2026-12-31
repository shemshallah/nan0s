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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int x; };\nstruct D : B {\n  int x, y;\n  static int s;\n  int (*p)[3];\n  static int (*sp)[3];\n  int g();\n};\nint D::s = 5;\nint D::g() { return x + y + s; }\nint main(){ D d; d.x = 3; d.y = 4; printf(\"%d\\n\", d.g()); return 0; }\n"
