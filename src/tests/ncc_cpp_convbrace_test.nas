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
.str "extern \"C\" int printf(const char*,...);\nclass T {\npublic:\n  int x;\n  int y;\n  T(): x(1), y(2) {}\n  T(int v): x(v+10), y(v+20) {}\n};\nclass P {\npublic:\n  int v;\n  P(int a, int b): v(a*100+b) {}\n};\nT garr[2] = {{5},{6}};\nP gu[2] = {{1,2},{3,4}};\nint main(){\n  T arr[2] = {{7},{8}};\n  T emp[2] = {{},{}};\n  P lp[2] = {{5,6},{7,8}};\n  printf(\"%d %d %d %d %d %d\\n\", arr[0].x, arr[1].y, emp[0].x, emp[1].y, garr[0].x, garr[1].y);\n  printf(\"%d %d %d %d %d %d\\n\", gu[0].v, gu[1].v, lp[0].v, lp[1].v, arr[0].y, garr[0].x);\n  return 0;\n}\n"
