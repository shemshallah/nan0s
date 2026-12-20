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
.str "extern \"C\" int printf(const char*,...);\nint logv = 0;\nstruct T { int v; T(int x):v(x){} ~T(){ logv = logv * 10 + v; } int get(){ return v; } };\nvoid sink(T t){ }\nint retfunc(){ return T(7).get(); }\nstruct Inner { int v; Inner(int x):v(x){} ~Inner(){ logv = logv * 10 + v; } };\nstruct Mid { Inner i; Mid(int x):i(x){} };\nstruct Outer { int pad; Inner i; Outer(int x):pad(0),i(x){} };\nstruct Base { int v; Base(int x):v(x){} ~Base(){ logv = logv * 10 + v; } };\nstruct Derived : Base { Derived(int x):Base(x){} };\nstruct W { T t; W(int x):t(x){} };\nint ginit = T(3).get();\nint ginit2 = T(4).get();\nint ginit3 = W(5).t.get();\nvoid sinkM(Mid m){ }\nvoid sinkO(Outer o){ }\nvoid sinkD(Derived d){ }\nint main(){\n  T t(1);\n  int dummy = 0;\n  printf(\"a %d %d\\n\", t.get(), logv);\n  dummy = T(2).get();\n  printf(\"b %d\\n\", logv);\n  logv = 0;\n  dummy = T(3).get(), dummy = T(4).get();\n  printf(\"c %d\\n\", logv);\n  logv = 0;\n  sink(5);\n  printf(\"d %d\\n\", logv);\n  logv = 0;\n  int i;\n  for(i = 0; i < 2; i++){ dummy = T(6 + i).get(); }\n  printf(\"e %d\\n\", logv);\n  logv = 0;\n  int flag = 1;\n  if(flag) dummy = T(8).get(); else dummy = T(9).get();\n  printf(\"f %d\\n\", logv);\n  logv = 0;\n  if(T(1).get()){ }\n  printf(\"g %d\\n\", logv);\n  logv = 0;\n  int r = retfunc();\n  printf(\"h %d %d\\n\", r, logv);\n  logv = 0;\n  flag = 1;\n  dummy = flag ? T(8).get() : T(9).get();\n  printf(\"i %d\\n\", logv);\n  logv = 0;\n  flag = 0;\n  dummy = flag && T(5).get();\n  printf(\"j %d\\n\", logv);\n  logv = 0;\n  flag = 1;\n  dummy = flag || T(6).get();\n  printf(\"k %d\\n\", logv);\n  logv = 0;\n  flag = 0;\n  dummy = flag || T(6).get();\n  printf(\"l %d\\n\", logv);\n  logv = 0; sinkM(3); printf(\"m %d\\n\", logv);\n  logv = 0; sinkO(4); printf(\"o %d\\n\", logv);\n  logv = 0; sinkD(5); printf(\"d %d\\n\", logv);\n  printf(\"g %d %d %d %d\\n\", ginit, ginit2, ginit3, logv);\n  return 0;\n}\n"
