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
.str "extern \"C\" int printf(const char*,...);\nvolatile int vf(){ return 3; }\nconst volatile int cvf(){ return 4; }\ntypedef volatile int (*PV)();\nusing UV = volatile int (*)();\nusing FT = volatile int();\nstruct C { volatile int m(){ return 5; } };\nvolatile int (C::*gmp)() = &C::m;\nstruct S { volatile int (*fp)(); volatile int (C::*mfp)(); };\nstruct T { static volatile int (*sp)(); };\nvolatile int (*T::sp)() = &vf;\nvolatile int (*gfp)() = &vf;\nint main(){\n  PV pv = &vf;\n  UV uv = &vf;\n  FT *ftp = &vf;\n  C c;\n  S s;\n  s.fp = &vf;\n  s.mfp = &C::m;\n  volatile int (*cp)() = static_cast<volatile int (*)()>(&vf);\n  const volatile int (*pcv)() = &cvf;\n  printf(\"%d %d %d %d %d %d %d %d %d %d\\n\",\n    pv(), uv(), ftp(), (c.*gmp)(), s.fp(), (c.*s.mfp)(), gfp(), cp(), pcv(), T::sp());\n  return 0;\n}\n"
