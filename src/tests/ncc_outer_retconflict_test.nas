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
.str "extern \"C\" int printf(const char*,...);\nint g[2][3] = {{1,2,3},{4,5,6}};\nconst int gc[2][2] = {{7,8},{9,10}};\nint h(int x){ return x + 3; }\nint (*f())[3];\nint (*f())[3];\nint (*f())[3]{ return g; }\nconst int (*cf())[2];\nconst int (*cf())[2]{ return gc; }\nint (*fp())(int);\nint (*fp())(int){ return h; }\nint main(){\n  printf(\"a %d %d\\n\", f()[1][2], cf()[1][0]);\n  printf(\"b %d\\n\", fp()(4));\n  return 0;\n}\n"
