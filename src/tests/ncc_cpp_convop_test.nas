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
.str "extern \"C\" int printf(const char*,...);\nclass T {\npublic:\n  int x;\n  T(int v): x(v) {}\n  operator int(){ return x; }\n  operator double(){ return (double)x + 0.5; }\n};\nclass A { public: int a; A(): a(1) {} };\nclass ConvBase {\npublic:\n  int b;\n  ConvBase(int v): b(v) {}\n  operator int(){ return b + 100; }\n};\nclass MixConv : public A, public ConvBase {\npublic:\n  MixConv(int v): ConvBase(v) {}\n};\nclass VBase {\npublic:\n  virtual operator int(){ return 1; }\n};\nclass VDer : public VBase {\npublic:\n  operator int(){ return 2; }\n};\nint take(int a){ return a * 3; }\ndouble taked(double d){ return d + 1.0; }\nint main(){\n  T t(7);\n  int i = t;\n  double d = t;\n  printf(\"%d %.1f %d %.1f\\n\", i, d, take(t), taked(t));\n  i = t; d = t;\n  printf(\"%d %.1f\\n\", i, d);\n  MixConv mc(5);\n  int im = mc;\n  printf(\"mix %d\\n\", im);\n  VDer vd; VBase& rb = vd;\n  int iv = vd; int ir = rb;\n  printf(\"virt %d %d\\n\", iv, ir);\n  return 0;\n}\n"
