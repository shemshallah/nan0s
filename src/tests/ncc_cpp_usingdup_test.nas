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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int x; int f(); typedef int T; };\nstruct C { int f(); typedef int T; };\nstruct D : B {\n  using B::x;\n  using B::f;\n  using B::T;\n};\nstruct M : B, C {\n  using B::f;\n  using C::f;\n  using B::T;\n  using C::T;\n};\nstruct H : B { using B::x; int x; };\nstruct I : B { using B::f; int f(); };\nstruct J : B { int f(); using B::f; };\nstruct K : B { using B::f; int f(int y); };\nstruct P : B { typedef int T; using B::T; };\nstruct N : B { struct T {}; using B::T; };\nint B::f() { return x + 1; }\nint main() {\n  D d;\n  d.x = 4;\n  D::T t = 5;\n  printf(\"%d %d %d\\n\", d.f(), t, d.x);\n  return 0;\n}\n"
