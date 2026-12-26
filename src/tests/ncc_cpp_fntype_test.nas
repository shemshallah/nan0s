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
.str "extern \"C\" int printf(const char*,...);\n\ntypedef int Fn(int);\nusing UFn = int(int);\ntypedef int NamedFn(int a, int b);\ntypedef int VarFn(int n, ...);\n\nint add1(int x) { return x + 1; }\nint twice(int x) { return x * 2; }\nint add2(int x, int y) { return x + y; }\nint sum2(int n, ...) { return n + 10; }\n\nFn* pick(int which) { return which ? &twice : &add1; }\n\ntypedef int ApplyFn(Fn*, int);\nint apply_fn(Fn* f, int x) { return f(x) + 7; }\n\nstruct C {\n  typedef int Fn(int);\n  using BFn = int(int);\n  int call2(Fn* f, int x);\n  int callu(BFn* f, int x) { return f(x) + 2; }\n};\nint C::call2(C::Fn* f, int x) { return f(x) + 3; }\n\nstruct Base {\n  typedef int Fn(int);\n};\nstruct Der : Base {\n  int app(Fn* f, int x) { return f(x) + 4; }\n};\n\nint main() {\n  typedef int LFn(int);\n  using ULFn = int(int);\n  Fn* g = &add1;\n  UFn* ug = &twice;\n  NamedFn* nf = &add2;\n  VarFn* vf = &sum2;\n  LFn* lf = &add1;\n  ULFn* ulf = &twice;\n  Fn** pp = &g;\n  ApplyFn* ap = &apply_fn;\n  Fn* p0 = pick(0);\n  Fn* p1 = pick(1);\n  C c;\n  Der d;\n  printf(\"a %d %d %d %d %d %d\\n\", g(4), ug(3), nf(3, 4), vf(3, 1, 2), lf(5), ulf(6));\n  printf(\"b %d %d %d %d\\n\", (*pp)(7), p0(8), p1(4), ap(&add1, 5));\n  printf(\"c %d %d %d\\n\", c.call2(&add1, 4), c.callu(&twice, 4), d.app(&add1, 5));\n  return 0;\n}\n"
