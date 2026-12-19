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
.str "extern \"C\" int printf(const char*,...);\nstruct X { operator int(){ return 7; } };\nstruct Y { operator double(){ return 2.5; } };\nstruct R { int v; R():v(4){} operator int&(){ return v; } };\nint main(){\n  X x; Y y; R r;\n  printf(\"add %d %d %d\\n\", x + 1, 10 - x, 3 + x);\n  printf(\"mul %d %d %d\\n\", x * 3, x / 2, x % 4);\n  printf(\"shift %d %d\\n\", x << 2, x >> 1);\n  printf(\"bit %d %d %d %d\\n\", x & 3, x | 8, x ^ 2, ~x);\n  printf(\"cmp %d %d %d %d %d\\n\", x == 7, x != 7, x < 8, x > 8, x >= 7);\n  printf(\"un %d %d %d %d\\n\", -x, +x, !x, !0);\n  printf(\"mix %d %d\\n\", (int)(y + 0.5), r + 1);\n  printf(\"log %d %d\\n\", x && 1, 0 || x);\n  return 0;\n}\n"
