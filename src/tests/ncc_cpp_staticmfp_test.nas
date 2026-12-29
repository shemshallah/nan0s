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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  int v;\n  C(): v(7) {}\n  int add(int x){ return v + x; }\n  int mul(int x){ return v * x; }\n  int get() const { return v + 10; }\n  int get2() const { return v + 20; }\n};\nstruct S {\n  static int (C::*mp)(int);\n  static int (C::* const cmp)(int);\n  static int (C::*mp2[2])(int);\n  static int (C::* const cmp2[2])(int);\n  static int (C::*cm)() const;\n  inline static int (C::*inl)(int) = &C::add;\n  inline static int (C::* const inl_c)(int) = &C::mul;\n  inline static int (C::*inl_arr[2])(int) = { &C::add, &C::mul };\n  int apply(C& c, int x){ return (c.*mp)(x); }\n  friend int secret_call(C& c);\nprivate:\n  static int (C::*secret)(int);\n};\nint (C::*S::mp)(int) = &C::add;\nint (C::* const S::cmp)(int) = &C::mul;\nint (C::*S::mp2[2])(int) = { &C::add, &C::mul };\nint (C::* const S::cmp2[2])(int) = { &C::mul, &C::add };\nint (C::*S::cm)() const = &C::get;\nint (C::*S::secret)(int) = &C::add;\nint secret_call(C& c){ return (c.*S::secret)(3); }\nstruct Outer {\n  struct Inner {\n    static int (C::*mp)(int);\n  };\n};\nint (C::*Outer::Inner::mp)(int) = &C::add;\nint main(){\n  C c;\n  S s;\n  printf(\"a %d %d %d %d\\n\", (c.*S::mp)(3), (c.*S::cmp)(2), (c.*S::mp2[1])(3), (c.*S::cmp2[0])(2));\n  printf(\"b %d %d %d %d\\n\", (c.*S::cm)(), s.apply(c,5), secret_call(c), (c.*S::inl)(4));\n  printf(\"c %d %d %d %d\\n\", (c.*S::inl_c)(3), (c.*S::inl_arr[1])(2), (c.*Outer::Inner::mp)(6), s.apply(c,1));\n  S::mp = &C::mul;\n  S::cm = &C::get2;\n  S::mp2[0] = &C::mul;\n  printf(\"d %d %d %d %d\\n\", (c.*S::mp)(3), (c.*S::cm)(), (c.*S::mp2[0])(2), secret_call(c));\n  return 0;\n}\n"
