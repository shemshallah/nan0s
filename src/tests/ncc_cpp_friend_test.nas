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
.str "extern \"C\" int printf(const char*,...);\nclass Vault {\n  int secret;\n  static int count;\n  int bump(){ return secret + 1; }\npublic:\n  friend class Auditor;\n  friend int reveal(Vault* v);\n  friend int combined(Vault* v);\n  Vault(int s){ secret = s; }\n  int get(){ return secret; }\n};\nint Vault::count = 12;\nint reveal(Vault* v){ return v->secret; }\nint combined(Vault* v){ return v->secret + v->bump(); }\nclass Auditor {\npublic:\n  int read(Vault* v){ return v->secret + v->bump(); }\n  int stat(){ return Vault::count; }\n  int make(){ Vault t(31); return t.get(); }\n  int call(Vault* v){ return reveal(v); }\n};\nint main(){\n  Vault v(20);\n  Auditor a;\n  printf(\"%d %d %d %d\\n\", v.get(), reveal(&v), combined(&v), a.read(&v));\n  printf(\"%d %d %d\\n\", a.stat(), a.make(), a.call(&v));\n  return 0;\n}\n"
