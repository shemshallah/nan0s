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
.str "extern \"C\" int printf(const char*,...);\nstruct F { ~F() {} };\nstruct E { ~E() noexcept {} };\nstruct T { ~T() noexcept(true) {} };\nstruct G { ~G() noexcept(false) {} };\nstruct Z { ~Z() noexcept(0) {} };\nstruct N { ~N() noexcept(1 - 1) {} };\nstruct O { ~O(); };\nO::~O() {}\nstruct B { virtual ~B() {} };\nstruct V : B { ~V() {} };\nstruct M { int m() { return 1; } };\nint main(){\n  F f; E e; T t; G g; Z z; N n; O o; V v; B* bp = &v; M m;\n  printf(\"a %d %d %d %d %d\\n\", noexcept(delete &f), noexcept(delete &e), noexcept(delete &t), noexcept(delete &g), noexcept(delete &z));\n  printf(\"b %d %d %d %d\\n\", noexcept(delete &n), noexcept(delete &o), noexcept(delete &v), noexcept(delete bp));\n  printf(\"c %d %d\\n\", noexcept(m.m()), noexcept(m.m() + 1));\n  return 0;\n}\n"
