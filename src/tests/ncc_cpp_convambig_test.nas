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
.str "extern \"C\" int printf(const char*,...);\nstruct M { int v; M():v(3){} operator int(){ return v; } operator double(){ return 2.5; } };\nstruct A { operator double(){ return 1.5; } operator long long(){ return 2; } };\nint pick(const A& a){ return 10; }\nint pick(int x){ return 20; }\nstruct E { operator double(){ return 4.5; } explicit operator long long(){ return 5; } };\nstruct VR { int v; VR():v(7){} operator int(){ return v; } operator int&(){ return v; } };\nstruct Box { int z; Box():z(0){} };\nstruct Multi { operator int(){ return 9; } operator Box(){ return Box(); } };\nint take(int x){ return 100 + x; }\nint retconv(){ M m; return m; }\nint main(){\n  M m; int i = m; double d = m;\n  printf(\"a %d %d\\n\", i, (int)d);\n  A a;\n  printf(\"b %d\\n\", pick(a));\n  E e; int ei = e;\n  printf(\"c %d\\n\", ei);\n  VR vr; double vd = vr;\n  printf(\"d %d\\n\", (int)vd);\n  Multi mu; double md = mu;\n  printf(\"e %d\\n\", (int)md);\n  printf(\"f %d %d\\n\", take(m), retconv());\n  return 0;\n}\n"
