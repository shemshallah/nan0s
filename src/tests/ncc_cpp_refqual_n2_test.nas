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
.str "class D {\npublic:\n  int f() & { return 7; }\n};\nint main(){ D d; return std::move(d).f(); }\n"
