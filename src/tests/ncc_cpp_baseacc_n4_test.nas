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
.str "extern \"C\" int printf(const char*,...);\nstruct B { public: int a; protected: int p; B():a(1),p(2){} };\nclass D : private B { public: D(){} int use(){ return a; } };\nclass E : public D { public: E(){} int more(){ return a; } };\nint main(){ E e; return e.more(); }\n"
