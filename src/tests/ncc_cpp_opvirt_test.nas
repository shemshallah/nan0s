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
.str "extern \"C\" int printf(const char*,...);\nstruct Arr {\n  int a[3];\n  Arr(){ a[0]=4; a[1]=5; a[2]=6; }\n  int& operator[](int i){ return a[i]; }\n  int at(int i){ return (*this)[i] * 10; }\n};\nstruct Tmp {\n  int v[2];\n  Tmp(){ v[0]=7; v[1]=8; }\n  int operator[](int i){ return v[i]; }\n};\nstruct VBase {\n  int a[2];\n  VBase(){ a[0]=1; a[1]=2; }\n  virtual int operator[](int i){ return 10 + a[i]; }\n  virtual int operator()(int x){ return 100 + x; }\n};\nstruct VDer : VBase {\n  int b[2];\n  VDer(){ b[0]=3; b[1]=4; }\n  int operator[](int i){ return 20 + b[i]; }\n  int operator()(int x){ return 200 + x; }\n};\nstruct VDeep : VDer {\n  int operator[](int i){ return 30 + i; }\n};\nstruct VExt {\n  int k;\n  VExt():k(5){}\n  virtual int operator[](int i);\n};\nint VExt::operator[](int i){ return k * 10 + i; }\nstruct VExt2 : VExt {\n  int operator[](int i){ return 900 + i; }\n};\nstruct RefRet {\n  int v;\n  RefRet():v(1){}\n  virtual int& operator[](int i){ return v; }\n};\nstruct RefRetD : RefRet {\n  int w;\n  RefRetD():w(2){}\n  int& operator[](int i){ return w; }\n};\nint main(){\n  Arr arr;\n  Arr &ar = arr;\n  Arr *ap = &arr;\n  printf(\"a %d %d %d %d\\n\", arr[1], ar[1], (*ap)[1], arr.at(2));\n  arr[1] = 55;\n  printf(\"b %d %d\\n\", arr.at(1), (*ap)[1]);\n  printf(\"c %d\\n\", Tmp()[1]);\n  VBase vb;\n  VDer vd;\n  VBase *bp = &vd;\n  VBase &br = vd;\n  printf(\"d %d %d %d %d\\n\", vb[1], vd[1], (*bp)[1], br[1]);\n  printf(\"e %d %d %d %d\\n\", vb(3), vd(3), (*bp)(3), br(3));\n  VDeep vp;\n  VBase *bpp = &vp;\n  VDer *dpp = &vp;\n  printf(\"f %d %d %d\\n\", vp[1], (*bpp)[1], (*dpp)[1]);\n  VExt ve;\n  VExt2 ve2;\n  VExt *ep = &ve2;\n  printf(\"g %d %d %d\\n\", ve[2], ve2[2], (*ep)[2]);\n  RefRetD rr;\n  RefRet *rp = &rr;\n  (*rp)[0] = 9;\n  printf(\"h %d %d\\n\", rr.w, (*rp)[0]);\n  return 0;\n}\n"
