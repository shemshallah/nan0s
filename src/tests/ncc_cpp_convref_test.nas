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
.str "extern \"C\" int printf(const char*,...);\nclass Mut {\npublic:\n  int v;\n  Mut(): v(0) {}\n  Mut(int& x){ x = x + 10; v = x; }\n};\nclass MutOp {\npublic:\n  int v;\n  MutOp(): v(0) {}\n  MutOp(int& x){ x = x + 20; v = x; }\n  MutOp& operator=(const MutOp& o){ v = o.v; return *this; }\n};\nint main(){\n  int k = 5;\n  Mut m = k;\n  printf(\"%d %d\\n\", k, m.v);\n  int j = 7;\n  Mut n; n = j;\n  printf(\"%d %d\\n\", j, n.v);\n  int i = 2;\n  MutOp p; p = i;\n  printf(\"%d %d\\n\", i, p.v);\n  int z = 3;\n  MutOp q = z;\n  printf(\"%d %d\\n\", z, q.v);\n  return 0;\n}\n"
