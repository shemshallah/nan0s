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
.str "#define caf\\u00e9 7\n#define \\u03b1 5\n#define δ 13\n#define F\\u00e9(x) ((x) + caf\\u00e9)\n#define G(x) ((x) * 2)\n#ifdef café\n#define HAVE_RAW 1\n#else\n#define HAVE_RAW 0\n#endif\n#ifdef caf\\u00e9\n#define HAVE_UCN 1\n#else\n#define HAVE_UCN 0\n#endif\n#if defined(\\u03b1) && defined(α)\n#define HAVE_DEF 11\n#else\n#define HAVE_DEF 0\n#endif\n#define gone\\u00e9 9\n#undef goneé\n#ifdef gone\\u00e9\n#define AFTER_UNDEF 1\n#else\n#define AFTER_UNDEF 0\n#endif\nextern \"C\" int printf(const char*,...);\nint main(){\n  int raw = 3;\n  printf(\"a %d %d %d %d %d %d %d %d\\n\", raw, café, \\u03b1, α, \\u03b4, Fé(2), F\\u00e9(2), G(α));\n  printf(\"b %d %d %d %d\\n\", HAVE_RAW, HAVE_UCN, HAVE_DEF, AFTER_UNDEF);\n  return 0;\n}\n"
