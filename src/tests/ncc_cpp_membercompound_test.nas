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
.str "extern \"C\" int printf(const char*,...);\nstruct M {\n  int v;\n  int a[3];\n  double d;\n  int* p;\n  int add(int k){ v += k; return v; }\n  int sub(int k){ v -= k; return v; }\n  int mul(int k){ v *= k; return v; }\n  int dv(int k){ v /= k; return v; }\n  int md(int k){ v %= k; return v; }\n  int shl(int k){ v <<= k; return v; }\n  int shr(int k){ v >>= k; return v; }\n  int band(int k){ v &= k; return v; }\n  int bor(int k){ v |= k; return v; }\n  int bxor(int k){ v ^= k; return v; }\n  int self(int k){ this->v += k; this->v *= 2; return v; }\n  int arr(int i, int k){ a[i] += k; a[i] *= 2; return a[i]; }\n  double dbl(double x){ d += x; d *= 2.0; return d; }\n  int* ptr(int k){ p += k; return p; }\n  int& ref(){ return v; }\n};\nint main(){\n  M m; m.v = 20;\n  int r1=m.add(5);\n  int r2=m.sub(3);\n  int r3=m.mul(2);\n  int r4=m.dv(4);\n  int r5=m.md(6);\n  int r6=m.shl(3);\n  int r7=m.shr(2);\n  int r8=m.band(6);\n  int r9=m.bor(9);\n  int r10=m.bxor(5);\n  int r11=m.self(3);\n  m.a[0]=1; m.a[1]=4; m.a[2]=7;\n  int r12=m.arr(1,3);\n  m.d=1.25;\n  double rd=m.dbl(0.5);\n  int base[3]; base[0]=10; base[1]=20; base[2]=30;\n  m.p=base;\n  int* rp=m.ptr(1);\n  int r13=m.v;\n  m.v += 7;\n  int r14=m.v;\n  m.v=10;\n  m.ref() += 5;\n  m.ref() *= 2;\n  printf(\"a %d %d %d %d %d\\n\", r1,r2,r3,r4,r5);\n  printf(\"b %d %d %d %d %d\\n\", r6,r7,r8,r9,r10);\n  printf(\"c %d %d %d %d %d\\n\", r11,r12,(int)(rd*10),*rp,r13);\n  printf(\"d %d %d %d %d\\n\", r14,m.a[0],m.a[2],(int)(m.d*10));\n  printf(\"e %d %d\\n\", m.v, m.ref());\n  return 0;\n}\n"
