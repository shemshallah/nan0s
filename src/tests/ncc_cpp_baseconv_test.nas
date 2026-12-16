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
.str "extern \"C\" int printf(const char*,...);\nstruct Base { int a; Base(): a(7) {} int get(){ return a; } };\nstruct Pub : public Base { int b; Pub(): b(3) {} };\nstruct Pro : protected Base {\npublic:\n  int c;\n  Pro(): c(5) {}\n  int inside(){ Base* p = this; Base& r = *this; Base* q = 0; q = this; return p->a + r.a + q->a; }\n  Base* selfp(){ return static_cast<Base*>(this); }\n  Base& selfr(){ return *this; }\n};\nstruct Pro2 : public Pro {\n  Pro2(): Pro() {}\n  int inside2(){ Base* p = this; Base& r = *this; return p->a + r.a; }\n  Base* selfp2(){ return this; }\n};\nclass Priv : private Base {\npublic:\n  int d;\n  Priv(): d(2) {}\n  int inside(){ Base* p = this; Base& r = *this; Base* q = 0; q = this; return p->a + r.a + q->a; }\n  Base* selfp(){ return this; }\n  friend int friend_conv(Priv* q);\n};\nint friend_conv(Priv* q){ Base* p = q; Base& r = *q; return p->a + r.a; }\nstruct Taker { int v; Taker(Base& b): v(b.a) {} };\nint use_ptr(Base* p){ return p->a; }\nint use_ref(Base& r){ return r.a; }\nBase* ret_ptr(Pub* p){ return p; }\nBase& ret_ref(Pub& r){ return r; }\nint main(){\n  Pub pub; Base* pp = &pub; Base& pr = pub;\n  printf(\"%d %d %d %d\\n\", pp->a, pr.a, use_ptr(&pub), use_ref(pub));\n  printf(\"%d %d\\n\", ret_ptr(&pub)->a, ret_ref(pub).a);\n  Taker tk(*pp); printf(\"%d\\n\", tk.v);\n  Base* sp = static_cast<Base*>(&pub); printf(\"%d\\n\", sp->get());\n  Pro pro; printf(\"%d %d %d\\n\", pro.inside(), pro.selfp()->a, pro.selfr().a);\n  Pro2 pro2; printf(\"%d %d %d\\n\", pro2.inside2(), pro2.selfp2()->a, pro2.inside());\n  Priv prv; printf(\"%d %d %d\\n\", prv.inside(), prv.selfp()->a, friend_conv(&prv));\n  return 0;\n}\n"
