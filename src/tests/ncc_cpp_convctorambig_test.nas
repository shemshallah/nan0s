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
.str "extern \"C\" int printf(const char*,...);\nstruct S { int x; S(int v):x(v){} operator int() const { return x + 5; } };\nstruct C;\nstruct A {\n  int x;\n  A(int v):x(v){}\n  operator C() const;\n};\nstruct C {\n  int v;\n  C():v(0){}\n  explicit C(const A& a):v(a.x+10){}\n};\nA::operator C() const { printf(\"opA\\n\"); C r; r.v = x + 50; return r; }\n\nstruct E;\nstruct B {\n  int x;\n  B(int v):x(v){}\n  explicit operator E() const;\n};\nstruct E {\n  int v;\n  E():v(0){}\n  E(const B& b):v(b.x+10){}\n};\nB::operator E() const { printf(\"opB\\n\"); E r; r.v = x + 50; return r; }\n\nstruct H { H(const C& c){ printf(\"hC %d\\n\", c.v); } };\nstruct HE { HE(const E& e){ printf(\"hE %d\\n\", e.v); } };\nvoid takeC(const C& c){ printf(\"tC %d\\n\", c.v); }\nvoid takeE(const E& e){ printf(\"tE %d\\n\", e.v); }\nvoid takeEv(E e){ printf(\"vE %d\\n\", e.v); }\nC retC(A& a){ return a; }\nE retE(B& b){ return b; }\n\nint main(){\n  A a(7);\n  C c = a;\n  const C& cr = a;\n  C ca; ca = a;\n  takeC(a);\n  H hc(a);\n  C rv = retC(a);\n  C d(a);\n  C cs = static_cast<C>(a);\n  printf(\"A %d %d %d %d %d %d\\n\", c.v, cr.v, ca.v, rv.v, d.v, cs.v);\n  B b(7);\n  E e = b;\n  const E& er = b;\n  E&& rr = b;\n  E eb; eb = b;\n  takeE(b);\n  takeEv(b);\n  HE he(b);\n  E rve = retE(b);\n  E de(b);\n  E es = static_cast<E>(b);\n  printf(\"B %d %d %d %d %d %d %d\\n\", e.v, er.v, rr.v, eb.v, rve.v, de.v, es.v);\n  S s(7);\n  int si = s;\n  int sc = static_cast<int>(s);\n  printf(\"S %d %d\\n\", si, sc);\n  return 0;\n}\n"
