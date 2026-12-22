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
.str "extern \"C\" int printf(const char*,...);\nstruct S { operator int(){ return 10; } operator double(){ return 2.5; } };\nstruct W { operator int(){ return 5; } operator long long(){ return 10000000000LL; } };\nstruct F { operator float(){ return 1.5f; } operator double(){ return 2.25; } };\nstruct R { int v; R():v(7){} operator int&(){ return v; } operator double(){ return 2.5; } };\nstruct E { operator int(){ return 10; } explicit operator double(){ return 2.5; } };\nstruct One { operator int(){ return 42; } };\nint main(){\n  S s;\n  printf(\"a %g %d %g %d\\n\", s + 0.5, s + 1, 0.5 + s, 1 + s);\n  printf(\"b %g %d %g\\n\", s * 2.0, s * 3, s - 0.25);\n  printf(\"c %d %d %d %d\\n\", s == 2.5, s < 2.25, 2.5 == s, 2.0 < s);\n  W w; long long ll = 2;\n  printf(\"d %lld %d\\n\", w + ll, w + 2);\n  F f;\n  printf(\"e %g %g\\n\", f + 0.5, (double)(f + 0.5f));\n  R r;\n  printf(\"f %g %d\\n\", r + 0.5, r + 1);\n  E e;\n  printf(\"g %g\\n\", e + 0.5);\n  One o;\n  printf(\"h %d %g\\n\", o + 1, o + 0.5);\n  printf(\"end\\n\");\n  return 0;\n}\n"
