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
.str "#define A 1\n#ifdef caf\\u0041\nint f(){return 1;}\n#endif\nint main(){ return 0; }\n"
