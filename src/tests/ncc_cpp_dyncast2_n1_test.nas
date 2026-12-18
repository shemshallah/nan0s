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
.str "class B {\npublic:\n  virtual ~B() {}\n};\nclass D : public B {};\nint main(){\n  B b;\n  D& d = dynamic_cast<D&>(b);\n  return 0;\n}\n"
