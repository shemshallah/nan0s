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
.str "extern \"C\" int printf(const char*,...);\nconst int ci = 41;\nint gi = 42;\nint *gpi[2];\nconst int *gpc[2];\nconst int *const pci = &ci;\nint *const pi = &gi;\nconst int *rc(int x) noexcept { return &ci; }\nint *rm(int x) noexcept { return &gi; }\nconst int *const *rpp(int x){ return &pci; }\nint *const *rpi(int x){ return &pi; }\nstruct C {\n  const int *m(int x){ return &ci; }\n};\nstruct S {\n  static const int *(*fp)(int);\n  static int *(*vp)(int);\n  static const int *(* const cfp)(int);\n  static const int *(*nfp)(int) noexcept;\n  static const int *const *(*a)(int);\n  static int *const *(*b)(int);\n  static const int *(*arr[2])(int);\n  static const int *(* const carr[2])(int);\n  static const int *(C::*mf)(int);\n  static const int *(*pa)[2];\n  static int *(*pb)[2];\n};\nconst int *(*S::fp)(int) = rc;\nint *(*S::vp)(int) = rm;\nconst int *(* const S::cfp)(int) = rc;\nconst int *(*S::nfp)(int) noexcept = rc;\nconst int *const *(*S::a)(int) = rpp;\nint *const *(*S::b)(int) = rpi;\nconst int *(*S::arr[2])(int) = { rc, rc };\nconst int *(* const S::carr[2])(int) = { rc, rc };\nconst int *(C::*S::mf)(int) = &C::m;\nconst int *(*S::pa)[2] = &gpc;\nint *(*S::pb)[2] = &gpi;\nstruct Outer {\n  struct Inner {\n    static const int *(*fp)(int);\n  };\n};\nconst int *(*Outer::Inner::fp)(int) = rc;\nint main(){\n  int local = 77;\n  gpi[0] = &gi; gpi[1] = &local;\n  gpc[0] = &ci; gpc[1] = &ci;\n  C c;\n  const int *const *p = S::a(0);\n  const int *const *q = S::b(0);\n  printf(\"a %d %d %d %d\\n\", *(*S::fp)(0), *(*S::vp)(0), *(*S::cfp)(0), *(*S::nfp)(0));\n  printf(\"b %d %d %d %d\\n\", *p[0], *q[0], *(*Outer::Inner::fp)(0), *((c.*(S::mf))(0)));\n  printf(\"c %d %d %d %d\\n\", *(*S::arr[1])(0), *(*S::carr[0])(0), *(*S::pa)[1], *(*S::pb)[0]);\n  printf(\"d %d %d %d %d\\n\", (int)sizeof(S::fp), (int)sizeof(S::arr), (int)sizeof(S::pa), (int)sizeof(*S::pa));\n  return 0;\n}\n"
