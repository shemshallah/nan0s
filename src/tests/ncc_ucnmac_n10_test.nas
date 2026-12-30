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
.str "#define caf\\u00e9 7\n#if defined(caf\\u0041)\n#define X 1\n#else\n#define X 0\n#endif\nint main(){ return X; }\n"
