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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nstruct S {\n  static int (*p)[3];\n  static const int (*cp)[3];\n  static int (* const kp)[3];\n  static int (*zero)[3];\n  static int (*secret)[3];\n  int get(){ return p[1][2]; }\n  int getk(){ return kp[0][1]; }\n  friend int read_secret();\n};\nint (*S::p)[3] = gm;\nconst int (*S::cp)[3] = &gm[0];\nint (* const S::kp)[3] = &gm[1];\nint (*S::zero)[3];\nint (*S::secret)[3] = &gm[2];\nint read_secret(){ return S::secret[0][1]; }\nstruct Outer {\n  struct Inner {\n    static int (*ip)[3];\n  };\n};\nint (*Outer::Inner::ip)[3] = &gm[3];\nstruct In {\n  inline static int (*p)[3] = gm;\n  inline static const int (*cp)[3] = &gm[1];\n};\nint main(){\n  gm[0][0]=1; gm[0][1]=2; gm[0][2]=3;\n  gm[1][0]=4; gm[1][1]=5; gm[1][2]=6;\n  gm[2][0]=7; gm[2][1]=8; gm[2][2]=9;\n  gm[3][0]=10; gm[3][1]=11; gm[3][2]=12;\n  S s; S *sp = &s;\n  printf(\"a %d %d %d %d\\n\", S::p[1][2], S::cp[2][1], S::kp[0][1], S::secret[0][1]);\n  printf(\"b %d %d %d %d\\n\", s.get(), s.getk(), sp->p[2][0], read_secret());\n  printf(\"c %d %d %d %d\\n\", Outer::Inner::ip[0][0], In::p[1][1], In::cp[2][2], S::zero == 0);\n  printf(\"d %d %d %d %d\\n\", (int)sizeof(S::p), (int)sizeof(*S::p), (int)sizeof(S::p[1]), (int)sizeof(gm));\n  S::p = &gm[2];\n  S::cp = &gm[3];\n  S::secret = &gm[0];\n  printf(\"e %d %d %d %d\\n\", S::p[0][1], S::cp[0][1], s.get(), read_secret());\n  printf(\"f %d %d\\n\", sp->p[0][2], s.kp[0][2]);\n  return 0;\n}\n"
