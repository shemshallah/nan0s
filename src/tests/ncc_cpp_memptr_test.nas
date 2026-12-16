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
.str "extern \"C\" int printf(const char*,...);\nstruct Item { int a; int b; };\nstruct S { static int s; int x; };\nint S::s = 5;\nItem gi;\nint Item::* gmp = &Item::b;\nint* gsp = &S::s;\nint read(Item& o, int Item::* p){ return o.*p; }\nstruct Holder { int Item::* mp = &Item::a; };\nint main(){\n  Item it; it.a = 11; it.b = 22;\n  int Item::* p = &Item::b;\n  int Item::* q = &Item::a;\n  printf(\"%d %d\\n\", it.*p, it.*q);\n  it.*p = 33;\n  printf(\"%d\\n\", it.b);\n  int Item::* arr[2]; arr[0] = p; arr[1] = q;\n  printf(\"%d\\n\", it.*arr[1]);\n  Item* ip = &it; ip->b = 44; printf(\"%d\\n\", ip->*p);\n  printf(\"%d %d %d\\n\", read(it, p), read(it, q), *gsp);\n  gi.a = 7; gi.b = 8;\n  printf(\"%d %d\\n\", gi.*gmp, *(&S::s));\n  Holder h; h.mp = p; printf(\"%d %d\\n\", it.*h.mp, it.*(h.mp));\n  return 0;\n}\n"
