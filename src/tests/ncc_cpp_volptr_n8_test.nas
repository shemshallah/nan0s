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
.str "extern \"C\" int printf(const char*,...);\nvolatile int vf(){ return 3; }\nint pf(){ return 2; }\nconst volatile int cvf(){ return 4; }\nstruct C { volatile int vm(){ return 5; } int pm(){ return 6; } };\ntypedef volatile int (*PV)();\nusing UV = volatile int (*)();\nint main(){ volatile int (*p)() = static_cast<volatile int (*)()>(&pf); return 0; }\n"
