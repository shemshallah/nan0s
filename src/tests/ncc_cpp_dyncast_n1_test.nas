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
.str "class Base { public: virtual ~Base(){} };\nclass Priv : private Base { public: int x; Priv():x(1){} };\nint main(){ Priv p; Base* b = dynamic_cast<Base*>(&p); return 0; }\n"
