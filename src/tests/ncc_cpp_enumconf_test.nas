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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  enum E { A = 1, B = 2 };\n  enum class F { V = 10 };\n  enum class G { V = 20 };\n  struct A { int z; };\n  struct V { int z; };\n  int V;\n  int f() { return V + A + B; }\n};\nint main(){\n  C c;\n  c.V = 5;\n  printf(\"%d %d %d %d\\n\", c.f(), (int)C::F::V, (int)C::G::V, (int)C::E::B);\n  return 0;\n}\n"
