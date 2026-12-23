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
.str "extern \"C\" int printf(const char*,...);\nstruct I { int v; I(const int& r):v(r){} };\nstruct Dbl { double v; Dbl(const double& r):v(r){} };\nstruct LL { long long v; LL(const long long& r):v(r){} };\nstruct Ch { char v; Ch(const char& r):v(r){} };\nstruct O { int k; O(const int& r):k(r){ printf(\"oi %d\\n\",k);} O(const double& r):k((int)r+100){ printf(\"od %d\\n\",k);} };\nstruct M { int v; M(int& r):v(r){ r = r + 1; printf(\"m %d\\n\",v);} };\nstruct R { int v; R(const int& r):v(r){ printf(\"c %d\\n\",v);} ~R(){ printf(\"d %d\\n\",v);} };\nstruct H { int x; R r; H(double d):x(1),r(d){} };\nvoid takeR(const R& r){ printf(\"t %d\\n\",r.v); }\nvoid taked(const double& x){ printf(\"td %g\\n\",x); }\nint main(){\n  I a = 7.5;\n  double d = 6.5;\n  I b = d;\n  I c(8.75);\n  I e(d);\n  printf(\"a %d b %d c %d e %d\\n\", a.v,b.v,c.v,e.v);\n  Dbl da = 7;\n  int k = 5;\n  Dbl db = k;\n  printf(\"d %g %g\\n\", da.v, db.v);\n  LL la = 7.9;\n  LL lb = 7;\n  LL lc = d;\n  printf(\"l %lld %lld %lld\\n\", la.v, lb.v, lc.v);\n  Ch ch = 65;\n  printf(\"ch %d\\n\", ch.v);\n  O o1 = 7;\n  O o2 = 7.5;\n  int mi = 4;\n  M m = mi;\n  printf(\"m %d %d\\n\", m.v, mi);\n  {\n    const R& r = 7.5;\n    printf(\"r1 %d\\n\", r.v);\n  }\n  {\n    const R& r = d;\n    printf(\"r2 %d\\n\", r.v);\n  }\n  takeR(7.5);\n  printf(\"after1\\n\");\n  takeR(d);\n  printf(\"after2\\n\");\n  {\n    H h(d);\n    printf(\"h %d %d\\n\", h.x, h.r.v);\n  }\n  int li = 9;\n  taked(li);\n  printf(\"end\\n\");\n  return 0;\n}\n"
