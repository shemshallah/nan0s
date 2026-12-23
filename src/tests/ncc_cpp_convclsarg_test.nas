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
.str "extern \"C\" int printf(const char*,...);\nstruct A { int x; A(int v):x(v){} };\nstruct B { int x; B(int v):x(v){} };\nstruct D : B { D(int v):B(v){} };\nstruct C { int v; C(int x):v(x){} C(const A& a):v(a.x+10){} };\nstruct V { int v; V(A a):v(a.x+20){} };\nstruct E { int v; E(const B& b):v(b.x+30){} };\nstruct H { int v; H(const C& c):v(c.v+1){} };\nstruct UA { int v; UA(int x):v(x){} UA(const A& a):v(a.x+40){} UA& operator=(const UA& o){ v=o.v+100; return *this; } };\nstruct RC { int v; RC(int x):v(x){} RC(const A& a):v(a.x+60){ printf(\"CC %d\\n\",v); } ~RC(){ printf(\"CD %d\\n\",v); } };\nstruct M { void m(const C& c){ printf(\"mc %d\\n\",c.v); } };\nvoid takeC(const C& c){ printf(\"tc %d\\n\",c.v); }\nvoid takeV(V v){ printf(\"tv %d\\n\",v.v); }\nvoid takeRC(const RC& r){ printf(\"tr %d\\n\",r.v); }\nC makeC(){ A x(11); return x; }\nA ga(4);\nC gc = ga;\nint main(){\n  A a(7);\n  C c = a;\n  C c2 = A(5);\n  C cb = { a };\n  V v = a;\n  V v2 = A(6);\n  E e = D(8);\n  H h = c;\n  printf(\"a %d c %d c2 %d cb %d v %d v2 %d e %d h %d\\n\",a.x,c.v,c2.v,cb.v,v.v,v2.v,e.v,h.v);\n  C arr[2] = { a, A(3) };\n  printf(\"arr %d %d\\n\", arr[0].v, arr[1].v);\n  C mr = makeC();\n  printf(\"mr %d gc %d\\n\", mr.v, gc.v);\n  C ca(0);\n  ca = a;\n  UA ua(0);\n  ua = a;\n  printf(\"ca %d ua %d\\n\", ca.v, ua.v);\n  takeC(a);\n  takeC(A(4));\n  takeV(a);\n  takeV(A(6));\n  M m; m.m(a);\n  {\n    const RC& r = a;\n    printf(\"r1 %d\\n\", r.v);\n  }\n  {\n    const RC& r = A(9);\n    printf(\"r2 %d\\n\", r.v);\n  }\n  takeRC(a);\n  printf(\"end\\n\");\n  return 0;\n}\n"
