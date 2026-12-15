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
.str "extern \"C\" int printf(const char*,...);\nclass C {\npublic:\n  static int count;\n  static int init;\n  static const int N = 5;\n  int get(){ return count; }\n  int peek(){ return secret; }\n  void bump(){ count = count + 1; init = init + 2; }\nprivate:\n  static int secret;\n};\nint C::count = 0;\nint C::init = 10;\nint C::secret = 7;\nstruct S { static int inline_v = 3; };\nint main(){\n  C a; C *p = &a;\n  printf(\"%d %d %d %d\\n\", C::count, C::init, C::N, a.peek());\n  a.bump(); a.bump();\n  printf(\"%d %d %d %d\\n\", C::count, a.get(), C::init, p->peek());\n  C::count = 9; a.init = a.init + 1; p->count = p->count + 2;\n  printf(\"%d %d %d %d\\n\", C::count, a.get(), C::init, S::inline_v);\n  for (C::count = 0; C::count < 3; C::count = C::count + 1) { S::inline_v = S::inline_v + 1; }\n  printf(\"%d %d\\n\", C::count, S::inline_v);\n  return 0;\n}\n"
