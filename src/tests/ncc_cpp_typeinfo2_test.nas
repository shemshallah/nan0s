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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int b; B():b(1){} virtual ~B(){} virtual int f(){ return 1; } };\nstruct D : B { int d; D():d(2){} int f(){ return 2; } };\nstruct P { int p; P():p(3){} };\nint main(){\n  D d; B* p = &d; P pp;\n  const std::type_info& t = typeid(*p);\n  std::type_info t2 = typeid(d);\n  printf(\"n %s %s %s %s %s\\n\", t.name(), t2.name(), typeid(B).name(), typeid(int).name(), typeid(double).name());\n  printf(\"s %s\\n\", typeid(pp).name());\n  printf(\"q %d %d %d %d\\n\", t == typeid(D), t == t2, t != typeid(B), typeid(int) == typeid(int));\n  int bd = typeid(D).before(typeid(B));\n  int db = typeid(B).before(typeid(D));\n  int dd = typeid(D).before(typeid(D));\n  printf(\"b %d %d %d %d\\n\", bd + db, bd != db, dd, typeid(B).before(typeid(B)));\n  printf(\"h %d %d %d\\n\", typeid(D).hash_code() == t2.hash_code(), typeid(D).hash_code() != typeid(B).hash_code(), (int)sizeof(std::type_info));\n  printf(\"c %d %d %d\\n\", typeid(D).name()[0] == 'D', typeid(int).name()[0] == 'i', typeid(int).name()[2] == 't');\n  return 0;\n}\n"
