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
.str "#include <math.h>\n#include <string.h>\nint printf(const char*, ...);\n\nint main(void) {\n  unsigned long long dv[10];\n  dv[0] = 0x0000000000000000ULL;\n  dv[1] = 0x8000000000000000ULL;\n  dv[2] = 0x0000000000000001ULL;\n  dv[3] = 0x8000000000000001ULL;\n  dv[4] = 0x0010000000000000ULL;\n  dv[5] = 0x7FEFFFFFFFFFFFFFULL;\n  dv[6] = 0x7FF0000000000000ULL;\n  dv[7] = 0xFFF0000000000000ULL;\n  dv[8] = 0x7FF8000000000000ULL;\n  dv[9] = 0xFFF0000000000001ULL;\n  int i;\n  for (i = 0; i < 10; i++) {\n    unsigned long long u = dv[i];\n    double d;\n    memcpy(&d, &u, 8);\n    printf(\"d%d %d %d %d %d %d %d %d %d %d %d\\n\", i,\n      isnan(d), isinf(d), isfinite(d), isnormal(d), signbit(d),\n      fpclassify(d) == FP_NAN, fpclassify(d) == FP_INFINITE,\n      fpclassify(d) == FP_ZERO, fpclassify(d) == FP_SUBNORMAL,\n      fpclassify(d) == FP_NORMAL);\n  }\n  unsigned int fv[8];\n  fv[0] = 0x00000000U;\n  fv[1] = 0x80000000U;\n  fv[2] = 0x00000001U;\n  fv[3] = 0x00800000U;\n  fv[4] = 0x7F800000U;\n  fv[5] = 0xFF800000U;\n  fv[6] = 0x7FC00000U;\n  fv[7] = 0xBF800000U;\n  for (i = 0; i < 8; i++) {\n    unsigned int fu = fv[i];\n    float f;\n    memcpy(&f, &fu, 4);\n    printf(\"f%d %d %d %d %d %d %d %d %d %d %d\\n\", i,\n      isnan(f), isinf(f), isfinite(f), isnormal(f), signbit(f),\n      fpclassify(f) == FP_NAN, fpclassify(f) == FP_INFINITE,\n      fpclassify(f) == FP_ZERO, fpclassify(f) == FP_SUBNORMAL,\n      fpclassify(f) == FP_NORMAL);\n  }\n  printf(\"lit %d %d %d %d %d %d\\n\", isnan(1.5), isinf(-1.0),\n    isfinite(1.0), isnormal(1e-310), signbit(-1.5),\n    fpclassify(-0.0) == FP_ZERO);\n  unsigned long long infu = 0xFFF0000000000000ULL;\n  double dinf;\n  memcpy(&dinf, &infu, 8);\n  if (isinf(dinf) && signbit(dinf) && !isfinite(dinf) && !isnormal(dinf) && !isnan(dinf))\n    printf(\"cond ok\\n\");\n  return 0;\n}\n"
