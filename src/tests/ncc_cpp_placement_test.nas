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
.str "extern \"C\" int printf(const char*,...);\nclass P {\npublic:\n  int x;\n  P(){ x = 11; }\n  P(int v){ x = v; }\n};\nint main(){\n  char buf[64];\n  int* a = new (buf) int(42);\n  printf(\"%d\\n\", *a);\n  *a = *a + 5;\n  printf(\"%d\\n\", *a);\n  int* b = new (buf + 8) int;\n  *b = 9;\n  printf(\"%d\\n\", *b);\n  P* p = new (buf) P;\n  printf(\"%d\\n\", p->x);\n  P* q = new (buf) P(23);\n  printf(\"%d\\n\", q->x);\n  int* h = new int(7);\n  printf(\"%d\\n\", *h);\n  delete h;\n  return 0;\n}\n"
