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
.str "extern \"C\" int printf(const char*,...);\nint g = 0;\nint bump(int v){ g = g + v; printf(\"g%d\", g); return g; }\nstruct M {\n  int id;\n  M(int v): id(v){ printf(\"m%d\", id); }\n  ~M(){ printf(\"~m%d\", id); }\n};\nclass Base {\npublic:\n  int b;\n  Base(): b(0){ printf(\"B0\"); }\n  Base(int x): b(x){ printf(\"B%d\", b); }\n};\nclass D1 : public Base {\npublic:\n  M m;\n  int z;\n  D1(): m(2), Base(9), z(3) { printf(\"D%d%d%d\", b, m.id, z); }\n};\nclass D2 : public Base {\npublic:\n  int x;\n  D2(): x(bump(3)), Base(bump(4)) { printf(\"D%d%d\", b, x); }\n};\nclass D3 : public Base {\npublic:\n  M m;\n  int y = 7;\n  D3(): m(5), Base{6} { printf(\"E%d%d%d\", b, m.id, y); }\n};\nint main(){\n  printf(\"|A:\");\n  D1 a;\n  printf(\"|B:\");\n  D2 b;\n  printf(\"|C:\");\n  D3 c;\n  printf(\"\\n\");\n  return 0;\n}\n"
