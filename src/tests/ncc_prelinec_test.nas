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
.str "#line /*lead*/ 10 /*mid*/ \"a\" /*plus*/ \"b.c\" /*trail*/\nextern \"C\" int printf(const char*,...);\nint main(){\n  printf(\"a %s %d\\n\", __FILE__, __LINE__);\n#line 20 // line comment after number\n  printf(\"b %s %d\\n\", __FILE__, __LINE__);\n#line 30 /*x*/ \"x\" /*y*/ \"y.c\" // trailing comment\n  printf(\"c %s %d\\n\", __FILE__, __LINE__);\n  return 0;\n}\n"
