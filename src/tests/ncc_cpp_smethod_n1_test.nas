.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
MOVI r1,90
CALL @ncc_putc
CALL @ncc_run
HALT
c_src:
.str "extern \"C\" int printf(const char*,...);\nclass C { private: static int secret(){ return 7; } public: static int x; };\nint main(){ printf(\"%d\\n\", C::secret()); return 0; }\n"
