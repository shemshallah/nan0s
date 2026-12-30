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
.str "extern \"C\" int printf(const char*,...);\nint gv=3; const int civ=4; int arr2[2]={7,8}; const int ca[2]={4,5};\nint f(int x){return x+gv;} int g(int x){return x*2;} const int *cf(int x){return &civ;} int *pf(int x){return &gv;}\nstruct C { int x; int m(){return 5;} };\nint (*ga)(int)=f, (*gb)(int)=g;\nint (*gp)(int), (*gq)(int);\nint (*gpa)[2]=&arr2, (*gpb)[2]=&arr2;\nconst int (*gcpa)[2]=&ca, (*gcpb)[2]=&ca;\nint (*gpc)[2]=&arr2, gz=9, *gptr=&gz;\nconst int *(*gcf1)(int)=cf, *(*gcf2)(int)=cf;\nint *(*gpf1)(int)=pf, *(*gpf2)(int)=pf;\ntypedef int (*F1)(int), (*F2)(int);\ntypedef int (*F3)(int), GT;\ntypedef int GT2, (*F4)(int);\nint (*fa[2])(int)={f,g}, (*fb[2])(int)={g,f};\nint (C::*gmp)()=&C::m, (C::*gmq)()=&C::m;\nint main(){\n  C c;\n  gp=f; gq=g;\n  F1 t1=f; F2 t2=g; F3 t3=g; GT t4=10; GT2 t5=11; F4 t6=f;\n  printf(\"a %d %d %d %d\\n\", ga(1), gb(4), gp(2), gq(3));\n  printf(\"b %d %d %d %d\\n\", (*gpa)[1], (*gpb)[0], (*gcpa)[1], (*gcpb)[0]);\n  printf(\"c %d %d %d %d\\n\", (*gpc)[1], gz, *gptr, t1(2));\n  printf(\"d %d %d %d %d\\n\", *gcf1(1), *gcf2(2), *gpf1(3), *gpf2(4));\n  printf(\"e %d %d %d %d\\n\", t2(3), t3(2), t4, t5, t6(1));\n  printf(\"f %d %d %d %d\\n\", fa[1](2), fb[1](3), (c.*gmp)(), (c.*gmq)());\n  return 0;\n}\n"
