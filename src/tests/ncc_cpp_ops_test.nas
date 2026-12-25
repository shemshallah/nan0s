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
.str "extern \"C\" int putchar(int);\nint main(){\n  int a=1,b=2;\n  if (a and b) putchar(65);\n  if (not 0) putchar(66);\n  if ((a xor 3)==2) putchar(67);\n  int c = 5 bitand 3; if (c==1) putchar(68);\n  if ((5 bitor 2)==7) putchar(69);\n  if ((compl 5)==-6) putchar(70);\n  if (3 not_eq 4) putchar(71);\n  double d=3.9; int i=static_cast<int>(d); if (i==3) putchar(72);\n  int *p=&a; long v=reinterpret_cast<long>(p); if (v!=0) putchar(73);\n  const int ci=7; int& jr=const_cast<int&>(ci); int j=jr; if (j==7) putchar(74);\n  double e=2.5; int k=dynamic_cast<int>(e); if (k==2) putchar(75);\n  putchar(10);\n  return 0;\n}\n"
