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
.str "extern \"C\" int printf(const char*,...);\n\nstruct B {\n  int x;\n  int y;\n  int f(int a) { return x + a; }\n};\nstruct D : B {\n  int z;\n};\nstruct U {\n  int w;\n  int h(int a) { return w + a; }\n};\nstruct Priv : private B {\n  int pv;\n  int use() {\n    int B::*pb = &B::x;\n    int Priv::*pp = pb;\n    Priv p;\n    p.*pp = 5;\n    return p.*pp;\n  }\n};\n\nint takeD(int D::*p, D& d) { return d.*p; }\nint (D::*get_pm())(int) { return &B::f; }\n\nint main() {\n  B b;\n  b.x = 3;\n  b.y = 4;\n  int B::*pb = &B::y;\n  int D::*pd = pb;\n  int D::*pd2 = static_cast<int D::*>(pb);\n  int B::*pb2 = static_cast<int B::*>(&D::x);\n  int (B::*pmb)(int) = &B::f;\n  int (D::*pmd)(int) = pmb;\n  int (D::*pmd2)(int) = static_cast<int (D::*)(int)>(pmb);\n  int (B::*pmb2)(int) = static_cast<int (B::*)(int)>(pmd);\n  D d;\n  d.x = 5;\n  d.y = 4;\n  d.z = 7;\n  printf(\"a %d %d %d\\n\", d.*pd, d.*pd2, d.*pb2);\n  printf(\"b %d %d %d\\n\", (d.*pmd)(2), (d.*pmd2)(3), (d.*pmb2)(4));\n  printf(\"c %d %d\\n\", takeD(pd, d), (d.*get_pm())(5));\n  int D::*pa = 0;\n  pa = pb;\n  int (D::*pma)(int) = 0;\n  pma = pmb;\n  printf(\"d %d %d\\n\", d.*pa, (d.*pma)(6));\n  U u;\n  u.w = 8;\n  int U::*pu = &U::w;\n  int B::*pbu = (int B::*)pu;\n  int U::*pu2 = (int U::*)pbu;\n  int (U::*puh)(int) = &U::h;\n  int (B::*pbm)(int) = reinterpret_cast<int (B::*)(int)>(puh);\n  int (U::*puh2)(int) = reinterpret_cast<int (U::*)(int)>(pbm);\n  printf(\"e %d %d\\n\", u.*pu2, (u.*puh2)(3));\n  printf(\"f %d %d\\n\", takeD(pd, d), (d.*pmd)(7));\n  Priv pr;\n  printf(\"g %d\\n\", pr.use());\n  return 0;\n}\n"
