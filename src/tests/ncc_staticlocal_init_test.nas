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
.str "extern \"C\" int printf(const char*,...);\nint calls=0;\nint bump(){ calls++; return 9; }\nint acalls=0;\nint af(){ acalls++; return 3; }\nint pv=3;\nint run_int(){ static int x=5; int r=x; x=6; return r; }\nint run_dyn(){ static int x=bump(); return x; }\nint run_ptr(){ static int *p=&pv; int r=*p; pv++; return r; }\nint run_arr(){ static int a[3]={1,2,3}; int r=a[1]; a[1]=7; return r; }\nint run_str(){ static char s[]=\"ab\"; int r=s[0]; s[0]=88; return r; }\nstruct S{int a; int b; int c;};\nint run_agg(){ static S s={1,2,3}; int r=s.b; s.b=7; return r; }\nint run_dbrace(){ static S s{4,5,6}; int r=s.c; s.c=8; return r; }\nint run_bscalar(){ static int x{10}; int r=x; x=11; return r; }\nint run_bempty(){ static int x{}; int r=x; x=12; return r; }\nstruct C{int x; C(int v):x(v){} C(const C& o):x(o.x){}};\nint run_copy(){ static C a(5); static C b=a; int r=b.x; b.x=9; return r; }\nint run_conv(){ static C c=7; int r=c.x; c.x=8; return r; }\nint run_auto(){ int x=af(); return x; }\nint main(){\n  int a1=run_int(), a2=run_int();\n  int b1=run_dyn(), b2=run_dyn();\n  int c1=run_ptr(), c2=run_ptr();\n  int d1=run_arr(), d2=run_arr();\n  int e1=run_str(), e2=run_str();\n  int f1=run_agg(), f2=run_agg();\n  int g1=run_dbrace(), g2=run_dbrace();\n  int h1=run_bscalar(), h2=run_bscalar();\n  int i1=run_bempty(), i2=run_bempty();\n  int j1=run_copy(), j2=run_copy();\n  int k1=run_conv(), k2=run_conv();\n  int l1=run_auto(), l2=run_auto();\n  printf(\"a %d %d %d %d %d\\n\", a1, a2, b1, b2, calls);\n  printf(\"b %d %d %d %d %d\\n\", c1, c2, d1, d2, e1);\n  printf(\"c %d %d %d %d\\n\", e2, f1, f2, g1);\n  printf(\"d %d %d %d %d\\n\", g2, h1, h2, i1);\n  printf(\"e %d %d %d %d %d\\n\", i2, j1, j2, k1, k2);\n  printf(\"f %d %d %d\\n\", l1, l2, acalls);\n  return 0;\n}\n"
