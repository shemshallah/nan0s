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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nint (*(* const gcf)(int))[3] = pick;\nint (*(*gf)(int))[3] = pick;\nint (*(* const ga[2])(int))[3] = { pick, pick };\ntypedef int (*(* const CFn)(int))[3];\nusing UFn = int (*(* const)(int))[3];\nstruct S {\n  int (*(* const f)(int))[3] = pick;\n};\nstruct D : S {};\nstruct Ctor {\n  int (*(* const f)(int))[3];\n  Ctor(): f(pick) {}\n};\nint call_pf(int (*(* const cb)(int))[3], int k){ return cb(k)[0][2]; }\nint main(){\n  gm[0][0]=1; gm[0][1]=2; gm[0][2]=3;\n  gm[1][0]=4; gm[1][1]=5; gm[1][2]=6;\n  gm[2][0]=7; gm[2][1]=8; gm[2][2]=9;\n  gm[3][0]=10; gm[3][1]=11; gm[3][2]=12;\n  int (*(* const lcf)(int))[3] = pick;\n  static int (*(* const scf)(int))[3] = pick;\n  CFn cf = pick;\n  UFn uf = pick;\n  S s;\n  S t = s;\n  D d;\n  Ctor c;\n  int (*(*casted)(int))[3] = static_cast<int (*(* const)(int))[3]>(pick);\n  int (*(*aft)(int))[3] = pick;\n  printf(\"a %d %d %d %d\\n\", gcf(1)[0][2], lcf(2)[0][1], scf(3)[0][0], ga[1](0)[0][1]);\n  printf(\"b %d %d %d %d\\n\", cf(1)[0][1], uf(2)[0][2], s.f(3)[0][1], d.f(1)[0][0]);\n  printf(\"c %d %d %d %d\\n\", t.f(2)[0][0], c.f(1)[0][1], call_pf(pick, 2), casted(3)[0][2]);\n  printf(\"d %d %d %d %d\\n\", (int)sizeof(gcf), (int)sizeof(*gcf(1)), (int)sizeof(gcf(1)[0]), (int)sizeof(ga));\n  aft = &pick;\n  gf = &pick;\n  printf(\"e %d %d %d %d\\n\", aft(1)[0][2], gf(2)[0][1], gcf(0)[0][2], pick(3)[0][0]);\n  return 0;\n}\n"
