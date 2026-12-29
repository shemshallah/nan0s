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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nconst int (*cpick(int i))[3] { return &gm[i]; }\nint (*apply_named(int (*(*cb)(int))[3], int k))[3] { return cb(k); }\nint (*apply_named_proto(int (*(*cb)(int))[3], int k))[3];\nint (*apply_named_proto(int (*(*cb)(int))[3], int k))[3] { return cb(k); }\nint (*apply_plain(int (*p)[3], int k))[3] { return &p[k]; }\nint (*apply_two(int (*(*c1)(int))[3], int (*(*c2)(int))[3], int k))[3] { return (k & 1) ? c1(k) : c2(k); }\nconst int (*apply_c(const int (*(*cb)(int))[3], int k))[3] { return cb(k); }\nint sum_rows(int (*p)[3], int k) { return p[0][k] + p[1][k]; }\nint main(){\n  gm[0][0]=1; gm[0][1]=2; gm[0][2]=3;\n  gm[1][0]=4; gm[1][1]=5; gm[1][2]=6;\n  gm[2][0]=7; gm[2][1]=8; gm[2][2]=9;\n  gm[3][0]=10; gm[3][1]=11; gm[3][2]=12;\n  int (*p1)[3] = apply_named(pick,1);\n  int (*p2)[3] = apply_named_proto(pick,2);\n  int (*p3)[3] = apply_plain(gm,1);\n  int (*p4)[3] = apply_two(pick, &pick, 3);\n  const int (*pc)[3] = apply_c(cpick, 2);\n  int (*p5)[3] = apply_two(&pick, pick, 2);\n  printf(\"a %d %d %d %d\\n\", p1[0][2], p2[0][1], p3[0][2], p4[0][0]);\n  printf(\"b %d %d %d %d\\n\", pc[0][1], p5[0][2], apply_named(pick,2)[0][1], sum_rows(gm,2));\n  printf(\"c %d %d\\n\", (int)sizeof(*p1), (int)sizeof(apply_named(pick,1)[0]));\n  return 0;\n}\n"
