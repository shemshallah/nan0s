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
.str "extern \"C\" int printf(const char*,...);\nclass Outer { public: struct Inner { int x; private: Inner(int v):x(v){} }; };\nint main(){ Outer::Inner a(3); return 0; }\n"
