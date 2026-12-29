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
.str "extern \"C\" int printf(const char*,...);\nint inc(int x){ return x + 1; }\nint dec(int x){ return x - 1; }\nint add(int a, int b){ return a + b; }\nint mul(int a, int b){ return a * b; }\nstruct S {\n  static int (*fp)(int);\n  static int (* const cfp)(int);\n  static int (*bp)(int,int);\n  static int (*zero)(int);\n  inline static int (*inline_fp)(int) = inc;\n  inline static int (* const inline_cfp)(int) = dec;\n  int apply(int x){ return (*fp)(x); }\n  friend int call_secret(int x);\n  friend void set_secret(int (*p)(int));\nprivate:\n  static int (*secret)(int);\n};\nint (*S::fp)(int) = inc;\nint (* const S::cfp)(int) = dec;\nint (*S::bp)(int,int) = add;\nint (*S::zero)(int);\nint (*S::secret)(int) = inc;\nint call_secret(int x){ return (*S::secret)(x) + 10; }\nvoid set_secret(int (*p)(int)){ S::secret = p; }\nstruct Outer {\n  struct Inner {\n    static int (*fp)(int);\n  };\n};\nint (*Outer::Inner::fp)(int) = dec;\nstruct In {\n  inline static int (*fp)(int) = inc;\n  inline static int (* const cfp)(int) = dec;\n};\nint main(){\n  S s; S *sp = &s;\n  printf(\"a %d %d %d %d\\n\", (*S::fp)(4), (*S::cfp)(4), (*S::bp)(3,4), (*S::inline_fp)(5));\n  printf(\"b %d %d %d %d\\n\", (*S::inline_cfp)(5), S::zero == 0, s.apply(6), call_secret(7));\n  printf(\"c %d %d %d %d\\n\", (*Outer::Inner::fp)(8), (*In::fp)(9), (S::fp)(2), (S::cfp)(2));\n  printf(\"d %d %d %d %d\\n\", (int)sizeof(S::fp), (int)sizeof(S::bp), (int)sizeof(S::zero), (int)sizeof(Outer::Inner::fp));\n  S::fp = dec;\n  S::bp = mul;\n  set_secret(dec);\n  printf(\"e %d %d %d %d\\n\", (*S::fp)(10), (*S::bp)(3,4), s.apply(1), call_secret(0));\n  sp->bp = add;\n  printf(\"f %d %d\\n\", (sp->bp)(5,6), (*S::fp)(0));\n  return 0;\n}\n"
