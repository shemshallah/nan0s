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
.str "extern \"C\" int printf(const char*,...);\nstruct I { int v; I(int x):v(x){} operator int(){ return v; } };\nstruct Ch { operator char(){ return 2; } };\nstruct L { operator long long(){ return 3; } };\nstruct B { operator bool(){ return true; } };\nstruct M { operator int(){ return 2; } operator double(){ return 2.0; } };\nstruct MP { static int x; operator int(){ return 2; } operator int*(){ return &x; } };\nint MP::x = 1;\nstruct RI { int v; RI():v(4){} operator int&(){ return v; } };\nint main(){\n  I i(2); int r = 0;\n  switch(i){ case 1: r = 1; break; case 2: r = 2; break; default: r = 9; }\n  printf(\"a %d\\n\", r);\n  switch(I(5)){ case 2: r = 20; break; default: r = 99; }\n  printf(\"b %d\\n\", r);\n  Ch ch; r = 0;\n  switch(ch){ case 2: r = 3; break; default: r = 9; }\n  printf(\"c %d\\n\", r);\n  L l; r = 0;\n  switch(l){ case 3: r = 4; break; default: r = 9; }\n  printf(\"d %d\\n\", r);\n  B b; r = 0;\n  switch(b){ case 1: r = 5; break; default: r = 9; }\n  printf(\"e %d\\n\", r);\n  M m; r = 0;\n  switch(m){ case 2: r = 6; break; default: r = 9; }\n  printf(\"f %d\\n\", r);\n  MP mp; r = 0;\n  switch(mp){ case 2: r = 7; break; default: r = 9; }\n  printf(\"g %d\\n\", r);\n  RI ri; r = 0;\n  switch(ri){ case 4: r = 8; break; default: r = 9; }\n  printf(\"h %d\\n\", r);\n  return 0;\n}\n"
