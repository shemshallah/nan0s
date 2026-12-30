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
.str "extern \"C\" int printf(const char*,...);\nconst int cf(int x){ return x+1; }\nconst int cfn(int x) noexcept { return x+2; }\nint ig(int x){ return x+3; }\ntypedef const int CF(int);\nusing CP = const int (*)(int);\nCF *pf = cf;\nCP pp = cf;\nstruct C {\n  const int m(int x){ return x+1; }\n  int n(int x){ return x+2; }\n  const int cm(int x) const { return 10; }\n  static const int sm(){ return 6; }\n  const int out();\n  friend const int fr(C&);\n};\nconst int C::out(){ return 7; }\nconst int fr(C& c){ return 8; }\nstruct S {\n  static const int (*fp)(int);\n  static int (*gp)(int);\n  static const int (C::*mf)(int);\n  static int (C::*mn)(int);\n  const int (*ff)(int);\n  int (*gf)(int);\n};\nconst int (*S::fp)(int) = cf;\nint (*S::gp)(int) = ig;\nconst int (C::*S::mf)(int) = &C::m;\nint (C::*S::mn)(int) = &C::n;\nstruct CV { operator const int(); };\nCV::operator const int(){ return 9; }\nint main(){\n  C c; S s; CV cv;\n  const int (C::*mp)(int) const = &C::cm;\n  const int (*sp)() = &C::sm;\n  const int (*nfp)(int) noexcept = cfn;\n  s.ff = cf; s.gf = ig;\n  int xcv = cv;\n  printf(\"a %d %d %d %d\\n\", (*S::fp)(1), (*S::gp)(1), (c.*(S::mf))(2), (c.*(S::mn))(2));\n  printf(\"b %d %d %d %d\\n\", c.cm(1), s.ff(3), s.gf(3), pf(4));\n  printf(\"c %d %d %d %d\\n\", (*pp)(5), (*nfp)(5), sp(), fr(c));\n  printf(\"d %d %d %d\\n\", (c.*mp)(2), c.out(), xcv);\n  return 0;\n}\n"
