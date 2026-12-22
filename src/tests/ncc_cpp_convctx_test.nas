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
.str "extern \"C\" int printf(const char*,...);\nstruct I { operator int(){ return 10; } };\nstruct D { operator double(){ return 2.25; } };\nint main(){\n  I i; D d;\n  printf(\"a %g %d %g %g\\n\", d + 0.5, i + 1, i + 0.5, 0.5 + i);\n  printf(\"b %d %d\\n\", i == 10, (int)d == 2);\n  return 0;\n}\n"
