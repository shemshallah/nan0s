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
.str "extern \"C\" int printf(const char*,...);\nstruct Empty { int x; };\nstruct WithDef { int x = 5; int y = x + 2; };\nstruct M { int v; M(){ v = 9; } };\nstruct S { M m; int z; };\nstruct B { int b; B(){ b = 4; } };\nstruct D : B { int d; };\nstruct Conv { operator int(){ return 5; } };\nint main(){\n  Empty e = Empty();\n  WithDef w = WithDef();\n  S s = S();\n  D d = D();\n  int q = Conv();\n  printf(\"%d %d %d %d %d %d %d %d\\n\", e.x, w.x, w.y, s.m.v, s.z, d.b, d.d, q);\n  return 0;\n}\n"
