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
.str "extern \"C\" int printf(const char*,...);\nint main(){ class L { int priv(){ return 2; } public: int pub(){ return priv(); } }; L l; return l.priv(); }"
