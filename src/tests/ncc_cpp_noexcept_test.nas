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
.str "extern \"C\" int printf(const char*,...);\nint g(int x){ return x + 1; }\nint gn(int x) noexcept { return x + 10; }\nint apply_n(int (*p)(int) noexcept){ return p(2); }\ntypedef int (*NF)(int) noexcept;\nstruct C {\n  int v;\n  C():v(5){}\n  int f() const { return v + 1; }\n  int fn() const noexcept;\n  int gn() const noexcept { return v + 20; }\n};\nint C::fn() const noexcept { return v + 2; }\nint pick(int (*p)(int)){ return 1; }\nint pick(int (*p)(int) noexcept){ return 2; }\nint pickm(int (C::*p)() const){ return 10; }\nint pickm(int (C::*p)() const noexcept){ return 20; }\nint main(){\n  int (*np)(int) noexcept = &gn;\n  int (*plain)(int) = &gn;\n  printf(\"a %d %d\\n\", np(2), plain(3));\n  NF tf = &gn;\n  printf(\"b %d %d\\n\", tf(4), apply_n(&gn));\n  printf(\"c %d %d\\n\", pick(&g), pick(&gn));\n  C c;\n  int (C::*mp)() const noexcept = &C::gn;\n  int (C::*mp2)() const noexcept = &C::fn;\n  int (C::*mp3)() const = &C::gn;\n  printf(\"d %d %d %d\\n\", (c.*mp)(), (c.*mp2)(), (c.*mp3)());\n  printf(\"e %d %d\\n\", pickm(&C::f), pickm(&C::gn));\n  int (*sp)(int) = static_cast<int (*)(int)>(&gn);\n  printf(\"f %d\\n\", sp(5));\n  return 0;\n}\n"
