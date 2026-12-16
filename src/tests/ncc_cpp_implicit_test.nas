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
.str "extern \"C\" int printf(const char*,...);\nint live = 0;\nclass Leaf {\npublic:\n  int v = 3;\n  Leaf(){ live = live + 1; }\n  ~Leaf(){ live = live - 1; printf(\"L\\n\"); }\n};\nclass Inner { public: Leaf lf; };\nclass Outer { public: Inner in; Leaf arr[2]; int x = 7; };\nclass User { public: Inner in; Leaf arr[2]; int y; User(int k): y(k) {} ~User(){} };\nOuter g;\nint main(){\n  printf(\"init %d\\n\", live);\n  { Outer a; printf(\"local %d %d %d %d\\n\", a.in.lf.v, a.arr[0].v, a.x, live); }\n  printf(\"after %d\\n\", live);\n  { User u(9); printf(\"user %d %d %d %d\\n\", u.in.lf.v, u.arr[0].v, u.y, live); }\n  printf(\"end %d\\n\", live);\n  return 0;\n}\n"
