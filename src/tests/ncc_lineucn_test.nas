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
.str "extern \"C\" int printf(const char*,...);\nstatic void dump(const char *p, int n){ int i; printf(\"n=%d:\",n); for(i=0;i<n;i++) printf(\" %02x\", (unsigned char)p[i]); printf(\"\\n\"); }\nint main(){\n#line 10 \"a\\u00e9b.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 20 \"c\\U0001F600d.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 30 \"e\\u03b1f.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 40 \"g\\u4e2dh.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 50 \"i\\u0061j.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 60 \"k\\u0080l.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 70 \"m\\u0000n.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 80 \"o\\u000dp.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n#line 90 \"q\\U00000041r.c\"\n  dump(__FILE__, (int)sizeof(__FILE__));\n  return 0;\n}\n"
