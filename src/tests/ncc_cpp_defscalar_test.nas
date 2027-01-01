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
.str "extern \"C\" int printf(const char*,...);\nstruct Nested { int x = {{1}}; };\nstruct Conv { operator int(){ return 4; } };\nstruct Cv { int y = {Conv()}; };\nstruct F { int a = 5; bool b = true; long long l = 3; int br = {7}; char c = {'x'}; };\nint main(){ F f; printf(\"%d %d %d %d %d\\n\", f.a, (int)f.b, (int)f.l, f.br, (int)f.c); return 0; }\n"
