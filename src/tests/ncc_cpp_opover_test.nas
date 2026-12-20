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
.str "extern \"C\" int printf(const char*,...);\nint logv = 0;\nstruct R {\n  int v;\n  R(int x):v(x){}\n  ~R(){ logv = logv * 10 + v; }\n  int get(){ return v; }\n};\nstruct V {\n  int x;\n  V(int a):x(a){}\n  int operator+(int y);\n  int operator-(int y){ return x - y; }\n  int operator*(int y){ return x * y; }\n  int operator/(int y){ return x / y; }\n  int operator%(int y){ return x % y; }\n  int operator<<(int y){ return (x << y) + 100; }\n  int operator>>(int y){ return (x >> y) + 200; }\n  int operator&(int y){ return (x & y) + 300; }\n  int operator|(int y){ return (x | y) + 400; }\n  int operator^(int y){ return (x ^ y) + 500; }\n  int operator<(int y){ return (x < y) + 600; }\n  int operator>(int y){ return (x > y) + 610; }\n  int operator<=(int y){ return (x <= y) + 620; }\n  int operator>=(int y){ return (x >= y) + 630; }\n  int operator==(int y){ return (x == y) + 640; }\n  int operator!=(int y){ return (x != y) + 650; }\n};\nint V::operator+(int y){ return x + y + 1; }\nstruct D : V { D(int a):V(a){} };\nstruct P {\n  int x;\n  P(int a):x(a){}\n  R operator*(int y){ return R(x * y); }\n};\nstruct Q {\n  int x;\n  Q(int a):x(a){}\n  ~Q(){ logv = logv * 10 + x; }\n  int operator+(int y){ return x + y; }\n};\nint main(){\n  V v(6);\n  int z = 3;\n  printf(\"arith %d %d %d %d %d\\n\", v+3, v-2, v*3, v/4, v%4);\n  printf(\"shift %d %d\\n\", v<<2, v>>1);\n  printf(\"bit %d %d %d\\n\", v&3, v|3, v^3);\n  printf(\"rel %d %d %d %d %d %d\\n\", v<10, v>3, v<=6, v>=7, v==6, v!=6);\n  printf(\"chain %d %d\\n\", (v+1)*2, v+z+1);\n  D d(5);\n  printf(\"der %d\\n\", d+2);\n  P p(7);\n  logv = 0;\n  int q = (p * 5).get();\n  printf(\"cls %d %d\\n\", q, logv);\n  logv = 0;\n  int fp = Q(4) + 5;\n  printf(\"prv %d %d\\n\", fp, logv);\n  return 0;\n}\n"
