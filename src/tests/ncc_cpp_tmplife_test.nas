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
.str "extern \"C\" int printf(const char*,...);\nstruct T {\n  int id;\n  T(int x):id(x){ printf(\"c %d\\n\", id); }\n  ~T(){ printf(\"d %d\\n\", id); }\n};\nstruct S {\n  int s;\n  S(int x):s(x){}\n  operator T(){ return T(10 + s); }\n};\nstruct I {\n  int id;\n  I(int x):id(x){ printf(\"ci %d\\n\", id); }\n  ~I(){ printf(\"di %d\\n\", id); }\n};\nstruct O {\n  I in;\n  O(int x):in(x){ printf(\"co %d\\n\", x); }\n};\nT makeT(int x){ return T(x); }\nint rettest(){\n  const T& r = T(80);\n  printf(\"ret %d\\n\", r.id);\n  return 7;\n}\nvoid take(const T& t){ printf(\"take %d\\n\", t.id); }\nint main(){\n  { const T& r = T(1); printf(\"a %d\\n\", r.id); }\n  { const T& r = makeT(3); printf(\"b %d\\n\", r.id); }\n  { const T& r = S(2); printf(\"c %d\\n\", r.id); }\n  { const O& o = O(95); printf(\"d %d\\n\", o.in.id); }\n  { T&& rr = T(12); printf(\"e %d\\n\", rr.id); }\n  { const T& a = T(20), &b = T(21); printf(\"f %d %d\\n\", a.id, b.id); }\n  { T x(50); const T& r = T(51); printf(\"g %d %d\\n\", x.id, r.id); }\n  { const T& r = T(60); T x(61); printf(\"h %d %d\\n\", r.id, x.id); }\n  {\n    const T& outer = T(30);\n    {\n      const T& inner = T(31);\n      printf(\"i %d\\n\", inner.id);\n    }\n    printf(\"j %d\\n\", outer.id);\n  }\n  for (int i = 0; i < 2; i++) {\n    const T& r = T(40 + i);\n    printf(\"k %d\\n\", r.id);\n  }\n  T live(70);\n  {\n    const T& r = live;\n    printf(\"l %d\\n\", r.id);\n  }\n  printf(\"m %d\\n\", live.id);\n  take(T(8));\n  printf(\"n %d\\n\", rettest());\n  printf(\"end\\n\");\n  return 0;\n}\n"
