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
.str "extern \"C\" int printf(const char*,...);\n\nstruct O1 { enum E : int; };\nenum O1::E : int { O1A = 1, O1B = 5 };\nstruct O2 { enum class E : short; };\nenum class O2::E : short { O2A = 2, O2B = 300 };\nstruct O3 { enum struct E : unsigned char; };\nenum struct O3::E : unsigned char { O3A = 7, O3B = 200 };\nint o1arr[O1::O1B];\n\nclass Priv {\n  enum E : short;\n  enum class SE : short;\npublic:\n  static int f();\n  static int g();\n};\nenum Priv::E : short { P1 = 3, P2 = 8 };\nenum class Priv::SE : short { S1 = -2, S2 = 6 };\nint Priv::f(){ return (int)E::P2 + (int)Priv::E::P1; }\nint Priv::g(){ return (int)SE::S2 + (int)Priv::SE::S1; }\n\nclass Pv {\n  enum class PE : short;\n  friend struct PvFriend;\npublic:\n  static int get();\n};\nenum class Pv::PE : short { PX = 5 };\nstruct PvFriend { int read(){ return (int)Pv::PE::PX + 1; } };\nint Pv::get(){ return (int)PE::PX + 2; }\n\nstruct A {\n  struct B {\n    enum E : unsigned short;\n    enum class S : short;\n  };\n};\nenum A::B::E : unsigned short { ABE1 = 4, ABE2 = 500 };\nenum class A::B::S : short { ABS1 = -3, ABS2 = 9 };\n\nstruct NoUnder { enum class E; };\nenum class NoUnder::E { N1 = 6, N2 = 8 };\n\nstruct Dep { enum class E : int; };\nenum class Dep::E : int { DA = 2, DB = DA + 5, DC = DB * 2 };\n\nint main() {\n  enum O1::E e1 = O1::O1B;\n  O2::E e2 = O2::E::O2B;\n  O3::E e3 = O3::E::O3B;\n  printf(\"a %d %d %d %d %d %d\\n\", (int)e1, (int)e2, (int)e3, O1::E::O1A, O2::E::O2A, O3::E::O3A);\n  printf(\"b %d %d %d %d %d\\n\", (int)sizeof(O1::E), (int)sizeof(O2::E), (int)sizeof(O3::E), (int)sizeof(o1arr), (int)o1arr[0]);\n  PvFriend pf;\n  printf(\"c %d %d %d %d\\n\", Priv::f(), Priv::g(), Pv::get(), pf.read());\n  printf(\"d %d %d %d %d\\n\", A::B::E::ABE2, A::B::S::ABS2, (int)sizeof(A::B::E), (int)sizeof(A::B::S));\n  NoUnder::E nu = NoUnder::E::N2;\n  Dep::E de = Dep::E::DC;\n  printf(\"e %d %d %d %d\\n\", (int)nu, (int)de, (int)sizeof(NoUnder::E), (int)sizeof(Dep::E));\n  return 0;\n}\n"
