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
.str "extern \"C\" int printf(const char*,...);\nclass Vault {\n  int secret;\n  static int count;\n  int bump(){ return secret + 1; }\npublic:\n  friend class Auditor;\n  friend int reveal(Vault* v);\n  friend int combined(Vault* v);\n  Vault(int s){ secret = s; }\n  int get(){ return secret; }\n};\nint Vault::count = 12;\nint reveal(Vault* v){ return v->secret; }\nint combined(Vault* v){ return v->secret + v->bump(); }\nclass Auditor {\npublic:\n  int read(Vault* v){ return v->secret + v->bump(); }\n  int stat(){ return Vault::count; }\n  int make(){ Vault t(31); return t.get(); }\n  int call(Vault* v){ return reveal(v); }\n};\nclass InnerF {\n  int secret;\npublic:\n  InnerF(int s): secret(s) {}\n  friend int inline_peek(InnerF& x){ return x.secret + x.bump(); }\n  friend int inline_sum(InnerF* p, int k){ return p->secret + p->bump() + k; }\nprivate:\n  int bump(){ return secret + 1; }\n};\nint main(){\n  Vault v(20);\n  Auditor a;\n  printf(\"%d %d %d %d\\n\", v.get(), reveal(&v), combined(&v), a.read(&v));\n  printf(\"%d %d %d\\n\", a.stat(), a.make(), a.call(&v));\n  InnerF q(30);\n  printf(\"%d %d\\n\", inline_peek(q), inline_sum(&q, 5));\n  return 0;\n}\n"
