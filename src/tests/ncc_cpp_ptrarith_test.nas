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
.str "extern \"C\" int printf(const char*,...);\nint hits;\nvoid f(const char* p){ hits = hits + 1; }\nvoid f(int x){ hits = hits + 10; }\nvoid gb(bool b, int tag){ if (b) hits = hits + tag; }\nbool rb(const char* p){ return p; }\nint main(){\n  bool b = \"abc\";\n  bool b2 = static_cast<bool>(\"abc\");\n  bool b3 = false; b3 = \"xyz\";\n  const char* p = \"abc\";\n  long long x = (long long)p;\n  long long y = reinterpret_cast<long long>(p);\n  f(\"abc\");\n  f(3);\n  gb(\"hello\", 100);\n  bool r = rb(p);\n  printf(\"%d %d %d %d %d %d %d\\n\",\n    (int)b, (int)b2, (int)b3, (int)(x != 0), (int)(y != 0), hits, (int)r);\n  return 0;\n}\n"
