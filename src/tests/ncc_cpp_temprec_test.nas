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
.str "extern \"C\" int printf(const char*,...);\nint logv = 0;\nstruct R { int v; R(int x):v(x){} ~R(){ logv = logv*10 + v; } };\nint take2(int a, int b){ return a + b; }\nint rec(int n){ if(n <= 1) return R(n).v; return take2(R(n).v, rec(n-1)); }\nint main(){ int r = rec(3); printf(\"%d %d\\n\", r, logv); return 0; }\n"
