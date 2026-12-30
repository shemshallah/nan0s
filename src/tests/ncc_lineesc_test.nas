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
.str "extern \"C\" int printf(const char*,...);\nstatic void dump(const char *p, int n){ int i; printf(\"n=%d:\",n); for(i=0;i<n;i++) printf(\" %02x\", (unsigned char)p[i]); printf(\"\\n\"); }\nint main(){\n#line 10 \"a\\tb\\nc\\rd\\ve\\ff\\ag\\bh\\?i\\'j\\\"k\\\\l.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 20 \"c\\x41z.d\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 30 \"g\\101h.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 40 \"d\\0e.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 50 \"g\\15z.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 60 \"u\\8v.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n  return 0;\n}\n"
