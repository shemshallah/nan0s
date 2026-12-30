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
.str "#define F(\\u03b1,\\u03b2) ((\\u03b1)+(\\u03b2))\nint main(){ return F(1); }\n"
