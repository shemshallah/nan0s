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
.str "extern \"C\" int printf(const char*,...);\n\nstruct Outer {\n  struct Inner {\n    int iv;\n    Inner(int v);\n    Inner(int a, int b);\n    ~Inner();\n    operator int() const;\n    Inner& operator=(const Inner& o);\n    int get() const;\n  };\n  struct Base {\n    int bv;\n    Base(int x);\n  };\n  struct Derived : Base {\n    int dv;\n    Derived(int x, int y);\n  };\n};\n\nOuter::Inner::Inner(int v) : iv(v) {}\nOuter::Inner::Inner(int a, int b) : iv(a + b) {}\nOuter::Inner::~Inner() { printf(\"d%d\", iv); }\nOuter::Inner::operator int() const { return iv + 2; }\nOuter::Inner& Outer::Inner::operator=(const Outer::Inner& o) { iv = o.iv + 1; return *this; }\nint Outer::Inner::get() const { return iv + 3; }\nOuter::Base::Base(int x) : bv(x) {}\nOuter::Derived::Derived(int x, int y) : Base(x + 1), dv(y) {}\n\nstruct DeepHolder {\n  struct Mid {\n    struct Leaf {\n      int lv;\n      Leaf(int v);\n      ~Leaf();\n      int get();\n    };\n  };\n};\nDeepHolder::Mid::Leaf::Leaf(int v) : lv(v) {}\nDeepHolder::Mid::Leaf::~Leaf() { printf(\"l%d\", lv); }\nint DeepHolder::Mid::Leaf::get() { return lv + 4; }\n\nstruct Top {\n  int tv;\n  Top(int v);\n  ~Top();\n  operator int() const;\n};\nTop::Top(int v) : tv(v + 1) {}\nTop::~Top() { printf(\"t%d\", tv); }\nTop::operator int() const { return tv + 5; }\n\nint main() {\n  int lr = 0, cr = 0, tr = 0;\n  {\n    Outer::Inner a(4);\n    Outer::Inner b(2, 3);\n    Outer::Inner c(7);\n    a = b;\n    cr = (int)c;\n    int ai = (int)a;\n    int bi = (int)b;\n    int ag = a.get();\n    Outer::Derived d(3, 4);\n    DeepHolder::Mid::Leaf leaf(5);\n    lr = leaf.get();\n    printf(\"a %d %d %d %d %d %d\\n\", a.iv, ai, bi, ag, d.bv, d.dv);\n    printf(\"b %d %d\\n\", lr, cr);\n  }\n  printf(\"c\\n\");\n  {\n    Top t(6);\n    tr = (int)t;\n  }\n  printf(\"d %d\\n\", tr);\n  return 0;\n}\n"
