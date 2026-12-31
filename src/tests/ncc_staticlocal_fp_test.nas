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
.str "extern \"C\" int printf(const char*,...);\nint f(int x){return x+1;}\nint g(int x){return x*2;}\nint arrA[2]={7,8};\nint arrB[2]={9,10};\nconst int ca[2]={4,5};\nstruct C { int m(){return 5;} int n(){return 6;} };\nint calls=0;\nint (*pick())(int){ calls++; return f; }\nint run_fp(){ static int (*p)(int)=f; int r=p(3); p=g; return r; }\nint run_pta(){ static int (*pa)[2]=&arrA; int r=(*pa)[1]; pa=&arrB; return r; }\nint run_pair(){ static int (*a)(int)=f, (*b)(int)=g; int r=a(2)+b(2); a=g; b=g; return r; }\nint run_arr(){ static int (*fa[2])(int)={f,g}; int r=fa[1](3); fa[1]=f; return r; }\nint run_uninit(){ static int (*p)(int); if(p==0){ p=f; return 1; } return p(2); }\nint run_dyn(){ static int (*p)(int)=pick(); return p(2); }\nint run_param(int which){ static int (*p)(int) = which ? g : f; return p(3); }\nint run_const(){ static const int (*cp)[2]=&ca; return (*cp)[1]; }\nint run_constobj(){ static int (* const p)(int)=f; return p(2); }\nint run_mem(){ static int (C::*mp)()=&C::m; C c; int r=(c.*mp)(); mp=&C::n; return r; }\nint main(){\n  int a1=run_fp(), a2=run_fp();\n  int b1=run_pta(), b2=run_pta();\n  int c1=run_pair(), c2=run_pair();\n  int d1=run_arr(), d2=run_arr();\n  int e1=run_uninit(), e2=run_uninit();\n  int f1=run_dyn(), f2=run_dyn();\n  int p1=run_param(1), p2=run_param(0);\n  int q1=run_const(), q2=run_const();\n  int r1=run_constobj(), r2=run_constobj();\n  int m1=run_mem(), m2=run_mem();\n  printf(\"a %d %d %d %d\\n\", a1, a2, b1, b2);\n  printf(\"b %d %d %d %d\\n\", c1, c2, d1, d2);\n  printf(\"c %d %d %d %d %d\\n\", e1, e2, f1, f2, calls);\n  printf(\"d %d %d %d %d %d %d\\n\", p1, p2, q1, q2, r1, r2);\n  printf(\"e %d %d\\n\", m1, m2);\n  return 0;\n}\n"
