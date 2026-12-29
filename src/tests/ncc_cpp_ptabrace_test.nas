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
.str "extern \"C\" int printf(const char*,...);\nint gm[3][3];\nint add1(int x){ return x + 1; }\nint add2(int x){ return x + 2; }\nint mul2(int x){ return x * 2; }\nint (*grows[2])[3] = { &gm[0], &gm[2] };\nint (*gfns[2])(int) = { &add1, &add2 };\nint (*gzero[2])(int) = {};\nstruct C { int v; C(int x):v(x){} int m(int k){return v+k;} int cm(int k) const {return v+k+10;} };\nconst int cmat[2][3] = {{1,2,3},{4,5,6}};\nconst int (*crows[2])[3] = { &cmat[0], &cmat[1] };\nint (C::*mps[2])(int) = { &C::m, &C::m };\nint (C::*cmps[2])(int) const = { &C::cm, &C::cm };\nint main(){\n  int (*rows[2])[3] = { &gm[1], &gm[0] };\n  const int (*crows_l[2])[3] = { &cmat[1], &cmat[0] };\n  int (*fns[2])(int) = { &add2, &add1 };\n  int (*fns2[3])(int) = { &mul2, &add1 };\n  int (*zrows[2])[3] = {};\n  gm[0][0]=5; gm[0][1]=6; gm[1][0]=7; gm[1][1]=8; gm[2][0]=9; gm[2][1]=10;\n  printf(\"a %d %d %d %d\\n\", rows[0][0][0], rows[0][0][1], rows[1][0][0], grows[1][0][1]);\n  printf(\"b %d %d %d %d\\n\", fns[0](1), fns[1](5), gfns[0](3), gfns[1](4));\n  printf(\"c %d %d %d\\n\", fns2[0](6), fns2[1](7), (zrows[0] == 0) + (gzero[1] == 0));\n  printf(\"d %d %d %d %d\\n\", crows[1][0][1], crows_l[0][0][2], crows_l[1][0][0], rows[0][0][0]);\n  C c(5);\n  printf(\"e %d %d %d %d\\n\", (c.*mps[1])(3), (c.*mps[0])(4), (c.*cmps[0])(6), (c.*cmps[1])(7));\n  return 0;\n}\n"
