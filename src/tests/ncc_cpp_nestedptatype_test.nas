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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nusing UPF = int (*(*)(int))[3];\nusing CUPF = const int (*(*)(int))[3];\nUPF upf = pick;\nUPF upf_amp = &pick;\nconst int (*cpick(int i))[3] { return &gm[i]; }\nCUPF cupf = cpick;\nint call_upf(UPF f, int k) { return f(k)[0][2]; }\nUPF take(UPF f) { return f; }\nint (*apply_upf(UPF cb))[3] { return cb(1); }\nusing Apply = int (*(*)(int (*(*)(int))[3]))[3];\nApply ap = apply_upf;\nconst int (*czero())[3] { return &gm[2]; }\nusing FnC0 = const int (*())[3];\nFnC0* fnc = &czero;\nint main(){\n  gm[0][0]=1; gm[0][1]=2; gm[0][2]=3;\n  gm[1][0]=4; gm[1][1]=5; gm[1][2]=6;\n  gm[2][0]=7; gm[2][1]=8; gm[2][2]=9;\n  gm[3][0]=10; gm[3][1]=11; gm[3][2]=12;\n  int (*r)[3] = upf(1);\n  printf(\"a %d %d %d %d\\n\", upf(1)[0][2], (*upf(1))[2], upf_amp(2)[0][1], call_upf(upf,3));\n  printf(\"b %d %d %d\\n\", cupf(1)[0][2], (int)sizeof(*upf(0)), (int)sizeof(upf(0)[0]));\n  UPF c1 = static_cast<UPF>(pick);\n  UPF c2 = (int (*(*)(int))[3])pick;\n  printf(\"c %d %d %d\\n\", c1(2)[0][0], c2(3)[0][2], ap(pick)[0][1]);\n  upf = take(pick);\n  r = upf(1);\n  printf(\"d %d %d\\n\", r[0][1], (*r)[2]);\n  printf(\"e %d %d\\n\", fnc()[0][2], (int)sizeof(*fnc()));\n  return 0;\n}\n"
