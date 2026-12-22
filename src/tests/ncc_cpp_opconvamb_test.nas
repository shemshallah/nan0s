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
.str "extern \"C\" int printf(const char*,...);\nstruct I { operator int(){ return 10; } };\nstruct D { operator double(){ return 2.25; } };\nstruct L { operator long long(){ return 5000000000LL; } };\nstruct R { int v; R():v(7){} operator int&(){ return v; } };\nstruct E { operator int(){ return 10; } explicit operator double(){ return 2.5; } };\nstruct P { static int x; operator int*(){ return &x; } operator int(){ return 10; } };\nint P::x = 1;\nint main(){\n  I i; D d; L l; R r; E e; P p;\n  printf(\"a %g %d %g %g\\n\", d + 0.5, i + 1, i + 0.5, 0.5 + i);\n  printf(\"b %g %g\\n\", d + 2, i * 2.5);\n  long long ll = 2;\n  printf(\"c %lld %lld\\n\", l + ll, l + 2);\n  printf(\"d %g %d\\n\", r + 0.5, r + 1);\n  printf(\"e %g\\n\", e + 0.5);\n  printf(\"f %d %d %d\\n\", i == 10, (int)d == 2, p + 1);\n  double dd = d; int ii = i;\n  printf(\"g %d %d\\n\", ii, (int)dd);\n  return 0;\n}\n"
