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
.str "extern \"C\" int printf(const char*,...);\nstruct A { int x; A(int v):x(v){ printf(\"A %d\\n\",x); } ~A(){ printf(\"~A %d\\n\",x); } };\nstruct I { int v; I(int&& r):v(r){} };\nstruct D { double v; D(double&& r):v(r){} };\nstruct S { long long v; S(long long&& r):v(r){} };\nstruct AI { int v; AI(A&& a):v(a.x+10){} };\nstruct O { int k; O(int&& r):k(r+10){ printf(\"oi %d\\n\",k); } O(const int& r):k(r+20){ printf(\"oc %d\\n\",k); } };\nstruct OA { int k; OA(A&& a):k(a.x+10){ printf(\"ar %d\\n\",k); } OA(const A& a):k(a.x+20){ printf(\"ac %d\\n\",k); } };\nstruct R { int v; R(int&& r):v(r){ printf(\"rc %d\\n\",v); } ~R(){ printf(\"rd %d\\n\",v); } };\nstruct TC { int v; TC(A&& a):v(a.x+10){ printf(\"C %d\\n\",v); } ~TC(){ printf(\"~C %d\\n\",v); } };\nvoid takeR(const R& r){ printf(\"tr %d\\n\",r.v); }\nvoid takeTC(const TC& c){ printf(\"t %d\\n\",c.v); }\nint main(){\n  I i = 7.5;\n  double d = 6.5;\n  I i2 = d;\n  I i3(8.75);\n  I i4(d);\n  int x = 9;\n  I i5 = static_cast<int&&>(x);\n  I i6 = (int&&)x;\n  printf(\"i %d %d %d %d %d %d\\n\", i.v, i2.v, i3.v, i4.v, i5.v, i6.v);\n  D dd = 7;\n  S ss = 7.9;\n  printf(\"ds %g %lld\\n\", dd.v, ss.v);\n  O o1 = 7;\n  O o2 = 7.5;\n  printf(\"o %d %d\\n\", o1.k, o2.k);\n  A a(7);\n  AI ai = A(5);\n  AI ai2 = std::move(a);\n  OA oa1 = A(6);\n  OA oa2 = a;\n  printf(\"c %d %d oa %d %d a %d\\n\", ai.v, ai2.v, oa1.k, oa2.k, a.x);\n  {\n    const TC& r = A(9);\n    printf(\"tc %d\\n\", r.v);\n  }\n  takeTC(A(4));\n  {\n    const R& r = 7.5;\n    printf(\"rr %d\\n\", r.v);\n  }\n  takeR(d);\n  printf(\"end\\n\");\n  return 0;\n}\n"
