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
.str "#include <new>\n#include <typeinfo>\nextern \"C\" int printf(const char*,...);\nstruct P { virtual ~P() {} };\nstruct D { ~D() noexcept(false) {} };\nstruct E { ~E() noexcept {} };\nint main(){\n  int x=1; int* ip=&x; P p; P* bp=&p; D d; E e;\n  printf(\"a %d %d %d\\n\", noexcept(new int), noexcept(new int[2]), noexcept(new (&x) int));\n  printf(\"b %d %d %d\\n\", noexcept(delete ip), noexcept(delete &e), noexcept(delete &d));\n  printf(\"c %d %d %d %d\\n\", noexcept(typeid(int)), noexcept(typeid(x)), noexcept(typeid(*ip)), noexcept(typeid(*bp)));\n  return 0;\n}\n"
