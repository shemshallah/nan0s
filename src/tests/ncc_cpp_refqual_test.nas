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
.str "extern \"C\" int printf(const char*,...);\nclass C {\npublic:\n  int v;\n  C(int x): v(x) {}\n  int f() & { return v + 10; }\n  int f() && { return v + 20; }\n  int g(int x) & { return v + x; }\n  int g(int x) && { return v + x + 100; }\n};\nint main(){\n  C c(5);\n  printf(\"%d %d %d\\n\", c.f(), std::move(c).f(), static_cast<C&&>(c).f());\n  printf(\"%d %d\\n\", c.g(1), static_cast<C&&>(c).g(1));\n  C&& r = std::move(c);\n  printf(\"%d\\n\", r.f());\n  return 0;\n}\n"
