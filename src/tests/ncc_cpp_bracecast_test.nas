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
.str "extern \"C\" int printf(const char*,...);\n\nstruct I { int v; I(int x):v(x){} };\nstruct Db { double v; Db(double x):v(x){} };\nstruct Both { int a; double b; long long c; Both(int x,double y,long long z):a(x),b(y),c(z){} };\nstruct Exp { int v; explicit Exp(int x):v(x){} };\nstruct Def { int v; Def():v(5){} };\nstruct S { int a; int b; };\nstruct T { S s; int c; };\nint dlog = 0;\nstruct D { int v; D(int x):v(x){} ~D(){ dlog = dlog * 10 + v; } };\nint g = I{8}.v;\nS gs = S{2,3};\ntypedef unsigned int u32;\ntypedef long long ll;\n\nint takeI(I x){ return x.v; }\n\nint main(){\n  I a = I{7};\n  I b = I{int{6}};\n  Db c = Db{3};\n  Both m = Both{7,3,4};\n  Exp e = Exp{9};\n  Def d = Def{};\n  S s = S{1,2};\n  S se = S{};\n  T t1 = T{{1,2},3};\n  T t2 = T{S{4,5},6};\n  T t3; t3.s = S{7,8}; t3.c = 9;\n  int iv = int{5}; double dv = double{3}; ll lv = ll{9};\n  char cv = char{65}; int iz = int{}; double dz = double{};\n  u32 uv = u32{4};\n  printf(\"class %d %d %.1f %d %.1f %lld %d %d\\n\",\n         a.v, b.v, c.v, m.a, m.b, m.c, e.v, d.v);\n  printf(\"agg %d %d %d %d %d %d %d %d\\n\",\n         s.a, s.b, se.a, se.b, t1.s.a, t1.s.b, t1.c, t2.s.a);\n  printf(\"agg2 %d %d %d %d %d %d %d\\n\",\n         t2.s.b, t2.c, t3.s.a, t3.s.b, t3.c, gs.a, gs.b);\n  printf(\"expr %d %d %d\\n\", I{4}.v, takeI(I{6}), I{3}.v + I{5}.v);\n  printf(\"scalar %d %.1f %lld %d %d %.1f %d %d\\n\",\n         iv, dv, lv, cv, iz, dz, uv, g);\n  int dx = D{3}.v;\n  printf(\"dtor %d %d\\n\", dx, dlog);\n  return 0;\n}\n"
