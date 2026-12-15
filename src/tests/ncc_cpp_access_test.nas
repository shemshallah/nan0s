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
.str "extern \"C\" int printf(const char*,...);\nint gx = 100;\nint gval(){ return 99; }\nclass C {\npublic:\n  int a;\n  int gx;\nprivate:\n  int b;\nprotected:\n  int c;\npublic:\n  int gval(){ return 7; }\n  int peek(C* o){ return o->b; }\n  int get(){ return b + c + gx; }\n  void set(int x, int y){ b = x; c = y; }\n  int shadow(int x){ return x; }\n  int callgval(){ return gval(); }\n};\nclass D {\npublic:\n  int use(C* p){ return p->a; }\n};\nstruct S { int s; private: int hidden; public: int t; };\nclass E {\npublic:\n  int call();\nprivate:\n  int secret();\n};\nint E::secret(){ return 11; }\nint E::call(){ return secret() + 1; }\nint main(){\n  C o; o.a = 1; o.gx = 10; o.set(2,3);\n  C q; q.set(10,20);\n  D d;\n  S s; s.s = 7; s.t = 8;\n  printf(\"%d %d %d %d %d %d\\n\", o.a, o.get(), o.peek(&q), d.use(&o), s.s, s.t);\n  printf(\"%d %d %d %d\\n\", o.shadow(5), o.callgval(), gx, gval());\n  E e;\n  printf(\"%d\\n\", e.call());\n  return 0;\n}\n"
