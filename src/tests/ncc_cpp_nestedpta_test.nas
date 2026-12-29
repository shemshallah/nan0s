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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nint (*(*gpf)(int))[3] = pick;\nint (*(*gpf_amp)(int))[3] = &pick;\ntypedef int (*(*PFn)(int))[3];\nPFn tpf = pick;\nconst int (*cpick(int i))[3] { return &gm[i]; }\nconst int (*(*gcpf)(int))[3] = cpick;\nint call_pf(int (*(*cb)(int))[3], int k) { return cb(k)[0][2]; }\nint main() {\n  int (*(*lpf)(int))[3] = pick;\n  static int (*(*spf)(int))[3] = pick;\n  int (*(*arr[2])(int))[3];\n  arr[0] = pick; arr[1] = &pick;\n  gm[0][0]=1; gm[0][1]=2; gm[0][2]=3;\n  gm[1][0]=4; gm[1][1]=5; gm[1][2]=6;\n  gm[2][0]=7; gm[2][1]=8; gm[2][2]=9;\n  gm[3][0]=10; gm[3][1]=11; gm[3][2]=12;\n  int (*r)[3] = gpf(1);\n  printf(\"a %d %d %d %d\\n\", gpf(1)[0][2], (*gpf(1))[2], gpf_amp(2)[0][1], call_pf(pick, 3));\n  printf(\"b %d %d %d %d\\n\", lpf(2)[0][2], spf(3)[0][1], tpf(0)[0][2], r[0][1]);\n  printf(\"c %d %d %d %d\\n\", gcpf(1)[0][2], cpick(2)[0][2], (int)sizeof(*gpf(0)), (int)sizeof(gpf(0)[0]));\n  printf(\"d %d %d %d %d\\n\", arr[0](1)[0][1], arr[1](2)[0][0], (*arr[0])(3)[0][2], (int)sizeof(*arr[1](0)));\n  gpf = pick; lpf = pick; r = (*lpf)(2);\n  printf(\"e %d %d %d\\n\", (*r)[1], gpf(0)[0][0], lpf(3)[0][2]);\n  return 0;\n}\n"
