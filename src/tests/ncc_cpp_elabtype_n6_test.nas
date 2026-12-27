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
.str "extern \"C\" int printf(const char*,...);\nstruct Outer { private: struct Mid { public: struct In { int x; }; }; };\nint main(){ struct Outer::Mid::In v; return 0; }"
