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
.str "extern \"C\" int printf(const char*,...);\nint gv=3; const int civ=4; int arr2[2]={7,8}; const int ca[2]={4,5};\nint f(int x){return x+gv;} int g(int x){return x*2;} const int cf(int x){return x+civ;}\nstruct C { int x; int m(){return 5;} };\nint main(){\n  int (*a)(int), (*b)(int); a=f; b=g;\n  int (*c)(int)=f, (*d)(int)=g;\n  int (*e)(int)=f, x=5;\n  int y=6, (*h)(int)=f;\n  int (*pa)[2]=&arr2, (*pb)[2]=&arr2;\n  int (*pc)[2]=&arr2, z=7, *p=&z;\n  const int (*qa)[2]=&ca, (*qb)[2]=&ca;\n  typedef int (*F1)(int), (*F2)(int);\n  typedef int (*F3)(int), T;\n  F1 t1=f; F2 t2=g; T t3=9;\n  int (*m1)(int)=f, (*mpa)[2]=&arr2, mval=8, (*m2)(int)=g;\n  int (*fa[2])(int) = {f,g}, (*fb[2])(int) = {g,f};\n  C obj;\n  int (C::*mp)() = &C::m, (C::*mq)() = &C::m;\n  printf(\"a %d %d %d %d\\n\", a(1), b(4), c(2), d(3));\n  printf(\"b %d %d %d %d\\n\", e(x), h(y), (*pa)[1], (*pb)[0]);\n  printf(\"c %d %d %d %d\\n\", (*pc)[1], z, *p, (*qa)[1] + (*qb)[0]);\n  printf(\"d %d %d %d %d %d\\n\", t1(2), t2(3), t3, m1(mval), m2(1));\n  printf(\"e %d %d %d %d %d\\n\", fa[1](2), fb[1](3), (obj.*mp)(), (obj.*mq)(), (*mpa)[1]);\n  return 0;\n}\n"
