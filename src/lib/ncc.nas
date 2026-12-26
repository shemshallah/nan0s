
; ncc.nas - NaN C compiler front end, written in raw NaN16.
; M1/M2: lexer -> recursive-descent parser -> compact stack IR -> interpreter.
; No host language is involved at run time: this file is assembled by nmk.awk
; (the seed assembler) or by the in-guest nasm0 once self-hosting is finished.
;
; ABI: r0=0 r13=1 r14=SP (grows up) r15=link. Routines that call save r15.
; All buffers live above word 1,000,000 (spec TODO A7). The 4M-word machine
; therefore holds source, IR, symbols, strings, globals and both stacks.
;
; Usage from a cart:
;   LA r1,@c_source
;   CALL @ncc_compile        ; returns 0, or prints !C<code>@<line> and HALTs
;   CALL @ncc_run            ; executes global initialisers then main()
;   HALT

.include "mpp.nas"

; ------------------------------------------------------------------ memory map
.equ NCC_IRB    1000000      ; IR: 2 words per instruction (byte 4 MB)
.equ NCC_IRMAX  400000
.equ NCC_IREND  1400000
.equ NCC_NAME   1760000      ; identifier spelling pool (4 chars/word)
.equ NCC_NAMEMAX 50000
.equ NCC_STRB   1780000      ; scratch / preprocessor text
.equ NCC_STRMAX 50000
.equ NCC_SYMB   1800000      ; 4096 entries x 16 words
.equ NCC_SYMMAX 65536
.equ NCC_SYMENTRIES 4096
.equ NCC_TYPEB  1870000      ; 4096 type entries x 8 words
.equ NCC_TYPEMAX 32768
.equ NCC_PARM   1910000      ; function parameter descriptor tables
.equ NCC_PARMMAX 32768
.equ NCC_MEMB   1950000      ; struct/union member tables
.equ NCC_MEMBMAX 32768
.equ NCC_CASEB  1990000      ; switch case table: 2048 x (value,target)
.equ NCC_CASEMAX 4096
.equ NCC_GOTOB  2000000      ; pending goto patches: 2048 x (label-sym,jmp-index)
.equ NCC_GOTOMAX 4096
.equ NCC_ESB    1400000      ; expression stack (words; byte 5.6 MB)
.equ NCC_ESMAX  200000
.equ NCC_ESEND  1600000
.equ NCC_PS     1600000      ; compiler/interpreter call stack (words; byte 6.4 MB)
; C program memory is byte-addressed: 4 payload bytes per NaN word.
.equ C_RODATA   500000       ; string literals and const data
.equ C_ROEND    1000000
.equ C_TINFO    990000       ; type_info name pointer table (1024 x 4 bytes)
.equ C_TINFO_MAX 1024
.equ C_GLOB     1000000      ; globals and static locals
.equ C_GLOBEND  1500000
.equ C_HEAP     8100000      ; growable malloc arena (base)
; The heap ceiling and the C call stack are runtime values: ncc_mem_setup
; asks the VM (CPUID leaf 0x4E4D00FF) for its word count, places an 8 MiB
; stack at the top of the guest C payload (1 MiB on a 16 MiB VM), and makes
; the heap fill everything between C_HEAP and the stack guard.

; ------------------------------------------------------------------ token kinds
.equ K_EOF      1
.equ K_INT      2
.equ K_IDENT    3
.equ K_STRING   4
.equ K_CHAR     5
.equ K_PUNCT    6
.equ K_ERR      7
.equ K_KEYWORD  8
.equ K_FLOAT    9
.equ K_WSTRING  10

; token structure: 8 fields + 64 words of packed text
.equ TK_KIND    0
.equ TK_VAL     1
.equ TK_HASH    2
.equ TK_LEN     3
.equ TK_LINE    4
.equ TK_AUX     5
.equ TK_AUXHI   6
.equ TK_TEXT    8
.equ TKSZ       72

; keyword ids (C89, same order as the M0 lexer table)
.equ KW_AUTO     1
.equ KW_BREAK    2
.equ KW_CASE     3
.equ KW_CHAR     4
.equ KW_CONST    5
.equ KW_CONTINUE 6
.equ KW_DEFAULT  7
.equ KW_DO       8
.equ KW_DOUBLE   9
.equ KW_ELSE     10
.equ KW_ENUM     11
.equ KW_EXTERN   12
.equ KW_FLOAT    13
.equ KW_FOR      14
.equ KW_GOTO     15
.equ KW_IF       16
.equ KW_INT      17
.equ KW_LONG     18
.equ KW_REGISTER 19
.equ KW_RETURN   20
.equ KW_SHORT    21
.equ KW_SIGNED   22
.equ KW_SIZEOF   23
.equ KW_STATIC   24
.equ KW_STRUCT   25
.equ KW_SWITCH   26
.equ KW_TYPEDEF  27
.equ KW_UNION    28
.equ KW_UNSIGNED 29
.equ KW_VOID     30
.equ KW_VOLATILE 31
.equ KW_WHILE    32
.equ KW_INLINE   33
.equ KW_RESTRICT 34
.equ KW_BOOL     35
; C11 keywords
.equ KW_STATIC_ASSERT 36
.equ KW_ALIGNOF  37
.equ KW_ALIGNAS  38
.equ KW_GENERIC  39
.equ KW_NORETURN 40
.equ KW_ATOMIC   41
.equ KW_THREAD_LOCAL 42
.equ KW_CONSTEXPR  43
; C++ cast spellings (P1 C++17 ladder) and alternative operator tokens.
; Operator aliases use ids 100+P_x and are rewritten to punctuators by
; the lexer, so every existing expression path handles them unchanged.
.equ KW_STATIC_CAST 44
.equ KW_REINTERPRET_CAST 45
.equ KW_CONST_CAST 46
.equ KW_DYNAMIC_CAST 47
.equ KW_ALIAS_BASE 100
.equ KW_NEW      48
.equ KW_DELETE   49
.equ KW_CLASS    50
.equ KW_PUBLIC   51
.equ KW_PRIVATE  52
.equ KW_PROTECTED 53
.equ KW_VIRTUAL  54

; punctuator ids
.equ P_PLUS     1
.equ P_MINUS    2
.equ P_STAR     3
.equ P_SLASH    4
.equ P_PCT      5
.equ P_ASSIGN   6
.equ P_EQ       7
.equ P_NE       8
.equ P_LT       9
.equ P_GT       10
.equ P_LE       11
.equ P_GE       12
.equ P_SHL      13
.equ P_SHR      14
.equ P_LAND     15
.equ P_LOR      16
.equ P_AMP      17
.equ P_BAR      18
.equ P_CARET    19
.equ P_TILDE    20
.equ P_BANG     21
.equ P_INC      22
.equ P_DEC      23
.equ P_PLUSEQ   24
.equ P_MINUSEQ  25
.equ P_STAREQ   26
.equ P_SLASHEQ  27
.equ P_PCTEQ    28
.equ P_SHLEQ    29
.equ P_SHREQ    30
.equ P_AMPEQ    31
.equ P_BAREQ    32
.equ P_CARETEQ  33
.equ P_ARROW    34
.equ P_QUESTION 35
.equ P_COLON    36
.equ P_COMMA    37
.equ P_SEMI     38
.equ P_LPAREN   39
.equ P_RPAREN   40
.equ P_LBRACK   41
.equ P_RBRACK   42
.equ P_LBRACE   43
.equ P_RBRACE   44
.equ P_COLONCOLON 45
.equ P_HASH     45
.equ P_DOT      46

; IR opcodes (2 words: opcode, operand)
.equ I_HALT     0
.equ I_PUSH     1
.equ I_POP      2
.equ I_DUP      3
.equ I_SWAP     4
.equ I_GADDR    5
.equ I_LADDR    7
.equ I_LOAD     8
.equ I_STORE    9
.equ I_STORE_K  6
.equ I_ADD      10
.equ I_SUB      11
.equ I_MUL      12
.equ I_DIV      13
.equ I_MOD      14
.equ I_NEG      15
.equ I_AND      16
.equ I_OR       17
.equ I_XOR      18
.equ I_NOT      19
.equ I_SHL      20
.equ I_SHR      21
.equ I_EQ       22
.equ I_NE       23
.equ I_LT       24
.equ I_GT       25
.equ I_LE       26
.equ I_GE       27
.equ I_LNOT     28
.equ I_JMP      30
.equ I_JZ       31
.equ I_JNZ      32
.equ I_CALL     33
.equ I_RET      34
.equ I_LZERO    41
.equ I_GZERO    42
.equ I_DIVU     44
.equ I_MODU     45
.equ I_SHRU     46
.equ I_LTU      47
.equ I_GTU      48
.equ I_LEU      49
.equ I_GEU      50
.equ I_CAST     51
.equ I_MEMCPY   52
.equ I_MEMSET   53
.equ I_EXIT     54
.equ I_FADD     55
.equ I_FSUB     56
.equ I_FMUL     57
.equ I_FDIV     58
.equ I_FNEG     59
.equ I_FLT      60
.equ I_FGT      61
.equ I_FLE      62
.equ I_FGE      63
.equ I_FEQ      64
.equ I_FNE      65
.equ I_CALLI    66
.equ I_CALLB    67
.equ I_RETSTRUCT 68
.equ I_VAARG    69
.equ I_LLEXT    70
.equ I_LLTRUNC  71
.equ I_LLOP     72
.equ I_LLOAD    73
.equ I_LLSTORE  74
.equ I_WORDS    75
.equ I_LLF2I   76
.equ I_LLI2F   77
.equ I_LLBOOL  78
.equ I_LLNEG   79
.equ I_BITSTORE 80
; ABI64 phase 6: two-word and low-first IEEE binary64 double
.equ I_DLOAD   81
.equ I_DSTORE  82
.equ I_DNEG    83
.equ I_DBOOL   84
.equ I_DADD    85
.equ I_DSUB    86
.equ I_DMUL    87
.equ I_DDIV    88
.equ I_DLT     89
.equ I_DGT     90
.equ I_DLE     91
.equ I_DGE     92
.equ I_DEQ     93
.equ I_DNE     94
.equ I_F2D     95
.equ I_I2D     96
.equ I_LL2D    97
.equ I_D2F     98
.equ I_D2I     99
.equ I_D2LL   100
.equ I_SWAP2  101
.equ I_FARLOAD 102
.equ I_FARSTORE 103
.equ I_DUP2   104
.equ I_VCALL  105
.equ I_MCALL  106
.equ I_DYNCAST 107
.equ I_TYPEID 108
.equ CALB_SCRATCH 2700000

; symbol entry: 16 words
.equ SY_HASH    0
.equ SY_KIND    1
.equ SY_AUX     2
.equ SY_NP      3
.equ SY_NL      4
.equ SY_ENTRY   5
.equ SY_NAME    6
.equ SY_LEN     7
.equ SY_TYPE    8
.equ SY_ARG     9
.equ SY_OFF     10
.equ SY_SIZE    11
.equ SY_CLS     12
.equ SY_USED    13
.equ SY_SCOPE   14
.equ SY_RQ      15
.equ SYSZ       16

.equ SK_GLOBAL  1
.equ SK_LOCAL   2
.equ SK_FUNC    3
.equ SK_BUILTIN 4
.equ SK_ENUM    5
.equ SK_LABEL   6
.equ SK_TYPE    7
.equ SK_MEMBER  8

; ------------------------------------------------------------------ type kinds
.equ TY_VOID    0
.equ TY_INT     1
.equ TY_FLOAT   2
.equ TY_PTR     3
.equ TY_ARRAY   4
.equ TY_STRUCT  5
.equ TY_UNION   6
.equ TY_FUNC    7
.equ TY_ENUM    8
.equ TY_BOOL    9
.equ TY_LL      10
.equ TY_DOUBLE  11
.equ TY_REF     12
.equ TY_MEMPTR  13
.equ TY_MFUNC   14

; type entry fields (8 words)
.equ TY_KIND    0
.equ TY_SIZE    1
.equ TY_ALIGN   2
.equ TY_BASE    3
.equ TY_COUNT   4
.equ TY_MEM     5
.equ TY_NMEM    6
.equ TY_SIGN    7
.equ TYSZ       8

; built-in type ids
.equ T_VOID     1
.equ T_CHAR     2
.equ T_UCHAR    3
.equ T_SHORT    4
.equ T_USHORT   5
.equ T_INT      6
.equ T_UINT     7
.equ T_LONG     8
.equ T_ULONG    9
.equ T_FLOAT    10
.equ T_DOUBLE   11
.equ T_BOOL     12
.equ T_LONGLONG 13
.equ T_ULONGLONG 14
.equ T_TYPEINFO 15

; load/store size codes
.equ SZ_8S      0
.equ SZ_8U      1
.equ SZ_16S     2
.equ SZ_16U     3
.equ SZ_32      4
.equ SZ_64      7         ; double pair; never passed to ni_loadv/ni_storev

; binary operator kinds
.equ BIN_ADD    1
.equ BIN_SUB    2
.equ BIN_MUL    3
.equ BIN_DIV    4
.equ BIN_MOD    5
.equ BIN_SHL    6
.equ BIN_SHR    7
.equ BIN_AND    8
.equ BIN_OR     9
.equ BIN_XOR    10
.equ BIN_LT     11
.equ BIN_GT     12
.equ BIN_LE     13
.equ BIN_GE     14
.equ BIN_EQ     15
.equ BIN_NE     16
; canonical operator-method ids for operators with no binary form
.equ OP_UNOT    17
.equ OP_UBITNOT 18
; compound-assignment member operator ids (18 + binary id)
.equ OP_ADDEQ   19
.equ OP_SUBEQ   20
.equ OP_MULEQ   21
.equ OP_DIVEQ   22
.equ OP_MODEQ   23
.equ OP_SHLEQ   24
.equ OP_SHREQ   25
.equ OP_ANDEQ   26
.equ OP_OREQ    27
.equ OP_XOREQ   28
; increment/decrement member operator ids (prefix 0-arg / postfix int-arg)
.equ OP_INC     29
.equ OP_DEC     30
.equ OP_ARROW   31
.equ OP_LAND    32
.equ OP_LOR     33
.equ OP_SUBSCR  34
.equ OP_CALL    35

; builtin ids
.equ B_PUTCHAR  1
.equ B_PRINTINT 2
.equ B_PUTS     3
.equ B_HEX      4
.equ B_PUTSTR   5
.equ B_PRINTF   6
.equ B_MALLOC   7
.equ B_FREE     8
.equ B_CALLOC   9
.equ B_REALLOC  10
.equ B_STRLEN   11
.equ B_STRCMP   12
.equ B_STRNCPY  13
.equ B_STRCPY   14
.equ B_STRCAT   15
.equ B_MEMCMP   16
.equ B_MEMCPY   17
.equ B_MEMSET   18
.equ B_ATOI     19
.equ B_ABS      20
.equ B_EXIT     21
.equ B_STRNCMP  22
.equ B_SIN     23
.equ B_COS     24
.equ B_SQRT 25
.equ B_FABS 26
.equ B_POW 27
.equ B_EXP 28
.equ B_LOG 29
.equ B_LOG10 30
.equ B_TANH 31
.equ B_FLOOR 32
.equ B_CEIL 33
.equ B_FMOD 34
.equ B_FMIN 35
.equ B_FMAX 36
.equ B_TAN 37
.equ B_STRCHR 38
.equ B_STRSTR 39
.equ B_STRDUP 40
.equ B_ISDIGIT 41
.equ B_ISALPHA 42
.equ B_ISSPACE 43
.equ B_ISUPPER 44
.equ B_ISLOWER 45
.equ B_TOUPPER 46
.equ B_TOLOWER 47
.equ B_RAND 48
.equ B_SRAND 49
.equ B_LABS 50
.equ B_MEMMOVE 51
.equ B_SPRINTF 52
.equ B_SNPRINTF 53
.equ B_TIME     54
.equ B_CLOCK    55
.equ B_DIFFTIME 56
.equ B_MKTIME   57
.equ B_LOCALTIME 58
.equ B_GMTIME   59
.equ B_ASCTIME  60
.equ B_CTIME    61
.equ B_SETLOCALE 62
.equ B_LOCALECONV 63
.equ B_SIGNAL   64
.equ B_RAISE    65
.equ B_ATOF     66
.equ B_STRTOD   67
.equ B_FOPEN    68
.equ B_FCLOSE   69
.equ B_FGETC    70
.equ B_FPUTC    71
.equ B_FGETS    72
.equ B_FPUTS    73
.equ B_FREAD    74
.equ B_FWRITE   75
.equ B_FPRINTF  76
.equ B_FSEEK    77
.equ B_FTELL    78
.equ B_REWIND   79
.equ B_FEOF     80
.equ B_FERROR   81
.equ B_FFLUSH   82
.equ B_REMOVE   83
.equ B_RENAME   84
.equ B_SCANF    85
.equ B_FSCANF   86
.equ B_SSCANF   87
.equ B_QSORT    88
.equ B_BSEARCH  89
.equ B_SETJMP   90
.equ B_LONGJMP  91
.equ B_STRFTIME 92
.equ B_TMPNAM   93
.equ B_TMPFILE  94
.equ B_WCSLEN   95
.equ B_WCSCMP   96
.equ B_WCSCPY   97
.equ B_WCSCAT   98
.equ B_ALARM    99
.equ B_STRSPN   100
.equ B_STRCSPN  101
.equ B_STRPBRK  102
.equ B_STRTOK   103
.equ B_GETENV   104
.equ B_SYSTEM   105
.equ B_MEMCHR   106
.equ B_STRCOLL  107
.equ B_STRXFRM  108
.equ B_STRERROR 109
.equ B_PERROR   110
.equ B_WPRINTF  111
.equ B_WSCANF   112
.equ B_STRTOL   113
.equ B_STRTOUL  114
.equ B_STRTOLL  115
.equ B_STRTOULL 116
.equ B_STRRCHR  118
.equ B_STRNDUP  119
.equ B_STPCPY   120
.equ B_MEMCCPY  121
.equ B_GETCHAR  122
.equ B_GETC     123
.equ B_UNGETC   124
.equ B_PUTC     125
.equ B_CLEARERR 126
.equ B_SETVBUF  127
.equ B_VPRINTF  128
.equ B_VFPRINTF 129
.equ B_VSPRINTF 130
.equ B_VSNPRINTF 131
.equ B_ISALNUM  132
.equ B_ISCNTRL  133
.equ B_ISGRAPH  134
.equ B_ISPRINT  135
.equ B_ISPUNCT  136
.equ B_ISXDIGIT 137
.equ B_ATOL     138
.equ B_ATOLL    139
.equ B_ABORT    140
.equ B_SETBUF   141
.equ B_WCSCHR   142
.equ B_WCSRCHR  143
.equ B_WCSNCMP  144
.equ B_WCSNCPY  145
.equ B_WCSNCAT  146
.equ B_WCSSPN   147
.equ B_WCSCSPN  148
.equ B_WCSPBRK  149
.equ B_WCSSTR   150
.equ B_WCSTOK   151
.equ B_WMEMCHR  152
.equ B_WMEMCMP  153
.equ B_WMEMCPY  154
.equ B_WMEMMOVE 155
.equ B_WMEMSET  156
.equ B_BTOWC    157
.equ B_WCTOB    158
.equ B_MBLEN    159
.equ B_MBTOWC   160
.equ B_WCTOMB   161
.equ B_MBSTOWCS 162
.equ B_WCSTOMBS 163
.equ B_EXP2 164
.equ B_LOG2 165
.equ B_LOG1P 166
.equ B_EXPM1 167
.equ B_HYPOT 168
.equ B_CBRT 169
.equ B_SINH 170
.equ B_COSH 171
.equ B_ASINH 172
.equ B_ACOSH 173
.equ B_ATANH 174
.equ B_TRUNC 175
.equ B_ROUND 176
.equ B_RINT 177
.equ B_NEARBYINT 178
.equ B_COPYSIGN 179
.equ B_NAN 180
.equ B_FDIM 181
.equ B_FMA 182
.equ B_DP4B 310
.equ B_ALIGNED_ALLOC 311
.equ B_MODF 183
.equ B_LDEXP 184
.equ B_SCALBN 185
.equ B_REMAINDER 186
.equ B_ATAN     187
.equ B_ATAN2    188
.equ B_ASIN     189
.equ B_ACOS     190
.equ B_ATEXIT   191
.equ B__EXIT    192
.equ B_VSCANF   193
.equ B_VFSCANF  194
.equ B_VSSCANF  195
.equ B_FGETPOS  196
.equ B_FSETPOS  197
.equ B_FREOPEN  198
.equ B_FREXP    199
.equ B_NEXTAFTER 200
.equ B_WCSTOL   201
.equ B_WCSTOUL  202
.equ B_WCSTOLL  203
.equ B_WCSTOULL 204
.equ B_WCSTOD   205
.equ B_WCSTOF   206
.equ B_WCSTOLD  207
.equ B_WCSCOLL  208
.equ B_WCSXFRM  209
.equ B_ERF      210
.equ B_ERFC     211
.equ B_TGAMMA   212
.equ B_LGAMMA   213
.equ B_IFVER    214
.equ B_DIV      215
.equ B_LDIV     216
.equ B_LLDIV    217
.equ B_SETITIMER 218
.equ B_GETITIMER 219
.equ B_STRTOF   220
.equ B_STRTOLD  221
.equ B_LLABS    222
.equ B_STRNCAT  223
.equ B_REMQUO   224
.equ B_MBSINIT  225
.equ B_MBRLEN   226
.equ B_MBRTOWC  227
.equ B_WCRTOMB  228
.equ B_MBSRTOWCS 229
.equ B_WCSRTOMBS 230
.equ B_WCTYPE   231
.equ B_ISWCTYPE 232
.equ B_WCTRANS  233
.equ B_TOWCTRANS 234
.equ B_ASSERT   235
.equ B_FWIDE    236
.equ B_MBRTOC16 237
.equ B_C16RTOMB 238
.equ B_MBRTOC32 239
.equ B_C32RTOMB 240
.equ B_FWPRINTF 241
.equ B_FWSCANF  242
.equ B_SWPRINTF 243
.equ B_VSWPRINTF 244
.equ B_VFWPRINTF 245
.equ B_VFWSCANF 246
.equ B_VSWSCANF 247
.equ B_SWSCANF  248
.equ B_ATOMIC_INIT 249
.equ B_ATOMIC_LOAD 250
.equ B_ATOMIC_STORE 251
.equ B_ATOMIC_EXCH 252
.equ B_ATOMIC_CAS  253
.equ B_ATOMIC_FADD 254
.equ B_ATOMIC_FSUB 255
.equ B_ATOMIC_FOR  256
.equ B_ATOMIC_FXOR 257
.equ B_ATOMIC_FAND 258
.equ B_ATOMIC_FLAG_TAS 259
.equ B_ATOMIC_FLAG_CLR 260
.equ B_ATOMIC_FENCE 261
.equ B_ATOMIC_ISLF 262
.equ B_ATOMIC_LOAD_EX 263
.equ B_ATOMIC_STORE_EX 264
.equ B_ATOMIC_EXCH_EX 265
.equ B_ATOMIC_CAS_EX 266
.equ B_ATOMIC_FADD_EX 267
.equ B_ATOMIC_FSUB_EX 268
.equ B_ATOMIC_FOR_EX 269
.equ B_ATOMIC_FXOR_EX 270
.equ B_ATOMIC_FAND_EX 271
.equ B_ATOMIC_FLAG_TAS_EX 272
.equ B_ATOMIC_FLAG_CLR_EX 273
.equ B_FEGETROUND 274
.equ B_FESETROUND 275
.equ B_FECLEAREXCEPT 276
.equ B_FERAISEEXCEPT 277
.equ B_FETESTEXCEPT 278
.equ B_FEGETENV 279
.equ B_FESETENV 280
.equ B_FEHOLDEXCEPT 281
.equ B_FEUPDATEENV 282
.equ B_FEGETEXCEPTFLAG 283
.equ B_FESETEXCEPTFLAG 284
.equ B_THRD_CREATE 285
.equ B_THRD_JOIN 286
.equ B_THRD_CURRENT 287
.equ B_THRD_EQUAL 288
.equ B_THRD_SLEEP 289
.equ B_THRD_YIELD 290
.equ B_THRD_EXIT 291
.equ B_THRD_DETACH 292
.equ B_MTX_INIT 293
.equ B_MTX_LOCK 294
.equ B_MTX_TRYLOCK 295
.equ B_MTX_TIMEDLOCK 296
.equ B_MTX_UNLOCK 297
.equ B_MTX_DESTROY 298
.equ B_CND_INIT 299
.equ B_CND_SIGNAL 300
.equ B_CND_BROADCAST 301
.equ B_CND_WAIT 302
.equ B_CND_TIMEDWAIT 303
.equ B_CND_DESTROY 304
.equ B_TSS_CREATE 305
.equ B_TSS_GET 306
.equ B_TSS_SET 307
.equ B_TSS_DELETE 308
.equ B_CALL_ONCE 309
.equ B_ISNAN    310

; ------------------------------------------------------------------ compiler state
; Kept below word 65536 so ST/LD can use the 16-bit immediate form directly.
; Low scratch ABI: words 0xF0000.., above the 64K GUI cartridge.
.equ W_IRPC     0xF0000
.equ W_SYMUSED  0xF0001
.equ W_GLOBUSED 0xF0002
.equ W_NAMEP    0xF0003
.equ W_STRP     0xF0004
.equ W_FUNCSYM  0xF0005
.equ W_NLOC     0xF0006
.equ W_NPAR     0xF0007
.equ W_LVAL     0xF0008
.equ W_LKIND    0xF0009
.equ W_LADDR    0xF000A
.equ W_HAVE     0xF000B
.equ W_ERRCODE  0xF000C
.equ W_BRK_N    0xF000D
.equ W_CNT_N    0xF000E
.equ W_ETYPE    0xF000F
.equ W_LTYPE    0xF0010
.equ W_SCLASS   0xF0011
.equ W_TYPEN    0xF0012
.equ W_GLOBP    0xF0013
.equ W_LOCALB   0xF0014
.equ W_FRAMEB   0xF0015
.equ W_FUNCRET  0xF0016
.equ W_PARAMP   0xF0017
.equ W_MEMBP    0xF0018
.equ W_STRUCTID 0xF0019
.equ W_FUNCNP   0xF001A
.equ W_FUNCARG  0xF001B
.equ W_SW_N     0xF001C
.equ W_SW_TAB   0xF0020      ; 16 entries x 2 words (value, jmp-index)
.equ W_CASE_N   0xF001D
.equ W_GOTO_N   0xF001E
.equ W_DECLNAME 0xF0028      ; saved declarator token: hash, len, text[8]
.equ W_TY_TMP   0xF0034
.equ W_PP_N     0xF0035
.equ W_BRK_TAB  0xF0040      ; 64 entries
.equ W_CNT_TAB  0xF0080      ; 64 entries
.equ W_LOOPN    0xF0258
.equ W_LOOPS    0xF0260      ; 32 contexts x 8 words
.equ W_SIDX     0xF0384
.equ W_SKIND    0xF0385
.equ W_MIDX     0xF0386
.equ W_BID      0xF0387
.equ W_BNP      0xF0388
.equ W_TMP2     0xF0389
.equ W_PSAVE    0xF038A
.equ W_PSAVE2   0xF038B
.equ W_FSKIP    0xF038C
.equ W_FENTRY   0xF038D
.equ W_TY_KIND  0xF0398
.equ W_TY_SIZE  0xF0399
.equ W_TY_ALIGN 0xF039A
.equ W_TY_BASE  0xF039B
.equ W_TY_COUNT 0xF039C
.equ W_TY_MEM   0xF039D
.equ W_TY_NMEM  0xF039E
.equ W_TY_SIGN  0xF039F
.equ W_TY_RET   0xF03A0
.equ W_TY_ID    0xF03A1
.equ W_TSIGN    0xF03A2
.equ W_TSHORT   0xF03A3
.equ W_TLONG    0xF03A4
.equ W_TLL      0xF0628
.equ W_CALLWORDS 0xF0635
.equ W_SRCOFF  0xF0638
.equ W_CALLSYM 0xF0639
.equ W_ARGIDX  0xF063A
.equ W_CASTTYPE 0xF063B
.equ W_FPSTART  0xF063C
.equ W_CALLFTYPE 0xF063D
.equ W_FPTMP   0xF063E
.equ W_DECL_CONST 0xF0664
.equ W_DECL_HASH  0xF0665
.equ W_LCONST     0xF0666
.equ W_TCONST     0xF0668
.equ W_MARK_CONST 0xF0669
.equ W_CONSTSYM 0xF066A
.equ W_MEMIDX  0xF0672
.equ W_DESIDX  0xF0673
.equ W_DESOFF  0xF0674
.equ W_DESTYPE 0xF0675
.equ W_ELEMSZ  0xF0676
.equ W_EL_ELEM 0xF0677
.equ W_EL_COUNT 0xF0678
.equ W_EL_BASE 0xF0679
.equ W_EL_GLB 0xF067A
.equ W_EL_FIRST 0xF067B
.equ W_EL_I 0xF067C
.equ W_EL_M 0xF067D
.equ W_EL_ESIZE 0xF067E
.equ W_EL_MEM 0xF067F
.equ W_EL_NMEM 0xF0680
.equ W_EL_OFF 0xF0681
.equ W_EL_MTYPE 0xF0682
.equ W_ARRMAX 0xF0698
.equ W_ELT_TYPE 0xF06AE
.equ W_ELT_ELEM 0xF06AF
.equ W_ELT_ESZ  0xF06B0
.equ W_ELT_N    0xF06B1
.equ W_ELT_I    0xF06B2
.equ W_ELT_MEM  0xF06B3
.equ W_ELT_NMEM 0xF06B4
.equ W_ELT_KIND 0xF06B5
.equ W_ELT_OFF  0xF06B6
.equ W_ELT_MT   0xF06B7
.equ W_ELT_TMP  0xF06B8
.equ W_SIGLB    0xF06B9
.equ W_FPOFF   0xF066B
.equ W_FPNP1   0xF066C
.equ W_FPDEF   0xF066E
.equ W_OUTER   0xF066D
.equ W_CN_N       0xF0667
.equ NCTAB        2300000
.equ W_IRYSTOP 0xF0641
.equ W_ALARM   0xF0671
.equ W_CMPFP   0xF0642
.equ W_CMPA    0xF0643
.equ W_CMPB    0xF0644
.equ W_CMPOLD  0xF0645
.equ QS_BASE   0xF0646
.equ QS_N      0xF0647
.equ QS_SIZE   0xF0648
.equ QS_CMP    0xF0649
.equ QS_I      0xF064A
.equ QS_J      0xF064B
.equ QS_P1     0xF064C
.equ QS_P2     0xF064D
.equ QS_KEY    0xF064E
.equ W_CALLENTRY 0xF064F
.equ W_DECLTYPE 0xF0650
.equ W_TCHAR    0xF03A5
.equ W_TVOID    0xF03A6
.equ W_TFLOAT   0xF03A7
.equ W_TAGSYM   0xF03A8
.equ W_ARRDIM   0xF03A9      ; 8 dimensions
.equ W_ARRND    0xF03B1
.equ W_SW_PATCH  0xF03B2
.equ W_GOTO_PATCH 0xF03B3
.equ W_GOTO_NAME 0xF03B4
.equ W_PP_ACTIVE 0xF03B5
.equ W_ENUMVAL  0xF03B6
.equ W_SSIZE    0xF03C0
.equ W_SALIGN   0xF03C1
.equ W_SMEM     0xF03C2
.equ W_SNMEM    0xF03C3
.equ W_MEMTOP   0xF03F1
.equ W_SSDEPTH  0xF03F2
.equ W_SDOWN    0xF03F3
.equ W_SANON    0xF03F4
.equ W_ML_SOFT  0xF03F5
.equ W_ANON_TY  0xF03F6
.equ W_ANON_OFF 0xF03F7
.equ W_SSPKIND  0xF0401
.equ W_STAG     0xF03C4
.equ W_SOFF     0xF03C5
.equ W_STYPE    0xF03C6
.equ W_STMP     0xF03C7
.equ W_STRUCTKIND    0xF03C8
.equ W_MSIZE    0xF03C9
.equ W_TSEEN    0xF03CA
.equ W_BRET     0xF03D5
.equ W_HEAP     0xF03D6
.equ W_TAILHALT 0xF03D7
.equ W_PTRV     0xF03D8
.equ W_PTRC     0xF03D9
.equ W_PF_FMT   0xF03DA
.equ W_PF_IDX   0xF03DB
.equ W_PF_ARGC  0xF03DC
.equ W_PF_OFF   0xF03DD
.equ W_PF_LL    0xF03DE
.equ W_PF_CASE  0xF03DF
.equ W_PF_W     0xF03E0
.equ W_PF_FLAGS 0xF03E1
.equ W_PF_VAL   0xF03E2
.equ W_PF_LEN   0xF03E3
.equ W_PF_PAD   0xF03E4
.equ W_PF_NEG   0xF03E5
.equ W_PF_TMP   0xF03E6
.equ W_PF_PREC  0xF03E7
.equ W_F2V      0xF03E8
.equ W_F2P      0xF03E9
.equ W_F2NEG    0xF03EA
.equ W_F2S      0xF03EB
.equ W_F2I      0xF03EC
.equ W_F2F      0xF03ED
.equ W_F2L      0xF03EE
.equ W_F2BIG    0xF03EF
.equ W_PF_LSTR   0xF03F0
; libm soft-double scratch (ni_sin/ni_cos range reduction and kernels)
.equ W_LM_X     0xF076C
.equ W_LM_AX    0xF076D
.equ W_LM_N     0xF076E
.equ W_LM_ND    0xF076F
.equ W_LM_Q     0xF0770
.equ W_LM_RH    0xF0771
.equ W_LM_RL    0xF0772
.equ W_LM_ZH    0xF0773
.equ W_LM_ZL    0xF0774
.equ W_LM_AH    0xF0775
.equ W_LM_AL    0xF0776
.equ W_LM_PH    0xF0777
.equ W_LM_PL    0xF0778
.equ W_LM_TH    0xF0779
.equ W_LM_TL    0xF077A
.equ W_LM_C     0xF077B
.equ W_LM_SG    0xF077C
; ABI64 double-pair scratch (unused range F0500..F0507)
.equ W_DB0       0xF0500
.equ W_DB1       0xF0501
.equ W_DB2       0xF0502
.equ W_DB3       0xF0503
.equ W_BUILTIN_RETTYPE 0xF0504
.equ W_BUILTIN_RETKIND 0xF0505
.equ W_DB4       0xF0506
.equ W_DB5       0xF0507
.equ W_DB6       0xF0508
.equ W_DB7       0xF0509
.equ W_DB8       0xF050A
.equ W_DB9       0xF050B
.equ W_DB10      0xF050C
.equ W_DB11      0xF050D
; binary64 representation wrappers (ncc pair order is hi,lo)
.equ W_B64_RET 0xF0B00
.equ W_B64_AHI 0xF0B01
.equ W_B64_ALO 0xF0B02
.equ W_B64_BHI 0xF0B03
.equ W_B64_BLO 0xF0B04
.equ W_B64_HI  0xF0B05
.equ W_B64_LO  0xF0B06
.equ W_BID_SAVE 0xF0B07      ; builtin id during ni_builtin
.equ W_IDXPTR   0xF0B08      ; pointer type across a subscript index
.equ W_FAR_OLD  0xF0B09      ; ADDRH saved across a far access
.equ W_AW       0xF0B0A      ; lvalue address words at px_emit_store
.equ W_AWSAVE   0xF0B0B      ; lvalue width across assignment RHS
.equ W_CALLSP    0xF07AB
.equ W_STRLIT   0xF0B0C      ; last primary was a string literal (for sizeof)
.equ W_MALLOCSYM 0xF0B0D     ; symbol index of malloc (builtin), 0 = unbound
.equ W_FREESYM   0xF0B0E     ; symbol index of free (builtin)
.equ W_NEWTY     0xF0B0F     ; new-expression element type (survives calls)
.equ W_METHODTYPE 0xF0B10    ; nonzero: p_func adds a hidden "this" parameter
.equ W_CURTHIS   0xF0B1B    ; class id while compiling a method body (bare members)
.equ W_THIS_SYM  0xF0B1C    ; symbol index of the hidden "this" parameter
.equ W_MT_ACC    0xF0B1D    ; method-call word accumulator / member offset
.equ W_ACCESS    0xF0B1E    ; current member access (0 public, 1 private, 2 protected)
.equ W_TMPCLASS  0xF0B1F    ; 1 when the type specifier was KW_CLASS
.equ W_ML_TY     0xF0B20    ; owner type id during p_member_lookup (access checks)
.equ W_MT_DEFSYM 0xF0B21    ; method symbol captured by p_method_define
.equ W_CTORARG   0xF0B22    ; declarator name( was taken as constructor args
.equ W_CTOR_TY   0xF0B23    ; constructor/destructor class type
.equ W_CTOR_OFF  0xF0B24    ; local object frame offset
.equ W_CTOR_SYM  0xF0B25    ; constructor/destructor symbol
.equ W_CTOR_KIND 0xF0B26    ; 0 constructor, 1 destructor
.equ W_LASTFUNC  0xF0B27    ; symbol of the function just parsed by p_func
.equ W_CTORDEF   0xF0B28    ; 1 while defining a constructor (force new symbol)
.equ W_CTOR_N    0xF0B29    ; explicit argument count of a constructor call
.equ W_CTOR_ARITY 0xF0B2A   ; requested constructor arity (-1 = any)
.equ W_CTOR_IDX  0xF0B2B    ; symbol scan index for constructors
.equ W_CLEAN_N   0xF0B2C    ; number of active local destructor entries
.equ W_CLEAN_BASE 0xF0B2D   ; first entry owned by the current function
.equ W_CLEAN_I   0xF0B2E    ; cleanup emission index
.equ W_DELARR    0xF0B2F    ; delete[] form (skip destructor)
.equ W_CLEAN_STOP 0xF0B30   ; emit_cleanups lower bound (block or function base)
.equ W_CLEAN_OFF 0xF0B31    ; cleanup entry base offset
.equ W_CLEAN_CNT 0xF0B32    ; cleanup element count (arrays)
.equ W_CLEAN_J   0xF0B33    ; cleanup element index
.equ W_CLEAN_ESZ 0xF0B34    ; cleanup element size
.equ W_ARR_ON   0xF0B35     ; array new/delete temp frame offset: count
.equ W_ARR_OP   0xF0B36     ; array new/delete temp frame offset: base pointer
.equ W_ARR_OI   0xF0B37     ; array new/delete temp frame offset: loop index
.equ W_ARR_TY   0xF0B38     ; array new/delete element type
.equ W_ARR_SYM  0xF0B39     ; array new/delete ctor/dtor symbol
.equ W_ARR_HDR  0xF0B3A     ; array cookie header bytes
.equ W_ARR_ESZ  0xF0B3B     ; array element size
.equ W_ARR_TOP  0xF0B3C     ; emitted loop top address
.equ W_ARR_JCC  0xF0B3D     ; emitted conditional-jump instruction address
.equ W_ARR_TMP  0xF0B3E     ; IR helper scratch
.equ W_ARR_TMP2 0xF0B3F     ; IR helper scratch 2
; global/static object construction and destruction
.equ W_GDST_N      0xF0B60  ; number of global dtor entries
.equ W_GDST_I      0xF0B61  ; teardown loop index
.equ W_GDST_ADDR   0xF0B62  ; current dtor object base address
.equ W_GDST_SYM    0xF0B63  ; current dtor symbol
.equ W_GDST_GUARD  0xF0B64  ; current dtor guard address (0 none)
.equ W_GDST_L1     0xF0B65  ; guard jump instruction address
.equ W_GDST_L2     0xF0B66  ; guard skip target
.equ W_GDST_COUNT  0xF0B67  ; current dtor element count
.equ W_GDST_ESZ    0xF0B68  ; current dtor element size
.equ W_GDST_J      0xF0B69  ; teardown element index
.equ W_GDST_A      0xF0B6A  ; dtor call address scratch
.equ W_GDST_S      0xF0B6B  ; dtor call symbol scratch
.equ W_GUARD_N     0xF0B6C  ; number of local-static guard addresses
.equ W_GCTOR_TY    0xF0B6D  ; object construction type
.equ W_GCTOR_BASE  0xF0B6E  ; object construction global base address
.equ W_GCTOR_SYM   0xF0B6F  ; object construction ctor symbol
.equ W_GCTOR_GUARD 0xF0B70  ; local-static guard address (0 global)
.equ W_TAILDTOR    0xF0B71  ; IR address of global destructor teardown
.equ W_GARR_J      0xF0B72  ; element unroll index
.equ W_GARR_N      0xF0B73  ; element count
.equ W_GARR_ESZ    0xF0B74  ; element size
.equ W_GARR_SYM    0xF0B75  ; ctor symbol
.equ W_GARR_TY     0xF0B76  ; element type
.equ W_GARR_L1     0xF0B77  ; guard JNZ instruction address
.equ W_GARR_L2     0xF0B78  ; guard skip target
.equ W_GARR_DTOR   0xF0B79  ; dtor symbol
.equ W_GARR_Z      0xF0B7A  ; zero-fill size scratch
.equ W_GCTOR_J     0xF0B7B  ; ctor unroll index
.equ W_GARR_A      0xF0B7C  ; element address scratch
.equ W_GUARD_TMP   0xF0B7D  ; guard allocator scratch
.equ W_GDST_R1     0xF0B7E  ; gdst_register argument 1
.equ W_GDST_R2     0xF0B7F  ; gdst_register argument 2
.equ W_GDST_R3     0xF0B80  ; gdst_register argument 3
.equ W_GDST_R4     0xF0B81  ; gdst_register argument 4
.equ W_GDST_R5     0xF0B82  ; gdst_register argument 5
.equ W_GDST_T1     0xF0B83  ; emit call scratch 1
.equ W_GDST_T2     0xF0B84  ; emit call scratch 2
.equ W_INIT_OFF    0xF0B85  ; member init offset
.equ W_INIT_TY     0xF0B86  ; member init type
.equ W_INIT_VAL    0xF0B87  ; member default constant value
.equ W_INIT_MEM    0xF0B88  ; class member table base
.equ W_INIT_N      0xF0B89  ; class member count
.equ W_INIT_I      0xF0B8A  ; class member loop index
.equ W_INIT_SYM    0xF0B8B  ; member symbol
.equ W_INIT_KIND   0xF0B8C  ; direct default emitter mode (0 local, 1 global)
.equ W_INIT_BASE   0xF0B8D  ; direct default emitter base
.equ W_INIT_TOTAL  0xF0B8E  ; direct default emitter extra offset
.equ W_DEFKIND     0xF0B8F  ; current function definition: 0 normal,1 ctor,2 dtor
.equ W_DEFVAL      0xF0B90  ; parsed member default value
.equ W_INIT_MEMB   0xF0B91  ; current member table entry address
.equ W_INIT_TMP    0xF0B92  ; member default temp type
.equ W_INIT_TMP2   0xF0B93  ; member default temp addr
.equ W_INIT_TY2    0xF0B94  ; type for default emitter
.equ W_GARR_DEF    0xF0B95  ; element type has default member initializers
.equ W_OPA_TY      0xF0B98  ; operator= lookup class type scratch
.equ W_OPA_FOUND   0xF0B99  ; operator= lookup result
.equ W_CTL_TY       0xF0B9A  ; typed constructor lookup type
.equ W_CTL_KIND     0xF0B9B  ; typed constructor lookup kind
.equ W_CTL_ARGC     0xF0B9C  ; typed constructor lookup arg count
.equ W_CTL_ARGS     0xF0B9D  ; typed constructor lookup arg-type array pointer
.equ W_CTL_IDX      0xF0B9E  ; typed constructor scan index
.equ W_CTL_BEST     0xF0B9F  ; best overload score
.equ W_CTL_SYM      0xF0BA0  ; best overload symbol index
.equ W_CTL_SCORE    0xF0BA1  ; candidate score
.equ W_CTL_I        0xF0BA2  ; candidate arg index
.equ W_CTL_ARG      0xF0BA3  ; match arg type
.equ W_CTL_PAR      0xF0BA4  ; match param type
.equ W_CTOR_DEPTH   0xF0BA5  ; nested constructor-args depth
.equ W_CTL_ENT      0xF0BA6  ; candidate symbol entry address
.equ W_CTL_PARS     0xF0BA7  ; candidate parameter table address
.equ W_CTL_TMP      0xF0BA8  ; match temp type
.equ W_CTL_AK       0xF0BA9  ; match arg kind
.equ W_CTL_PK       0xF0BAA  ; match param kind
.equ W_SI_AUX      0xF0BAB  ; scalar/class initializer symbol base
.equ W_SI_SYM      0xF0BAC  ; copy-ctor symbol during initializer
.equ W_SI_MODE     0xF0BAD  ; initializer base mode (0 local,1 global)
.equ W_SI_TRIAL    0xF0BAE  ; trial initializer expression type
.equ W_CTOR_BRACE  0xF0BB0  ; constructor args delimited by { } (list-init)
.equ W_BR_TY       0xF0BB1  ; brace-init class type
.equ W_BR_AUX      0xF0BB2  ; brace-init symbol aux/base
.equ W_BR_STATIC   0xF0BB3  ; brace-init symbol is static/global
.equ W_BR_VAL      0xF0BB4  ; brace-init scalar value temp
.equ W_SNAP_BASE    0xF0BB5  ; snapshot save/restore base pointer
.equ W_DEFER_N      0xF0BB6  ; deferred inline methods count
.equ W_DEFER_DEPTH  0xF0BB7  ; brace scan depth for deferral
.equ W_DEFER_SIG    0xF0BB8  ; signature-only function parse mode
.equ W_DEFER_KINDS  0xF0BB9  ; defer argument: defkind
.equ W_DEFER_CLS    0xF0BBA  ; defer argument: class type id
.equ W_DEFER_RET    0xF0BBB  ; defer argument: return type
.equ W_DEFER_ACC    0xF0BBC  ; defer argument: access level
.equ W_DEFER_KIND   0xF0BBD  ; defer argument: 0 method/1 ctor/2 dtor
.equ W_DEFER_ENT    0xF0BBE  ; current defer entry address
.equ W_DEFER_TOTAL  0xF0BBF  ; replay total count
.equ W_DEFER_I      0xF0BC0  ; replay index
.equ W_DEFER_MTY    0xF0BC1  ; replay entry class type
.equ W_DEFER_MRET   0xF0BC2  ; replay entry return type
.equ W_DEFER_MACC   0xF0BC3  ; replay entry access
.equ W_DEFER_MKIND  0xF0BC4  ; replay entry kind
.equ NCC_DEFER      2040000  ; 32 deferred inline method snapshots x 160 words
.equ NCC_DEFERMAX   32
.equ NCC_DSNAPOUT   2050000  ; outer parser snapshot across replay
.equ NCC_DSAVE      2051000  ; saved parser globals across replay
.equ W_MLT_TOK      0xF0BC5  ; method typed resolver token address
.equ W_MLT_ARGC     0xF0BC6  ; method typed resolver arg count
.equ W_MLT_ARGS     0xF0BC7  ; method typed resolver arg-type pointer
.equ W_MLT_IDX      0xF0BC8  ; method typed resolver scan index
.equ W_MLT_BEST     0xF0BC9  ; method typed resolver best score
.equ W_MLT_SYM      0xF0BCA  ; method typed resolver best symbol
.equ W_MLT_SCORE    0xF0BCB  ; method typed resolver candidate score
.equ W_MLT_I        0xF0BCC  ; method typed resolver arg index
.equ W_MLT_ENT      0xF0BCD  ; method typed resolver candidate entry
.equ W_MT_DEPTH     0xF0BCE  ; nested method call arg-type depth
.equ W_MLT_PARS     0xF0BCF  ; method resolver param table
.equ W_ACC_TMP      0xF0BD0  ; access-level copy temp across sym_entry
.equ W_CALL_DEPTH   0xF0BD1  ; nested free-function call arg-type depth
.equ W_FNC_TOK      0xF0BD2  ; free resolver token address
.equ W_FNC_ARGC     0xF0BD3  ; free resolver arg count
.equ W_FNC_ARGS     0xF0BD4  ; free resolver arg-type pointer
.equ W_FNC_IDX      0xF0BD5  ; free resolver scan index
.equ W_FNC_BEST     0xF0BD6  ; free resolver best score
.equ W_FNC_SYM      0xF0BD7  ; free resolver best symbol
.equ W_FNC_SCORE    0xF0BD8  ; free resolver candidate score
.equ W_FNC_I        0xF0BD9  ; free resolver arg index
.equ W_FNC_ENT      0xF0BDA  ; free resolver candidate entry
.equ W_FNC_PARS     0xF0BDB  ; free resolver param table
.equ W_FNC_TIE      0xF0BAF  ; free resolver pending ambiguity flag
.equ W_CTL_TIE      0xF0BDC  ; constructor resolver pending ambiguity flag
.equ W_MLT_TIE      0xF0BDD  ; method resolver pending ambiguity flag
.equ W_CALL_SNAPBASE 0xF0BDE ; current free-call snapshot base
.equ W_PRESET_SYM   0xF0BDF  ; preset function symbol for deferred body replay
.equ W_STAT_CLS     0xF0C70  ; static member class type during lookup
.equ W_STAT_OLDTHIS 0xF0C71  ; saved W_CURTHIS during definition access bypass
.equ W_STAT_ADDR    0xF0C72  ; static member global storage address
.equ W_STAT_TYPE    0xF0C73  ; static member type
.equ W_STAT_ALIGN   0xF0C74  ; static member alignment
.equ W_STAT_SIZE    0xF0C75  ; static member size
.equ W_STAT_BASE    0xF0C76  ; static member allocated base
.equ W_NO_THIS      0xF0C77  ; function has no hidden this parameter
.equ W_MT_STATIC    0xF0C78  ; resolved method is static
.equ W_MLT_CSTAT    0xF0C79  ; candidate method staticness
.equ W_ID_MODE      0xF0E00  ; implicit member construct mode
.equ W_ID_BASE      0xF0E01  ; implicit member construct base
.equ W_ID_TY        0xF0E02  ; implicit member construct class type
.equ W_ID_EXTRA     0xF0E03  ; implicit member construct extra byte offset
.equ W_ID_MEM       0xF0E04  ; implicit member member-table base
.equ W_ID_N         0xF0E05  ; implicit member count
.equ W_ID_I         0xF0E06  ; implicit member index
.equ W_ID_OFF       0xF0E07  ; member offset
.equ W_ID_CTY       0xF0E08  ; member type
.equ W_ID_ADDR      0xF0E09  ; member address
.equ W_ID_ELEM      0xF0E0A  ; member array element type
.equ W_ID_CNT       0xF0E0B  ; member array count
.equ W_ID_ELEMESZ   0xF0E0C  ; member array element size
.equ W_ID_J         0xF0E0D  ; member array element index
.equ W_CD_MODE      0xF0E0E  ; direct ctor emit mode
.equ W_CD_ADDR      0xF0E0F  ; direct ctor emit address
.equ W_CD_TYPE      0xF0E10  ; direct ctor emit type
.equ W_CD_SYM       0xF0E11  ; direct ctor emit symbol
.equ W_II_TYPE      0xF0E12  ; implicit-init predicate type
.equ W_II_MEM       0xF0E13  ; predicate member table
.equ W_II_N         0xF0E14  ; predicate member count
.equ W_II_I         0xF0E15  ; predicate member index
.equ W_II_CTY       0xF0E16  ; predicate member type
.equ W_II_TMP2      0xF0E17  ; predicate temp
.equ W_LD_BASE      0xF0E18  ; local implicit dtor base offset
.equ W_LD_TY        0xF0E19  ; local implicit dtor type
.equ W_LD_MEM       0xF0E1A  ; local dtor member table
.equ W_LD_N         0xF0E1B  ; local dtor member count
.equ W_LD_I         0xF0E1C  ; local dtor member index
.equ W_LD_OFF       0xF0E1D  ; local dtor member offset
.equ W_LD_CTY       0xF0E1E  ; local dtor member type
.equ W_LD_ELEM      0xF0E1F  ; local dtor array element type
.equ W_LD_CNT       0xF0E20  ; local dtor array count
.equ W_LD_ESZ       0xF0E21  ; local dtor array element size
.equ W_LD_ENT       0xF0E22  ; local dtor member entry pointer
.equ W_LD_J         0xF0E23  ; local dtor array index
.equ W_RD_BASE      0xF0E24  ; reg_local_dtor element base
.equ W_RD_TY        0xF0E25  ; reg_local_dtor element type
.equ W_RD_CNT       0xF0E26  ; reg_local_dtor element count
.equ W_RD_SZ        0xF0E27  ; reg_local_dtor element size
.equ W_RD_I         0xF0E28  ; reg_local_dtor element index
.equ W_GD_BASE      0xF0E29  ; global implicit dtor base
.equ W_GD_TY        0xF0E2A  ; global implicit dtor type
.equ W_GD_GUARD     0xF0E2B  ; global implicit dtor guard
.equ W_GD_MEM       0xF0E2C  ; global dtor member table
.equ W_GD_N         0xF0E2D  ; global dtor member count
.equ W_GD_I         0xF0E2E  ; global dtor member index
.equ W_GD_OFF       0xF0E2F  ; global dtor member offset
.equ W_GD_CTY       0xF0E30  ; global dtor member type
.equ W_GD_ELEM      0xF0E31  ; global dtor array element type
.equ W_GD_CNT       0xF0E32  ; global dtor array count
.equ W_GD_ESZ       0xF0E33  ; global dtor array element size
.equ W_GD_J         0xF0E34  ; global dtor array index
.equ W_GD_ENT       0xF0E35  ; global dtor member entry pointer
.equ W_GRF_BASE     0xF0E36  ; gobj_reg implicit loop base
.equ W_GRF_TY       0xF0E37  ; gobj_reg implicit loop type
.equ W_GRF_GUARD    0xF0E38  ; gobj_reg implicit loop guard
.equ W_GRF_CNT      0xF0E39  ; gobj_reg implicit loop count
.equ W_GRF_ESZ      0xF0E3A  ; gobj_reg implicit loop element size
.equ W_GRF_I        0xF0E3B  ; gobj_reg implicit loop index
.equ W_CA_OFF       0xF0E3C  ; clean_append offset
.equ W_CA_TY        0xF0E3D  ; clean_append type
.equ W_CA_CNT       0xF0E3E  ; clean_append count
.equ W_ID_ENT       0xF0E3F  ; member table entry pointer
.equ W_GD_SYM       0xF0E40  ; global implicit dtor symbol
.equ W_GD_SZ        0xF0E41  ; global implicit dtor member size
.equ W_IMP_TY       0xF0E42  ; saved root class type for implicit init
.equ W_IMP_OFF      0xF0E43  ; saved root frame offset for implicit init
.equ W_II_ELEM      0xF0E44  ; predicate member array element type
.equ W_ED_BASE      0xF0E50  ; this-relative dtor base offset
.equ W_ED_TY        0xF0E51  ; this-relative dtor class type
.equ W_ED_MEM       0xF0E52  ; dtor member table
.equ W_ED_N         0xF0E53  ; dtor member count
.equ W_ED_I         0xF0E54  ; dtor member index
.equ W_ED_OFF       0xF0E55  ; dtor member offset
.equ W_ED_CTY       0xF0E56  ; dtor member type
.equ W_ED_ELEM      0xF0E57  ; dtor array element type
.equ W_ED_CNT       0xF0E58  ; dtor array count
.equ W_ED_ESZ       0xF0E59  ; dtor array element size
.equ W_ED_J         0xF0E5A  ; dtor array index
.equ W_ED_SYM       0xF0E5B  ; dtor symbol
.equ W_ED_ENT       0xF0E5C  ; dtor member entry pointer
.equ W_ED_COFF      0xF0E5D  ; dtor call offset
.equ W_EM_BASE      0xF0E60  ; this-relative implicit ctor base offset
.equ W_EM_TY        0xF0E61  ; this-relative implicit ctor type
.equ W_EM_CHECK     0xF0E62  ; top-level explicit-list check flag
.equ W_EM_MEM       0xF0E63  ; ctor member table
.equ W_EM_N         0xF0E64  ; ctor member count
.equ W_EM_I         0xF0E65  ; ctor member index
.equ W_EM_OFF       0xF0E66  ; ctor member offset
.equ W_EM_CTY       0xF0E67  ; ctor member type
.equ W_EM_ELEM      0xF0E68  ; ctor array element type
.equ W_EM_CNT       0xF0E69  ; ctor array count
.equ W_EM_ESZ       0xF0E6A  ; ctor array element size
.equ W_EM_J         0xF0E6B  ; ctor array index
.equ W_EM_SYM       0xF0E6C  ; ctor symbol
.equ W_EM_ENT       0xF0E6D  ; ctor member entry pointer
.equ W_EM_EXJ       0xF0E6E  ; explicit-member scan index
.equ W_EM_EOFF      0xF0E6F  ; ctor member relative offset
.equ W_DF_BASE      0xF0E70  ; defmem this base offset
.equ W_DF_MEM       0xF0E71  ; defmem member table
.equ W_DF_N         0xF0E72  ; defmem member count
.equ W_DF_I         0xF0E73  ; defmem member index
.equ W_DF_MEMB      0xF0E74  ; defmem member entry pointer
.equ W_DF_OFF       0xF0E75  ; defmem member offset
.equ W_DF_TY        0xF0E76  ; defmem member type
.equ W_DF_VAL       0xF0E77  ; defmem value
.equ W_DF_TYPE      0xF0E78  ; defmem class type
.equ W_NEW_PLACE    0xF0E80  ; placement new expression active
.equ W_FRIEND_N     0xF0E81  ; number of friend declarations
.equ W_FR_K         0xF0E82  ; friend_add kind scratch
.equ W_FR_H         0xF0E83  ; friend_add hash scratch
.equ W_FR_L         0xF0E84  ; friend_add len scratch
.equ W_FR_OWNER     0xF0E85  ; friend_allowed owner type
.equ W_FR_KIND      0xF0E86  ; friend_allowed current kind
.equ W_FR_HASH      0xF0E87  ; friend_allowed current name hash
.equ W_FR_LEN       0xF0E88  ; friend_allowed current name len
.equ W_FR_I         0xF0E89  ; friend scan index
.equ W_DEFINIT_N    0xF0E90  ; expression default-init records count
.equ W_DI_ACTIVE    0xF0E91  ; replayed default-init expression active
.equ W_DI_MODE      0xF0E92  ; this-override mode 0 local/1 global/2 this-rel
.equ W_DI_ADDR      0xF0E93  ; this-override base offset/address
.equ W_DI_TY        0xF0E94  ; default-init class type
.equ W_DI_SYM       0xF0E95  ; default-init member symbol index
.equ W_DI_REC       0xF0E96  ; default-init record address
.equ W_DI_I         0xF0E97  ; default-init record scan index
.equ W_DI_SSTRUCT   0xF0E98  ; saved W_STRUCTID across replay
.equ W_DI_SCURTHIS  0xF0E99  ; saved W_CURTHIS across replay
.equ W_DI_SLOCALB   0xF0E9A  ; saved W_LOCALB across replay
.equ W_DI_DEPTH     0xF0E9B  ; default-init skip brace depth
.equ W_DI_MEMTY     0xF0E9C  ; default-init member type
.equ W_DI_AW        0xF0E9D  ; default-init target address words
.equ W_DI_SSCOPE    0xF0E9E  ; saved W_SCOPEID across replay
.equ W_DI_STYLE     0xF0E9F  ; default-init style 0 expr / 1 braced
.equ W_DI_DEFMARK   0xF0EA0  ; current member has default initializer
.equ W_DRL_BASE     0xF0EA1  ; deref_ref_lvalue saved base type
.equ W_CTA_CLS      0xF0EA2  ; ctor ref-scan class type
.equ W_CTA_N        0xF0EA3  ; ctor ref-scan arity
.equ W_CTA_K        0xF0EA4  ; ctor ref-scan arg index
.equ W_CTA_IDX      0xF0EA5  ; ctor ref-scan symbol index
.equ W_CTA_ENT      0xF0EA6  ; ctor ref-scan symbol entry
.equ W_CTA_FOUND    0xF0EA7  ; ctor ref-scan found flag
.equ W_CTA_REF      0xF0EA8  ; ctor ref-scan uniform ref flag
.equ W_CTA_DEPTH    0xF0EA9  ; lookahead arg-scan nesting depth
.equ W_CTA_CNT      0xF0EAA  ; lookahead arg count
.equ W_CTA_HAS      0xF0EAB  ; lookahead current arg has tokens
.equ W_DI_CPYSZ     0xF0EAC  ; class copy-init byte size
.equ W_MP_CLS      0xF0EB0  ; member-pointer class type
.equ W_MP_OFF      0xF0EB1  ; member-pointer member offset/address
.equ W_MP_MEMTY    0xF0EB2  ; member-pointer member type
.equ W_MP_AW       0xF0EB3  ; saved lvalue address words across .* RHS
.equ W_FR_RET      0xF0EC0  ; friend function return type
.equ W_FR_HASBODY  0xF0EC1  ; friend function inline definition flag
.equ W_FR_RECADDR  0xF0EC2  ; friend definition record address
.equ W_FRDEF_N     0xF0EC3  ; deferred inline friend definitions count
.equ W_FRDEF_I     0xF0EC4  ; deferred inline friend replay index
.equ W_BASE_TYPE    0xF0EC5  ; parsed base class type for current class
.equ W_ML_SCAN      0xF0EC6  ; p_member_lookup current scanned class
.equ W_MT_SCAN      0xF0EC7  ; mt_lookup current scanned class
.equ W_CDR_CUR      0xF0EC8  ; class_derives_from current type
.equ W_CDR_BASE     0xF0EC9  ; class_derives_from target base
.equ W_BC_MODE      0xF0ECA  ; base construct direct mode
.equ W_BC_BASE      0xF0ECB  ; base construct direct base addr/off
.equ W_BC_EXTRA     0xF0ECC  ; base construct direct extra offset
.equ W_BC_BASETY    0xF0ECD  ; base construct direct base type
.equ W_BT_BASE      0xF0ECE  ; base-construct-this base type
.equ W_BC_CLS       0xF0ECF  ; base-construct-direct class type
.equ W_BT_CLS       0xF0ED0  ; base-construct-this class type
.equ W_II_BASETY    0xF0ED1  ; implicit-init predicate base type
.equ W_CB_BASE      0xF0ED2  ; derived base-ctor-init base type
.equ W_CB_DER       0xF0ED3  ; derived base-ctor-init derived type
.equ W_CB_RES       0xF0ED4  ; derived base-ctor-init lookahead result
.equ W_MF_CLS      0xF0ED5  ; member-function-pointer class type
.equ W_MF_FLAG     0xF0ED6  ; function pointer declarator is member ptr
.equ W_MF_MTYPE    0xF0ED7  ; bound member function pointer type
.equ W_MF_TLO      0xF0ED8  ; reorder temp lo
.equ W_MF_THI      0xF0ED9  ; reorder temp hi
.equ W_MF_TSYM     0xF0EDA  ; reorder temp symbol
.equ W_PAF_RES     0xF0EDB  ; funcptr lookahead result
.equ W_MF_SYM      0xF0EDC  ; method symbol scratch
.equ W_MF_N        0xF0EDD  ; method explicit param count
.equ W_MF_ARG      0xF0EDE  ; method SY_ARG pointer
.equ W_MF_RET      0xF0EDF  ; method return type
.equ W_MF_FTYPE    0xF0EE0  ; method function type
.equ W_MF_I        0xF0EE1  ; method param loop index
.equ W_BASE_ACCESS  0xF0EE2  ; current class base access specifier
.equ W_MT_LOOKUP    0xF0EE3  ; mt_lookup original lookup type
.equ W_EA_PACK      0xF0EE4  ; effective access packed result
.equ W_EA_LVL       0xF0EE5  ; effective access level
.equ W_EA_OWN       0xF0EE6  ; effective access owner class
.equ W_EA_EDGE      0xF0EE7  ; current inheritance edge access
.equ W_BCV_TGT      0xF0EE8  ; base-conversion target type
.equ W_BCV_SRC      0xF0EE9  ; base-conversion source type
.equ W_BCV_KIND     0xF0EEA  ; base-conversion mode 1 ptr / 2 ref
.equ W_BCV_TB       0xF0EEB  ; base-conversion target class type
.equ W_BCV_SB       0xF0EEC  ; base-conversion source class type
.equ W_BCV_PACK     0xF0EED  ; base-conversion access pack
.equ W_BCV_LVL      0xF0EEE  ; base-conversion access level
.equ W_BCV_OWN      0xF0EEF  ; base-conversion access owner
.equ W_CTA_TYPE     0xF0EF0  ; uniform constructor ref parameter type
.equ W_CTA_CUR      0xF0EF1  ; current constructor ref parameter type
.equ W_EXPECT_TY    0xF0EF2  ; expected target type for &Class::method lookup
.equ W_EXPECT_N     0xF0EF3  ; expected-type context stack depth
.equ W_MFT_MODE     0xF0EF4  ; mf lookup mode 1 mfunc / 2 funcptr
.equ W_MFT_FTYPE    0xF0EF5  ; mf lookup expected function type
.equ W_MFT_CLASS    0xF0EF6  ; mf lookup starting class type
.equ W_MFT_ORIG     0xF0EF7  ; mf lookup original named class type
.equ W_MFT_SCAN     0xF0EF8  ; mf lookup current scanned class type
.equ W_MFT_BEST     0xF0EF9  ; mf lookup selected method symbol
.equ W_MFT_BSTAT    0xF0EFA  ; mf lookup selected method static flag
.equ W_MFT_BDEF     0xF0EFB  ; mf lookup selected symbol defined flag
.equ W_MFT_IDX      0xF0EFC  ; mf lookup symbol scan index
.equ W_MFT_ENT      0xF0EFD  ; mf lookup current symbol entry address
.equ W_MFT_STATIC   0xF0EFE  ; mf lookup selected/current static flag
.equ W_MFT_BASE     0xF0EFF  ; ty_func_from_method param base index
.equ W_MSG_FT       0xF0F01  ; method signature matcher target function type
.equ W_MSG_ENT      0xF0F02  ; method signature matcher symbol entry
.equ W_MSG_HASTHIS  0xF0F03  ; method signature matcher hidden-this flag
.equ W_MSG_N        0xF0F04  ; method signature matcher explicit param count
.equ W_MSG_I        0xF0F05  ; method signature matcher param index
.equ W_MSG_PARS     0xF0F06  ; method signature matcher SY_ARG pointer
.equ W_MSG_TMEM     0xF0F07  ; method signature matcher target param array
.equ W_MFT_EXP      0xF0F08  ; mf lookup expected target type
.equ W_FPTYPEP      0xF0F09  ; function-pointer nested param type arena pointer
.equ W_FPSZ         0xF0F0A  ; function-pointer variable storage size
.equ W_FPAL         0xF0F0B  ; function-pointer variable storage alignment
.equ W_VCLS_N       0xF0F10  ; polymorphic class record count
.equ W_VP_TYPE      0xF0F11  ; vclass scratch class type
.equ W_VP_I         0xF0F12  ; vclass scan index
.equ W_VP_ENT       0xF0F13  ; vclass entry address
.equ W_VP_OFF       0xF0F14  ; vclass vptr byte offset
.equ W_VP_BASE      0xF0F15  ; vclass base type
.equ W_VSCAN_FOUND  0xF0F16  ; virtual keyword body scan result
.equ W_VSCAN_DEPTH  0xF0F17  ; virtual keyword body scan brace depth
.equ W_VIRT_DECL    0xF0F18  ; current member declaration has virtual
.equ W_VFIN_TY      0xF0F19  ; vtable finalizer class type
.equ W_VFIN_TOTAL   0xF0F1A  ; vtable finalizer defer record count
.equ W_VFIN_ENT     0xF0F1B  ; vtable finalizer vclass entry
.equ W_VFIN_ID      0xF0F1C  ; vtable finalizer vtable id
.equ W_VFIN_BASE    0xF0F1D  ; vtable finalizer base class type
.equ W_VFIN_BID     0xF0F1E  ; vtable finalizer base vtable id
.equ W_VFIN_BSLOTS  0xF0F1F  ; vtable finalizer base slot count
.equ W_VFIN_SLOTS   0xF0F20  ; vtable finalizer current slot count
.equ W_VFIN_I       0xF0F21  ; vtable finalizer index
.equ W_VFIN_J       0xF0F22  ; vtable finalizer slot loop index
.equ W_VFIN_REC     0xF0F23  ; vtable finalizer defer record address
.equ W_VFIN_SYM     0xF0F24  ; vtable finalizer candidate method symbol
.equ W_VFIN_VFLAG   0xF0F25  ; vtable finalizer candidate virtual flag
.equ W_VFIN_MATCH   0xF0F26  ; vtable finalizer matched base slot
.equ W_VFIN_BSYM    0xF0F27  ; vtable finalizer base slot method symbol
.equ W_VME_SA       0xF0F28  ; raw method name compare sym A
.equ W_VME_SB       0xF0F29  ; raw method name compare sym B
.equ W_VME_EA       0xF0F2A  ; raw method name compare entry A
.equ W_VME_EB       0xF0F2B  ; raw method name compare entry B
.equ W_VME_LEN      0xF0F2C  ; raw method name compare length
.equ W_VME_PA       0xF0F2D  ; raw method name compare byte ptr A
.equ W_VME_PB       0xF0F2E  ; raw method name compare byte ptr B
.equ W_MSA_A        0xF0F2F  ; signature compare sym A
.equ W_MSA_B        0xF0F30  ; signature compare sym B
.equ W_MSA_FT       0xF0F31  ; signature compare target function type
.equ W_VP_VPTR      0xF0F32  ; virtual call vptr offset scratch
.equ W_VP_ID        0xF0F33  ; virtual class id scratch
.equ W_VP_SLOT      0xF0F34  ; virtual call slot scratch
.equ W_VP_PACK      0xF0F35  ; virtual call packed operand
.equ W_VD_MODE      0xF0F36  ; direct vptr store mode
.equ W_VD_BASE      0xF0F37  ; direct vptr store base address
.equ W_VD_TY        0xF0F38  ; direct vptr store class type
.equ W_VD_EXTRA     0xF0F39  ; direct vptr store extra offset
.equ W_VD_ADDR      0xF0F3A  ; direct vptr store total address
.equ W_VC_WORDS     0xF0F3B  ; runtime vcall arg word count
.equ W_VC_SLOT      0xF0F3C  ; runtime vcall slot index
.equ W_VC_VOFF      0xF0F3D  ; runtime vcall vptr offset
.equ W_VC_I         0xF0F3E  ; runtime vcall scratch loop index
.equ W_VC_SYM       0xF0F3F  ; runtime vcall resolved method symbol
.equ W_VF_AUX       0xF0F40  ; out-of-line virtual marker copy scratch
.equ W_CT_RET       0xF0F41  ; cast type-id return/base type
.equ W_CT_MF        0xF0F42  ; cast type-id member-pointer flag
.equ W_CT_CLS       0xF0F43  ; cast type-id member-pointer class type
.equ W_CT_NP        0xF0F44  ; cast type-id function parameter count
.equ W_CT_START     0xF0F45  ; cast type-id function parameter array start
.equ W_CT_FT        0xF0F46  ; cast type-id function type
.equ W_CT_TMP       0xF0F47  ; cast type-id parameter scratch type
.equ W_M_OVERRIDE   0xF0F48  ; method declaration has override specifier
.equ W_M_FINAL      0xF0F49  ; method declaration has final specifier
.equ W_M_PURE       0xF0F4A  ; method declaration is pure virtual (= 0)
.equ W_M_ENT        0xF0F4B  ; method symbol entry scratch
.equ W_VF_FLAGS     0xF0F4C  ; out-of-line virtual flag bits copy scratch
.equ W_ALLOW_ABSTRACT 0xF0F4D ; constructing base subobject allows abstract type
.equ W_VA_ID        0xF0F4E  ; abstract check vtable id
.equ W_VA_SLOTS     0xF0F4F  ; abstract check slot count
.equ W_VA_I         0xF0F50  ; abstract check slot index
.equ W_MSG_SKIPRET   0xF0F52  ; method signature matcher skip return compare
.equ W_MSA_RA        0xF0F53  ; signature compare sym A return type
.equ W_MSA_RB        0xF0F54  ; signature compare sym B return type
.equ W_MSA_K         0xF0F55  ; signature compare return kind
.equ W_MSA_CA        0xF0F56  ; signature compare A return referent class
.equ W_MSA_CB        0xF0F57  ; signature compare B return referent class
.equ W_MSA_R         0xF0F58  ; signature compare params-only result
.equ W_MF_CONST      0xF0F59  ; ty_func_from_method saved method const flag
.equ W_FP_CONST      0xF0F5A  ; function-pointer declarator trailing const flag
.equ W_FP_STARS      0xF0A33  ; function-pointer declarator pointer-layer count
.equ W_FP_REF        0xF0A34  ; function-pointer declarator reference mode 0/1/2
.equ W_FP_TMP        0xF0A35  ; abstract function-pointer type construction temp
.equ W_FP_CALLSYM    0xF0A36  ; indirect-call callee symbol across args
.equ W_FP_OBJ_CONST  0xF0A37  ; function-pointer declarator object const flag
.equ W_MS_MCONST     0xF0A38  ; matched data-member declared const flag
.equ W_FP_DECMASK    0xF0A39  ; function-pointer declarator per-layer cv mask
.equ W_FP_DECBIT     0xF0A3A  ; function-pointer declarator next layer bit
.equ W_FP_TCMASK     0xF0A3B  ; abstract function-pointer per-layer cv mask
.equ W_FP_TCBIT      0xF0A3C  ; abstract function-pointer next layer bit
.equ W_CT_CONST      0xF0F5B  ; cast type-id trailing const flag
.equ W_MP_OBJCONST   0xF0F5C  ; member-pointer operator receiver const flag
.equ W_FS_A          0xF0F5D  ; function signature compare A
.equ W_FS_B          0xF0F5E  ; function signature compare B
.equ W_FS_I          0xF0F5F  ; function signature compare param index
.equ W_FS_N          0xF0F78  ; function signature compare param count
.equ W_FS_PA         0xF0F79  ; function signature compare temp A
.equ W_FS_PB         0xF0F7A  ; function signature compare temp B
.equ W_FS_CA         0xF0F7B  ; function signature compare const A
.equ W_FS_CB         0xF0F7C  ; function signature compare const B
.equ W_MSG_FC        0xF0F7D  ; method signature matcher expected const flag
.equ W_CAST_KIND     0xF0F7E  ; explicit cast kind: 0 implicit,1 C-style,2 static,3 reinterpret,4 const_cast,5 dynamic
.equ W_OPJ_LLVAL     0xF0F0C  ; operator receiver lvalue state (1 direct, 2 far pair)
.equ W_OPJ_LCONST    0xF0F0D  ; operator receiver constness
.equ W_PB_LCONST     0xF0F0E  ; binary left operand constness saved across RHS parse
.equ W_CV_RCCONST    0xF0F0F  ; conversion-operator receiver constness
.equ W_CV_CONSTMIS   0xF0F7F  ; conversion lookup skipped non-const-only candidate
.equ W_SD_CLS        0xF0F60  ; synthetic dtor class type
.equ W_SD_LEN        0xF0F61  ; synthetic dtor mangled length
.equ W_SD_SYM        0xF0F62  ; synthetic dtor symbol
.equ W_SD_ARG        0xF0F63  ; synthetic dtor param array pointer
.equ W_SD_SKIP       0xF0F64  ; synthetic dtor skip-jump IR address
.equ W_SD_ENTRY      0xF0F65  ; synthetic dtor entry IR address
.equ W_SD_END        0xF0F66  ; synthetic dtor end IR address
.equ W_SD_NL         0xF0F67  ; synthetic dtor frame size
.equ W_SD_OLDMT      0xF0F68  ; saved W_METHODTYPE
.equ W_SD_OLDTHIS    0xF0F69  ; saved W_THIS_SYM
.equ W_SD_OLDCUR     0xF0F6A  ; saved W_CURTHIS
.equ W_SD_OLDLOC     0xF0F6B  ; saved W_LOCALB
.equ W_SD_OLDFR      0xF0F6C  ; saved W_FRAMEB
.equ W_SD_OLDRET     0xF0F6D  ; saved W_FUNCRET
.equ W_SD_OLDFORCE   0xF0F6E  ; saved W_FORCENEW
.equ W_SD_OLDFA      0xF0F6F  ; saved W_FUNCARG
.equ W_SD_OLDFNP     0xF0F70  ; saved W_FUNCNP
.equ W_SD_OLDNOTHIS  0xF0F71  ; saved W_NO_THIS
.equ W_VFIN_BDTOR    0xF0F72  ; vtable finalizer base destructor symbol
.equ W_CMF_FLAG      0xF0F73  ; pending call is member-function-pointer call
.equ W_CMF_VOFF      0xF0F74  ; pending mfunc call member-pointer vptr offset
.equ W_CBI_RES       0xF0F75  ; ctor base-item detection result
.equ W_CBI_DEPTH     0xF0F76  ; ctor skip-group nesting depth
.equ W_CBI_FOUND     0xF0F77  ; ctor base-init scan found flag
.equ W_BTMP_N       0xF0F80  ; parsed direct base count for current class
.equ W_BASEP        0xF0F81  ; persistent base record arena pointer
.equ W_BASE_FIRSTACC 0xF0F82 ; first direct base access specifier
.equ W_BL_I         0xF0F83  ; base layout loop index
.equ W_BL_REC       0xF0F84  ; base layout record address
.equ W_BL_ATY       0xF0F85  ; base layout base type
.equ W_BL_ALIGN     0xF0F86  ; base layout base alignment
.equ W_BL_HDR       0xF0F87  ; base layout persistent header
.equ W_MS_LOOKUP    0xF0F88  ; member search original lookup class
.equ W_MS_COUNT     0xF0F89  ; member search match count
.equ W_MS_OFF       0xF0F8A  ; member search match offset
.equ W_MS_TY        0xF0F8B  ; member search match type
.equ W_MS_BITS      0xF0F8C  ; member search match bit flags
.equ W_MS_MIDX      0xF0F8D  ; member search match member index
.equ W_MTS_COUNT    0xF0F8E  ; method search match count
.equ W_CVO_TGT      0xF0F8F  ; conversion offset target type
.equ W_CVO_SRC      0xF0F90  ; conversion offset source type
.equ W_CVO_OFF      0xF0F91  ; conversion offset result
.equ W_BH_CLS       0xF0F93  ; base helper class argument
.equ W_BH_IDX       0xF0F94  ; base helper index argument
.equ W_CVO_TB       0xF0F96  ; conversion offset target referent class
.equ W_CVO_SB       0xF0F97  ; conversion offset source referent class
.equ W_PAO_OFF      0xF0F98  ; pair add-offset helper value
.equ W_EA_BT        0xF0F99  ; effective access recursive base type
.equ W_MST_SYM       0xF0F9A  ; member search current member symbol
.equ W_MST_OFF       0xF0F9B  ; member search current member offset
.equ W_MST_TY        0xF0F9C  ; member search current member type
.equ W_MST_FLAGS     0xF0F9D  ; member search current member flags
.equ W_MTS_SYM       0xF0F9E  ; method search current symbol
.equ W_MTS_RET       0xF0F9F  ; method search current return type
.equ W_MTS_STATIC    0xF0FA0  ; method search current static flag
.equ W_RI_OFF        0xF0FA1  ; reference-init base conversion offset
.equ W_BT_I         0xF0FA2  ; base construction loop index
.equ W_BT_REC       0xF0FA3  ; base construction record address
.equ W_BT_BT        0xF0FA4  ; base construction base type
.equ W_BT_OFF       0xF0FA5  ; base construction base offset
.equ W_EIO_BT       0xF0FA6  ; implicit object construction base type
.equ W_EIO_TOFF     0xF0FA7  ; implicit object construction total offset
.equ W_DB_TY        0xF0FA8  ; base destructor class type
.equ W_DB_OFF       0xF0FA9  ; base destructor total offset
.equ W_GB_BT        0xF0FAA  ; global base teardown base type
.equ W_GB_ADDR      0xF0FAB  ; global base teardown base address
.equ W_CBI_IDX      0xF0FAC  ; ctor base item matching index
.equ W_CBI_J        0xF0FAD  ; ctor base initializer loop index
.equ W_CBI_BT       0xF0FAE  ; ctor base initializer base type
.equ W_CBI_OFF      0xF0FAF  ; ctor base initializer base offset
.equ W_ONE_BT       0xF0FB0  ; one-base construct helper base type
.equ W_ONE_OFF      0xF0FB1  ; one-base construct helper base offset
.equ W_MP_OBJTY      0xF0FB2  ; member-pointer operator object static class type
.equ W_MP_MCLS       0xF0FB3  ; member-pointer target class type (TY_COUNT)
.equ W_MP_OFFADJ     0xF0FB4  ; member-pointer base offset adjustment scratch
.equ W_DYN_TCLS      0xF0FB5  ; dynamic_cast target class type
.equ W_DYN_SCLS      0xF0FB6  ; dynamic_cast source class type
.equ W_DYN_TID       0xF0FB7  ; dynamic_cast target vtable id
.equ W_DYN_VOFF      0xF0FB8  ; dynamic_cast source vptr offset
.equ W_DC_LO         0xF0FB9  ; runtime dyncast saved pointer low word
.equ W_DC_HI         0xF0FBA  ; runtime dyncast saved pointer high word
.equ W_DC_TGT        0xF0FBB  ; runtime dyncast target vtable id
.equ W_DC_VOFF       0xF0FBC  ; runtime dyncast source vptr offset
.equ W_DC_CUR        0xF0FBD  ; runtime dyncast current vtable id
.equ W_CV_TGT        0xF0FBF  ; user conversion target type
.equ W_CV_SRC        0xF0FC0  ; user conversion source class type
.equ W_CV_TK         0xF0FC2  ; user conversion target kind scratch
.equ W_TI_TYPE       0xF0FC3  ; typeid result/static type token
.equ W_TI_VOFF       0xF0FC4  ; typeid source vptr offset
.equ W_TI_ENT        0xF0FC5  ; typeid source vclass entry
.equ W_CONV_EXPLICIT 0xF0FC6  ; 1 inside explicit cast conversion context
.equ W_DECL_EXPLICIT 0xF0FC7  ; current class member declared explicit
.equ W_CC_TGT       0xF0FC8  ; conversion-constructor target class type
.equ W_CC_SRC       0xF0FC9  ; conversion-constructor source type
.equ W_CC_SYM       0xF0FCA  ; conversion-constructor symbol index
.equ W_CC_MODE      0xF0FCB  ; conversion temp storage: 0 frame, 1 global
.equ W_CC_BASE      0xF0FCC  ; conversion temp object offset/address
.equ W_CC_SCR       0xF0FCD  ; conversion temp source-word scratch
.equ W_CC_WORDS     0xF0FCE  ; conversion source value word count
.equ W_CC_I         0xF0FCF  ; conversion scratch word index
.equ W_CTOR_IMPLICIT 0xF0FD0 ; implicit-only constructor lookup filter
.equ W_DI_TRIAL    0xF0FD1  ; default member initializer trial expression type
.equ W_CC_PARREF    0xF0FD2  ; conversion ctor selected param is a reference
.equ W_CC_CALLW     0xF0FD3  ; conversion ctor total call argument words
.equ W_MT_LEAD      0xF0FD4  ; method call leading (this) word count
.equ W_MT_ARGI      0xF0FD5  ; method argument conversion index
.equ W_MT_PTY       0xF0FD6  ; selected method parameter type
.equ W_MT_NEED      0xF0FD7  ; method args need conversion cast/reparse
.equ W_CTOR_NOEXP   0xF0FD8  ; copy-list-init constructor rejects explicit
.equ W_DC_REF       0xF0FD9  ; dynamic_cast reference-mode flag
.equ W_ASG_ARG      0xF0FDA  ; assignment RHS trial type for operator= lookup
.equ W_ASG_DEPTH    0xF0FDB  ; nested assignment trial snapshot depth
.equ W_ASG_SYM      0xF0FDC  ; fallback operator= symbol
.equ W_PSCR_REF     0xF0FDD  ; saved reference return type across p_set_call_result
.equ W_M_RQ         0xF0FDE  ; method ref-qualifier (0 none,1 lvalue,2 rvalue)
.equ W_MT_RVCUR     0xF0FDF  ; current method receiver value category (1 rvalue)
.equ W_MLT_RQMIS    0xF0FE0  ; typed method lookup skipped ref-qualified candidate
.equ W_RVAL         0xF0FE1  ; current class expression is rvalue/xvalue
.equ W_FCT_TY       0xF0FE2  ; functional-cast temporary class type
.equ W_FCT_BASE     0xF0FE3  ; functional-cast temporary offset/address
.equ W_FCT_MODE     0xF0FE4  ; functional-cast temp storage: 0 frame, 1 global
.equ W_FCT_SIZE     0xF0FE5  ; functional-cast temporary size (rounded to 4)
.equ W_FCT_ALIGN    0xF0FE6  ; functional-cast temporary alignment
.equ W_RV_SAVE      0xF0FE7  ; saved receiver value category across member lookup
.equ W_RC_TGT       0xF0FE8  ; lvalue-preserving conversion cast target type
.equ W_CV_BEST      0xF0FE9  ; conversion-operator chain best score
.equ W_CV_SYM       0xF0FEA  ; conversion-operator chain selected symbol
.equ W_CV_OTY       0xF0FEB  ; conversion-operator result type
.equ W_CV_I         0xF0FEC  ; conversion-operator candidate type id
.equ W_CV_SCAN      0xF0FED  ; conversion-operator declaring class scan result
.equ W_CV_RTY       0xF0FEE  ; conversion-operator reference result type temp
.equ W_CVQ_TGT      0xF0FEF  ; conversion-operator ranking target type
.equ W_CVQ_SRC      0xF0FF0  ; conversion-operator ranking source class type
.equ W_CVQ_BEST     0xF0FF1  ; conversion-operator ranking best user score
.equ W_CVQ_SYM      0xF0FF2  ; conversion-operator ranking selected symbol
.equ W_CVQ_I        0xF0FF3  ; conversion-operator ranking candidate type id
.equ W_CVQ_RTY      0xF0FF4  ; conversion-operator ranking candidate ref type
.equ W_OP_TY        0xF0FF5  ; operator class auto-conversion target type
.equ W_OP_SRC       0xF0FF6  ; operator class auto-conversion source class
.equ W_OP_I         0xF0FF7  ; operator class auto-conversion scan type id
.equ W_OP_BTY       0xF0A97  ; sole builtin scalar conversion target type
.equ W_OP_AMB       0xF0A98  ; multiple implicit scalar conversion operators
.equ W_CB_CAT       0xF0A8C  ; contextual bool conversion best category
.equ W_CB_TGT       0xF0A8D  ; contextual bool conversion target type
.equ W_CB_EXP       0xF0A8E  ; selected bool conversion is explicit
.equ W_CB_AMB       0xF0A8F  ; multiple candidates in best bool category
.equ W_CB_IDX       0xF0A90  ; contextual bool conversion scan index
.equ W_CB_SRC       0xF0A91  ; contextual bool conversion source class
.equ W_CB_BASE      0xF0A92  ; contextual bool candidate base type
.equ W_CB_CAND      0xF0A93  ; contextual bool candidate category
.equ W_CB_CTGT      0xF0A94  ; contextual bool candidate target type
.equ W_CB_CEXP      0xF0A95  ; contextual bool candidate explicit flag
.equ W_CB_OLDEXP    0xF0A96  ; saved W_CONV_EXPLICIT around bool emission
.equ W_CCQ_ARG      0xF0FBE  ; conversion-ctor ranking source argument type
.equ W_CCQ_TGT      0xF0FC1  ; conversion-ctor ranking target class type
.equ W_CCQ_BEST     0xF0F92  ; conversion-ctor ranking result score
.equ W_CCQ_DEPTH    0xF0F95  ; conversion-ctor scoring recursion guard
.equ W_CCQ_IDX      0xF0F00  ; conversion-ctor ranking symbol scan index
.equ W_CCQ_ENT      0xF0F51  ; conversion-ctor ranking candidate symbol entry
.equ W_CCQ_HASH     0xF0FF8  ; saved L_HASH across ctor token synthesis
.equ W_SS_A         0xF0FF9  ; overload tie signature entry A
.equ W_SS_B         0xF0FFA  ; overload tie signature entry B
.equ W_TMPN         0xF0FFB  ; pending temporary destructor entries
.equ W_CP_TMP       0xF0FFC  ; compound-assignment operator RHS temp offset
.equ W_SCV_T        0xF0A00  ; scalar operator arg conversion target type
.equ W_SCV_S        0xF0A01  ; scalar operator arg conversion source type
.equ W_SCV_TK       0xF0A02  ; scalar operator arg conversion target kind
.equ W_SCV_SK       0xF0A03  ; scalar operator arg conversion source kind
.equ W_OP_PTY       0xF0A04  ; selected member operator parameter type
.equ W_OP_PKIND     0xF0A05  ; selected member operator arg kind (1 value/2 ref)
.equ W_OP_POFF      0xF0A06  ; selected member operator reference base offset
.equ W_TI_SRC       0xF0A10  ; type_info string copy source byte ptr
.equ W_TI_LEN       0xF0A11  ; type_info string copy length
.equ W_TI_DST       0xF0A12  ; type_info string copy destination byte ptr
.equ W_TI_I         0xF0A13  ; type_info string copy index
.equ W_TI_TIDX      0xF0A14  ; type_info table build type-id index
.equ W_TI_TMP       0xF0A15  ; type_info materialized frame temp offset
.equ W_LAND_DEPTH   0xF0A20  ; right-class logical trial-parse snapshot depth
.equ W_LAND_FOUND   0xF0A21  ; right-class logical free operator probe result
.equ W_OP_SYM_S     0xF0A22  ; saved W_MT_SYM around conversion-op probing
.equ W_OP_SCN_S     0xF0A23  ; saved W_MT_SCAN around conversion-op probing
.equ W_OP_LKP_S     0xF0A24  ; saved W_MT_LOOKUP around conversion-op probing
.equ W_OP_RET_S     0xF0A25  ; saved W_MT_RET around conversion-op probing
.equ W_OP_SCV_S     0xF0A26  ; saved conversion-op probe result
.equ W_OPC_SYM_S    0xF0A27  ; saved W_MT_SYM around operator argument cast
.equ W_OPC_SCN_S    0xF0A28  ; saved W_MT_SCAN around operator argument cast
.equ W_OPC_LKP_S    0xF0A29  ; saved W_MT_LOOKUP around operator argument cast
.equ W_OPC_RET_S    0xF0A2A  ; saved W_MT_RET around operator argument cast
.equ W_PB_LLVAL     0xF0A2B  ; binary fallback saved left operand lvalue state
.equ W_PB_RLVAL     0xF0A2C  ; binary fallback saved right operand lvalue state
.equ W_PB_RTMP      0xF0A2D  ; binary fallback right stash temp offset
.equ W_PB_NOOVL     0xF0A2E  ; built-in scalar compound skips overload lookup
.equ W_OVL_CTX      0xF0A2F  ; operator overload lookup: apply builtin preference
.equ W_OFE_ANCH     0xF0A30  ; free-operator candidate has exact class anchor
.equ W_OFE_P0       0xF0A31  ; free-operator candidate parameter 0 type
.equ W_OFE_P1       0xF0A32  ; free-operator candidate parameter 1 type
.equ W_OPJ_MEM      0xF0A40  ; joint member/free operator: member candidate found
.equ W_OPJ_SYM      0xF0A41  ; joint operator candidate: member symbol index
.equ W_OPJ_RET      0xF0A42  ; joint operator candidate: member return type
.equ W_OPJ_PTY      0xF0A43  ; joint operator candidate: member parameter type
.equ W_OPJ_PKIND    0xF0A44  ; joint operator candidate: member argument kind
.equ W_OPJ_POFF     0xF0A45  ; joint operator candidate: member reference offset
.equ W_OPJ_MSCORE   0xF0A46  ; joint operator candidate: member overload score
.equ W_OPJ_MTIE     0xF0A47  ; joint operator candidate: member lookup tie flag
.equ W_OPJ_MCLS     0xF0A48  ; joint operator candidate: member declaring class
.equ W_OPJ_FSCORE   0xF0A49  ; joint operator candidate: free overload score
.equ W_OPJ_FTIE     0xF0A4A  ; joint operator candidate: free lookup tie flag
.equ W_CV_TIE       0xF0A4B  ; conversion-operator selection: tied best candidates
; conversion-operator class result handling
.equ W_CV_RBASE     0xF0A4E  ; conversion target class base scratch
.equ W_CV_SBASE     0xF0A4F  ; conversion source/offset scratch
.equ W_CV_FB        0xF0A99  ; explicit exact-conversion fallback present
.equ W_CV_FSYM      0xF0A9A  ; fallback explicit conversion symbol
.equ W_CV_FSCAN     0xF0A9B  ; fallback explicit conversion scan
.equ W_CV_FOTY      0xF0A9C  ; fallback explicit conversion result type
.equ W_SW_TGT       0xF0A74  ; switch condition conversion target type
.equ W_SW_AMB       0xF0A75  ; multiple integral conversion operators
.equ W_SW_SRC       0xF0A76  ; switch condition source class type
.equ W_SW_IDX       0xF0A77  ; switch conversion scan result-list index
.equ W_SW_BASE      0xF0A78  ; switch conversion candidate base type
.equ W_SW_CTGT      0xF0A79  ; switch conversion candidate target type
.equ W_RI_SRC       0xF0A7A  ; reference rvalue temp source type
.equ W_RI_STASH     0xF0A7B  ; reference rvalue stash temp offset
.equ W_RI_BASE      0xF0A7C  ; reference rvalue materialized base type
.equ W_RI_TMPOFF    0xF0A7D  ; reference rvalue temp storage offset
.equ W_RI_GMODE     0xF0A7E  ; reference rvalue temp storage mode (0 frame/1 glob)
.equ W_CC_PTY       0xF0A9D  ; conversion-constructor selected parameter type
.equ W_CC_STGT      0xF0A9E  ; saved conversion target across arg cast
.equ W_RLV_TGT      0xF0A9F  ; reference-argument lvalue conversion target type
.equ W_CC_CLASS     0xF0AB4  ; conversion-constructor source is a class object
.equ W_CC_SDEP      0xF0AB5  ; saved conversion depth around ctor lookup
.equ W_CC_CTGT      0xF0AB6  ; pointer-wrapped target class for base offset
.equ W_RLV_KBASE    0xF0AB7  ; reference lvalue conversion target base type
.equ W_ARG_RVAL     0xF0AB8  ; last completed expression is an rvalue
.equ W_CTL_PRR      0xF0AB9  ; ty_match_score current reference param is rref
.equ W_CTL_RBON     0xF0ABA  ; rvalue-ref matching preference bonus flag
.equ W_PCA_RTYP     0xF0ABB  ; constructor ref argument effective target type
.equ W_CTL_PROBE    0xF0ABC  ; sym_ctor_lookup_typed read-only probe flag
.equ W_CV_PROBE     0xF0ABD  ; try_user_conv_op read-only probe flag
.equ W_CVP_OP       0xF0ABE  ; conversion-path operator probe result
.equ W_CVP_CT       0xF0ABF  ; conversion-path constructor probe result
.equ W_CVP_MTSP     0xF0AC0  ; guard saved W_MT_SYM
.equ W_CVP_MSCN     0xF0AC1  ; guard saved W_MT_SCAN
.equ W_CVP_MLKP     0xF0AC2  ; guard saved W_MT_LOOKUP
.equ W_CVP_MRET     0xF0AC3  ; guard saved W_MT_RET
.equ W_CVP_IMP      0xF0AC4  ; guard saved W_CTOR_IMPLICIT
.equ W_CVP_DEP      0xF0AC5  ; guard saved W_CCQ_DEPTH
.equ W_CVP_TGT      0xF0AC6  ; guard probe target type
.equ W_CVP_SRC      0xF0AC7  ; guard normalized source type
.equ W_CVP_BASE     0xF0AC8  ; guard normalized target class type
.equ W_TUC_RVAL     0xF0AC9  ; try_user_conv_op saved W_ARG_RVAL
.equ W_TUC_SCORE    0xF0ACA  ; try_user_conv_op saved match score
.equ W_CVP_EXP      0xF0ACB  ; guard saved W_CONV_EXPLICIT
.equ W_REF_SIGN     0xF0ACC  ; ty_ref_q temporary reference sign flags
.equ W_REF_TMP      0xF0ACD  ; reference binding helper saved target type
.equ W_RAM_TGT      0xF0ACE  ; ref_arg_materialize saved target type
.equ W_CTL_ARGCAT   0xF0AD0  ; ty_match_score decoded argument category
.equ W_CTA_DIFF     0xF0AD1  ; constructor ref params differ across overloads
.equ W_OP_OLDRV    0xF0AD2  ; saved W_ARG_RVAL around operator-overload probe
.equ W_TMS_REFQ    0xF0AD3  ; ty_match_score reference cv-preference result
.equ W_FNC_CREFQ   0xF0AD4  ; free-call candidate ref-preference sum
.equ W_FNC_BREFQ   0xF0AD5  ; free-call best ref-preference sum
.equ W_MLT_CREFQ   0xF0AD6  ; method candidate ref-preference sum
.equ W_MLT_BREFQ   0xF0AD7  ; method best ref-preference sum
.equ W_CTL_CREFQ   0xF0AD8  ; ctor candidate ref-preference sum
.equ W_CTL_BREFQ   0xF0AD9  ; ctor best ref-preference sum
.equ W_TMS_CONST   0xF0ADA  ; ty_match_score decoded const-lvalue arg marker
.equ W_CR_NEED     0xF0ADB  ; ctor argument conversion reparse needed
.equ W_CR_I        0xF0ADC  ; ctor argument reparse scan index
.equ W_CR_PTY      0xF0ADD  ; ctor argument scan parameter type
.equ W_CR_PARS     0xF0ADE  ; ctor argument scan parameter table
.equ W_FCT_BRACE   0xF0ADF  ; functional-cast delimiter is '{' (1) not '(' (0)
.equ W_CVRES_N      0xF0A50  ; declared conversion-operator result type count
.equ W_CVQ_IDX      0xF0A51  ; conversion-operator ranking result-list index
.equ W_CVQ_HASH     0xF0AE0  ; saved current token hash across conversion-operator ranking
.equ W_REF_STATIC   0xF0AE1  ; parsing a static-local reference initializer
.equ W_REF_GUARD    0xF0AE2  ; static-local reference initialization guard address
.equ W_REF_L1       0xF0AE3  ; static-local reference guard JNZ instruction
.equ W_REF_L2       0xF0AE4  ; static-local reference normal-path JMP instruction
.equ W_REF_SKIP     0xF0AE5  ; static-local reference skip POP address
.equ W_REF_DONE     0xF0AE6  ; static-local reference join address
.equ W_GDST_MODE    0xF0AE7  ; global dtor entry mode (0 base,1 slot,2 implicit slot)
.equ W_GDST_TYPE    0xF0AE8  ; global dtor entry class type
.equ W_GDST_R6      0xF0AE9  ; gdst_register argument 6 (mode)
.equ W_GDST_R7      0xF0AEA  ; gdst_register argument 7 (type)
.equ W_GDST_DIA     0xF0AEB  ; saved W_DI_ACTIVE across slot teardown
.equ W_GDST_DIM     0xF0AEC  ; saved W_DI_MODE across slot teardown
.equ W_GDST_DID     0xF0AED  ; saved W_DI_ADDR across slot teardown
.equ W_M_CONST      0xF0AEE  ; current method declaration/definition is const
.equ W_MT_RCCONST   0xF0AEF  ; method call receiver is const
.equ W_MLT_CVQ      0xF0AF0  ; method candidate const preference
.equ W_MLT_BCVQ     0xF0AF1  ; best method candidate const preference
.equ W_MLT_CONSTMIS 0xF0AF2  ; typed method lookup skipped non-const on const receiver
.equ W_PF_PRESET    0xF0AF3  ; p_func is replaying a deferred method body
.equ W_PTR_CONST    0xF0AF4  ; current pointer declarator points to const
.equ W_PTR_SIGN     0xF0AF5  ; ty_ptr_q pointer sign scratch
.equ W_CV_IDX       0xF0A52  ; conversion-operator selection result-list index
.equ W_TG_N         0xF0A53  ; current-function frame temporary guard slot count
.equ W_XT_N         0xF0A89  ; extended-temporary cleanup entry count
.equ W_STMT_DIRECT  0xF0A8A  ; next p_stmt is a direct block statement
.equ W_DECL_DIRECT  0xF0A8B  ; current declaration is direct in a block
.equ W_FNC_C0       0xF0A54  ; free resolver candidate arg 0 score
.equ W_FNC_C1       0xF0A55  ; free resolver candidate arg 1 score
.equ W_FNC_S0       0xF0A56  ; free resolver selected arg 0 score
.equ W_FNC_S1       0xF0A57  ; free resolver selected arg 1 score
.equ W_OPJ_M0       0xF0A58  ; joint operator member arg 0 score
.equ W_OPJ_M1       0xF0A59  ; joint operator member arg 1 score
.equ W_OPJ_F0       0xF0A5A  ; joint operator free arg 0 score
.equ W_OPJ_F1       0xF0A5B  ; joint operator free arg 1 score
.equ W_PP_M0        0xF0A5C  ; partial-order compare member arg 0
.equ W_PP_F0        0xF0A5D  ; partial-order compare free arg 0
.equ W_PP_M1        0xF0A5E  ; partial-order compare member arg 1
.equ W_PP_F1        0xF0A5F  ; partial-order compare free arg 1
.equ W_TF_ODIA      0xF0FFD  ; saved W_DI_ACTIVE across temp implicit dtors
.equ W_TF_ODIM      0xF0FFE  ; saved W_DI_MODE across temp implicit dtors
.equ W_TF_ODID      0xF0FFF  ; saved W_DI_ADDR across temp implicit dtors
.equ NCC_FRIENDS    2090000  ; 256 friend records x 4 words
.equ NCC_FRIENDMAX  256
.equ NCC_FRDEF      2046000  ; 16 deferred inline friend definitions x 160 words
.equ NCC_FRDEFMAX   16
.equ NCC_FRSOUT     2048600  ; outer parser snapshot across friend replay
.equ NCC_FRSAVE     2048800  ; saved parser globals across friend replay
.equ NCC_MFARGS     2092000  ; member-function-pointer param type scratch
.equ NCC_DEFINIT    2100000  ; 128 default-init expression snapshots x 160 words
.equ NCC_DEFINITMAX 128
.equ NCC_DI_SAVE    2121000  ; outer parser snapshot across default-init replay
.equ NCC_CTORSNAP   2150000  ; 16 nested constructor-call snapshots x 160 words
.equ W_LP_NEWSYM   0xF0BE0  ; prototype linker new symbol index
.equ W_LP_NEWENT   0xF0BE1  ; prototype linker new symbol entry address
.equ W_LP_IDX      0xF0BE2  ; prototype linker scan index
.equ W_LP_ENT      0xF0BE3  ; prototype linker candidate entry address
.equ W_LP_NEWPAR   0xF0BE4  ; prototype linker new param table
.equ W_LP_CANDPAR  0xF0BE5  ; prototype linker candidate param table
.equ W_LP_I        0xF0BE6  ; prototype linker param index
.equ W_LP_NAME     0xF0BE7  ; prototype linker new name word address
.equ W_LP_LEN      0xF0BE8  ; prototype linker new name length
.equ W_LP_NP       0xF0BE9  ; prototype linker new param count
.equ W_LP_FENTRY   0xF0BEA  ; prototype linker new code entry
.equ W_LP_NL       0xF0BEB  ; prototype linker new frame size
.equ W_INIT_EXN    0xF0BF0  ; explicit member-init list count
.equ W_INIT_EXJ    0xF0BF1  ; explicit list scan index
.equ W_INIT_IMI    0xF0BF2  ; implicit member scan index
.equ W_INIT_IMOFF  0xF0BF3  ; implicit member offset
.equ W_INIT_IMTY   0xF0BF4  ; implicit member type
.equ W_INIT_IMSYM  0xF0BF5  ; implicit member ctor/dtor symbol
.equ W_INIT_IMMEM  0xF0BF6  ; implicit member entry pointer
.equ W_INIT_IMN    0xF0BF7  ; implicit member count
.equ W_INIT_IMI2   0xF0BF8  ; member dtor reverse index
.equ NCC_EXPL      2084000  ; explicit member-init offsets (64 words)
.equ NCC_CALLSNAP   2080000  ; 16 nested free-call parser snapshots x 160 words
.equ NCC_FARGS      2083000  ; 16 nested free-call arg-type arrays x 32 words
.equ NCC_FARGC      2083600  ; 16 nested free-call arg counts
.equ NCC_CFLAGS     2083700  ; 16 nested free-call resolved flags
.equ NCC_CVFLAGS    2083720  ; 16 nested free-call conversion-ambiguity flags
.equ NCC_REFERR     2083740  ; 16 nested free-call tentative ref-binding flags
.equ NCC_PTRERR     2083760  ; 16 nested free-call tentative const-conversion flags
.equ NCC_CTA_FLAGS  2083760  ; 16 nested constructor-call reparse/brace flags
.equ NCC_CTA_SYM    2083776  ; 16 nested selected constructor symbols
.equ NCC_METHTOK    2070000  ; 16 nested method mangled tokens x 128 words
.equ NCC_MARGS      2073000  ; 16 nested method arg-type arrays x 32 words
.equ NCC_MARGC      2073600  ; 16 nested method arg counts
.equ NCC_CTARGS     2032000  ; 16 nested constructor arg-type arrays x 32 words
.equ NCC_CTARGC     2032600  ; 16 nested constructor arg counts
.equ NCC_COPYARG    2032700  ; argument-type slot for copy ctor lookup
.equ NCC_CTA_ARITY  2032650  ; 16 nested constructor-call arities
.equ NCC_CTA_ARGI   2032670  ; 16 nested constructor arg indices
.equ NCC_CTA_RTYP  2032690  ; 16 nested constructor ref parameter types
.equ NCC_EXPCTX   20326A0  ; 64 nested expected-type context slots
.equ NCC_FPTYPES  2033000  ; nested function-pointer parameter type arena
.equ NCC_VCLS     2130000  ; polymorphic class records: 128 x 8 words
.equ NCC_VDISP    2132000  ; vtable method symbol rows: 128 x 128 words
.equ NCC_METHV    2074000  ; 16 nested method-call receiver class types
.equ NCC_METHRV   2073700  ; 16 nested method-call receiver value categories
.equ NCC_METHRC   2073720  ; 16 nested method-call receiver const flags
.equ W_GARR_DBASE  0xF0B96  ; default-store loop type scratch
.equ NCC_CLEAN   2009000    ; local destructor entries (offset,type)
.equ NCC_GDST    2020000    ; global dtor entries: 256 x 7 words
.equ NCC_GDSTMAX 256
.equ NCC_GUARDS  2030000    ; local-static guard addresses: 256 words
.equ NCC_GUARDMAX 256
.equ NCC_TOKSAVE 2031000    ; saved token across synthesized method lookup
.equ NCC_SDTOK   2095000    ; saved token around synthetic destructor emission
.equ NCC_CVTOK   2094000    ; saved token around conversion-operator lookup
.equ NCC_TIDSAVE 2094200    ; parser snapshot around typeid type-id lookahead
.equ NCC_SISAVE  2094400    ; parser/IR/frame snapshot around class copy-init trial
.equ NCC_CCARG   2094600    ; argument-type slot for conversion-ctor lookup
.equ NCC_SIARG   2095100    ; constructor-init trial argument type slot
.equ NCC_ASGSAVE 2095200    ; nested assignment trial snapshots (6 x 160 words)
.equ NCC_ASGTOK  2082800    ; copied mangled operator= token
.equ NCC_ASGARG  2082900    ; operator= typed-lookup argument slot
.equ NCC_DISAVE  2094700    ; parser/IR/frame snapshot around default-init trial
.equ NCC_MSAVE   2082600    ; parser/IR/frame snapshot around method arg reparse
.equ NCC_CDSNAP0 2096200    ; ctor mem-initializer list-start snapshot
.equ NCC_CDSNAP  2096400    ; ctor base-initializer snapshots (16 x 200 words)
.equ NCC_BSEEN   2099700    ; ctor explicit-base-index seen flags (16 words)
.equ NCC_CVQSAVE 2099800    ; saved token around conversion-operator ranking
.equ NCC_CVQTSAVE 2099900   ; saved token scratch around conversion-operator ranking
.equ NCC_OPQSAVE 2123000    ; saved token around operator class conversion scan
.equ NCC_CTQSAVE 2123100    ; saved token around conversion-constructor ranking
.equ NCC_FOPARG  2123200    ; free operator arg types/flags (16 words)
.equ NCC_LANDSAVE 2124000   ; right-class logical trial snapshots (16 x 160 words)
.equ NCC_LANDMAX 16
.equ NCC_TEMPS 2053000      ; pending temporary dtor entries (128 x 6 words)
.equ NCC_XTEMPS 2054200     ; extended reference-temporary records (128 x 6)
.equ NCC_XTEMPSMAX 128
.equ NCC_CVRES      2053800  ; declared conversion-operator result base types
.equ NCC_CVRESMAX   256
.equ NCC_BASEPTR  2600000    ; per-type base record header pointer table
.equ NCC_BTMP     2604300    ; temporary direct base list (16 x 4 words)
.equ NCC_BASEARENA 2605000   ; persistent base records arena
.equ W_MT_TYID   0xF0B11    ; class type id used for a method name
.equ W_MT_TXT    0xF0B12    ; method-name text pointer
.equ W_MT_LEN    0xF0B13    ; method-name length
.equ W_MT_SYM    0xF0B14    ; resolved method symbol index
.equ W_MT_RET    0xF0B15    ; method return type
.equ W_MT_WORDS  0xF0B16    ; leading call words (this)
.equ W_MLEN      0xF0B17    ; mangled-name length
.equ W_MI        0xF0B18    ; mangled-name byte index
.equ W_MCH       0xF0B19    ; mangled-name current char
.equ NCC_MANG    2008000    ; packed mangled-name scratch
.equ NCC_TSAVE   2008100    ; saved/synthesized token scratch
.equ W_CALLSAVE  0xF07AC
.equ W_EXITCODE  0xF0474      ; last main()/exit() status, returned by ncc_run
.equ W_INCSTEP   0xF0475      ; ++/-- step preserved across px_emit_store
.equ W_PARM_SAVE 0xF0476      ; saved W_PARAMP across member funcptr params
.equ W_BUILTIN_IDX 0xF0477    ; builtin shadowed by a prototype, or -1
.equ W_EXISTFUNC 0xF0478      ; existing function/prototype with same name, or -1
.equ W_SWSAVE   0xF0479      ; switch break-count saved across break patching
.equ W_DECLBASE 0xF047A      ; unsuffixed base type for a declarator list
.equ W_DECLFLAG 0xF047B      ; first declarator's pointer suffix already consumed
.equ W_BITUNIT   0xF0708
.equ W_BITUSED   0xF0709
.equ W_MEMBIT    0xF070A
.equ W_LBIT      0xF070B
.equ W_BF_ADDR   0xF070C
.equ W_BF_VAL    0xF070D
.equ W_BF_MASK   0xF070E
.equ W_BF_FIELD  0xF070F
.equ W_BF_UNIT   0xF0710
.equ W_BF_BITS   0xF0711
.equ W_BF_OFF    0xF0712
.equ W_BITS_W    0xF0713
.equ W_STBIT     0xF0714
.equ W_ELT_BIT   0xF0715
.equ W_EX_A      0xF0716
.equ W_EX_B      0xF0717
.equ W_RAND_INIT 0xF0718
.equ W_HEAP_INIT 0xF0719
.equ W_FREELIST  0xF071A
.equ W_ALLOC_NEED 0xF071B
.equ W_ALLOC_BLK 0xF071D
.equ W_ALLOC_SIZE 0xF071E
.equ W_ALLOC_A   0xF071F
.equ W_ALLOC_B   0xF0720
.equ W_ALLOC_OLD 0xF0721
.equ W_ALLOC_NEW 0xF0722
.equ W_AGHI     0xF0723
.equ W_HEAP_LIMIT 0xF0730
.equ W_MEM_WORDS  0xF0734
.equ W_C_STACK    0xF0735
.equ W_C_STACK_END 0xF0736
.equ W_HEAP_END   0xF0737
.equ W_ALIGN      0xF0738
.equ W_ERRNO     0xF0703
.equ W_FWIDE_STD 0xF0704
.equ W_STDPB     0xF071C
.equ W_DK_I      0xF0726
.equ W_DK_N      0xF0727
.equ W_ATEXIT_N 0xF0762
.equ W_ATEXIT_I 0xF0763
.equ W_ATEXIT_SYM 0xF0764
.equ W_ATEXIT_OLD 0xF0765
.equ W_ATEXIT_SKIP 0xF0766
.equ W_GM_X     0xF075C
.equ W_GM_SIGN  0xF075D
.equ W_GM_S     0xF075E
.equ W_SIGNGAM  0xF075F
.equ W_GM_A     0xF0760
.equ W_GM_P     0xF0761
.equ W_DIVTYPE  0xF0768
.equ W_LDIVTYPE 0xF0769
.equ W_LLDIVTYPE 0xF076A
.equ W_IT_INTERVAL 0xF076B
.equ W_ATEXIT_RUN 0xF0767
.equ W_VARNP    0xF056E
.equ W_VARFLAG  0xF056F
.equ W_VARCNT   0xF0571
.equ W_ITYPE    0xF058C
.equ W_INOFF    0xF058D
.equ W_INTYPE   0xF058E
.equ W_INMEM    0xF058F
.equ W_INNMEM   0xF0590
.equ W_INUM     0xF0591
.equ W_II       0xF0592
.equ W_IELEM    0xF0593
.equ W_IESZ     0xF0594
.equ W_INNUM    0xF0595
.equ W_BITW     0xF0596
.equ W_SBASE    0xF059A
.equ W_RAND     0xF059B
.equ W_SNOUT    0xF059C
.equ W_SNLIM    0xF059D
.equ W_SNPOS    0xF059E
.equ W_SNTMP1   0xF059F
.equ W_SNTMP2   0xF05A0
.equ W_SNTMP3   0xF05A1
.equ W_SNREG1   0xF05A2
.equ W_SNREG2   0xF05A3
.equ W_SNREG3   0xF05A4
.equ W_F2EXP    0xF05A5
.equ W_F2SIGN2  0xF05A6
.equ W_F2TMP    0xF05A7
.equ W_AGVAL    0xF05F4
.equ W_AGSYM    0xF05F5
.equ W_AMTYP    0xF05F6
.equ W_AMOFF    0xF05F7
.equ W_AMHASH   0xF05F8
.equ W_AMNAME   0xF05F9
.equ W_AMLEN    0xF05FA
.equ W_TMTYPE   0xF05FB
.equ W_TM0      0xF05FC
.equ W_TM1      0xF05FD
.equ W_TM2      0xF05FE
.equ W_TM3      0xF05FF
.equ W_TM4      0xF0600
.equ W_TM5      0xF0601
.equ W_TM6      0xF0602
.equ W_TM7      0xF0603
.equ W_TM8      0xF0604
.equ W_TA       0xF0605
.equ W_TB       0xF0606
.equ W_TC       0xF0607
.equ W_TD       0xF0608
.equ W_TE       0xF0609
.equ W_TF       0xF060A
.equ W_TKPTR    0xF03DE
.equ W_CASEBASE 0xF03CB
.equ W_DEFSET   0xF03CC
.equ W_DEFTGT   0xF03CD
.equ W_SWDISP   0xF03CE
.equ W_SWFALL   0xF03CF
.equ W_SWTMP    0xF03D0
.equ W_SWNO     0xF03D1
.equ W_SWEND    0xF03D2
.equ W_SWI      0xF03D3
.equ W_TMP3     0xF03D4
; C11 language helpers
.equ W_ALIGNAS  0xF06F6
.equ W_CNST_START 0xF06F7
.equ W_CNST_SAVE 0xF06F8
.equ W_CNST_FP  0xF06EA
.equ W_CNST_STOP 0xF06EB
.equ W_CNST_ALARM 0xF06EC
.equ W_GEN_TYPE 0xF06F9
.equ W_GEN_DONE 0xF06FA
.equ W_GEN_TMP  0xF06FB
.equ W_SCAN_DEPTH 0xF06FC
.equ W_ISO_TMP  0xF06FD
.equ W_CPLX_BASE 0xF06ED
.equ W_CPLX_TYPE 0xF06EE
.equ W_CPLX_LOCAL 0xF06EF
.equ W_CPLX_N   0xF06F0
.equ W_LEXWIDE  0xF06DF
.equ ISO_SAVE   960000      ; free words between MP buffers and IR
.equ W_TKA      0xF00C8
.equ W_TKB      0xF0110
.equ W_TMP      0xF0190
.equ W_DECBUF   0xF0192      ; 10 words

; lexer globals (absolute words)
.equ L_WP       0xF01C2
.equ L_BI       0xF01C3
.equ L_LINE     0xF01C4
.equ L_CH       0xF01C5
.equ L_TOKP     0xF01C6
.equ L_TADDR    0xF01C7
.equ L_TCNT     0xF01C8
.equ L_TMP0     0xF01C9
.equ L_TMP1     0xF01CA
.equ L_TMP2     0xF01CB
.equ L_TMP3     0xF01CC
.equ L_TMP4     0xF01CD
.equ L_TMP5     0xF01CE
.equ L_KIND     0xF01CF
.equ L_VAL      0xF01D0
.equ L_LL       0xF01D5
.equ L_UNS      0xF01D6
.equ L_VALH     0xF01D7
.equ L_HASH     0xF01D1
.equ L_LEN      0xF01D2
.equ L_TLINE    0xF01D3
.equ L_TCAP     0xF01D4
.equ L_LITWP    0xF01D8
.equ L_LITBI    0xF01D9
.equ L_LITBUF   0x3D0000     ; 128 bytes below the IR: literal text for compile-time double
.equ L_HXANY    0xF01DA
.equ L_HXDOT    0xF01DB
.equ L_HXP      0xF01DC
.equ L_HXCH     0xF01DD

; parser/interpreter globals
.equ R_PC       0xF01F4
.equ R_SP       0xF01F5
.equ R_FP       0xF01F6
.equ R_RETV     0xF01F7
.equ R_IP       0xF01F8
.equ R_T0       0xF01F9
.equ R_T1       0xF01FA
.equ R_T2       0xF01FB

; ================================================================== PREPROCESSOR
; Minimal C89 line preprocessor: object-like #define/#undef, #ifdef/#ifndef,
; #if 0|1|defined(X), #else/#elif, #endif; #include and #pragma are skipped.
; Output is 4 bytes/word at byte address QPOUT; returns its word address.
.equ QPOUTB    7840000
.equ QPOUTMAX  100000
.equ QPNAMEB   7940000
.equ QPNAMEMAX 16000
.equ QPLINEB   7956000
.equ QPLINEMAX 512
.equ QPIDB     7956512
.equ QPMACW    1990000
.equ QPMACMAX  128
.equ QPCONDW   1991100
.equ WQ_WP     0xF04B0
.equ WQ_BI     0xF04B1
.equ WQ_OUT    0xF04B2
.equ WQ_ACT    0xF04B3
.equ WQ_DEPTH  0xF04B4
.equ WQ_NAMEP  0xF04B5
.equ WQ_MACN   0xF04B6
.equ WQ_HASH   0xF04B7
.equ WQ_ILEN   0xF04B8
.equ WQ_LEN    0xF04B9
.equ WQ_T0     0xF04BA
.equ WQ_T1     0xF04BB
.equ WQ_T2     0xF04BC
.equ WQ_T3     0xF04BD
.equ WQ_Q      0xF04BE
.equ WQ_ESC    0xF04BF
.equ WQ_CMT    0xF04C0
.equ WQ_P0     0xF04C1

.equ Q2MAC      2000000
.equ Q2MACMAX   256
.equ Q2COND     2001024
.equ Q2BUF      8020000
.equ W_Q2N      0xF0514
.equ W_Q2SKIP   0xF0515
.equ W_Q2DEPTH  0xF0516
.equ W_Q2HASH   0xF0517
.equ W_Q2LEN    0xF0518
.equ W_Q2VAL    0xF0519
.equ W_Q2T0     0xF051A
.equ W_Q2SIGN   0xF051B
.equ W_Q2PTR    0xF051C
.equ W_SCOPEID 0xF051E
.equ W_FORCENEW 0xF051F
.equ W_NEXTSCOPE 0xF0520
.equ W_IDXTYPE 0xF053D
.equ W_CALLV    0xF0546
.equ W_FPSYM    0xF0547
.equ W_FPTR_TYPE 0xF0548
.equ W_FPGLOBAL 0xF0549
.equ W_FPRET    0xF054A
.equ W_FPNP     0xF054B
.equ W_SCOPEPAR 2001200
.include "timeb.nas"
.include "ata.nas"
.include "bare.nas"
.include "nfs2.nas"
.include "stdio.nas"
.include "vprintf.nas"
.include "vscanf.nas"
.include "scanf.nas"
.include "ll.nas"
.include "f64.nas"
.include "f64_parse.nas"
.include "f64_fmt.nas"
.include "qsort.nas"
.include "setjmp.nas"
.include "libcx.nas"
.include "strx.nas"
.include "wide.nas"
.include "wide2.nas"
.include "mathx.nas"
.include "wcsto.nas"
.include "strtox.nas"
.include "mbs.nas"
.include "extra.nas"
.include "iso.nas"
.include "headers.nas"

; q2_skipsp: consume spaces and tabs
q2_skipsp:
ST r15,r14,0
ADD r14,r14,r13
q2ss_l:
CALL @lx_peek
MOVI r2,32
CMP r1,r2
JMP[EQ] @q2ss_c
MOVI r2,9
CMP r1,r2
JMP[NE] @q2ss_d
q2ss_c:
CALL @lx_get
JMP @q2ss_l
q2ss_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; q2_eat: consume the rest of the line (including the newline)
q2_eat:
ST r15,r14,0
ADD r14,r14,r13
q2eat_l:
CALL @lx_peek
CMP r1,r0
JMP[EQ] @q2eat_d
MOVI r2,10
CMP r1,r2
JMP[EQ] @q2eat_nl
CALL @lx_get
JMP @q2eat_l
q2eat_nl:
CALL @lx_get
q2eat_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; q2_word: scan identifier into Q2BUF; W_Q2HASH/W_Q2LEN set; r1=len
q2_word:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_Q2LEN
ST r0,r0,#W_Q2HASH
LA r2,#Q2BUF
ST r2,r0,#W_Q2T0
q2w_l:
CALL @lx_peek
CMP r1,r0
JMP[EQ] @q2w_d
MOVI r2,32
CMP r1,r2
JMP[EQ] @q2w_d
MOVI r2,9
CMP r1,r2
JMP[EQ] @q2w_d
MOVI r2,10
CMP r1,r2
JMP[EQ] @q2w_d
LD r3,r0,#W_Q2LEN
CMP r3,r0
JMP[NE] @q2w_c
CALL @ident0
JMP @q2w_t
q2w_c:
CALL @identc
q2w_t:
CMP r1,r0
JMP[EQ] @q2w_d
CALL @lx_get
ST r1,r0,#L_CH
LD r3,r0,#W_Q2LEN
MOVI r4,120
CMP r3,r4
JMP[GE] @q2w_next
LD r5,r0,#W_Q2T0
ADD r5,r5,r3
STB r1,r5,0
q2w_next:
LD r5,r0,#W_Q2HASH
CMP r5,r0
JMP[NE] @q2w_hashed
LA r5,0x811C9DC5
q2w_hashed:
LA r6,0x01000193
ST r1,r0,#L_CH
BOOL.6 r7,r5,r1
MUL r7,r7,r6
ADD r5,r7,r0
ST r5,r0,#W_Q2HASH
ADD r3,r3,r13
ST r3,r0,#W_Q2LEN
JMP @q2w_l
q2w_d:
LD r3,r0,#W_Q2LEN
LD r5,r0,#W_Q2T0
ADD r5,r5,r3
STB r0,r5,0
ADD r1,r3,r0
SUB r14,r14,r13
LD r15,r14,0
RET

; q2_find: hash/len in W_Q2* -> r1=entry addr or 0
q2_find:
ST r15,r14,0
ADD r14,r14,r13
MOVI r2,0
q2f_l:
LD r3,r0,#W_Q2N
CMP r2,r3
JMP[GE] @q2f_n
SHL r3,r2,2
LA r4,#Q2MAC
ADD r4,r4,r3
LD r5,r4,0
LD r6,r0,#W_Q2HASH
CMP r5,r6
JMP[NE] @q2f_next
LD r5,r4,1
LD r6,r0,#W_Q2LEN
CMP r5,r6
JMP[NE] @q2f_next
ADD r1,r4,r0
JMP @q2f_d
q2f_next:
ADD r2,r2,r13
JMP @q2f_l
q2f_n:
MOVI r1,0
q2f_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; q2_macro: r1=hash r2=len -> r1=value, r2=1 if an active macro
q2_macro:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_Q2HASH
ST r2,r0,#W_Q2LEN
CALL @q2_find
CMP r1,r0
JMP[EQ] @q2m_n
LD r2,r1,3
CMP r2,r0
JMP[EQ] @q2m_n
LD r1,r1,2
MOVI r2,1
JMP @q2m_d
q2m_n:
MOVI r1,0
MOVI r2,0
q2m_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; q2_bufeq: r1=C string -> 1 if Q2BUF equals it
q2_bufeq:
SHL r1,r1,2
LA r2,#Q2BUF
q2be_l:
LDB r3,r1,0
LDB r4,r2,0
CMP r3,r4
JMP[NE] @q2be_n
CMP r3,r0
JMP[EQ] @q2be_y
ADD r1,r1,r13
ADD r2,r2,r13
JMP @q2be_l
q2be_y:
MOVI r1,1
RET
q2be_n:
MOVI r1,0
RET

; q2_num: parse an integer constant from the source -> W_Q2VAL
q2_num:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,1
ST r1,r0,#W_Q2SIGN
CALL @q2_skipsp
CALL @lx_peek
MOVI r2,45
CMP r1,r2
JMP[NE] @q2n_plus
LA r2,0xFFFFFFFF
ST r2,r0,#W_Q2SIGN
CALL @lx_get
JMP @q2n_go
q2n_plus:
MOVI r2,43
CMP r1,r2
JMP[NE] @q2n_go
CALL @lx_get
q2n_go:
CALL @q2_skipsp
MOVI r2,10
ST r2,r0,#W_Q2T0
CALL @lx_peek
MOVI r2,48
CMP r1,r2
JMP[NE] @q2n_loop
MOVI r10,1
CALL @peekn
MOVI r2,120
CMP r1,r2
JMP[EQ] @q2n_hex
MOVI r2,88
CMP r1,r2
JMP[NE] @q2n_loop
q2n_hex:
MOVI r2,16
ST r2,r0,#W_Q2T0
CALL @lx_get
CALL @lx_get
q2n_loop:
MOVI r1,0
ST r1,r0,#W_Q2HASH
q2n_l:
CALL @lx_peek
LD r2,r0,#W_Q2T0
CALL @digitv
MOVI r2,255
CMP r1,r2
JMP[EQ] @q2n_done
ST r1,r0,#W_Q2LEN
CALL @lx_get
LD r2,r0,#W_Q2HASH
LD r3,r0,#W_Q2T0
MUL r2,r2,r3
LD r3,r0,#W_Q2LEN
ADD r2,r2,r3
ST r2,r0,#W_Q2HASH
JMP @q2n_l
q2n_done:
LD r1,r0,#W_Q2HASH
LD r2,r0,#W_Q2SIGN
CMPS r2,r0
JMP[GE] @q2n_store
SUB r1,r0,r1
q2n_store:
ST r1,r0,#W_Q2VAL
SUB r14,r14,r13
LD r15,r14,0
RET

; q2_defined: after optional spaces and "defined"; sets r1=0/1
q2_defined:
ST r15,r14,0
ADD r14,r14,r13
CALL @q2_skipsp
CALL @lx_peek
MOVI r2,40
CMP r1,r2
JMP[NE] @q2df_word
CALL @lx_get
q2df_word:
CALL @q2_word
CALL @q2_find
CMP r1,r0
JMP[EQ] @q2df_n
LD r2,r1,3
CMP r2,r0
JMP[EQ] @q2df_n
MOVI r1,1
JMP @q2df_d
q2df_n:
MOVI r1,0
q2df_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; q2_cond_push: r1=condition
q2_cond_push:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_Q2T0
LD r2,r0,#W_Q2DEPTH
MOVI r3,16
CMP r2,r3
JMP[LT] @q2cp_room
MOVI r1,82
CALL @ncc_err
q2cp_room:
SHL r2,r2,1
ADD r2,r2,r2
LA r3,#Q2COND
ADD r3,r3,r2
LD r4,r0,#W_Q2SKIP
ST r4,r3,0
ADD r7,r4,r0
LD r4,r0,#W_Q2T0
ST r4,r3,1
ST r4,r3,2
MOVI r5,1
SUB r5,r5,r4
; skip = parent | !cond
BOOL.14 r6,r7,r5
ST r6,r0,#W_Q2SKIP
LD r2,r0,#W_Q2DEPTH
ADD r2,r2,r13
ST r2,r0,#W_Q2DEPTH
SUB r14,r14,r13
LD r15,r14,0
RET

q2_cond_else:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_Q2DEPTH
CMP r2,r0
JMP[EQ] @q2ce_d
SUB r2,r2,r13
SHL r2,r2,1
ADD r2,r2,r2
LA r3,#Q2COND
ADD r3,r3,r2
LD r4,r3,2
CMP r4,r0
JMP[NE] @q2ce_off
LD r5,r3,0
ST r5,r0,#W_Q2SKIP
MOVI r4,1
ST r4,r3,2
JMP @q2ce_d
q2ce_off:
MOVI r5,1
ST r5,r0,#W_Q2SKIP
q2ce_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; q2_cond_elif: r1=condition
q2_cond_elif:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_Q2T0
LD r2,r0,#W_Q2DEPTH
CMP r2,r0
JMP[EQ] @q2ci_d
SUB r2,r2,r13
SHL r2,r2,1
ADD r2,r2,r2
LA r3,#Q2COND
ADD r3,r3,r2
LD r4,r3,2
CMP r4,r0
JMP[NE] @q2ci_off
LD r5,r3,0
LD r1,r0,#W_Q2T0
MOVI r6,1
SUB r6,r6,r1
BOOL.14 r5,r5,r6
ST r5,r0,#W_Q2SKIP
ST r1,r3,2
JMP @q2ci_d
q2ci_off:
MOVI r5,1
ST r5,r0,#W_Q2SKIP
q2ci_d:
SUB r14,r14,r13
LD r15,r14,0
RET

q2_cond_pop:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_Q2DEPTH
CMP r2,r0
JMP[EQ] @q2cx_d
SUB r2,r2,r13
ST r2,r0,#W_Q2DEPTH
SHL r2,r2,1
ADD r2,r2,r2
LA r3,#Q2COND
ADD r3,r3,r2
LD r1,r3,0
ST r1,r0,#W_Q2SKIP
q2cx_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; q2_directive: called after '#'; processes one directive line
q2_directive:
ST r15,r14,0
ADD r14,r14,r13
CALL @q2_skipsp
CALL @q2_word
CMP r1,r0
JMP[EQ] @q2dir_eat
LA r1,@q2s_define
CALL @q2_bufeq
CMP r1,r0
JMP[NE] @q2dir_define
LA r1,@q2s_undef
CALL @q2_bufeq
CMP r1,r0
JMP[NE] @q2dir_undef
LA r1,@q2s_include
CALL @q2_bufeq
CMP r1,r0
JMP[EQ] @q2dir_notinc
CALL @q2dir_include
JMP @q2dir_ret
q2dir_notinc:
LA r1,@q2s_ifdef
CALL @q2_bufeq
CMP r1,r0
JMP[NE] @q2dir_ifdef
LA r1,@q2s_ifndef
CALL @q2_bufeq
CMP r1,r0
JMP[NE] @q2dir_ifndef
LA r1,@q2s_if
CALL @q2_bufeq
CMP r1,r0
JMP[NE] @q2dir_if
LA r1,@q2s_elif
CALL @q2_bufeq
CMP r1,r0
JMP[NE] @q2dir_elif
LA r1,@q2s_else
CALL @q2_bufeq
CMP r1,r0
JMP[NE] @q2dir_else
LA r1,@q2s_endif
CALL @q2_bufeq
CMP r1,r0
JMP[NE] @q2dir_endif
JMP @q2dir_eat
q2dir_define:
LD r1,r0,#W_Q2SKIP
CMP r1,r0
JMP[NE] @q2dir_eat
CALL @q2_skipsp
CALL @q2_word
CMP r1,r0
JMP[EQ] @q2dir_eat
LD r1,r0,#W_Q2HASH
ST r1,r0,#W_Q2HASH
LD r2,r0,#W_Q2LEN
ST r2,r0,#W_Q2T0
CALL @q2_find
CMP r1,r0
JMP[NE] @q2dd_have
LD r1,r0,#W_Q2N
MOVI r2,#Q2MACMAX
CMP r1,r2
JMP[LT] @q2dd_room
MOVI r1,85
CALL @ncc_err
q2dd_room:
SHL r2,r1,2
LA r3,#Q2MAC
ADD r3,r3,r2
LD r2,r0,#W_Q2HASH
ST r2,r3,0
LD r2,r0,#W_Q2T0
ST r2,r3,1
ADD r1,r1,r13
ST r1,r0,#W_Q2N
ST r3,r0,#W_Q2PTR
JMP @q2dd_val
q2dd_have:
ST r1,r0,#W_Q2PTR
q2dd_val:
CALL @q2_num
LD r1,r0,#W_Q2VAL
LD r2,r0,#W_Q2PTR
ST r1,r2,2
MOVI r1,1
ST r1,r2,3
JMP @q2dir_eat
q2dir_undef:
LD r1,r0,#W_Q2SKIP
CMP r1,r0
JMP[NE] @q2dir_eat
CALL @q2_skipsp
CALL @q2_word
CALL @q2_find
CMP r1,r0
JMP[EQ] @q2dir_eat
ST r0,r1,3
JMP @q2dir_eat
q2dir_ifdef:
CALL @q2_skipsp
CALL @q2_word
CALL @q2_find
CMP r1,r0
JMP[EQ] @q2di_zero
LD r2,r1,3
CMP r2,r0
JMP[EQ] @q2di_zero
MOVI r1,1
JMP @q2di_push
q2di_zero:
MOVI r1,0
q2di_push:
CALL @q2_cond_push
JMP @q2dir_eat
q2dir_ifndef:
CALL @q2_skipsp
CALL @q2_word
CALL @q2_find
CMP r1,r0
JMP[EQ] @q2dn_zero
LD r2,r1,3
CMP r2,r0
JMP[EQ] @q2dn_zero
MOVI r1,1
JMP @q2dn_inv
q2dn_zero:
MOVI r1,0
q2dn_inv:
MOVI r2,1
SUB r1,r2,r1
CALL @q2_cond_push
JMP @q2dir_eat
q2dir_if:
LD r1,r0,#W_Q2SKIP
CMP r1,r0
JMP[EQ] @q2dif_eval
; still track nesting, but do not evaluate the expression
MOVI r1,0
CALL @q2_cond_push
JMP @q2dir_eat
q2dif_eval:
CALL @ppe_expr_eval
CALL @q2_cond_push
JMP @q2dir_eat
q2dir_elif:
CALL @ppe_expr_eval
CALL @q2_cond_elif
JMP @q2dir_eat
q2dir_else:
CALL @q2_cond_else
JMP @q2dir_eat
q2dir_endif:
CALL @q2_cond_pop
q2dir_eat:
CALL @q2_eat
q2dir_ret:
SUB r14,r14,r13
LD r15,r14,0
RET

q2s_define:
.str "define"
q2s_undef:
.str "undef"
q2s_include:
.str "include"
q2s_ifdef:
.str "ifdef"
q2s_ifndef:
.str "ifndef"
q2s_if:
.str "if"
q2s_elif:
.str "elif"
q2s_else:
.str "else"
q2s_endif:
.str "endif"

.include "ppexpr.nas"
.include "nccinc.nas"

; ------------------------------------------------------------------ entry points
ncc_compile:
ST r14,r0,#W_PSAVE
LA r14,#NCC_PS
ST r15,r14,0
ADD r14,r14,r13
CALL @mp_preprocess
ST r1,r0,#L_WP
ST r0,r0,#L_BI
MOVI r1,1
ST r1,r0,#L_LINE
CALL @inc_init
ST r0,r0,#W_Q2N
ST r0,r0,#W_Q2SKIP
ST r0,r0,#W_SNOUT
ST r0,r0,#W_SNPOS
LA r2,@ncc_fd
ST r0,r2,0
LA r1,0xFFFFFFFF
ST r1,r0,#W_SNLIM
ST r0,r0,#W_Q2DEPTH
ST r0,r0,#W_FUNCSYM
ST r0,r0,#W_FRIEND_N
ST r0,r0,#W_FRDEF_N
ST r0,r0,#W_LOOPN
ST r0,r0,#W_SCOPEID
MOVI r1,1
ST r1,r0,#W_NEXTSCOPE
LA r1,#NCC_IRB
ST r1,r0,#W_IRPC
ST r0,r0,#W_CALLSP
ST r0,r0,#W_SYMUSED
ST r0,r0,#W_NAMEP
ST r0,r0,#W_HAVE
ST r0,r0,#W_BRK_N
ST r0,r0,#W_CNT_N
ST r0,r0,#W_SW_N
ST r0,r0,#W_CASE_N
ST r0,r0,#W_GOTO_N
ST r0,r0,#W_PP_N
ST r0,r0,#W_CTOR_BRACE
ST r0,r0,#W_CTOR_NOEXP
ST r0,r0,#W_ASG_DEPTH
ST r0,r0,#W_MT_RVCUR
ST r0,r0,#W_MT_RCCONST
ST r0,r0,#W_RVAL
ST r0,r0,#W_ARG_RVAL
ST r0,r0,#W_CTL_PROBE
ST r0,r0,#W_CV_PROBE
ST r0,r0,#W_CCQ_DEPTH
ST r0,r0,#W_PB_NOOVL
ST r0,r0,#W_OVL_CTX
ST r0,r0,#W_TMPN
ST r0,r0,#W_XT_N
ST r0,r0,#W_STMT_DIRECT
ST r0,r0,#W_DECL_DIRECT
ST r0,r0,#W_CVRES_N
ST r0,r0,#W_TG_N
ST r0,r0,#W_GDST_N
ST r0,r0,#W_GUARD_N
ST r0,r0,#W_TAILDTOR
ST r0,r0,#W_VCLS_N
ST r0,r0,#W_VIRT_DECL
ST r0,r0,#W_DECL_EXPLICIT
ST r0,r0,#W_CONV_EXPLICIT
ST r0,r0,#W_CAST_KIND
ST r0,r0,#W_CTOR_IMPLICIT
ST r0,r0,#W_ALLOW_ABSTRACT
ST r0,r0,#W_MSG_SKIPRET
LA r1,#NCC_BASEARENA
ST r1,r0,#W_BASEP
LA r1,#C_GLOB
ST r1,r0,#W_GLOBP
LA r1,#C_RODATA
ST r1,r0,#W_STRP
LA r1,#C_HEAP
ST r1,r0,#W_HEAP
LA r1,#NCC_PARM
ST r1,r0,#W_PARAMP
LA r1,#NCC_FPTYPES
ST r1,r0,#W_FPTYPEP
LA r1,#NCC_MEMB
ST r1,r0,#W_MEMBP
LA r2,#NCC_MEMBMAX
ADD r1,r1,r2
ST r1,r0,#W_MEMTOP
ST r0,r0,#W_SSDEPTH
ST r0,r0,#W_SDOWN
MOVI r1,16
ST r1,r0,#W_LOCALB
ST r1,r0,#W_FRAMEB
CALL @ncc_types_init
CALL @ncc_builtins
CALL @ncc_bind_mem
CALL @iso_register_all
CALL @ncc_np_init
CALL @p_tu
CALL @tinfo_build_table
CALL @gd_zero_guards
CALL @sym_find_main
ADD r2,r1,r0
LA r1,#I_CALL
CALL @ir_emit
CALL @ir_here
ST r1,r0,#W_TAILDTOR
CALL @gdst_emit_teardown
CALL @ir_here
ST r1,r0,#W_TAILHALT
LA r1,#I_HALT
MOVI r2,0
CALL @ir_emit
SUB r14,r14,r13
LD r15,r14,0
LD r14,r0,#W_PSAVE
RET

; ncc_mem_setup: size the C heap and stack from the VM's actual memory.
; CPUID 0x4E4D00FF: 0=mask 1=words 2=flags 3=payload bytes.  An older VM
; (or unrelated CPUID) leaves the historical 4M-word/16 MiB layout.
ncc_mem_setup:
ST r15,r14,0
ADD r14,r14,r13
LA r1,0x4E4D00FF
MOVI r2,2
CPUID r3,r1,r2
LA r4,0xFFFF0000
BOOL.8 r5,r3,r4
LA r4,0x4E160000
CMP r5,r4
JMP[NE] @nms_default
MOVI r2,1
CPUID r3,r1,r2
CMP r3,r0
JMP[NE] @nms_have
nms_default:
LA r3,0x400000      ; 4M words = 16 MiB payload
nms_have:
LA r4,0x10000000    ; cap at the 2^28-word flat-memory limit
CMP r3,r4
JMP[LE] @nms_words
ADD r3,r4,r0
nms_words:
ST r3,r0,#W_MEM_WORDS
SHL r4,r3,2         ; payload bytes
SHR r5,r4,4         ; stack = 1/16 of payload
LA r6,0x100000      ; at least 1 MiB
CMP r5,r6
JMP[GE] @nms_stk_lo
ADD r5,r6,r0
nms_stk_lo:
LA r6,0x800000      ; at most 8 MiB
CMP r5,r6
JMP[LE] @nms_stk_hi
ADD r5,r6,r0
nms_stk_hi:
SHR r5,r5,2
SHL r5,r5,2
SUB r4,r4,r5        ; heap ceiling = payload - stack
SHR r4,r4,3
SHL r4,r4,3
LA r6,#C_HEAP
CMP r4,r6
JMP[GE] @nms_heap
ADD r4,r6,r0
nms_heap:
ST r4,r0,#W_HEAP_END
ST r4,r0,#W_C_STACK
SHL r5,r3,2
ST r5,r0,#W_C_STACK_END
SUB r14,r14,r13
LD r15,r14,0
RET

ncc_run:
ST r14,r0,#W_PSAVE2
LA r14,#NCC_PS
ST r15,r14,0
ADD r14,r14,r13
CALL @ncc_mem_setup
ST r0,r0,#W_SNOUT
ST r0,r0,#W_SNPOS
; stdout fd 1 / stderr fd 2 are for the NANIX process console.  A GUI cart
; installs ncc_out (gui_c_out) and must keep the legacy Terminal path even
; when the same image also links nixfd, so fd routing is enabled only when
; no ncc_out hook is active.
LA r2,@ncc_fd
ST r0,r2,0
LA r2,@ncc_out
LD r1,r2,0
CMP r1,r0
JMP[NE] @nrun_fd_done
MOVI r1,2
LA r2,@ncc_fd
ST r1,r2,0
nrun_fd_done:
; fresh C heap for this run: discard compiler-side allocations and start
; with one free block spanning C_HEAP..C_HEAP_END
ST r0,r0,#W_HEAP_INIT
ST r0,r0,#W_FREELIST
ST r0,r0,#W_HEAP_LIMIT
LA r1,#NCC_ESB
ST r1,r0,#R_SP
ST r0,r0,#W_IRYSTOP
ST r0,r0,#W_ALARM
ST r0,r0,#W_ATEXIT_RUN
ST r0,r0,#W_ATEXIT_N
LA r1,0xFFFFFFFF
ST r1,r0,#W_EXITCODE
LD r1,r0,#W_C_STACK
ST r1,r0,#R_FP
LA r1,#NCC_IRB
ST r1,r0,#R_IP
LD r2,r0,#W_C_STACK
SHR r2,r2,2
ADDI r2,r2,3
ST r0,r2,0
ADDI r2,r2,-3
ST r0,r2,0
CALL @ncc_ir_loop
; The compiler tail is CALL main; HALT, so a normal fall-through leaves
; main's return value on top of the expression stack. exit()/_Exit()/abort()
; record their own status before halting. Capture the status only here, after
; the outermost loop; nested callback loops (qsort/bsearch/atexit) must not
; consume their return values from the expression stack.
LD r1,r0,#W_EXITCODE
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[NE] @nrun_status_done
LD r1,r0,#R_SP
LA r2,#NCC_ESB
CMP r1,r2
JMP[LE] @nrun_status_zero
SUB r1,r1,r13
ST r1,r0,#R_SP
LD r2,r1,0
ST r2,r0,#W_EXITCODE
JMP @nrun_status_done
nrun_status_zero:
ST r0,r0,#W_EXITCODE
nrun_status_done:
LD r1,r0,#W_EXITCODE
LA r2,@ncc_fd
ST r0,r2,0
SUB r14,r14,r13
LD r15,r14,0
LD r14,r0,#W_PSAVE2
RET

; ------------------------------------------------------------------ output
; Every character the compiler/runtime prints goes through ncc_putc.
; ncc_fd = 0 -> the classic ncc_out path (Terminal hook, or COM1 when the
; hook is 0).  ncc_fd = 1/2/3 -> that stdio handle, which stdio maps to the
; NANIX descriptor 0/1/2 and falls back to this same classic path when the
; fd layer is absent.  Compiler diagnostics run with ncc_fd = 0; ncc_run
; selects handle 2 (stdout) so printf/puts/putchar reach fd 1.
ncc_putc:
LD r2,r0,#W_SNOUT
CMP r2,r0
JMP[NE] @npc_buf
LA r2,@ncc_fd
LD r2,r2,0
CMP r2,r0
JMP[NE] @npc_fd
ncc_putc_base:
LD r2,r0,#W_SNOUT
CMP r2,r0
JMP[NE] @npc_buf
LA r2,@ncc_out
LD r2,r2,0
CMP r2,r0
JMP[EQ] @npc_serial
ST r15,r14,0
ADD r14,r14,r13
CALLR r2
SUB r14,r14,r13
LD r15,r14,0
RET
npc_fd:
; ncc_putc's historical contract preserves r2..r12 across a character
; (putdec/ni_printf keep counters there).  stdio and nfd_write are ordinary
; NaN16 routines, so save the full caller set here.
ST r15,r14,0
ADDI r14,r14,15
ST r1,r14,-14
ST r2,r14,-12
ST r3,r14,-11
ST r4,r14,-10
ST r5,r14,-9
ST r6,r14,-8
ST r7,r14,-7
ST r8,r14,-6
ST r9,r14,-5
ST r10,r14,-4
ST r11,r14,-3
ST r12,r14,-2
LD r2,r14,-14
LA r1,@ncc_fd
LD r1,r1,0
CALL @st_fd_putc
LD r2,r14,-12
LD r3,r14,-11
LD r4,r14,-10
LD r5,r14,-9
LD r6,r14,-8
LD r7,r14,-7
LD r8,r14,-6
LD r9,r14,-5
LD r10,r14,-4
LD r11,r14,-3
LD r12,r14,-2
LD r1,r14,-14
ADDI r14,r14,-15
LD r15,r14,0
RET
npc_buf:
ST r2,r0,#W_SNREG1
ST r3,r0,#W_SNREG2
ST r4,r0,#W_SNREG3
LD r3,r0,#W_SNPOS
LD r4,r0,#W_SNLIM
CMP r3,r4
JMP[GE] @npc_buf_skip
ADD r2,r2,r3
STB r1,r2,0
npc_buf_skip:
ADD r3,r3,r13
ST r3,r0,#W_SNPOS
LD r2,r0,#W_SNREG1
LD r3,r0,#W_SNREG2
LD r4,r0,#W_SNREG3
RET
npc_serial:
ST r15,r14,0
ADD r14,r14,r13
LA r2,@bare_table
LD r2,r2,1
CALLR r2
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ fatal errors
; ncc_err: r1=code. Prints !Cxxxx@yyyy and halts.
ncc_err:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ERRCODE
MOVI r1,33
CALL @ncc_putc
MOVI r1,67
CALL @ncc_putc
LD r5,r0,#W_ERRCODE
CALL @puthex4
MOVI r1,64
CALL @ncc_putc
LD r5,r0,#L_LINE
CALL @puthex4
MOVI r1,91
CALL @ncc_putc
LD r5,r0,#W_TKA
CALL @puthex8
MOVI r1,58
CALL @ncc_putc
LD r5,r0,#W_TKA+1
CALL @puthex8
MOVI r1,58
CALL @ncc_putc
LD r5,r0,#W_TKA+2
CALL @puthex8
MOVI r1,93
CALL @ncc_putc
MOVI r1,10
CALL @ncc_putc
HALT

; puthex4: r5 = value -> 4 uppercase hex digits
puthex4:
MOVI r6,4
SHL r5,r5,16
JMP @puthexn
; puthex8: r5 = value -> 8 uppercase hex digits
puthex8:
MOVI r6,8
puthexn:
ST r15,r14,0
ADD r14,r14,r13
phn_l:
SHR r1,r5,28
CALL @puthex1
SHL r5,r5,4
SUB r6,r6,r13
CMP r6,r0
JMP[NE] @phn_l
SUB r14,r14,r13
LD r15,r14,0
RET
puthex1:
ST r15,r14,0
ADD r14,r14,r13
MOVI r2,10
CMP r1,r2
JMP[LT] @phx_d
ADDI r1,r1,55
CALL @ncc_putc
JMP @phx_e
phx_d:
ADDI r1,r1,48
CALL @ncc_putc
phx_e:
SUB r14,r14,r13
LD r15,r14,0
RET
puthex1l:
ST r15,r14,0
ADD r14,r14,r13
MOVI r2,10
CMP r1,r2
JMP[LT] @phxl_d
ADDI r1,r1,87
CALL @ncc_putc
JMP @phxl_e
phxl_d:
ADDI r1,r1,48
CALL @ncc_putc
phxl_e:
SUB r14,r14,r13
LD r15,r14,0
RET

; putdec: r5 = signed value, prints decimal without newline.
putdec:
ST r15,r14,0
ADD r14,r14,r13
CMPS r5,r0
JMP[GE] @pd_pos
MOVI r1,45
CALL @ncc_putc
SUB r5,r0,r5
pd_pos:
CMPS r5,r0
JMP[NE] @pd_nz
MOVI r1,48
CALL @ncc_putc
JMP @pd_done
pd_nz:
MOVI r6,0
pd_l:
MOVI r7,10
DIVU r8,r5,r7
MUL r9,r8,r7
SUB r9,r5,r9
LA r10,#W_DECBUF
ADD r10,r10,r6
ST r9,r10,0
ADD r6,r6,r13
ADD r5,r8,r0
CMP r5,r0
JMP[NE] @pd_l
pd_r:
SUB r6,r6,r13
LA r10,#W_DECBUF
ADD r10,r10,r6
LD r1,r10,0
ADDI r1,r1,48
CALL @ncc_putc
CMP r6,r0
JMP[NE] @pd_r
pd_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; ================================================================== TYPES
ncc_types_init:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,16
ST r1,r0,#W_TYPEN
; 1 void
MOVI r1,1
MOVI r2,#TY_VOID
MOVI r3,0
MOVI r4,1
MOVI r5,0
MOVI r6,0
CALL @ty_set
; 2 char, 3 uchar
MOVI r1,2
MOVI r2,#TY_INT
MOVI r3,1
MOVI r4,1
MOVI r5,1
MOVI r6,0
CALL @ty_set
MOVI r1,3
MOVI r2,#TY_INT
MOVI r3,1
MOVI r4,1
MOVI r5,0
MOVI r6,0
CALL @ty_set
; 4 short, 5 ushort
MOVI r1,4
MOVI r2,#TY_INT
MOVI r3,2
MOVI r4,2
MOVI r5,1
MOVI r6,0
CALL @ty_set
MOVI r1,5
MOVI r2,#TY_INT
MOVI r3,2
MOVI r4,2
MOVI r5,0
MOVI r6,0
CALL @ty_set
; 6 int, 7 uint
MOVI r1,6
MOVI r2,#TY_INT
MOVI r3,4
MOVI r4,4
MOVI r5,1
MOVI r6,0
CALL @ty_set
MOVI r1,7
MOVI r2,#TY_INT
MOVI r3,4
MOVI r4,4
MOVI r5,0
MOVI r6,0
CALL @ty_set
; 12 _Bool
MOVI r1,12
MOVI r2,#TY_BOOL
MOVI r3,1
MOVI r4,1
MOVI r5,0
MOVI r6,0
CALL @ty_set
; 8 long, 9 ulong
MOVI r1,8
MOVI r2,#TY_INT
MOVI r3,4
MOVI r4,4
MOVI r5,1
MOVI r6,0
CALL @ty_set
MOVI r1,9
MOVI r2,#TY_INT
MOVI r3,4
MOVI r4,4
MOVI r5,0
MOVI r6,0
CALL @ty_set
; 15 std::type_info token (modeled as a four-byte integer token)
MOVI r1,15
MOVI r2,#TY_INT
MOVI r3,4
MOVI r4,4
MOVI r5,0
MOVI r6,0
CALL @ty_set
; 10 float, 11 double.  ABI64 phase 2: double is an 8-byte, 8-aligned
; object holding a binary64 pair (low at offset 0, high at offset 4).
MOVI r1,10
MOVI r2,#TY_FLOAT
MOVI r3,4
MOVI r4,4
MOVI r5,1
MOVI r6,0
CALL @ty_set
MOVI r1,11
MOVI r2,#TY_DOUBLE
MOVI r3,8
MOVI r4,8
MOVI r5,1
MOVI r6,0
CALL @ty_set
; 13 long long, 14 unsigned long long
MOVI r1,13
MOVI r2,#TY_LL
MOVI r3,8
MOVI r4,8
MOVI r5,1
MOVI r6,0
CALL @ty_set
MOVI r1,14
MOVI r2,#TY_LL
MOVI r3,8
MOVI r4,8
MOVI r5,0
MOVI r6,0
CALL @ty_set
SUB r14,r14,r13
LD r15,r14,0
RET
; ty_set: r1=id r2=kind r3=size r4=align r5=sign r6=base
ty_set:
SHL r1,r1,3
LA r7,#NCC_TYPEB
ADD r1,r1,r7
ST r2,r1,#TY_KIND
ST r3,r1,#TY_SIZE
ST r4,r1,#TY_ALIGN
ST r6,r1,#TY_BASE
ST r0,r1,#TY_COUNT
ST r0,r1,#TY_MEM
ST r0,r1,#TY_NMEM
ST r5,r1,#TY_SIGN
RET

ty_addr:
SHL r1,r1,3
LA r2,#NCC_TYPEB
ADD r1,r1,r2
RET
ty_size:
SHL r1,r1,3
LA r2,#NCC_TYPEB
ADD r1,r1,r2
LD r1,r1,#TY_SIZE
RET
ty_align:
SHL r1,r1,3
LA r2,#NCC_TYPEB
ADD r1,r1,r2
LD r1,r1,#TY_ALIGN
RET
ty_kind:
SHL r1,r1,3
LA r2,#NCC_TYPEB
ADD r1,r1,r2
LD r1,r1,#TY_KIND
RET
ty_base:
SHL r1,r1,3
LA r2,#NCC_TYPEB
ADD r1,r1,r2
LD r1,r1,#TY_BASE
RET
ty_count:
SHL r1,r1,3
LA r2,#NCC_TYPEB
ADD r1,r1,r2
LD r1,r1,#TY_COUNT
RET
ty_sign:
SHL r1,r1,3
LA r2,#NCC_TYPEB
ADD r1,r1,r2
LD r1,r1,#TY_SIGN
RET

; ty_new: allocate from W_TY_* fields, returns id
ty_new:
LD r1,r0,#W_TYPEN
LA r2,#NCC_TYPEMAX
CMP r1,r2
JMP[LT] @tyn_room
MOVI r1,60
JMP @ncc_err
tyn_room:
SHL r2,r1,3
LA r3,#NCC_TYPEB
ADD r3,r3,r2
LD r4,r0,#W_TY_KIND
ST r4,r3,#TY_KIND
LD r4,r0,#W_TY_SIZE
ST r4,r3,#TY_SIZE
LD r4,r0,#W_TY_ALIGN
ST r4,r3,#TY_ALIGN
LD r4,r0,#W_TY_BASE
ST r4,r3,#TY_BASE
LD r4,r0,#W_TY_COUNT
ST r4,r3,#TY_COUNT
LD r4,r0,#W_TY_MEM
ST r4,r3,#TY_MEM
LD r4,r0,#W_TY_NMEM
ST r4,r3,#TY_NMEM
LD r4,r0,#W_TY_SIGN
ST r4,r3,#TY_SIGN
ADD r1,r1,r13
ST r1,r0,#W_TYPEN
SUB r1,r1,r13
RET

; ty_ptr: r1=base -> pointer type id
ty_ptr:
MOVI r2,0
JMP @ty_ptr_q
ty_ptr_const:
MOVI r2,2
ty_ptr_q:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
ST r2,r0,#W_PTR_SIGN
MOVI r2,16
pty_l:
LD r3,r0,#W_TYPEN
CMP r2,r3
JMP[GE] @pty_new
SHL r3,r2,3
LA r4,#NCC_TYPEB
ADD r3,r3,r4
LD r4,r3,#TY_KIND
MOVI r5,#TY_PTR
CMP r4,r5
JMP[NE] @pty_next
LD r4,r3,#TY_BASE
LD r5,r0,#W_TY_TMP
CMP r4,r5
JMP[NE] @pty_next
LD r4,r3,#TY_SIGN
LD r5,r0,#W_PTR_SIGN
CMP r4,r5
JMP[NE] @pty_next
ADD r1,r2,r0
JMP @pty_d
pty_next:
ADD r2,r2,r13
JMP @pty_l
pty_new:
MOVI r1,#TY_PTR
ST r1,r0,#W_TY_KIND
MOVI r1,8
ST r1,r0,#W_TY_SIZE
ST r1,r0,#W_TY_ALIGN
LD r1,r0,#W_TY_TMP
ST r1,r0,#W_TY_BASE
ST r0,r0,#W_TY_COUNT
ST r0,r0,#W_TY_MEM
ST r0,r0,#W_TY_NMEM
LD r1,r0,#W_PTR_SIGN
ST r1,r0,#W_TY_SIGN
CALL @ty_new
pty_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_ptr_is_const: r1=type -> 1 when pointer points to a const-qualified type
ty_ptr_is_const:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @tpic_no
LD r1,r0,#W_TY_TMP
CALL @ty_sign
MOVI r2,2
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @tpic_no
MOVI r1,1
JMP @tpic_d
tpic_no:
MOVI r1,0
tpic_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ptr_const_check: r1=target type, r2=source type -> 0 when an implicit
; conversion would drop const or illegally add const at a deeper pointer
; layer (deeper const addition requires const at every outer pointer layer).
ptr_const_check:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
MOVI r3,1
ST r3,r14,0
ADD r14,r14,r13
; member-function-pointer conversions require matching const qualification
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[NE] @pcl_ptr_start
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[NE] @pcl_ptr_start
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_count
CALL @ty_func_is_const
ST r1,r0,#W_TY_TMP
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_count
CALL @ty_func_is_const
LD r2,r0,#W_TY_TMP
CMP r1,r2
JMP[NE] @pcl_no
JMP @pcl_yes
pcl_ptr_start:
pcl_l:
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pcl_yes
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pcl_yes
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_sign
MOVI r2,2
BOOL.8 r1,r1,r2
ST r1,r0,#W_TY_TMP
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_sign
MOVI r2,2
BOOL.8 r1,r1,r2
ST r1,r0,#W_TY_COUNT
LD r1,r0,#W_TY_TMP
CMP r1,r0
JMP[NE] @pcl_tconst
; target layer non-const: reject const source
LD r1,r0,#W_TY_COUNT
CMP r1,r0
JMP[NE] @pcl_no
JMP @pcl_next
pcl_tconst:
; target layer const: source non-const adds const
LD r1,r0,#W_TY_COUNT
CMP r1,r0
JMP[NE] @pcl_next
; adding const at depth 0 is always allowed; at deeper layers require all
; outer target pointer layers to be const
ADDI r3,r14,-2
LD r1,r3,0
CMP r1,r0
JMP[EQ] @pcl_next
ADDI r3,r14,-1
LD r1,r3,0
CMP r1,r0
JMP[EQ] @pcl_no
pcl_next:
; outer_all &= target_const
LD r1,r0,#W_TY_TMP
CMP r1,r0
JMP[NE] @pcl_outer_ok
ADDI r3,r14,-1
ST r0,r3,0
pcl_outer_ok:
ADDI r3,r14,-2
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-4
ST r1,r3,0
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-3
ST r1,r3,0
JMP @pcl_l
pcl_yes:
MOVI r1,1
JMP @pcl_d
pcl_no:
MOVI r1,0
pcl_d:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_ref: r1=base -> non-const lvalue reference type id
; TY_SIGN bits on TY_REF: 1 = rvalue reference, 2 = const referent
ty_ref:
MOVI r2,0
JMP @ty_ref_q
ty_rref:
MOVI r2,1
JMP @ty_ref_q
ty_cref:
MOVI r2,2
JMP @ty_ref_q
ty_crref:
MOVI r2,3
ty_ref_q:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
ST r2,r0,#W_REF_SIGN
MOVI r2,16
tyrq_l:
LD r3,r0,#W_TYPEN
CMP r2,r3
JMP[GE] @tyrq_new
SHL r3,r2,3
LA r4,#NCC_TYPEB
ADD r3,r3,r4
LD r4,r3,#TY_KIND
MOVI r5,#TY_REF
CMP r4,r5
JMP[NE] @tyrq_next
LD r4,r3,#TY_SIGN
LD r5,r0,#W_REF_SIGN
CMP r4,r5
JMP[NE] @tyrq_next
LD r4,r3,#TY_BASE
LD r5,r0,#W_TY_TMP
CMP r4,r5
JMP[NE] @tyrq_next
ADD r1,r2,r0
JMP @tyrq_d
tyrq_next:
ADD r2,r2,r13
JMP @tyrq_l
tyrq_new:
MOVI r1,#TY_REF
ST r1,r0,#W_TY_KIND
MOVI r1,8
ST r1,r0,#W_TY_SIZE
ST r1,r0,#W_TY_ALIGN
LD r1,r0,#W_TY_TMP
ST r1,r0,#W_TY_BASE
ST r0,r0,#W_TY_COUNT
ST r0,r0,#W_TY_MEM
ST r0,r0,#W_TY_NMEM
LD r1,r0,#W_REF_SIGN
ST r1,r0,#W_TY_SIGN
CALL @ty_new
tyrq_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_is_rref: r1=type -> 1 if TY_REF with rvalue-reference sign flag
ty_is_rref:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tir_no
LD r1,r0,#W_TY_TMP
CALL @ty_sign
MOVI r2,1
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @tir_no
MOVI r1,1
JMP @tir_d
tir_no:
MOVI r1,0
tir_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; expr_is_rvalue: -> r1=1 if current class expression has rvalue/xvalue
; category (flagged by expression producers or an xvalue reference type)
expr_is_rvalue:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_RVAL
CMP r1,r0
JMP[NE] @eir_yes
LD r1,r0,#W_ETYPE
CALL @ty_is_rref
JMP @eir_d
eir_yes:
MOVI r1,1
eir_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_is_cref: r1=type -> 1 when TY_REF is a const-qualified reference
ty_is_cref:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tic_no
LD r1,r0,#W_TY_TMP
CALL @ty_sign
MOVI r2,2
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @tic_no
MOVI r1,1
JMP @tic_d
tic_no:
MOVI r1,0
tic_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_is_nonconst_lref: r1=type -> 1 for a plain non-const T& reference
ty_is_nonconst_lref:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tinl_no
LD r1,r0,#W_TY_TMP
CALL @ty_sign
CMP r1,r0
JMP[NE] @tinl_no
MOVI r1,1
JMP @tinl_d
tinl_no:
MOVI r1,0
tinl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_ref_temp_ok: r1=type -> 1 when the reference type may bind a temporary
; (const lvalue references and rvalue references; plain non-const T& cannot)
ty_ref_temp_ok:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @trt_no
LD r1,r0,#W_TY_TMP
CALL @ty_sign
CMP r1,r0
JMP[EQ] @trt_no
MOVI r1,1
JMP @trt_d
trt_no:
MOVI r1,0
trt_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_arg_encode: r1=arg type -> type with bit 30 category-present and bit 31
; set for rvalue-ranked arguments (decoded by ty_match_score and typed lookup)
ty_arg_encode:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
LA r3,0x40000000
BOOL.14 r1,r1,r3
LD r2,r0,#W_ARG_RVAL
CMP r2,r0
JMP[EQ] @tae_lval
LA r3,0x80000000
BOOL.14 r1,r1,r3
JMP @tae_d
tae_lval:
LD r2,r0,#W_LCONST
CMP r2,r0
JMP[EQ] @tae_d
LA r3,0x20000000
BOOL.14 r1,r1,r3
tae_d:
ADDI r3,r14,-1
LD r3,r3,0
ADDI r2,r14,-2
LD r2,r2,0
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; ref_lvalue_bind_ok: r1=target reference type -> 1 when the current lvalue
; expression may bind without conversion (rvalue-reference targets require an
; xvalue/rvalue expression; non-const lvalue references reject xvalues and
; const-reference expressions)
ref_lvalue_bind_ok:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_REF_TMP
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @rlb_yes
LD r1,r0,#W_REF_TMP
CALL @ty_is_rref
CMP r1,r0
JMP[EQ] @rlb_lref
CALL @expr_is_rvalue
CMP r1,r0
JMP[NE] @rlb_yes
JMP @rlb_no
rlb_lref:
LD r1,r0,#W_REF_TMP
CALL @ty_is_cref
CMP r1,r0
JMP[NE] @rlb_yes
CALL @expr_is_rvalue
CMP r1,r0
JMP[NE] @rlb_no
LD r1,r0,#W_LCONST
CMP r1,r0
JMP[NE] @rlb_no
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @rlb_yes
LD r1,r0,#W_ETYPE
CALL @ty_is_rref
CMP r1,r0
JMP[NE] @rlb_no
LD r1,r0,#W_ETYPE
CALL @ty_is_cref
CMP r1,r0
JMP[NE] @rlb_no
JMP @rlb_yes
rlb_yes:
MOVI r1,1
JMP @rlb_d
rlb_no:
MOVI r1,0
rlb_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_memptr: r1=member type, r2=class type -> data member pointer type
; (internal representation: 4-byte member byte offset; TY_BASE=member type,
; TY_COUNT=class type)
ty_memptr:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MP_MEMTY
ST r2,r0,#W_MP_CLS
MOVI r2,16
tym_l:
LD r3,r0,#W_TYPEN
CMP r2,r3
JMP[GE] @tym_new
SHL r3,r2,3
LA r4,#NCC_TYPEB
ADD r3,r3,r4
LD r4,r3,#TY_KIND
MOVI r5,#TY_MEMPTR
CMP r4,r5
JMP[NE] @tym_next
LD r4,r3,#TY_BASE
LD r5,r0,#W_MP_MEMTY
CMP r4,r5
JMP[NE] @tym_next
LD r4,r3,#TY_COUNT
LD r5,r0,#W_MP_CLS
CMP r4,r5
JMP[NE] @tym_next
ADD r1,r2,r0
JMP @tym_d
tym_next:
ADD r2,r2,r13
JMP @tym_l
tym_new:
MOVI r1,#TY_MEMPTR
ST r1,r0,#W_TY_KIND
MOVI r1,4
ST r1,r0,#W_TY_SIZE
ST r1,r0,#W_TY_ALIGN
LD r1,r0,#W_MP_MEMTY
ST r1,r0,#W_TY_BASE
LD r1,r0,#W_MP_CLS
ST r1,r0,#W_TY_COUNT
ST r0,r0,#W_TY_MEM
ST r0,r0,#W_TY_NMEM
ST r0,r0,#W_TY_SIGN
CALL @ty_new
tym_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_mfunc: r1=class type, r2=function type -> member function pointer type
; (4-byte method symbol index; TY_BASE=class type, TY_COUNT=function type)
ty_mfunc:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MF_CLS
ST r2,r0,#W_MF_FTYPE
MOVI r2,16
tymf_l:
LD r3,r0,#W_TYPEN
CMP r2,r3
JMP[GE] @tymf_new
SHL r3,r2,3
LA r4,#NCC_TYPEB
ADD r3,r3,r4
LD r4,r3,#TY_KIND
MOVI r5,#TY_MFUNC
CMP r4,r5
JMP[NE] @tymf_next
LD r4,r3,#TY_BASE
LD r5,r0,#W_MF_CLS
CMP r4,r5
JMP[NE] @tymf_next
LD r4,r3,#TY_COUNT
LD r5,r0,#W_MF_FTYPE
CMP r4,r5
JMP[NE] @tymf_next
ADD r1,r2,r0
JMP @tymf_d
tymf_next:
ADD r2,r2,r13
JMP @tymf_l
tymf_new:
MOVI r1,#TY_MFUNC
ST r1,r0,#W_TY_KIND
MOVI r1,4
ST r1,r0,#W_TY_SIZE
ST r1,r0,#W_TY_ALIGN
LD r1,r0,#W_MF_CLS
ST r1,r0,#W_TY_BASE
LD r1,r0,#W_MF_FTYPE
ST r1,r0,#W_TY_COUNT
ST r0,r0,#W_TY_MEM
ST r0,r0,#W_TY_NMEM
ST r0,r0,#W_TY_SIGN
CALL @ty_new
tymf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_func_from_sym: r1=non-member function symbol index -> r1=TY_FUNC type
; carrying its return type and explicit parameter types from SY_ARG.
ty_func_from_sym:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MF_SYM
CALL @sym_entry
LD r2,r1,#SY_NP
ST r2,r0,#W_MF_N
LD r2,r1,#SY_ARG
ST r2,r0,#W_MF_ARG
LD r1,r1,#SY_TYPE
ST r1,r0,#W_MF_RET
ST r0,r0,#W_MF_I
tffs_l:
LD r1,r0,#W_MF_I
LD r2,r0,#W_MF_N
CMP r1,r2
JMP[GE] @tffs_done
SHL r2,r1,1
ADDI r2,r2,1
LD r3,r0,#W_MF_ARG
ADD r3,r3,r2
LD r3,r3,0
LA r4,#NCC_MFARGS
ADD r4,r4,r1
ST r3,r4,0
LD r1,r0,#W_MF_I
ADD r1,r1,r13
ST r1,r0,#W_MF_I
JMP @tffs_l
tffs_done:
LD r1,r0,#W_MF_RET
LD r2,r0,#W_MF_N
CALL @ty_func
ST r1,r0,#W_MF_FTYPE
LA r2,#NCC_MFARGS
LD r3,r0,#W_MF_N
CALL @ty_func_set_params
LD r1,r0,#W_MF_FTYPE
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_func_from_method: r1=method symbol index -> r1=TY_FUNC type for its
; explicit parameters (skipping the hidden this parameter for non-static
; methods; static methods have no hidden this slot)
ty_func_from_method:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MF_SYM
CALL @sym_entry
; remember const qualification before checking staticness
LD r2,r1,#SY_USED
LA r3,0x01000000
BOOL.8 r2,r2,r3
ST r2,r0,#W_MF_CONST
LD r2,r1,#SY_USED
LA r3,0x40000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @tffm_static
LD r2,r1,#SY_NP
SUB r2,r2,r13
ST r2,r0,#W_MF_N
MOVI r2,1
ST r2,r0,#W_MFT_BASE
JMP @tffm_ready
tffm_static:
ST r0,r0,#W_MF_CONST
LD r2,r1,#SY_NP
ST r2,r0,#W_MF_N
ST r0,r0,#W_MFT_BASE
tffm_ready:
LD r2,r1,#SY_ARG
ST r2,r0,#W_MF_ARG
LD r1,r1,#SY_TYPE
ST r1,r0,#W_MF_RET
ST r0,r0,#W_MF_I
tffm_l:
LD r1,r0,#W_MF_I
LD r2,r0,#W_MF_N
CMP r1,r2
JMP[GE] @tffm_done
LD r2,r0,#W_MFT_BASE
ADD r2,r2,r1
SHL r2,r2,1
ADDI r2,r2,1
LD r3,r0,#W_MF_ARG
ADD r3,r3,r2
LD r3,r3,0
LA r4,#NCC_MFARGS
ADD r4,r4,r1
ST r3,r4,0
LD r1,r0,#W_MF_I
ADD r1,r1,r13
ST r1,r0,#W_MF_I
JMP @tffm_l
tffm_done:
LD r1,r0,#W_MF_RET
LD r2,r0,#W_MF_N
CALL @ty_func
ST r1,r0,#W_MF_FTYPE
LA r2,#NCC_MFARGS
LD r3,r0,#W_MF_N
CALL @ty_func_set_params
LD r1,r0,#W_MF_CONST
CMP r1,r0
JMP[EQ] @tffm_noconst
LD r1,r0,#W_MF_FTYPE
MOVI r2,1
CALL @ty_func_set_const
ST r1,r0,#W_MF_FTYPE
tffm_noconst:
LD r1,r0,#W_MF_FTYPE
SUB r14,r14,r13
LD r15,r14,0
RET

; expect_set: r1=expected target type (0 clears).  Pushes the previous
; expected type on the static context stack so nested declarations/calls can
; provide context for &Class::overloaded_method resolution.
expect_set:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_EXPECT_N
MOVI r3,64
CMP r2,r3
JMP[LT] @exs_room
MOVI r1,27
CALL @p_err
exs_room:
LA r4,#NCC_EXPCTX
ADD r4,r4,r2
LD r3,r0,#W_EXPECT_TY
ST r3,r4,0
ADD r2,r2,r13
ST r2,r0,#W_EXPECT_N
ST r1,r0,#W_EXPECT_TY
SUB r14,r14,r13
LD r15,r14,0
RET

; expect_leave: restore the previous expected-type context.
expect_leave:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EXPECT_N
CMP r1,r0
JMP[NE] @exl_go
ST r0,r0,#W_EXPECT_TY
JMP @exl_d
exl_go:
SUB r1,r1,r13
ST r1,r0,#W_EXPECT_N
LA r4,#NCC_EXPCTX
ADD r4,r4,r1
LD r2,r4,0
ST r2,r0,#W_EXPECT_TY
exl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; call_arg_expected: current call argument's declared parameter type, or 0
; when unknown/variadic.  Handles direct calls (W_CALLSYM) and indirect
; function/member-function-pointer calls (W_CALLFTYPE).
call_arg_expected:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CALLSYM
CMP r1,r0
JMP[EQ] @cae_fp
CALL @sym_entry
LD r3,r1,#SY_OFF
CMP r3,r0
JMP[NE] @cae_none
LD r2,r1,#SY_ARG
CMP r2,r0
JMP[EQ] @cae_none
LD r3,r1,#SY_NP
MOVI r5,0xFFFF
CMP r3,r5
JMP[NE] @cae_np
LD r3,r1,#SY_NL
cae_np:
LD r4,r0,#W_ARGIDX
CMP r4,r3
JMP[GE] @cae_none
SHL r4,r4,1
ADD r2,r2,r4
LD r1,r2,1
JMP @cae_d
cae_fp:
LD r1,r0,#W_CALLFTYPE
CMP r1,r0
JMP[EQ] @cae_none
SHL r2,r1,3
LA r3,#NCC_TYPEB
ADD r2,r2,r3
LD r3,r2,#TY_NMEM
LD r4,r0,#W_ARGIDX
CMP r4,r3
JMP[GE] @cae_none
LD r2,r2,#TY_MEM
ADD r2,r2,r4
LD r1,r2,0
JMP @cae_d
cae_none:
MOVI r1,0
cae_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; method_sig_match: r1=method symbol index, r2=target function type ->
; r1=1 when the method return type and explicit parameter types match.
method_sig_match:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,#W_MSG_FT
CALL @sym_entry
ST r1,r0,#W_MSG_ENT
; const qualification must match expected function type
LD r1,r0,#W_MSG_FT
CALL @ty_func_is_const
ST r1,r0,#W_MSG_FC
LD r2,r0,#W_MSG_ENT
LD r2,r2,#SY_USED
LA r3,0x01000000
BOOL.8 r2,r2,r3
CMP r2,r0
MOVI r3,0
MOVI[NE] r3,1
LD r4,r0,#W_MSG_FC
CMP r3,r4
JMP[NE] @msg_fail
; return type match (unless caller is checking covariant returns separately)
LD r2,r0,#W_MSG_SKIPRET
CMP r2,r0
JMP[NE] @msg_ret_ok
LD r1,r0,#W_MSG_FT
CALL @ty_base
LD r2,r0,#W_MSG_ENT
LD r2,r2,#SY_TYPE
CMP r1,r2
JMP[NE] @msg_fail
msg_ret_ok:
; hidden this slot: non-static methods have one
LD r2,r0,#W_MSG_ENT
LD r2,r2,#SY_USED
LA r3,0x40000000
BOOL.8 r2,r2,r3
CMP r2,r0
MOVI r3,0
MOVI[NE] r3,1
; static (r2 != 0) -> has_this=0; non-static (r2==0) -> has_this=1
MOVI r4,1
CMP r2,r0
JMP[EQ] @msg_have_this
MOVI r4,0
msg_have_this:
ST r4,r0,#W_MSG_HASTHIS
LD r2,r0,#W_MSG_ENT
LD r3,r2,#SY_NP
SUB r3,r3,r4
ST r3,r0,#W_MSG_N
LD r1,r0,#W_MSG_FT
CALL @ty_count
LD r2,r0,#W_MSG_N
CMP r1,r2
JMP[NE] @msg_fail
; target param type array
LD r1,r0,#W_MSG_FT
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_MSG_TMEM
LD r2,r0,#W_MSG_ENT
LD r2,r2,#SY_ARG
ST r2,r0,#W_MSG_PARS
ST r0,r0,#W_MSG_I
msg_l:
LD r1,r0,#W_MSG_I
LD r2,r0,#W_MSG_N
CMP r1,r2
JMP[GE] @msg_ok
LD r3,r0,#W_MSG_TMEM
ADD r3,r3,r1
LD r4,r3,0
LD r2,r0,#W_MSG_HASTHIS
ADD r1,r1,r2
SHL r1,r1,1
ADDI r1,r1,1
LD r3,r0,#W_MSG_PARS
ADD r3,r3,r1
LD r5,r3,0
CMP r4,r5
JMP[NE] @msg_fail
LD r1,r0,#W_MSG_I
ADD r1,r1,r13
ST r1,r0,#W_MSG_I
JMP @msg_l
msg_ok:
MOVI r1,1
JMP @msg_d
msg_fail:
MOVI r1,0
msg_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mf_find_addr: r1=class type, r2=expected target type -> r1=method symbol
; index or -1, W_MFT_STATIC = 1 when selected method is static.  Scans the
; single-inheritance chain for the mangled method name; when the expected
; target is a member-function pointer or pointer-to-function, filters by
; staticness and exact method signature.  Enforces method access control.
mf_find_addr:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MFT_CLASS
ST r1,r0,#W_MFT_ORIG
ST r1,r0,#W_MFT_SCAN
ST r2,r0,#W_MFT_EXP
ST r0,r0,#W_MFT_MODE
ST r0,r0,#W_MFT_FTYPE
ST r0,r0,#W_MFT_STATIC
ST r0,r0,#W_MFT_BSTAT
CMP r2,r0
JMP[EQ] @mfa_scan_start
LD r1,r0,#W_MFT_EXP
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[EQ] @mfa_mode_mfunc
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @mfa_mode_ptr
JMP @mfa_scan_start
mfa_mode_mfunc:
MOVI r1,1
ST r1,r0,#W_MFT_MODE
LD r1,r0,#W_MFT_EXP
CALL @ty_count
ST r1,r0,#W_MFT_FTYPE
JMP @mfa_scan_start
mfa_mode_ptr:
LD r1,r0,#W_MFT_EXP
CALL @ty_base
ST r1,r0,#W_MFT_FTYPE
CALL @ty_kind
MOVI r2,#TY_FUNC
CMP r1,r2
JMP[NE] @mfa_mode_none
MOVI r1,2
ST r1,r0,#W_MFT_MODE
JMP @mfa_scan_start
mfa_mode_none:
ST r0,r0,#W_MFT_FTYPE
mfa_scan_start:
LD r1,r0,#W_MFT_SCAN
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @mfa_fail
LD r1,r0,#W_MFT_SCAN
LA r2,#W_TKA+#TK_TEXT
LD r3,r0,#W_TKA+#TK_LEN
CALL @mangle_to_buf
CALL @mtok_from_buf
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
ST r1,r0,#W_MFT_BEST
ST r0,r0,#W_MFT_BDEF
ST r0,r0,#W_MFT_BSTAT
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#W_MFT_IDX
mfa_sym_l:
LD r1,r0,#W_MFT_IDX
CMPS r1,r0
JMP[LT] @mfa_after_scan
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
ST r3,r0,#W_MFT_ENT
LD r4,r3,#SY_KIND
MOVI r5,#SK_FUNC
CMP r4,r5
JMP[NE] @mfa_next
LA r4,#NCC_TSAVE
LD r5,r3,#SY_HASH
LD r6,r4,#TK_HASH
CMP r5,r6
JMP[NE] @mfa_next
LD r5,r3,#SY_LEN
LD r6,r4,#TK_LEN
CMP r5,r6
JMP[NE] @mfa_next
ADD r1,r3,r0
LA r2,#NCC_TSAVE+#TK_TEXT
LD r3,r4,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @mfa_next
LD r3,r0,#W_MFT_ENT
LD r4,r3,#SY_USED
LA r5,0x40000000
BOOL.8 r4,r4,r5
CMP r4,r0
MOVI r5,0
MOVI[NE] r5,1
ST r5,r0,#W_MFT_STATIC
LD r1,r0,#W_MFT_MODE
MOVI r2,1
CMP r1,r2
JMP[NE] @mfa_mode2_chk
LD r1,r0,#W_MFT_STATIC
CMP r1,r0
JMP[NE] @mfa_next
JMP @mfa_sig_filter
mfa_mode2_chk:
LD r1,r0,#W_MFT_MODE
MOVI r2,2
CMP r1,r2
JMP[NE] @mfa_take
LD r1,r0,#W_MFT_STATIC
CMP r1,r0
JMP[EQ] @mfa_next
mfa_sig_filter:
LD r1,r0,#W_MFT_IDX
LD r2,r0,#W_MFT_FTYPE
CALL @method_sig_match
CMP r1,r0
JMP[EQ] @mfa_next
mfa_take:
LD r1,r0,#W_MFT_BEST
CMPS r1,r0
JMP[LT] @mfa_take_now
LD r1,r0,#W_MFT_BDEF
CMP r1,r0
JMP[NE] @mfa_next
LD r2,r0,#W_MFT_ENT
LD r2,r2,#SY_ENTRY
CMP r2,r0
JMP[EQ] @mfa_next
mfa_take_now:
LD r1,r0,#W_MFT_IDX
ST r1,r0,#W_MFT_BEST
LD r1,r0,#W_MFT_STATIC
ST r1,r0,#W_MFT_BSTAT
LD r2,r0,#W_MFT_ENT
LD r2,r2,#SY_ENTRY
CMP r2,r0
MOVI r3,0
MOVI[NE] r3,1
ST r3,r0,#W_MFT_BDEF
mfa_next:
LD r1,r0,#W_MFT_IDX
SUB r1,r1,r13
ST r1,r0,#W_MFT_IDX
JMP @mfa_sym_l
mfa_after_scan:
LD r1,r0,#W_MFT_BEST
CMPS r1,r0
JMP[LT] @mfa_try_base
LD r1,r0,#W_MFT_BEST
CALL @sym_entry
LD r3,r1,#SY_CLS
LD r1,r0,#W_MFT_ORIG
LD r2,r0,#W_MFT_SCAN
CALL @effective_member_access
ST r1,r0,#W_EA_PACK
SHR r2,r1,24
CMP r2,r0
JMP[EQ] @mfa_acc_ok
ST r2,r0,#W_EA_LVL
LA r3,0xFFFFFF
BOOL.8 r1,r1,r3
ST r1,r0,#W_EA_OWN
LD r2,r0,#W_CURTHIS
LD r3,r0,#W_EA_OWN
CMP r2,r3
JMP[EQ] @mfa_acc_ok
LD r1,r0,#W_EA_OWN
CALL @friend_allowed
CMP r1,r0
JMP[NE] @mfa_acc_ok
LD r1,r0,#W_EA_LVL
MOVI r2,2
CMP r1,r2
JMP[NE] @mfa_acc_bad
LD r1,r0,#W_CURTHIS
LD r2,r0,#W_EA_OWN
CALL @class_derives_from
CMP r1,r0
JMP[NE] @mfa_acc_ok
mfa_acc_bad:
MOVI r1,88
CALL @p_err
mfa_acc_ok:
LD r1,r0,#W_MFT_BSTAT
ST r1,r0,#W_MFT_STATIC
LD r1,r0,#W_MFT_BEST
JMP @mfa_d
mfa_try_base:
LD r1,r0,#W_MFT_SCAN
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @mfa_fail
LD r1,r0,#W_MFT_SCAN
CALL @ty_base
CMP r1,r0
JMP[EQ] @mfa_fail
ST r1,r0,#W_MFT_SCAN
JMP @mfa_scan_start
mfa_fail:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
mfa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- C++ virtual dispatch metadata helpers -------------------------
; class_scan_virtual: current token is class-body '{'; scan ahead to the
; matching close brace and report whether KW_VIRTUAL appears at body depth 1.
class_scan_virtual:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_lex_save
ST r0,r0,#W_VSCAN_FOUND
MOVI r1,1
ST r1,r0,#W_VSCAN_DEPTH
CALL @p_adv
vcsv_l:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @vcsv_done
LD r1,r0,#W_TKA
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @vcsv_punct
LD r1,r0,#W_TKA+1
MOVI r2,#KW_VIRTUAL
CMP r1,r2
JMP[NE] @vcsv_next
LD r1,r0,#W_VSCAN_DEPTH
MOVI r2,1
CMP r1,r2
JMP[NE] @vcsv_next
MOVI r1,1
ST r1,r0,#W_VSCAN_FOUND
JMP @vcsv_done
vcsv_punct:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @vcsv_next
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @vcsv_chk_rb
LD r1,r0,#W_VSCAN_DEPTH
ADD r1,r1,r13
ST r1,r0,#W_VSCAN_DEPTH
JMP @vcsv_next
vcsv_chk_rb:
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[NE] @vcsv_next
LD r1,r0,#W_VSCAN_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_VSCAN_DEPTH
CMP r1,r0
JMP[EQ] @vcsv_done
vcsv_next:
CALL @p_adv
JMP @vcsv_l
vcsv_done:
CALL @p_lex_restore
LD r1,r0,#W_VSCAN_FOUND
SUB r14,r14,r13
LD r15,r14,0
RET

; virt_entry_find: r1=class type -> r1=vclass record address or 0
virt_entry_find:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_VP_TYPE
ST r0,r0,#W_VP_I
vcls_l:
LD r1,r0,#W_VP_I
LD r2,r0,#W_VCLS_N
CMP r1,r2
JMP[GE] @vcls_none
SHL r2,r1,3
LA r3,#NCC_VCLS
ADD r2,r2,r3
LD r3,r2,0
LD r4,r0,#W_VP_TYPE
CMP r3,r4
JMP[EQ] @vcls_found
LD r1,r0,#W_VP_I
ADD r1,r1,r13
ST r1,r0,#W_VP_I
JMP @vcls_l
vcls_found:
ADD r1,r2,r0
JMP @vcls_d
vcls_none:
MOVI r1,0
vcls_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; virt_is_abstract: r1=class type -> 1 when its vtable has a pure slot
virt_is_abstract:
ST r15,r14,0
ADD r14,r14,r13
CALL @virt_entry_find
CMP r1,r0
JMP[NE] @va_found
MOVI r1,0
JMP @va_d
va_found:
LD r2,r1,4
ST r2,r0,#W_VA_ID
LD r2,r1,2
ST r2,r0,#W_VA_SLOTS
ST r0,r0,#W_VA_I
va_l:
LD r1,r0,#W_VA_I
LD r2,r0,#W_VA_SLOTS
CMP r1,r2
JMP[GE] @va_no
LD r2,r0,#W_VA_ID
SHL r2,r2,7
ADD r2,r2,r1
LA r3,#NCC_VDISP
ADD r2,r2,r3
LD r1,r2,0
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x10000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @va_yes
LD r1,r0,#W_VA_I
ADD r1,r1,r13
ST r1,r0,#W_VA_I
JMP @va_l
va_yes:
MOVI r1,1
JMP @va_d
va_no:
MOVI r1,0
va_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; check_not_abstract: r1=class type -> error 90 when abstract unless base
; subobject construction is active
check_not_abstract:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_ALLOW_ABSTRACT
CMP r2,r0
JMP[NE] @cna_ok
CALL @virt_is_abstract
CMP r1,r0
JMP[EQ] @cna_ok
MOVI r1,90
CALL @p_err
cna_ok:
SUB r14,r14,r13
LD r15,r14,0
RET

; virt_register_class: r1=type, r2=vptr byte offset, r3=base type -> entry
virt_register_class:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_VP_TYPE
ST r2,r0,#W_VP_OFF
ST r3,r0,#W_VP_BASE
CALL @virt_entry_find
CMP r1,r0
JMP[NE] @vreg_d
LD r1,r0,#W_VCLS_N
MOVI r2,128
CMP r1,r2
JMP[LT] @vreg_room
MOVI r1,27
CALL @p_err
vreg_room:
SHL r2,r1,3
LA r3,#NCC_VCLS
ADD r2,r2,r3
ST r2,r0,#W_VP_ENT
LD r3,r0,#W_VP_TYPE
ST r3,r2,0
LD r3,r0,#W_VP_OFF
ST r3,r2,1
ST r0,r2,2
LD r3,r0,#W_VP_BASE
ST r3,r2,3
LD r3,r0,#W_VCLS_N
ST r3,r2,4
ST r0,r2,5
ST r0,r2,6
ST r0,r2,7
ST r2,r0,#W_VP_ENT
; field 5: parent polymorphic base vtable id, or -1 for a polymorphic root
LD r4,r0,#W_VP_BASE
CMP r4,r0
JMP[EQ] @vreg_nopar
ADD r1,r4,r0
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @vreg_nopar
LD r2,r1,4
JMP @vreg_setpar
vreg_nopar:
LA r2,0xFFFFFFFF
vreg_setpar:
LD r1,r0,#W_VP_ENT
ST r2,r1,5
LD r1,r0,#W_VCLS_N
ADD r1,r1,r13
ST r1,r0,#W_VCLS_N
LD r1,r0,#W_VP_ENT
vreg_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; method_raw_name_eq: r1=symA r2=symB -> 1 when raw method name suffixes
; (after the 6-byte M<type>_ prefix) are equal.
method_raw_name_eq:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_VME_SA
ST r2,r0,#W_VME_SB
LD r1,r0,#W_VME_SA
CALL @sym_entry
ST r1,r0,#W_VME_EA
LD r1,r0,#W_VME_SB
CALL @sym_entry
ST r1,r0,#W_VME_EB
LD r1,r0,#W_VME_EA
LD r2,r1,#SY_LEN
ADDI r2,r2,-6
ST r2,r0,#W_VME_LEN
LD r3,r1,#SY_NAME
LA r4,#NCC_NAME
ADD r3,r3,r4
SHL r3,r3,2
ADDI r3,r3,6
ST r3,r0,#W_VME_PA
LD r1,r0,#W_VME_EB
LD r2,r1,#SY_LEN
ADDI r2,r2,-6
LD r3,r0,#W_VME_LEN
CMP r2,r3
JMP[NE] @vme_no
LD r3,r1,#SY_NAME
LA r4,#NCC_NAME
ADD r3,r3,r4
SHL r3,r3,2
ADDI r3,r3,6
ST r3,r0,#W_VME_PB
vme_l:
LD r1,r0,#W_VME_LEN
CMP r1,r0
JMP[EQ] @vme_yes
LD r1,r0,#W_VME_PA
LDB r2,r1,0
ST r2,r0,#W_VP_I
LD r1,r0,#W_VME_PB
LDB r2,r1,0
LD r3,r0,#W_VP_I
CMP r2,r3
JMP[NE] @vme_no
LD r1,r0,#W_VME_PA
ADDI r1,r1,1
ST r1,r0,#W_VME_PA
LD r1,r0,#W_VME_PB
ADDI r1,r1,1
ST r1,r0,#W_VME_PB
LD r1,r0,#W_VME_LEN
ADDI r1,r1,-1
ST r1,r0,#W_VME_LEN
JMP @vme_l
vme_yes:
MOVI r1,1
JMP @vme_d
vme_no:
MOVI r1,0
vme_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; method_sig_match_sym: r1=symA r2=symB -> 1 when signatures match
; exactly, or when parameters match and symA returns a pointer/reference to a
; class derived from symB's pointer/reference class (covariant override).
method_sig_match_sym:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MSA_A
ST r2,r0,#W_MSA_B
; const qualification must match for an override
LD r1,r0,#W_MSA_A
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x01000000
BOOL.8 r2,r2,r3
ST r2,r0,#W_MSA_R
LD r1,r0,#W_MSA_B
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x01000000
BOOL.8 r2,r2,r3
LD r4,r0,#W_MSA_R
CMP r2,r4
JMP[NE] @msa_no
LD r1,r0,#W_MSA_B
CALL @ty_func_from_method
ST r1,r0,#W_MSA_FT
LD r1,r0,#W_MSA_A
LD r2,r0,#W_MSA_FT
CALL @method_sig_match
CMP r1,r0
JMP[NE] @msa_yes
; covariant return: both pointer or both reference to class types with
; derived return class derived from base return class
LD r1,r0,#W_MSA_A
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_MSA_RA
LD r1,r0,#W_MSA_B
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_MSA_RB
LD r1,r0,#W_MSA_RA
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @msa_cov_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @msa_no
msa_cov_kind:
ST r1,r0,#W_MSA_K
LD r1,r0,#W_MSA_RB
CALL @ty_kind
LD r2,r0,#W_MSA_K
CMP r1,r2
JMP[NE] @msa_no
LD r1,r0,#W_MSA_RA
CALL @ty_base
ST r1,r0,#W_MSA_CA
LD r1,r0,#W_MSA_RB
CALL @ty_base
ST r1,r0,#W_MSA_CB
LD r1,r0,#W_MSA_CA
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @msa_no
LD r1,r0,#W_MSA_CB
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @msa_no
LD r1,r0,#W_MSA_CA
LD r2,r0,#W_MSA_CB
CALL @class_derives_from
CMP r1,r0
JMP[EQ] @msa_no
; parameters must still match exactly
MOVI r1,1
ST r1,r0,#W_MSG_SKIPRET
LD r1,r0,#W_MSA_A
LD r2,r0,#W_MSA_FT
CALL @method_sig_match
ST r1,r0,#W_MSA_R
ST r0,r0,#W_MSG_SKIPRET
LD r1,r0,#W_MSA_R
CMP r1,r0
JMP[EQ] @msa_no
msa_yes:
MOVI r1,1
JMP @msa_d
msa_no:
MOVI r1,0
msa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; virt_finalize_class: r1=class type, r2=deferred method record count.
; Copies inherited vtable slots, matches overrides, assigns new virtual slots
; for records marked virtual, marks method symbols and fills NCC_VDISP rows.
virt_finalize_class:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_VFIN_TY
ST r2,r0,#W_VFIN_TOTAL
LD r1,r0,#W_VFIN_TY
CALL @virt_entry_find
CMP r1,r0
JMP[NE] @vfin_have_ent
; non-polymorphic class: any override specifier is invalid
ST r0,r0,#W_VFIN_I
vfin_noent_l:
LD r1,r0,#W_VFIN_I
LD r2,r0,#W_VFIN_TOTAL
CMP r1,r2
JMP[GE] @vfin_d
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_DEFER
ADD r2,r3,r2
ST r2,r0,#W_VFIN_REC
LD r3,r2,152
CMP r3,r0
JMP[NE] @vfin_noent_next
LD r1,r2,154
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x04000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @vfin_noent_next
MOVI r1,89
CALL @p_err
vfin_noent_next:
LD r1,r0,#W_VFIN_I
ADD r1,r1,r13
ST r1,r0,#W_VFIN_I
JMP @vfin_noent_l
vfin_have_ent:
ST r1,r0,#W_VFIN_ENT
LD r2,r1,4
ST r2,r0,#W_VFIN_ID
ST r0,r0,#W_VFIN_BID
ST r0,r0,#W_VFIN_BSLOTS
LD r3,r1,3
CMP r3,r0
JMP[EQ] @vfin_base_done
ST r3,r0,#W_VFIN_BASE
ADD r1,r3,r0
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @vfin_base_done
LD r2,r1,4
ST r2,r0,#W_VFIN_BID
LD r2,r1,2
ST r2,r0,#W_VFIN_BSLOTS
ST r0,r0,#W_VFIN_I
vfin_cp_l:
LD r1,r0,#W_VFIN_I
LD r2,r0,#W_VFIN_BSLOTS
CMP r1,r2
JMP[GE] @vfin_synth_chk
LD r2,r0,#W_VFIN_BID
SHL r2,r2,7
ADD r2,r2,r1
LA r3,#NCC_VDISP
ADD r2,r2,r3
LD r4,r2,0
LD r2,r0,#W_VFIN_ID
SHL r2,r2,7
ADD r2,r2,r1
LA r3,#NCC_VDISP
ADD r2,r2,r3
ST r4,r2,0
LD r1,r0,#W_VFIN_I
ADD r1,r1,r13
ST r1,r0,#W_VFIN_I
JMP @vfin_cp_l
vfin_synth_chk:
; an implicit derived destructor overrides a virtual base destructor slot
LD r1,r0,#W_CURTHIS
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_VFIN_TY
ST r1,r0,#W_CURTHIS
LD r1,r0,#W_VFIN_BASE
CMP r1,r0
JMP[EQ] @vfin_synth_out
LD r1,r0,#W_VFIN_BASE
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @vfin_synth_out
ST r1,r0,#W_VFIN_BDTOR
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x20000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @vfin_synth_out
; a user-declared derived destructor overrides via the record loop
LD r1,r0,#W_VFIN_TY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @vfin_synth_out
LD r1,r0,#W_VFIN_TY
CALL @synth_implicit_dtor
ST r1,r0,#W_VFIN_SYM
ST r0,r0,#W_VFIN_J
vfin_synth_l:
LD r1,r0,#W_VFIN_J
LD r2,r0,#W_VFIN_BSLOTS
CMP r1,r2
JMP[GE] @vfin_synth_out
LD r2,r0,#W_VFIN_BID
SHL r2,r2,7
ADD r2,r2,r1
LA r3,#NCC_VDISP
ADD r2,r2,r3
LD r4,r2,0
LD r3,r0,#W_VFIN_BDTOR
CMP r4,r3
JMP[NE] @vfin_synth_next
LD r2,r0,#W_VFIN_ID
SHL r2,r2,7
ADD r2,r2,r1
LA r3,#NCC_VDISP
ADD r2,r2,r3
LD r3,r0,#W_VFIN_SYM
ST r3,r2,0
LD r1,r0,#W_VFIN_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x20000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
LD r2,r0,#W_VFIN_J
ST r2,r1,#SY_AUX
vfin_synth_next:
LD r1,r0,#W_VFIN_J
ADD r1,r1,r13
ST r1,r0,#W_VFIN_J
JMP @vfin_synth_l
vfin_synth_out:
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CURTHIS
vfin_base_done:
LD r1,r0,#W_VFIN_BSLOTS
ST r1,r0,#W_VFIN_SLOTS
ST r0,r0,#W_VFIN_I
vfin_rec_l:
LD r1,r0,#W_VFIN_I
LD r2,r0,#W_VFIN_TOTAL
CMP r1,r2
JMP[GE] @vfin_rec_done
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_DEFER
ADD r2,r3,r2
ST r2,r0,#W_VFIN_REC
LD r3,r2,152
CMP r3,r0
JMP[EQ] @vfin_kind_ok
MOVI r4,2
CMP r3,r4
JMP[NE] @vfin_next
vfin_kind_ok:
LD r1,r2,154
ST r1,r0,#W_VFIN_SYM
LD r3,r2,155
ST r3,r0,#W_VFIN_VFLAG
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
ST r1,r0,#W_VFIN_MATCH
ST r0,r0,#W_VFIN_J
vfin_slot_l:
LD r1,r0,#W_VFIN_J
LD r2,r0,#W_VFIN_BSLOTS
CMP r1,r2
JMP[GE] @vfin_slot_done
LD r2,r0,#W_VFIN_BID
SHL r2,r2,7
ADD r2,r2,r1
LA r3,#NCC_VDISP
ADD r2,r2,r3
LD r4,r2,0
ST r4,r0,#W_VFIN_BSYM
LD r1,r0,#W_VFIN_SYM
LD r2,r0,#W_VFIN_BSYM
CALL @method_raw_name_eq
CMP r1,r0
JMP[EQ] @vfin_slot_next
LD r1,r0,#W_VFIN_SYM
LD r2,r0,#W_VFIN_BSYM
CALL @method_sig_match_sym
CMP r1,r0
JMP[EQ] @vfin_slot_next
; final base virtual methods cannot be overridden
LD r1,r0,#W_VFIN_BSYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x08000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @vfin_match_ok
MOVI r1,89
CALL @p_err
vfin_match_ok:
LD r1,r0,#W_VFIN_J
ST r1,r0,#W_VFIN_MATCH
JMP @vfin_slot_done
vfin_slot_next:
LD r1,r0,#W_VFIN_J
ADD r1,r1,r13
ST r1,r0,#W_VFIN_J
JMP @vfin_slot_l
vfin_slot_done:
LD r1,r0,#W_VFIN_MATCH
CMPS r1,r0
JMP[LT] @vfin_new_slot
LD r1,r0,#W_VFIN_MATCH
ST r1,r0,#W_VFIN_J
JMP @vfin_assign_slot
vfin_new_slot:
; override specifier requires a matching base virtual method
LD r1,r0,#W_VFIN_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x04000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @vfin_no_ov_err
MOVI r1,89
CALL @p_err
vfin_no_ov_err:
LD r1,r0,#W_VFIN_VFLAG
CMP r1,r0
JMP[EQ] @vfin_next
LD r1,r0,#W_VFIN_SLOTS
MOVI r2,128
CMP r1,r2
JMP[LT] @vfin_new_room
MOVI r1,27
CALL @p_err
vfin_new_room:
ST r1,r0,#W_VFIN_J
LD r1,r0,#W_VFIN_SLOTS
ADD r1,r1,r13
ST r1,r0,#W_VFIN_SLOTS
vfin_assign_slot:
LD r2,r0,#W_VFIN_ID
SHL r2,r2,7
LD r3,r0,#W_VFIN_J
ADD r2,r2,r3
LA r3,#NCC_VDISP
ADD r2,r2,r3
LD r4,r0,#W_VFIN_SYM
ST r4,r2,0
LD r1,r0,#W_VFIN_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x20000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
LD r2,r0,#W_VFIN_J
ST r2,r1,#SY_AUX
vfin_next:
LD r1,r0,#W_VFIN_I
ADD r1,r1,r13
ST r1,r0,#W_VFIN_I
JMP @vfin_rec_l
vfin_rec_done:
LD r2,r0,#W_VFIN_ENT
LD r1,r0,#W_VFIN_SLOTS
ST r1,r2,2
vfin_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_vptr_store_this: store current class vtable id to this->vptr field
emit_vptr_store_this:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_METHODTYPE
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @evst_d
ST r1,r0,#W_VP_ENT
LD r2,r1,4
ST r2,r0,#W_VP_ID
LD r2,r1,1
ST r2,r0,#W_VP_VPTR
CALL @p_emit_this_ptr
LD r1,r0,#W_VP_VPTR
CMP r1,r0
JMP[EQ] @evst_addr
LA r1,#I_PUSH
LD r2,r0,#W_VP_VPTR
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
evst_addr:
LA r1,#I_PUSH
LD r2,r0,#W_VP_ID
CALL @ir_emit
LA r1,#I_FARSTORE
MOVI r2,#SZ_32
CALL @ir_emit
evst_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_vptr_store_direct: r1=mode(0 local/1 global), r2=base, r3=type,
; r4=extra byte offset. Stores class vtable id to object vptr field.
emit_vptr_store_direct:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_VD_MODE
ST r2,r0,#W_VD_BASE
ST r3,r0,#W_VD_TY
ST r4,r0,#W_VD_EXTRA
LD r1,r0,#W_VD_TY
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @evsd_d
ST r1,r0,#W_VP_ENT
LD r2,r1,4
ST r2,r0,#W_VP_ID
LD r2,r1,1
ST r2,r0,#W_VP_VPTR
LD r1,r0,#W_VD_BASE
LD r2,r0,#W_VD_EXTRA
ADD r1,r1,r2
LD r2,r0,#W_VP_VPTR
ADD r1,r1,r2
ST r1,r0,#W_VD_ADDR
LD r1,r0,#W_VD_MODE
CMP r1,r0
JMP[NE] @evsd_glob
LD r1,r0,#W_VD_ADDR
CALL @px_addr_l
JMP @evsd_ast
evsd_glob:
LD r1,r0,#W_VD_ADDR
CALL @px_addr_g
evsd_ast:
LA r1,#I_PUSH
LD r2,r0,#W_VP_ID
CALL @ir_emit
MOVI r1,#T_INT
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
evsd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_array: r1=base, r2=count -> array type id
ty_array:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
ST r2,r0,#W_TY_COUNT
MOVI r1,#TY_ARRAY
ST r1,r0,#W_TY_KIND
LD r1,r0,#W_TY_TMP
CALL @ty_size
LD r2,r0,#W_TY_COUNT
MUL r1,r1,r2
ST r1,r0,#W_TY_SIZE
LD r1,r0,#W_TY_TMP
CALL @ty_align
ST r1,r0,#W_TY_ALIGN
LD r1,r0,#W_TY_TMP
ST r1,r0,#W_TY_BASE
ST r0,r0,#W_TY_MEM
ST r0,r0,#W_TY_NMEM
ST r0,r0,#W_TY_SIGN
CALL @ty_new
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_func: r1=return type, r2=nparams -> function type id
ty_func:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,#W_TY_COUNT
MOVI r3,#TY_FUNC
ST r3,r0,#W_TY_KIND
ST r0,r0,#W_TY_SIZE
MOVI r3,1
ST r3,r0,#W_TY_ALIGN
ST r1,r0,#W_TY_BASE
ST r0,r0,#W_TY_MEM
ST r0,r0,#W_TY_NMEM
ST r0,r0,#W_TY_SIGN
CALL @ty_new
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_func_set_params: r1=func type, r2=param type array ptr, r3=count
ty_func_set_params:
SHL r1,r1,3
LA r4,#NCC_TYPEB
ADD r1,r1,r4
ST r2,r1,#TY_MEM
ST r3,r1,#TY_NMEM
RET

; ty_func_is_const: r1=function type -> r1=1 when const-qualified
; TY_SIGN bit 1 on TY_FUNC marks a const member-function type.
ty_func_is_const:
SHL r1,r1,3
LA r2,#NCC_TYPEB
ADD r1,r1,r2
LD r1,r1,#TY_SIGN
MOVI r2,1
BOOL.8 r1,r1,r2
RET

; ty_func_set_const: r1=function type, r2=flag -> r1=function type
ty_func_set_const:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ADDI r3,r14,-2
LD r1,r3,0
SHL r1,r1,3
LA r4,#NCC_TYPEB
ADD r1,r1,r4
LD r4,r1,#TY_SIGN
ADDI r3,r14,-1
LD r2,r3,0
CMP r2,r0
JMP[EQ] @tfsc_clr
LA r5,1
BOOL.14 r4,r4,r5
JMP @tfsc_st
tfsc_clr:
LA r5,0xFFFFFFFE
BOOL.8 r4,r4,r5
tfsc_st:
ST r4,r1,#TY_SIGN
ADDI r3,r14,-2
LD r1,r3,0
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_func_same: r1=funcA r2=funcB -> 1 when structurally identical
; (return, parameter count/types and const qualification).  Structurally
; equal function-pointer chain return/parameter types are compared
; recursively through ty_fp_chain_cmp.
ty_func_same:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
MOVI r1,0
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
; locals: a -8, b -7, tmp -6, tmp2 -5, count -4, pa -3, pb -2, i -1
ADDI r3,r14,-8
LD r1,r3,0
CALL @ty_func_is_const
ADDI r3,r14,-6
ST r1,r3,0
ADDI r3,r14,-7
LD r1,r3,0
CALL @ty_func_is_const
ADDI r3,r14,-6
LD r2,r3,0
CMP r1,r2
JMP[NE] @tfs_no
ADDI r3,r14,-8
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-6
ST r1,r3,0
ADDI r3,r14,-7
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-6
LD r2,r3,0
CMP r1,r2
JMP[EQ] @tfs_ret_ok
CALL @ty_fp_chain_cmp
MOVI r2,1
CMP r1,r2
JMP[NE] @tfs_no
tfs_ret_ok:
ADDI r3,r14,-8
LD r1,r3,0
CALL @ty_count
ADDI r3,r14,-4
ST r1,r3,0
ADDI r3,r14,-7
LD r1,r3,0
CALL @ty_count
ADDI r3,r14,-4
LD r2,r3,0
CMP r1,r2
JMP[NE] @tfs_no
ADDI r3,r14,-8
LD r1,r3,0
CALL @ty_addr
LD r2,r1,#TY_MEM
ADDI r3,r14,-3
ST r2,r3,0
ADDI r3,r14,-7
LD r1,r3,0
CALL @ty_addr
LD r2,r1,#TY_MEM
ADDI r3,r14,-2
ST r2,r3,0
MOVI r1,0
ADDI r3,r14,-1
ST r1,r3,0
tfs_l:
ADDI r3,r14,-1
LD r1,r3,0
ADDI r3,r14,-4
LD r2,r3,0
CMP r1,r2
JMP[GE] @tfs_yes
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
ADD r1,r1,r2
LD r1,r1,0
ADDI r3,r14,-2
LD r2,r3,0
ADDI r3,r14,-1
LD r3,r3,0
ADD r2,r2,r3
LD r2,r2,0
CMP r1,r2
JMP[EQ] @tfs_next
CALL @ty_fp_chain_cmp
MOVI r2,1
CMP r1,r2
JMP[NE] @tfs_no
tfs_next:
ADDI r3,r14,-1
LD r1,r3,0
ADDI r1,r1,1
ST r1,r3,0
JMP @tfs_l
tfs_yes:
MOVI r1,1
JMP @tfs_d
tfs_no:
MOVI r1,0
tfs_d:
ADDI r14,r14,-8
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_mfunc_same: r1=mfuncA r2=mfuncB -> 1 when class and function type match
ty_mfunc_same:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_FS_A
ST r2,r0,#W_FS_B
LD r1,r0,#W_FS_A
CALL @ty_base
ST r1,r0,#W_FS_PA
LD r1,r0,#W_FS_B
CALL @ty_base
LD r2,r0,#W_FS_PA
CMP r1,r2
JMP[NE] @tmsf_no
LD r1,r0,#W_FS_A
CALL @ty_count
ST r1,r0,#W_FS_PA
LD r1,r0,#W_FS_B
CALL @ty_count
ST r1,r0,#W_FS_PB
LD r1,r0,#W_FS_PA
LD r2,r0,#W_FS_PB
CALL @ty_func_same
JMP @tmsf_d
tmsf_no:
MOVI r1,0
tmsf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_fp_chain_depth: r1=type -> r1=pointer-layer depth (>=1) when the
; type is a pointer chain ending in TY_FUNC, else 0.
ty_fp_chain_depth:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,0
ST r1,r14,0
ADD r14,r14,r13
tfcd_l:
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @tfcd_end
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-2
ST r1,r3,0
ADDI r3,r14,-1
LD r1,r3,0
ADDI r1,r1,1
ST r1,r3,0
JMP @tfcd_l
tfcd_end:
ADDI r3,r14,-1
LD r1,r3,0
CMP r1,r0
JMP[EQ] @tfcd_zero
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_FUNC
CMP r1,r2
JMP[NE] @tfcd_zero
ADDI r3,r14,-1
LD r1,r3,0
JMP @tfcd_d
tfcd_zero:
MOVI r1,0
tfcd_d:
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_fp_chain_func: r1=type, r2=depth -> r1=type after descending depth ptrs
ty_fp_chain_func:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
tfcf_l:
ADDI r3,r14,-1
LD r1,r3,0
CMP r1,r0
JMP[EQ] @tfcf_done
ADDI r3,r14,-1
LD r1,r3,0
ADDI r1,r1,-1
ST r1,r3,0
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-2
ST r1,r3,0
JMP @tfcf_l
tfcf_done:
ADDI r3,r14,-2
LD r1,r3,0
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_fp_chain_cmp: r1=type A, r2=type B -> 0 when both are pointer chains
; ending in function types with differing function signatures or depth, 1
; when both chains match, 2 when not both are function-pointer chains.
ty_fp_chain_cmp:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
MOVI r1,0
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
; locals: a -4, b -3, da -2, db -1
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_fp_chain_depth
ADDI r3,r14,-2
ST r1,r3,0
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_fp_chain_depth
ADDI r3,r14,-1
ST r1,r3,0
ADDI r3,r14,-2
LD r1,r3,0
CMP r1,r0
JMP[EQ] @tfcc_ret2
ADDI r3,r14,-1
LD r2,r3,0
CMP r2,r0
JMP[EQ] @tfcc_ret2
CMP r1,r2
JMP[NE] @tfcc_ret0
; same chain depth: compare terminal function signatures
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
CALL @ty_fp_chain_func
ADDI r3,r14,-2
ST r1,r3,0
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_fp_chain_func
ADDI r3,r14,-2
LD r2,r3,0
CALL @ty_func_same
JMP @tfcc_d
tfcc_ret0:
MOVI r1,0
JMP @tfcc_d
tfcc_ret2:
MOVI r1,2
tfcc_d:
ADDI r14,r14,-4
SUB r14,r14,r13
LD r15,r14,0
RET

; funcptr_conv_check: r1=target type, r2=source type -> 0 when both are
; pointer chains ending in function types whose depth or function signatures
; differ, else 1.  Non-chain pointer conversions remain allowed.
funcptr_conv_check:
ST r15,r14,0
ADD r14,r14,r13
CALL @ty_fp_chain_cmp
CMP r1,r0
JMP[EQ] @fpc_fail
MOVI r1,1
JMP @fpc_d
fpc_fail:
MOVI r1,0
fpc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_struct: r1=5 struct / 6 union -> new type id
ty_struct:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_KIND
ST r0,r0,#W_TY_SIZE
MOVI r2,1
ST r2,r0,#W_TY_ALIGN
ST r0,r0,#W_TY_BASE
ST r0,r0,#W_TY_COUNT
LD r2,r0,#W_MEMBP
ST r2,r0,#W_TY_MEM
ST r0,r0,#W_TY_NMEM
ST r0,r0,#W_TY_SIGN
CALL @ty_new
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_bitfield: r1=base integer type, r2=width -> bitfield type id
; The field occupies the base type's full storage; reads/writes are masked.
ty_bitfield:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
ST r2,r0,#W_BITW
LD r1,r0,#W_TY_TMP
CALL @ty_addr
LD r3,r1,#TY_KIND
ST r3,r0,#W_TY_KIND
LD r3,r1,#TY_SIZE
ST r3,r0,#W_TY_SIZE
LD r3,r1,#TY_ALIGN
ST r3,r0,#W_TY_ALIGN
LD r3,r0,#W_TY_TMP
ST r3,r0,#W_TY_BASE
LD r3,r0,#W_BITW
ST r3,r0,#W_TY_COUNT
ST r0,r0,#W_TY_MEM
ST r0,r0,#W_TY_NMEM
LD r1,r0,#W_TY_TMP
CALL @ty_addr
LD r3,r1,#TY_SIGN
ST r3,r0,#W_TY_SIGN
CALL @ty_new
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_bitwidth: r1=type -> r2=bit width (0 if not a bit-field type)
ty_bitwidth:
SHL r1,r1,3
LA r3,#NCC_TYPEB
ADD r1,r1,r3
LD r2,r1,#TY_KIND
MOVI r3,#TY_INT
CMP r2,r3
JMP[EQ] @tbw_int
MOVI r3,#TY_ENUM
CMP r2,r3
JMP[NE] @tbw_none
tbw_int:
LD r2,r1,#TY_COUNT
CMP r2,r0
JMP[EQ] @tbw_none
MOVI r3,32
CMP r2,r3
JMP[GE] @tbw_none
RET
tbw_none:
MOVI r2,0
RET

; px_kind64: r1=type kind -> r1=1 for long long or pointer pairs
px_kind64:
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pk64_y
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pk64_y
MOVI r1,0
RET
pk64_y:
MOVI r1,1
RET

; ty_common: r1=a r2=b -> C usual arithmetic type
ty_common:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
ST r2,r0,#W_TY_ID
CALL @ty_kind
MOVI r3,#TY_DOUBLE
CMP r1,r3
JMP[EQ] @tyc_double
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r3,#TY_DOUBLE
CMP r1,r3
JMP[EQ] @tyc_double
LD r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r3,#TY_LL
CMP r1,r3
JMP[EQ] @tyc_ll
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r3,#TY_LL
CMP r1,r3
JMP[EQ] @tyc_ll
LD r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r3,#TY_FLOAT
CMP r1,r3
JMP[EQ] @tyc_float
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r3,#TY_FLOAT
CMP r1,r3
JMP[EQ] @tyc_float
LD r1,r0,#W_TY_TMP
CALL @ty_size
LD r2,r0,#W_TY_ID
ST r1,r0,#W_TY_SIZE
ADD r1,r2,r0
CALL @ty_size
LD r2,r0,#W_TY_SIZE
CMP r2,r1
JMP[GE] @tyc_have
ADD r2,r1,r0
tyc_have:
MOVI r1,4
CMP r2,r1
JMP[LT] @tyc_int
LD r1,r0,#W_TY_TMP
CALL @ty_sign
ST r1,r0,#W_TY_SIGN
LD r1,r0,#W_TY_ID
CALL @ty_sign
LD r2,r0,#W_TY_SIGN
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @tyc_uint
MOVI r1,#T_INT
JMP @tyc_d
tyc_uint:
MOVI r1,#T_UINT
JMP @tyc_d
tyc_int:
MOVI r1,#T_INT
JMP @tyc_d
tyc_ll:
LD r1,r0,#W_TY_TMP
CALL @ty_sign
ST r1,r0,#W_TY_SIGN
LD r1,r0,#W_TY_ID
CALL @ty_sign
LD r2,r0,#W_TY_SIGN
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @tyc_ull
MOVI r1,#T_LONGLONG
JMP @tyc_d
tyc_ull:
MOVI r1,#T_ULONGLONG
JMP @tyc_d
tyc_double:
MOVI r1,#T_DOUBLE
JMP @tyc_d
tyc_float:
MOVI r1,#T_FLOAT
tyc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_store_code: r1=type -> load/store size code
ty_store_code:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_size
MOVI r2,1
CMP r1,r2
JMP[EQ] @tsc_8
MOVI r2,2
CMP r1,r2
JMP[EQ] @tsc_16
MOVI r2,8
CMP r1,r2
JMP[EQ] @tsc_64
MOVI r1,#SZ_32
JMP @tsc_d
tsc_64:
MOVI r1,#SZ_64
JMP @tsc_d
tsc_8:
LD r1,r0,#W_TY_TMP
CALL @ty_sign
CMP r1,r0
JMP[NE] @tsc_8s
MOVI r1,#SZ_8U
JMP @tsc_d
tsc_8s:
MOVI r1,#SZ_8S
JMP @tsc_d
tsc_16:
LD r1,r0,#W_TY_TMP
CALL @ty_sign
CMP r1,r0
JMP[NE] @tsc_16s
MOVI r1,#SZ_16U
JMP @tsc_d
tsc_16s:
MOVI r1,#SZ_16S
tsc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ================================================================== LEXER
; lx_lex: r1 = token address. Fills the token, source cursor advances.
lx_lex:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#L_TOKP
LD r2,r0,#L_LINE
ST r2,r0,#L_TLINE
CALL @skip_ws
CALL @lx_peek
CMP r1,r0
JMP[EQ] @lx_eof
ST r1,r0,#L_CH
; wide string literal L"..."
MOVI r2,76
CMP r1,r2
JMP[NE] @lx_not_wide
MOVI r10,1
CALL @peekn
MOVI r2,34
CMP r1,r2
JMP[NE] @lx_not_wstr
CALL @lx_get
MOVI r1,1
ST r1,r0,#W_LEXWIDE
CALL @scan_string
JMP @lx_fin
lx_not_wstr:
MOVI r2,39
CMP r1,r2
JMP[NE] @lx_not_wide
CALL @lx_get
CALL @scan_char
JMP @lx_fin
lx_not_wide:
CALL @digit10
MOVI r2,255
CMP r1,r2
JMP[NE] @lx_num
LD r1,r0,#L_CH
CALL @ident0
CMP r1,r0
JMP[NE] @lx_ident
LD r1,r0,#L_CH
MOVI r2,34
CMP r1,r2
JMP[EQ] @lx_str
MOVI r2,39
CMP r1,r2
JMP[EQ] @lx_chr
JMP @lx_punct
lx_num:
LD r1,r0,#L_WP
ST r1,r0,#L_LITWP
LD r1,r0,#L_BI
ST r1,r0,#L_LITBI
MOVI r10,1
CALL @peekn
MOVI r2,120
CMP r1,r2
JMP[EQ] @lx_num_hex
MOVI r2,88
CMP r1,r2
JMP[EQ] @lx_num_hex
CALL @scan_num
JMP @lx_num_after
lx_num_hex:
CALL @scan_hex_float
CMP r1,r0
JMP[NE] @lx_num_after
CALL @scan_num
lx_num_after:
LD r1,r0,#L_KIND
MOVI r2,#K_FLOAT
CMP r1,r2
JMP[NE] @lx_fin
CALL @lit_copy
JMP @lx_fin
lx_ident:
CALL @scan_ident
JMP @lx_fin
lx_str:
CALL @scan_string
JMP @lx_fin
lx_chr:
CALL @scan_char
JMP @lx_fin
lx_punct:
CALL @scan_punct
JMP @lx_fin
lx_eof:
MOVI r1,1
ST r1,r0,#L_KIND
ST r0,r0,#L_VAL
ST r0,r0,#L_HASH
ST r0,r0,#L_LEN
lx_fin:
LD r2,r0,#L_TOKP
LD r1,r0,#L_KIND
ST r1,r2,#TK_KIND
LD r1,r0,#L_VAL
ST r1,r2,#TK_VAL
LD r1,r0,#L_HASH
ST r1,r2,#TK_HASH
LD r1,r0,#L_LEN
ST r1,r2,#TK_LEN
LD r1,r0,#L_TLINE
ST r1,r2,#TK_LINE
LD r1,r0,#L_KIND
MOVI r3,#K_INT
CMP r1,r3
JMP[NE] @lxf_auxd
LD r1,r0,#L_LL
LD r3,r0,#L_UNS
SHL r3,r3,1
BOOL.14 r1,r1,r3
ST r1,r2,#TK_AUX
LD r1,r0,#L_VALH
ST r1,r2,#TK_AUXHI
lxf_auxd:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- cursor -------------------------------------------------------
lx_peek:
LD r2,r0,#W_INC_SYNTH
CMP r2,r0
JMP[EQ] @lpk_nosynth
MOVI r1,10
RET
lpk_nosynth:
LD r2,r0,#L_WP
lpk_top:
LD r1,r2,0
LD r3,r0,#L_BI
lpk_l:
CMP r3,r0
JMP[EQ] @lpk_d
SHR r1,r1,8
SUB r3,r3,r13
JMP @lpk_l
lpk_d:
MOVI r2,255
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @lpk_ret
; end of an included file: resume the including file transparently
LD r3,r0,#W_INC_DEPTH
CMP r3,r0
JMP[EQ] @lpk_ret
ST r15,r0,#W_INC_RET
CALL @inc_pop
LD r15,r0,#W_INC_RET
JMP @lx_peek
lpk_ret:
RET
lx_adv:
LD r2,r0,#L_BI
ADD r2,r2,r13
MOVI r3,4
CMP r2,r3
JMP[LT] @lad_s
MOVI r2,0
LD r3,r0,#L_WP
ADD r3,r3,r13
ST r3,r0,#L_WP
lad_s:
ST r2,r0,#L_BI
RET
lx_get:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_INC_SYNTH
CMP r2,r0
JMP[EQ] @lgt_normal
ST r0,r0,#W_INC_SYNTH
MOVI r1,10
ST r1,r0,#L_CH
LD r2,r0,#L_LINE
ADD r2,r2,r13
ST r2,r0,#L_LINE
LD r1,r0,#L_CH
JMP @lgt_d
lgt_normal:
CALL @lx_peek
ST r1,r0,#L_CH
CALL @lx_adv
LD r1,r0,#L_CH
MOVI r2,10
CMP r1,r2
JMP[NE] @lgt_d
LD r2,r0,#L_LINE
ADD r2,r2,r13
ST r2,r0,#L_LINE
lgt_d:
LD r1,r0,#L_CH
SUB r14,r14,r13
LD r15,r14,0
RET
; peekn: r10 = offset -> r1 byte, cursor unchanged
peekn:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#L_WP
ST r2,r0,#L_TMP3
LD r2,r0,#L_BI
ST r2,r0,#L_TMP4
pkn_l:
CMP r10,r0
JMP[EQ] @pkn_d
CALL @lx_adv
SUB r10,r10,r13
JMP @pkn_l
pkn_d:
CALL @lx_peek
ST r1,r0,#L_TMP5
LD r2,r0,#L_TMP3
ST r2,r0,#L_WP
LD r2,r0,#L_TMP4
ST r2,r0,#L_BI
LD r1,r0,#L_TMP5
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- token text ---------------------------------------------------
txt_reset:
LD r2,r0,#L_TOKP
ADDI r2,r2,#TK_TEXT
SHL r2,r2,2
ST r2,r0,#L_TADDR
ST r0,r0,#L_TCNT
RET
txt_putc:
LD r2,r0,#L_TCNT
MOVI r3,255
CMP r2,r3
JMP[GE] @tpc_done
LD r3,r0,#L_TADDR
ADD r3,r3,r2
STB r1,r3,0
ADD r2,r2,r13
ST r2,r0,#L_TCNT
tpc_done:
RET
txt_finish:
LD r2,r0,#L_TADDR
LD r3,r0,#L_TCNT
ADD r2,r2,r3
STB r0,r2,0
ADDI r2,r2,1
STB r0,r2,0
ADDI r2,r2,1
STB r0,r2,0
ADDI r2,r2,1
STB r0,r2,0
LD r1,r0,#L_TCNT
ST r1,r0,#L_LEN
RET

; ---- character classes --------------------------------------------
digit10:
MOVI r2,48
CMP r1,r2
JMP[LT] @d10_no
MOVI r2,58
CMP r1,r2
JMP[GE] @d10_no
ADDI r1,r1,-48
RET
d10_no:
MOVI r1,255
RET
hexval:
MOVI r2,48
CMP r1,r2
JMP[LT] @hx_no
MOVI r2,58
CMP r1,r2
JMP[LT] @hx_dec
MOVI r2,65
CMP r1,r2
JMP[LT] @hx_no
MOVI r2,71
CMP r1,r2
JMP[LT] @hx_uc
MOVI r2,97
CMP r1,r2
JMP[LT] @hx_no
MOVI r2,103
CMP r1,r2
JMP[LT] @hx_lc
JMP @hx_no
hx_dec:
ADDI r1,r1,-48
RET
hx_uc:
ADDI r1,r1,-55
RET
hx_lc:
ADDI r1,r1,-87
RET
hx_no:
MOVI r1,255
RET
digitv:
MOVI r3,16
CMP r2,r3
JMP[EQ] @dv_hex
MOVI r3,8
CMP r2,r3
JMP[EQ] @dv_oct
JMP @digit10
dv_hex:
JMP @hexval
dv_oct:
MOVI r3,48
CMP r1,r3
JMP[LT] @dv_no
MOVI r3,56
CMP r1,r3
JMP[GE] @dv_no
ADDI r1,r1,-48
RET
dv_no:
MOVI r1,255
RET
ident0:
MOVI r2,95
CMP r1,r2
JMP[NE] @i0_a
MOVI r1,1
RET
i0_a:
MOVI r2,65
CMP r1,r2
JMP[LT] @i0_b
MOVI r2,91
CMP r1,r2
JMP[LT] @i0_y
i0_b:
MOVI r2,97
CMP r1,r2
JMP[LT] @i0_n
MOVI r2,123
CMP r1,r2
JMP[LT] @i0_y
i0_n:
MOVI r1,0
RET
i0_y:
MOVI r1,1
RET
identc:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#L_TMP0
CALL @ident0
CMP r1,r0
JMP[NE] @ic_y
LD r1,r0,#L_TMP0
CALL @digit10
MOVI r2,255
CMP r1,r2
JMP[NE] @ic_y
MOVI r1,0
JMP @ic_d
ic_y:
MOVI r1,1
ic_d:
SUB r14,r14,r13
LD r15,r14,0
RET
hashc:
LD r2,r0,#L_HASH
BOOL.6 r2,r2,r1
LA r3,@k_fnvp
LD r3,r3,0
MUL r2,r2,r3
ST r2,r0,#L_HASH
RET

; ---- whitespace and comments --------------------------------------
skip_ws:
ST r15,r14,0
ADD r14,r14,r13
sw_l:
LD r1,r0,#W_Q2SKIP
CMP r1,r0
JMP[NE] @sw_skip_ws
CALL @lx_peek
CMP r1,r0
JMP[EQ] @sw_d
MOVI r2,32
CMP r1,r2
JMP[EQ] @sw_c
MOVI r2,9
CMP r1,r2
JMP[EQ] @sw_c
MOVI r2,10
CMP r1,r2
JMP[EQ] @sw_c
MOVI r2,13
CMP r1,r2
JMP[EQ] @sw_c
JMP @sw_cm
sw_c:
CALL @lx_get
JMP @sw_l
sw_cm:
MOVI r2,35
CMP r1,r2
JMP[EQ] @sw_dir
MOVI r2,47
CMP r1,r2
JMP[NE] @sw_d
MOVI r10,1
CALL @peekn
MOVI r2,47
CMP r1,r2
JMP[EQ] @sw_lc
MOVI r2,42
CMP r1,r2
JMP[EQ] @sw_bc
MOVI r2,35
CMP r1,r2
JMP[EQ] @sw_dir
JMP @sw_d
sw_dir:
CALL @lx_get
CALL @q2_directive
JMP @sw_l
sw_skip:
CALL @lx_peek
CMP r1,r0
JMP[EQ] @sw_d
MOVI r2,10
CMP r1,r2
JMP[EQ] @sw_skip_nl
CALL @lx_get
JMP @sw_skip
sw_skip_nl:
CALL @lx_get
sw_skip_ws:
CALL @lx_peek
MOVI r2,32
CMP r1,r2
JMP[EQ] @sw_skip_adv
MOVI r2,9
CMP r1,r2
JMP[EQ] @sw_skip_adv
MOVI r2,35
CMP r1,r2
JMP[EQ] @sw_skip_dir
JMP @sw_skip
sw_skip_adv:
CALL @lx_get
JMP @sw_skip_ws
sw_skip_dir:
CALL @lx_get
CALL @q2_directive
JMP @sw_l
sw_lc:
CALL @lx_get
CALL @lx_get
sw_lc_l:
CALL @lx_peek
CMP r1,r0
JMP[EQ] @sw_d
MOVI r2,10
CMP r1,r2
JMP[EQ] @sw_lc_n
CALL @lx_get
JMP @sw_lc_l
sw_lc_n:
CALL @lx_get
JMP @sw_l
sw_bc:
CALL @lx_get
CALL @lx_get
sw_bc_l:
CALL @lx_peek
CMP r1,r0
JMP[EQ] @sw_d
MOVI r2,42
CMP r1,r2
JMP[NE] @sw_bc_g
MOVI r10,1
CALL @peekn
MOVI r2,47
CMP r1,r2
JMP[EQ] @sw_bc_e
sw_bc_g:
CALL @lx_get
JMP @sw_bc_l
sw_bc_e:
CALL @lx_get
CALL @lx_get
JMP @sw_l
sw_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; lit_copy: copy the current numeric literal text to L_LITBUF
lit_copy:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#L_LITWP
SHL r1,r1,2
LD r2,r0,#L_LITBI
ADD r1,r1,r2
LD r3,r0,#L_WP
SHL r3,r3,2
LD r4,r0,#L_BI
ADD r3,r3,r4
LA r5,#L_LITBUF
MOVI r6,0
lit_cp_l:
CMP r1,r3
JMP[GE] @lit_cp_d
MOVI r7,127
CMP r6,r7
JMP[GE] @lit_cp_d
LDB r7,r1,0
STB r7,r5,0
ADD r1,r1,r13
ADD r5,r5,r13
ADD r6,r6,r13
JMP @lit_cp_l
lit_cp_d:
STB r0,r5,0
SUB r14,r14,r13
LD r15,r14,0
RET

scan_hex_float:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#L_HXANY
ST r0,r0,#L_HXDOT
ST r0,r0,#L_HXP
CALL @lx_get
CALL @lx_get
shf_l:
CALL @lx_peek
ST r1,r0,#L_HXCH
MOVI r2,48
CMP r1,r2
JMP[LT] @shf_alpha
MOVI r2,58
CMP r1,r2
JMP[LT] @shf_digit
shf_alpha:
MOVI r2,32
BOOL.14 r3,r1,r2
MOVI r2,97
CMP r3,r2
JMP[LT] @shf_notdigit
MOVI r2,103
CMP r3,r2
JMP[GE] @shf_notdigit
shf_digit:
CALL @lx_get
MOVI r2,1
ST r2,r0,#L_HXANY
JMP @shf_l
shf_notdigit:
LD r1,r0,#L_HXCH
MOVI r2,46
CMP r1,r2
JMP[NE] @shf_p
LD r2,r0,#L_HXDOT
CMP r2,r0
JMP[NE] @shf_done
LD r2,r0,#L_HXP
CMP r2,r0
JMP[NE] @shf_done
MOVI r2,1
ST r2,r0,#L_HXDOT
CALL @lx_get
JMP @shf_l
shf_p:
LD r1,r0,#L_HXCH
MOVI r2,112
CMP r1,r2
JMP[EQ] @shf_pexp
MOVI r2,80
CMP r1,r2
JMP[NE] @shf_done
shf_pexp:
LD r2,r0,#L_HXANY
CMP r2,r0
JMP[EQ] @shf_done
LD r2,r0,#L_HXP
CMP r2,r0
JMP[NE] @shf_done
MOVI r10,1
CALL @peekn
MOVI r2,43
CMP r1,r2
JMP[EQ] @shf_psign
MOVI r2,45
CMP r1,r2
JMP[EQ] @shf_psign
MOVI r10,1
JMP @shf_pchk
shf_psign:
MOVI r10,2
shf_pchk:
CALL @peekn
MOVI r2,48
CMP r1,r2
JMP[LT] @shf_done
MOVI r2,58
CMP r1,r2
JMP[GE] @shf_done
CALL @lx_get
CALL @lx_peek
MOVI r2,43
CMP r1,r2
JMP[EQ] @shf_pconsume
MOVI r2,45
CMP r1,r2
JMP[NE] @shf_pdigits
shf_pconsume:
CALL @lx_get
shf_pdigits:
CALL @lx_peek
MOVI r2,48
CMP r1,r2
JMP[LT] @shf_pdone
MOVI r2,58
CMP r1,r2
JMP[GE] @shf_pdone
CALL @lx_get
JMP @shf_pdigits
shf_pdone:
MOVI r1,1
ST r1,r0,#L_HXP
; a hex float with a p exponent may carry f/F/l/L as a suffix
CALL @lx_peek
MOVI r2,102
CMP r1,r2
JMP[EQ] @shf_suf
MOVI r2,70
CMP r1,r2
JMP[EQ] @shf_suf
MOVI r2,108
CMP r1,r2
JMP[EQ] @shf_suf
MOVI r2,76
CMP r1,r2
JMP[NE] @shf_done
shf_suf:
CALL @lx_get
shf_done:
LD r2,r0,#L_HXANY
CMP r2,r0
JMP[EQ] @shf_no
LD r2,r0,#L_HXDOT
LD r3,r0,#L_HXP
BOOL.14 r2,r2,r3
CMP r2,r0
JMP[EQ] @shf_no
MOVI r1,#K_FLOAT
ST r1,r0,#L_KIND
ST r0,r0,#L_VAL
ST r0,r0,#L_VALH
LD r1,r0,#L_WP
SHL r1,r1,2
LD r2,r0,#L_BI
ADD r1,r1,r2
LD r3,r0,#L_LITWP
SHL r3,r3,2
LD r4,r0,#L_LITBI
ADD r3,r3,r4
SUB r1,r1,r3
ST r1,r0,#L_LEN
MOVI r1,1
JMP @shf_ret
shf_no:
LD r1,r0,#L_LITWP
ST r1,r0,#L_WP
LD r1,r0,#L_LITBI
ST r1,r0,#L_BI
MOVI r1,0
shf_ret:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- integers ------------------------------------------------------
scan_num:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#L_LL
ST r0,r0,#L_UNS
CALL @lx_get
MOVI r1,1
ST r1,r0,#L_LEN
MOVI r1,0
ST r1,r0,#L_VAL
ST r1,r0,#L_VALH
MOVI r1,10
ST r1,r0,#L_TMP0
LD r1,r0,#L_CH
MOVI r2,48
CMP r1,r2
JMP[NE] @sn_first
MOVI r10,0
CALL @peekn
MOVI r2,120
CMP r1,r2
JMP[EQ] @sn_hex
MOVI r2,88
CMP r1,r2
JMP[EQ] @sn_hex
MOVI r2,48
CMP r1,r2
JMP[LT] @sn_fin
MOVI r2,56
CMP r1,r2
JMP[GE] @sn_fin
MOVI r1,8
ST r1,r0,#L_TMP0
JMP @sn_loop
sn_hex:
CALL @lx_get
LD r1,r0,#L_LEN
ADD r1,r1,r13
ST r1,r0,#L_LEN
MOVI r1,16
ST r1,r0,#L_TMP0
JMP @sn_loop
sn_first:
SUB r1,r1,r2
ST r1,r0,#L_VAL
ST r0,r0,#L_VALH
sn_loop:
CALL @lx_peek
LD r2,r0,#L_TMP0
CALL @digitv
MOVI r2,255
CMP r1,r2
JMP[EQ] @sn_fin
ADD r8,r1,r0
LD r3,r0,#L_VAL
LD r4,r0,#L_TMP0
MUL r5,r3,r4
MULHU r6,r3,r4
LD r3,r0,#L_VALH
MUL r7,r3,r4
ADD r6,r6,r7
ADD r5,r5,r8
MOVI r9,0
CMP r5,r8
JMP[GE] @sn_noc
MOVI r9,1
sn_noc:
ADD r6,r6,r9
ST r5,r0,#L_VAL
ST r6,r0,#L_VALH
LD r3,r0,#L_LEN
ADD r3,r3,r13
ST r3,r0,#L_LEN
CALL @lx_get
JMP @sn_loop
sn_fin:
CALL @lx_peek
MOVI r2,46
CMP r1,r2
JMP[NE] @sn_expchk
MOVI r10,1
CALL @peekn
CALL @digit10
MOVI r2,255
CMP r1,r2
JMP[EQ] @sn_int
CALL @scan_float
CALL @scan_flt_suf
JMP @sn_done
sn_expchk:
MOVI r2,101
CMP r1,r2
JMP[EQ] @sn_int_exp
MOVI r2,69
CMP r1,r2
JMP[EQ] @sn_int_exp
JMP @sn_int
sn_int_exp:
LD r1,r0,#L_VAL
CVTIF r2,r1
ST r2,r0,#L_VAL
CALL @scan_exp
CALL @scan_flt_suf
MOVI r1,9
ST r1,r0,#L_KIND
JMP @sn_done
sn_int:
; integer suffix: LL / ULL (single L is left as 32-bit long)
sn_suf:
CALL @lx_peek
MOVI r2,108
CMP r1,r2
JMP[EQ] @sn_suf_l
MOVI r2,76
CMP r1,r2
JMP[EQ] @sn_suf_l
MOVI r2,117
CMP r1,r2
JMP[EQ] @sn_suf_u
MOVI r2,85
CMP r1,r2
JMP[EQ] @sn_suf_u
JMP @sn_int_plain
sn_suf_l:
CALL @lx_get
LD r1,r0,#L_LL
ADD r1,r1,r13
ST r1,r0,#L_LL
JMP @sn_suf
sn_suf_u:
CALL @lx_get
MOVI r1,1
ST r1,r0,#L_UNS
JMP @sn_suf
sn_int_plain:
LD r1,r0,#L_LL
MOVI r2,2
CMP r1,r2
JMP[GE] @sn_ll
LD r1,r0,#L_VALH
CMP r1,r0
JMP[EQ] @sn_int32
sn_ll:
MOVI r2,1
ST r2,r0,#L_LL
JMP @sn_int_kind
sn_int32:
; 32-bit result: a single trailing L (long, 32-bit in this ABI) must not
; leave the 64-bit flag set, or the token is typed long long and every
; call passing 100L pushes two words.
ST r0,r0,#L_LL
sn_int_kind:
MOVI r1,2
ST r1,r0,#L_KIND
sn_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; scan_exp: optional e/E exponent; L_VAL is a float.  r1=1 if consumed.
scan_exp:
ST r15,r14,0
ADD r14,r14,r13
CALL @lx_peek
MOVI r2,101
CMP r1,r2
JMP[EQ] @se_go
MOVI r2,69
CMP r1,r2
JMP[NE] @se_no
se_go:
CALL @lx_get
MOVI r1,1
ST r1,r0,#L_TMP3
CALL @lx_peek
MOVI r2,45
CMP r1,r2
JMP[NE] @se_plus
LA r2,0xFFFFFFFF
ST r2,r0,#L_TMP3
CALL @lx_get
JMP @se_digits
se_plus:
MOVI r2,43
CMP r1,r2
JMP[NE] @se_digits
CALL @lx_get
se_digits:
ST r0,r0,#L_TMP2
se_dl:
CALL @lx_peek
CALL @digit10
MOVI r2,255
CMP r1,r2
JMP[EQ] @se_pow
LD r3,r0,#L_TMP2
MOVI r4,10
MUL r3,r3,r4
ADD r3,r3,r1
ST r3,r0,#L_TMP2
CALL @lx_get
JMP @se_dl
se_pow:
LD r1,r0,#L_VAL
LD r2,r0,#L_TMP2
LD r3,r0,#L_TMP3
LA r4,0x41200000
se_pl:
CMP r2,r0
JMP[EQ] @se_pd
CMPS r3,r0
JMP[LT] @se_div
FMUL r1,r1,r4
JMP @se_pn
se_div:
FDIV r1,r1,r4
se_pn:
SUB r2,r2,r13
JMP @se_pl
se_pd:
ST r1,r0,#L_VAL
MOVI r1,1
JMP @se_ret
se_no:
MOVI r1,0
se_ret:
SUB r14,r14,r13
LD r15,r14,0
RET

; scan_float: integer part in L_VAL, cursor at '.', consume fraction.
; scan_flt_suf: consume float suffix f/F/l/L
scan_flt_suf:
ST r15,r14,0
ADD r14,r14,r13
CALL @lx_peek
MOVI r2,102
CMP r1,r2
JMP[EQ] @sfs_go
MOVI r2,70
CMP r1,r2
JMP[EQ] @sfs_go
MOVI r2,108
CMP r1,r2
JMP[EQ] @sfs_go
MOVI r2,76
CMP r1,r2
JMP[NE] @sfs_d
sfs_go:
CALL @lx_get
sfs_d:
SUB r14,r14,r13
LD r15,r14,0
RET

scan_float:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#L_TMP1
MOVI r1,1
ST r1,r0,#L_TMP2
CALL @lx_get
sf_l:
CALL @lx_peek
CALL @digit10
MOVI r2,255
CMP r1,r2
JMP[EQ] @sf_done
LD r3,r0,#L_TMP1
MOVI r4,10
MUL r3,r3,r4
ADD r3,r3,r1
ST r3,r0,#L_TMP1
LD r3,r0,#L_TMP2
MOVI r4,10
MUL r3,r3,r4
ST r3,r0,#L_TMP2
CALL @lx_get
JMP @sf_l
sf_done:
LD r1,r0,#L_VAL
LD r2,r0,#L_VALH
ST r1,r0,#W_LLD0
ST r2,r0,#W_LLD1
CALL @ll_pair_to_f
ADD r2,r1,r0
LD r1,r0,#L_TMP1
CVTIF r3,r1
LD r1,r0,#L_TMP2
CVTIF r4,r1
FDIV r3,r3,r4
FADD r2,r2,r3
ST r2,r0,#L_VAL
CALL @scan_exp
sf_kind:
MOVI r1,9
ST r1,r0,#L_KIND
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- identifiers / keywords ---------------------------------------
scan_ident:
ST r15,r14,0
ADD r14,r14,r13
CALL @txt_reset
LA r1,@k_fnv0
LD r1,r1,0
ST r1,r0,#L_HASH
si_l:
CALL @lx_peek
CALL @identc
CMP r1,r0
JMP[EQ] @si_fin
CALL @lx_get
LD r1,r0,#L_CH
CALL @hashc
LD r1,r0,#L_CH
CALL @txt_putc
JMP @si_l
si_fin:
CALL @txt_finish
LD r1,r0,#L_HASH
LD r2,r0,#L_LEN
CALL @q2_macro
CMP r2,r0
JMP[EQ] @si_kw
ST r1,r0,#L_VAL
MOVI r1,2
ST r1,r0,#L_KIND
JMP @si_d
si_kw:
LD r1,r0,#L_HASH
CALL @kw_lookup
CMP r1,r0
JMP[EQ] @si_id
MOVI r2,#KW_ALIAS_BASE
CMP r1,r2
JMP[GT] @si_alias
ST r1,r0,#L_VAL
MOVI r1,#K_KEYWORD
ST r1,r0,#L_KIND
JMP @si_d
si_alias:
SUB r1,r1,r2
ST r1,r0,#L_VAL
MOVI r1,#K_PUNCT
ST r1,r0,#L_KIND
JMP @si_d
si_id:
ST r0,r0,#L_VAL
MOVI r1,3
ST r1,r0,#L_KIND
si_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; kw_lookup: r1=hash -> r1=id or 0
kw_lookup:
LA r3,@kw_tab
kw_l:
LD r2,r3,0
CMP r2,r0
JMP[EQ] @kw_none
CMP r2,r1
JMP[EQ] @kw_hit
MOVI r4,2
ADD r3,r3,r4
JMP @kw_l
kw_hit:
LD r1,r3,1
RET
kw_none:
MOVI r1,0
RET

; ---- string literal ------------------------------------------------
scan_string:
ST r15,r14,0
ADD r14,r14,r13
CALL @txt_reset
CALL @lx_get
ss_l:
CALL @lx_peek
CMP r1,r0
JMP[EQ] @ss_err
MOVI r2,10
CMP r1,r2
JMP[EQ] @ss_err
MOVI r2,34
CMP r1,r2
JMP[EQ] @ss_fin
MOVI r2,92
CMP r1,r2
JMP[EQ] @ss_esc
CALL @lx_get
CALL @txt_putc
JMP @ss_l
ss_esc:
CALL @lx_get
CALL @lex_esc
CALL @txt_putc
JMP @ss_l
ss_fin:
CALL @lx_get
CALL @txt_finish
MOVI r1,4
LD r2,r0,#W_LEXWIDE
CMP r2,r0
JMP[EQ] @ss_kind
MOVI r1,#K_WSTRING
ST r0,r0,#W_LEXWIDE
ss_kind:
ST r1,r0,#L_KIND
ST r0,r0,#L_VAL
JMP @ss_d
ss_err:
CALL @txt_finish
MOVI r1,7
ST r1,r0,#L_KIND
ST r0,r0,#L_VAL
ss_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- character literal ---------------------------------------------
scan_char:
ST r15,r14,0
ADD r14,r14,r13
CALL @lx_get
CALL @lx_peek
CMP r1,r0
JMP[EQ] @sc_err
MOVI r2,10
CMP r1,r2
JMP[EQ] @sc_err
MOVI r2,39
CMP r1,r2
JMP[EQ] @sc_err
MOVI r2,92
CMP r1,r2
JMP[EQ] @sc_esc
CALL @lx_get
ST r1,r0,#L_VAL
JMP @sc_close
sc_esc:
CALL @lx_get
CALL @lex_esc
ST r1,r0,#L_VAL
sc_close:
CALL @lx_peek
MOVI r2,39
CMP r1,r2
JMP[NE] @sc_err
CALL @lx_get
MOVI r1,1
ST r1,r0,#L_LEN
MOVI r1,5
ST r1,r0,#L_KIND
JMP @sc_d
sc_err:
MOVI r1,1
ST r1,r0,#L_LEN
MOVI r1,7
ST r1,r0,#L_KIND
sc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; lex_esc: backslash already consumed; returns decoded byte in r1.
lex_esc:
ST r15,r14,0
ADD r14,r14,r13
CALL @lx_get
ST r1,r0,#L_TMP0
MOVI r2,110
CMP r1,r2
JMP[EQ] @le_n
MOVI r2,114
CMP r1,r2
JMP[EQ] @le_r
MOVI r2,116
CMP r1,r2
JMP[EQ] @le_t
MOVI r2,92
CMP r1,r2
JMP[EQ] @le_bs
MOVI r2,34
CMP r1,r2
JMP[EQ] @le_dq
MOVI r2,39
CMP r1,r2
JMP[EQ] @le_sq
MOVI r2,97
CMP r1,r2
JMP[EQ] @le_a
MOVI r2,98
CMP r1,r2
JMP[EQ] @le_b
MOVI r2,102
CMP r1,r2
JMP[EQ] @le_f
MOVI r2,118
CMP r1,r2
JMP[EQ] @le_v
MOVI r2,120
CMP r1,r2
JMP[EQ] @le_hex
MOVI r2,55
CMP r1,r2
JMP[GT] @le_plain
MOVI r2,48
CMP r1,r2
JMP[LT] @le_plain
JMP @le_oct
le_n:
MOVI r1,10
JMP @le_d
le_r:
MOVI r1,13
JMP @le_d
le_t:
MOVI r1,9
JMP @le_d
le_0:
MOVI r1,0
JMP @le_d
le_bs:
MOVI r1,92
JMP @le_d
le_dq:
MOVI r1,34
JMP @le_d
le_sq:
MOVI r1,39
JMP @le_d
le_a:
MOVI r1,7
JMP @le_d
le_b:
MOVI r1,8
JMP @le_d
le_f:
MOVI r1,12
JMP @le_d
le_v:
MOVI r1,11
JMP @le_d
le_plain:
LD r1,r0,#L_TMP0
JMP @le_d
le_hex:
MOVI r4,0
MOVI r5,0
le_hx_l:
CALL @lx_peek
CALL @hexval
MOVI r2,255
CMP r1,r2
JMP[EQ] @le_hx_d
ST r1,r0,#L_TMP1
CALL @lx_get
LD r1,r0,#L_TMP1
SHL r4,r4,4
ADD r4,r4,r1
ADD r5,r5,r13
MOVI r2,2
CMP r5,r2
JMP[LT] @le_hx_l
le_hx_d:
ADD r1,r4,r0
JMP @le_d
le_oct:
LD r4,r0,#L_TMP0
ADDI r4,r4,-48
MOVI r5,0
le_oc_l:
MOVI r2,2
CMP r5,r2
JMP[GE] @le_oc_d
CALL @lx_peek
MOVI r2,55
CMP r1,r2
JMP[GT] @le_oc_d
MOVI r2,48
CMP r1,r2
JMP[LT] @le_oc_d
CALL @lx_get
ADDI r1,r1,-48
SHL r4,r4,3
ADD r4,r4,r1
ADD r5,r5,r13
JMP @le_oc_l
le_oc_d:
ADD r1,r4,r0
le_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- punctuators ---------------------------------------------------
; p_set: r1=id r2=len -> stores, then consumes len bytes.
p_set:
ST r1,r0,#L_VAL
ST r2,r0,#L_LEN
ST r2,r0,#L_TMP3
MOVI r1,6
ST r1,r0,#L_KIND
p_cons:
LD r2,r0,#L_TMP3
CMP r2,r0
JMP[EQ] @p_cd
ST r15,r14,0
ADD r14,r14,r13
CALL @lx_get
SUB r14,r14,r13
LD r15,r14,0
LD r2,r0,#L_TMP3
SUB r2,r2,r13
ST r2,r0,#L_TMP3
JMP @p_cons
p_cd:
RET

scan_punct:
ST r15,r14,0
ADD r14,r14,r13
MOVI r10,0
CALL @peekn
ST r1,r0,#L_TMP0
MOVI r10,1
CALL @peekn
ST r1,r0,#L_TMP1
MOVI r10,2
CALL @peekn
ST r1,r0,#L_TMP2
LD r1,r0,#L_TMP0
MOVI r2,61
CMP r1,r2
JMP[EQ] @sp_eq
MOVI r2,33
CMP r1,r2
JMP[EQ] @sp_bang
MOVI r2,60
CMP r1,r2
JMP[EQ] @sp_lt
MOVI r2,62
CMP r1,r2
JMP[EQ] @sp_gt
MOVI r2,38
CMP r1,r2
JMP[EQ] @sp_amp
MOVI r2,124
CMP r1,r2
JMP[EQ] @sp_bar
MOVI r2,43
CMP r1,r2
JMP[EQ] @sp_plus
MOVI r2,45
CMP r1,r2
JMP[EQ] @sp_minus
MOVI r2,42
CMP r1,r2
JMP[EQ] @sp_star
MOVI r2,47
CMP r1,r2
JMP[EQ] @sp_slash
MOVI r2,37
CMP r1,r2
JMP[EQ] @sp_pct
MOVI r2,94
CMP r1,r2
JMP[EQ] @sp_caret
JMP @sp_single
sp_eq:
LD r2,r0,#L_TMP1
MOVI r3,61
CMP r2,r3
JMP[NE] @sp_one_eq
MOVI r1,7
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_one_eq:
MOVI r1,6
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_bang:
LD r2,r0,#L_TMP1
MOVI r3,61
CMP r2,r3
JMP[NE] @sp_one_bang
MOVI r1,8
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_one_bang:
MOVI r1,21
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_lt:
LD r2,r0,#L_TMP1
MOVI r3,60
CMP r2,r3
JMP[NE] @sp_lt_eq
LD r3,r0,#L_TMP2
MOVI r4,61
CMP r3,r4
JMP[NE] @sp_shl
MOVI r1,29
MOVI r2,3
CALL @p_set
JMP @sp_d
sp_shl:
MOVI r1,13
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_lt_eq:
MOVI r3,61
CMP r2,r3
JMP[NE] @sp_one_lt
MOVI r1,11
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_one_lt:
MOVI r1,9
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_gt:
LD r2,r0,#L_TMP1
MOVI r3,62
CMP r2,r3
JMP[NE] @sp_gt_eq
LD r3,r0,#L_TMP2
MOVI r4,61
CMP r3,r4
JMP[NE] @sp_shr
MOVI r1,30
MOVI r2,3
CALL @p_set
JMP @sp_d
sp_shr:
MOVI r1,14
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_gt_eq:
MOVI r3,61
CMP r2,r3
JMP[NE] @sp_one_gt
MOVI r1,12
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_one_gt:
MOVI r1,10
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_amp:
LD r2,r0,#L_TMP1
MOVI r3,38
CMP r2,r3
JMP[EQ] @sp_amp2
MOVI r3,61
CMP r2,r3
JMP[EQ] @sp_ampeq
MOVI r1,17
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_amp2:
MOVI r1,15
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_ampeq:
MOVI r1,31
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_bar:
LD r2,r0,#L_TMP1
MOVI r3,124
CMP r2,r3
JMP[EQ] @sp_bar2
MOVI r3,61
CMP r2,r3
JMP[EQ] @sp_bareq
MOVI r1,18
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_bar2:
MOVI r1,16
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_bareq:
MOVI r1,32
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_plus:
LD r2,r0,#L_TMP1
MOVI r3,43
CMP r2,r3
JMP[EQ] @sp_plus2
MOVI r3,61
CMP r2,r3
JMP[EQ] @sp_pluseq
MOVI r1,1
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_plus2:
MOVI r1,22
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_pluseq:
MOVI r1,24
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_minus:
LD r2,r0,#L_TMP1
MOVI r3,45
CMP r2,r3
JMP[EQ] @sp_minus2
MOVI r3,61
CMP r2,r3
JMP[EQ] @sp_minuseq
MOVI r3,62
CMP r2,r3
JMP[EQ] @sp_arrow
MOVI r1,2
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_minus2:
MOVI r1,23
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_minuseq:
MOVI r1,25
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_arrow:
MOVI r1,34
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_star:
LD r2,r0,#L_TMP1
MOVI r3,61
CMP r2,r3
JMP[NE] @sp_one_star
MOVI r1,26
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_one_star:
MOVI r1,3
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_slash:
LD r2,r0,#L_TMP1
MOVI r3,61
CMP r2,r3
JMP[NE] @sp_one_slash
MOVI r1,27
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_one_slash:
MOVI r1,4
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_pct:
LD r2,r0,#L_TMP1
MOVI r3,61
CMP r2,r3
JMP[NE] @sp_one_pct
MOVI r1,28
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_one_pct:
MOVI r1,5
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_caret:
LD r2,r0,#L_TMP1
MOVI r3,61
CMP r2,r3
JMP[NE] @sp_one_caret
MOVI r1,33
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_one_caret:
MOVI r1,19
MOVI r2,1
CALL @p_set
JMP @sp_d
sp_single:
LD r1,r0,#L_TMP0
MOVI r2,126
CMP r1,r2
JMP[EQ] @sp_tilde
MOVI r2,63
CMP r1,r2
JMP[EQ] @sp_quest
MOVI r2,58
CMP r1,r2
JMP[EQ] @sp_colon
MOVI r2,44
CMP r1,r2
JMP[EQ] @sp_comma
MOVI r2,59
CMP r1,r2
JMP[EQ] @sp_semi
MOVI r2,40
CMP r1,r2
JMP[EQ] @sp_lp
MOVI r2,41
CMP r1,r2
JMP[EQ] @sp_rp
MOVI r2,91
CMP r1,r2
JMP[EQ] @sp_lb
MOVI r2,93
CMP r1,r2
JMP[EQ] @sp_rb
MOVI r2,123
CMP r1,r2
JMP[EQ] @sp_lc
MOVI r2,125
CMP r1,r2
JMP[EQ] @sp_rc
MOVI r2,35
CMP r1,r2
JMP[EQ] @sp_hash
MOVI r2,46
CMP r1,r2
JMP[EQ] @sp_dot
MOVI r1,1
MOVI r2,1
CALL @p_set
MOVI r1,7
ST r1,r0,#L_KIND
JMP @sp_d
sp_tilde:
MOVI r1,20
JMP @sp_one
sp_quest:
MOVI r1,35
JMP @sp_one
sp_colon:
LD r2,r0,#L_TMP1
MOVI r3,58
CMP r2,r3
JMP[NE] @sp_colon1
MOVI r1,45
MOVI r2,2
CALL @p_set
JMP @sp_d
sp_colon1:
MOVI r1,36
JMP @sp_one
sp_comma:
MOVI r1,37
JMP @sp_one
sp_semi:
MOVI r1,38
JMP @sp_one
sp_lp:
MOVI r1,39
JMP @sp_one
sp_rp:
MOVI r1,40
JMP @sp_one
sp_lb:
MOVI r1,41
JMP @sp_one
sp_rb:
MOVI r1,42
JMP @sp_one
sp_lc:
MOVI r1,43
JMP @sp_one
sp_rc:
MOVI r1,44
JMP @sp_one
sp_hash:
MOVI r1,45
JMP @sp_one
sp_dot:
MOVI r1,46
sp_one:
MOVI r2,1
CALL @p_set
sp_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- output hook + constant tables --------------------------------
ncc_out:
.word 0
ncc_fd:
.word 0
k_fnv0:
.word 0x811C9DC5
k_fnvp:
.word 0x01000193
kw_tab:
.word 0x923FA396, 1
.word 0xC9648178, 2
.word 0x9B2538B1, 3
.word 0xA84C031D, 4
.word 0x664FD1D4, 5
.word 0xB1727E44, 6
.word 0x933B5BDE, 7
.word 0x621CD814, 8
.word 0xA0EB0F08, 9
.word 0xBDBF5BF0, 10
.word 0x816CB000, 11
.word 0x9087DDB7, 12
.word 0xA6C45D85, 13
.word 0xACF38390, 14
.word 0xF5A30FE6, 15
.word 0x39386E06, 16
.word 0x95E97E5E, 17
.word 0xC2ECDF53, 18
.word 0x2D6871C0, 19
.word 0x85EE37BF, 20
.word 0xBA226BD5, 21
.word 0xB5712015, 22
.word 0x6EE13AFD, 23
.word 0xD290C23B, 24
.word 0x92C2BE20, 25
.word 0x93E05F71, 26
.word 0x221EDE24, 27
.word 0xDBDED6F4, 28
.word 0x0C547726, 29
.word 0x48B5725F, 30
.word 0x94E1036D, 31
.word 0x0DC628CE, 32
.word 0xC2CB5034, 33
.word 0xFDD57AE5, 34
.word 0xAE76E4A2, 35
.word 0x505E61EF, 36
.word 0x4D81E832, 37
.word 0x6AA4A81B, 38
.word 0x10D4792F, 39
.word 0x3974EFA7, 40
.word 0xFF2BDAB7, 41
.word 0x1D0E8DBE, 42
.word 0x5AA35603, 43
.word 0xFB9673DE, 36
.word 0xC919731F, 37
.word 0xEC3C3C7A, 38
.word 0xCD3C1AA1, 42
.word 0x28999611, 48
.word 0x67C2444A, 49
.word 0xA7226423, 44
.word 0x13251E95, 45
.word 0x44E4E5F2, 46
.word 0x676A80DC, 47
.word 0x0F29C2A6, 115
.word 0x5D342984, 116
.word 0x29B19C8A, 121
.word 0xB7B4AFBD, 108
.word 0x437C3109, 117
.word 0xB3D6D26D, 118
.word 0xCC6BDB7E, 119
.word 0xBEEDB7F2, 120
.word 0xAB3E0BFF, 50
.word 0xCC909380, 51
.word 0x62CB0D0C, 52
.word 0x1E54727D, 53
.word 0x5D967EBC, 54
.word 0

; ================================================================== IR EMITTER
; ir_emit: r1=opcode r2=operand. Two words per instruction.
ir_emit:
ST r15,r14,0
ADD r14,r14,r13
LD r3,r0,#W_IRPC
LA r4,#NCC_IREND
CMP r3,r4
JMP[LT] @ie_ok
MOVI r1,1
JMP @ncc_err
ie_ok:
ST r1,r3,0
ST r2,r3,1
ADDI r3,r3,2
ST r3,r0,#W_IRPC
SUB r14,r14,r13
LD r15,r14,0
RET
; ir_op: r1=opcode, operand 0
ir_op:
MOVI r2,0
JMP @ir_emit
; ir_here -> r1 = current IR word address
ir_here:
LD r1,r0,#W_IRPC
RET
; ir_patch: r1=instruction word address, r2=operand
ir_patch:
ST r2,r1,1
RET

; ================================================================== TOKENS
; tok_copy: r1=dst r2=src
tok_copy:
ST r15,r14,0
ADD r14,r14,r13
MOVI r3,#TKSZ
BCOPY r1,r2,r3
SUB r14,r14,r13
LD r15,r14,0
RET

ncc_np_init:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_HAVE
CALL @p_adv
SUB r14,r14,r13
LD r15,r14,0
RET

; p_adv: consume lookahead or lex directly into TKA
p_adv:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_HAVE
CMP r1,r0
JMP[EQ] @pa_lex
LA r1,#W_TKA
LA r2,#W_TKB
CALL @tok_copy
ST r0,r0,#W_HAVE
JMP @pa_d
pa_lex:
LA r1,#W_TKA
CALL @lx_lex
pa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_peek: lex the next token into TKB (once)
p_peek:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_HAVE
CMP r1,r0
JMP[NE] @pp_primary_done
LA r1,#W_TKB
CALL @lx_lex
MOVI r1,1
ST r1,r0,#W_HAVE
pp_primary_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_at_p: r1=punctuator id -> r1=1 if current token is it
p_at_p:
LD r2,r0,#W_TKA
MOVI r3,6
CMP r2,r3
JMP[NE] @pap_n
LD r2,r0,#W_TKA+1
CMP r1,r2
JMP[NE] @pap_n
MOVI r1,1
RET
pap_n:
MOVI r1,0
RET
; p_at_k: r1=keyword id
p_at_k:
LD r2,r0,#W_TKA
MOVI r3,8
CMP r2,r3
JMP[NE] @pak_n
LD r2,r0,#W_TKA+1
CMP r1,r2
JMP[NE] @pak_n
MOVI r1,1
RET
pak_n:
MOVI r1,0
RET
; p_at_kind: r1=kind
p_at_kind:
LD r2,r0,#W_TKA
CMP r1,r2
JMP[NE] @pakd_n
MOVI r1,1
RET
pakd_n:
MOVI r1,0
RET
; p_take_p: r1=id -> r1=1 if consumed
p_take_p:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#L_TMP0
CALL @p_at_p
CMP r1,r0
JMP[EQ] @ptp_n
CALL @p_adv
MOVI r1,1
JMP @ptp_d
ptp_n:
MOVI r1,0
ptp_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_err: r1=code -> diagnostic and halt (uses current token line)
p_err:
LD r2,r0,#W_TKA+4
ST r2,r0,#L_LINE
JMP @ncc_err

; p_expect_p: r1=id r2=error code
p_expect_p:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,#L_TMP0
CALL @p_at_p
CMP r1,r0
JMP[NE] @pep_ok
LD r1,r0,#L_TMP0
CALL @p_err
pep_ok:
CALL @p_adv
SUB r14,r14,r13
LD r15,r14,0
RET
; p_expect_kind: r1=kind r2=code
p_expect_kind:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,#L_TMP0
CALL @p_at_kind
CMP r1,r0
JMP[NE] @pek_ok
LD r1,r0,#L_TMP0
CALL @p_err
pek_ok:
CALL @p_adv
SUB r14,r14,r13
LD r15,r14,0
RET

; std_type_info_ahead: current token ident "std" -> r1=1 when the next two
; tokens are "::" "type_info" (current token/lookahead state unchanged).
std_type_info_ahead:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; local -1 holds the result
LA r2,@ncc_s_std
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @stia_no
CALL @p_lex_save
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @stia_restore_no
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @stia_restore_no
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @stia_restore_no
LA r2,@ncc_s_type_info
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @stia_restore_no
CALL @p_lex_restore
MOVI r1,1
ST r1,r14,-1
JMP @stia_d
stia_restore_no:
CALL @p_lex_restore
stia_no:
ST r0,r14,-1
stia_d:
LD r1,r14,-1
ADDI r14,r14,-1
SUB r14,r14,r13
LD r15,r14,0
RET

; peek_std_type_info: current token is a prefix and lookahead W_TKB is "std";
; r1=1 when the lookahead tokens are std :: type_info. Parser state unchanged.
peek_std_type_info:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
CALL @p_lex_save
CALL @p_adv
; current token should now be the lookahead identifier "std"
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @psti_no
LA r2,@ncc_s_std
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @psti_no
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @psti_no
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @psti_no
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @psti_no
LA r2,@ncc_s_type_info
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @psti_no
MOVI r1,1
ST r1,r14,-1
JMP @psti_restore
psti_no:
ST r0,r14,-1
psti_restore:
CALL @p_lex_restore
LD r1,r14,-1
ADDI r14,r14,-1
SUB r14,r14,r13
LD r15,r14,0
RET

p_is_type:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pit_norm
LA r2,@ncc_s_std
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pit_norm
CALL @std_type_info_ahead
CMP r1,r0
JMP[NE] @pit_d
pit_norm:
LA r1,#W_TKA
CALL @p_tok_is_type
pit_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_tok_is_type:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TKPTR
LD r2,r1,#TK_KIND
MOVI r3,#K_KEYWORD
CMP r2,r3
JMP[NE] @ptit_ident
LD r1,r1,#TK_VAL
CALL @kw_is_type
JMP @ptit_d
ptit_ident:
MOVI r3,#K_IDENT
CMP r2,r3
JMP[NE] @ptit_n
MOVI r1,#SK_TYPE
LD r2,r0,#W_TKPTR
CALL @sym_find_tok
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @ptit_n
MOVI r1,1
JMP @ptit_d
ptit_n:
MOVI r1,0
ptit_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; kw_is_type: r1=keyword id -> 1 for type/qualifier words
kw_is_type:
MOVI r2,4
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,9
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,13
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,17
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,18
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,21
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,22
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,29
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,30
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,5
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,12
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,19
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,24
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,31
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,33
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,34
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,35
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,1
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,11
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,25
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,#KW_CLASS
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,27
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,28
CMP r1,r2
JMP[EQ] @kit_y
; C11: _Alignas, _Noreturn, _Atomic, _Thread_local start declarations
MOVI r2,#KW_ALIGNAS
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,#KW_NORETURN
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,#KW_ATOMIC
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,#KW_THREAD_LOCAL
CMP r1,r2
JMP[EQ] @kit_y
MOVI r2,#KW_CONSTEXPR
CMP r1,r2
JMP[EQ] @kit_y
MOVI r1,0
RET
kit_y:
MOVI r1,1
RET

; p_typespec: parse declaration specifiers -> r1 = type id, W_SCLASS set
p_typespec:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_SCLASS
ST r0,r0,#W_TSIGN
ST r0,r0,#W_TSHORT
ST r0,r0,#W_TLONG
ST r0,r0,#W_TLL
ST r0,r0,#W_TCHAR
ST r0,r0,#W_TVOID
ST r0,r0,#W_TFLOAT
ST r0,r0,#W_TSEEN
ST r0,r0,#W_TCONST
pts_l:
LD r1,r0,#W_TKA
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @pts_ident
LD r1,r0,#W_TKA+1
MOVI r2,#KW_AUTO
CMP r1,r2
JMP[EQ] @pts_auto
MOVI r2,#KW_REGISTER
CMP r1,r2
JMP[EQ] @pts_auto
MOVI r2,#KW_STATIC
CMP r1,r2
JMP[EQ] @pts_static
MOVI r2,#KW_EXTERN
CMP r1,r2
JMP[EQ] @pts_extern
MOVI r2,#KW_TYPEDEF
CMP r1,r2
JMP[EQ] @pts_typedef
MOVI r2,#KW_CONST
CMP r1,r2
JMP[EQ] @pts_const
MOVI r2,#KW_CONSTEXPR
CMP r1,r2
JMP[EQ] @pts_const
MOVI r2,#KW_VOLATILE
CMP r1,r2
JMP[EQ] @pts_qual
MOVI r2,#KW_INLINE
CMP r1,r2
JMP[EQ] @pts_qual
MOVI r2,#KW_RESTRICT
CMP r1,r2
JMP[EQ] @pts_qual
MOVI r2,#KW_BOOL
CMP r1,r2
JMP[EQ] @pts_bool
MOVI r2,#KW_NORETURN
CMP r1,r2
JMP[EQ] @pts_qual
MOVI r2,#KW_THREAD_LOCAL
CMP r1,r2
JMP[EQ] @pts_static
MOVI r2,#KW_ATOMIC
CMP r1,r2
JMP[EQ] @pts_atomic
MOVI r2,#KW_ALIGNAS
CMP r1,r2
JMP[EQ] @pts_alignas
MOVI r2,#KW_SIGNED
CMP r1,r2
JMP[EQ] @pts_signed
MOVI r2,#KW_UNSIGNED
CMP r1,r2
JMP[EQ] @pts_unsigned
MOVI r2,#KW_CHAR
CMP r1,r2
JMP[EQ] @pts_char
MOVI r2,#KW_SHORT
CMP r1,r2
JMP[EQ] @pts_short
MOVI r2,#KW_LONG
CMP r1,r2
JMP[EQ] @pts_long
MOVI r2,#KW_INT
CMP r1,r2
JMP[EQ] @pts_int
MOVI r2,#KW_FLOAT
CMP r1,r2
JMP[EQ] @pts_float
MOVI r2,#KW_DOUBLE
CMP r1,r2
JMP[EQ] @pts_double
MOVI r2,#KW_VOID
CMP r1,r2
JMP[EQ] @pts_void
MOVI r2,#KW_ENUM
CMP r1,r2
JMP[EQ] @pts_enum
MOVI r2,#KW_STRUCT
CMP r1,r2
JMP[NE] @pts_chkclass
ST r0,r0,#W_TMPCLASS
JMP @pts_struct
pts_chkclass:
MOVI r2,#KW_CLASS
CMP r1,r2
JMP[NE] @pts_chkunion
MOVI r2,1
ST r2,r0,#W_TMPCLASS
JMP @pts_struct
pts_chkunion:
MOVI r2,#KW_UNION
CMP r1,r2
JMP[NE] @pts_choose
ST r0,r0,#W_TMPCLASS
JMP @pts_union
pts_auto:
MOVI r1,4
ST r1,r0,#W_SCLASS
JMP @pts_skip
pts_static:
MOVI r1,1
ST r1,r0,#W_SCLASS
JMP @pts_skip
pts_extern:
MOVI r1,2
ST r1,r0,#W_SCLASS
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @pts_l
CALL @p_adv
JMP @pts_l
pts_typedef:
MOVI r1,3
ST r1,r0,#W_SCLASS
JMP @pts_skip
pts_qual:
JMP @pts_skip
pts_atomic:
CALL @p_adv
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pts_l
CALL @p_adv
CALL @p_typespec
CALL @p_ptr_suffix
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
JMP @pts_ret
pts_alignas:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
LD r1,r0,#W_ALIGNAS
ST r1,r14,0
ADD r14,r14,r13
CALL @p_is_type
CMP r1,r0
JMP[EQ] @pta_expr
CALL @p_typespec
CALL @p_ptr_suffix
CALL @ty_align
JMP @pta_have
pta_expr:
CALL @p_cexpr
pta_have:
ST r1,r0,#W_TMP
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r2,r0,#W_TMP
SUB r14,r14,r13
LD r1,r14,0
CMP r2,r1
JMP[LE] @pta_keep
ST r2,r0,#W_ALIGNAS
JMP @pts_l
pta_keep:
ST r1,r0,#W_ALIGNAS
JMP @pts_l
pts_const:
MOVI r1,1
ST r1,r0,#W_TCONST
JMP @pts_skip
pts_bool:
CALL @p_adv
MOVI r1,#T_BOOL
JMP @pts_ret
pts_signed:
MOVI r1,1
ST r1,r0,#W_TSIGN
MOVI r1,1
ST r1,r0,#W_TSEEN
JMP @pts_skip
pts_unsigned:
MOVI r1,2
ST r1,r0,#W_TSIGN
MOVI r1,1
ST r1,r0,#W_TSEEN
JMP @pts_skip
pts_int:
MOVI r1,1
ST r1,r0,#W_TSEEN
JMP @pts_skip
pts_char:
MOVI r1,1
ST r1,r0,#W_TCHAR
MOVI r1,1
ST r1,r0,#W_TSEEN
JMP @pts_skip
pts_short:
MOVI r1,1
ST r1,r0,#W_TSHORT
MOVI r1,1
ST r1,r0,#W_TSEEN
JMP @pts_skip
pts_long:
LD r2,r0,#W_TLONG
CMP r2,r0
JMP[EQ] @pts_long1
MOVI r2,1
ST r2,r0,#W_TLL
pts_long1:
MOVI r1,1
ST r1,r0,#W_TLONG
MOVI r1,1
ST r1,r0,#W_TSEEN
JMP @pts_skip
pts_float:
MOVI r1,1
ST r1,r0,#W_TFLOAT
MOVI r1,1
ST r1,r0,#W_TSEEN
JMP @pts_skip
pts_double:
MOVI r1,2
ST r1,r0,#W_TFLOAT
MOVI r1,1
ST r1,r0,#W_TSEEN
JMP @pts_skip
pts_void:
MOVI r1,1
ST r1,r0,#W_TVOID
MOVI r1,1
ST r1,r0,#W_TSEEN
JMP @pts_skip
pts_enum:
CALL @p_enum_spec
JMP @pts_ret
pts_struct:
MOVI r1,#TY_STRUCT
CALL @p_struct_spec
JMP @pts_ret
pts_union:
MOVI r1,#TY_UNION
CALL @p_struct_spec
JMP @pts_ret
pts_skip:
CALL @p_adv
JMP @pts_l
pts_ident:
; contextual std::type_info type name
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pts_ident_norm
LA r2,@ncc_s_std
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pts_ident_norm
CALL @p_lex_save
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pts_ti_restore
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @pts_ti_restore
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pts_ti_restore
LA r2,@ncc_s_type_info
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pts_ti_restore
CALL @p_adv
MOVI r1,#T_TYPEINFO
ST r1,r0,#W_TY_ID
LD r1,r0,#W_TY_ID
JMP @pts_ret
pts_ti_restore:
CALL @p_lex_restore
pts_ident_norm:
LD r1,r0,#W_TSEEN
CMP r1,r0
JMP[NE] @pts_choose
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pts_choose
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pts_choose
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x80000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @pts_td_nc
MOVI r2,1
ST r2,r0,#W_TCONST
pts_td_nc:
LD r1,r1,#SY_TYPE
ST r1,r0,#W_TY_ID
CALL @p_adv
LD r1,r0,#W_TY_ID
JMP @pts_ret
pts_choose:
LD r1,r0,#W_TVOID
CMP r1,r0
JMP[EQ] @pts_notvoid
MOVI r1,#T_VOID
JMP @pts_ret
pts_notvoid:
LD r1,r0,#W_TFLOAT
MOVI r2,1
CMP r1,r2
JMP[NE] @pts_notf1
MOVI r1,#T_FLOAT
JMP @pts_ret
pts_notf1:
MOVI r2,2
CMP r1,r2
JMP[NE] @pts_notf2
MOVI r1,#T_DOUBLE
JMP @pts_ret
pts_notf2:
LD r1,r0,#W_TCHAR
CMP r1,r0
JMP[EQ] @pts_notchar
LD r1,r0,#W_TSIGN
MOVI r2,2
CMP r1,r2
JMP[EQ] @pts_uchar
MOVI r1,#T_CHAR
JMP @pts_ret
pts_uchar:
MOVI r1,#T_UCHAR
JMP @pts_ret
pts_notchar:
LD r1,r0,#W_TSHORT
CMP r1,r0
JMP[EQ] @pts_notshort
LD r1,r0,#W_TSIGN
MOVI r2,2
CMP r1,r2
JMP[EQ] @pts_ushort
MOVI r1,#T_SHORT
JMP @pts_ret
pts_ushort:
MOVI r1,#T_USHORT
JMP @pts_ret
pts_notshort:
LD r1,r0,#W_TLL
CMP r1,r0
JMP[NE] @pts_ll
LD r1,r0,#W_TLONG
CMP r1,r0
JMP[EQ] @pts_notlong
LD r1,r0,#W_TSIGN
MOVI r2,2
CMP r1,r2
JMP[EQ] @pts_ulong
MOVI r1,#T_LONG
JMP @pts_ret
pts_ulong:
MOVI r1,#T_ULONG
JMP @pts_ret
pts_ll:
LD r1,r0,#W_TSIGN
MOVI r2,2
CMP r1,r2
JMP[EQ] @pts_ull
MOVI r1,#T_LONGLONG
JMP @pts_ret
pts_ull:
MOVI r1,#T_ULONGLONG
JMP @pts_ret
pts_notlong:
LD r1,r0,#W_TSIGN
MOVI r2,2
CMP r1,r2
JMP[EQ] @pts_uint
MOVI r1,#T_INT
JMP @pts_ret
pts_uint:
MOVI r1,#T_UINT
pts_ret:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_memptr_pending: current token is IDENT followed by '::' and '*' ->
; r1=1 without consuming input, for declarations like "int C::*p".
p_memptr_pending:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pmpnd_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pmpnd_no
LD r1,r0,#W_TKB+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @pmpnd_no
CALL @p_lex_save
CALL @p_adv
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pmpnd_restore
LD r1,r0,#W_TKA+1
MOVI r2,#P_STAR
CMP r1,r2
JMP[NE] @pmpnd_restore
CALL @p_lex_restore
MOVI r1,1
JMP @pmpnd_d
pmpnd_restore:
CALL @p_lex_restore
pmpnd_no:
MOVI r1,0
pmpnd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_ptr_suffix: r1=base -> type with all leading '*' applied
p_ptr_suffix:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#R_T0
pps_l:
MOVI r1,#P_STAR
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pps_refchk
CALL @p_adv
; capture const on the pointed-to type for this pointer layer, then drop
; the top-level declaration qualifier tracked for a later reference wrapper
LD r2,r0,#W_TCONST
ST r2,r0,#W_PTR_CONST
ST r0,r0,#W_TCONST
pps_q:
MOVI r1,#KW_CONST
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pps_q_notconst
MOVI r1,1
ST r1,r0,#W_TCONST
JMP @pps_qadv
pps_q_notconst:
MOVI r1,#KW_VOLATILE
CALL @p_at_k
CMP r1,r0
JMP[NE] @pps_qadv
MOVI r1,#KW_RESTRICT
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pps_go
pps_qadv:
CALL @p_adv
JMP @pps_q
pps_go:
LD r1,r0,#R_T0
LD r2,r0,#W_PTR_CONST
CMP r2,r0
JMP[NE] @pps_go_const
CALL @ty_ptr
JMP @pps_go_set
pps_go_const:
CALL @ty_ptr_const
pps_go_set:
ST r1,r0,#R_T0
JMP @pps_l
pps_refchk:
; C++ rvalue reference declarator: '&&' wraps the type in a TY_REF rref
; type, preserving referent const qualification in the sign flag
MOVI r1,#P_LAND
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pps_ref_lval
CALL @p_adv
LD r1,r0,#R_T0
LD r2,r0,#W_TCONST
CMP r2,r0
JMP[NE] @pps_rref_const
CALL @ty_rref
JMP @pps_ref_set
pps_rref_const:
CALL @ty_crref
JMP @pps_ref_set
pps_ref_lval:
; C++ reference declarator: '&' wraps the type built so far in TY_REF
; (so "T &name" is a reference and "T *&name" a reference to a pointer)
MOVI r1,#P_AMP
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pps_memptr
CALL @p_adv
LD r1,r0,#R_T0
LD r2,r0,#W_TCONST
CMP r2,r0
JMP[NE] @pps_ref_const
CALL @ty_ref
JMP @pps_ref_set
pps_ref_const:
CALL @ty_cref
pps_ref_set:
ST r1,r0,#R_T0
JMP @pps_l
pps_memptr:
; data member pointer declarator: "T C::*name"
CALL @p_memptr_pending
CMP r1,r0
JMP[EQ] @pps_d
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pps_mp_tyok
MOVI r1,23
CALL @p_err
pps_mp_tyok:
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_MP_CLS
CALL @p_adv
MOVI r1,#P_COLONCOLON
MOVI r2,24
CALL @p_expect_p
MOVI r1,#P_STAR
MOVI r2,36
CALL @p_expect_p
LD r1,r0,#R_T0
LD r2,r0,#W_MP_CLS
CALL @ty_memptr
ST r1,r0,#R_T0
JMP @pps_l
pps_d:
LD r1,r0,#R_T0
SUB r14,r14,r13
LD r15,r14,0
RET

; p_enum_spec
p_enum_spec:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pes_body
CALL @p_adv
pes_body:
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pes_done
CALL @p_adv
ST r0,r0,#W_ENUMVAL
pes_l:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pes_name
; C99 permits a trailing comma before the closing brace
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pes_rbrace
MOVI r1,63
CALL @p_err
pes_name:
MOVI r1,#SK_ENUM
CALL @sym_get_cur
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_ENUMVAL
ST r1,r0,#W_TY_ID
MOVI r1,#P_ASSIGN
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pes_noval
CALL @p_cexpr
ST r1,r0,#W_TY_ID
JMP @pes_set
pes_noval:
LD r1,r0,#W_ENUMVAL
ST r1,r0,#W_TY_ID
pes_set:
; the symbol takes this enumerator's value; the next implicit value is +1
LD r1,r0,#W_TY_ID
ADD r2,r1,r13
ST r2,r0,#W_ENUMVAL
SUB r14,r14,r13
LD r1,r14,0
CALL @sym_entry
LD r2,r0,#W_TY_ID
ST r2,r1,#SY_AUX
MOVI r2,#T_INT
ST r2,r1,#SY_TYPE
MOVI r2,4
ST r2,r1,#SY_SIZE
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pes_l
pes_rbrace:
MOVI r1,#P_RBRACE
MOVI r2,64
CALL @p_expect_p
pes_done:
MOVI r1,#T_INT
SUB r14,r14,r13
LD r15,r14,0
RET

; p_struct_spec: r1=TY_STRUCT/TY_UNION -> type id (full parser below)
; p_struct_spec: r1=TY_STRUCT/TY_UNION -> type id
; p_struct_spec: r1=TY_STRUCT/TY_UNION -> type id
p_struct_spec:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_STRUCTKIND
; save the caller's W_STRUCTID so tag references/nested definitions do not
; clobber an enclosing class's member table while it is being parsed
LD r1,r0,#W_STRUCTID
ST r1,r14,0
ADD r14,r14,r13
ST r0,r0,#W_STRUCTID
ST r0,r0,#W_STAG
ST r0,r0,#W_BASE_TYPE
ST r0,r0,#W_BTMP_N
LD r1,r0,#W_TMPCLASS
ST r1,r0,#W_BASE_ACCESS
ST r1,r0,#W_BASE_FIRSTACC
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pss_tag_done
MOVI r1,#SK_TYPE
CALL @sym_get_cur
ST r1,r0,#W_STAG
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_STRUCTID
CALL @p_adv
pss_tag_done:
; optional base-clause: ": [access] Base [, [access] Base]*"
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pss_no_base_clause
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLON
CMP r1,r2
JMP[NE] @pss_no_base_clause
CALL @p_adv
pss_base_l:
LD r1,r0,#W_TMPCLASS
ST r1,r0,#W_BASE_ACCESS
LD r1,r0,#W_TKA
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @pss_base_ty
LD r1,r0,#W_TKA+1
MOVI r3,#KW_PUBLIC
CMP r1,r3
JMP[EQ] @pss_base_pub
MOVI r3,#KW_PRIVATE
CMP r1,r3
JMP[EQ] @pss_base_priv
MOVI r3,#KW_PROTECTED
CMP r1,r3
JMP[NE] @pss_base_bad
MOVI r2,2
ST r2,r0,#W_BASE_ACCESS
CALL @p_adv
JMP @pss_base_ty
pss_base_pub:
ST r0,r0,#W_BASE_ACCESS
CALL @p_adv
JMP @pss_base_ty
pss_base_priv:
MOVI r2,1
ST r2,r0,#W_BASE_ACCESS
CALL @p_adv
pss_base_ty:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pss_base_bad
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pss_base_bad
CALL @sym_entry
LD r1,r1,#SY_TYPE
; append temporary base record [type, access, offset, 0]
LD r2,r0,#W_BTMP_N
SHL r3,r2,2
LA r4,#NCC_BTMP
ADD r4,r4,r3
ST r1,r4,0
LD r3,r0,#W_BASE_ACCESS
ST r3,r4,1
ST r0,r4,2
ST r0,r4,3
; remember the first base in legacy globals
CMP r2,r0
JMP[NE] @pss_base_notfirst
ST r1,r0,#W_BASE_TYPE
ST r3,r0,#W_BASE_FIRSTACC
pss_base_notfirst:
ADD r2,r2,r13
ST r2,r0,#W_BTMP_N
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pss_no_base_clause
LD r1,r0,#W_TKA+1
MOVI r2,#P_COMMA
CMP r1,r2
JMP[NE] @pss_no_base_clause
CALL @p_adv
JMP @pss_base_l
pss_base_bad:
MOVI r1,23
CALL @p_err
pss_no_base_clause:
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pss_no_body
; a definition body reuses a forward-declared tag's type id so earlier
; pointers/references/parameter and conversion-operator declarations refer
; to the same completed class type; anonymous definitions get a fresh type
pss_have_type:
LD r1,r0,#W_STRUCTID
CMP r1,r0
JMP[NE] @pss_reuse_type
LD r1,r0,#W_STRUCTKIND
CALL @ty_struct
ST r1,r0,#W_STRUCTID
LD r2,r0,#W_STAG
CMP r2,r0
JMP[EQ] @pss_type_ok
ADD r1,r2,r0
CALL @sym_entry
LD r2,r0,#W_STRUCTID
ST r2,r1,#SY_TYPE
JMP @pss_type_ok
pss_reuse_type:
LD r2,r0,#W_STRUCTID
SHL r2,r2,3
LA r3,#NCC_TYPEB
ADD r2,r2,r3
LD r1,r0,#W_STRUCTKIND
ST r1,r2,#TY_KIND
ST r0,r2,#TY_BASE
ST r0,r2,#TY_SIGN
pss_type_ok:
; save the parent table state, then this definition's type/kind/class.
; Parent state is pushed first so pss_final can pop type/kind/class first.
LD r1,r0,#W_ACCESS
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_SSIZE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_SALIGN
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_SSPKIND
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MEMBP
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_SMEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_SNMEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_SDOWN
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_STRUCTID
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_STRUCTKIND
ST r1,r14,0
ADD r14,r14,r13
; member declarations run p_typespec recursively, which clears W_SCLASS;
; preserve the outer storage class so "typedef struct {...} name;" works
LD r1,r0,#W_SCLASS
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_STRUCTKIND
ST r1,r0,#W_SSPKIND
LD r1,r0,#W_TMPCLASS
ST r1,r0,#W_ACCESS
LD r1,r0,#W_STRUCTID
CALL @ty_addr
ST r0,r1,#TY_SIZE
MOVI r2,1
ST r2,r1,#TY_ALIGN
LD r2,r0,#W_MEMBP
ST r2,r1,#TY_MEM
ST r0,r1,#TY_NMEM
ST r0,r0,#W_SSIZE
MOVI r2,1
ST r2,r0,#W_SALIGN
; direct bases: first base subobject at offset 0, additional bases follow
; in declaration order (aligned), then derived members follow them
LD r1,r0,#W_BTMP_N
CMP r1,r0
JMP[EQ] @pss_base_layout_done
; clear any stale base table pointer for this class type
LD r2,r0,#W_STRUCTID
LA r3,#NCC_BASEPTR
ADD r3,r3,r2
ST r0,r3,0
; first base at offset 0
LA r4,#NCC_BTMP
LD r1,r4,0
ST r1,r0,#W_BASE_TYPE
LD r3,r4,1
ST r3,r0,#W_BASE_FIRSTACC
LD r2,r0,#W_STRUCTID
SHL r2,r2,3
LA r3,#NCC_TYPEB
ADD r2,r2,r3
ST r1,r2,#TY_BASE
LD r3,r0,#W_BASE_FIRSTACC
ST r3,r2,#TY_SIGN
ST r0,r4,2
LD r1,r0,#W_BASE_TYPE
CALL @ty_size
ST r1,r0,#W_SSIZE
LD r1,r0,#W_BASE_TYPE
CALL @ty_align
ST r1,r0,#W_SALIGN
; lay out remaining direct bases in declaration order
MOVI r1,1
ST r1,r0,#W_BL_I
pss_base_ll:
LD r1,r0,#W_BL_I
LD r2,r0,#W_BTMP_N
CMP r1,r2
JMP[GE] @pss_base_alloc
SHL r3,r1,2
LA r4,#NCC_BTMP
ADD r4,r4,r3
ST r4,r0,#W_BL_REC
LD r2,r4,0
ST r2,r0,#W_BL_ATY
LD r1,r0,#W_BL_ATY
CALL @ty_align
ST r1,r0,#W_BL_ALIGN
LD r1,r0,#W_SSIZE
LD r2,r0,#W_BL_ALIGN
CALL @px_align_up
LD r4,r0,#W_BL_REC
ST r1,r4,2
LD r2,r0,#W_BL_ATY
CALL @ty_size
LD r4,r0,#W_BL_REC
LD r3,r4,2
ADD r3,r3,r1
ST r3,r0,#W_SSIZE
LD r1,r0,#W_BL_ALIGN
LD r2,r0,#W_SALIGN
CMP r1,r2
JMP[LE] @pss_base_lnext
ST r1,r0,#W_SALIGN
pss_base_lnext:
LD r1,r0,#W_BL_I
ADD r1,r1,r13
ST r1,r0,#W_BL_I
JMP @pss_base_ll
pss_base_alloc:
; allocate persistent base list [count, records...]
LD r5,r0,#W_BASEP
ST r5,r0,#W_BL_HDR
LD r2,r0,#W_BTMP_N
ST r2,r5,0
LD r3,r0,#W_STRUCTID
LA r4,#NCC_BASEPTR
ADD r4,r4,r3
ST r5,r4,0
ADDI r1,r5,1
LA r2,#NCC_BTMP
LD r3,r0,#W_BTMP_N
SHL r3,r3,2
BCOPY r1,r2,r3
LD r3,r0,#W_BTMP_N
SHL r3,r3,2
ADD r3,r3,r13
LD r5,r0,#W_BL_HDR
ADD r5,r5,r3
ST r5,r0,#W_BASEP
pss_base_layout_done:
; polymorphic class layout: reserve a vptr-word (vtable id) slot at offset 0
; for a virtual root, or share the polymorphic base's vptr offset.  A
; virtual class with a non-polymorphic base places its vptr after the base
; subobject (base remains at offset 0) and stores its offset in metadata.
; Multiple-base classes support one primary polymorphic base (the first
; base at offset 0) plus non-polymorphic mixins; a polymorphic non-primary
; base is currently rejected.
LD r1,r0,#W_BTMP_N
MOVI r2,1
CMP r1,r2
JMP[LE] @pss_virt_single
LD r1,r0,#W_STRUCTKIND
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pss_virt_done
MOVI r1,1
ST r1,r0,#W_BL_I
pss_virt_multi_l:
LD r1,r0,#W_BL_I
LD r2,r0,#W_BTMP_N
CMP r1,r2
JMP[GE] @pss_virt_single
SHL r3,r1,2
LA r4,#NCC_BTMP
ADD r4,r4,r3
LD r1,r4,0
CALL @virt_entry_find
CMP r1,r0
JMP[NE] @pss_virt_multi_bad
LD r1,r0,#W_BL_I
ADD r1,r1,r13
ST r1,r0,#W_BL_I
JMP @pss_virt_multi_l
pss_virt_multi_bad:
MOVI r1,92
CALL @p_err
pss_virt_single:
LD r1,r0,#W_STRUCTKIND
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pss_virt_done
CALL @class_scan_virtual
ST r1,r0,#W_VSCAN_FOUND
LD r1,r0,#W_BASE_TYPE
CMP r1,r0
JMP[EQ] @pss_virt_no_base
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @pss_virt_no_base
LD r2,r1,1
ST r2,r0,#W_VP_OFF
JMP @pss_virt_register
pss_virt_no_base:
LD r1,r0,#W_VSCAN_FOUND
CMP r1,r0
JMP[EQ] @pss_virt_done
LD r1,r0,#W_SSIZE
MOVI r2,8
CALL @px_align_up
ST r1,r0,#W_VP_OFF
ADDI r2,r1,8
ST r2,r0,#W_SSIZE
LD r1,r0,#W_SALIGN
MOVI r2,8
CMP r1,r2
JMP[GE] @pss_virt_register
MOVI r1,8
ST r1,r0,#W_SALIGN
pss_virt_register:
LD r1,r0,#W_STRUCTID
LD r2,r0,#W_VP_OFF
LD r3,r0,#W_BASE_TYPE
CALL @virt_register_class
pss_virt_done:
; outermost definitions grow up from NCC_MEMB; nested definitions grow
; down from W_MEMTOP so the parent table stays contiguous.
LD r1,r0,#W_SSDEPTH
CMP r1,r0
JMP[NE] @pss_nested_arena
MOVI r1,0
ST r1,r0,#W_SDOWN
LD r1,r0,#W_MEMBP
ST r1,r0,#W_SMEM
ST r0,r0,#W_SNMEM
JMP @pss_arena_ready
pss_nested_arena:
MOVI r1,1
ST r1,r0,#W_SDOWN
LD r1,r0,#W_MEMTOP
ST r1,r0,#W_MEMBP
ST r0,r0,#W_SMEM
ST r0,r0,#W_SNMEM
LD r1,r0,#W_STRUCTID
CALL @ty_addr
ST r0,r1,#TY_MEM
ST r0,r1,#TY_NMEM
pss_arena_ready:
LD r1,r0,#W_SSDEPTH
ADD r1,r1,r13
ST r1,r0,#W_SSDEPTH
LA r1,0xFFFFFFFF
ST r1,r0,#W_BITUNIT
ST r0,r0,#W_BITUSED
CALL @p_adv
pss_mem_l:
ST r0,r0,#W_SANON
ST r0,r0,#W_VIRT_DECL
ST r0,r0,#W_DECL_EXPLICIT
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pss_final
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pss_not_friend
LA r2,@ncc_s_friend
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pss_not_friend
CALL @pss_friend_decl
JMP @pss_mem_l
pss_not_friend:
pss_explicit_chk:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pss_not_static_assert
LA r2,@ncc_s_explicit
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pss_not_static_assert
MOVI r1,1
ST r1,r0,#W_DECL_EXPLICIT
CALL @p_adv
JMP @pss_explicit_chk
pss_not_static_assert:
LD r1,r0,#W_TKA
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @pss_virt_chk
LD r1,r0,#W_TKA+1
MOVI r2,#KW_STATIC_ASSERT
CMP r1,r2
JMP[NE] @pss_virt_chk
CALL @p_static_assert
JMP @pss_mem_l
pss_virt_chk:
LD r1,r0,#W_TKA
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @pss_ctor_chk
LD r1,r0,#W_TKA+1
MOVI r2,#KW_VIRTUAL
CMP r1,r2
JMP[NE] @pss_ctor_chk
CALL @p_adv
MOVI r1,1
ST r1,r0,#W_VIRT_DECL
pss_ctor_chk:
CALL @pss_ctor_try
CMP r1,r0
JMP[NE] @pss_mem_l
JMP @pss_access_chk
pss_access_chk:
CALL @pss_convop_try
CMP r1,r0
JMP[NE] @pss_mem_l
LD r1,r0,#W_TKA
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @pss_mem_go
LD r1,r0,#W_TKA+1
MOVI r2,#KW_PUBLIC
CMP r1,r2
JMP[EQ] @pss_access
MOVI r2,#KW_PRIVATE
CMP r1,r2
JMP[EQ] @pss_access
MOVI r2,#KW_PROTECTED
CMP r1,r2
JMP[EQ] @pss_access
JMP @pss_mem_go
pss_access:
LD r1,r0,#W_TKA+1
MOVI r2,#KW_PUBLIC
CMP r1,r2
JMP[EQ] @pss_acc_pub
MOVI r2,#KW_PRIVATE
CMP r1,r2
JMP[EQ] @pss_acc_priv
MOVI r2,2
ST r2,r0,#W_ACCESS
JMP @pss_acc_go
pss_acc_priv:
MOVI r2,1
ST r2,r0,#W_ACCESS
JMP @pss_acc_go
pss_acc_pub:
ST r0,r0,#W_ACCESS
pss_acc_go:
CALL @p_adv
MOVI r1,#P_COLON
MOVI r2,24
CALL @p_expect_p
JMP @pss_mem_l
pss_mem_go:
CALL @p_typespec
ST r1,r0,#W_STYPE
ST r1,r0,#W_SBASE
pss_mem_one:
LD r1,r0,#W_SBASE
ST r1,r0,#W_STYPE
LD r1,r0,#W_STYPE
CALL @p_ptr_suffix
ST r1,r0,#W_STYPE
; static data member declaration: static T name [= init];
LD r1,r0,#W_SCLASS
MOVI r2,1
CMP r1,r2
JMP[NE] @pss_mem_not_static
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pss_mem_not_static
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pss_static_go
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @pss_mem_not_static
pss_static_go:
MOVI r1,#SK_MEMBER
CALL @sym_get_cur
ST r1,r14,0
ADD r14,r14,r13
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_ACCESS
ST r2,r1,#SY_CLS
LD r2,r0,#W_TCONST
CMP r2,r0
JMP[EQ] @pss_static_nc
LD r2,r1,#SY_USED
LA r3,0x80000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
pss_static_nc:
CALL @p_adv
LD r1,r0,#W_STYPE
CALL @p_array_suffix
ST r1,r0,#W_STYPE
LD r1,r0,#W_STYPE
CALL @ty_size
ST r1,r0,#W_STAT_SIZE
LD r1,r0,#W_STYPE
CALL @ty_align
ST r1,r0,#W_STAT_ALIGN
LD r1,r0,#W_GLOBP
LD r2,r0,#W_STAT_ALIGN
CALL @px_align_up
ST r1,r0,#W_STAT_BASE
LD r2,r0,#W_STAT_SIZE
ADD r2,r1,r2
LA r3,#C_GLOBEND
CMP r2,r3
JMP[LT] @pss_st_room
MOVI r1,71
CALL @p_err
pss_st_room:
ST r2,r0,#W_GLOBP
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_STYPE
ST r2,r1,#SY_TYPE
LD r2,r0,#W_STAT_SIZE
ST r2,r1,#SY_SIZE
LD r2,r0,#W_STAT_BASE
ST r2,r1,#SY_AUX
MOVI r1,1
LD r2,r0,#W_STAT_BASE
LD r3,r0,#W_STAT_SIZE
CALL @p_zero_range
MOVI r1,#P_ASSIGN
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pss_st_noinit
LD r1,r0,#W_STAT_BASE
CALL @px_addr_g
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_STYPE
CALL @px_cast_stack
LD r1,r0,#W_STYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
pss_st_noinit:
ST r0,r0,#W_SANON
LD r1,r0,#W_STAT_BASE
ST r1,r0,#W_STMP
LD r1,r0,#W_STYPE
ST r1,r0,#W_STYPE
LA r1,0x40000000
ST r1,r0,#W_STBIT
JMP @pss_mem_entry
pss_mem_not_static:
CALL @pss_method_try
CMP r1,r0
JMP[NE] @pss_mem_l
CALL @pss_opasgn_try
CMP r1,r0
JMP[NE] @pss_mem_l
CALL @p_at_funcptr_decl
CMP r1,r0
JMP[EQ] @pss_mem_normal_decl
; function-pointer member: RET (*name)(params)
LD r1,r0,#W_STYPE
ST r1,r0,#W_FPRET
LD r1,r0,#W_PARAMP
ST r1,r0,#W_PARM_SAVE
ST r1,r0,#W_FPSTART
ST r0,r0,#W_FPNP
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,#P_STAR
MOVI r2,36
CALL @p_expect_p
pssfp_stars:
MOVI r1,#P_STAR
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pssfp_name
CALL @p_adv
JMP @pssfp_stars
pssfp_name:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pssfp_nm
MOVI r1,23
CALL @p_err
pssfp_nm:
MOVI r1,#SK_MEMBER
CALL @sym_get_cur
ST r1,r14,0
ADD r14,r14,r13
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_ACCESS
ST r2,r1,#SY_CLS
CALL @p_adv
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
pssfp_param_start:
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pssfp_params_done
MOVI r1,#KW_VOID
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pssfp_param_l
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pssfp_param_l
LD r1,r0,#W_TKB+1
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[NE] @pssfp_param_l
CALL @p_adv
JMP @pssfp_params_done
pssfp_param_l:
CALL @p_typespec
CALL @p_ptr_suffix
ST r1,r0,#W_FPTMP
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pssfp_noid
CALL @p_adv
pssfp_noid:
LD r2,r0,#W_PARAMP
ADD r3,r2,r0
LD r1,r0,#W_FPTMP
ST r1,r3,0
ADD r2,r2,r13
ST r2,r0,#W_PARAMP
LD r1,r0,#W_FPNP
ADD r1,r1,r13
ST r1,r0,#W_FPNP
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pssfp_param_l
pssfp_params_done:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_FPRET
LD r2,r0,#W_FPNP
CALL @ty_func
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_FPSTART
LD r2,r0,#W_FPNP
CALL @ty_func_set_params
LD r1,r0,#W_TY_TMP
CALL @ty_ptr
ST r1,r0,#W_STYPE
LD r1,r0,#W_PARM_SAVE
ST r1,r0,#W_PARAMP
JMP @pss_mem_sized
pss_mem_normal_decl:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pss_mem_name
; anonymous struct/union member: type ';'
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pss_bad_name
LD r1,r0,#W_TKA+1
MOVI r2,#P_SEMI
CMP r1,r2
JMP[EQ] @pss_mem_anon
; anonymous bit-field: type ':' width
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLON
CMP r1,r2
JMP[NE] @pss_bad_name
CALL @p_adv
CALL @p_cexpr
ST r1,r0,#W_BITW
CMP r1,r0
JMP[EQ] @pss_anon_zero
LD r1,r0,#W_BITW
CALL @p_ss_bits
JMP @pss_anon_done
pss_anon_zero:
CALL @p_ss_bits_zero
pss_anon_done:
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pss_mem_one
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
JMP @pss_mem_l
pss_mem_anon:
LD r1,r0,#W_STYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pss_anon_ok
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pss_anon_ok
MOVI r1,23
CALL @p_err
pss_anon_ok:
MOVI r1,1
ST r1,r0,#W_SANON
LA r1,0x80000000
ST r1,r0,#W_STBIT
JMP @pss_mem_plain
pss_bad_name:
MOVI r1,23
CALL @p_err
pss_mem_name:
ST r0,r0,#W_DI_DEFMARK
MOVI r1,#SK_MEMBER
CALL @sym_get_cur
ST r1,r14,0
ADD r14,r14,r13
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_ACCESS
ST r2,r1,#SY_CLS
LD r2,r0,#W_TCONST
CMP r2,r0
JMP[EQ] @pss_mem_name_nc
LD r2,r1,#SY_USED
LA r3,0x80000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
pss_mem_name_nc:
CALL @p_adv
; bit-field width?
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pss_mem_nobit
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLON
CMP r1,r2
JMP[NE] @pss_mem_nobit
CALL @p_adv
CALL @p_cexpr
ST r1,r0,#W_BITW
LD r1,r0,#W_STYPE
LD r2,r0,#W_BITW
CALL @ty_bitfield
ST r1,r0,#W_STYPE
JMP @pss_mem_sized
pss_mem_nobit:
LD r1,r0,#W_STYPE
CALL @p_array_suffix
ST r1,r0,#W_STYPE
pss_mem_sized:
LD r1,r0,#W_STYPE
CALL @ty_bitwidth
CMP r2,r0
JMP[EQ] @pss_mem_plain
LD r1,r0,#W_STYPE
CALL @ty_bitwidth
CMP r2,r0
JMP[EQ] @pss_named_zero
ST r2,r0,#W_BITS_W
LD r1,r0,#W_BITS_W
CALL @p_ss_bits
ST r1,r0,#W_STMP
ST r2,r0,#W_STBIT
JMP @pss_mem_entry
pss_named_zero:
CALL @p_ss_bits_zero
JMP @pss_anon_done
pss_mem_plain:
; member default initializer: '= expr', '= {expr}' or direct '{expr}';
; store a deferred parser snapshot at the initializer start and skip to
; the declaration semicolon.
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pss_mem_plain_nodef
LD r1,r0,#W_TKA+1
MOVI r2,#P_ASSIGN
CMP r1,r2
JMP[EQ] @pss_def_assign
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @pss_mem_plain_nodef
; direct braced default init (scalar/pointer or class constructor args)
ADDI r3,r14,-1
LD r1,r3,0
MOVI r2,1
CALL @p_member_definit_begin
JMP @pss_mem_plain_nodef
pss_def_assign:
CALL @p_adv
MOVI r2,0
LD r1,r0,#W_TKA
MOVI r3,#K_PUNCT
CMP r1,r3
JMP[NE] @pss_def_expr_chk
LD r1,r0,#W_TKA+1
MOVI r3,#P_LBRACE
CMP r1,r3
JMP[NE] @pss_def_expr_chk
MOVI r2,1
JMP @pss_def_go
pss_def_expr_chk:
MOVI r2,0
pss_def_go:
ADDI r3,r14,-1
LD r1,r3,0
CALL @p_member_definit_begin
JMP @pss_mem_plain_nodef
pss_mem_plain_nodef:
LD r1,r0,#W_SANON
CMP r1,r0
JMP[NE] @pss_mem_plain_go
ST r0,r0,#W_STBIT
LD r1,r0,#W_DI_DEFMARK
CMP r1,r0
JMP[EQ] @pss_mem_plain_go
LA r1,0x20000000
ST r1,r0,#W_STBIT
pss_mem_plain_go:
LD r1,r0,#W_STYPE
CALL @ty_size
ST r1,r0,#W_STMP
LD r1,r0,#W_STYPE
CALL @ty_align
ST r1,r0,#W_SOFF
LD r1,r0,#W_SSPKIND
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pss_union_mem
; struct: offset = align_up(size, align)
LD r1,r0,#W_SSIZE
LD r2,r0,#W_SOFF
CALL @px_align_up
ST r1,r0,#W_STMP
LD r1,r0,#W_STYPE
CALL @ty_size
ST r1,r0,#W_MSIZE
LD r1,r0,#W_STMP
LD r2,r0,#W_MSIZE
ADD r2,r1,r2
ST r2,r0,#W_SSIZE
; member offset is STMP
JMP @pss_mem_off
pss_union_mem:
MOVI r1,0
ST r1,r0,#W_STMP
LD r1,r0,#W_STYPE
CALL @ty_size
ST r1,r0,#W_MSIZE
LD r2,r0,#W_SSIZE
CMP r1,r2
JMP[LE] @pss_mem_off
ST r1,r0,#W_SSIZE
pss_mem_off:
LA r1,0xFFFFFFFF
ST r1,r0,#W_BITUNIT
ST r0,r0,#W_BITUSED
; max alignment
LD r1,r0,#W_SOFF
LD r2,r0,#W_SALIGN
CMP r1,r2
JMP[LE] @pss_align_ok
ST r1,r0,#W_SALIGN
pss_align_ok:
pss_mem_entry:
; anonymous members get a marker entry [0, offset, type, 0x80000000];
; the outermost type promotes them after its table is complete.
LD r2,r0,#W_MEMBP
LD r3,r0,#W_SDOWN
CMP r3,r0
JMP[EQ] @pme_up
ADDI r2,r2,-4
ST r2,r0,#W_MEMBP
JMP @pme_store
pme_up:
;pme_up keeps r2 as the append slot
pme_store:
LD r4,r0,#W_SANON
CMP r4,r0
JMP[EQ] @pme_pop_sym
MOVI r1,0
JMP @pme_have_sym
pme_pop_sym:
SUB r14,r14,r13
LD r1,r14,0
pme_have_sym:
ST r1,r2,0
LD r1,r0,#W_STMP
ST r1,r2,1
LD r1,r0,#W_STYPE
ST r1,r2,2
LD r1,r0,#W_STBIT
ST r1,r2,3
LD r3,r0,#W_SDOWN
CMP r3,r0
JMP[NE] @pme_noinc
ADDI r2,r2,4
ST r2,r0,#W_MEMBP
pme_noinc:
LD r1,r0,#W_SNMEM
ADD r1,r1,r13
ST r1,r0,#W_SNMEM
pme_after:
; method bodies are parsed while the class is still open: publish the
; member count/size of the up-arena (outermost) type on every append
LD r3,r0,#W_SDOWN
CMP r3,r0
JMP[NE] @pme_after_final
LD r1,r0,#W_STRUCTID
CALL @ty_addr
LD r2,r0,#W_SNMEM
ST r2,r1,#TY_NMEM
LD r2,r0,#W_SSIZE
ST r2,r1,#TY_SIZE
pme_after_final:
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pss_mem_one
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
JMP @pss_mem_l
pss_final:
CALL @p_adv
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_SCLASS
ADDI r3,r3,-1
LD r2,r3,0
ADDI r3,r3,-1
LD r1,r3,0
ST r1,r0,#W_STRUCTID
ST r2,r0,#W_STRUCTKIND
LD r1,r0,#W_SSIZE
LD r2,r0,#W_SALIGN
CALL @px_align_up
ST r1,r0,#W_SSIZE
LD r1,r0,#W_STRUCTID
CALL @ty_addr
LD r2,r0,#W_SSIZE
ST r2,r1,#TY_SIZE
LD r2,r0,#W_SALIGN
ST r2,r1,#TY_ALIGN
; down-arena table: entries were written from high to low, so reverse them
LD r3,r0,#W_SDOWN
CMP r3,r0
JMP[EQ] @pssf_up
LD r1,r0,#W_MEMBP
LD r2,r0,#W_SNMEM
CALL @mem_rev
LD r1,r0,#W_STRUCTID
CALL @ty_addr
LD r2,r0,#W_MEMBP
ST r2,r1,#TY_MEM
ST r2,r0,#W_MEMTOP
pssf_up:
LD r1,r0,#W_STRUCTID
CALL @ty_addr
LD r2,r0,#W_SNMEM
ST r2,r1,#TY_NMEM
; Anonymous members are stored as markers in the parent table and
; resolved recursively by p_member_lookup, so no post-pass is needed.
LD r1,r0,#W_SSDEPTH
SUB r1,r1,r13
ST r1,r0,#W_SSDEPTH
; nested scopes restore the parent table state; outermost scopes keep
; their end pointer so later top-level structs append after them.
; The three type/kind/class words are on top; drop them first.
LD r3,r0,#W_SDOWN
CMP r3,r0
JMP[EQ] @pssf_drop_all
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_SDOWN
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_SNMEM
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_SMEM
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ANON_OFF
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_SSPKIND
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_SALIGN
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_SSIZE
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ACCESS
; an up-arena parent resumes at its saved pointer; a down-arena parent
; must resume below the nested table just allocated.
LD r2,r0,#W_SDOWN
CMP r2,r0
JMP[NE] @pssf_parent_down
LD r1,r0,#W_ANON_OFF
ST r1,r0,#W_MEMBP
JMP @pssf_done
pssf_parent_down:
LD r1,r0,#W_MEMTOP
ST r1,r0,#W_MEMBP
JMP @pssf_done
pssf_drop_all:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
ST r0,r0,#W_ACCESS
pssf_done:
; outermost class complete: replay deferred inline method definitions so
; their bodies see every member and method declaration in the class, then
; replay deferred inline friend definitions
LD r1,r0,#W_SSDEPTH
CMP r1,r0
JMP[NE] @pssf_no_replay
LD r1,r0,#W_DEFER_N
CMP r1,r0
JMP[NE] @pssf_do_defer
LD r1,r0,#W_STRUCTID
MOVI r2,0
CALL @virt_finalize_class
JMP @pssf_chk_frd
pssf_do_defer:
LD r1,r0,#W_STRUCTID
CALL @defer_replay
pssf_chk_frd:
LD r1,r0,#W_FRDEF_N
CMP r1,r0
JMP[EQ] @pssf_no_replay
CALL @friend_replay
pssf_no_replay:
LD r1,r0,#W_STRUCTID
JMP @pss_d
pss_no_body:
LD r1,r0,#W_STRUCTID
CMP r1,r0
JMP[NE] @pss_d
LD r1,r0,#W_STRUCTKIND
CALL @ty_struct
ST r1,r0,#W_STRUCTID
LD r2,r0,#W_STAG
CMP r2,r0
JMP[EQ] @pss_d
ADD r1,r2,r0
CALL @sym_entry
LD r2,r0,#W_STRUCTID
ST r2,r1,#SY_TYPE
LD r1,r0,#W_STRUCTID
pss_d:
; restore caller W_STRUCTID while returning this type id in r1
ADDI r3,r14,-1
LD r2,r3,0
ST r2,r0,#W_STRUCTID
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; p_ss_bits_zero: start a fresh 32-bit bit-field unit
p_ss_bits_zero:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_SSIZE
MOVI r2,4
CALL @px_align_up
ST r1,r0,#W_SSIZE
LA r2,0xFFFFFFFF
ST r2,r0,#W_BITUNIT
ST r0,r0,#W_BITUSED
LD r2,r0,#W_SALIGN
MOVI r3,4
CMP r2,r3
JMP[GE] @psbz_d
ST r3,r0,#W_SALIGN
psbz_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_ss_bits: r1=width -> r1=unit offset r2=bit offset (packs into 32-bit units)
p_ss_bits:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_BITS_W
LD r2,r0,#W_BITUNIT
LA r3,0xFFFFFFFF
CMP r2,r3
JMP[EQ] @psb_new
LD r4,r0,#W_BITUSED
LD r5,r0,#W_BITS_W
ADD r4,r4,r5
MOVI r5,32
CMP r4,r5
JMP[GT] @psb_new
JMP @psb_use
psb_new:
LD r1,r0,#W_SSIZE
MOVI r2,4
CALL @px_align_up
ST r1,r0,#W_BITUNIT
ADDI r2,r1,4
ST r2,r0,#W_SSIZE
ST r0,r0,#W_BITUSED
psb_use:
LD r1,r0,#W_BITUNIT
LD r2,r0,#W_BITUSED
LD r3,r0,#W_BITUSED
LD r4,r0,#W_BITS_W
ADD r3,r3,r4
ST r3,r0,#W_BITUSED
LD r3,r0,#W_SALIGN
MOVI r4,4
CMP r3,r4
JMP[GE] @psb_ok
ST r4,r0,#W_SALIGN
psb_ok:
SUB r14,r14,r13
LD r15,r14,0
RET


; mem_rev: r1=base r2=count; reverse count 4-word member entries in place.
mem_rev:
MOVI r3,0
SUB r4,r2,r13
mr_l:
CMP r3,r4
JMP[GE] @mr_d
SHL r5,r3,2
ADD r5,r1,r5
SHL r6,r4,2
ADD r6,r1,r6
LD r7,r5,0
LD r8,r6,0
ST r8,r5,0
ST r7,r6,0
LD r7,r5,1
LD r8,r6,1
ST r8,r5,1
ST r7,r6,1
LD r7,r5,2
LD r8,r6,2
ST r8,r5,2
ST r7,r6,2
LD r7,r5,3
LD r8,r6,3
ST r8,r5,3
ST r7,r6,3
ADDI r3,r3,1
SUB r4,r4,r13
JMP @mr_l
mr_d:
RET


; member_search: recursive direct/indirect member lookup over the base
; graph. r1=class type, r2=byte offset of this class subobject from the
; original lookup object. Accumulates matches into W_MS_* globals.
member_search:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -6 r15, -5 class, -4 baseoff, -3 mem, -2 nmem, -1 index
ADDI r3,r14,-5
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @ms_kind_ok
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @ms_d
ms_kind_ok:
ADDI r3,r14,-5
LD r1,r3,0
CALL @ty_addr
LD r2,r1,#TY_MEM
ADDI r3,r14,-3
ST r2,r3,0
LD r2,r1,#TY_NMEM
ADDI r3,r14,-2
ST r2,r3,0
ADDI r3,r14,-1
ST r0,r3,0
ms_loop:
ADDI r3,r14,-1
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
CMP r1,r2
JMP[GE] @ms_bases
ADDI r3,r14,-3
LD r6,r3,0
SHL r2,r1,2
ADD r6,r6,r2
LD r1,r6,0
ST r1,r0,#W_MST_SYM
LD r1,r6,1
ST r1,r0,#W_MST_OFF
LD r1,r6,2
ST r1,r0,#W_MST_TY
LD r1,r6,3
ST r1,r0,#W_MST_FLAGS
LA r2,0x80000000
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @ms_named
; anonymous member: recurse with accumulated offset
LD r1,r0,#W_MST_TY
LD r2,r0,#W_MST_OFF
ADDI r3,r14,-4
LD r4,r3,0
ADD r2,r2,r4
CALL @member_search
JMP @ms_next
ms_named:
LD r1,r0,#W_MST_SYM
CALL @sym_entry
LD r2,r1,#SY_HASH
LD r3,r0,#W_TKA+2
CMP r2,r3
JMP[NE] @ms_next
LD r2,r1,#SY_LEN
LD r3,r0,#W_TKA+3
CMP r2,r3
JMP[NE] @ms_next
LA r2,#W_TKA+#TK_TEXT
LD r3,r0,#W_TKA+3
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @ms_next
; access control: compose base inheritance specifiers with member access
LD r1,r0,#W_MST_SYM
CALL @sym_entry
LD r3,r1,#SY_CLS
LD r1,r0,#W_MS_LOOKUP
ADDI r2,r14,-5
LD r2,r2,0
CALL @effective_member_access
ST r1,r0,#W_EA_PACK
SHR r2,r1,24
CMP r2,r0
JMP[EQ] @ms_acc_ok
ST r2,r0,#W_EA_LVL
LA r3,0xFFFFFF
BOOL.8 r1,r1,r3
ST r1,r0,#W_EA_OWN
LD r2,r0,#W_CURTHIS
LD r3,r0,#W_EA_OWN
CMP r2,r3
JMP[EQ] @ms_acc_ok
LD r1,r0,#W_EA_OWN
CALL @friend_allowed
CMP r1,r0
JMP[NE] @ms_acc_ok
LD r1,r0,#W_EA_LVL
MOVI r2,2
CMP r1,r2
JMP[NE] @ms_acc_bad
LD r1,r0,#W_CURTHIS
LD r2,r0,#W_EA_OWN
CALL @class_derives_from
CMP r1,r0
JMP[NE] @ms_acc_ok
ms_acc_bad:
MOVI r1,88
CALL @p_err
ms_acc_ok:
LD r1,r0,#W_MS_COUNT
CMP r1,r0
JMP[NE] @ms_count
ADDI r3,r14,-4
LD r1,r3,0
LD r2,r0,#W_MST_OFF
ADD r1,r1,r2
ST r1,r0,#W_MS_OFF
LD r1,r0,#W_MST_TY
ST r1,r0,#W_MS_TY
LD r1,r0,#W_MST_FLAGS
LA r2,0xDFFFFFFF
BOOL.8 r1,r1,r2
ST r1,r0,#W_MS_BITS
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_MS_MIDX
LD r1,r0,#W_MST_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x80000000
BOOL.8 r2,r2,r3
ST r2,r0,#W_MS_MCONST
ms_count:
LD r1,r0,#W_MS_COUNT
ADD r1,r1,r13
ST r1,r0,#W_MS_COUNT
ms_next:
ADDI r3,r14,-1
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @ms_loop
ms_bases:
ADDI r3,r14,-1
ST r0,r3,0
ms_base_l:
ADDI r3,r14,-5
LD r1,r3,0
CALL @base_count
ADDI r3,r14,-1
LD r2,r3,0
CMP r2,r1
JMP[GE] @ms_d
ADDI r3,r14,-5
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @ms_d
ADD r6,r1,r0
LD r1,r6,0
ST r1,r0,#W_MST_TY
LD r2,r6,2
ADDI r3,r14,-4
LD r3,r3,0
ADD r2,r2,r3
LD r1,r0,#W_MST_TY
CALL @member_search
ADDI r3,r14,-1
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @ms_base_l
ms_d:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; p_member_lookup: r1=class type, current token = member name ->
; r1=byte offset, r2=member type; sets W_MEMBIT/W_MEMIDX; consumes token.
p_member_lookup:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MS_LOOKUP
ST r1,r0,#W_ML_TY
ST r1,r0,#W_ML_SCAN
ST r0,r0,#W_MS_COUNT
ST r0,r0,#W_MS_OFF
ST r0,r0,#W_MS_TY
ST r0,r0,#W_MS_BITS
ST r0,r0,#W_MS_MIDX
ST r0,r0,#W_MS_MCONST
MOVI r2,0
CALL @member_search
LD r1,r0,#W_MS_COUNT
CMP r1,r0
JMP[EQ] @pml_nf_real
MOVI r2,1
CMP r1,r2
JMP[GT] @pml_ambig
LD r1,r0,#W_MS_BITS
ST r1,r0,#W_MEMBIT
LD r1,r0,#W_MS_MIDX
ST r1,r0,#W_MEMIDX
LD r1,r0,#W_MS_OFF
LD r2,r0,#W_MS_TY
ST r1,r0,#W_TY_TMP
ST r2,r0,#W_TY_RET
CALL @p_adv
LD r1,r0,#W_TY_TMP
LD r2,r0,#W_TY_RET
JMP @pml_d
pml_ambig:
MOVI r1,91
CALL @p_err
pml_nf_real:
LD r1,r0,#W_ML_SOFT
CMP r1,r0
JMP[NE] @pml_soft_nf
MOVI r1,72
CALL @p_err
pml_soft_nf:
MOVI r1,0
MOVI r2,0
pml_d:
SUB r14,r14,r13
LD r15,r14,0
RET
; ================================================================== SYMBOLS
; sym_name_eq: r1=entry word address, r2=token text word addr, r3=len
sym_name_eq:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#R_T0
ST r2,r0,#R_T1
ST r3,r0,#R_T2
LD r4,r1,#SY_LEN
CMP r4,r3
JMP[NE] @sne_n
LD r4,r1,#SY_NAME
LA r5,#NCC_NAME
ADD r4,r4,r5
SHL r4,r4,2
SHL r2,r2,2
sne_l:
CMP r3,r0
JMP[EQ] @sne_y
LDB r6,r4,0
LDB r7,r2,0
CMP r6,r7
JMP[NE] @sne_n
ADD r4,r4,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @sne_l
sne_y:
MOVI r1,1
JMP @sne_d
sne_n:
MOVI r1,0
sne_d:
SUB r14,r14,r13
LD r15,r14,0
RET

sym_find_tok:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SKIND
ST r2,r0,#W_TKPTR
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#W_SIDX
sft_l:
LD r2,r0,#W_SIDX
CMPS r2,r0
JMP[LT] @sft_n
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_KIND
LD r5,r0,#W_SKIND
CMP r4,r5
JMP[NE] @sft_next
MOVI r5,2
CMP r4,r5
JMP[NE] @sft_noscope
LD r5,r3,#SY_SCOPE
LD r6,r0,#W_SCOPEID
sft_walk:
CMP r5,r6
JMP[EQ] @sft_noscope
CMP r6,r0
JMP[EQ] @sft_next
LA r7,#W_SCOPEPAR
ADD r7,r7,r6
LD r6,r7,0
JMP @sft_walk
sft_noscope:
MOVI r5,2
CMP r4,r5
JMP[EQ] @sft_owner
MOVI r5,6
CMP r4,r5
JMP[NE] @sft_hash
sft_owner:
LD r4,r3,#SY_NP
LD r5,r0,#W_FUNCSYM
CMP r4,r5
JMP[NE] @sft_next
sft_hash:
LD r5,r0,#W_TKPTR
LD r4,r3,#SY_HASH
LD r6,r5,#TK_HASH
CMP r4,r6
JMP[NE] @sft_next
ADD r1,r3,r0
ADDI r2,r5,#TK_TEXT
LD r3,r5,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @sft_next
LD r1,r0,#W_SIDX
JMP @sft_d
sft_next:
LD r2,r0,#W_SIDX
SUB r2,r2,r13
ST r2,r0,#W_SIDX
JMP @sft_l
sft_n:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
sft_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; sym_find_tok_cv: like sym_find_tok but filters method symbols by
; receiver constness when W_MT_RCCONST is 2 (non-const) or 3 (const).
sym_find_tok_cv:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SKIND
ST r2,r0,#W_TKPTR
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#W_SIDX
sfcv_l:
LD r2,r0,#W_SIDX
CMPS r2,r0
JMP[LT] @sfcv_none
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_KIND
LD r5,r0,#W_SKIND
CMP r4,r5
JMP[NE] @sfcv_next
MOVI r5,2
CMP r4,r5
JMP[NE] @sfcv_noscope
LD r5,r3,#SY_SCOPE
LD r6,r0,#W_SCOPEID
sfcv_walk:
CMP r5,r6
JMP[EQ] @sfcv_noscope
CMP r6,r0
JMP[EQ] @sfcv_next
LA r7,#W_SCOPEPAR
ADD r7,r7,r6
LD r6,r7,0
JMP @sfcv_walk
sfcv_noscope:
MOVI r5,2
CMP r4,r5
JMP[EQ] @sfcv_owner
MOVI r5,6
CMP r4,r5
JMP[NE] @sfcv_hash
sfcv_owner:
LD r4,r3,#SY_NP
LD r5,r0,#W_FUNCSYM
CMP r4,r5
JMP[NE] @sfcv_next
sfcv_hash:
LD r5,r0,#W_TKPTR
LD r4,r3,#SY_HASH
LD r6,r5,#TK_HASH
CMP r4,r6
JMP[NE] @sfcv_next
ADD r1,r3,r0
ADDI r2,r5,#TK_TEXT
LD r3,r5,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @sfcv_next
LD r2,r0,#W_SIDX
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_USED
LA r5,0x01000000
BOOL.8 r5,r4,r5
LD r6,r0,#W_MT_RCCONST
MOVI r1,3
CMP r6,r1
JMP[NE] @sfcv_nonconst_recv
; const receiver: accept const or static methods
CMP r5,r0
JMP[NE] @sfcv_take
LA r5,0x40000000
BOOL.8 r4,r4,r5
CMP r4,r0
JMP[NE] @sfcv_take
; non-const instance conversion operator on const receiver
MOVI r1,1
ST r1,r0,#W_CV_CONSTMIS
JMP @sfcv_next
sfcv_nonconst_recv:
; non-const receiver: prefer non-const/static candidates
CMP r5,r0
JMP[EQ] @sfcv_take
JMP @sfcv_next
sfcv_take:
LD r1,r0,#W_SIDX
JMP @sfcv_d
sfcv_next:
LD r2,r0,#W_SIDX
SUB r2,r2,r13
ST r2,r0,#W_SIDX
JMP @sfcv_l
sfcv_none:
; non-const receiver falls back to the original latest-symbol lookup so
; const-only conversion operators remain usable on non-const objects; const
; receivers reject non-const-only candidates.
LD r3,r0,#W_MT_RCCONST
MOVI r4,3
CMP r3,r4
JMP[EQ] @sfcv_no
LD r1,r0,#W_SKIND
LD r2,r0,#W_TKPTR
CALL @sym_find_tok
JMP @sfcv_d
sfcv_no:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
sfcv_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mt_lookup_conv: r1=class type -> r1=1 if a conversion-operator method
; matching the receiver constness in W_CV_RCCONST was found; preserves
; W_MT_RCCONST and other method lookup results.
mt_lookup_conv:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
LD r2,r0,#W_MT_RCCONST
ST r2,r14,0
ADD r14,r14,r13
LD r2,r0,#W_CV_RCCONST
CMP r2,r0
MOVI r2,2
MOVI[NE] r2,3
ST r2,r0,#W_MT_RCCONST
ADDI r3,r14,-2
LD r1,r3,0
CALL @mt_lookup
ADDI r3,r14,-1
LD r2,r3,0
ST r2,r0,#W_MT_RCCONST
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

sym_find_cur:
LA r2,#W_TKA
JMP @sym_find_tok

; sym_get_cur: r1=kind -> r1=index, creating the entry if missing.
sym_get_cur:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#R_T0
LD r3,r0,#W_FORCENEW
CMP r3,r0
JMP[EQ] @sgc_find
ST r0,r0,#W_FORCENEW
JMP @sgc_create
sgc_find:
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @sgc_d
sgc_create:
; create
LD r1,r0,#W_SYMUSED
ST r1,r0,#R_T1
LA r2,#NCC_SYMENTRIES
CMP r1,r2
JMP[LT] @sgc_room
MOVI r1,2
JMP @ncc_err
sgc_room:
SHL r2,r1,4
LA r3,#NCC_SYMB
ADD r3,r3,r2
LD r4,r0,#W_TKA+2
ST r4,r3,#SY_HASH
LD r4,r0,#R_T0
ST r4,r3,#SY_KIND
ST r0,r3,#SY_AUX
ST r0,r3,#SY_NP
ST r0,r3,#SY_NL
ST r0,r3,#SY_ENTRY
ST r0,r3,#SY_TYPE
ST r0,r3,#SY_ARG
ST r0,r3,#SY_OFF
ST r0,r3,#SY_SIZE
ST r0,r3,#SY_CLS
ST r0,r3,#SY_USED
LD r4,r0,#W_SCOPEID
ST r4,r3,#SY_SCOPE
ST r0,r3,#SY_RQ
LD r4,r0,#R_T0
MOVI r5,2
CMP r4,r5
JMP[EQ] @sgc_own
MOVI r5,6
CMP r4,r5
JMP[NE] @sgc_noown
sgc_own:
LD r5,r0,#W_FUNCSYM
ST r5,r3,#SY_NP
sgc_noown:
; copy spelling into the name pool
LD r4,r0,#W_NAMEP
ST r4,r3,#SY_NAME
LD r5,r0,#W_TKA+3
ST r5,r3,#SY_LEN
LA r6,#NCC_NAME
ADD r6,r6,r4
LA r7,#W_TKA+#TK_TEXT
ADDI r8,r5,3
SHR r8,r8,2
BCOPY r6,r7,r8
ADD r4,r4,r8
ST r4,r0,#W_NAMEP
LD r2,r0,#R_T1
ADD r1,r2,r13
ST r1,r0,#W_SYMUSED
ADD r1,r2,r0
sgc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; sym_new_cur: r1=kind -> always create a fresh entry
sym_new_cur:
MOVI r2,1
ST r2,r0,#W_FORCENEW
JMP @sym_get_cur

; sym_lookup_var: current token -> r1=index or -1. locals shadow globals.
sym_lookup_var:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,2
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @slv_d
MOVI r1,1
CALL @sym_find_cur
slv_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; sym_lookup_func: current token -> r1=index or -1
sym_lookup_func:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,3
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @slf_d
MOVI r1,4
CALL @sym_find_cur
slf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; sym_entry: r1=index -> r1=entry address
sym_entry:
SHL r1,r1,4
LA r2,#NCC_SYMB
ADD r1,r1,r2
RET

; sym_find_main: r1=index of main (function), or -1
sym_find_main:
ST r15,r14,0
ADD r14,r14,r13
MOVI r2,0
ST r2,r0,#W_MIDX
sfm_l:
LD r2,r0,#W_MIDX
LD r3,r0,#W_SYMUSED
CMP r2,r3
JMP[GE] @sfm_n
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_KIND
MOVI r5,3
CMP r4,r5
JMP[NE] @sfm_next
LD r4,r3,#SY_HASH
LA r5,0xEA90E208
CMP r4,r5
JMP[NE] @sfm_next
LD r4,r3,#SY_LEN
MOVI r5,4
CMP r4,r5
JMP[NE] @sfm_next
ADD r1,r3,r0
LA r2,@ncc_s_main
MOVI r3,4
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @sfm_next
LD r1,r0,#W_MIDX
JMP @sfm_d
sfm_next:
LD r2,r0,#W_MIDX
ADD r2,r2,r13
ST r2,r0,#W_MIDX
JMP @sfm_l
sfm_n:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
sfm_d:
SUB r14,r14,r13
LD r15,r14,0
RET
ncc_s_main:
.str "main"

; ================================================================== BUILTINS
; Add the four C-runtime helpers used by M1 tests. Their names live in the
; same function namespace as user functions (user definitions win only if the
; builtin is shadowed; duplicate builtins are rejected by sym_get_cur).
; ncc_bind_mem: bind the builtin symbol indices used by new/delete.
; Stores index+1 in W_MALLOCSYM/W_FREESYM (0 = not found).
ncc_bind_mem:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_MALLOCSYM
ST r0,r0,#W_FREESYM
LD r6,r0,#W_SYMUSED
SUB r6,r6,r13
nbm_l:
CMPS r6,r0
JMP[LT] @nbm_d
SHL r3,r6,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_KIND
MOVI r5,#SK_BUILTIN
CMP r4,r5
JMP[NE] @nbm_next
LD r4,r3,#SY_HASH
LA r5,0x558C274D
CMP r4,r5
JMP[NE] @nbm_free
ADD r1,r6,r0
ADDI r1,r1,1
ST r1,r0,#W_MALLOCSYM
JMP @nbm_next
nbm_free:
LD r4,r3,#SY_HASH
LA r5,0x99B3EEDB
CMP r4,r5
JMP[NE] @nbm_next
ADD r1,r6,r0
ADDI r1,r1,1
ST r1,r0,#W_FREESYM
nbm_next:
SUB r6,r6,r13
JMP @nbm_l
nbm_d:
SUB r14,r14,r13
LD r15,r14,0
RET

ncc_builtins:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,#T_VOID
CALL @ty_ptr
ST r1,r0,#W_PTRV
MOVI r1,#T_CHAR
CALL @ty_ptr
ST r1,r0,#W_PTRC
; putchar
LA r1,0x15026602
LA r2,@ncc_s_putchar
MOVI r3,7
MOVI r4,#B_PUTCHAR
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; print_int
LA r1,0xE4983C0E
LA r2,@ncc_s_printint
MOVI r3,9
MOVI r4,#B_PRINTINT
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; puts
LA r1,0x9C67D227
LA r2,@ncc_s_puts
MOVI r3,4
MOVI r4,#B_PUTS
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; print_hex
LA r1,0x4CC3F73A
LA r2,@ncc_s_printhex
MOVI r3,9
MOVI r4,#B_HEX
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; print_str
LA r1,0x70BB0C00
LA r2,@ncc_s_printstr
MOVI r3,9
MOVI r4,#B_PUTSTR
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; printf
LA r1,0xE76FB4AA
LA r2,@ncc_s_printf
MOVI r3,6
MOVI r4,#B_PRINTF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,1
ST r2,r1,#SY_NL
; malloc
LA r1,0x558C274D
LA r2,@ncc_s_malloc
MOVI r3,6
MOVI r4,#B_MALLOC
MOVI r5,1
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_size1
ST r2,r1,#SY_ARG
; free
LA r1,0x99B3EEDB
LA r2,@ncc_s_free
MOVI r3,4
MOVI r4,#B_FREE
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; calloc
LA r1,0x73E20203
LA r2,@ncc_s_calloc
MOVI r3,6
MOVI r4,#B_CALLOC
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_size2
ST r2,r1,#SY_ARG
; realloc
LA r1,0xBF26B345
LA r2,@ncc_s_realloc
MOVI r3,7
MOVI r4,#B_REALLOC
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_ptr_size
ST r2,r1,#SY_ARG
; strlen
LA r1,0x58BA3D97
LA r2,@ncc_s_strlen
MOVI r3,6
MOVI r4,#B_STRLEN
MOVI r5,1
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
; strcmp
LA r1,0x9D367094
LA r2,@ncc_s_strcmp
MOVI r3,6
MOVI r4,#B_STRCMP
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
; strncmp
LA r1,0x9DE3C256
LA r2,@ncc_s_strncmp
MOVI r3,7
MOVI r4,#B_STRNCMP
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
; strcpy
LA r1,0x926A3AA6
LA r2,@ncc_s_strcpy
MOVI r3,6
MOVI r4,#B_STRCPY
MOVI r5,2
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
; strncpy
LA r1,0xA2C986B8
LA r2,@ncc_s_strncpy
MOVI r3,7
MOVI r4,#B_STRNCPY
MOVI r5,3
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
; strcat
LA r1,0x9940F7A4
LA r2,@ncc_s_strcat
MOVI r3,6
MOVI r4,#B_STRCAT
MOVI r5,2
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
; memcpy
LA r1,0xA45CEC64
LA r2,@ncc_s_memcpy
MOVI r3,6
MOVI r4,#B_MEMCPY
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
; memset
LA r1,0xCB80CC06
LA r2,@ncc_s_memset
MOVI r3,6
MOVI r4,#B_MEMSET
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pi_size
ST r2,r1,#SY_ARG
; memcmp
LA r1,0xAF3CAA0A
LA r2,@ncc_s_memcmp
MOVI r3,6
MOVI r4,#B_MEMCMP
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
; atoi
LA r1,0x07744F24
LA r2,@ncc_s_atoi
MOVI r3,4
MOVI r4,#B_ATOI
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; abs
LA r1,0x2A48023B
LA r2,@ncc_s_abs
MOVI r3,3
MOVI r4,#B_ABS
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; sin
LA r1,0xE0302A4D
LA r2,@ncc_s_sin
MOVI r3,3
MOVI r4,#B_SIN
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; cos
LA r1,0xFB8DE29C
LA r2,@ncc_s_cos
MOVI r3,3
MOVI r4,#B_COS
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; sqrt
LA r1,0x7DEE3BCF
LA r2,@ncc_s_sqrt
MOVI r3,4
MOVI r4,#B_SQRT
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; fabs
LA r1,0x176942B7
LA r2,@ncc_s_fabs
MOVI r3,4
MOVI r4,#B_FABS
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; pow
LA r1,0x58336AD5
LA r2,@ncc_s_pow
MOVI r3,3
MOVI r4,#B_POW
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; exp
LA r1,0x72A68728
LA r2,@ncc_s_exp
MOVI r3,3
MOVI r4,#B_EXP
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; log
LA r1,0x3F515151
LA r2,@ncc_s_log
MOVI r3,3
MOVI r4,#B_LOG
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; log10
LA r1,0x8BE20730
LA r2,@ncc_s_log10
MOVI r3,5
MOVI r4,#B_LOG10
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; tanh
LA r1,0x092855D0
LA r2,@ncc_s_tanh
MOVI r3,4
MOVI r4,#B_TANH
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; floor
LA r1,0xB8E70C1D
LA r2,@ncc_s_floor
MOVI r3,5
MOVI r4,#B_FLOOR
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; ceil
LA r1,0x62E4E208
LA r2,@ncc_s_ceil
MOVI r3,4
MOVI r4,#B_CEIL
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; fmod
LA r1,0x508F8797
LA r2,@ncc_s_fmod
MOVI r3,4
MOVI r4,#B_FMOD
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; fmin
LA r1,0x4A93FB53
LA r2,@ncc_s_fmin
MOVI r3,4
MOVI r4,#B_FMIN
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; fmax
LA r1,0x60A7A5AD
LA r2,@ncc_s_fmax
MOVI r3,4
MOVI r4,#B_FMAX
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; dp4b: four signed i8 lanes in each u32, dot product
LA r1,0x9601018F
LA r2,@ncc_s_dp4b
MOVI r3,4
MOVI r4,#B_DP4B
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
; aligned_alloc: S0 heap block whose payload is alignment-aligned
LA r1,0x4F171A15
LA r2,@ncc_s_aligned_alloc
MOVI r3,13
MOVI r4,#B_ALIGNED_ALLOC
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_size2
ST r2,r1,#SY_ARG
; tan
LA r1,0x9CF73498
LA r2,@ncc_s_tan
MOVI r3,3
MOVI r4,#B_TAN
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
; strchr
LA r1,0x892F9553
LA r2,@ncc_s_strchr
MOVI r3,6
MOVI r4,#B_STRCHR
MOVI r5,2
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
; strstr
LA r1,0xC17CDDBF
LA r2,@ncc_s_strstr
MOVI r3,6
MOVI r4,#B_STRSTR
MOVI r5,2
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
; strdup
LA r1,0x07FAD6E1
LA r2,@ncc_s_strdup
MOVI r3,6
MOVI r4,#B_STRDUP
MOVI r5,1
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
; isdigit
LA r1,0xF75E7926
LA r2,@ncc_s_isdigit
MOVI r3,7
MOVI r4,#B_ISDIGIT
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; isalpha
LA r1,0x64F4097B
LA r2,@ncc_s_isalpha
MOVI r3,7
MOVI r4,#B_ISALPHA
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; isspace
LA r1,0xAE5C87B5
LA r2,@ncc_s_isspace
MOVI r3,7
MOVI r4,#B_ISSPACE
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; isupper
LA r1,0x1CCFD077
LA r2,@ncc_s_isupper
MOVI r3,7
MOVI r4,#B_ISUPPER
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; islower
LA r1,0x70E42DEA
LA r2,@ncc_s_islower
MOVI r3,7
MOVI r4,#B_ISLOWER
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; toupper
LA r1,0xDC0F32D8
LA r2,@ncc_s_toupper
MOVI r3,7
MOVI r4,#B_TOUPPER
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; tolower
LA r1,0x3E2397F1
LA r2,@ncc_s_tolower
MOVI r3,7
MOVI r4,#B_TOLOWER
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; rand
LA r1,0xA19B8CD6
LA r2,@ncc_s_rand
MOVI r3,4
MOVI r4,#B_RAND
MOVI r5,0
MOVI r6,#T_INT
CALL @ncc_add_builtin
; srand
LA r1,0x1BBF4029
LA r2,@ncc_s_srand
MOVI r3,5
MOVI r4,#B_SRAND
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; labs
LA r1,0x6506AA85
LA r2,@ncc_s_labs
MOVI r3,4
MOVI r4,#B_LABS
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; memmove
LA r1,0x01081B8B
LA r2,@ncc_s_memmove
MOVI r3,7
MOVI r4,#B_MEMMOVE
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
; sprintf
LA r1,0x70E2D349
LA r2,@ncc_s_sprintf
MOVI r3,7
MOVI r4,#B_SPRINTF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,2
ST r2,r1,#SY_NL
; snprintf
LA r1,0x3FD5EB6F
LA r2,@ncc_s_snprintf
MOVI r3,8
MOVI r4,#B_SNPRINTF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,3
ST r2,r1,#SY_NL
LA r2,@ncc_barg_snprintf
ST r2,r1,#SY_ARG
; exit
LA r1,0xCDED1A85
LA r2,@ncc_s_exit
MOVI r3,4
MOVI r4,#B_EXIT
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; va_list typedef = char *
LA r1,0xF232A721
LA r2,@ncc_s_va_list
MOVI r3,7
LD r4,r0,#W_PTRC
CALL @ncc_add_typedef
; bool typedef and true/false constants (stdbool.h is skipped)
LA r1,0xC894953D
LA r2,@ncc_s_bool
MOVI r3,4
MOVI r4,#T_BOOL
CALL @ncc_add_typedef
LA r1,0x4DB211E5
LA r2,@ncc_s_true
MOVI r3,4
MOVI r4,1
CALL @ncc_add_enum_const
LA r1,0x0B069958
LA r2,@ncc_s_false
MOVI r3,5
MOVI r4,0
CALL @ncc_add_enum_const
LA r1,0x0BBDE79E
LA r2,@ncc_s_nullptr
MOVI r3,7
MOVI r4,0
CALL @ncc_add_enum_const
; standard typedefs
LA r1,0x7C6A8FB7
LA r2,@ncc_s_size_t
MOVI r3,6
MOVI r4,#T_ULONGLONG
CALL @ncc_add_typedef
LA r1,0xA90DDA0D
LA r2,@ncc_s_ptrdiff_t
MOVI r3,9
MOVI r4,#T_LONGLONG
CALL @ncc_add_typedef
LA r1,0xDF8EE2E3
LA r2,@ncc_s_intptr_t
MOVI r3,8
MOVI r4,#T_LONGLONG
CALL @ncc_add_typedef
LA r1,0xC4AA654E
LA r2,@ncc_s_uintptr_t
MOVI r3,9
MOVI r4,#T_ULONGLONG
CALL @ncc_add_typedef
LA r1,0xCD88860F
LA r2,@ncc_s_time_t
MOVI r3,6
MOVI r4,#T_LONG
CALL @ncc_add_typedef
LA r1,0xA5756116
LA r2,@ncc_s_clock_t
MOVI r3,7
MOVI r4,#T_LONG
CALL @ncc_add_typedef
LA r1,0xA83DBA83
LA r2,@ncc_s_FILE
MOVI r3,4
MOVI r4,#T_VOID
CALL @ncc_add_typedef
LA r1,0x5BEBDD29
LA r2,@ncc_s_sig_atomic_t
MOVI r3,12
MOVI r4,#T_INT
CALL @ncc_add_typedef
LA r1,0xC523B9F1
LA r2,@ncc_s_wchar_t
MOVI r3,7
MOVI r4,#T_INT
CALL @ncc_add_typedef
LA r1,0xCE53BB04
LA r2,@ncc_s_wint_t
MOVI r3,6
MOVI r4,#T_UINT
CALL @ncc_add_typedef
LA r1,0x18172F90
LA r2,@ncc_s_mbstate_t
MOVI r3,9
MOVI r4,#T_INT
CALL @ncc_add_typedef
; C11 <uchar.h> character types
LA r1,0x801A266D
LA r2,@ncc_s_char16_t
MOVI r3,8
MOVI r4,#T_USHORT
CALL @ncc_add_typedef
LA r1,0xA846FC93
LA r2,@ncc_s_char32_t
MOVI r3,8
MOVI r4,#T_UINT
CALL @ncc_add_typedef
CALL @ncc_add_tm
CALL @ncc_add_lconv
; stdio handles as FILE* globals
LA r1,0xA4DB129D
LA r2,@ncc_s_stdin
MOVI r3,5
LD r4,r0,#W_PTRV
MOVI r5,1
CALL @ncc_add_global
LA r1,0x3B7F5CA6
LA r2,@ncc_s_stdout
MOVI r3,6
LD r4,r0,#W_PTRV
MOVI r5,2
CALL @ncc_add_global
LA r1,0xB1DA39F5
LA r2,@ncc_s_stderr
MOVI r3,6
LD r4,r0,#W_PTRV
MOVI r5,3
CALL @ncc_add_global
LA r1,0xD237B23F
LA r2,@ncc_s_signgam
MOVI r3,7
MOVI r4,#T_INT
MOVI r5,1
CALL @ncc_add_global
LD r1,r0,#W_AGSYM
LD r1,r1,#SY_AUX
ST r1,r0,#W_SIGNGAM
; div_t { int quot; int rem; }
MOVI r1,#TY_STRUCT
CALL @ty_struct
ST r1,r0,#W_DIVTYPE
CALL @ty_addr
LD r2,r0,#W_MEMBP
ST r2,r1,#TY_MEM
ST r0,r1,#TY_NMEM
MOVI r2,8
ST r2,r1,#TY_SIZE
MOVI r2,4
ST r2,r1,#TY_ALIGN
LD r1,r0,#W_DIVTYPE
ST r1,r0,#W_TMTYPE
MOVI r1,#T_INT
MOVI r2,0
LA r3,0x538C1748
LA r4,@ncc_s_quot
MOVI r5,4
CALL @ncc_add_member
MOVI r1,#T_INT
MOVI r2,4
LA r3,0x49F48F07
LA r4,@ncc_s_rem
MOVI r5,3
CALL @ncc_add_member
LA r1,0xE72F3553
LA r2,@ncc_s_div_t
MOVI r3,5
LD r4,r0,#W_DIVTYPE
CALL @ncc_add_typedef
; ldiv_t { long quot; long rem; }
MOVI r1,#TY_STRUCT
CALL @ty_struct
ST r1,r0,#W_LDIVTYPE
CALL @ty_addr
LD r2,r0,#W_MEMBP
ST r2,r1,#TY_MEM
ST r0,r1,#TY_NMEM
MOVI r2,8
ST r2,r1,#TY_SIZE
MOVI r2,4
ST r2,r1,#TY_ALIGN
LD r1,r0,#W_LDIVTYPE
ST r1,r0,#W_TMTYPE
MOVI r1,#T_LONG
MOVI r2,0
LA r3,0x538C1748
LA r4,@ncc_s_quot
MOVI r5,4
CALL @ncc_add_member
MOVI r1,#T_LONG
MOVI r2,4
LA r3,0x49F48F07
LA r4,@ncc_s_rem
MOVI r5,3
CALL @ncc_add_member
LA r1,0xE918C705
LA r2,@ncc_s_ldiv_t
MOVI r3,6
LD r4,r0,#W_LDIVTYPE
CALL @ncc_add_typedef
; lldiv_t { long long quot; long long rem; }
MOVI r1,#TY_STRUCT
CALL @ty_struct
ST r1,r0,#W_LLDIVTYPE
CALL @ty_addr
LD r2,r0,#W_MEMBP
ST r2,r1,#TY_MEM
ST r0,r1,#TY_NMEM
MOVI r2,16
ST r2,r1,#TY_SIZE
MOVI r2,4
ST r2,r1,#TY_ALIGN
LD r1,r0,#W_LLDIVTYPE
ST r1,r0,#W_TMTYPE
MOVI r1,#T_LONGLONG
MOVI r2,0
LA r3,0x538C1748
LA r4,@ncc_s_quot
MOVI r5,4
CALL @ncc_add_member
MOVI r1,#T_LONGLONG
MOVI r2,8
LA r3,0x49F48F07
LA r4,@ncc_s_rem
MOVI r5,3
CALL @ncc_add_member
LA r1,0x40A32AF3
LA r2,@ncc_s_lldiv_t
MOVI r3,7
LD r4,r0,#W_LLDIVTYPE
CALL @ncc_add_typedef
; imaxdiv_t = lldiv_t
LA r1,0xCF8B962E
LA r2,@ncc_s_imaxdiv_t
MOVI r3,9
LD r4,r0,#W_LLDIVTYPE
CALL @ncc_add_typedef
LA r1,0x396FDE24
LA r2,@ncc_s_c_NULL
MOVI r3,4
LA r4,0x0
CALL @ncc_add_enum_const
LA r1,0xCF460301
LA r2,@ncc_s_c_EOF
MOVI r3,3
LA r4,0xFFFFFFFF
CALL @ncc_add_enum_const
LA r1,0x112FDC09
LA r2,@ncc_s_c_EXIT_SUCCESS
MOVI r3,12
LA r4,0x0
CALL @ncc_add_enum_const
LA r1,0xED53D244
LA r2,@ncc_s_c_EXIT_FAILURE
MOVI r3,12
LA r4,0x1
CALL @ncc_add_enum_const
LA r1,0x0DBDF58A
LA r2,@ncc_s_c_SEEK_SET
MOVI r3,8
LA r4,0x0
CALL @ncc_add_enum_const
LA r1,0x797A5DF8
LA r2,@ncc_s_c_SEEK_CUR
MOVI r3,8
LA r4,0x1
CALL @ncc_add_enum_const
LA r1,0xB95DA1F7
LA r2,@ncc_s_c_SEEK_END
MOVI r3,8
LA r4,0x2
CALL @ncc_add_enum_const
LA r1,0x405F4E14
LA r2,@ncc_s_c_CLOCKS_PER_SEC
MOVI r3,14
LA r4,0x3E8
CALL @ncc_add_enum_const
LA r1,0xF0C120A3
LA r2,@ncc_s_c_RAND_MAX
MOVI r3,8
LA r4,0x7FFF
CALL @ncc_add_enum_const
LA r1,0xF139BD5B
LA r2,@ncc_s_c_INT_MAX
MOVI r3,7
LA r4,0x7FFFFFFF
CALL @ncc_add_enum_const
LA r1,0x27268AA5
LA r2,@ncc_s_c_INT_MIN
MOVI r3,7
LA r4,0x80000000
CALL @ncc_add_enum_const
LA r1,0xE1DE5BCC
LA r2,@ncc_s_c_UINT_MAX
MOVI r3,8
LA r4,0xFFFFFFFF
CALL @ncc_add_enum_const
LA r1,0xFEEF7AD2
LA r2,@ncc_s_c_LONG_MAX
MOVI r3,8
LA r4,0x7FFFFFFF
CALL @ncc_add_enum_const
LA r1,0xE8DBD078
LA r2,@ncc_s_c_LONG_MIN
MOVI r3,8
LA r4,0x80000000
CALL @ncc_add_enum_const
LA r1,0xA006B5AB
LA r2,@ncc_s_c_ULONG_MAX
MOVI r3,9
LA r4,0xFFFFFFFF
CALL @ncc_add_enum_const
LA r1,0x3F380271
LA r2,@ncc_s_c_CHAR_BIT
MOVI r3,8
LA r4,0x8
CALL @ncc_add_enum_const
LA r1,0xA0D164BD
LA r2,@ncc_s_c_SCHAR_MIN
MOVI r3,9
LA r4,0xFFFFFF80
CALL @ncc_add_enum_const
LA r1,0x6ABD8803
LA r2,@ncc_s_c_SCHAR_MAX
MOVI r3,9
LA r4,0x7F
CALL @ncc_add_enum_const
LA r1,0x252DE85D
LA r2,@ncc_s_c_UCHAR_MAX
MOVI r3,9
LA r4,0xFF
CALL @ncc_add_enum_const
LA r1,0x61B330EF
LA r2,@ncc_s_c_SHRT_MIN
MOVI r3,8
LA r4,0xFFFF8000
CALL @ncc_add_enum_const
LA r1,0x4F9F8CE1
LA r2,@ncc_s_c_SHRT_MAX
MOVI r3,8
LA r4,0x7FFF
CALL @ncc_add_enum_const
LA r1,0x869F80E0
LA r2,@ncc_s_c_USHRT_MAX
MOVI r3,9
LA r4,0xFFFF
CALL @ncc_add_enum_const
LA r1,0x21922AED
LA r2,@ncc_s_c_SIZE_MAX
MOVI r3,8
LA r4,0xFFFFFFFF
CALL @ncc_add_enum_const
LA r1,0xA7BAD29B
LA r2,@ncc_s_c_SIGINT
MOVI r3,6
LA r4,0x2
CALL @ncc_add_enum_const
LA r1,0xD3B507B1
LA r2,@ncc_s_c_SIGILL
MOVI r3,6
LA r4,0x4
CALL @ncc_add_enum_const
LA r1,0x755EE927
LA r2,@ncc_s_c_SIGABRT
MOVI r3,7
LA r4,0x6
CALL @ncc_add_enum_const
LA r1,0xD2ED7A7E
LA r2,@ncc_s_c_SIGALRM
MOVI r3,7
LA r4,0xE
CALL @ncc_add_enum_const
LA r1,0xAC6FFF43
LA r2,@ncc_s_c_SIGFPE
MOVI r3,6
LA r4,0x8
CALL @ncc_add_enum_const
LA r1,0xC72376FB
LA r2,@ncc_s_c_SIGSEGV
MOVI r3,7
LA r4,0xB
CALL @ncc_add_enum_const
LA r1,0x945C6008
LA r2,@ncc_s_c_SIGTERM
MOVI r3,7
LA r4,0xF
CALL @ncc_add_enum_const
LA r1,0xB9952BD3
LA r2,@ncc_s_c_SIG_DFL
MOVI r3,7
LA r4,0x0
CALL @ncc_add_enum_const
LA r1,0x883988DB
LA r2,@ncc_s_c_SIG_IGN
MOVI r3,7
LA r4,0x1
CALL @ncc_add_enum_const
LA r1,0xD3EF3BB2
LA r2,@ncc_s_f_M_PI
MOVI r3,4
MOVI r4,#T_DOUBLE
LA r5,0x40490FDB
CALL @ncc_add_global
LA r1,0x032C4B80
LA r2,@ncc_s_f_M_E
MOVI r3,3
MOVI r4,#T_DOUBLE
LA r5,0x402DF854
CALL @ncc_add_global
LA r1,0x525E4F07
LA r2,@ncc_s_f_M_SQRT2
MOVI r3,6
MOVI r4,#T_DOUBLE
LA r5,0x3FB504F3
CALL @ncc_add_global
LA r1,0xA0D1B237
LA r2,@ncc_s_f_M_LN2
MOVI r3,5
MOVI r4,#T_DOUBLE
LA r5,0x3F317218
CALL @ncc_add_global
LA r1,0xB71E528E
LA r2,@ncc_s_f_M_LN10
MOVI r3,6
MOVI r4,#T_DOUBLE
LA r5,0x40135D8E
CALL @ncc_add_global
LA r1,0xE23BF8B4
LA r2,@ncc_s_f_M_LOG2E
MOVI r3,7
MOVI r4,#T_DOUBLE
LA r5,0x3FB8AA3B
CALL @ncc_add_global
LA r1,0x8E85C04F
LA r2,@ncc_s_f_M_LOG10E
MOVI r3,8
MOVI r4,#T_DOUBLE
LA r5,0x3EDE5BD9
CALL @ncc_add_global
LA r1,0xA3889C3F
LA r2,@ncc_s_f_M_PI_2
MOVI r3,6
MOVI r4,#T_DOUBLE
LA r5,0x3FC90FDB
CALL @ncc_add_global
LA r1,0xA1889919
LA r2,@ncc_s_f_M_PI_4
MOVI r3,6
MOVI r4,#T_DOUBLE
LA r5,0x3F490FDB
CALL @ncc_add_global
LA r1,0xFB309866
LA r2,@ncc_s_f_M_1_PI
MOVI r3,6
MOVI r4,#T_DOUBLE
LA r5,0x3EA2F983
CALL @ncc_add_global
LA r1,0xEC36B5D9
LA r2,@ncc_s_f_M_2_PI
MOVI r3,6
MOVI r4,#T_DOUBLE
LA r5,0x3F22F983
CALL @ncc_add_global
LA r1,0xEDED4517
LA r2,@ncc_s_f_M_2_SQRTPI
MOVI r3,10
MOVI r4,#T_DOUBLE
LA r5,0x3F906EBB
CALL @ncc_add_global
LA r1,0x11B718D7
LA r2,@ncc_s_f_M_SQRT1_2
MOVI r3,9
MOVI r4,#T_DOUBLE
LA r5,0x3F3504F3
CALL @ncc_add_global
LA r1,0xF8A0BF5E
LA r2,@ncc_s_f_HUGE_VAL
MOVI r3,8
MOVI r4,#T_DOUBLE
LA r5,0x7F800000
CALL @ncc_add_global
LA r1,0x870B68B9
LA r2,@ncc_s_f_INFINITY
MOVI r3,8
MOVI r4,#T_DOUBLE
LA r5,0x7F800000
CALL @ncc_add_global
LA r1,0xB1CBBEDA
LA r2,@ncc_s_f_NAN
MOVI r3,3
MOVI r4,#T_DOUBLE
LA r5,0x7FC00000
CALL @ncc_add_global
; time.h
LA r1,0x5D3C9BE4
LA r2,@ncc_s_time
MOVI r3,4
MOVI r4,#B_TIME
MOVI r5,1
MOVI r6,#T_LONG
CALL @ncc_add_builtin
LA r1,0x15A40F5D
LA r2,@ncc_s_clock
MOVI r3,5
MOVI r4,#B_CLOCK
MOVI r5,0
MOVI r6,#T_LONG
CALL @ncc_add_builtin
LA r1,0xEDBEA49B
LA r2,@ncc_s_difftime
MOVI r3,8
MOVI r4,#B_DIFFTIME
MOVI r5,2
MOVI r6,#T_DOUBLE
CALL @ncc_add_builtin
LA r1,0x3A665C80
LA r2,@ncc_s_mktime
MOVI r3,6
MOVI r4,#B_MKTIME
MOVI r5,1
MOVI r6,#T_LONG
CALL @ncc_add_builtin
LA r1,0xE14DCFC1
LA r2,@ncc_s_localtime
MOVI r3,9
MOVI r4,#B_LOCALTIME
MOVI r5,1
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0x4426E788
LA r2,@ncc_s_gmtime
MOVI r3,6
MOVI r4,#B_GMTIME
MOVI r5,1
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0x69DC410B
LA r2,@ncc_s_asctime
MOVI r3,7
MOVI r4,#B_ASCTIME
MOVI r5,1
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r1,0x13A6EC13
LA r2,@ncc_s_ctime
MOVI r3,5
MOVI r4,#B_CTIME
MOVI r5,1
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
; locale.h
LA r1,0xD6B7F315
LA r2,@ncc_s_setlocale
MOVI r3,9
MOVI r4,#B_SETLOCALE
MOVI r5,2
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r1,0xA28515A9
LA r2,@ncc_s_localeconv
MOVI r3,10
MOVI r4,#B_LOCALECONV
MOVI r5,0
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
; signal.h
LA r1,0xBD7BBA09
LA r2,@ncc_s_signal
MOVI r3,6
MOVI r4,#B_SIGNAL
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0x5EF9ED23
LA r2,@ncc_s_raise
MOVI r3,5
MOVI r4,#B_RAISE
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; stdlib conversions
LA r1,0xFE7440F9
LA r2,@ncc_s_atof
MOVI r3,4
MOVI r4,#B_ATOF
MOVI r5,1
MOVI r6,#T_DOUBLE
CALL @ncc_add_builtin
LA r1,0x47CCED67
LA r2,@ncc_s_strtod
MOVI r3,6
MOVI r4,#B_STRTOD
MOVI r5,2
MOVI r6,#T_DOUBLE
CALL @ncc_add_builtin
; isnan (probe)
LA r1,0xB1B3C06A
LA r2,@ncc_s_isnan
MOVI r3,5
MOVI r4,#B_ISNAN
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
; stdio streams
LA r1,0x4DC909C5
LA r2,@ncc_s_fopen
MOVI r3,5
MOVI r4,#B_FOPEN
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0xC3DEBAF7
LA r2,@ncc_s_fclose
MOVI r3,6
MOVI r4,#B_FCLOSE
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x9466DD68
LA r2,@ncc_s_fgetc
MOVI r3,5
MOVI r4,#B_FGETC
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x23C63DEB
LA r2,@ncc_s_fputc
MOVI r3,5
MOVI r4,#B_FPUTC
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x8466C438
LA r2,@ncc_s_fgets
MOVI r3,5
MOVI r4,#B_FGETS
MOVI r5,3
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r1,0x33C6571B
LA r2,@ncc_s_fputs
MOVI r3,5
MOVI r4,#B_FPUTS
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xAE94BD2F
LA r2,@ncc_s_getchar
MOVI r3,7
MOVI r4,#B_GETCHAR
MOVI r5,0
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x83EB36DC
LA r2,@ncc_s_getc
MOVI r3,4
MOVI r4,#B_GETC
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x96183D4F
LA r2,@ncc_s_ungetc
MOVI r3,6
MOVI r4,#B_UNGETC
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x8C67B8F7
LA r2,@ncc_s_putc
MOVI r3,4
MOVI r4,#B_PUTC
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xE6AECF25
LA r2,@ncc_s_clearerr
MOVI r3,8
MOVI r4,#B_CLEARERR
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x36ACEE80
LA r2,@ncc_s_setvbuf
MOVI r3,7
MOVI r4,#B_SETVBUF
MOVI r5,4
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r2,@ncc_barg_setvbuf
ST r2,r1,#SY_ARG
LA r1,0x7E011206
LA r2,@ncc_s_vprintf
MOVI r3,7
MOVI r4,#B_VPRINTF
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x01BE7C82
LA r2,@ncc_s_vfprintf
MOVI r3,8
MOVI r4,#B_VFPRINTF
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xCA35402D
LA r2,@ncc_s_vsprintf
MOVI r3,8
MOVI r4,#B_VSPRINTF
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xA4383EF3
LA r2,@ncc_s_vsnprintf
MOVI r3,9
MOVI r4,#B_VSNPRINTF
MOVI r5,4
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r2,@ncc_barg_snprintf
ST r2,r1,#SY_ARG
LA r1,0x25A94A70
LA r2,@ncc_s_isalnum
MOVI r3,7
MOVI r4,#B_ISALNUM
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x61D09D1E
LA r2,@ncc_s_iscntrl
MOVI r3,7
MOVI r4,#B_ISCNTRL
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x3A2097F7
LA r2,@ncc_s_isgraph
MOVI r3,7
MOVI r4,#B_ISGRAPH
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xC41553D8
LA r2,@ncc_s_isprint
MOVI r3,7
MOVI r4,#B_ISPRINT
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x1AD615A7
LA r2,@ncc_s_ispunct
MOVI r3,7
MOVI r4,#B_ISPUNCT
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x00A52190
LA r2,@ncc_s_isxdigit
MOVI r3,8
MOVI r4,#B_ISXDIGIT
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x04744A6B
LA r2,@ncc_s_atol
MOVI r3,4
MOVI r4,#B_ATOL
MOVI r5,1
MOVI r6,#T_LONG
CALL @ncc_add_builtin
LA r1,0x0A108905
LA r2,@ncc_s_atoll
MOVI r3,5
MOVI r4,#B_ATOLL
MOVI r5,1
MOVI r6,#T_LONGLONG
CALL @ncc_add_builtin
LA r1,0xA52BCAF9
LA r2,@ncc_s_abort
MOVI r3,5
MOVI r4,#B_ABORT
MOVI r5,0
MOVI r6,#T_VOID
CALL @ncc_add_builtin
LA r1,0x6AED47BC
LA r2,@ncc_s_setbuf
MOVI r3,6
MOVI r4,#B_SETBUF
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x24A29F8F
LA r2,@ncc_s_wcschr
MOVI r3,6
MOVI r4,#B_WCSCHR
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0xED2AE2F9
LA r2,@ncc_s_wcsrchr
MOVI r3,7
MOVI r4,#B_WCSRCHR
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0x8FF437BA
LA r2,@ncc_s_wcsncmp
MOVI r3,7
MOVI r4,#B_WCSNCMP
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x84C65B34
LA r2,@ncc_s_wcsncpy
MOVI r3,7
MOVI r4,#B_WCSNCPY
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x7BEB1DE2
LA r2,@ncc_s_wcsncat
MOVI r3,7
MOVI r4,#B_WCSNCAT
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x4AEA75D3
LA r2,@ncc_s_wcsspn
MOVI r3,6
MOVI r4,#B_WCSSPN
MOVI r5,2
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r1,0xC3395A98
LA r2,@ncc_s_wcscspn
MOVI r3,7
MOVI r4,#B_WCSCSPN
MOVI r5,2
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r1,0xEFA33F19
LA r2,@ncc_s_wcspbrk
MOVI r3,7
MOVI r4,#B_WCSPBRK
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0x4EDFEEC3
LA r2,@ncc_s_wcsstr
MOVI r3,6
MOVI r4,#B_WCSSTR
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0x73991F62
LA r2,@ncc_s_wcstok
MOVI r3,6
MOVI r4,#B_WCSTOK
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0xF866346E
LA r2,@ncc_s_wmemchr
MOVI r3,7
MOVI r4,#B_WMEMCHR
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0xF472FA15
LA r2,@ncc_s_wmemcmp
MOVI r3,7
MOVI r4,#B_WMEMCMP
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0xEF2B8F1B
LA r2,@ncc_s_wmemcpy
MOVI r3,7
MOVI r4,#B_WMEMCPY
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0xDBC2DE5A
LA r2,@ncc_s_wmemmove
MOVI r3,8
MOVI r4,#B_WMEMMOVE
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x3017EAB1
LA r2,@ncc_s_wmemset
MOVI r3,7
MOVI r4,#B_WMEMSET
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pi_size
ST r2,r1,#SY_ARG
LA r1,0x300D481E
LA r2,@ncc_s_btowc
MOVI r3,5
MOVI r4,#B_BTOWC
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xAA2F01B8
LA r2,@ncc_s_wctob
MOVI r3,5
MOVI r4,#B_WCTOB
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x03D226B5
LA r2,@ncc_s_mblen
MOVI r3,5
MOVI r4,#B_MBLEN
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x8B57371D
LA r2,@ncc_s_mbtowc
MOVI r3,6
MOVI r4,#B_MBTOWC
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x9BFD6FC5
LA r2,@ncc_s_wctomb
MOVI r3,6
MOVI r4,#B_WCTOMB
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xC0176FC5
LA r2,@ncc_s_mbstowcs
MOVI r3,8
MOVI r4,#B_MBSTOWCS
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x8E351FBF
LA r2,@ncc_s_wcstombs
MOVI r3,8
MOVI r4,#B_WCSTOMBS
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x9626ADEE
LA r2,@ncc_s_exp2
MOVI r3,4
MOVI r4,#B_EXP2
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x10031ED9
LA r2,@ncc_s_log2
MOVI r3,4
MOVI r4,#B_LOG2
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xCBE26BF0
LA r2,@ncc_s_log1p
MOVI r3,5
MOVI r4,#B_LOG1P
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xBE4E74EA
LA r2,@ncc_s_expm1
MOVI r3,5
MOVI r4,#B_EXPM1
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x18265A25
LA r2,@ncc_s_hypot
MOVI r3,5
MOVI r4,#B_HYPOT
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x54619836
LA r2,@ncc_s_cbrt
MOVI r3,4
MOVI r4,#B_CBRT
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x10D2583F
LA r2,@ncc_s_sinh
MOVI r3,4
MOVI r4,#B_SINH
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xF45C461C
LA r2,@ncc_s_cosh
MOVI r3,4
MOVI r4,#B_COSH
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xBAB19E4A
LA r2,@ncc_s_asinh
MOVI r3,5
MOVI r4,#B_ASINH
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xEDF2C855
LA r2,@ncc_s_acosh
MOVI r3,5
MOVI r4,#B_ACOSH
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x07275075
LA r2,@ncc_s_atanh
MOVI r3,5
MOVI r4,#B_ATANH
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xD55E61E5
LA r2,@ncc_s_trunc
MOVI r3,5
MOVI r4,#B_TRUNC
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x4F0BE23B
LA r2,@ncc_s_round
MOVI r3,5
MOVI r4,#B_ROUND
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x085B162E
LA r2,@ncc_s_rint
MOVI r3,4
MOVI r4,#B_RINT
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xEB53FAD3
LA r2,@ncc_s_nearbyint
MOVI r3,9
MOVI r4,#B_NEARBYINT
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x0BC83BC5
LA r2,@ncc_s_copysign
MOVI r3,8
MOVI r4,#B_COPYSIGN
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x2F8F13BA
LA r2,@ncc_s_nan
MOVI r3,3
MOVI r4,#B_NAN
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x1E950E05
LA r2,@ncc_s_fdim
MOVI r3,4
MOVI r4,#B_FDIM
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xD3EF43C7
LA r2,@ncc_s_fma
MOVI r3,3
MOVI r4,#B_FMA
MOVI r5,3
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xEB6EDE7F
LA r2,@ncc_s_modf
MOVI r3,4
MOVI r4,#B_MODF
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x8C63F160
LA r2,@ncc_s_ldexp
MOVI r3,5
MOVI r4,#B_LDEXP
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x90E4E0DE
LA r2,@ncc_s_scalbn
MOVI r3,6
MOVI r4,#B_SCALBN
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x348D7A98
LA r2,@ncc_s_remainder
MOVI r3,9
MOVI r4,#B_REMAINDER
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x0678CABF
LA r2,@ncc_s_atan
MOVI r3,4
MOVI r4,#B_ATAN
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xBD26DBF7
LA r2,@ncc_s_atan2
MOVI r3,5
MOVI r4,#B_ATAN2
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xFEAE7EA6
LA r2,@ncc_s_asin
MOVI r3,4
MOVI r4,#B_ASIN
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x3C01DF1F
LA r2,@ncc_s_acos
MOVI r3,4
MOVI r4,#B_ACOS
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xD41E7BD8
LA r2,@ncc_s_atexit
MOVI r3,6
MOVI r4,#B_ATEXIT
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xB3002016
LA r2,@ncc_s__Exit
MOVI r3,5
MOVI r4,#B__EXIT
MOVI r5,1
MOVI r6,#T_VOID
CALL @ncc_add_builtin
LA r1,0x4734E946
LA r2,@ncc_s_vscanf
MOVI r3,6
MOVI r4,#B_VSCANF
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x0C5FFD02
LA r2,@ncc_s_vfscanf
MOVI r3,7
MOVI r4,#B_VFSCANF
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xD391E587
LA r2,@ncc_s_vsscanf
MOVI r3,7
MOVI r4,#B_VSSCANF
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x98FFAC6B
LA r2,@ncc_s_fgetpos
MOVI r3,7
MOVI r4,#B_FGETPOS
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x84EBA0CF
LA r2,@ncc_s_fsetpos
MOVI r3,7
MOVI r4,#B_FSETPOS
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xFD13491C
LA r2,@ncc_s_freopen
MOVI r3,7
MOVI r4,#B_FREOPEN
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xA30CDEF4
LA r2,@ncc_s_frexp
MOVI r3,5
MOVI r4,#B_FREXP
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x26789F12
LA r2,@ncc_s_nextafter
MOVI r3,9
MOVI r4,#B_NEXTAFTER
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x6E991783
LA r2,@ncc_s_wcstol
MOVI r3,6
MOVI r4,#B_WCSTOL
MOVI r5,3
MOVI r6,#T_LONG
CALL @ncc_add_builtin
LA r1,0x23E97CDC
LA r2,@ncc_s_wcstoul
MOVI r3,7
MOVI r4,#B_WCSTOUL
MOVI r5,3
MOVI r6,#T_ULONG
CALL @ncc_add_builtin
LA r1,0x0A00AD3D
LA r2,@ncc_s_wcstoll
MOVI r3,7
MOVI r4,#B_WCSTOLL
MOVI r5,3
MOVI r6,#T_LONGLONG
CALL @ncc_add_builtin
LA r1,0x388F4910
LA r2,@ncc_s_wcstoull
MOVI r3,8
MOVI r4,#B_WCSTOULL
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r1,0x7699241B
LA r2,@ncc_s_wcstod
MOVI r3,6
MOVI r4,#B_WCSTOD
MOVI r5,2
MOVI r6,#T_DOUBLE
CALL @ncc_add_builtin
LA r1,0x78992741
LA r2,@ncc_s_wcstof
MOVI r3,6
MOVI r4,#B_WCSTOF
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x0200A0A5
LA r2,@ncc_s_wcstold
MOVI r3,7
MOVI r4,#B_WCSTOLD
MOVI r5,2
MOVI r6,#T_DOUBLE
CALL @ncc_add_builtin
LA r1,0x4749493E
LA r2,@ncc_s_wcscoll
MOVI r3,7
MOVI r4,#B_WCSCOLL
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xF6FB2783
LA r2,@ncc_s_wcsxfrm
MOVI r3,7
MOVI r4,#B_WCSXFRM
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x78978610
LA r2,@ncc_s_erf
MOVI r3,3
MOVI r4,#B_ERF
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x4988A709
LA r2,@ncc_s_erfc
MOVI r3,4
MOVI r4,#B_ERFC
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x161E14A8
LA r2,@ncc_s_tgamma
MOVI r3,6
MOVI r4,#B_TGAMMA
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0xE0B8A600
LA r2,@ncc_s_lgamma
MOVI r3,6
MOVI r4,#B_LGAMMA
MOVI r5,1
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x1750BD42
LA r2,@ncc_s_iface_version
MOVI r3,13
MOVI r4,#B_IFVER
MOVI r5,0
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xE562AB48
LA r2,@ncc_s_div
MOVI r3,3
MOVI r4,#B_DIV
MOVI r5,2
LD r6,r0,#W_DIVTYPE
CALL @ncc_add_builtin
LA r1,0x91162DFE
LA r2,@ncc_s_ldiv
MOVI r3,4
MOVI r4,#B_LDIV
MOVI r5,2
LD r6,r0,#W_LDIVTYPE
CALL @ncc_add_builtin
LA r1,0x3CA92628
LA r2,@ncc_s_lldiv
MOVI r3,5
MOVI r4,#B_LLDIV
MOVI r5,2
LD r6,r0,#W_LLDIVTYPE
CALL @ncc_add_builtin
LA r1,0x23F04D1F
LA r2,@ncc_s_setitimer
MOVI r3,9
MOVI r4,#B_SETITIMER
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xD27CD00B
LA r2,@ncc_s_getitimer
MOVI r3,9
MOVI r4,#B_GETITIMER
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
; remaining standard C library names
LA r1,0x49CCF08D
LA r2,@ncc_s_strtof
MOVI r3,6
MOVI r4,#B_STRTOF
MOVI r5,2
MOVI r6,#T_FLOAT
CALL @ncc_add_builtin
LA r1,0x1A85AD31
LA r2,@ncc_s_strtold
MOVI r3,7
MOVI r4,#B_STRTOLD
MOVI r5,2
MOVI r6,#T_DOUBLE
CALL @ncc_add_builtin
LA r1,0x818E7D1B
LA r2,@ncc_s_llabs
MOVI r3,5
MOVI r4,#B_LLABS
MOVI r5,1
MOVI r6,#T_LONGLONG
CALL @ncc_add_builtin
LA r1,0xB1EE6F2E
LA r2,@ncc_s_strncat
MOVI r3,7
MOVI r4,#B_STRNCAT
MOVI r5,3
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0xE5DEE60E
LA r2,@ncc_s_remquo
MOVI r3,6
MOVI r4,#B_REMQUO
MOVI r5,3
MOVI r6,#T_DOUBLE
CALL @ncc_add_builtin
LA r1,0x38BD9BF1
LA r2,@ncc_s_mbsinit
MOVI r3,7
MOVI r4,#B_MBSINIT
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xFB5DD55B
LA r2,@ncc_s_mbrlen
MOVI r3,6
MOVI r4,#B_MBRLEN
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_mbrlen
ST r2,r1,#SY_ARG
LA r1,0x3558C047
LA r2,@ncc_s_mbrtowc
MOVI r3,7
MOVI r4,#B_MBRTOWC
MOVI r5,4
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_mbrtowc
ST r2,r1,#SY_ARG
LA r1,0x7801D91D
LA r2,@ncc_s_wcrtomb
MOVI r3,7
MOVI r4,#B_WCRTOMB
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r1,0x4138EC8D
LA r2,@ncc_s_mbsrtowcs
MOVI r3,9
MOVI r4,#B_MBSRTOWCS
MOVI r5,4
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x42583425
LA r2,@ncc_s_wcsrtombs
MOVI r3,9
MOVI r4,#B_WCSRTOMBS
MOVI r5,4
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG


LA r1,0x854B1879
LA r2,@ncc_s_fread
MOVI r3,5
MOVI r4,#B_FREAD
MOVI r5,4
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_fread
ST r2,r1,#SY_ARG
LA r1,0x8AF06C60
LA r2,@ncc_s_fwrite
MOVI r3,6
MOVI r4,#B_FWRITE
MOVI r5,4
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_fread
ST r2,r1,#SY_ARG
LA r1,0x937D1EF6
LA r2,@ncc_s_fprintf
MOVI r3,7
MOVI r4,#B_FPRINTF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,2
ST r2,r1,#SY_NL
LA r1,0x806806E5
LA r2,@ncc_s_fseek
MOVI r3,5
MOVI r4,#B_FSEEK
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x457B0DA6
LA r2,@ncc_s_ftell
MOVI r3,5
MOVI r4,#B_FTELL
MOVI r5,1
MOVI r6,#T_LONG
CALL @ncc_add_builtin
LA r1,0xDA112EAE
LA r2,@ncc_s_rewind
MOVI r3,6
MOVI r4,#B_REWIND
MOVI r5,1
MOVI r6,#T_VOID
CALL @ncc_add_builtin
LA r1,0xA94D67E5
LA r2,@ncc_s_feof
MOVI r3,4
MOVI r4,#B_FEOF
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x6E4CC81D
LA r2,@ncc_s_ferror
MOVI r3,6
MOVI r4,#B_FERROR
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x9798BBC1
LA r2,@ncc_s_fflush
MOVI r3,6
MOVI r4,#B_FFLUSH
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xDB9215FD
LA r2,@ncc_s_remove
MOVI r3,6
MOVI r4,#B_REMOVE
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x81F2B7D3
LA r2,@ncc_s_rename
MOVI r3,6
MOVI r4,#B_RENAME
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
; scanf family
LA r1,0x7F91078A
LA r2,@ncc_s_scanf
MOVI r3,5
MOVI r4,#B_SCANF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,1
ST r2,r1,#SY_NL
LA r1,0x33E99396
LA r2,@ncc_s_fscanf
MOVI r3,6
MOVI r4,#B_FSCANF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,2
ST r2,r1,#SY_NL
LA r1,0x03AB1E13
LA r2,@ncc_s_sscanf
MOVI r3,6
MOVI r4,#B_SSCANF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,2
ST r2,r1,#SY_NL
SUB r14,r14,r13
LD r15,r14,0
RET

; ncc_add_global: r1=hash r2=name r3=len r4=type r5=value
ncc_add_global:
ST r15,r14,0
ADD r14,r14,r13
ST r4,r0,#W_BRET
ST r5,r0,#W_AGVAL
ST r1,r0,#W_TKA+2
ST r3,r0,#W_TKA+3
ST r0,r0,#W_TKA
ST r0,r0,#W_TKA+1
LA r6,#W_TKA+#TK_TEXT
MOVI r7,3
ADD r7,r7,r3
SHR r7,r7,2
BCOPY r6,r2,r7
MOVI r1,#SK_GLOBAL
CALL @sym_get_cur
CALL @sym_entry
ST r1,r0,#W_AGSYM
LD r1,r0,#W_BRET
CALL @ty_size
ST r1,r0,#W_TMTYPE
LD r1,r0,#W_BRET
CALL @ty_align
ST r1,r0,#W_AMOFF
LD r1,r0,#W_GLOBP
LD r2,r0,#W_AMOFF
CALL @px_align_up
ST r1,r0,#W_GLOBP
LD r3,r0,#W_AGSYM
ST r1,r3,#SY_AUX
LD r2,r0,#W_BRET
ST r2,r3,#SY_TYPE
LD r2,r0,#W_TMTYPE
ST r2,r3,#SY_SIZE
MOVI r2,1
ST r2,r3,#SY_CLS
LD r2,r0,#W_TMTYPE
ADD r2,r2,r1
ST r2,r0,#W_GLOBP
LD r2,r0,#W_AGVAL
MOVI r3,4
CALL @ni_storev
LD r1,r0,#W_BRET
CALL @ty_kind
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[NE] @nag_d
LD r1,r0,#W_AGSYM
LD r1,r1,#SY_AUX
ADDI r1,r1,4
MOVI r2,0
MOVI r3,4
CALL @ni_storev
nag_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ncc_add_global64: r1=hash r2=name r3=len r4=type r5=lo r6=hi
ncc_add_global64:
ST r15,r14,0
ADD r14,r14,r13
ST r6,r0,#W_AGHI
CALL @ncc_add_global
LD r6,r0,#W_AGHI
LD r1,r0,#W_AGSYM
LD r1,r1,#SY_AUX
ADDI r1,r1,4
ADD r2,r6,r0
MOVI r3,4
CALL @ni_storev
SUB r14,r14,r13
LD r15,r14,0
RET

; ncc_add_member: r1=struct type r2=offset r3=hash r4=name r5=len
ncc_add_member:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_AMTYP
ST r2,r0,#W_AMOFF
ST r3,r0,#W_TKA+2
ST r5,r0,#W_TKA+3
ST r0,r0,#W_TKA
ST r0,r0,#W_TKA+1
LA r6,#W_TKA+#TK_TEXT
MOVI r7,3
ADD r7,r7,r5
SHR r7,r7,2
BCOPY r6,r4,r7
MOVI r1,#SK_MEMBER
CALL @sym_get_cur
ST r1,r0,#W_AGSYM
LD r2,r0,#W_MEMBP
ST r1,r2,0
LD r1,r0,#W_AMOFF
ST r1,r2,1
LD r1,r0,#W_AMTYP
ST r1,r2,2
ST r0,r2,3
ADDI r2,r2,4
ST r2,r0,#W_MEMBP
LD r1,r0,#W_TMTYPE
CALL @ty_addr
LD r2,r1,#TY_NMEM
ADD r2,r2,r13
ST r2,r1,#TY_NMEM
SUB r14,r14,r13
LD r15,r14,0
RET

; ncc_add_tm: built-in struct tm with nine int members
ncc_add_tm:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,#TY_STRUCT
CALL @ty_struct
ST r1,r0,#W_TMTYPE
CALL @ty_addr
LD r2,r0,#W_MEMBP
ST r2,r1,#TY_MEM
ST r0,r1,#TY_NMEM
MOVI r2,0
LA r3,0x8132EEA0
LA r4,@ncc_s_tm_sec
MOVI r5,6
CALL @ncc_add_mem9
MOVI r2,4
LA r3,0x9E42A269
LA r4,@ncc_s_tm_min
MOVI r5,6
CALL @ncc_add_mem9
MOVI r2,8
LA r3,0x56BE5619
LA r4,@ncc_s_tm_hour
MOVI r5,7
CALL @ncc_add_mem9
MOVI r2,12
LA r3,0xB525F854
LA r4,@ncc_s_tm_mday
MOVI r5,7
CALL @ncc_add_mem9
MOVI r2,16
LA r3,0x7E34F87F
LA r4,@ncc_s_tm_mon
MOVI r5,6
CALL @ncc_add_mem9
MOVI r2,20
LA r3,0x1BD6031A
LA r4,@ncc_s_tm_year
MOVI r5,7
CALL @ncc_add_mem9
MOVI r2,24
LA r3,0xE49FAC52
LA r4,@ncc_s_tm_wday
MOVI r5,7
CALL @ncc_add_mem9
MOVI r2,28
LA r3,0x9E92CD90
LA r4,@ncc_s_tm_yday
MOVI r5,7
CALL @ncc_add_mem9
MOVI r2,32
LA r3,0x8EAE9CF2
LA r4,@ncc_s_tm_isdst
MOVI r5,8
CALL @ncc_add_mem9
LD r1,r0,#W_TMTYPE
CALL @ty_addr
MOVI r2,36
ST r2,r1,#TY_SIZE
MOVI r2,4
ST r2,r1,#TY_ALIGN
LA r1,0x44454B4A
LA r2,@ncc_s_tm
MOVI r3,2
LD r4,r0,#W_TMTYPE
CALL @ncc_add_typedef
SUB r14,r14,r13
LD r15,r14,0
RET
ncc_add_mem9:
MOVI r1,#T_INT
JMP @ncc_add_member

; ncc_add_lconv: built-in struct lconv (glibc field order)
ncc_add_lconv:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,#TY_STRUCT
CALL @ty_struct
ST r1,r0,#W_TMTYPE
CALL @ty_addr
LD r2,r0,#W_MEMBP
ST r2,r1,#TY_MEM
ST r0,r1,#TY_NMEM
MOVI r2,0
LD r1,r0,#W_PTRC
LA r3,0x19841EA5
LA r4,@ncc_s_lc_decimal_point
MOVI r5,13
CALL @ncc_add_member
MOVI r2,4
LD r1,r0,#W_PTRC
LA r3,0x1B9379BF
LA r4,@ncc_s_lc_thousands_sep
MOVI r5,13
CALL @ncc_add_member
MOVI r2,8
LD r1,r0,#W_PTRC
LA r3,0x3F83622C
LA r4,@ncc_s_lc_grouping
MOVI r5,8
CALL @ncc_add_member
MOVI r2,12
LD r1,r0,#W_PTRC
LA r3,0x73D02314
LA r4,@ncc_s_lc_int_curr_symbol
MOVI r5,16
CALL @ncc_add_member
MOVI r2,16
LD r1,r0,#W_PTRC
LA r3,0xAF93D07B
LA r4,@ncc_s_lc_currency_symbol
MOVI r5,15
CALL @ncc_add_member
MOVI r2,20
LD r1,r0,#W_PTRC
LA r3,0x959100DC
LA r4,@ncc_s_lc_mon_decimal_point
MOVI r5,17
CALL @ncc_add_member
MOVI r2,24
LD r1,r0,#W_PTRC
LA r3,0x11EE1F0A
LA r4,@ncc_s_lc_mon_thousands_sep
MOVI r5,18
CALL @ncc_add_member
MOVI r2,28
LD r1,r0,#W_PTRC
LA r3,0xD6149C73
LA r4,@ncc_s_lc_mon_grouping
MOVI r5,12
CALL @ncc_add_member
MOVI r2,32
LD r1,r0,#W_PTRC
LA r3,0x5C182B3A
LA r4,@ncc_s_lc_positive_sign
MOVI r5,13
CALL @ncc_add_member
MOVI r2,36
LD r1,r0,#W_PTRC
LA r3,0x9D4226FA
LA r4,@ncc_s_lc_negative_sign
MOVI r5,13
CALL @ncc_add_member
MOVI r2,40
MOVI r1,#T_CHAR
LA r3,0x53EB030E
LA r4,@ncc_s_lc_int_frac_digits
MOVI r5,15
CALL @ncc_add_member
MOVI r2,41
MOVI r1,#T_CHAR
LA r3,0xD50A76D4
LA r4,@ncc_s_lc_frac_digits
MOVI r5,11
CALL @ncc_add_member
MOVI r2,42
MOVI r1,#T_CHAR
LA r3,0x3756EE40
LA r4,@ncc_s_lc_p_cs_precedes
MOVI r5,13
CALL @ncc_add_member
MOVI r2,43
MOVI r1,#T_CHAR
LA r3,0xC8010025
LA r4,@ncc_s_lc_p_sep_by_space
MOVI r5,15
CALL @ncc_add_member
MOVI r2,44
MOVI r1,#T_CHAR
LA r3,0xC22385E6
LA r4,@ncc_s_lc_n_cs_precedes
MOVI r5,13
CALL @ncc_add_member
MOVI r2,45
MOVI r1,#T_CHAR
LA r3,0x2AAA6ECF
LA r4,@ncc_s_lc_n_sep_by_space
MOVI r5,15
CALL @ncc_add_member
MOVI r2,46
MOVI r1,#T_CHAR
LA r3,0x660ECA3A
LA r4,@ncc_s_lc_p_sign_posn
MOVI r5,11
CALL @ncc_add_member
MOVI r2,47
MOVI r1,#T_CHAR
LA r3,0xDEE62094
LA r4,@ncc_s_lc_n_sign_posn
MOVI r5,11
CALL @ncc_add_member
MOVI r2,48
MOVI r1,#T_CHAR
LA r3,0x2638486E
LA r4,@ncc_s_lc_int_p_cs_precedes
MOVI r5,17
CALL @ncc_add_member
MOVI r2,49
MOVI r1,#T_CHAR
LA r3,0x5596DDE7
LA r4,@ncc_s_lc_int_p_sep_by_space
MOVI r5,19
CALL @ncc_add_member
MOVI r2,50
MOVI r1,#T_CHAR
LA r3,0xFC2BA1F8
LA r4,@ncc_s_lc_int_n_cs_precedes
MOVI r5,17
CALL @ncc_add_member
MOVI r2,51
MOVI r1,#T_CHAR
LA r3,0x8FDD14CD
LA r4,@ncc_s_lc_int_n_sep_by_space
MOVI r5,19
CALL @ncc_add_member
MOVI r2,52
MOVI r1,#T_CHAR
LA r3,0x5B04609C
LA r4,@ncc_s_lc_int_p_sign_posn
MOVI r5,15
CALL @ncc_add_member
MOVI r2,53
MOVI r1,#T_CHAR
LA r3,0x6A100872
LA r4,@ncc_s_lc_int_n_sign_posn
MOVI r5,15
CALL @ncc_add_member
LD r1,r0,#W_TMTYPE
CALL @ty_addr
MOVI r2,56
ST r2,r1,#TY_SIZE
MOVI r2,4
ST r2,r1,#TY_ALIGN
LA r1,0x2EE946D5
LA r2,@ncc_s_lconv
MOVI r3,5
LD r4,r0,#W_TMTYPE
CALL @ncc_add_typedef
; qsort(base,n,size,cmp)
LA r1,0xBE456288
LA r2,@ncc_s_qsort
MOVI r3,5
MOVI r4,#B_QSORT
MOVI r5,4
MOVI r6,#T_VOID
CALL @ncc_add_builtin
LA r2,@ncc_barg_fread
ST r2,r1,#SY_ARG
; bsearch(key,base,n,size,cmp)
LA r1,0xE039B2C9
LA r2,@ncc_s_bsearch
MOVI r3,7
MOVI r4,#B_BSEARCH
MOVI r5,5
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_bsearch
ST r2,r1,#SY_ARG
; setjmp/longjmp
LA r1,0xBF979A06
LA r2,@ncc_s_setjmp
MOVI r3,6
MOVI r4,#B_SETJMP
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xC8F2ABD6
LA r2,@ncc_s_longjmp
MOVI r3,7
MOVI r4,#B_LONGJMP
MOVI r5,2
MOVI r6,#T_VOID
CALL @ncc_add_builtin
LA r1,0x12CFF05A
LA r2,@ncc_s_jmp_buf
MOVI r3,7
LD r4,r0,#W_PTRV
CALL @ncc_add_typedef
; strftime
LA r1,0x0B30AAE3
LA r2,@ncc_s_strftime
MOVI r3,8
MOVI r4,#B_STRFTIME
MOVI r5,4
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_strftime
ST r2,r1,#SY_ARG
; tmpnam/tmpfile
LA r1,0xA6B648DA
LA r2,@ncc_s_tmpnam
MOVI r3,6
MOVI r4,#B_TMPNAM
MOVI r5,1
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r1,0x94E5B448
LA r2,@ncc_s_tmpfile
MOVI r3,7
MOVI r4,#B_TMPFILE
MOVI r5,0
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
; wide strings
LA r1,0xA4E39B3B
LA r2,@ncc_s_wcslen
MOVI r3,6
MOVI r4,#B_WCSLEN
MOVI r5,1
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r1,0x28976CE8
LA r2,@ncc_s_wcscmp
MOVI r3,6
MOVI r4,#B_WCSCMP
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x2D681692
LA r2,@ncc_s_wcscpy
MOVI r3,6
MOVI r4,#B_WCSCPY
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0x2C8CE5D8
LA r2,@ncc_s_wcscat
MOVI r3,6
MOVI r4,#B_WCSCAT
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0x19EBECDA
LA r2,@ncc_s_alarm
MOVI r3,5
MOVI r4,#B_ALARM
MOVI r5,1
MOVI r6,#T_UINT
CALL @ncc_add_builtin
; extra string helpers
LA r1,0xB573D07F
LA r2,@ncc_s_strspn
MOVI r3,6
MOVI r4,#B_STRSPN
MOVI r5,2
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r1,0xD462345C
LA r2,@ncc_s_strcspn
MOVI r3,7
MOVI r4,#B_STRCSPN
MOVI r5,2
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r1,0x6B070B35
LA r2,@ncc_s_strpbrk
MOVI r3,7
MOVI r4,#B_STRPBRK
MOVI r5,2
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r1,0x3CCCDC16
LA r2,@ncc_s_strtok
MOVI r3,6
MOVI r4,#B_STRTOK
MOVI r5,2
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r1,0x4DDDED5A
LA r2,@ncc_s_getenv
MOVI r3,6
MOVI r4,#B_GETENV
MOVI r5,1
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r1,0x491E0A9C
LA r2,@ncc_s_system
MOVI r3,6
MOVI r4,#B_SYSTEM
MOVI r5,1
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xAF4975FD
LA r2,@ncc_s_memchr
MOVI r3,6
MOVI r4,#B_MEMCHR
MOVI r5,3
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x54524C02
LA r2,@ncc_s_strcoll
MOVI r3,7
MOVI r4,#B_STRCOLL
MOVI r5,2
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0xE9B5B52F
LA r2,@ncc_s_strxfrm
MOVI r3,7
MOVI r4,#B_STRXFRM
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_pp_size
ST r2,r1,#SY_ARG
LA r1,0x76A5D196
LA r2,@ncc_s_strerror
MOVI r3,8
MOVI r4,#B_STRERROR
MOVI r5,1
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r1,0x74BFD75F
LA r2,@ncc_s_perror
MOVI r3,6
MOVI r4,#B_PERROR
MOVI r5,1
MOVI r6,#T_VOID
CALL @ncc_add_builtin
LA r1,0x9C5BBF15
LA r2,@ncc_s_wprintf
MOVI r3,7
MOVI r4,#B_WPRINTF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,1
ST r2,r1,#SY_NL
LA r1,0xF240C78F
LA r2,@ncc_s_wscanf
MOVI r3,6
MOVI r4,#B_WSCANF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,1
ST r2,r1,#SY_NL
; C11 <uchar.h>
LA r1,0x6CFB2385
LA r2,@ncc_s_mbrtoc16
MOVI r3,8
MOVI r4,#B_MBRTOC16
MOVI r5,4
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_mbrtowc
ST r2,r1,#SY_ARG
LA r1,0x7E1763E3
LA r2,@ncc_s_c16rtomb
MOVI r3,8
MOVI r4,#B_C16RTOMB
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r1,0x78F6B93B
LA r2,@ncc_s_mbrtoc32
MOVI r3,8
MOVI r4,#B_MBRTOC32
MOVI r5,4
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r2,@ncc_barg_mbrtowc
ST r2,r1,#SY_ARG
LA r1,0x3E381171
LA r2,@ncc_s_c32rtomb
MOVI r3,8
MOVI r4,#B_C32RTOMB
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
; wide stdio f/s/v variants
LA r1,0xCDB17C91
LA r2,@ncc_s_fwprintf
MOVI r3,8
MOVI r4,#B_FWPRINTF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,2
ST r2,r1,#SY_NL
LA r1,0x12CD01FB
LA r2,@ncc_s_fwscanf
MOVI r3,7
MOVI r4,#B_FWSCANF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,2
ST r2,r1,#SY_NL
LA r1,0xDB2DD230
LA r2,@ncc_s_swprintf
MOVI r3,8
MOVI r4,#B_SWPRINTF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,3
ST r2,r1,#SY_NL
LA r2,@ncc_barg_snprintf
ST r2,r1,#SY_ARG
LA r1,0x9C9DEE30
LA r2,@ncc_s_swscanf
MOVI r3,7
MOVI r4,#B_SWSCANF
MOVI r5,0xFFFF
MOVI r6,#T_INT
CALL @ncc_add_builtin
MOVI r2,2
ST r2,r1,#SY_NL
LA r1,0x1CB2FBBD
LA r2,@ncc_s_vfwprintf
MOVI r3,9
MOVI r4,#B_VFWPRINTF
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x5EA48BE4
LA r2,@ncc_s_vswprintf
MOVI r3,9
MOVI r4,#B_VSWPRINTF
MOVI r5,4
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r2,@ncc_barg_snprintf
ST r2,r1,#SY_ARG
LA r1,0xE163A3B7
LA r2,@ncc_s_vfwscanf
MOVI r3,8
MOVI r4,#B_VFWSCANF
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x6A1D5624
LA r2,@ncc_s_vswscanf
MOVI r3,8
MOVI r4,#B_VSWSCANF
MOVI r5,3
MOVI r6,#T_INT
CALL @ncc_add_builtin
LA r1,0x3FCCE0CF
LA r2,@ncc_s_strtol
MOVI r3,6
MOVI r4,#B_STRTOL
MOVI r5,3
MOVI r6,#T_LONG
CALL @ncc_add_builtin
LA r1,0xC6FD0D8
LA r2,@ncc_s_strtoul
MOVI r3,7
MOVI r4,#B_STRTOUL
MOVI r5,3
MOVI r6,#T_ULONG
CALL @ncc_add_builtin
LA r1,0x1285A099
LA r2,@ncc_s_strtoll
MOVI r3,7
MOVI r4,#B_STRTOLL
MOVI r5,3
MOVI r6,#T_LONGLONG
CALL @ncc_add_builtin
LA r1,0x48058B5C
LA r2,@ncc_s_strtoull
MOVI r3,8
MOVI r4,#B_STRTOULL
MOVI r5,3
MOVI r6,#T_ULONGLONG
CALL @ncc_add_builtin
LA r1,0x49053E05
LA r2,@ncc_s_strrchr
MOVI r3,7
MOVI r4,#B_STRRCHR
MOVI r5,2
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r1,0xD4F595B7
LA r2,@ncc_s_strndup
MOVI r3,7
MOVI r4,#B_STRNDUP
MOVI r5,2
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r2,@ncc_barg_ptr_size
ST r2,r1,#SY_ARG
LA r1,0x1C3EE03C
LA r2,@ncc_s_stpcpy
MOVI r3,6
MOVI r4,#B_STPCPY
MOVI r5,2
LD r6,r0,#W_PTRC
CALL @ncc_add_builtin
LA r1,0xC842BD37
LA r2,@ncc_s_memccpy
MOVI r3,7
MOVI r4,#B_MEMCCPY
MOVI r5,4
LD r6,r0,#W_PTRV
CALL @ncc_add_builtin
LA r2,@ncc_barg_memccpy
ST r2,r1,#SY_ARG
CALL @ncc_extra_types
CALL @ncc_extra_builtins
CALL @ncc_headers_init
SUB r14,r14,r13
LD r15,r14,0
RET

; ncc_add_builtin: r1=hash r2=name(word addr) r3=len r4=id r5=nargs
ncc_add_builtin:
ST r15,r14,0
ADD r14,r14,r13
ST r4,r0,#W_BID
ST r5,r0,#W_BNP
ST r6,r0,#W_BRET
ST r1,r0,#W_TKA+2
ST r3,r0,#W_TKA+3
ST r0,r0,#W_TKA
ST r0,r0,#W_TKA+1
; copy packed name into token text
LA r6,#W_TKA+#TK_TEXT
MOVI r7,3
ADD r7,r7,r3
SHR r7,r7,2
BCOPY r6,r2,r7
MOVI r1,4
CALL @sym_get_cur
CALL @sym_entry
LD r4,r0,#W_TKA+2
ST r4,r1,#SY_HASH
LD r4,r0,#W_BID
ST r4,r1,#SY_AUX
LD r5,r0,#W_BNP
ST r5,r1,#SY_NP
LD r5,r0,#W_BRET
ST r5,r1,#SY_TYPE
ST r0,r1,#SY_ARG
ST r0,r1,#SY_SIZE
SUB r14,r14,r13
LD r15,r14,0
RET

; ncc_add_typedef: r1=hash r2=name(word addr) r3=len r4=type
ncc_add_typedef:
ST r15,r14,0
ADD r14,r14,r13
ST r4,r0,#W_BRET
ST r1,r0,#W_TKA+2
ST r3,r0,#W_TKA+3
ST r0,r0,#W_TKA
ST r0,r0,#W_TKA+1
LA r6,#W_TKA+#TK_TEXT
MOVI r7,3
ADD r7,r7,r3
SHR r7,r7,2
BCOPY r6,r2,r7
MOVI r1,#SK_TYPE
CALL @sym_get_cur
CALL @sym_entry
LD r4,r0,#W_BRET
ST r4,r1,#SY_TYPE
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_BRET
CALL @ty_size
LD r4,r0,#W_TY_TMP
ST r1,r4,#SY_SIZE
ST r0,r4,#SY_CLS
SUB r14,r14,r13
LD r15,r14,0
RET

; ncc_add_enum_const: r1=hash r2=name r3=len r4=value
ncc_add_enum_const:
ST r15,r14,0
ADD r14,r14,r13
ST r4,r0,#W_BRET
ST r1,r0,#W_TKA+2
ST r3,r0,#W_TKA+3
ST r0,r0,#W_TKA
ST r0,r0,#W_TKA+1
LA r6,#W_TKA+#TK_TEXT
MOVI r7,3
ADD r7,r7,r3
SHR r7,r7,2
BCOPY r6,r2,r7
MOVI r1,#SK_ENUM
CALL @sym_get_cur
CALL @sym_entry
LD r4,r0,#W_BRET
ST r4,r1,#SY_AUX
MOVI r4,#T_INT
ST r4,r1,#SY_TYPE
MOVI r4,4
ST r4,r1,#SY_SIZE
ST r0,r1,#SY_CLS
SUB r14,r14,r13
LD r15,r14,0
RET

ncc_s_putchar:
.str "putchar"
ncc_s_printint:
.str "print_int"
ncc_s_puts:
.str "puts"
ncc_s_printhex:
.str "print_hex"
ncc_s_printstr:
.str "print_str"
ncc_s_printf:
.str "printf"
ncc_barg_size1:
.word 0,14
ncc_barg_size2:
.word 0,14,0,14
ncc_barg_ptr_size:
.word 0,0,0,14
ncc_barg_pp_size:
.word 0,0,0,0,0,14
ncc_barg_pi_size:
.word 0,0,0,0,0,14
ncc_barg_memccpy:
.word 0,0,0,0,0,0,0,14
ncc_barg_setvbuf:
.word 0,0,0,0,0,0,0,14
ncc_barg_fread:
.word 0,0,0,14,0,14,0,0
ncc_barg_bsearch:
.word 0,0,0,0,0,14,0,14,0,0
ncc_barg_strftime:
.word 0,0,0,14,0,0,0,0
ncc_barg_mbrlen:
.word 0,0,0,14,0,0
ncc_barg_mbrtowc:
.word 0,0,0,0,0,14,0,0
ncc_barg_snprintf:
.word 0,0,0,14,0,0
ncc_s_malloc:
.str "malloc"
ncc_s_free:
.str "free"
ncc_s_calloc:
.str "calloc"
ncc_s_realloc:
.str "realloc"
ncc_s_strlen:
.str "strlen"
ncc_s_strcmp:
.str "strcmp"
ncc_s_strncmp:
.str "strncmp"
ncc_s_strcpy:
.str "strcpy"
ncc_s_strncpy:
.str "strncpy"
ncc_s_strcat:
.str "strcat"
ncc_s_memcpy:
.str "memcpy"
ncc_s_memset:
.str "memset"
ncc_s_memcmp:
.str "memcmp"
ncc_s_atoi:
.str "atoi"
ncc_s_abs:
.str "abs"
ncc_s_exit:
.str "exit"
ncc_s_va_start:
.str "va_start"
ncc_s_operator:
.str "operator"
ncc_s_friend:
.str "friend"
ncc_s_va_arg:
.str "va_arg"
ncc_s_va_end:
.str "va_end"
ncc_s_size_t:
.str "size_t"
ncc_s_ptrdiff_t:
.str "ptrdiff_t"
ncc_s_intptr_t:
.str "intptr_t"
ncc_s_uintptr_t:
.str "uintptr_t"
ncc_s_time_t:
.str "time_t"
ncc_s_clock_t:
.str "clock_t"
ncc_s_FILE:
.str "FILE"
ncc_s_sig_atomic_t:
.str "sig_atomic_t"
ncc_s_wchar_t:
.str "wchar_t"
ncc_s_wint_t:
.str "wint_t"
ncc_s_mbstate_t:
.str "mbstate_t"
ncc_s_stdin:
.str "stdin"
ncc_s_stdout:
.str "stdout"
ncc_s_stderr:
.str "stderr"
ncc_s_tm:
.str "tm"
ncc_s_tm_sec:
.str "tm_sec"
ncc_s_tm_min:
.str "tm_min"
ncc_s_tm_hour:
.str "tm_hour"
ncc_s_tm_mday:
.str "tm_mday"
ncc_s_tm_mon:
.str "tm_mon"
ncc_s_tm_year:
.str "tm_year"
ncc_s_tm_wday:
.str "tm_wday"
ncc_s_tm_yday:
.str "tm_yday"
ncc_s_tm_isdst:
.str "tm_isdst"
ncc_s_c_NULL:
.str "NULL"
ncc_s_c_EOF:
.str "EOF"
ncc_s_c_EXIT_SUCCESS:
.str "EXIT_SUCCESS"
ncc_s_c_EXIT_FAILURE:
.str "EXIT_FAILURE"
ncc_s_c_SEEK_SET:
.str "SEEK_SET"
ncc_s_c_SEEK_CUR:
.str "SEEK_CUR"
ncc_s_c_SEEK_END:
.str "SEEK_END"
ncc_s_c_CLOCKS_PER_SEC:
.str "CLOCKS_PER_SEC"
ncc_s_c_RAND_MAX:
.str "RAND_MAX"
ncc_s_c_INT_MAX:
.str "INT_MAX"
ncc_s_c_INT_MIN:
.str "INT_MIN"
ncc_s_c_UINT_MAX:
.str "UINT_MAX"
ncc_s_c_LONG_MAX:
.str "LONG_MAX"
ncc_s_c_LONG_MIN:
.str "LONG_MIN"
ncc_s_c_ULONG_MAX:
.str "ULONG_MAX"
ncc_s_c_CHAR_BIT:
.str "CHAR_BIT"
ncc_s_c_SCHAR_MIN:
.str "SCHAR_MIN"
ncc_s_c_SCHAR_MAX:
.str "SCHAR_MAX"
ncc_s_c_UCHAR_MAX:
.str "UCHAR_MAX"
ncc_s_c_SHRT_MIN:
.str "SHRT_MIN"
ncc_s_c_SHRT_MAX:
.str "SHRT_MAX"
ncc_s_c_USHRT_MAX:
.str "USHRT_MAX"
ncc_s_c_SIZE_MAX:
.str "SIZE_MAX"
ncc_s_c_SIGINT:
.str "SIGINT"
ncc_s_c_SIGILL:
.str "SIGILL"
ncc_s_c_SIGABRT:
.str "SIGABRT"
ncc_s_c_SIGFPE:
.str "SIGFPE"
ncc_s_c_SIGSEGV:
.str "SIGSEGV"
ncc_s_c_SIGTERM:
.str "SIGTERM"
ncc_s_c_SIG_DFL:
.str "SIG_DFL"
ncc_s_c_SIG_IGN:
.str "SIG_IGN"
ncc_s_f_M_PI:
.str "M_PI"
ncc_s_f_M_E:
.str "M_E"
ncc_s_f_M_SQRT2:
.str "M_SQRT2"
ncc_s_f_M_LN2:
.str "M_LN2"
ncc_s_f_M_LN10:
.str "M_LN10"
ncc_s_f_M_LOG2E:
.str "M_LOG2E"
ncc_s_f_M_LOG10E:
.str "M_LOG10E"
ncc_s_f_M_PI_2:
.str "M_PI_2"
ncc_s_f_M_PI_4:
.str "M_PI_4"
ncc_s_f_M_1_PI:
.str "M_1_PI"
ncc_s_f_M_2_PI:
.str "M_2_PI"
ncc_s_f_M_2_SQRTPI:
.str "M_2_SQRTPI"
ncc_s_f_M_SQRT1_2:
.str "M_SQRT1_2"
ncc_s_f_HUGE_VAL:
.str "HUGE_VAL"
ncc_s_f_INFINITY:
.str "INFINITY"
ncc_s_f_NAN:
.str "NAN"
ncc_s_time:
.str "time"
ncc_s_clock:
.str "clock"
ncc_s_difftime:
.str "difftime"
ncc_s_mktime:
.str "mktime"
ncc_s_localtime:
.str "localtime"
ncc_s_gmtime:
.str "gmtime"
ncc_s_asctime:
.str "asctime"
ncc_s_ctime:
.str "ctime"
ncc_s_setlocale:
.str "setlocale"
ncc_s_localeconv:
.str "localeconv"
ncc_s_signal:
.str "signal"
ncc_s_raise:
.str "raise"
ncc_s_atof:
.str "atof"
ncc_s_strtod:
.str "strtod"
ncc_s_isnan:
.str "isnan"
ncc_s_lconv:
.str "lconv"
ncc_s_lc_decimal_point:
.str "decimal_point"
ncc_s_lc_thousands_sep:
.str "thousands_sep"
ncc_s_lc_grouping:
.str "grouping"
ncc_s_lc_int_curr_symbol:
.str "int_curr_symbol"
ncc_s_lc_currency_symbol:
.str "currency_symbol"
ncc_s_lc_mon_decimal_point:
.str "mon_decimal_point"
ncc_s_lc_mon_thousands_sep:
.str "mon_thousands_sep"
ncc_s_lc_mon_grouping:
.str "mon_grouping"
ncc_s_lc_positive_sign:
.str "positive_sign"
ncc_s_lc_negative_sign:
.str "negative_sign"
ncc_s_lc_int_frac_digits:
.str "int_frac_digits"
ncc_s_lc_frac_digits:
.str "frac_digits"
ncc_s_lc_p_cs_precedes:
.str "p_cs_precedes"
ncc_s_lc_p_sep_by_space:
.str "p_sep_by_space"
ncc_s_lc_n_cs_precedes:
.str "n_cs_precedes"
ncc_s_lc_n_sep_by_space:
.str "n_sep_by_space"
ncc_s_lc_p_sign_posn:
.str "p_sign_posn"
ncc_s_lc_n_sign_posn:
.str "n_sign_posn"
ncc_s_lc_int_p_cs_precedes:
.str "int_p_cs_precedes"
ncc_s_lc_int_p_sep_by_space:
.str "int_p_sep_by_space"
ncc_s_lc_int_n_cs_precedes:
.str "int_n_cs_precedes"
ncc_s_lc_int_n_sep_by_space:
.str "int_n_sep_by_space"
ncc_s_lc_int_p_sign_posn:
.str "int_p_sign_posn"
ncc_s_lc_int_n_sign_posn:
.str "int_n_sign_posn"
ncc_s_fopen:
.str "fopen"
ncc_s_fclose:
.str "fclose"
ncc_s_fgetc:
.str "fgetc"
ncc_s_fputc:
.str "fputc"
ncc_s_fgets:
.str "fgets"
ncc_s_fputs:
.str "fputs"
ncc_s_fread:
.str "fread"
ncc_s_fwrite:
.str "fwrite"
ncc_s_fprintf:
.str "fprintf"
ncc_s_fseek:
.str "fseek"
ncc_s_ftell:
.str "ftell"
ncc_s_rewind:
.str "rewind"
ncc_s_feof:
.str "feof"
ncc_s_ferror:
.str "ferror"
ncc_s_fflush:
.str "fflush"
ncc_s_remove:
.str "remove"
ncc_s_rename:
.str "rename"
ncc_s_scanf:
.str "scanf"
ncc_s_fscanf:
.str "fscanf"
ncc_s_sscanf:
.str "sscanf"
ncc_s_va_list:
.str "va_list"
ncc_s_bool:
.str "bool"
ncc_s_true:
.str "true"
ncc_s_false:
.str "false"
ncc_s_nullptr:
.str "nullptr"
ncc_s_override:
.str "override"
ncc_s_final:
.str "final"
ncc_s_noexcept:
.str "noexcept"
ncc_s_typeid:
.str "typeid"
ncc_s_explicit:
.str "explicit"
ncc_s_std:
.str "std"
ncc_s_type_info:
.str "type_info"
ncc_s_name:
.str "name"
ncc_s_before:
.str "before"
ncc_s_hash_code:
.str "hash_code"
ncc_tn_void:
.str "void"
ncc_tn_char:
.str "char"
ncc_tn_uchar:
.str "unsigned char"
ncc_tn_short:
.str "short"
ncc_tn_ushort:
.str "unsigned short"
ncc_tn_int:
.str "int"
ncc_tn_uint:
.str "unsigned int"
ncc_tn_long:
.str "long"
ncc_tn_ulong:
.str "unsigned long"
ncc_tn_float:
.str "float"
ncc_tn_double:
.str "double"
ncc_tn_bool:
.str "bool"
ncc_tn_ll:
.str "long long"
ncc_tn_ull:
.str "unsigned long long"
ncc_tn_tinfo:
.str "std::type_info"
ncc_tn_unnamed:
.str "<unnamed>"
ncc_s_move:
.str "move"
ncc_s_forward:
.str "forward"
ncc_s_sprintf:
.str "sprintf"
ncc_s_snprintf:
.str "snprintf"
ncc_s_sin:
.str "sin"
ncc_s_cos:
.str "cos"
ncc_s_sqrt:
.str "sqrt"
ncc_s_fabs:
.str "fabs"
ncc_s_pow:
.str "pow"
ncc_s_exp:
.str "exp"
ncc_s_log:
.str "log"
ncc_s_log10:
.str "log10"
ncc_s_tanh:
.str "tanh"
ncc_s_floor:
.str "floor"
ncc_s_ceil:
.str "ceil"
ncc_s_fmod:
.str "fmod"
ncc_s_fmin:
.str "fmin"
ncc_s_fmax:
.str "fmax"
ncc_s_dp4b:
.str "dp4b"
ncc_s_aligned_alloc:
.str "aligned_alloc"
ncc_s_tan:
.str "tan"
ncc_s_strchr:
.str "strchr"
ncc_s_strstr:
.str "strstr"
ncc_s_strdup:
.str "strdup"
ncc_s_isdigit:
.str "isdigit"
ncc_s_isalpha:
.str "isalpha"
ncc_s_isspace:
.str "isspace"
ncc_s_isupper:
.str "isupper"
ncc_s_islower:
.str "islower"
ncc_s_toupper:
.str "toupper"
ncc_s_tolower:
.str "tolower"
ncc_s_rand:
.str "rand"
ncc_s_srand:
.str "srand"
ncc_s_labs:
.str "labs"
ncc_s_memmove:
.str "memmove"

; ================================================================== STRING POOL
; str_add_cur: current K_STRING token -> r1 = byte address of a NUL-terminated
; C string in the read-only byte region (4 chars per NaN word).
str_add_cur:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_STRP
ST r2,r0,#R_T0
LD r3,r0,#W_TKA+3
ADD r3,r3,r13
ADD r4,r2,r3
LA r5,#C_ROEND
CMP r4,r5
JMP[LT] @sac_room
MOVI r1,4
JMP @ncc_err
sac_room:
LA r5,#W_TKA+#TK_TEXT
SHL r5,r5,2
LD r6,r0,#W_TKA+3
MOVI r7,0
sac_l:
CMP r7,r6
JMP[GE] @sac_end
LDB r1,r5,0
STB r1,r2,0
ADD r5,r5,r13
ADD r2,r2,r13
ADD r7,r7,r13
JMP @sac_l
sac_end:
STB r0,r2,0
ADD r2,r2,r13
ST r2,r0,#W_STRP
LD r1,r0,#R_T0
SUB r14,r14,r13
LD r15,r14,0
RET

; tinfo_add_bytes: r1=byte src ptr, r2=len -> r1=byte dest ptr in C_RODATA
; copy len bytes and append NUL, advancing W_STRP.
tinfo_add_bytes:
ST r1,r0,#W_TI_SRC
ST r2,r0,#W_TI_LEN
LD r3,r0,#W_STRP
ST r3,r0,#W_TI_DST
ADD r4,r3,r2
ADD r4,r4,r13
LA r5,#C_TINFO
CMP r4,r5
JMP[LT] @tiab_room
MOVI r1,4
JMP @ncc_err
tiab_room:
ST r0,r0,#W_TI_I
tiab_l:
LD r1,r0,#W_TI_I
LD r2,r0,#W_TI_LEN
CMP r1,r2
JMP[GE] @tiab_done
LD r3,r0,#W_TI_SRC
ADD r3,r3,r1
LDB r4,r3,0
LD r5,r0,#W_TI_DST
ADD r5,r5,r1
STB r4,r5,0
ADD r1,r1,r13
ST r1,r0,#W_TI_I
JMP @tiab_l
tiab_done:
LD r1,r0,#W_TI_DST
LD r2,r0,#W_TI_LEN
ADD r2,r1,r2
STB r0,r2,0
ADD r2,r2,r13
ST r2,r0,#W_STRP
LD r1,r0,#W_TI_DST
RET

; tinfo_add_cstr: r1=byte ptr to NUL-terminated packed string -> r1=dest ptr
tinfo_add_cstr:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TI_SRC
MOVI r2,0
tiac_l:
LD r1,r0,#W_TI_SRC
ADD r1,r1,r2
LDB r3,r1,0
CMP r3,r0
JMP[EQ] @tiac_done
ADD r2,r2,r13
JMP @tiac_l
tiac_done:
LD r1,r0,#W_TI_SRC
CALL @tinfo_add_bytes
SUB r14,r14,r13
LD r15,r14,0
RET

; tinfo_builtin_name: r1=type id -> r1=byte ptr to packed name or 0
tinfo_builtin_name:
MOVI r2,1
CMP r1,r2
JMP[NE] @tibn_2
LA r1,@ncc_tn_void
JMP @tibn_shift
tibn_2:
MOVI r2,2
CMP r1,r2
JMP[NE] @tibn_3
LA r1,@ncc_tn_char
JMP @tibn_shift
tibn_3:
MOVI r2,3
CMP r1,r2
JMP[NE] @tibn_4
LA r1,@ncc_tn_uchar
JMP @tibn_shift
tibn_4:
MOVI r2,4
CMP r1,r2
JMP[NE] @tibn_5
LA r1,@ncc_tn_short
JMP @tibn_shift
tibn_5:
MOVI r2,5
CMP r1,r2
JMP[NE] @tibn_6
LA r1,@ncc_tn_ushort
JMP @tibn_shift
tibn_6:
MOVI r2,6
CMP r1,r2
JMP[NE] @tibn_7
LA r1,@ncc_tn_int
JMP @tibn_shift
tibn_7:
MOVI r2,7
CMP r1,r2
JMP[NE] @tibn_8
LA r1,@ncc_tn_uint
JMP @tibn_shift
tibn_8:
MOVI r2,8
CMP r1,r2
JMP[NE] @tibn_9
LA r1,@ncc_tn_long
JMP @tibn_shift
tibn_9:
MOVI r2,9
CMP r1,r2
JMP[NE] @tibn_10
LA r1,@ncc_tn_ulong
JMP @tibn_shift
tibn_10:
MOVI r2,10
CMP r1,r2
JMP[NE] @tibn_11
LA r1,@ncc_tn_float
JMP @tibn_shift
tibn_11:
MOVI r2,11
CMP r1,r2
JMP[NE] @tibn_12
LA r1,@ncc_tn_double
JMP @tibn_shift
tibn_12:
MOVI r2,12
CMP r1,r2
JMP[NE] @tibn_13
LA r1,@ncc_tn_bool
JMP @tibn_shift
tibn_13:
MOVI r2,13
CMP r1,r2
JMP[NE] @tibn_14
LA r1,@ncc_tn_ll
JMP @tibn_shift
tibn_14:
MOVI r2,14
CMP r1,r2
JMP[NE] @tibn_15
LA r1,@ncc_tn_ull
JMP @tibn_shift
tibn_15:
MOVI r2,15
CMP r1,r2
JMP[NE] @tibn_none
LA r1,@ncc_tn_tinfo
JMP @tibn_shift
tibn_none:
MOVI r1,0
RET
tibn_shift:
SHL r1,r1,2
RET

; tinfo_store_entry: r1=type id, r2=32-bit string byte address
tinfo_store_entry:
SHL r1,r1,2
LA r3,#C_TINFO
ADD r1,r3,r1
MOVI r3,255
BOOL.8 r4,r2,r3
STB r4,r1,0
SHR r2,r2,8
ADDI r1,r1,1
BOOL.8 r4,r2,r3
STB r4,r1,0
SHR r2,r2,8
ADDI r1,r1,1
BOOL.8 r4,r2,r3
STB r4,r1,0
SHR r2,r2,8
ADDI r1,r1,1
BOOL.8 r4,r2,r3
STB r4,r1,0
RET

; tinfo_build_table: populate C_TINFO with name string pointers for all types
tinfo_build_table:
ST r15,r14,0
ADD r14,r14,r13
; empty slot 0 uses <unnamed>
LA r1,@ncc_tn_unnamed
SHL r1,r1,2
CALL @tinfo_add_cstr
ST r1,r0,#W_TI_DST
MOVI r1,0
LD r2,r0,#W_TI_DST
CALL @tinfo_store_entry
MOVI r1,1
ST r1,r0,#W_TI_TIDX
tibt_l:
LD r1,r0,#W_TI_TIDX
LD r2,r0,#W_TYPEN
CMP r1,r2
JMP[GE] @tibt_done
LD r2,r0,#C_TINFO_MAX
CMP r1,r2
JMP[GE] @tibt_done
; builtin name first
LD r1,r0,#W_TI_TIDX
MOVI r2,16
CMP r1,r2
JMP[GE] @tibt_class
LD r1,r0,#W_TI_TIDX
CALL @tinfo_builtin_name
CMP r1,r0
JMP[EQ] @tibt_unnamed
CALL @tinfo_add_cstr
ST r1,r0,#W_TI_DST
JMP @tibt_store
tibt_class:
; scan SK_TYPE symbols for a name tagging this type id
MOVI r1,0
ST r1,r0,#W_TI_SRC
tibt_scan:
LD r1,r0,#W_TI_SRC
LD r2,r0,#W_SYMUSED
CMP r1,r2
JMP[GE] @tibt_unnamed
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r4,r3
LD r4,r3,#SY_KIND
MOVI r5,#SK_TYPE
CMP r4,r5
JMP[NE] @tibt_scan_next
LD r4,r3,#SY_TYPE
LD r5,r0,#W_TI_TIDX
CMP r4,r5
JMP[NE] @tibt_scan_next
; byte ptr = (NCC_NAME + SY_NAME) << 2, len = SY_LEN
LD r1,r3,#SY_NAME
LA r2,#NCC_NAME
ADD r1,r2,r1
SHL r1,r1,2
LD r2,r3,#SY_LEN
CALL @tinfo_add_bytes
ST r1,r0,#W_TI_DST
JMP @tibt_store
tibt_scan_next:
LD r1,r0,#W_TI_SRC
ADD r1,r1,r13
ST r1,r0,#W_TI_SRC
JMP @tibt_scan
tibt_unnamed:
LA r1,@ncc_tn_unnamed
SHL r1,r1,2
CALL @tinfo_add_cstr
ST r1,r0,#W_TI_DST
tibt_store:
LD r1,r0,#W_TI_TIDX
LD r2,r0,#W_TI_DST
CALL @tinfo_store_entry
LD r1,r0,#W_TI_TIDX
ADD r1,r1,r13
ST r1,r0,#W_TI_TIDX
JMP @tibt_l
tibt_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; str_add_cur_wide: like str_add_cur but emits 4-byte wide characters.
str_add_cur_wide:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_STRP
ST r2,r0,#R_T0
LD r3,r0,#W_TKA+3
ADD r3,r3,r13
SHL r3,r3,2
ADD r4,r2,r3
LA r5,#C_ROEND
CMP r4,r5
JMP[LT] @sacw_room
MOVI r1,4
JMP @ncc_err
sacw_room:
LA r5,#W_TKA+#TK_TEXT
SHL r5,r5,2
LD r6,r0,#W_TKA+3
MOVI r7,0
sacw_l:
CMP r7,r6
JMP[GE] @sacw_end
LDB r1,r5,0
STB r1,r2,0
ADDI r2,r2,1
STB r0,r2,0
ADDI r2,r2,1
STB r0,r2,0
ADDI r2,r2,1
STB r0,r2,0
ADDI r2,r2,1
ADD r5,r5,r13
ADD r7,r7,r13
JMP @sacw_l
sacw_end:
STB r0,r2,0
ADDI r2,r2,1
STB r0,r2,0
ADDI r2,r2,1
STB r0,r2,0
ADDI r2,r2,1
STB r0,r2,0
ADDI r2,r2,1
ST r2,r0,#W_STRP
LD r1,r0,#R_T0
SUB r14,r14,r13
LD r15,r14,0
RET

; ================================================================== CONSTANT EXPRESSIONS
; Compile-time integer arithmetic for array sizes. No IR is emitted.
p_cexpr:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_cterm
ST r1,r14,0
ADD r14,r14,r13
pce_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pce_d
LD r1,r0,#W_TKA+1
MOVI r2,#P_PLUS
CMP r1,r2
JMP[EQ] @pce_op
MOVI r2,#P_MINUS
CMP r1,r2
JMP[EQ] @pce_op
JMP @pce_d
pce_op:
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_cterm
ST r1,r14,0
ADD r14,r14,r13
SUB r14,r14,r13
LD r2,r14,0
SUB r14,r14,r13
LD r3,r14,0
SUB r14,r14,r13
LD r1,r14,0
MOVI r4,#P_PLUS
CMP r3,r4
JMP[EQ] @pce_add
SUB r1,r1,r2
JMP @pce_push
pce_add:
ADD r1,r1,r2
pce_push:
ST r1,r14,0
ADD r14,r14,r13
JMP @pce_l
pce_d:
SUB r14,r14,r13
LD r1,r14,0
SUB r14,r14,r13
LD r15,r14,0
RET

p_cterm:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_cunary
ST r1,r14,0
ADD r14,r14,r13
pct_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pct_d
LD r1,r0,#W_TKA+1
MOVI r2,#P_STAR
CMP r1,r2
JMP[EQ] @pct_op
MOVI r2,#P_SLASH
CMP r1,r2
JMP[EQ] @pct_op
MOVI r2,#P_PCT
CMP r1,r2
JMP[EQ] @pct_op
JMP @pct_d
pct_op:
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_cunary
ST r1,r14,0
ADD r14,r14,r13
SUB r14,r14,r13
LD r2,r14,0
SUB r14,r14,r13
LD r3,r14,0
SUB r14,r14,r13
LD r1,r14,0
MOVI r4,#P_STAR
CMP r3,r4
JMP[EQ] @pct_mul
MOVI r4,#P_SLASH
CMP r3,r4
JMP[EQ] @pct_div
MOD r1,r1,r2
JMP @pct_push
pct_div:
DIV r1,r1,r2
JMP @pct_push
pct_mul:
MUL r1,r1,r2
pct_push:
ST r1,r14,0
ADD r14,r14,r13
JMP @pct_l
pct_d:
SUB r14,r14,r13
LD r1,r14,0
SUB r14,r14,r13
LD r15,r14,0
RET

p_cunary:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcu_prim
LD r1,r0,#W_TKA+1
MOVI r2,#P_PLUS
CMP r1,r2
JMP[EQ] @pcu_pos
MOVI r2,#P_MINUS
CMP r1,r2
JMP[EQ] @pcu_neg
pcu_prim:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcu_lit
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @pcu_par
pcu_lit:
LD r1,r0,#W_TKA
MOVI r2,#K_INT
CMP r1,r2
JMP[EQ] @pcu_val
MOVI r2,#K_CHAR
CMP r1,r2
JMP[EQ] @pcu_val
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pcu_bad
MOVI r1,#SK_ENUM
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pcu_bad
CALL @sym_entry
LD r2,r1,#SY_AUX
ST r2,r0,#W_TMP
CALL @p_adv
LD r1,r0,#W_TMP
JMP @pcu_d
pcu_bad:
MOVI r1,31
CALL @p_err
pcu_val:
LD r1,r0,#W_TKA+1
ST r1,r0,#W_TMP
CALL @p_adv
LD r1,r0,#W_TMP
JMP @pcu_d
pcu_pos:
CALL @p_adv
CALL @p_cunary
JMP @pcu_d
pcu_neg:
CALL @p_adv
CALL @p_cunary
SUB r1,r0,r1
JMP @pcu_d
pcu_par:
CALL @p_adv
CALL @p_cexpr
ST r1,r0,#W_TMP
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_TMP
pcu_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ================================================================== EXPRESSIONS
; Lvalue convention: W_LVAL=1 means a byte address is on the eval stack and
; W_LTYPE is the object type. p_emit_rv loads it (or decays an array).
p_emit_rv:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @per_done
LD r1,r0,#W_LTYPE
CALL @ty_kind
ST r1,r0,#W_TY_TMP
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @per_array
MOVI r2,#TY_FUNC
CMP r1,r2
JMP[EQ] @per_func
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @per_struct
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @per_struct
LD r1,r0,#W_LTYPE
CALL @px_emit_load
LD r1,r0,#W_LTYPE
CALL @px_promote
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @per_done
per_array:
LD r1,r0,#W_LTYPE
CALL @ty_base
CALL @ty_ptr
ST r1,r0,#W_ETYPE
LD r2,r0,#W_LVAL
MOVI r3,2
CMP r2,r3
JMP[EQ] @per_array_far
ST r0,r0,#W_LVAL
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @per_done
per_array_far:
; the lvalue address is already a low-first pair
ST r0,r0,#W_LVAL
JMP @per_done
per_func:
LD r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
LD r2,r0,#W_LVAL
MOVI r3,2
CMP r2,r3
JMP[EQ] @per_func_far
ST r0,r0,#W_LVAL
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @per_done
per_func_far:
ST r0,r0,#W_LVAL
JMP @per_done
per_struct:
; struct/union values are represented by their byte address
JMP @per_done
per_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_conv_bool_class: contextually convert a class operand on the eval stack
; to a scalar/pointer value for conditions, ! and built-in logical operators.
; Scans declared conversion operators in NCC_CVRES (value then reference per
; base type), allowing explicit operator bool in these contexts, ranking
; result categories bool > arithmetic > pointer, skipping categories that
; cannot contextually convert, and reporting !C0061 when multiple operators
; tie in the winning category.  Non-class operands are left unchanged.
px_conv_bool_class:
ST r15,r14,0
ADD r14,r14,r13
LD r3,r0,#W_CV_RCCONST
ST r3,r14,0
ADD r14,r14,r13
LD r3,r0,#W_LCONST
ST r3,r0,#W_CV_RCCONST
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pcb_d
LD r1,r0,#W_LTYPE
ST r1,r0,#W_CB_SRC
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ST r0,r0,#W_CB_CAT
ST r0,r0,#W_CB_TGT
ST r0,r0,#W_CB_EXP
ST r0,r0,#W_CB_AMB
ST r0,r0,#W_CB_IDX
pcb_l:
LD r1,r0,#W_CB_IDX
LD r2,r0,#W_CVRES_N
CMPS r1,r2
JMP[GE] @pcb_scan_done
LA r3,#NCC_CVRES
ADD r3,r3,r1
LD r1,r3,0
ST r1,r0,#W_CB_BASE
CALL @ty_kind
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @pcb_cat_bool
CALL @kind_is_arith
CMP r1,r0
JMP[NE] @pcb_cat_arith
LD r1,r0,#W_CB_BASE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pcb_cat_ptr
JMP @pcb_next
pcb_cat_bool:
MOVI r1,3
JMP @pcb_cat_set
pcb_cat_arith:
MOVI r1,2
JMP @pcb_cat_set
pcb_cat_ptr:
MOVI r1,1
pcb_cat_set:
ST r1,r0,#W_CB_CAND
; value-returning operator<T>
LD r1,r0,#W_CB_BASE
CALL @conv_tok_set
LD r1,r0,#W_CB_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @pcb_try_ref
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
ST r2,r0,#W_CB_CEXP
CMP r2,r0
JMP[EQ] @pcb_val_ok
LD r1,r0,#W_CB_CAND
MOVI r2,3
CMP r1,r2
JMP[NE] @pcb_try_ref
pcb_val_ok:
LD r1,r0,#W_CB_BASE
ST r1,r0,#W_CB_CTGT
CALL @px_cb_take
pcb_try_ref:
; reference-returning operator<T&>
LD r1,r0,#W_CB_BASE
CALL @ty_ref
ST r1,r0,#W_CB_CTGT
LD r1,r0,#W_CB_CTGT
CALL @conv_tok_set
LD r1,r0,#W_CB_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @pcb_next
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
ST r2,r0,#W_CB_CEXP
CMP r2,r0
JMP[EQ] @pcb_ref_ok
LD r1,r0,#W_CB_CAND
MOVI r2,3
CMP r1,r2
JMP[NE] @pcb_next
pcb_ref_ok:
CALL @px_cb_take
pcb_next:
LD r1,r0,#W_CB_IDX
ADD r1,r1,r13
ST r1,r0,#W_CB_IDX
JMP @pcb_l
pcb_scan_done:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_CB_CAT
CMP r1,r0
JMP[EQ] @pcb_none
LD r1,r0,#W_CB_AMB
CMP r1,r0
JMP[EQ] @pcb_emit
MOVI r1,97
CALL @p_err
pcb_emit:
LD r1,r0,#W_CONV_EXPLICIT
ST r1,r0,#W_CB_OLDEXP
LD r1,r0,#W_CB_EXP
CMP r1,r0
JMP[EQ] @pcb_emit_go
MOVI r1,1
ST r1,r0,#W_CONV_EXPLICIT
pcb_emit_go:
LD r1,r0,#W_CB_TGT
LD r2,r0,#W_CB_SRC
CALL @try_user_conv_op
LD r2,r0,#W_CB_OLDEXP
ST r2,r0,#W_CONV_EXPLICIT
CMP r1,r0
JMP[NE] @pcb_emit_ok
MOVI r1,69
CALL @p_err
pcb_emit_ok:
CALL @p_emit_rv
JMP @pcb_d
pcb_none:
MOVI r1,69
CALL @p_err
pcb_d:
ADDI r14,r14,-1
LD r3,r14,0
ST r3,r0,#W_CV_RCCONST
SUB r14,r14,r13
LD r15,r14,0
RET

; px_cb_take: update contextual bool best-category state from W_CB_CAND /
; W_CB_CTGT / W_CB_CEXP, flagging ambiguity on an equal best category.
px_cb_take:
LD r1,r0,#W_CB_CAT
CMP r1,r0
JMP[NE] @pcbt_cmp
LD r1,r0,#W_CB_CAND
ST r1,r0,#W_CB_CAT
LD r1,r0,#W_CB_CTGT
ST r1,r0,#W_CB_TGT
LD r1,r0,#W_CB_CEXP
ST r1,r0,#W_CB_EXP
ST r0,r0,#W_CB_AMB
RET
pcbt_cmp:
LD r1,r0,#W_CB_CAND
LD r2,r0,#W_CB_CAT
CMPS r1,r2
JMP[GT] @pcbt_take
JMP[LT] @pcbt_done
MOVI r1,1
ST r1,r0,#W_CB_AMB
RET
pcbt_take:
LD r1,r0,#W_CB_CAND
ST r1,r0,#W_CB_CAT
LD r1,r0,#W_CB_CTGT
ST r1,r0,#W_CB_TGT
LD r1,r0,#W_CB_CEXP
ST r1,r0,#W_CB_EXP
ST r0,r0,#W_CB_AMB
pcbt_done:
RET

; px_switch_cond_class: convert a class switch condition operand to an
; integral/enum scalar using its implicit integral conversion operator.
; Requires exactly one non-explicit integral/enum conversion operator (value
; or reference), ignoring floating/pointer/class result operators; multiple
; integral operators report !C0061 and none report !C0045.  Long long results
; are truncated to int for the 32-bit switch condition temporary.  Non-class
; operands are left unchanged.
px_switch_cond_class:
ST r15,r14,0
ADD r14,r14,r13
LD r3,r0,#W_CV_RCCONST
ST r3,r14,0
ADD r14,r14,r13
LD r3,r0,#W_LCONST
ST r3,r0,#W_CV_RCCONST
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @swc_d
LD r1,r0,#W_LTYPE
ST r1,r0,#W_SW_SRC
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ST r0,r0,#W_SW_TGT
ST r0,r0,#W_SW_AMB
ST r0,r0,#W_SW_IDX
swc_l:
LD r1,r0,#W_SW_IDX
LD r2,r0,#W_CVRES_N
CMPS r1,r2
JMP[GE] @swc_scan_done
LA r3,#NCC_CVRES
ADD r3,r3,r1
LD r1,r3,0
ST r1,r0,#W_SW_BASE
CALL @ty_kind
CALL @kind_is_integral
CMP r1,r0
JMP[EQ] @swc_next
; value-returning operator<T>
LD r1,r0,#W_SW_BASE
CALL @conv_tok_set
LD r1,r0,#W_SW_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @swc_try_ref
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @swc_try_ref
LD r1,r0,#W_SW_TGT
CMP r1,r0
JMP[NE] @swc_val_amb
LD r1,r0,#W_SW_BASE
ST r1,r0,#W_SW_TGT
JMP @swc_try_ref
swc_val_amb:
MOVI r1,1
ST r1,r0,#W_SW_AMB
swc_try_ref:
; reference-returning operator<T&>
LD r1,r0,#W_SW_BASE
CALL @ty_ref
ST r1,r0,#W_SW_CTGT
LD r1,r0,#W_SW_CTGT
CALL @conv_tok_set
LD r1,r0,#W_SW_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @swc_next
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @swc_next
LD r1,r0,#W_SW_TGT
CMP r1,r0
JMP[NE] @swc_ref_amb
LD r1,r0,#W_SW_CTGT
ST r1,r0,#W_SW_TGT
JMP @swc_next
swc_ref_amb:
MOVI r1,1
ST r1,r0,#W_SW_AMB
swc_next:
LD r1,r0,#W_SW_IDX
ADD r1,r1,r13
ST r1,r0,#W_SW_IDX
JMP @swc_l
swc_scan_done:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_SW_TGT
CMP r1,r0
JMP[EQ] @swc_none
LD r1,r0,#W_SW_AMB
CMP r1,r0
JMP[EQ] @swc_emit
MOVI r1,97
CALL @p_err
swc_emit:
LD r1,r0,#W_SW_TGT
LD r2,r0,#W_SW_SRC
CALL @try_user_conv_op
CMP r1,r0
JMP[NE] @swc_emit_ok
MOVI r1,69
CALL @p_err
swc_emit_ok:
CALL @p_emit_rv
; truncate two-word integral conversion result to one word for switch storage
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[NE] @swc_d
MOVI r1,#T_INT
CALL @px_cast_stack
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
JMP @swc_d
swc_none:
MOVI r1,69
CALL @p_err
swc_d:
ADDI r14,r14,-1
LD r3,r14,0
ST r3,r0,#W_CV_RCCONST
SUB r14,r14,r13
LD r15,r14,0
RET

; px_cond_bool: turn a double/LL condition value into one i32 word.
px_cond_bool:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ETYPE
CMP r1,r0
JMP[EQ] @pxcb_d
CALL @px_conv_bool_class
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pxcb_dbl
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pxcb_ll
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxcb_ll
JMP @pxcb_d
pxcb_dbl:
LA r1,#I_DBOOL
MOVI r2,0
CALL @ir_emit
JMP @pxcb_int
pxcb_ll:
LA r1,#I_LLBOOL
MOVI r2,0
CALL @ir_emit
pxcb_int:
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
pxcb_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_discard: pop an expression result (two words for long long/double)
px_discard:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
MOVI r2,2
CMP r1,r2
JMP[EQ] @pxd_two
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pxd_two
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxd_two
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pxd_two
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pxd_two
JMP @pxd_one
pxd_two:
LA r1,#I_POP
CALL @ir_op
pxd_one:
LA r1,#I_POP
CALL @ir_op
SUB r14,r14,r13
LD r15,r14,0
RET

; px_emit_load: r1=type -> emit I_LOAD
px_emit_load:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_ID
LD r2,r0,#W_LVAL
MOVI r3,2
CMP r2,r3
JMP[EQ] @pxl_far
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pxl_ll
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxl_ll
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pxl_dbl
JMP @pxl_notll
pxl_far:
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pxl_far8
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxl_far8
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pxl_fard
LD r1,r0,#W_TY_ID
CALL @ty_store_code
ADD r2,r1,r0
LA r1,#I_FARLOAD
CALL @ir_emit
JMP @pxl_post
pxl_far8:
LA r1,#I_FARLOAD
MOVI r2,8
CALL @ir_emit
JMP @pxl_d
pxl_fard:
LA r1,#I_FARLOAD
MOVI r2,8
CALL @ir_emit
LA r1,#I_SWAP
CALL @ir_op
JMP @pxl_d
pxl_ll:
LA r1,#I_LLOAD
CALL @ir_op
JMP @pxl_d
pxl_dbl:
LA r1,#I_DLOAD
CALL @ir_op
JMP @pxl_d
pxl_notll:
LD r1,r0,#W_TY_ID
CALL @ty_store_code
ADD r2,r1,r0
LA r1,#I_LOAD
CALL @ir_emit
pxl_post:
LD r1,r0,#W_TY_ID
CALL @ty_bitwidth
CMP r2,r0
JMP[EQ] @pxl_d
ST r2,r0,#W_BITW
LD r1,r0,#W_LBIT
CMP r1,r0
JMP[EQ] @pxl_noshift
LA r1,#I_PUSH
LD r2,r0,#W_LBIT
CALL @ir_emit
LA r1,#I_SHR
CALL @ir_op
pxl_noshift:
LD r2,r0,#W_BITW
MOVI r1,1
CALL @ni_shl
ADDI r1,r1,-1
ST r1,r0,#W_TY_TMP
LA r1,#I_PUSH
LD r2,r0,#W_TY_TMP
CALL @ir_emit
LA r1,#I_AND
CALL @ir_op
LD r1,r0,#W_TY_ID
CALL @ty_sign
CMP r1,r0
JMP[EQ] @pxl_d
LD r2,r0,#W_BITW
MOVI r3,32
SUB r3,r3,r2
CMP r3,r0
JMP[EQ] @pxl_d
LA r1,#I_PUSH
LD r2,r0,#W_BITW
MOVI r3,32
SUB r2,r3,r2
CALL @ir_emit
LA r1,#I_SHL
CALL @ir_op
LA r1,#I_PUSH
LD r2,r0,#W_BITW
MOVI r3,32
SUB r2,r3,r2
CALL @ir_emit
LA r1,#I_SHR
CALL @ir_op
pxl_d:
SUB r14,r14,r13
LD r15,r14,0
RET
; px_emit_store: r1=type r2=keep -> emit I_STORE/I_STORE_K
px_emit_store:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_ID
ST r2,r0,#W_TY_COUNT
ST r3,r0,#W_AW
LD r1,r0,#W_AW
MOVI r2,2
CMP r1,r2
JMP[EQ] @pxs_far
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r3,#TY_LL
CMP r1,r3
JMP[EQ] @pxs_ll
MOVI r3,#TY_PTR
CMP r1,r3
JMP[EQ] @pxs_ll
MOVI r3,#TY_DOUBLE
CMP r1,r3
JMP[EQ] @pxs_dbl
JMP @pxs_notll
pxs_far:
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r3,#TY_LL
CMP r1,r3
JMP[EQ] @pxs_far8
MOVI r3,#TY_PTR
CMP r1,r3
JMP[EQ] @pxs_far8
MOVI r3,#TY_DOUBLE
CMP r1,r3
JMP[EQ] @pxs_fard
LD r1,r0,#W_TY_ID
CALL @ty_store_code
LD r2,r0,#W_TY_COUNT
SHL r2,r2,8
ADD r2,r1,r2
LA r1,#I_FARSTORE
CALL @ir_emit
JMP @pxs_d
pxs_far8:
LD r2,r0,#W_TY_COUNT
SHL r2,r2,8
MOVI r1,8
ADD r2,r1,r2
LA r1,#I_FARSTORE
CALL @ir_emit
JMP @pxs_d
pxs_fard:
LA r1,#I_SWAP
CALL @ir_op
LD r2,r0,#W_TY_COUNT
SHL r2,r2,8
MOVI r1,8
ADD r2,r1,r2
LA r1,#I_FARSTORE
CALL @ir_emit
LD r2,r0,#W_TY_COUNT
CMP r2,r0
JMP[EQ] @pxs_d
LA r1,#I_SWAP
CALL @ir_op
JMP @pxs_d
pxs_ll:
LA r1,#I_LLSTORE
LD r2,r0,#W_TY_COUNT
CALL @ir_emit
JMP @pxs_d
pxs_dbl:
LA r1,#I_DSTORE
LD r2,r0,#W_TY_COUNT
CALL @ir_emit
JMP @pxs_d
pxs_notll:
LD r1,r0,#W_TY_ID
CALL @ty_bitwidth
CMP r2,r0
JMP[EQ] @pxs_nomask
ST r2,r0,#W_BITW
LD r2,r0,#W_BITW
SHL r2,r2,8
LD r3,r0,#W_LBIT
BOOL.14 r2,r2,r3
LA r1,#I_BITSTORE
CALL @ir_emit
JMP @pxs_d
pxs_plainmask:
MOVI r1,1
CALL @ni_shl
ADDI r1,r1,-1
ST r1,r0,#W_TY_TMP
LA r1,#I_PUSH
LD r2,r0,#W_TY_TMP
CALL @ir_emit
LA r1,#I_AND
CALL @ir_op
pxs_nomask:
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[NE] @pxs_notbool
LA r1,#I_LNOT
CALL @ir_op
LA r1,#I_LNOT
CALL @ir_op
pxs_notbool:
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pxs_agg
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pxs_agg
LD r1,r0,#W_TY_ID
CALL @ty_store_code
ADD r2,r1,r0
LD r3,r0,#W_TY_COUNT
CMP r3,r0
JMP[EQ] @pxs_plain
LA r1,#I_STORE_K
JMP @pxs_go
pxs_plain:
LA r1,#I_STORE
pxs_go:
CALL @ir_emit
SUB r14,r14,r13
LD r15,r14,0
RET
pxs_agg:
LD r1,r0,#W_TY_ID
CALL @ty_size
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_MEMCPY
CALL @ir_op
SUB r14,r14,r13
LD r15,r14,0
RET
; px_addr_g: r1=absolute byte address
px_addr_g:
ST r0,r0,#W_LBIT
ADD r2,r1,r0
LA r1,#I_GADDR
JMP @ir_emit
; px_addr_l: r1=byte offset from fp
px_addr_l:
ST r0,r0,#W_LBIT
ADD r2,r1,r0
LA r1,#I_LADDR
JMP @ir_emit

; px_promote: r1=type -> r1 promoted integer type
px_promote:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_size
MOVI r2,4
CMP r1,r2
JMP[GE] @pxp_same
LD r1,r0,#W_TY_TMP
CALL @ty_sign
CMP r1,r0
JMP[EQ] @pxp_uint
MOVI r1,#T_INT
JMP @pxp_d
pxp_uint:
MOVI r1,#T_UINT
JMP @pxp_d
pxp_same:
LD r1,r0,#W_TY_TMP
pxp_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_cast_code: r1=type -> r1=cast/load code
px_cast_code:
JMP @ty_store_code

; px_cast_stack: r1=target type, value on eval stack, W_ETYPE=source
px_cast_stack:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_ID
; implicit/static conversions require identical function-pointer signatures;
; C-style and reinterpret casts may retype function pointers
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
CALL @funcptr_conv_check
CMP r1,r0
JMP[NE] @pxc_fp_ok
LD r1,r0,#W_CONV_EXPLICIT
CMP r1,r0
JMP[EQ] @pxc_fp_strict
LD r1,r0,#W_CAST_KIND
MOVI r2,2
CMP r1,r2
JMP[EQ] @pxc_fp_strict
MOVI r2,5
CMP r1,r2
JMP[EQ] @pxc_fp_strict
JMP @pxc_fp_ok
pxc_fp_strict:
MOVI r4,72
JMP @pxc_const_defer
pxc_fp_ok:
; implicit conversions may add but not drop pointer-level const
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
CALL @ptr_const_check
CMP r1,r0
JMP[NE] @pxc_const_ok
; implicit conversions and static/reinterpret/dynamic casts enforce const
; rules; C-style casts and const_cast may add or remove const.  reinterpret_cast
; may change member-function-pointer constness like the host C++ compiler.
LD r1,r0,#W_CONV_EXPLICIT
CMP r1,r0
JMP[EQ] @pxc_const_strict
LD r1,r0,#W_CAST_KIND
MOVI r2,2
CMP r1,r2
JMP[EQ] @pxc_const_strict
MOVI r2,5
CMP r1,r2
JMP[EQ] @pxc_const_strict
MOVI r2,3
CMP r1,r2
JMP[NE] @pxc_const_ok
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[NE] @pxc_const_strict
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[NE] @pxc_const_strict
JMP @pxc_const_ok
pxc_const_strict:
MOVI r4,11
pxc_const_defer:
; during a tentative free-call parse the selected overload may change after
; argument typing; defer the diagnostic until no overload switch occurs
LD r1,r0,#W_CALL_DEPTH
CMP r1,r0
JMP[EQ] @pxc_const_err
SUB r1,r1,r13
LA r2,#NCC_PTRERR
ADD r2,r2,r1
ST r4,r2,0
JMP @pxc_const_ok
pxc_const_err:
ADD r1,r4,r0
CALL @p_err
pxc_const_ok:
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
CALL @base_conv_check
; direct-initialization casts to class type (C-style/static_cast) rank
; converting constructors ahead of conversion operators, and allow explicit
; constructors
LD r1,r0,#W_CONV_EXPLICIT
CMP r1,r0
JMP[EQ] @pxc_not_direct
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pxc_not_direct
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
CALL @try_conv_ctor
CMP r1,r0
JMP[NE] @pxc_done
pxc_not_direct:
; resolve conversion-operator vs converting-constructor ambiguity only for
; class or reference-to-class targets
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pxc_guard_run
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pxc_guard_skip
pxc_guard_run:
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
CALL @conv_path_guard
MOVI r2,2
CMP r1,r2
JMP[EQ] @pxc_try_ctor
pxc_guard_skip:
; class-to-scalar/class conversion operators
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
CALL @try_user_conv_op
CMP r1,r0
JMP[NE] @pxc_done
pxc_try_ctor:
; scalar/class-to-class conversion constructors
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
CALL @try_conv_ctor
CMP r1,r0
JMP[NE] @pxc_done
; derived-to-base by-value class slicing (accessible base subobject address)
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
CALL @class_value_slice
CMP r1,r0
JMP[NE] @pxc_done
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
CALL @base_conv_offset
CALL @emit_pair_add_offset
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pxc_notref
JMP @pxc_done
pxc_notref:
LD r2,r0,#W_ETYPE
CMP r1,r2
JMP[EQ] @pxc_done
LD r1,r0,#W_ETYPE
CALL @ty_kind
ST r1,r0,#W_TY_KIND
LD r1,r0,#W_TY_ID
CALL @ty_kind
ST r1,r0,#W_TY_BASE
MOVI r2,#TY_DOUBLE
LD r1,r0,#W_TY_BASE
CMP r1,r2
JMP[EQ] @pxc_double
LD r1,r0,#W_TY_KIND
CMP r1,r2
JMP[EQ] @pxc_double
; 64-bit pair kinds: long long and pointer
LD r1,r0,#W_TY_BASE
CALL @px_kind64
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_TY_KIND
CALL @px_kind64
ST r1,r0,#W_TY_COUNT
LD r2,r0,#W_TY_TMP
CMP r2,r0
JMP[EQ] @pxc_target_not64
LD r1,r0,#W_TY_COUNT
CMP r1,r0
JMP[NE] @pxc_done
JMP @pxc_to_ll
pxc_target_not64:
LD r1,r0,#W_TY_COUNT
CMP r1,r0
JMP[EQ] @pxc_not_lldst
JMP @pxc_from_ll
pxc_not_lldst:
MOVI r2,#TY_FLOAT
LD r1,r0,#W_TY_KIND
CMP r1,r2
JMP[NE] @pxc_notfromf
LD r1,r0,#W_TY_BASE
CMP r1,r2
JMP[EQ] @pxc_codes
MOVI r2,6
JMP @pxc_emit
pxc_notfromf:
LD r1,r0,#W_TY_BASE
CMP r1,r2
JMP[NE] @pxc_codes
MOVI r2,5
JMP @pxc_emit
pxc_codes:
LD r1,r0,#W_ETYPE
CALL @ty_store_code
ST r1,r0,#W_TY_KIND
LD r1,r0,#W_TY_ID
CALL @ty_store_code
LD r2,r0,#W_TY_KIND
CMP r1,r2
JMP[EQ] @pxc_done
ADD r2,r1,r0
pxc_emit:
LA r1,#I_CAST
CALL @ir_emit
JMP @pxc_done
pxc_to_ll:
LD r1,r0,#W_TY_KIND
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[NE] @pxc_to_ll_int
LD r1,r0,#W_TY_ID
CALL @ty_sign
MOVI r2,0
CMP r1,r0
JMP[NE] @pxc_f2i_u
MOVI r2,1
pxc_f2i_u:
LA r1,#I_LLF2I
CALL @ir_emit
JMP @pxc_done
pxc_to_ll_int:
LD r1,r0,#W_ETYPE
CALL @ty_sign
CMP r1,r0
JMP[EQ] @pxc_ll_uns
MOVI r2,0
JMP @pxc_ll_go
pxc_ll_uns:
LA r2,0x10000
pxc_ll_go:
LA r1,#I_LLEXT
CALL @ir_emit
JMP @pxc_done
pxc_from_ll:
LD r1,r0,#W_TY_BASE
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[NE] @pxc_from_ll_i
LA r1,#I_LLI2F
MOVI r2,0
CALL @ir_emit
JMP @pxc_done
pxc_from_ll_i:
LA r1,#I_LLTRUNC
MOVI r2,0
CALL @ir_emit
pxc_double:
LD r1,r0,#W_TY_ID
LD r2,r0,#W_ETYPE
MOVI r3,0
CALL @px_cast_at
pxc_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_kind_type: r1=type kind -> a representative built-in type id
px_kind_type:
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[EQ] @pkt_f
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pkt_d
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pkt_ll
MOVI r1,#T_INT
RET
pkt_f:
MOVI r1,#T_FLOAT
RET
pkt_d:
MOVI r1,#T_DOUBLE
RET
pkt_ll:
MOVI r1,#T_LONGLONG
RET

; px_cast_at: r1=target type, r2=source type, r3=source top-word depth.
; Emits a double conversion at an arbitrary depth of the runtime value stack.
px_cast_at:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_DB0
ST r2,r0,#W_DB1
ST r3,r0,#W_DB2
LD r1,r0,#W_DB1
CALL @ty_kind
ST r1,r0,#W_DB3
LD r1,r0,#W_DB0
CALL @ty_kind
ST r1,r0,#W_TY_TMP
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pxca_to_d
LD r1,r0,#W_DB3
CMP r1,r2
JMP[EQ] @pxca_from_d
JMP @pxcat_done
pxca_to_d:
LD r1,r0,#W_DB3
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pxcat_done
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pxca_ll2d
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[EQ] @pxca_f2d
LA r1,#I_I2D
LD r2,r0,#W_DB2
CALL @ir_emit
JMP @pxcat_done
pxca_f2d:
LA r1,#I_F2D
LD r2,r0,#W_DB2
CALL @ir_emit
JMP @pxcat_done
pxca_ll2d:
LA r1,#I_LL2D
LD r2,r0,#W_DB2
CALL @ir_emit
JMP @pxcat_done
pxca_from_d:
LD r1,r0,#W_TY_TMP
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[EQ] @pxca_d2f
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pxca_d2ll
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @pxca_dbool
LA r1,#I_D2I
LD r2,r0,#W_DB2
CALL @ir_emit
JMP @pxcat_done
pxca_d2f:
LA r1,#I_D2F
LD r2,r0,#W_DB2
CALL @ir_emit
JMP @pxcat_done
pxca_dbool:
LA r1,#I_DBOOL
LD r2,r0,#W_DB2
CALL @ir_emit
JMP @pxcat_done
pxca_d2ll:
LD r1,r0,#W_DB0
CALL @ty_sign
LD r2,r0,#W_DB2
CMP r1,r0
JMP[NE] @pxca_d2ll_s
LA r3,0x10000
BOOL.14 r2,r2,r3
pxca_d2ll_s:
LA r1,#I_D2LL
CALL @ir_emit
pxcat_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_step_size: r1=type -> increment size (pointer target size, else object size)
px_step_size:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pxs_obj
LD r1,r0,#W_TY_TMP
CALL @ty_base
CALL @ty_size
JMP @pxs_d
pxs_obj:
LD r1,r0,#W_TY_TMP
CALL @ty_size
pxs_d:
SUB r14,r14,r13
LD r15,r14,0
RET
; px_inc_step: r1=type -> 1 for arithmetic, element size for pointers
px_inc_step:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pxis_one
LD r1,r0,#W_TY_TMP
CALL @ty_base
CALL @ty_size
JMP @pxis_d
pxis_one:
MOVI r1,1
pxis_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ primary
p_primary:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_RVAL
LD r1,r0,#W_TKA
MOVI r2,#K_INT
CMP r1,r2
JMP[EQ] @pp_lit
MOVI r2,#K_CHAR
CMP r1,r2
JMP[EQ] @pp_lit
MOVI r2,#K_FLOAT
CMP r1,r2
JMP[EQ] @pp_flit
MOVI r2,#K_STRING
CMP r1,r2
JMP[EQ] @pp_string
MOVI r2,#K_WSTRING
CMP r1,r2
JMP[EQ] @pp_wstring
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pp_ident
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[EQ] @pp_punct
MOVI r1,5
CALL @p_err
pp_lit:
LD r1,r0,#W_TKA+5
MOVI r2,1
BOOL.8 r3,r1,r2
CMP r3,r0
JMP[EQ] @pp_lit_int
; long long literal: low word then high word
LD r2,r0,#W_TKA+1
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_PUSH
LD r2,r0,#W_TKA+6
CALL @ir_emit
LD r1,r0,#W_TKA+5
MOVI r2,2
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @pp_lit_ull
MOVI r1,#T_LONGLONG
JMP @pp_lit_set
pp_lit_ull:
MOVI r1,#T_ULONGLONG
pp_lit_set:
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
pp_lit_int:
LD r2,r0,#W_TKA+1
LA r1,#I_PUSH
CALL @ir_emit
LD r1,r0,#W_TKA+5
MOVI r2,2
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @pp_lit_uint
MOVI r1,#T_INT
JMP @pp_lit_tset
pp_lit_uint:
MOVI r1,#T_UINT
pp_lit_tset:
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
pp_flit:
; Parse the literal text as binary64.  An f/F suffix keeps the lexer's
; binary32 token; everything else (including l/L) is a double.
LA r1,#L_LITBUF
CALL @f64_strtod
ST r1,r0,#W_DB0
ST r2,r0,#W_DB1
ST r3,r0,#W_DB2
LDB r4,r3,0
MOVI r5,102
CMP r4,r5
JMP[EQ] @pp_flit_f32
MOVI r5,70
CMP r4,r5
JMP[EQ] @pp_flit_f32
LD r2,r0,#W_DB1
LA r1,#I_PUSH
CALL @ir_emit
LD r2,r0,#W_DB0
LA r1,#I_PUSH
CALL @ir_emit
MOVI r1,#T_DOUBLE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
pp_flit_f32:
LD r1,r0,#W_DB0
LD r2,r0,#W_DB1
CALL @f64_d2f
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
MOVI r1,#T_FLOAT
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
pp_string:
CALL @str_add_cur
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
pstr_cat:
LD r1,r0,#W_TKA
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @pstr_done
; adjacent string literals concatenate: drop the previous NUL and append
LD r1,r0,#W_STRP
SUB r1,r1,r13
ST r1,r0,#W_STRP
CALL @str_add_cur
CALL @p_adv
JMP @pstr_cat
pstr_done:
SUB r14,r14,r13
LD r1,r14,0
; record the literal's char[N] length for an enclosing sizeof
LD r3,r0,#W_STRP
SUB r3,r3,r1
ADD r3,r3,r13
ST r3,r0,#W_STRLIT
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r1,#T_CHAR
CALL @ty_ptr
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pp_done
pp_wstring:
CALL @str_add_cur_wide
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r1,#T_INT
CALL @ty_ptr
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
pp_ident:
; unqualified explicit operator call inside a member function:
; operator()(args), operator[](i), operator+(x), ..., operator T()
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pp_ident_not_op
LA r2,@ncc_s_operator
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pp_ident_not_op
CALL @p_opname
CMP r1,r0
JMP[NE] @pp_ident_op
CALL @p_convop_name
CMP r1,r0
JMP[NE] @pp_ident_op
JMP @pp_ident_not_op
pp_ident_op:
LD r1,r0,#W_CURTHIS
CMP r1,r0
JMP[EQ] @pp_call_bad
CALL @pp_bare_method
CMP r1,r0
JMP[NE] @pp_done
JMP @pp_call_bad
pp_ident_not_op:
LA r2,@ncc_s_typeid
CALL @tok_is_str
CMP r1,r0
JMP[NE] @pp_typeid
; std::move(x) intrinsic: token pattern std :: move ( lvalue )
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pp_ident_not_stdmove
LA r2,@ncc_s_std
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pp_ident_not_stdmove
CALL @p_lex_save
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pp_stdmove_restore
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @pp_stdmove_restore
CALL @p_adv
LA r2,@ncc_s_move
CALL @tok_is_str
CMP r1,r0
JMP[NE] @pp_stdmove_go
LA r2,@ncc_s_forward
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pp_stdmove_restore
; std::forward<T>(x): reference-collapsing cast to T&&/T&
CALL @p_adv
MOVI r1,#P_LT
MOVI r2,9
CALL @p_expect_p
CALL @p_cast_type
ST r1,r0,#W_CASTTYPE
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pp_fwd_ty_ok
LD r1,r0,#W_CASTTYPE
CALL @ty_rref
ST r1,r0,#W_CASTTYPE
pp_fwd_ty_ok:
MOVI r1,#P_GT
MOVI r2,10
CALL @p_expect_p
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
CALL @emit_ref_cast_result
JMP @pp_done
pp_stdmove_go:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_LTYPE
CALL @ty_rref
ST r1,r0,#W_CASTTYPE
CALL @emit_ref_cast_result
JMP @pp_done
pp_stdmove_restore:
CALL @p_lex_restore
pp_ident_not_stdmove:
LA r2,@ncc_s_va_start
CALL @tok_is_str
CMP r1,r0
JMP[NE] @pp_va_start
LA r2,@ncc_s_va_arg
CALL @tok_is_str
CMP r1,r0
JMP[NE] @pp_va_arg
LA r2,@ncc_s_va_end
CALL @tok_is_str
CMP r1,r0
JMP[NE] @pp_va_end
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pp_ident_var
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @pp_call_paren
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @pp_call_brace
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[EQ] @pp_qualified
pp_ident_var:
MOVI r1,#SK_ENUM
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pp_try_var
CALL @sym_entry
LD r2,r1,#SY_AUX
ADD r2,r2,r0
LA r1,#I_PUSH
CALL @ir_emit
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
pp_try_var:
; block scope first (locals/parameters/static locals)
MOVI r1,#SK_LOCAL
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pp_var_ok
; class scope: bare class member (C++ method bodies), x means this->x
LD r1,r0,#W_CURTHIS
CMP r1,r0
JMP[EQ] @pp_var_noclass
CALL @pp_bare_member
CMP r1,r0
JMP[NE] @pp_done
pp_var_noclass:
; file scope variables
MOVI r1,#SK_GLOBAL
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pp_var_ok
; function designator used as a value -> symbol index
MOVI r1,#SK_FUNC
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pp_var_bad
ST r1,r0,#W_FPSYM
LD r1,r0,#W_FPSYM
CALL @ty_func_from_sym
CALL @ty_ptr
ST r1,r0,#W_ETYPE
LD r2,r0,#W_FPSYM
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
pp_var_bad:
; builtin function used as a value (callback)
MOVI r1,#SK_BUILTIN
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pp_var_err
ST r1,r0,#W_FPSYM
LD r1,r0,#W_FPSYM
CALL @ty_func_from_sym
CALL @ty_ptr
ST r1,r0,#W_ETYPE
LD r2,r0,#W_FPSYM
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
pp_var_err:
MOVI r1,6
CALL @p_err
pp_var_ok:
ST r0,r0,#W_RVAL
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x80000000
BOOL.8 r2,r2,r3
ST r2,r0,#W_LCONST
LD r2,r1,#SY_KIND
LD r3,r1,#SY_AUX
LD r4,r1,#SY_TYPE
LD r5,r1,#SY_CLS
ST r4,r0,#W_LTYPE
ST r4,r0,#W_ETYPE
MOVI r6,#SK_GLOBAL
CMP r2,r6
JMP[EQ] @pp_var_global
MOVI r6,1
CMP r5,r6
JMP[EQ] @pp_var_global
ADD r1,r3,r0
CALL @px_addr_l
JMP @pp_var_set
pp_var_global:
ADD r1,r3,r0
CALL @px_addr_g
pp_var_set:
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pp_vs_norm
; reference variable: the slot holds the pointee address (pair).
; Load it and expose the pointee as a far lvalue of the base type.
MOVI r1,1
ST r1,r0,#W_LVAL
LD r1,r0,#W_LTYPE
CALL @ty_base
CALL @ty_ptr
CALL @px_emit_load
LD r1,r0,#W_LTYPE
CALL @ty_base
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
pp_vs_norm:
MOVI r1,1
ST r1,r0,#W_LVAL
CALL @p_adv
JMP @pp_done
; qualified static data member expression: Class::member
pp_qualified:
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @ppq_tyok
JMP @pp_ident_var
ppq_tyok:
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_STAT_CLS
CALL @p_adv
CALL @p_adv
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @ppq_data
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @ppq_data
; qualified static method call: Class::method(...)
ST r0,r0,#W_MT_RVCUR
ST r0,r0,#W_MT_RCCONST
LD r1,r0,#W_STAT_CLS
CALL @mt_lookup
CMP r1,r0
JMP[EQ] @ppq_bad
LD r1,r0,#W_MT_STATIC
CMP r1,r0
JMP[EQ] @ppq_bad
ST r0,r0,#W_MT_WORDS
CALL @mt_args_emit
JMP @pp_done
ppq_data:
ST r0,r0,#W_ML_SOFT
LD r1,r0,#W_STAT_CLS
CALL @p_member_lookup
ST r2,r0,#W_STAT_TYPE
LD r3,r0,#W_MEMBIT
LA r4,0x40000000
CMP r3,r4
JMP[NE] @ppq_bad
CALL @px_addr_g
LD r1,r0,#W_STAT_TYPE
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
LD r1,r0,#W_MS_MCONST
ST r1,r0,#W_LCONST
ST r0,r0,#W_LBIT
MOVI r1,1
ST r1,r0,#W_LVAL
JMP @pp_done
ppq_bad:
MOVI r1,72
CALL @p_err
pp_call_paren:
ST r0,r0,#W_FCT_BRACE
JMP @pp_call
pp_call_brace:
MOVI r1,1
ST r1,r0,#W_FCT_BRACE
pp_call:
LD r1,r0,#W_TKA+2
LA r2,0xBF979A06
CMP r1,r2
JMP[EQ] @pp_setjmp
LA r2,0xC8F2ABD6
CMP r1,r2
JMP[EQ] @pp_longjmp
; 1. block-scope local (function pointer)
MOVI r1,#SK_LOCAL
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pp_call_fp
; 1b. class type functional cast / temporary: C(args)
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pp_call_chk_method
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_FCT_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pp_fcast
JMP @pp_scalar_fcast_ident
pp_call_chk_method:
; 2. bare method call inside a method: m(args) means this->m(args)
LD r1,r0,#W_CURTHIS
CMP r1,r0
JMP[EQ] @pp_call_global
CALL @pp_bare_method
CMP r1,r0
JMP[NE] @pp_done
pp_call_global:
; 3. file-scope function or builtin
MOVI r1,#SK_FUNC
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pp_call_normal
MOVI r1,#SK_BUILTIN
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pp_call_normal
; 4. file-scope variable used as a function pointer
MOVI r1,#SK_GLOBAL
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pp_call_fp
JMP @pp_call_bad
pp_call_fp:
ST r1,r0,#W_FPSYM
ST r1,r0,#W_FP_CALLSYM
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_FPTR_TYPE
CALL @ty_is_funcptr
CMP r1,r0
JMP[NE] @pp_call_fp_is
; class object call: dispatch member operator()
LD r1,r0,#W_FPTR_TYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pp_call_obj
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pp_call_bad
; reference to function pointer: call through the referent pointer
LD r1,r0,#W_FPTR_TYPE
CALL @ty_base
ST r1,r0,#W_TY_TMP
CALL @ty_is_funcptr
CMP r1,r0
JMP[NE] @pp_call_fpref
; reference to class object: callable when the referee is a class
LD r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pp_call_obj
JMP @pp_call_bad
pp_call_fpref:
; expose the reference variable as a far lvalue of pointer-to-function type
; then let the generic postfix call path invoke it
ST r0,r0,#W_RVAL
LD r1,r0,#W_FPSYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x80000000
BOOL.8 r2,r2,r3
ST r2,r0,#W_LCONST
LD r2,r1,#SY_KIND
LD r3,r1,#SY_AUX
LD r4,r1,#SY_TYPE
LD r5,r1,#SY_CLS
ST r4,r0,#W_LTYPE
ST r4,r0,#W_ETYPE
MOVI r6,#SK_GLOBAL
CMP r2,r6
JMP[EQ] @pp_call_fpref_g
MOVI r6,1
CMP r5,r6
JMP[EQ] @pp_call_fpref_g
ADD r1,r3,r0
CALL @px_addr_l
JMP @pp_call_fpref_load
pp_call_fpref_g:
ADD r1,r3,r0
CALL @px_addr_g
pp_call_fpref_load:
MOVI r1,1
ST r1,r0,#W_LVAL
LD r1,r0,#W_LTYPE
CALL @ty_base
CALL @ty_ptr
CALL @px_emit_load
LD r1,r0,#W_LTYPE
CALL @ty_base
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
CALL @p_adv
CALL @p_postfix_loop
JMP @pp_done
pp_call_fp_is:
ST r0,r0,#W_CALLSYM
LD r1,r0,#W_FPTR_TYPE
CALL @ty_base
ST r1,r0,#W_CALLFTYPE
MOVI r1,1
ST r1,r14,0
ADD r14,r14,r13
JMP @pp_call_args
pp_call_obj:
; load receiver lvalue address for local/global class variable
LD r1,r0,#W_FPSYM
CALL @sym_entry
LD r2,r1,#SY_KIND
LD r3,r1,#SY_AUX
LD r4,r1,#SY_TYPE
LD r5,r1,#SY_CLS
ST r4,r0,#W_LTYPE
ST r4,r0,#W_ETYPE
; receiver constness comes from the object/reference symbol
LD r6,r1,#SY_USED
LA r7,0x80000000
BOOL.8 r6,r6,r7
ST r6,r0,#W_LCONST
MOVI r6,#SK_GLOBAL
CMP r2,r6
JMP[EQ] @pp_call_obj_g
MOVI r6,1
CMP r5,r6
JMP[EQ] @pp_call_obj_g
ADD r1,r3,r0
CALL @px_addr_l
JMP @pp_call_obj_addr
pp_call_obj_g:
ADD r1,r3,r0
CALL @px_addr_g
pp_call_obj_addr:
ST r0,r0,#W_LBIT
ST r0,r0,#W_RVAL
MOVI r1,1
ST r1,r0,#W_LVAL
; reference receiver: load the pointee pair from the reference slot
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pp_call_obj_ready
LD r1,r0,#W_LTYPE
CALL @ty_base
CALL @ty_ptr
CALL @px_emit_load
LD r1,r0,#W_LTYPE
CALL @ty_base
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
pp_call_obj_ready:
CALL @p_adv
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pp_call_bad
CALL @pxf_call_class
JMP @pp_done
pp_call_normal:
ST r1,r0,#W_CALLSYM
ST r0,r0,#W_CALLFTYPE
ST r1,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
JMP @pp_call_args
pp_scalar_fcast_ident:
CALL @p_adv
CALL @p_scalar_fcast_body
JMP @pp_done
pp_call_bad:
MOVI r1,8
CALL @p_err
; pp_fcast: construct a temporary object of class type W_FCT_TY from the
; parenthesized constructor arguments, leaving its address as a class rvalue.
pp_fcast:
LD r1,r0,#W_FCT_TY
CALL @check_not_abstract
LD r1,r0,#W_FCT_TY
CALL @ty_align
ST r1,r0,#W_FCT_ALIGN
LD r1,r0,#W_FCT_TY
CALL @ty_size
MOVI r2,4
CALL @px_align_up
ST r1,r0,#W_FCT_SIZE
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[EQ] @ppf_global
LD r1,r0,#W_REF_STATIC
CMP r1,r0
JMP[NE] @ppf_global
MOVI r1,0
ST r1,r0,#W_FCT_MODE
LD r1,r0,#W_LOCALB
LD r2,r0,#W_FCT_ALIGN
CALL @px_align_up
ST r1,r0,#W_FCT_BASE
LD r2,r0,#W_FCT_SIZE
ADD r1,r1,r2
ST r1,r0,#W_LOCALB
JMP @ppf_alloc_done
ppf_global:
MOVI r1,1
ST r1,r0,#W_FCT_MODE
LD r1,r0,#W_GLOBP
LD r2,r0,#W_FCT_ALIGN
CALL @px_align_up
ST r1,r0,#W_FCT_BASE
LD r2,r0,#W_FCT_SIZE
ADD r1,r1,r2
LA r2,#C_GLOBEND
CMP r1,r2
JMP[LT] @ppf_groom
MOVI r1,71
CALL @p_err
ppf_groom:
ST r1,r0,#W_GLOBP
ppf_alloc_done:
CALL @p_adv
LD r1,r0,#W_FCT_BRACE
CMP r1,r0
JMP[EQ] @ppf_ctor_path
; brace class cast: with no constructors use aggregate initialization
LD r1,r0,#W_FCT_TY
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @ppf_ctor_path
JMP @ppf_agg_path
ppf_ctor_path:
; push hidden this pair for the temporary object
LD r1,r0,#W_FCT_BASE
LD r2,r0,#W_FCT_MODE
CMP r2,r0
JMP[NE] @ppf_this_g
CALL @px_addr_l
JMP @ppf_this_hi
ppf_this_g:
CALL @px_addr_g
ppf_this_hi:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_FCT_TY
ST r1,r0,#W_CTOR_TY
LD r2,r0,#W_FCT_BRACE
ST r2,r0,#W_CTOR_BRACE
ST r0,r0,#W_FCT_BRACE
ST r0,r0,#W_CTOR_NOEXP
; save outer temporary bookkeeping across nested functional casts in args
LD r1,r0,#W_FCT_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FCT_MODE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FCT_TY
ST r1,r14,0
ADD r14,r14,r13
CALL @p_ctor_args_emit
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_FCT_TY
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_FCT_MODE
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_FCT_BASE
JMP @ppf_after_init
ppf_agg_path:
ST r0,r0,#W_FCT_BRACE
; aggregate brace cast: keep current temporary bookkeeping, parser type
; scratch and eval-sp across p_init_braced
LD r1,r0,#W_FCT_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FCT_MODE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FCT_TY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#R_SP
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TY_ID
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TY_TMP
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ITYPE
ST r1,r14,0
ADD r14,r14,r13
; destination object address (one word) for p_init_braced
LD r1,r0,#W_FCT_BASE
LD r2,r0,#W_FCT_MODE
CMP r2,r0
JMP[NE] @ppf_agg_g
CALL @px_addr_l
JMP @ppf_agg_addr
ppf_agg_g:
CALL @px_addr_g
ppf_agg_addr:
LD r1,r0,#W_FCT_TY
CALL @p_init_braced
; restore eval stack pointer then pop saved scratch
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ITYPE
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_TY_TMP
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_TY_ID
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#R_SP
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_FCT_TY
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_FCT_MODE
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_FCT_BASE
ST r0,r0,#W_FCT_BRACE
ppf_after_init:
; register temporary destructor if the class has a user dtor
LD r1,r0,#W_FCT_MODE
LD r2,r0,#W_FCT_BASE
LD r3,r0,#W_FCT_TY
CALL @temp_register
; leave the temporary object's address as a class rvalue
LD r1,r0,#W_FCT_BASE
LD r2,r0,#W_FCT_MODE
CMP r2,r0
JMP[NE] @ppf_ret_g
CALL @px_addr_l
JMP @ppf_ret_d
ppf_ret_g:
CALL @px_addr_g
ppf_ret_d:
LD r1,r0,#W_FCT_TY
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,1
ST r1,r0,#W_LVAL
ST r1,r0,#W_RVAL
JMP @pp_done
; p_scalar_fcast_body: W_FCT_TY is a non-class cast target type and the
; current token is '('; parse the operand, cast to the target and expose a
; scalar prvalue result (or zero-value words for empty parens).
p_scalar_fcast_body:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FCT_BRACE
CMP r1,r0
JMP[NE] @psfb_brace
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @psfb_empty
; save target type across operand parsing (nested casts clobber W_FCT_TY)
LD r1,r0,#W_FCT_TY
ST r1,r14,0
ADD r14,r14,r13
CALL @p_assign
CALL @p_emit_rv
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_FCT_TY
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_FCT_TY
CALL @px_cast_stack
LD r1,r0,#W_FCT_TY
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ST r0,r0,#W_LVAL
ST r0,r0,#W_LBIT
MOVI r1,1
ST r1,r0,#W_RVAL
JMP @psfb_d
psfb_empty:
CALL @p_adv
LD r1,r0,#W_FCT_TY
CALL @mt_words
ST r1,r0,#W_TY_COUNT
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_TY_COUNT
MOVI r2,2
CMP r1,r2
JMP[NE] @psfb_zero_done
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
psfb_zero_done:
LD r1,r0,#W_FCT_TY
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ST r0,r0,#W_LVAL
ST r0,r0,#W_LBIT
MOVI r1,1
ST r1,r0,#W_RVAL
psfb_d:
SUB r14,r14,r13
LD r15,r14,0
RET
psfb_brace:
ST r0,r0,#W_FCT_BRACE
MOVI r1,#P_LBRACE
MOVI r2,20
CALL @p_expect_p
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @psfb_empty
; save target type across operand parsing (nested casts clobber W_FCT_TY)
LD r1,r0,#W_FCT_TY
ST r1,r14,0
ADD r14,r14,r13
CALL @p_assign
CALL @p_emit_rv
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_FCT_TY
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
LD r1,r0,#W_FCT_TY
CALL @px_cast_stack
LD r1,r0,#W_FCT_TY
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ST r0,r0,#W_LVAL
ST r0,r0,#W_LBIT
MOVI r1,1
ST r1,r0,#W_RVAL
JMP @psfb_d
pp_call_args:
; save parser/IR state per call depth so a wrong overload can be reparsed
LD r1,r0,#W_CALL_DEPTH
MOVI r2,16
CMP r1,r2
JMP[LT] @ppca_depth_ok
MOVI r1,16
CALL @p_err
ppca_depth_ok:
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_CALLSNAP
ADD r2,r3,r2
ST r2,r0,#W_CALL_SNAPBASE
ADD r1,r2,r0
CALL @snap_save
LD r2,r0,#W_CALL_SNAPBASE
LD r1,r0,#W_IRPC
ST r1,r2,149
LD r1,r0,#W_LOCALB
ST r1,r2,150
LD r1,r0,#W_CALL_DEPTH
LA r2,#NCC_CFLAGS
ADD r2,r2,r1
ST r0,r2,0
LA r2,#NCC_FARGC
ADD r2,r2,r1
ST r0,r2,0
ADD r1,r1,r13
ST r1,r0,#W_CALL_DEPTH
pp_call_args_parse:
; clear any deferred conversion-ambiguity or ref-binding flag for this attempt
LD r1,r0,#W_CALL_DEPTH
SUB r1,r1,r13
LA r2,#NCC_CVFLAGS
ADD r2,r2,r1
ST r0,r2,0
LA r2,#NCC_REFERR
ADD r2,r2,r1
ST r0,r2,0
LA r2,#NCC_PTRERR
ADD r2,r2,r1
ST r0,r2,0
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
ST r0,r0,#W_ARGIDX
ST r0,r14,0
ADD r14,r14,r13
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pp_args_done
pp_args_l:
CALL @px_call_push
CALL @call_arg_expected
CALL @expect_set
CALL @p_assign
CALL @expect_leave
CALL @px_call_pop
CALL @px_arg_ref_param
CMP r1,r0
JMP[EQ] @pp_arg_normrv
; record the argument's declared type before reference rewriting
LD r1,r0,#W_ETYPE
CALL @call_arg_record
; resolve conversion-operator vs converting-constructor ambiguity
LD r1,r0,#W_TLL
LD r2,r0,#W_LTYPE
CALL @conv_path_guard
MOVI r2,2
CMP r1,r2
JMP[EQ] @pp_arg_ref_noop
; class source with a conversion operator returning the parameter reference
LD r1,r0,#W_TLL
LD r2,r0,#W_LTYPE
CALL @try_user_conv_op
pp_arg_ref_noop:
; lvalue scalar/pointer/class requiring conversion to the reference base
LD r1,r0,#W_TLL
CALL @ref_arg_lvalue_convert
CMPS r1,r0
JMP[GT] @pp_arg_ref_ok
JMP[LT] @pp_arg_ref_err
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @pp_arg_ref_need_temp
LD r1,r0,#W_TLL
CALL @ref_lvalue_bind_ok
CMP r1,r0
JMP[NE] @pp_arg_ref_ok
JMP @pp_arg_ref_err
pp_arg_ref_need_temp:
LD r1,r0,#W_TLL
CALL @ref_arg_materialize
CMP r1,r0
JMP[NE] @pp_arg_ref_ok
pp_arg_ref_err:
; indirect calls have a fixed signature: report immediately.  A direct
; named call may still select a different overload after argument typing, so
; defer the binding failure until the selected overload is known.
LD r1,r0,#W_CALLFTYPE
CMP r1,r0
JMP[NE] @pp_arg_ref_err_emit
LD r1,r0,#W_CALL_DEPTH
SUB r1,r1,r13
LA r2,#NCC_REFERR
ADD r2,r2,r1
MOVI r3,1
ST r3,r2,0
LD r1,r0,#W_ARGIDX
ADD r1,r1,r13
ST r1,r0,#W_ARGIDX
LD r1,r0,#W_TLL
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pp_arg_words
pp_arg_ref_err_emit:
MOVI r1,85
CALL @p_err
pp_arg_ref_ok:
LD r1,r0,#W_TLL
LD r2,r0,#W_LTYPE
CALL @base_conv_check
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @pp_arg_ref_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pp_arg_ref_pair:
LD r1,r0,#W_TLL
LD r2,r0,#W_LTYPE
CALL @base_conv_offset
CALL @emit_pair_add_offset
LD r1,r0,#W_TLL
CALL @ty_base
CALL @ty_ptr
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pp_arg_no_bcast
pp_arg_normrv:
; class by-value parameter conversion from an lvalue source: preserve the
; original lvalue binding so reference-parameter conversion ctors mutate it
LD r1,r0,#W_TLL
CMP r1,r0
JMP[EQ] @pp_arg_norm_emit
CALL @try_refconv_lvalue_cast
pp_arg_norm_emit:
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @call_arg_record
ADDI r3,r14,-2
LD r1,r3,0
CMP r1,r0
JMP[NE] @pp_arg_no_bcast
ADDI r3,r14,-3
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_KIND
MOVI r3,#SK_BUILTIN
CMP r2,r3
JMP[NE] @pp_arg_no_bcast
LD r2,r1,#SY_NP
MOVI r3,0xFFFF
CMP r2,r3
JMP[EQ] @pp_arg_no_bcast
LD r1,r0,#W_ETYPE
MOVI r2,#T_DOUBLE
CMP r1,r2
JMP[NE] @pp_arg_no_bcast
MOVI r1,#T_FLOAT
CALL @px_cast_stack
MOVI r1,#T_FLOAT
ST r1,r0,#W_ETYPE
pp_arg_no_bcast:
CALL @px_arg_cast
CALL @px_builtin_ptr_arg
pp_arg_words:
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_LL
MOVI r3,1
CMP r1,r2
JMP[EQ] @pp_w2
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pp_w2
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pp_w2
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[NE] @pp_w1
pp_w2:
MOVI r3,2
pp_w1:
ADDI r1,r14,-1
LD r2,r1,0
ADD r2,r2,r3
ST r2,r1,0
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pp_args_l
pp_args_done:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
; resolve overloaded free function by arity/types on first pass
LD r1,r0,#W_CALLFTYPE
CMP r1,r0
JMP[NE] @pp_args_no_resolve
LD r1,r0,#W_CALL_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_ACC_TMP
LA r2,#NCC_CFLAGS
ADD r2,r2,r1
LD r3,r2,0
CMP r3,r0
JMP[NE] @pp_args_no_resolve
; snapshot base = NCC_CALLSNAP + depth*160
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_CALLSNAP
ADD r2,r3,r2
ST r2,r0,#W_CALL_SNAPBASE
; token is snapshot W_TKA at +5
ADDI r1,r2,5
LA r3,#NCC_FARGC
LD r4,r0,#W_ACC_TMP
ADD r3,r3,r4
LD r3,r3,0
SHL r5,r4,5
LA r6,#NCC_FARGS
ADD r5,r6,r5
ADD r2,r3,r0
ADD r3,r5,r0
CALL @sym_call_lookup_typed
; compare against tentative W_CALLSYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pp_args_no_resolve
LD r2,r0,#W_CALLSYM
CMP r1,r2
JMP[EQ] @pp_args_no_resolve
; switch to the selected overload: mark flag and reparse arguments
ST r1,r0,#W_CALLSYM
LD r2,r0,#W_ACC_TMP
LA r3,#NCC_CFLAGS
ADD r3,r3,r2
MOVI r4,1
ST r4,r3,0
; restore parser/token snapshot and reset IR position/local allocator
LD r1,r0,#W_CALL_SNAPBASE
CALL @snap_restore
LD r2,r0,#W_CALL_SNAPBASE
LD r1,r2,149
ST r1,r0,#W_IRPC
LD r1,r2,150
ST r1,r0,#W_LOCALB
; drop first-pass argcount slot; update first slot to selected symbol
SUB r14,r14,r13
ADDI r3,r14,-2
LD r4,r0,#W_CALLSYM
ST r4,r3,0
JMP @pp_call_args_parse
pp_args_no_resolve:
; deferred reference-parameter binding failure from tentative overload parse
LD r1,r0,#W_CALL_DEPTH
CMP r1,r0
JMP[EQ] @pp_args_no_referr
SUB r1,r1,r13
LA r2,#NCC_REFERR
ADD r2,r2,r1
LD r3,r2,0
CMP r3,r0
JMP[EQ] @pp_args_no_referr
MOVI r1,85
CALL @p_err
pp_args_no_referr:
; deferred conversion-operator ambiguity from this call's argument parse
LD r1,r0,#W_CALL_DEPTH
CMP r1,r0
JMP[EQ] @pp_args_no_amb
SUB r1,r1,r13
LA r2,#NCC_CVFLAGS
ADD r2,r2,r1
LD r3,r2,0
CMP r3,r0
JMP[EQ] @pp_args_no_amb
MOVI r1,97
CALL @p_err
pp_args_no_amb:
; deferred const-dropping pointer conversion from this call's argument parse
LD r1,r0,#W_CALL_DEPTH
CMP r1,r0
JMP[EQ] @pp_args_no_ptrerr
SUB r1,r1,r13
LA r2,#NCC_PTRERR
ADD r2,r2,r1
LD r3,r2,0
CMP r3,r0
JMP[EQ] @pp_args_no_ptrerr
LD r1,r2,0
CALL @p_err
pp_args_no_ptrerr:
ADDI r3,r14,-2
LD r1,r3,0
CMP r1,r0
JMP[NE] @pp_callv_emit
ADDI r3,r14,-1
LD r2,r3,0
SHL r2,r2,16
ADDI r3,r3,-1
ADDI r3,r3,-1
LD r3,r3,0
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
ADDI r3,r14,-3
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_ETYPE
ADDI r14,r14,-3
LD r1,r0,#W_CALL_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_CALL_DEPTH
CALL @p_set_call_result
JMP @pp_done
pp_callv_emit:
ADDI r3,r14,-1
LD r2,r3,0
ST r2,r0,#W_FPNP
ADDI r14,r14,-2
LD r1,r0,#W_FP_CALLSYM
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_CLS
LD r4,r1,#SY_KIND
MOVI r5,#SK_GLOBAL
CMP r4,r5
JMP[EQ] @ppcv_g
MOVI r5,1
CMP r3,r5
JMP[EQ] @ppcv_g
ADD r1,r2,r0
CALL @px_addr_l
JMP @ppcv_ld
ppcv_g:
ADD r1,r2,r0
CALL @px_addr_g
ppcv_ld:
LA r1,#I_LLOAD
CALL @ir_op
LA r1,#I_LLTRUNC
MOVI r2,0
CALL @ir_emit
LA r1,#I_CALLI
LD r2,r0,#W_FPNP
CALL @ir_emit
LD r1,r0,#W_FPTR_TYPE
CALL @ty_funcptr_ret
ST r1,r0,#W_ETYPE
LD r1,r0,#W_CALL_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_CALL_DEPTH
CALL @p_set_call_result
JMP @pp_done
pp_setjmp:
MOVI r1,#SK_BUILTIN
CALL @sym_find_cur
ST r1,r0,#W_CALLSYM
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pp_sj_ok
MOVI r1,6
CALL @p_err
pp_sj_ok:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r2,r0,#W_CALLSYM
MOVI r3,1
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LD r1,r0,#W_CALLSYM
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pp_done

pp_longjmp:
MOVI r1,#SK_BUILTIN
CALL @sym_find_cur
ST r1,r0,#W_CALLSYM
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pp_lj_ok
MOVI r1,6
CALL @p_err
pp_lj_ok:
MOVI r1,#P_COMMA
MOVI r2,24
CALL @p_expect_p
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r2,r0,#W_CALLSYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
MOVI r1,#T_VOID
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pp_done

; ptid_finish: token on top of eval stack -> materialize it in a frame temp
; and expose an lvalue address (inside functions) so type_info values behave
; like const type_info lvalues; sets W_ETYPE/W_LTYPE=T_TYPEINFO and W_LVAL.
ptid_finish:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[EQ] @ptf_rvalue
CALL @arr_temp
ST r1,r0,#W_TI_TMP
CALL @px_addr_l
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
LD r1,r0,#W_TI_TMP
CALL @px_addr_l
MOVI r1,#T_TYPEINFO
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,1
ST r1,r0,#W_LVAL
JMP @ptf_val
ptf_rvalue:
MOVI r1,#T_TYPEINFO
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ST r0,r0,#W_LVAL
ptf_val:
ST r0,r0,#W_RVAL
SUB r14,r14,r13
LD r15,r14,0
RET

; pp_typeid: contextual typeid(Type) / typeid(expr) operator.  Produces an
; internal comparable type-token integer; polymorphic class lvalues load the
; dynamic class type id from the object vtable id via I_TYPEID.
pp_typeid:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
; try a type-id when the operand starts with a type name
CALL @p_is_type
CMP r1,r0
JMP[EQ] @ptid_expr
LA r1,#NCC_TIDSAVE
CALL @snap_save
CALL @p_cast_type
ST r1,r0,#W_TI_TYPE
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @ptid_try_expr
LD r1,r0,#W_TKA+1
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[NE] @ptid_try_expr
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LA r1,#I_PUSH
LD r2,r0,#W_TI_TYPE
CALL @ir_emit
CALL @ptid_finish
JMP @pp_done
ptid_try_expr:
LA r1,#NCC_TIDSAVE
CALL @snap_restore
ptid_expr:
; Save the IR write pointer; a non-polymorphic typeid operand is unevaluated.
LD r1,r0,#W_IRPC
ST r1,r14,0
ADD r14,r14,r13
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @ptid_static
LD r1,r0,#W_ETYPE
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @ptid_static
ST r1,r0,#W_TI_ENT
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @ptid_static
; Polymorphic glvalue: operand is evaluated.  Drop the saved IR pointer
; and keep the operand's IR before emitting the dynamic type lookup.
SUB r14,r14,r13
MOVI r2,1
CMP r1,r2
JMP[NE] @ptid_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
ptid_pair:
LD r6,r0,#W_TI_ENT
LD r2,r6,1
ST r2,r0,#W_TI_VOFF
LA r1,#I_TYPEID
LD r2,r0,#W_TI_VOFF
CALL @ir_emit
CALL @ptid_finish
JMP @ptid_close
ptid_static:
; Non-polymorphic operand: rewind the emitted IR, discarding evaluation.
LD r1,r0,#W_ETYPE
ST r1,r0,#W_TI_TYPE
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_IRPC
LA r1,#I_PUSH
LD r2,r0,#W_TI_TYPE
CALL @ir_emit
CALL @ptid_finish
ptid_close:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
JMP @pp_done

pp_va_start:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pvs_ok
MOVI r1,6
CALL @p_err
pvs_ok:
LA r1,#I_LADDR
MOVI r2,16
CALL @ir_emit
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
MOVI r1,#P_COMMA
MOVI r2,24
CALL @p_expect_p
CALL @p_assign
CALL @p_emit_rv
LA r1,#I_POP
CALL @ir_op
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pp_done

pp_va_arg:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
MOVI r1,#P_COMMA
MOVI r2,24
CALL @p_expect_p
CALL @p_typespec
CALL @p_ptr_suffix
ST r1,r0,#W_TY_ID
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_LL
MOVI r3,4
CMP r1,r2
JMP[EQ] @pva_e8
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pva_e8
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[NE] @pva_emit
pva_e8:
MOVI r3,8
pva_emit:
ADD r2,r3,r0
LA r1,#I_VAARG
CALL @ir_emit
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pva_agg
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pva_agg
LD r1,r0,#W_TY_ID
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pp_done
pva_agg:
LD r1,r0,#W_TY_ID
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,1
ST r1,r0,#W_LVAL
JMP @pp_done

pp_va_end:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
CALL @p_emit_rv
LA r1,#I_POP
CALL @ir_op
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pp_done

pp_punct:
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @pp_paren
MOVI r1,7
CALL @p_err
; p_cplx_push/pop: nest compound-literal state across nested initializers.
p_cplx_push:
LD r1,r0,#W_CPLX_N
MOVI r2,3
MUL r2,r1,r2
LA r3,#ISO_SAVE+200
ADD r3,r3,r2
LD r2,r0,#W_CPLX_TYPE
ST r2,r3,0
LD r2,r0,#W_CPLX_BASE
ST r2,r3,1
LD r2,r0,#W_CPLX_LOCAL
ST r2,r3,2
ADD r1,r1,r13
ST r1,r0,#W_CPLX_N
RET
p_cplx_pop:
LD r1,r0,#W_CPLX_N
SUB r1,r1,r13
ST r1,r0,#W_CPLX_N
MOVI r2,3
MUL r2,r1,r2
LA r3,#ISO_SAVE+200
ADD r3,r3,r2
LD r2,r3,0
ST r2,r0,#W_CPLX_TYPE
LD r2,r3,1
ST r2,r0,#W_CPLX_BASE
LD r2,r3,2
ST r2,r0,#W_CPLX_LOCAL
RET

; ty_constcast_same: r1=type A, r2=type B -> 1 when both types are
; similar for const_cast purposes (same structure ignoring cv-qualification
; and reference kind).  Recurses through pointer/reference/array layers;
; function and member-function-pointer types must match signatures.
ty_constcast_same:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
CMP r1,r2
JMP[EQ] @ccsame_yes
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
ST r1,r0,#W_TY_KIND
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
LD r2,r0,#W_TY_KIND
CMP r1,r2
JMP[NE] @ccsame_no
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @ccsame_ptr
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @ccsame_ptr
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @ccsame_array
MOVI r2,#TY_MEMPTR
CMP r1,r2
JMP[EQ] @ccsame_memptr
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[EQ] @ccsame_mfunc
MOVI r2,#TY_FUNC
CMP r1,r2
JMP[EQ] @ccsame_func
JMP @ccsame_no
ccsame_ptr:
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-2
ST r1,r3,0
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-1
ST r1,r3,0
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_constcast_same
JMP @ccsame_d
ccsame_array:
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_count
ST r1,r0,#W_TY_TMP
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_count
LD r2,r0,#W_TY_TMP
CMP r1,r2
JMP[NE] @ccsame_no
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-2
ST r1,r3,0
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-1
ST r1,r3,0
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_constcast_same
JMP @ccsame_d
ccsame_memptr:
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_count
ST r1,r0,#W_TY_TMP
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_count
LD r2,r0,#W_TY_TMP
CMP r1,r2
JMP[NE] @ccsame_no
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-2
ST r1,r3,0
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-1
ST r1,r3,0
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_constcast_same
JMP @ccsame_d
ccsame_mfunc:
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_mfunc_same
JMP @ccsame_d
ccsame_func:
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_func_same
JMP @ccsame_d
ccsame_yes:
MOVI r1,1
JMP @ccsame_d
ccsame_no:
MOVI r1,0
ccsame_d:
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; constcast_validate: C++ const_cast target must be a pointer/reference to
; an object or void type, or a pointer to data member (not function pointer,
; reference to function, member-function pointer or scalar/class target).
; The source must be similar to the target ignoring cv-qualification.
; Violations report !C000B.
constcast_validate:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @ccv_ptr_ref
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @ccv_ptr_ref
MOVI r2,#TY_MEMPTR
CMP r1,r2
JMP[NE] @ccv_bad0
JMP @ccv_cat_ok
ccv_ptr_ref:
LD r1,r0,#W_CASTTYPE
CALL @ty_base
CALL @ty_kind
MOVI r2,#TY_FUNC
CMP r1,r2
JMP[EQ] @ccv_bad0
ccv_cat_ok:
; expected source type: referent for reference target, target otherwise
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @ccv_plain
LD r1,r0,#W_CASTTYPE
CALL @ty_base
JMP @ccv_expect
ccv_plain:
LD r1,r0,#W_CASTTYPE
ccv_expect:
ST r1,r14,0
ADD r14,r14,r13
; source expression type: unwrap a TY_REF to its referent for comparison
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @ccv_src_ready
LD r1,r0,#W_ETYPE
CALL @ty_base
JMP @ccv_src_store
ccv_src_ready:
LD r1,r0,#W_ETYPE
ccv_src_store:
ST r1,r14,0
ADD r14,r14,r13
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_constcast_same
CMP r1,r0
JMP[EQ] @ccv_bad2
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET
ccv_bad2:
MOVI r1,11
CALL @p_err
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET
ccv_bad0:
MOVI r1,11
CALL @p_err
SUB r14,r14,r13
LD r15,r14,0
RET

; ref_cast_const_check: strict explicit casts (static_cast/reinterpret_cast/
; dynamic_cast) cannot bind a non-const reference to a const lvalue.
ref_cast_const_check:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @rccc_ok
LD r1,r0,#W_CASTTYPE
CALL @ty_is_cref
CMP r1,r0
JMP[NE] @rccc_ok
LD r1,r0,#W_LCONST
CMP r1,r0
JMP[EQ] @rccc_ok
LD r1,r0,#W_CAST_KIND
MOVI r2,2
CMP r1,r2
JMP[EQ] @rccc_bad
MOVI r2,3
CMP r1,r2
JMP[EQ] @rccc_bad
MOVI r2,5
CMP r1,r2
JMP[EQ] @rccc_bad
JMP @rccc_ok
rccc_bad:
MOVI r1,11
CALL @p_err
rccc_ok:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_ref_cast_result: W_CASTTYPE is a TY_REF target and an lvalue operand
; address is on the eval stack.  Normalizes to an address pair, checks base
; conversion access/offset, and exposes the result as an lvalue/reference
; expression with W_LTYPE=base class and W_ETYPE=reference target type.
emit_ref_cast_result:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @erc_ok
MOVI r1,84
CALL @p_err
erc_ok:
LD r1,r0,#W_CASTTYPE
LD r2,r0,#W_LTYPE
CALL @base_conv_check
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @erc_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
erc_pair:
LD r1,r0,#W_CASTTYPE
LD r2,r0,#W_LTYPE
CALL @base_conv_offset
CALL @emit_pair_add_offset
LD r1,r0,#W_CASTTYPE
CALL @ty_base
ST r1,r0,#W_LTYPE
LD r1,r0,#W_CASTTYPE
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
ST r0,r0,#W_LBIT
; explicit reference casts update lvalue constness from the target referent
LD r1,r0,#W_CAST_KIND
CMP r1,r0
JMP[EQ] @erc_const_done
LD r1,r0,#W_CASTTYPE
CALL @ty_is_cref
ST r1,r0,#W_LCONST
erc_const_done:
LD r1,r0,#W_CASTTYPE
CALL @ty_is_rref
ST r1,r0,#W_RVAL
SUB r14,r14,r13
LD r15,r14,0
RET

pp_paren:
CALL @p_peek
LA r1,#W_TKB
CALL @p_tok_is_type
CMP r1,r0
JMP[NE] @pp_paren_is_type
CALL @peek_std_type_info
CMP r1,r0
JMP[EQ] @pp_paren_expr
pp_paren_is_type:
CALL @p_adv
CALL @p_cast_type
ST r1,r0,#W_CASTTYPE
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
; compound literal: (type){...}
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pp_compound
; Save the outer cast type across a nested cast in the operand; otherwise
; (int)(double)x is parsed as a second (double) cast.  Explicit casts may use
; explicit conversion operators.
LD r1,r0,#W_CASTTYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CONV_EXPLICIT
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CASTTYPE
CALL @expect_set
CALL @p_unary
CALL @expect_leave
; reference casts need the operand lvalue address (class or scalar); only
; load an rvalue for value casts
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pp_cast_keep_lv
CALL @p_emit_rv
pp_cast_keep_lv:
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_CASTTYPE
; reference cast path: restore saved slots and expose the reference lvalue
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pp_cast_norm
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CONV_EXPLICIT
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CASTTYPE
MOVI r1,1
ST r1,r0,#W_CAST_KIND
CALL @emit_ref_cast_result
ST r0,r0,#W_CAST_KIND
JMP @pp_done
pp_cast_norm:
MOVI r1,1
ST r1,r0,#W_CONV_EXPLICIT
MOVI r1,1
ST r1,r0,#W_CAST_KIND
LD r1,r0,#W_CASTTYPE
CALL @px_cast_stack
ST r0,r0,#W_CAST_KIND
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CONV_EXPLICIT
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CASTTYPE
LD r1,r0,#W_CASTTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pp_done
pp_compound:
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @ppc_sized
LD r1,r0,#W_CASTTYPE
CALL @ty_count
CMP r1,r0
JMP[NE] @ppc_sized
CALL @p_comp_count
ST r1,r0,#W_ISO_TMP
LD r1,r0,#W_CASTTYPE
CALL @ty_base
LD r2,r0,#W_ISO_TMP
CALL @ty_array
ST r1,r0,#W_CASTTYPE
ppc_sized:
LD r1,r0,#W_CASTTYPE
CALL @ty_size
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_CASTTYPE
CALL @ty_align
ST r1,r0,#W_TY_COUNT
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[EQ] @ppc_global
LD r1,r0,#W_LOCALB
LD r2,r0,#W_TY_COUNT
CALL @px_align_up
ST r1,r0,#W_TY_BASE
LD r2,r0,#W_TY_TMP
ADD r2,r1,r2
ST r2,r0,#W_LOCALB
LD r1,r0,#W_CASTTYPE
ST r1,r0,#W_CPLX_TYPE
LD r1,r0,#W_TY_BASE
ST r1,r0,#W_CPLX_BASE
MOVI r1,1
ST r1,r0,#W_CPLX_LOCAL
CALL @p_cplx_push
JMP @ppc_init
ppc_global:
LD r1,r0,#W_GLOBP
LD r2,r0,#W_TY_COUNT
CALL @px_align_up
ST r1,r0,#W_TY_BASE
LD r2,r0,#W_TY_TMP
ADD r2,r1,r2
LA r3,#C_GLOBEND
CMP r2,r3
JMP[LT] @ppc_groom
MOVI r1,71
CALL @p_err
ppc_groom:
ST r2,r0,#W_GLOBP
LD r1,r0,#W_CASTTYPE
ST r1,r0,#W_CPLX_TYPE
LD r1,r0,#W_TY_BASE
ST r1,r0,#W_CPLX_BASE
ST r0,r0,#W_CPLX_LOCAL
CALL @p_cplx_push
ppc_init:
LD r1,r0,#R_SP
ST r1,r0,#W_GEN_TMP
LD r1,r0,#W_CPLX_LOCAL
CMP r1,r0
JMP[NE] @ppc_pa_l
LD r1,r0,#W_CPLX_BASE
CALL @px_addr_g
JMP @ppc_pa_d
ppc_pa_l:
LD r1,r0,#W_CPLX_BASE
CALL @px_addr_l
ppc_pa_d:
LD r1,r0,#W_CPLX_TYPE
CALL @p_init_braced
LD r1,r0,#W_GEN_TMP
ST r1,r0,#R_SP
CALL @p_cplx_pop
; re-push the object address as the lvalue result
LD r1,r0,#W_CPLX_LOCAL
CMP r1,r0
JMP[NE] @ppc_rl
LD r1,r0,#W_CPLX_BASE
CALL @px_addr_g
JMP @ppc_rd
ppc_rl:
LD r1,r0,#W_CPLX_BASE
CALL @px_addr_l
ppc_rd:
LD r1,r0,#W_CPLX_TYPE
ST r1,r0,#W_CASTTYPE
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,1
ST r1,r0,#W_LVAL
JMP @pp_done
; p_lex_save / p_lex_restore: snapshot the one-token lookahead and the byte
; cursor so a lookahead count can run without consuming parser input.
p_lex_save:
ST r15,r14,0
ADD r14,r14,r13
LA r2,#ISO_SAVE
LD r1,r0,#L_WP
ST r1,r2,0
LD r1,r0,#L_BI
ST r1,r2,1
LD r1,r0,#L_LINE
ST r1,r2,2
LD r1,r0,#L_TOKP
ST r1,r2,3
LD r1,r0,#W_HAVE
ST r1,r2,4
MOVI r3,5
ADD r2,r2,r3
LA r1,#ISO_SAVE+5
LA r2,#W_TKA
MOVI r3,#TKSZ
CALL @tok_copy
LA r1,#ISO_SAVE+77
LA r2,#W_TKB
MOVI r3,#TKSZ
CALL @tok_copy
SUB r14,r14,r13
LD r15,r14,0
RET

p_lex_restore:
ST r15,r14,0
ADD r14,r14,r13
LA r2,#ISO_SAVE
LD r1,r2,0
ST r1,r0,#L_WP
LD r1,r2,1
ST r1,r0,#L_BI
LD r1,r2,2
ST r1,r0,#L_LINE
LD r1,r2,3
ST r1,r0,#L_TOKP
LD r1,r2,4
ST r1,r0,#W_HAVE
MOVI r3,5
ADD r2,r2,r3
LA r1,#W_TKA
LA r2,#ISO_SAVE+5
MOVI r3,#TKSZ
CALL @tok_copy
LA r1,#W_TKB
LA r2,#ISO_SAVE+77
MOVI r3,#TKSZ
CALL @tok_copy
SUB r14,r14,r13
LD r15,r14,0
RET

; p_comp_count: current token is '{'; return the number of top-level
; elements without consuming input. Nested braces count as one element.
p_comp_count:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_lex_save
MOVI r1,1
ST r1,r0,#W_SCAN_DEPTH
ST r0,r0,#W_GEN_TMP
MOVI r1,1
ST r1,r0,#W_ISO_TMP
CALL @p_adv
pcc_l:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @pcc_d
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcc_plain
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @pcc_open
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[EQ] @pcc_close
LD r2,r0,#W_SCAN_DEPTH
MOVI r3,1
CMP r2,r3
JMP[NE] @pcc_plain
MOVI r2,#P_COMMA
CMP r1,r2
JMP[NE] @pcc_plain
MOVI r1,1
ST r1,r0,#W_ISO_TMP
JMP @pcc_adv
pcc_open:
LD r2,r0,#W_SCAN_DEPTH
MOVI r3,1
CMP r2,r3
JMP[NE] @pcc_open_n
LD r2,r0,#W_ISO_TMP
CMP r2,r0
JMP[EQ] @pcc_open_n
LD r2,r0,#W_GEN_TMP
ADD r2,r2,r13
ST r2,r0,#W_GEN_TMP
ST r0,r0,#W_ISO_TMP
pcc_open_n:
LD r2,r0,#W_SCAN_DEPTH
ADD r2,r2,r13
ST r2,r0,#W_SCAN_DEPTH
JMP @pcc_adv
pcc_close:
LD r2,r0,#W_SCAN_DEPTH
SUB r2,r2,r13
ST r2,r0,#W_SCAN_DEPTH
CMP r2,r0
JMP[EQ] @pcc_d
JMP @pcc_adv
pcc_plain:
LD r2,r0,#W_SCAN_DEPTH
MOVI r3,1
CMP r2,r3
JMP[NE] @pcc_adv
LD r2,r0,#W_ISO_TMP
CMP r2,r0
JMP[EQ] @pcc_adv
LD r2,r0,#W_GEN_TMP
ADD r2,r2,r13
ST r2,r0,#W_GEN_TMP
ST r0,r0,#W_ISO_TMP
pcc_adv:
CALL @p_adv
JMP @pcc_l
pcc_d:
CALL @p_lex_restore
LD r1,r0,#W_GEN_TMP
SUB r14,r14,r13
LD r15,r14,0
RET

pp_paren_expr:
CALL @p_adv
CALL @p_expr
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
JMP @pp_done
pp_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; pxf_call_class: current token is '(' with a class receiver expression;
; dispatch member operator() through the normal method argument/overload
; machinery by synthesizing an OP_CALL method token and lookahead '('.
pxf_call_class:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LTYPE
ADDI r3,r14,-1
ST r1,r3,0
CALL @expr_is_rvalue
ST r1,r0,#W_MT_RVCUR
LD r1,r0,#W_LCONST
ST r1,r0,#W_MT_RCCONST
CALL @p_emit_rv
; complete the receiver pair unless the receiver expression already left a
; far (low,high) address pair on the eval stack (e.g. (*p) or *this)
LD r1,r0,#W_LVAL
MOVI r2,2
CMP r1,r2
JMP[EQ] @pxf_cc_pair_ok
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pxf_cc_pair_ok:
; move current '(' token into lookahead and synthesize OP_CALL name token
LA r1,#W_TKB
LA r2,#W_TKA
CALL @tok_copy
MOVI r1,#OP_CALL
CALL @op_token_set
LD r1,r0,#W_TKB+4
ST r1,r0,#W_TKA+4
MOVI r1,1
ST r1,r0,#W_HAVE
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_MT_LOOKUP
CALL @mt_lookup
CMP r1,r0
JMP[EQ] @pxf_cc_bad
CALL @emit_method_this_adjust
MOVI r1,2
ST r1,r0,#W_MT_WORDS
CALL @mt_args_emit
MOVI r1,1
JMP @pxf_cc_d
pxf_cc_bad:
MOVI r1,69
CALL @p_err
pxf_cc_d:
ADDI r14,r14,-1
SUB r14,r14,r13
LD r15,r14,0
RET

; pxf_index_class: current token is '[' with a class receiver on the eval
; stack; dispatch member operator[] with one index argument.
pxf_index_class:
ST r15,r14,0
ADD r14,r14,r13
; frame slots: class -8, index-type -7, temp -6, sym -5, ret -4,
;               param-type -3, kind -2, offset -1
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LTYPE
ADDI r3,r14,-8
ST r1,r3,0
; save receiver lvalue kind (-6 until replaced by the stashed index temp)
; and receiver constness (-5 until replaced by the selected symbol)
LD r1,r0,#W_LVAL
ADDI r3,r14,-6
ST r1,r3,0
LD r1,r0,#W_LCONST
ADDI r3,r14,-5
ST r1,r3,0
CALL @p_emit_rv
CALL @p_adv
CALL @p_expr
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ADDI r3,r14,-7
ST r1,r3,0
MOVI r1,#P_RBRACK
MOVI r2,33
CALL @p_expect_p
; look up member operator[]
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
MOVI r1,#OP_SUBSCR
CALL @op_token_set
LA r3,#NCC_OPQSAVE
LD r2,r3,4
LA r3,#W_TKA
ST r2,r3,4
ADDI r3,r14,-5
LD r4,r3,0
ST r4,r0,#W_MT_RCCONST
ADDI r3,r14,-8
LD r1,r3,0
ST r1,r0,#W_MT_LOOKUP
MOVI r2,1
ADDI r3,r14,-7
CALL @op_lookup_method
CMP r1,r0
JMP[EQ] @pxf_ic_bad
LD r1,r0,#W_MT_SYM
ADDI r3,r14,-5
ST r1,r3,0
LD r1,r0,#W_MT_RET
ADDI r3,r14,-4
ST r1,r3,0
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_OPJ_MCLS
; validate selected index parameter
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r2,3
ADDI r3,r14,-3
ST r1,r3,0
ADDI r3,r14,-7
LD r2,r3,0
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @pxf_ic_bad
ADDI r3,r14,-2
ST r1,r3,0
MOVI r2,2
CMP r1,r2
JMP[NE] @pxf_ic_off0
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-7
LD r2,r3,0
CALL @base_conv_offset
ADDI r3,r14,-1
ST r1,r3,0
JMP @pxf_ic_off_done
pxf_ic_off0:
ADDI r3,r14,-1
ST r0,r3,0
pxf_ic_off_done:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ADDI r3,r14,-8
LD r1,r3,0
ST r1,r0,#W_MT_LOOKUP
LD r1,r0,#W_OPJ_MCLS
ST r1,r0,#W_MT_SCAN
; stash index value, widen hidden this unless the receiver already left a
; far (low,high) address pair (reference or dereferenced pointer), reload
; index, convert and call
ADDI r3,r14,-7
LD r1,r3,0
CALL @op_stash_value
ADDI r3,r14,-6
LD r2,r3,0
ST r1,r3,0
MOVI r1,2
CMP r2,r1
JMP[EQ] @pxf_ic_pair_ok
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pxf_ic_pair_ok:
CALL @emit_method_this_adjust
ADDI r3,r14,-7
LD r1,r3,0
ADDI r3,r14,-6
LD r2,r3,0
CALL @op_reload_value
ADDI r3,r14,-2
LD r1,r3,0
MOVI r2,2
CMP r1,r2
JMP[EQ] @pxf_ic_ref_direct
MOVI r2,4
CMP r1,r2
JMP[EQ] @pxf_ic_ref_conv
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pxf_ic_cls_byval
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pxf_ic_cls_byval
ADDI r3,r14,-7
LD r2,r3,0
ADDI r3,r14,-3
LD r1,r3,0
CMP r2,r1
JMP[EQ] @pxf_ic_argwords
CALL @op_cast_arg
JMP @pxf_ic_argwords
pxf_ic_cls_byval:
ADDI r3,r14,-7
LD r2,r3,0
ADDI r3,r14,-3
LD r1,r3,0
CMP r2,r1
JMP[EQ] @pxf_ic_argwords
CALL @op_cast_arg
JMP @pxf_ic_argwords
pxf_ic_ref_direct:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
ADDI r3,r14,-1
LD r1,r3,0
CALL @emit_pair_add_offset
JMP @pxf_ic_argwords
pxf_ic_ref_conv:
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-7
LD r2,r3,0
CALL @op_cast_arg
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pxf_ic_argwords:
ADDI r3,r14,-3
LD r1,r3,0
CALL @mt_words
ADDI r3,r14,-6
ST r1,r3,0
; call operator[](index): 2 hidden-this words + argument words
ADDI r3,r14,-6
LD r1,r3,0
MOVI r2,2
ADD r2,r2,r1
ST r2,r3,0
; virtual dispatch through the receiver vtable when the selected operator
; is virtual and the receiver static class is polymorphic
ADDI r3,r14,-5
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x20000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @pxf_ic_direct
ADDI r3,r14,-8
LD r1,r3,0
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @pxf_ic_direct
LD r2,r1,1
ST r2,r0,#W_VP_VPTR
ADDI r3,r14,-5
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_AUX
ST r1,r0,#W_VP_SLOT
ADDI r3,r14,-6
LD r2,r3,0
MOVI r3,255
CMP r2,r3
JMP[GT] @pxf_ic_direct
SHL r2,r2,8
BOOL.14 r1,r1,r2
LD r2,r0,#W_VP_VPTR
SHL r2,r2,16
BOOL.14 r1,r1,r2
ST r1,r0,#W_VP_PACK
LA r1,#I_VCALL
LD r2,r0,#W_VP_PACK
CALL @ir_emit
JMP @pxf_ic_emit_done
pxf_ic_direct:
ADDI r3,r14,-6
LD r2,r3,0
SHL r2,r2,16
ADDI r3,r14,-5
LD r3,r3,0
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
pxf_ic_emit_done:
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
MOVI r1,1
JMP @pxf_ic_d
pxf_ic_bad:
; restore token after ']' before trying the pointer-conversion subscript path
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
; no viable member operator[]: fall back to a pointer conversion operator
; (built-in pointer subscripting); save index category and stash the parsed
; index value
LD r1,r0,#W_LVAL
ADDI r3,r14,-1
ST r1,r3,0
ADDI r3,r14,-7
LD r1,r3,0
CALL @op_stash_value
ADDI r3,r14,-5
ST r1,r3,0
; restore receiver class value state and convert it to a pointer
ADDI r3,r14,-8
LD r1,r3,0
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ADDI r3,r14,-6
LD r1,r3,0
ST r1,r0,#W_LVAL
ST r0,r0,#W_LBIT
CALL @px_op_convert_class_ptr
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pxf_ic_fail
LD r1,r0,#W_ETYPE
ADDI r3,r14,-2
ST r1,r3,0
CALL @ty_base
ADDI r3,r14,-4
ST r1,r3,0
; reload index, then emit pointer + index via the pair-aware binary path
ADDI r3,r14,-7
LD r1,r3,0
ADDI r3,r14,-5
LD r2,r3,0
CALL @op_reload_value
ADDI r3,r14,-7
LD r1,r3,0
ST r1,r0,#W_ETYPE
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_LVAL
ST r0,r0,#W_LBIT
MOVI r1,#BIN_ADD
ADDI r3,r14,-2
LD r2,r3,0
ADDI r3,r14,-7
LD r3,r3,0
MOVI r4,0
MOVI r5,0
CALL @p_binop
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
ST r0,r0,#W_RVAL
JMP @pxf_ic_d
pxf_ic_fail:
MOVI r1,69
CALL @p_err
pxf_ic_d:
ADDI r14,r14,-8
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ postfix
p_postfix:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_primary
JMP @pxf_loop
; p_postfix_loop: apply postfix operators to an already-parsed primary/cast value
p_postfix_loop:
ST r15,r14,0
ADD r14,r14,r13
pxf_loop:
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pxf_member
; class operand: overloaded member operator[] dispatch
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pxf_idx_class
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxf_idx_ok
MOVI r1,67
CALL @p_err
pxf_idx_ok:
LD r1,r0,#W_ETYPE
ST r1,r0,#W_IDXPTR
CALL @ty_base
ST r1,r0,#W_TY_ID
ST r1,r0,#W_IDXTYPE
; save the base type across the index expression: a nested subscript
; (e.g. lp[j][ls[j]-1]) would otherwise clobber W_IDXTYPE
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_expr
CALL @p_emit_rv
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_IDXTYPE
MOVI r1,#P_RBRACK
MOVI r2,33
CALL @p_expect_p
; pointer + index uses the pair-aware binary path, then drops the high
; word to form the one-word lvalue address.
MOVI r1,#BIN_ADD
LD r2,r0,#W_IDXPTR
LD r3,r0,#W_ETYPE
MOVI r4,0
MOVI r5,0
CALL @p_binop
LD r1,r0,#W_IDXTYPE
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
ST r0,r0,#W_RVAL
JMP @pxf_loop
pxf_idx_class:
CALL @pxf_index_class
JMP @pxf_loop
pxf_member:
MOVI r1,#P_DOT
CALL @p_at_p
CMP r1,r0
JMP[NE] @pxf_dot
MOVI r1,#P_ARROW
CALL @p_at_p
CMP r1,r0
JMP[NE] @pxf_arrow
JMP @pxf_inc
pxf_dot:
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pxf_dot_ok
; type_info rvalue results support member calls (.name/before/hash_code)
LD r1,r0,#W_LTYPE
MOVI r2,#T_TYPEINFO
CMP r1,r2
JMP[EQ] @pxf_dot_ok
MOVI r1,34
CALL @p_err
pxf_dot_ok:
LD r1,r0,#W_LVAL
ST r1,r0,#W_TA
CALL @p_adv
; explicit member operator call name: .operator[](...)/.operator()(...)/...
CALL @p_opname
CALL @p_convop_name
; member pointer operator .* ?
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pxf_dot_meth
LD r1,r0,#W_TKA+1
MOVI r2,#P_STAR
CMP r1,r2
JMP[NE] @pxf_dot_meth
CALL @p_adv
LD r1,r0,#W_TA
ST r1,r0,#W_MP_AW
LD r1,r0,#W_LTYPE
ST r1,r0,#W_MP_OBJTY
LD r1,r0,#W_LCONST
ST r1,r0,#W_MP_OBJCONST
CALL @p_unary
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[EQ] @pxf_dot_mfunc
MOVI r2,#TY_MEMPTR
CMP r1,r2
JMP[NE] @pxf_memptr_bad
LD r1,r0,#W_ETYPE
CALL @ty_base
ST r1,r0,#W_TY_ID
; member pointer class may be a base of the object class: add base offset
LD r1,r0,#W_ETYPE
CALL @ty_count
ST r1,r0,#W_MP_MCLS
LD r1,r0,#W_MP_OBJTY
LD r2,r0,#W_MP_MCLS
CALL @class_base_offset
CMPS r1,r0
JMP[LT] @pxf_dot_mp_noadj
ST r1,r0,#W_MP_OFFADJ
LA r1,#I_PUSH
LD r2,r0,#W_MP_OFFADJ
CALL @ir_emit
LA r1,#I_ADD
CALL @ir_op
pxf_dot_mp_noadj:
LD r1,r0,#W_MP_AW
MOVI r2,1
CMP r1,r2
JMP[NE] @pxf_dot_mp_far
LA r1,#I_ADD
CALL @ir_op
LD r1,r0,#W_TY_ID
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LBIT
ST r0,r0,#W_LCONST
ST r0,r0,#W_RVAL
MOVI r1,1
ST r1,r0,#W_LVAL
JMP @pxf_loop
pxf_dot_mp_far:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LD r1,r0,#W_TY_ID
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LBIT
ST r0,r0,#W_LCONST
ST r0,r0,#W_RVAL
MOVI r1,2
ST r1,r0,#W_LVAL
JMP @pxf_loop
pxf_dot_mfunc:
LD r1,r0,#W_ETYPE
ST r1,r0,#W_MF_MTYPE
LD r1,r0,#W_ETYPE
LD r2,r0,#W_MP_OBJCONST
CALL @mfunc_receiver_check
LD r1,r0,#W_MP_AW
MOVI r2,1
CMP r1,r2
JMP[NE] @pxf_dot_mfunc_far
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @pxf_mfunc_ready
pxf_dot_mfunc_far:
CALL @emit_mfunc_reorder_far
pxf_mfunc_ready:
CALL @emit_mfunc_obj_adjust
LD r1,r0,#W_MF_MTYPE
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LBIT
ST r0,r0,#W_LCONST
ST r0,r0,#W_LVAL
ST r0,r0,#W_RVAL
JMP @pxf_loop
pxf_memptr_bad:
MOVI r1,68
CALL @p_err
pxf_ti_meth:
; materialize type_info token value if the receiver is an lvalue
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @ptm_val_ready
LD r1,r0,#W_LTYPE
CALL @px_emit_load
MOVI r1,#T_TYPEINFO
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
ptm_val_ready:
LA r2,@ncc_s_name
CALL @tok_is_str
CMP r1,r0
JMP[NE] @ptm_name
LA r2,@ncc_s_before
CALL @tok_is_str
CMP r1,r0
JMP[NE] @ptm_before
LA r2,@ncc_s_hash_code
CALL @tok_is_str
CMP r1,r0
JMP[NE] @ptm_hash
MOVI r1,72
CALL @p_err
ptm_name:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
; pointer = ((typeinfo_token * 4) + C_TINFO) loaded as 32-bit, high zero
LA r1,#I_PUSH
MOVI r2,4
CALL @ir_emit
LA r1,#I_MUL
CALL @ir_op
LA r1,#I_PUSH
LA r2,#C_TINFO
CALL @ir_emit
LA r1,#I_ADD
CALL @ir_op
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r1,#T_CHAR
CALL @ty_ptr
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ST r0,r0,#W_LVAL
MOVI r1,1
ST r1,r0,#W_RVAL
JMP @pxf_loop
ptm_before:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LA r1,#I_LT
CALL @ir_op
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ST r0,r0,#W_LVAL
MOVI r1,1
ST r1,r0,#W_RVAL
JMP @pxf_loop
ptm_hash:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
MOVI r1,#T_UINT
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ST r0,r0,#W_LVAL
MOVI r1,1
ST r1,r0,#W_RVAL
JMP @pxf_loop

pxf_dot_meth:
LD r1,r0,#W_LTYPE
MOVI r2,#T_TYPEINFO
CMP r1,r2
JMP[EQ] @pxf_ti_meth
CALL @expr_is_rvalue
ST r1,r0,#W_RV_SAVE
CALL @pxf_meth_dot
CMP r1,r0
JMP[NE] @pxf_loop
LD r1,r0,#W_LTYPE
CALL @p_member_lookup
ST r2,r0,#W_TY_ID
; static data member via obj.name: discard object address, use global
LD r3,r0,#W_MEMBIT
LA r4,0x40000000
CMP r3,r4
JMP[EQ] @pxf_dot_static
LD r2,r0,#W_TA
MOVI r3,2
CMP r2,r3
JMP[EQ] @pxf_dot_far
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_ADD
CALL @ir_op
JMP @pxf_dot_addr
pxf_dot_far:
ST r1,r0,#W_TB
LA r1,#I_PUSH
LD r2,r0,#W_TB
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
pxf_dot_addr:
LD r1,r0,#W_MEMBIT
ST r1,r0,#W_LBIT
LD r1,r0,#W_TY_ID
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
; member declared const keeps lvalue const even through a mutable object
LD r1,r0,#W_MS_MCONST
CMP r1,r0
JMP[EQ] @pxf_dot_mc_done
MOVI r1,1
ST r1,r0,#W_LCONST
pxf_dot_mc_done:
; member of an rvalue object is an xvalue: propagate receiver category,
; except reference members which are always lvalues
LD r1,r0,#W_RV_SAVE
ST r1,r0,#W_RVAL
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pxf_dot_rv_ok
ST r0,r0,#W_RVAL
pxf_dot_rv_ok:
LD r1,r0,#W_TA
ST r1,r0,#W_LVAL
CALL @deref_ref_lvalue
JMP @pxf_loop
pxf_dot_static:
ST r1,r0,#W_TB
LD r1,r0,#W_MS_MCONST
ST r1,r0,#W_LCONST
LD r1,r0,#W_TA
MOVI r2,2
CMP r1,r2
JMP[EQ] @pxf_ds_two
LA r1,#I_POP
CALL @ir_op
JMP @pxf_ds_gaddr
pxf_ds_two:
LA r1,#I_POP
CALL @ir_op
LA r1,#I_POP
CALL @ir_op
pxf_ds_gaddr:
LD r1,r0,#W_TB
CALL @px_addr_g
ST r0,r0,#W_LBIT
LD r1,r0,#W_TY_ID
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_RVAL
MOVI r1,1
ST r1,r0,#W_LVAL
JMP @pxf_loop
pxf_arrow:
CALL @p_emit_rv
pxf_arrow_dispatch:
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxf_arrow_ok
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pxf_arrow_bad
; class operand: recursive member operator->() dispatch
LD r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,#OP_ARROW
CALL @try_overload_unop
CMP r1,r0
JMP[EQ] @pxf_arrow_bad
JMP @pxf_arrow_dispatch
pxf_arrow_bad:
MOVI r1,68
CALL @p_err
pxf_arrow_ok:
LD r1,r0,#W_ETYPE
CALL @ty_ptr_is_const
ST r1,r0,#W_MT_RCCONST
LD r1,r0,#W_ETYPE
CALL @ty_base
ST r1,r0,#W_TY_TMP
ST r1,r0,#W_MP_OBJTY
CALL @p_adv
; explicit member operator call name: ->operator[](...)/->operator()(...)/...
CALL @p_opname
CALL @p_convop_name
; member pointer operator ->* ?
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pxf_arrow_meth
LD r1,r0,#W_TKA+1
MOVI r2,#P_STAR
CMP r1,r2
JMP[NE] @pxf_arrow_meth
CALL @p_adv
LD r1,r0,#W_MT_RCCONST
ST r1,r0,#W_MP_OBJCONST
CALL @p_unary
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[EQ] @pxf_arrow_mfunc
MOVI r2,#TY_MEMPTR
CMP r1,r2
JMP[NE] @pxf_memptr_bad
LD r1,r0,#W_ETYPE
CALL @ty_base
ST r1,r0,#W_TY_ID
LD r1,r0,#W_ETYPE
CALL @ty_count
ST r1,r0,#W_MP_MCLS
LD r1,r0,#W_MP_OBJTY
LD r2,r0,#W_MP_MCLS
CALL @class_base_offset
CMPS r1,r0
JMP[LT] @pxf_arrow_mp_noadj
ST r1,r0,#W_MP_OFFADJ
LA r1,#I_PUSH
LD r2,r0,#W_MP_OFFADJ
CALL @ir_emit
LA r1,#I_ADD
CALL @ir_op
pxf_arrow_mp_noadj:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LD r1,r0,#W_TY_ID
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LBIT
ST r0,r0,#W_LCONST
ST r0,r0,#W_RVAL
MOVI r1,2
ST r1,r0,#W_LVAL
JMP @pxf_loop
pxf_arrow_mfunc:
LD r1,r0,#W_ETYPE
ST r1,r0,#W_MF_MTYPE
LD r1,r0,#W_ETYPE
LD r2,r0,#W_MP_OBJCONST
CALL @mfunc_receiver_check
CALL @emit_mfunc_reorder_far
CALL @emit_mfunc_obj_adjust
LD r1,r0,#W_MF_MTYPE
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LBIT
ST r0,r0,#W_LCONST
ST r0,r0,#W_LVAL
ST r0,r0,#W_RVAL
JMP @pxf_loop
pxf_arrow_meth:
CALL @pxf_meth_ptr
CMP r1,r0
JMP[NE] @pxf_loop
LD r1,r0,#W_TY_TMP
CALL @p_member_lookup
ST r2,r0,#W_TY_ID
ST r1,r0,#W_TB
LD r3,r0,#W_MEMBIT
LA r4,0x40000000
CMP r3,r4
JMP[EQ] @pxf_arrow_static
LA r1,#I_PUSH
LD r2,r0,#W_TB
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LD r1,r0,#W_MEMBIT
ST r1,r0,#W_LBIT
LD r1,r0,#W_MT_RCCONST
ST r1,r0,#W_LCONST
LD r1,r0,#W_MS_MCONST
CMP r1,r0
JMP[EQ] @pxf_arrow_mc_done
MOVI r1,1
ST r1,r0,#W_LCONST
pxf_arrow_mc_done:
LD r1,r0,#W_TY_ID
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_RVAL
MOVI r1,2
ST r1,r0,#W_LVAL
CALL @deref_ref_lvalue
JMP @pxf_loop
pxf_arrow_static:
LA r1,#I_POP
CALL @ir_op
LA r1,#I_POP
CALL @ir_op
LD r1,r0,#W_TB
CALL @px_addr_g
ST r0,r0,#W_LBIT
LD r1,r0,#W_MS_MCONST
ST r1,r0,#W_LCONST
LD r1,r0,#W_TY_ID
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_RVAL
MOVI r1,1
ST r1,r0,#W_LVAL
JMP @pxf_loop
pxf_inc:
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pxf_inc_orig
; class operand: member operator() call
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pxf_inc_ptr
CALL @pxf_call_class
JMP @pxf_loop
pxf_inc_ptr:
; call through a function-pointer expression
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[EQ] @pxf_mfunc_call
LD r1,r0,#W_ETYPE
CALL @ty_is_funcptr
CMP r1,r0
JMP[EQ] @pxf_badcall
LD r1,r0,#W_ETYPE
CALL @ty_funcptr_ret
ST r1,r0,#W_FPRET
LD r1,r0,#W_ETYPE
CALL @ty_base
ST r1,r0,#W_CALLFTYPE
ST r0,r0,#W_CALLSYM
ST r0,r0,#W_CMF_FLAG
ST r0,r0,#W_CMF_VOFF
LA r1,#I_LLTRUNC
MOVI r2,0
CALL @ir_emit
CALL @p_adv
ST r0,r0,#W_ARGIDX
ST r0,r14,0
ADD r14,r14,r13
JMP @pxf_call_after_setup
pxf_mfunc_call:
LD r1,r0,#W_ETYPE
CALL @ty_count
ST r1,r0,#W_CALLFTYPE
ST r0,r0,#W_CALLSYM
LD r1,r0,#W_CALLFTYPE
CALL @ty_base
ST r1,r0,#W_FPRET
MOVI r1,1
ST r1,r0,#W_CMF_FLAG
LD r1,r0,#W_ETYPE
CALL @ty_base
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @pxf_mfunc_no_voff
LD r2,r1,1
ST r2,r0,#W_CMF_VOFF
JMP @pxf_mfunc_voff_done
pxf_mfunc_no_voff:
ST r0,r0,#W_CMF_VOFF
pxf_mfunc_voff_done:
CALL @p_adv
ST r0,r0,#W_ARGIDX
MOVI r1,2
ST r1,r14,0
ADD r14,r14,r13
pxf_call_after_setup:
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pxf_call_done
pxf_call_args:
CALL @px_call_push
CALL @call_arg_expected
CALL @expect_set
CALL @p_assign
CALL @expect_leave
CALL @px_call_pop
CALL @p_emit_rv
CALL @px_arg_cast
CALL @px_builtin_ptr_arg
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_LL
MOVI r3,1
CMP r1,r2
JMP[EQ] @pxf_w2
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxf_w2
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[NE] @pxf_w1
pxf_w2:
MOVI r3,2
pxf_w1:
ADDI r1,r14,-1
LD r2,r1,0
ADD r2,r2,r3
ST r2,r1,0
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pxf_call_args
pxf_call_done:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
ADDI r3,r14,-1
LD r2,r3,0
LD r1,r0,#W_CMF_FLAG
CMP r1,r0
JMP[EQ] @pxf_call_callb
; member function pointer call: argwords include hidden this pair;
; pack (vptr_off << 16) | (argwords << 8)
SHL r2,r2,8
LD r3,r0,#W_CMF_VOFF
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_MCALL
CALL @ir_emit
JMP @pxf_call_emitted
pxf_call_callb:
LA r1,#I_CALLB
CALL @ir_emit
pxf_call_emitted:
ADDI r14,r14,-1
LD r1,r0,#W_FPRET
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
JMP @pxf_loop
pxf_badcall:
MOVI r1,8
CALL @p_err
pxf_inc_orig:
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @pxf_done
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pxf_done
LD r1,r0,#W_TKA+1
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pxf_go
MOVI r2,#P_DEC
CMP r1,r2
JMP[NE] @pxf_done
pxf_go:
LD r1,r0,#W_TKA+1
ST r1,r0,#W_TY_RET
; class lvalue: overloaded postfix operator++(int) / operator--(int)
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pxf_scalar
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @pxf_post_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pxf_post_pair:
MOVI r1,#T_INT
ST r1,r0,#W_ASG_ARG
; jointly rank member and free postfix operators
MOVI r1,1
ST r1,r0,#W_OVL_CTX
ST r0,r0,#W_OPJ_MEM
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[NE] @pxf_post_dec
MOVI r1,#OP_INC
JMP @pxf_post_opgo
pxf_post_dec:
MOVI r1,#OP_DEC
pxf_post_opgo:
CALL @op_token_set
LA r3,#NCC_OPQSAVE
LD r2,r3,4
LA r3,#W_TKA
ST r2,r3,4
LD r4,r0,#W_LCONST
ST r4,r0,#W_MT_RCCONST
LD r1,r0,#W_LTYPE
ST r1,r0,#W_MT_LOOKUP
MOVI r2,1
LA r3,#W_ASG_ARG
CALL @op_lookup_method
CMP r1,r0
JMP[EQ] @pxf_post_free
; capture selected member operator before probing free candidates
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_OPJ_SYM
LD r1,r0,#W_MT_RET
ST r1,r0,#W_OPJ_RET
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_OPJ_MCLS
LD r1,r0,#W_MLT_TIE
ST r1,r0,#W_OPJ_MTIE
; member score: implicit object conversion plus dummy int parameter
LD r1,r0,#W_OPJ_MCLS
LD r2,r0,#W_LTYPE
CMP r1,r2
MOVI r1,100
MOVI[NE] r1,50
ST r1,r0,#W_OPJ_MSCORE
ST r1,r0,#W_OPJ_M0
LD r1,r0,#W_OPJ_SYM
CALL @sym_entry
LD r1,r1,#SY_ARG
LD r1,r1,3
MOVI r2,#T_INT
CALL @ty_match_score
CMPS r1,r0
JMP[GE] @pxf_post_mscore_ok
MOVI r1,0
pxf_post_mscore_ok:
ST r1,r0,#W_OPJ_M1
LD r2,r0,#W_OPJ_MSCORE
ADD r2,r2,r1
ST r2,r0,#W_OPJ_MSCORE
MOVI r1,1
ST r1,r0,#W_OPJ_MEM
JMP @pxf_post_free
pxf_post_member_emit:
LD r1,r0,#W_OPJ_SYM
ST r1,r0,#W_MT_SYM
LD r1,r0,#W_OPJ_RET
ST r1,r0,#W_MT_RET
LD r1,r0,#W_LTYPE
ST r1,r0,#W_MT_LOOKUP
LD r1,r0,#W_OPJ_MCLS
ST r1,r0,#W_MT_SCAN
ST r0,r0,#W_OVL_CTX
CALL @emit_method_this_adjust
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r2,3
SHL r2,r2,16
LD r3,r0,#W_MT_SYM
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LD r1,r0,#W_MT_RET
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
CALL @p_adv
JMP @pxf_loop
pxf_post_free:
; W_TKA is already the synthetic OP_INC/OP_DEC token and the LHS value is
; already a widened reference pair on the eval stack.
ST r0,r0,#W_ARG_RVAL
LA r3,#NCC_FOPARG
LD r1,r0,#W_LTYPE
ST r1,r3,0
MOVI r1,#T_INT
ST r1,r3,1
LA r1,#W_TKA
MOVI r2,2
LA r3,#NCC_FOPARG
CALL @sym_call_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pxf_post_restore_bad
LA r3,#NCC_FOPARG
ST r1,r3,2
LD r2,r0,#W_FNC_BEST
ST r2,r0,#W_OPJ_FSCORE
LD r2,r0,#W_FNC_TIE
ST r2,r0,#W_OPJ_FTIE
LD r2,r0,#W_FNC_S0
ST r2,r0,#W_OPJ_F0
LD r2,r0,#W_FNC_S1
ST r2,r0,#W_OPJ_F1
CALL @sym_entry
LD r1,r1,#SY_TYPE
LA r3,#NCC_FOPARG
ST r1,r3,3
; validate (Class&, int) parameters, allowing derived-to-base first refs
LA r3,#NCC_FOPARG
LD r1,r3,2
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r2,1
LA r3,#NCC_FOPARG
ST r1,r3,4
LD r2,r0,#W_LTYPE
CALL @op_free_arg_conv
MOVI r2,2
CMP r1,r2
JMP[NE] @pxf_post_restore_bad
LA r3,#NCC_FOPARG
LD r1,r3,2
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r2,3
MOVI r2,#T_INT
CALL @op_free_arg_kind
MOVI r2,1
CMP r1,r2
JMP[NE] @pxf_post_restore_bad
LA r4,#NCC_FOPARG
LD r1,r4,4
LD r2,r0,#W_LTYPE
CALL @base_conv_offset
LA r4,#NCC_FOPARG
ST r1,r4,12
; restore token, then choose between member and free candidates by score
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_OPJ_MEM
CMP r1,r0
JMP[EQ] @pxf_post_choose_free
LD r1,r0,#W_OPJ_M0
LD r2,r0,#W_OPJ_F0
LD r3,r0,#W_OPJ_M1
LD r4,r0,#W_OPJ_F1
CALL @op_partial_pick
CMP r1,r13
JMP[EQ] @pxf_post_choose_member
MOVI r2,2
CMP r1,r2
JMP[EQ] @pxf_post_choose_free
; ambiguous member/free partial order
MOVI r1,97
CALL @p_err
ST r0,r0,#W_OPJ_MTIE
JMP @pxf_post_choose_member
pxf_post_choose_free:
LD r1,r0,#W_OPJ_FTIE
CMP r1,r0
JMP[EQ] @pxf_post_free_emit
MOVI r1,97
CALL @p_err
pxf_post_free_emit:
ST r0,r0,#W_OVL_CTX
LA r4,#NCC_FOPARG
LD r1,r4,12
CALL @emit_pair_add_offset
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r2,3
SHL r2,r2,16
LA r3,#NCC_FOPARG
LD r3,r3,2
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r3,#NCC_FOPARG
LD r1,r3,3
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
CALL @p_adv
JMP @pxf_loop
pxf_post_choose_member:
LD r1,r0,#W_OPJ_MTIE
CMP r1,r0
JMP[EQ] @pxf_post_member_emit
MOVI r1,97
CALL @p_err
JMP @pxf_post_member_emit
pxf_post_restore_bad:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_OPJ_MEM
CMP r1,r0
JMP[NE] @pxf_post_choose_member
MOVI r1,69
CALL @p_err
pxf_scalar:
LD r1,r0,#W_LCONST
CMP r1,r0
JMP[EQ] @pxf_scalar_ok
MOVI r1,11
CALL @p_err
pxf_scalar_ok:
LD r1,r0,#W_LTYPE
ST r1,r0,#W_TY_ID
CALL @px_inc_step
ST r1,r0,#W_TY_COUNT
ST r1,r0,#W_INCSTEP
ADD r2,r1,r0
LD r4,r0,#W_LVAL
MOVI r5,2
CMP r4,r5
JMP[EQ] @pxf_dup2
LA r1,#I_DUP
CALL @ir_op
JMP @pxf_dup_done
pxf_dup2:
LA r1,#I_DUP2
CALL @ir_op
pxf_dup_done:
LD r1,r0,#W_TY_ID
CALL @px_emit_load
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pxf_ll
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxf_ll
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pxf_dbl
LA r1,#I_PUSH
LD r2,r0,#W_TY_COUNT
CALL @ir_emit
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pxf_add
LA r1,#I_SUB
JMP @pxf_op
pxf_add:
LA r1,#I_ADD
pxf_op:
CALL @ir_op
LD r1,r0,#W_TY_ID
MOVI r2,1
LD r3,r0,#W_LVAL
CALL @px_emit_store
; recover the old value from new
LA r1,#I_PUSH
LD r2,r0,#W_INCSTEP
CALL @ir_emit
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pxf_old
LA r1,#I_ADD
CALL @ir_op
JMP @pxf_old_done
pxf_old:
LA r1,#I_SUB
CALL @ir_op
pxf_old_done:
LD r1,r0,#W_TY_ID
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pxf_loop
pxf_dbl:
; the lvalue address was loaded before the type dispatch; stack is
; [addr, hi, lo].  Add/sub 1.0 in place, store, then recover the old pair.
LA r1,#I_PUSH
MOVI r2,1
CALL @ir_emit
LA r1,#I_I2D
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pxf_dbl_add
LA r1,#I_DSUB
JMP @pxf_dbl_op
pxf_dbl_add:
LA r1,#I_DADD
pxf_dbl_op:
CALL @ir_op
LD r1,r0,#W_TY_ID
MOVI r2,1
LD r3,r0,#W_LVAL
CALL @px_emit_store
; old = new -/+ 1.0
LA r1,#I_PUSH
MOVI r2,1
CALL @ir_emit
LA r1,#I_I2D
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pxf_dbl_oldsub
LA r1,#I_DADD
JMP @pxf_dbl_oldop
pxf_dbl_oldsub:
LA r1,#I_DSUB
pxf_dbl_oldop:
CALL @ir_op
LD r1,r0,#W_TY_ID
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_adv
JMP @pxf_loop
pxf_ll:
LA r1,#I_PUSH
LD r2,r0,#W_TY_COUNT
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pxf_ll_add
MOVI r2,#BIN_SUB
JMP @pxf_ll_op
pxf_ll_add:
MOVI r2,#BIN_ADD
pxf_ll_op:
LA r1,#I_LLOP
CALL @ir_emit
LD r1,r0,#W_TY_ID
MOVI r2,1
LD r3,r0,#W_LVAL
CALL @px_emit_store
LA r1,#I_PUSH
LD r2,r0,#W_INCSTEP
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pxf_ll_old
MOVI r2,#BIN_ADD
JMP @pxf_ll_oldop
pxf_ll_old:
MOVI r2,#BIN_SUB
pxf_ll_oldop:
LA r1,#I_LLOP
CALL @ir_emit
JMP @pxf_old_done
pxf_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ unary
p_unary:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @pu_ptr
LD r1,r0,#W_TKA+1
MOVI r2,#KW_SIZEOF
CMP r1,r2
JMP[EQ] @pu_sizeof
MOVI r2,#KW_ALIGNOF
CMP r1,r2
JMP[EQ] @pu_alignof
MOVI r2,#KW_GENERIC
CMP r1,r2
JMP[EQ] @pu_generic
MOVI r2,#KW_STATIC_CAST
CMP r1,r2
JMP[EQ] @pu_cpp_cast
MOVI r2,#KW_REINTERPRET_CAST
CMP r1,r2
JMP[EQ] @pu_cpp_cast
MOVI r2,#KW_CONST_CAST
CMP r1,r2
JMP[EQ] @pu_cpp_cast
MOVI r2,#KW_DYNAMIC_CAST
CMP r1,r2
JMP[EQ] @pu_dynamic_cast
MOVI r2,#KW_NEW
CMP r1,r2
JMP[EQ] @pu_new
; scalar/typedef type functional cast: int(expr), unsigned long(expr), ...
LD r1,r0,#W_TKA+1
CALL @kw_is_type
CMP r1,r0
JMP[EQ] @pu_post
CALL @p_typespec
ST r1,r0,#W_FCT_TY
; brace delimiter for scalar functional casts: int{...}, double{...}
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pu_scalar_fparen
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @pu_scalar_fbrace
pu_scalar_fparen:
ST r0,r0,#W_FCT_BRACE
JMP @pu_scalar_fgo
pu_scalar_fbrace:
MOVI r1,1
ST r1,r0,#W_FCT_BRACE
pu_scalar_fgo:
CALL @p_scalar_fcast_body
CALL @p_postfix_loop
JMP @pu_done
; ---- array new/delete IR helpers -------------------------------------
; arr_temp: reserve a 4-byte frame temporary in the current function -> r1=offset
arr_temp:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LOCALB
MOVI r2,4
CALL @px_align_up
ADDI r2,r1,4
ST r2,r0,#W_LOCALB
SUB r14,r14,r13
LD r15,r14,0
RET

; arr_hdr_size: r1=element type -> r1=array cookie header bytes
; (at least 8 and a multiple of the type alignment)
arr_hdr_size:
ST r15,r14,0
ADD r14,r14,r13
CALL @ty_align
ST r1,r0,#W_ARR_TMP
MOVI r1,8
LD r2,r0,#W_ARR_TMP
CALL @px_align_up
SUB r14,r14,r13
LD r15,r14,0
RET

; art_push_imm: r1=immediate -> emit I_PUSH r1
art_push_imm:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ARR_TMP
LA r1,#I_PUSH
LD r2,r0,#W_ARR_TMP
CALL @ir_emit
SUB r14,r14,r13
LD r15,r14,0
RET

; art_ld_off: r1=frame offset -> emit load of that 32-bit temp (pushes value)
art_ld_off:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ARR_TMP
LA r1,#I_LADDR
LD r2,r0,#W_ARR_TMP
CALL @ir_emit
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
SUB r14,r14,r13
LD r15,r14,0
RET

; art_st_off: r1=frame offset -> store top eval word into temp (pops it)
art_st_off:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ARR_TMP
LA r1,#I_LADDR
LD r2,r0,#W_ARR_TMP
CALL @ir_emit
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
SUB r14,r14,r13
LD r15,r14,0
RET

; arr_emit_ctor_loop: emit for(i=0;i<n;i++) ctor(raw+hdr+i*esz)
; inputs: W_ARR_ON/W_ARR_OP temp offsets, W_ARR_HDR, W_ARR_ESZ, W_ARR_SYM
arr_emit_ctor_loop:
ST r15,r14,0
ADD r14,r14,r13
CALL @arr_temp
ST r1,r0,#W_ARR_OI
MOVI r1,0
CALL @art_push_imm
LD r1,r0,#W_ARR_OI
CALL @art_st_off
CALL @ir_here
ST r1,r0,#W_ARR_TOP
LD r1,r0,#W_ARR_OI
CALL @art_ld_off
LD r1,r0,#W_ARR_ON
CALL @art_ld_off
LA r1,#I_LT
CALL @ir_op
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_ARR_JCC
LD r1,r0,#W_ARR_OI
CALL @art_ld_off
LD r1,r0,#W_ARR_ESZ
CALL @art_push_imm
LA r1,#I_MUL
CALL @ir_op
LD r1,r0,#W_ARR_HDR
CALL @art_push_imm
LA r1,#I_ADD
CALL @ir_op
LD r1,r0,#W_ARR_OP
CALL @art_ld_off
LA r1,#I_ADD
CALL @ir_op
MOVI r1,0
CALL @art_push_imm
LA r1,#I_CALL
LD r2,r0,#W_ARR_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
LD r1,r0,#W_ARR_OI
CALL @art_ld_off
MOVI r1,1
CALL @art_push_imm
LA r1,#I_ADD
CALL @ir_op
LD r1,r0,#W_ARR_OI
CALL @art_st_off
LA r1,#I_JMP
LD r2,r0,#W_ARR_TOP
CALL @ir_emit
CALL @ir_here
ST r1,r0,#W_ARR_TOP
LD r1,r0,#W_ARR_JCC
LD r2,r0,#W_ARR_TOP
CALL @ir_patch
SUB r14,r14,r13
LD r15,r14,0
RET

; arr_emit_dtor_loop: emit do { if (!i) break; --i; dtor(raw+hdr+i*esz); } while(1)
; inputs: W_ARR_ON/W_ARR_OP temp offsets, W_ARR_HDR, W_ARR_ESZ, W_ARR_SYM
arr_emit_dtor_loop:
ST r15,r14,0
ADD r14,r14,r13
CALL @arr_temp
ST r1,r0,#W_ARR_OI
LD r1,r0,#W_ARR_ON
CALL @art_ld_off
LD r1,r0,#W_ARR_OI
CALL @art_st_off
CALL @ir_here
ST r1,r0,#W_ARR_TOP
LD r1,r0,#W_ARR_OI
CALL @art_ld_off
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_ARR_JCC
LD r1,r0,#W_ARR_OI
CALL @art_ld_off
MOVI r1,1
CALL @art_push_imm
LA r1,#I_SUB
CALL @ir_op
LD r1,r0,#W_ARR_OI
CALL @art_st_off
LD r1,r0,#W_ARR_OI
CALL @art_ld_off
LD r1,r0,#W_ARR_ESZ
CALL @art_push_imm
LA r1,#I_MUL
CALL @ir_op
; W_ARR_OP already holds the user element pointer (raw + header)
LD r1,r0,#W_ARR_OP
CALL @art_ld_off
LA r1,#I_ADD
CALL @ir_op
MOVI r1,0
CALL @art_push_imm
; virtual destructor: dispatch each element through its vtable slot
LD r1,r0,#W_ARR_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x20000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @aed_direct
LD r1,r0,#W_ARR_SYM
CALL @sym_entry
LD r1,r1,#SY_AUX
ST r1,r0,#W_VP_SLOT
LD r1,r0,#W_ARR_TY
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @aed_direct
LD r2,r1,1
ST r2,r0,#W_VP_VPTR
LA r1,#I_DUP2
CALL @ir_op
LD r1,r0,#W_VP_SLOT
LD r2,r0,#W_VP_VPTR
SHL r2,r2,16
BOOL.14 r1,r1,r2
MOVI r2,512
BOOL.14 r1,r1,r2
ST r1,r0,#W_VP_PACK
LA r1,#I_VCALL
LD r2,r0,#W_VP_PACK
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
; discard the duplicated element address pair left underneath
LA r1,#I_POP
CALL @ir_op
LA r1,#I_POP
CALL @ir_op
JMP @aed_next
aed_direct:
LA r1,#I_CALL
LD r2,r0,#W_ARR_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
aed_next:
LA r1,#I_JMP
LD r2,r0,#W_ARR_TOP
CALL @ir_emit
CALL @ir_here
ST r1,r0,#W_ARR_TMP2
LD r1,r0,#W_ARR_JCC
LD r2,r0,#W_ARR_TMP2
CALL @ir_patch
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- global/static object construction and destruction IR helpers ----
; gdst_register: r1=object base/slot, r2=dtor symbol (0 implicit),
;                r3=guard address (0 none), r4=element count,
;                r5=element size, r6=mode (0 fixed base,1 slot explicit,
;                2 slot implicit), r7=class type
gdst_register:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_GDST_R1
ST r2,r0,#W_GDST_R2
ST r3,r0,#W_GDST_R3
ST r4,r0,#W_GDST_R4
ST r5,r0,#W_GDST_R5
ST r6,r0,#W_GDST_R6
ST r7,r0,#W_GDST_R7
LD r1,r0,#W_GDST_N
MOVI r2,#NCC_GDSTMAX
CMP r1,r2
JMP[GE] @gdr_d
SHL r2,r1,2
SHL r3,r1,1
ADD r2,r2,r3
ADD r2,r2,r1
LA r3,#NCC_GDST
ADD r3,r3,r2
LD r1,r0,#W_GDST_R1
ST r1,r3,0
LD r1,r0,#W_GDST_R2
ST r1,r3,1
LD r1,r0,#W_GDST_R3
ST r1,r3,2
LD r1,r0,#W_GDST_R4
ST r1,r3,3
LD r1,r0,#W_GDST_R5
ST r1,r3,4
LD r1,r0,#W_GDST_R6
ST r1,r3,5
LD r1,r0,#W_GDST_R7
ST r1,r3,6
LD r1,r0,#W_GDST_N
ADD r1,r1,r13
ST r1,r0,#W_GDST_N
gdr_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; guard_alloc: reserve one 4-byte local-static guard in C globals and record
; it in NCC_GUARDS so the compiler tail zeroes it before main -> r1=address
guard_alloc:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GLOBP
MOVI r2,4
CALL @px_align_up
ST r1,r0,#W_GUARD_TMP
ADDI r2,r1,4
ST r2,r0,#W_GLOBP
LD r2,r0,#W_GUARD_N
MOVI r3,#NCC_GUARDMAX
CMP r2,r3
JMP[GE] @gda_d
LA r3,#NCC_GUARDS
ADD r3,r3,r2
LD r4,r0,#W_GUARD_TMP
ST r4,r3,0
ADD r2,r2,r13
ST r2,r0,#W_GUARD_N
gda_d:
LD r1,r0,#W_GUARD_TMP
SUB r14,r14,r13
LD r15,r14,0
RET

; gctor_emit_call: r1=object byte address, r2=ctor/dtor symbol -> emit this
; pair + call + pop of the always-pushed result word
gctor_emit_call:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_GDST_T1
ST r2,r0,#W_GDST_T2
LD r1,r0,#W_GDST_T1
CALL @px_addr_g
MOVI r1,0
CALL @art_push_imm
LA r1,#I_CALL
LD r2,r0,#W_GDST_T2
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
SUB r14,r14,r13
LD r15,r14,0
RET

; gobj_reg_for_type: r1=base byte addr, r2=type, r3=guard addr (0 none)
; registers a destructor entry when the element type is a struct with a dtor.
gobj_reg_for_type:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_GCTOR_BASE
ST r2,r0,#W_GCTOR_TY
ST r3,r0,#W_GCTOR_GUARD
LD r1,r0,#W_GCTOR_TY
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @grf_scalar
LD r1,r0,#W_GCTOR_TY
CALL @ty_count
ST r1,r0,#W_GARR_N
LD r1,r0,#W_GCTOR_TY
CALL @ty_base
ST r1,r0,#W_GARR_TY
JMP @grf_elem
grf_scalar:
MOVI r1,1
ST r1,r0,#W_GARR_N
LD r1,r0,#W_GCTOR_TY
ST r1,r0,#W_GARR_TY
grf_elem:
LD r1,r0,#W_GARR_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @grf_d
LD r1,r0,#W_GARR_TY
CALL @ty_size
ST r1,r0,#W_GARR_ESZ
LD r1,r0,#W_GARR_TY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
ST r1,r0,#W_GARR_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @grf_implicit
LD r1,r0,#W_GCTOR_BASE
LD r2,r0,#W_GARR_SYM
LD r3,r0,#W_GCTOR_GUARD
LD r4,r0,#W_GARR_N
LD r5,r0,#W_GARR_ESZ
MOVI r6,0
MOVI r7,0
CALL @gdst_register
JMP @grf_d
grf_implicit:
; no user destructor: register member destructors per element
LD r1,r0,#W_GCTOR_BASE
ST r1,r0,#W_GRF_BASE
LD r1,r0,#W_GARR_TY
ST r1,r0,#W_GRF_TY
LD r1,r0,#W_GCTOR_GUARD
ST r1,r0,#W_GRF_GUARD
LD r1,r0,#W_GARR_N
ST r1,r0,#W_GRF_CNT
LD r1,r0,#W_GARR_ESZ
ST r1,r0,#W_GRF_ESZ
ST r0,r0,#W_GRF_I
grfi_l:
LD r1,r0,#W_GRF_I
LD r2,r0,#W_GRF_CNT
CMP r1,r2
JMP[GE] @grf_d
LD r2,r0,#W_GRF_ESZ
MUL r2,r1,r2
LD r3,r0,#W_GRF_BASE
ADD r2,r2,r3
ADD r1,r2,r0
LD r2,r0,#W_GRF_TY
LD r3,r0,#W_GRF_GUARD
CALL @global_append_class_dtors
LD r1,r0,#W_GRF_I
ADD r1,r1,r13
ST r1,r0,#W_GRF_I
JMP @grfi_l
grf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; gobj_construct: r1=base byte addr, r2=type, r3=guard addr (0=global object)
; zero-inits guarded local statics, runs unrolled default constructors and
; records destructor registration for globals/statics arrays and scalars.
gobj_construct:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_GCTOR_BASE
ST r2,r0,#W_GCTOR_TY
ST r3,r0,#W_GCTOR_GUARD
; unwrap array element type
LD r1,r0,#W_GCTOR_TY
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @goc_scalar
LD r1,r0,#W_GCTOR_TY
CALL @ty_count
ST r1,r0,#W_GARR_N
LD r1,r0,#W_GCTOR_TY
CALL @ty_base
ST r1,r0,#W_GARR_TY
JMP @goc_elem
goc_scalar:
MOVI r1,1
ST r1,r0,#W_GARR_N
LD r1,r0,#W_GCTOR_TY
ST r1,r0,#W_GARR_TY
goc_elem:
LD r1,r0,#W_GARR_TY
CALL @check_not_abstract
LD r1,r0,#W_GARR_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @goc_d
; default ctor lookup (arity 0) and dtor lookup
LD r1,r0,#W_GARR_TY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
ST r1,r0,#W_GARR_SYM
LD r1,r0,#W_GARR_TY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
ST r1,r0,#W_GARR_DTOR
LD r1,r0,#W_GARR_TY
CALL @ty_has_implicit_init
ST r1,r0,#W_GARR_DEF
; neither ctor nor dtor nor default member init: POD struct, nothing to do
LD r1,r0,#W_GARR_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @goc_dynamic
LD r1,r0,#W_GARR_DTOR
CMP r1,r2
JMP[NE] @goc_dynamic
LD r1,r0,#W_GARR_DEF
CMP r1,r0
JMP[EQ] @goc_d
goc_dynamic:
LD r1,r0,#W_GARR_TY
CALL @ty_size
ST r1,r0,#W_GARR_ESZ
; guarded local static: skip if already constructed; zero once before ctor
LD r1,r0,#W_GCTOR_GUARD
CMP r1,r0
JMP[EQ] @goc_noguard
CALL @px_addr_g
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_JNZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_GARR_L1
LD r1,r0,#W_GCTOR_TY
CALL @ty_size
ST r1,r0,#W_GARR_Z
MOVI r1,1
LD r2,r0,#W_GCTOR_BASE
LD r3,r0,#W_GARR_Z
CALL @p_zero_range
JMP @goc_ready
goc_noguard:
MOVI r2,0
ST r2,r0,#W_GARR_L1
goc_ready:
; unrolled default ctor calls
LD r1,r0,#W_GARR_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @goc_defmem
MOVI r1,0
ST r1,r0,#W_GCTOR_J
goc_cl:
LD r1,r0,#W_GCTOR_J
LD r2,r0,#W_GARR_N
CMP r1,r2
JMP[GE] @goc_after_calls
LD r2,r0,#W_GARR_ESZ
MUL r2,r1,r2
LD r3,r0,#W_GCTOR_BASE
ADD r2,r2,r3
ST r2,r0,#W_GARR_A
ADD r1,r2,r0
LD r2,r0,#W_GARR_SYM
CALL @gctor_emit_call
LD r1,r0,#W_GCTOR_J
ADD r1,r1,r13
ST r1,r0,#W_GCTOR_J
JMP @goc_cl
goc_defmem:
; no user default ctor: apply default member initializers per element
LD r1,r0,#W_GARR_DEF
CMP r1,r0
JMP[EQ] @goc_after_calls
MOVI r1,0
ST r1,r0,#W_GCTOR_J
goc_dl:
LD r1,r0,#W_GCTOR_J
LD r2,r0,#W_GARR_N
CMP r1,r2
JMP[GE] @goc_after_calls
LD r2,r0,#W_GARR_ESZ
MUL r2,r1,r2
ST r2,r0,#W_GARR_A
MOVI r1,1
LD r2,r0,#W_GCTOR_BASE
LD r3,r0,#W_GARR_TY
LD r4,r0,#W_GARR_A
CALL @emit_implicit_construct_direct
LD r1,r0,#W_GCTOR_J
ADD r1,r1,r13
ST r1,r0,#W_GCTOR_J
JMP @goc_dl
goc_after_calls:
; mark local static constructed and patch the skip
LD r1,r0,#W_GCTOR_GUARD
CMP r1,r0
JMP[EQ] @goc_reg
CALL @px_addr_g
MOVI r1,1
CALL @art_push_imm
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
CALL @ir_here
ST r1,r0,#W_GARR_L2
LD r1,r0,#W_GARR_L1
LD r2,r0,#W_GARR_L2
CALL @ir_patch
goc_reg:
LD r1,r0,#W_GCTOR_BASE
LD r2,r0,#W_GCTOR_TY
LD r3,r0,#W_GCTOR_GUARD
CALL @gobj_reg_for_type
goc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; gdst_emit_teardown: emit reverse-order global/static destructor calls
gdst_emit_teardown:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GDST_N
ST r1,r0,#W_GDST_I
gdt_l:
LD r1,r0,#W_GDST_I
CMP r1,r0
JMP[EQ] @gdt_d
SUB r1,r1,r13
ST r1,r0,#W_GDST_I
SHL r2,r1,2
SHL r4,r1,1
ADD r2,r2,r4
ADD r2,r2,r1
LA r3,#NCC_GDST
ADD r3,r3,r2
LD r2,r3,0
ST r2,r0,#W_GDST_ADDR
LD r2,r3,1
ST r2,r0,#W_GDST_SYM
LD r2,r3,2
ST r2,r0,#W_GDST_GUARD
LD r2,r3,3
ST r2,r0,#W_GDST_COUNT
LD r2,r3,4
ST r2,r0,#W_GDST_ESZ
LD r2,r3,5
ST r2,r0,#W_GDST_MODE
LD r2,r3,6
ST r2,r0,#W_GDST_TYPE
LD r1,r0,#W_GDST_GUARD
CMP r1,r0
JMP[EQ] @gdt_noguard
CALL @px_addr_g
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_GDST_L1
JMP @gdt_guard_ok
gdt_noguard:
MOVI r2,0
ST r2,r0,#W_GDST_L1
gdt_guard_ok:
LD r1,r0,#W_GDST_MODE
CMP r1,r0
JMP[NE] @gdt_slot
LD r1,r0,#W_GDST_COUNT
ST r1,r0,#W_GDST_J
gdt_elem:
LD r1,r0,#W_GDST_J
CMP r1,r0
JMP[EQ] @gdt_elems_done
SUB r1,r1,r13
ST r1,r0,#W_GDST_J
LD r2,r0,#W_GDST_ESZ
MUL r2,r1,r2
LD r3,r0,#W_GDST_ADDR
ADD r2,r2,r3
ST r2,r0,#W_GDST_A
ADD r1,r2,r0
LD r2,r0,#W_GDST_SYM
CALL @gctor_emit_call
JMP @gdt_elem
gdt_slot:
LD r1,r0,#W_GDST_MODE
MOVI r2,1
CMP r1,r2
JMP[EQ] @gdt_slot_explicit
; mode 2: implicit destructor through global pointer slot (DI mode 5)
LD r1,r0,#W_DI_ACTIVE
ST r1,r0,#W_GDST_DIA
LD r1,r0,#W_DI_MODE
ST r1,r0,#W_GDST_DIM
LD r1,r0,#W_DI_ADDR
ST r1,r0,#W_GDST_DID
MOVI r1,1
ST r1,r0,#W_DI_ACTIVE
MOVI r1,5
ST r1,r0,#W_DI_MODE
LD r1,r0,#W_GDST_ADDR
ST r1,r0,#W_DI_ADDR
MOVI r1,0
LD r2,r0,#W_GDST_TYPE
CALL @emit_dtors_at_this
LD r1,r0,#W_GDST_DIA
ST r1,r0,#W_DI_ACTIVE
LD r1,r0,#W_GDST_DIM
ST r1,r0,#W_DI_MODE
LD r1,r0,#W_GDST_DID
ST r1,r0,#W_DI_ADDR
JMP @gdt_elems_done
gdt_slot_explicit:
; mode 1: load object pointer from global slot, call explicit destructor
LD r1,r0,#W_GDST_ADDR
CALL @px_addr_g
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_CALL
LD r2,r0,#W_GDST_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
gdt_elems_done:
LD r1,r0,#W_GDST_L1
CMP r1,r0
JMP[EQ] @gdt_l
CALL @ir_here
ST r1,r0,#W_GDST_L2
LD r1,r0,#W_GDST_L1
LD r2,r0,#W_GDST_L2
CALL @ir_patch
JMP @gdt_l
gdt_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; gd_zero_guards: emit zero stores for all local-static guard words
gd_zero_guards:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GUARD_N
ST r1,r0,#W_GDST_I
gzg_l:
LD r1,r0,#W_GDST_I
CMP r1,r0
JMP[EQ] @gzg_d
SUB r1,r1,r13
ST r1,r0,#W_GDST_I
LA r3,#NCC_GUARDS
ADD r3,r3,r1
LD r1,r3,0
CALL @px_addr_g
MOVI r1,0
CALL @art_push_imm
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
JMP @gzg_l
gzg_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- typed constructor overload resolution --------------------------
; ty_match_score: r1=arg type, r2=param type -> r1=score (higher is
; better: 100 exact, 50 same-ABI family conversion, 45 scalar promotion,
; 40 scalar standard conversion, 35 scalar narrowing conversion, -1
; incompatible).  No conversion IR is emitted here.
ty_match_score:
ST r15,r14,0
ADD r14,r14,r13
; recorded-argument arrays carry bits: 30 present, 31 rvalue, 29 const-lvalue
LA r3,0x40000000
BOOL.8 r4,r1,r3
CMP r4,r0
JMP[EQ] @tms_plain_arg
LA r3,0x20000000
BOOL.8 r4,r1,r3
CMP r4,r0
JMP[EQ] @tms_enc_noconst
MOVI r4,1
JMP @tms_const_set
tms_enc_noconst:
MOVI r4,0
tms_const_set:
ST r4,r0,#W_TMS_CONST
LA r3,0x80000000
BOOL.8 r4,r1,r3
CMP r4,r0
JMP[EQ] @tms_enc_lval
MOVI r4,1
JMP @tms_cat_set
tms_enc_lval:
MOVI r4,0
JMP @tms_cat_set
tms_plain_arg:
ST r0,r0,#W_TMS_CONST
LD r4,r0,#W_ARG_RVAL
tms_cat_set:
ST r4,r0,#W_CTL_ARGCAT
LA r3,0x1FFFFFFF
BOOL.8 r1,r1,r3
ST r1,r0,#W_CTL_ARG
ST r2,r0,#W_CTL_PAR
ST r0,r0,#W_CTL_RBON
ST r0,r0,#W_TMS_REFQ
CMP r1,r2
JMP[EQ] @tms_exact
tms_notexact:
; member-function-pointer signatures: exact structural match ranks exact,
; mismatched constness or signature is not viable
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[NE] @tms_mf_done
LD r1,r0,#W_CTL_PAR
CALL @ty_kind
MOVI r2,#TY_MFUNC
CMP r1,r2
JMP[NE] @tms_mf_done
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_PAR
CALL @ty_mfunc_same
CMP r1,r0
JMP[EQ] @tms_mf_fail
JMP @tms_exact_score
tms_mf_fail:
JMP @tms_fail
tms_mf_done:
; regular/nested function pointers: exact signature and depth match ranks
; exact, mismatch fails; non-chain pointer conversions use the normal path
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_PAR
CALL @ty_fp_chain_cmp
MOVI r2,2
CMP r1,r2
JMP[EQ] @tms_fp_done
CMP r1,r0
JMP[EQ] @tms_fp_fail
JMP @tms_exact_score
tms_fp_fail:
JMP @tms_fail
tms_fp_done:
LD r1,r0,#W_CTL_PAR
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tms_notref
; classify reference parameter: rvalue ref vs const/non-const lvalue ref
LD r1,r0,#W_CTL_PAR
CALL @ty_is_rref
ST r1,r0,#W_CTL_PRR
CMP r1,r0
JMP[NE] @tms_ref_rref
LD r1,r0,#W_CTL_PAR
CALL @ty_is_cref
CMP r1,r0
JMP[NE] @tms_ref_lval
; non-const lvalue reference requires a non-const lvalue with no temporary
LD r1,r0,#W_CTL_ARGCAT
CMP r1,r0
JMP[NE] @tms_fail
LD r1,r0,#W_TMS_CONST
CMP r1,r0
JMP[NE] @tms_fail
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tms_lref_valarg
LD r1,r0,#W_CTL_ARG
CALL @ty_is_rref
CMP r1,r0
JMP[NE] @tms_fail
LD r1,r0,#W_CTL_ARG
CALL @ty_is_cref
CMP r1,r0
JMP[NE] @tms_fail
JMP @tms_ref_lval
tms_lref_valarg:
; lvalue value argument: same base or derived-to-base only
LD r1,r0,#W_CTL_PAR
CALL @ty_base
ST r1,r0,#W_CTL_TMP
LD r2,r0,#W_CTL_ARG
CMP r1,r2
JMP[EQ] @tms_exact
; structurally matching function-pointer chains bind directly
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_TMP
CALL @ty_fp_chain_cmp
MOVI r2,1
CMP r1,r2
JMP[EQ] @tms_exact
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tms_fail
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_TMP
CALL @class_derives_from
CMP r1,r0
JMP[NE] @tms_conv50
JMP @tms_fail
tms_ref_rref:
; rvalue reference parameters require an rvalue operand unless the argument
; is already an exact rvalue-reference type (handled above)
MOVI r2,1
ST r2,r0,#W_CTL_RBON
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @tms_fail
LD r1,r0,#W_CTL_ARGCAT
CMP r1,r0
JMP[NE] @tms_ref_lval
; an lvalue still binds an rvalue reference after a scalar/pointer standard
; conversion produces a converted prvalue; same-type lvalues and class
; lvalues cannot bind directly
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
CALL @kind_is_arith
CMP r1,r0
JMP[NE] @tms_rlv_cvt
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @tms_fail
tms_rlv_cvt:
LD r1,r0,#W_CTL_PAR
CALL @ty_base
LD r2,r0,#W_CTL_ARG
CMP r1,r2
JMP[EQ] @tms_fail
tms_ref_lval:
; reference parameter: require the argument to be the same object type
LD r1,r0,#W_CTL_PAR
CALL @ty_base
ST r1,r0,#W_CTL_TMP
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_TMP
CMP r1,r2
JMP[EQ] @tms_exact
CALL @ty_fp_chain_cmp
MOVI r2,1
CMP r1,r2
JMP[EQ] @tms_exact
; derived class object to base reference conversion
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tms_ref_argref
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_TMP
CALL @class_derives_from
CMP r1,r0
JMP[NE] @tms_conv50
JMP @tms_ref_conv
tms_ref_argref:
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tms_ref_scalar
LD r1,r0,#W_CTL_ARG
CALL @ty_is_rref
CMP r1,r0
JMP[NE] @tms_one
LD r1,r0,#W_CTL_ARG
CALL @ty_base
LD r2,r0,#W_CTL_TMP
CMP r1,r2
JMP[EQ] @tms_exact
; derived reference argument to base reference parameter
LD r1,r0,#W_CTL_ARG
CALL @ty_base
LD r2,r0,#W_CTL_TMP
CALL @class_derives_from
CMP r1,r0
JMP[NE] @tms_conv50
JMP @tms_fail
; scalar/pointer reference parameter: rank the same standard conversion as a
; by-value parameter against the referenced base type
tms_ref_scalar:
LD r1,r0,#W_CTL_TMP
CALL @ty_kind
CALL @kind_is_arith
CMP r1,r0
JMP[NE] @tms_ref_scalar_go
LD r1,r0,#W_CTL_TMP
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @tms_ref_conv
tms_ref_scalar_go:
LD r1,r0,#W_CTL_TMP
ST r1,r0,#W_CTL_PAR
JMP @tms_notref
; class-reference parameter accepting a converted temporary (conversion
; operator for class arguments or conversion constructor for scalar args)
tms_ref_conv:
; non-const lvalue references cannot bind converted temporaries
LD r1,r0,#W_CTL_PAR
CALL @ty_ref_temp_ok
CMP r1,r0
JMP[EQ] @tms_fail
; only one user-defined conversion per implicit conversion sequence
LD r1,r0,#W_CCQ_DEPTH
CMP r1,r0
JMP[NE] @tms_fail
LD r1,r0,#W_CTL_TMP
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tms_ref_conv_cls
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @tms_fail
tms_ref_conv_cls:
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tms_ref_conv_ctor
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_TMP
LD r3,r0,#W_TMS_CONST
CALL @ty_convop_score
CMPS r1,r0
JMP[GE] @tms_d
JMP @tms_fail
tms_ref_conv_ctor:
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_TMP
CALL @ty_convctor_score
CMPS r1,r0
JMP[GE] @tms_d
JMP @tms_fail
tms_notref:
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
ST r1,r0,#W_CTL_AK
LD r1,r0,#W_CTL_PAR
CALL @ty_kind
ST r1,r0,#W_CTL_PK
; one-word integer family conversions (same/narrowing rank)
LD r1,r0,#W_CTL_PK
MOVI r2,#TY_INT
CMP r1,r2
JMP[NE] @tms_pk_notint
LD r1,r0,#W_CTL_AK
MOVI r2,#TY_INT
CMP r1,r2
JMP[NE] @tms_pk_notint
LD r1,r0,#W_CTL_ARG
CALL @ty_size
ST r1,r0,#W_CTL_TMP
MOVI r2,4
CMPS r1,r2
JMP[GT] @tms_pk_notint
LD r1,r0,#W_CTL_PAR
CALL @ty_size
MOVI r2,4
CMPS r1,r2
JMP[GT] @tms_pk_notint
LD r2,r0,#W_CTL_TMP
CMPS r1,r2
JMP[LT] @tms_conv35
JMP @tms_conv50
tms_pk_notint:
; pointer to pointer (same 64-bit pair ABI)
LD r1,r0,#W_CTL_PK
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @tms_pk_notptr
LD r1,r0,#W_CTL_AK
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @tms_pk_notptr
JMP @tms_conv50
tms_pk_notptr:
; 64-bit long long signedness variants (exact was handled above)
LD r1,r0,#W_CTL_PK
MOVI r2,#TY_LL
CMP r1,r2
JMP[NE] @tms_generic
LD r1,r0,#W_CTL_AK
MOVI r2,#TY_LL
CMP r1,r2
JMP[NE] @tms_generic
JMP @tms_conv50
tms_generic:
; derived class object to base class value conversion (slicing)
LD r1,r0,#W_CTL_PK
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tms_scalar_arith
LD r1,r0,#W_CTL_AK
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tms_scalar_arith
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_PAR
CALL @class_derives_from
CMP r1,r0
JMP[NE] @tms_conv50
tms_scalar_arith:
; scalar arithmetic conversions: promotions outrank standard conversions,
; narrowing falls below them
LD r1,r0,#W_CTL_PK
CALL @kind_is_arith
CMP r1,r0
JMP[EQ] @tms_try_user
LD r1,r0,#W_CTL_AK
CALL @kind_is_arith
CMP r1,r0
JMP[EQ] @tms_try_user
; floating-point promotion float -> double
LD r1,r0,#W_CTL_PK
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[NE] @tms_prom_int
LD r1,r0,#W_CTL_AK
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[EQ] @tms_conv45
tms_prom_int:
; integral promotions bool/enum -> int
LD r1,r0,#W_CTL_PK
MOVI r2,#TY_INT
CMP r1,r2
JMP[NE] @tms_narrow_chk
LD r1,r0,#W_CTL_AK
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @tms_conv45
MOVI r2,#TY_ENUM
CMP r1,r2
JMP[EQ] @tms_conv45
tms_narrow_chk:
; floating -> integer is narrowing
LD r1,r0,#W_CTL_AK
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[EQ] @tms_narrow_fi
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[NE] @tms_narrow_size
tms_narrow_fi:
LD r1,r0,#W_CTL_PK
MOVI r2,#TY_INT
CMP r1,r2
JMP[EQ] @tms_conv35
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @tms_conv35
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @tms_conv35
MOVI r2,#TY_ENUM
CMP r1,r2
JMP[EQ] @tms_conv35
tms_narrow_size:
; wider source object to smaller target object is narrowing
LD r1,r0,#W_CTL_ARG
CALL @ty_size
ST r1,r0,#W_CTL_TMP
LD r1,r0,#W_CTL_PAR
CALL @ty_size
LD r2,r0,#W_CTL_TMP
CMPS r1,r2
JMP[LT] @tms_conv35
JMP @tms_conv40
tms_try_user:
; only one user-defined conversion per implicit conversion sequence
LD r1,r0,#W_CCQ_DEPTH
CMP r1,r0
JMP[NE] @tms_fail
; class source argument: rank implicit conversion-operator sequences
LD r1,r0,#W_CTL_AK
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tms_try_ctor
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_PAR
LD r3,r0,#W_TMS_CONST
CALL @ty_convop_score
CMPS r1,r0
JMP[GE] @tms_d
tms_try_ctor:
; class target parameter: accept implicit conversion constructors with a
; constant user-conversion rank (different constructors are indistinguishable)
LD r1,r0,#W_CTL_PK
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tms_fail
LD r1,r0,#W_CTL_ARG
LD r2,r0,#W_CTL_PAR
CALL @ty_convctor_score
JMP @tms_d
tms_exact:
; exact reference matches choose non-const T& over const T& for non-const
; lvalues via a secondary preference score; primary scores stay equal so
; operator partial-order comparisons against implicit object scores hold.
ST r0,r0,#W_TMS_REFQ
LD r1,r0,#W_CTL_ARGCAT
CMP r1,r0
JMP[NE] @tms_exact_score
LD r1,r0,#W_TMS_CONST
CMP r1,r0
JMP[NE] @tms_exact_score
LD r1,r0,#W_CTL_PAR
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tms_exact_score
LD r1,r0,#W_CTL_PAR
CALL @ty_sign
MOVI r2,1
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @tms_exact_score
; const reference argument does not trigger the cv preference
LD r1,r0,#W_CTL_ARG
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tms_exact_arg_nonconst
LD r1,r0,#W_CTL_ARG
CALL @ty_sign
MOVI r2,2
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @tms_exact_score
tms_exact_arg_nonconst:
LD r1,r0,#W_CTL_PAR
CALL @ty_sign
MOVI r2,2
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @tms_exact_constlref
MOVI r1,1
ST r1,r0,#W_TMS_REFQ
JMP @tms_exact_score
tms_exact_constlref:
LA r1,0xFFFFFFFF
ST r1,r0,#W_TMS_REFQ
tms_exact_score:
MOVI r1,100
JMP @tms_d
tms_conv50:
MOVI r1,50
JMP @tms_d
tms_conv45:
MOVI r1,45
JMP @tms_d
tms_conv40:
MOVI r1,40
JMP @tms_d
tms_conv35:
MOVI r1,35
JMP @tms_d
tms_one:
MOVI r1,40
JMP @tms_d
tms_fail:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
tms_d:
; rvalue-ref binding wins ties for rvalue arguments via a one-point bonus,
; never applied to invalid matches; const/non-const lvalue tie-breaks use
; the separate W_TMS_REFQ secondary score
CMPS r1,r0
JMP[LT] @tms_d_reset
LD r2,r0,#W_CTL_RBON
CMP r2,r0
JMP[EQ] @tms_d_reset
ADDI r1,r1,1
tms_d_reset:
ST r0,r0,#W_CTL_RBON
SUB r14,r14,r13
LD r15,r14,0
RET

; kind_is_integral: r1=type kind -> 1 for integer/bool/enum kinds
kind_is_integral:
MOVI r2,#TY_INT
CMP r1,r2
JMP[EQ] @kii_y
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @kii_y
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @kii_y
MOVI r2,#TY_ENUM
CMP r1,r2
JMP[EQ] @kii_y
MOVI r1,0
RET
kii_y:
MOVI r1,1
RET

; kind_is_arith: r1=type kind -> 1 for arithmetic/bool/enum kind
kind_is_arith:
MOVI r2,#TY_INT
CMP r1,r2
JMP[EQ] @kia_y
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @kia_y
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[EQ] @kia_y
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @kia_y
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @kia_y
MOVI r2,#TY_ENUM
CMP r1,r2
JMP[EQ] @kia_y
MOVI r1,0
RET
kia_y:
MOVI r1,1
RET

; ty_convop_score: r1=source class type, r2=target parameter type -> best
; implicit conversion-operator sequence score (100 exact-result rank -> 30,
; same-ABI family -> 20, scalar standard conversion -> 10) or -1.  Read-only:
; saves/restores the parser token around synthesized cv<type> lookups.
ty_convop_score:
ST r15,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
LD r4,r0,#W_CV_RCCONST
ST r4,r14,0
ADD r14,r14,r13
ST r0,r0,#W_TMS_REFQ
; receiver constness input at -2 becomes the conversion lookup context
; (only value 1 is const; 0 non-const; 2 unknown caller context)
ADDI r3,r14,-2
LD r4,r3,0
MOVI r5,1
CMP r4,r5
MOVI r4,0
MOVI[EQ] r4,1
ST r4,r0,#W_CV_RCCONST
; conversion-operator scoring must not nest inside another user conversion
LD r3,r0,#W_CCQ_DEPTH
CMP r3,r0
JMP[NE] @tcqs_none
ST r1,r0,#W_CVQ_SRC
ST r2,r0,#W_CVQ_TGT
MOVI r3,1
ST r3,r0,#W_CCQ_DEPTH
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
ST r1,r0,#W_CVQ_SYM
ST r1,r0,#W_CVQ_BEST
LA r1,#NCC_CVQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
; conversion-operator probes synthesize tokens in NCC_TSAVE and mangle probes
; update L_HASH; preserve both for callers scanning method/ctor candidates
LA r1,#NCC_CVQTSAVE
LA r2,#NCC_TSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#L_HASH
ST r1,r0,#W_CVQ_HASH
; exact conversion operator returning the target type
LD r1,r0,#W_CVQ_TGT
CALL @conv_tok_set
LD r1,r0,#W_CVQ_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @tcqs_scan
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @tcqs_scan
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CVQ_SYM
MOVI r1,30
ST r1,r0,#W_CVQ_BEST
JMP @tcqs_restore
tcqs_scan:
ST r0,r0,#W_CVQ_IDX
tcqs_l:
LD r1,r0,#W_CVQ_IDX
LD r2,r0,#W_CVRES_N
CMPS r1,r2
JMP[GE] @tcqs_rstart
LA r3,#NCC_CVRES
ADD r3,r3,r1
LD r1,r3,0
ST r1,r0,#W_CVQ_I
; value-returning conversion operator
LD r1,r0,#W_CVQ_I
CALL @conv_tok_set
LD r1,r0,#W_CVQ_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @tcqs_try_ref
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @tcqs_try_ref
LD r1,r0,#W_CVQ_I
LD r2,r0,#W_CVQ_TGT
CALL @ty_match_score
CMPS r1,r0
JMP[LT] @tcqs_try_ref
CALL @tcqs_map
LD r2,r0,#W_CVQ_BEST
CMPS r1,r2
JMP[LE] @tcqs_try_ref
ST r1,r0,#W_CVQ_BEST
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CVQ_SYM
tcqs_try_ref:
; reference-returning conversion operator
LD r1,r0,#W_CVQ_I
CALL @ty_ref
ST r1,r0,#W_CVQ_RTY
LD r1,r0,#W_CVQ_RTY
CALL @conv_tok_set
LD r1,r0,#W_CVQ_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @tcqs_next
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @tcqs_next
LD r1,r0,#W_CVQ_I
LD r2,r0,#W_CVQ_TGT
CALL @ty_match_score
CMPS r1,r0
JMP[LT] @tcqs_next
CALL @tcqs_map
SUB r1,r1,r13
LD r2,r0,#W_CVQ_BEST
CMPS r1,r2
JMP[LE] @tcqs_next
ST r1,r0,#W_CVQ_BEST
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CVQ_SYM
tcqs_next:
LD r1,r0,#W_CVQ_IDX
ADD r1,r1,r13
ST r1,r0,#W_CVQ_IDX
JMP @tcqs_l
tcqs_rstart:
; second pass skipped: reference candidates are considered per type above
tcqs_restore:
LA r1,#W_TKA
LA r2,#NCC_CVQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LA r1,#NCC_TSAVE
LA r2,#NCC_CVQTSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_CVQ_HASH
ST r1,r0,#L_HASH
ST r0,r0,#W_CCQ_DEPTH
; valid conversion-operator result on a non-const receiver using a
; non-const operator gets cv preference for overload tie-breaking; unknown
; caller context (2) leaves W_TMS_REFQ untouched
ADDI r3,r14,-2
LD r6,r3,0
MOVI r5,2
CMP r6,r5
JMP[EQ] @tcqs_unknown_ctx
ST r0,r0,#W_TMS_REFQ
LD r1,r0,#W_CVQ_BEST
ADD r4,r1,r0
CMPS r1,r0
JMP[LT] @tcqs_result_done
LD r2,r0,#W_CVQ_SYM
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CMP r2,r3
JMP[EQ] @tcqs_result_done
ADDI r3,r14,-2
LD r6,r3,0
CMP r6,r0
JMP[NE] @tcqs_result_done
LD r1,r0,#W_CVQ_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x01000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @tcqs_result_done
MOVI r2,1
ST r2,r0,#W_TMS_REFQ
tcqs_result_done:
ADD r1,r4,r0
JMP @tcqs_d
tcqs_unknown_ctx:
LD r1,r0,#W_CVQ_BEST
JMP @tcqs_d
tcqs_none:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
tcqs_d:
ADDI r3,r14,-1
LD r2,r3,0
ST r2,r0,#W_CV_RCCONST
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; tcqs_map: map a standard-conversion score to a user-conversion score
tcqs_map:
MOVI r2,100
CMP r1,r2
JMP[EQ] @tcqm_30
MOVI r2,50
CMP r1,r2
JMP[EQ] @tcqm_20
MOVI r2,45
CMP r1,r2
JMP[EQ] @tcqm_15
MOVI r2,40
CMP r1,r2
JMP[EQ] @tcqm_10
MOVI r1,5
RET
tcqm_30:
MOVI r1,30
RET
tcqm_20:
MOVI r1,20
RET
tcqm_15:
MOVI r1,15
RET
tcqm_10:
MOVI r1,10
RET

; ty_convctor_score: r1=argument type, r2=target class type -> 20 when the
; class has an implicit one-argument constructor that can accept the argument,
; else -1.  Different conversion constructors are indistinguishable in
; overload ranking (ties are diagnosed as ambiguous), so the score is
; constant.  Saves/restores token/hash around synthesized ctor lookup.
ty_convctor_score:
ST r15,r14,0
ADD r14,r14,r13
LD r3,r0,#W_CCQ_DEPTH
CMP r3,r0
JMP[NE] @tccs_none
ST r1,r0,#W_CCQ_ARG
ST r2,r0,#W_CCQ_TGT
MOVI r1,1
ST r1,r0,#W_CCQ_DEPTH
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
ST r1,r0,#W_CCQ_BEST
LA r1,#NCC_CTQSAVE
LA r2,#NCC_TSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#L_HASH
ST r1,r0,#W_CCQ_HASH
LA r4,#NCC_TSAVE+#TK_TEXT
LA r1,0x726F7463
ST r1,r4,0
LD r1,r0,#W_CCQ_TGT
ADD r2,r4,r0
MOVI r3,4
CALL @mangle_to_buf
CALL @mtok_from_buf
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#W_CCQ_IDX
tccs_l:
LD r1,r0,#W_CCQ_IDX
CMPS r1,r0
JMP[LT] @tccs_done
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
ST r3,r0,#W_CCQ_ENT
LD r4,r3,#SY_KIND
MOVI r5,#SK_FUNC
CMP r4,r5
JMP[NE] @tccs_next
LD r4,r3,#SY_HASH
LD r5,r0,#L_HASH
CMP r4,r5
JMP[NE] @tccs_next
ADD r1,r3,r0
LA r4,#NCC_TSAVE
LA r2,#NCC_TSAVE+#TK_TEXT
LD r3,r4,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @tccs_next
LD r3,r0,#W_CCQ_ENT
LD r4,r3,#SY_NP
MOVI r5,2
CMP r4,r5
JMP[NE] @tccs_next
; skip explicit constructors in implicit conversions
LD r4,r3,#SY_USED
LA r5,0x02000000
BOOL.8 r4,r4,r5
CMP r4,r0
JMP[NE] @tccs_next
LD r3,r0,#W_CCQ_ENT
LD r3,r3,#SY_ARG
LD r2,r3,3
LD r1,r0,#W_CCQ_ARG
CALL @ty_match_score
CMPS r1,r0
JMP[LT] @tccs_next
MOVI r1,20
ST r1,r0,#W_CCQ_BEST
JMP @tccs_done
tccs_next:
LD r1,r0,#W_CCQ_IDX
SUB r1,r1,r13
ST r1,r0,#W_CCQ_IDX
JMP @tccs_l
tccs_done:
LA r1,#NCC_TSAVE
LA r2,#NCC_CTQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_CCQ_HASH
ST r1,r0,#L_HASH
ST r0,r0,#W_CCQ_DEPTH
LD r1,r0,#W_CCQ_BEST
JMP @tccs_d
tccs_none:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
tccs_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; sym_same_sig: r1=entry A, r2=entry B -> 1 when parameter count, types and
; ref-qualifier match (prototype/definition duplicates vs distinct overloads)
sym_same_sig:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SS_A
ST r2,r0,#W_SS_B
LD r3,r1,#SY_NP
LD r4,r2,#SY_NP
CMP r3,r4
JMP[NE] @smsg_no
LD r3,r1,#SY_RQ
LD r4,r2,#SY_RQ
CMP r3,r4
JMP[NE] @smsg_no
LD r3,r1,#SY_USED
LA r4,0x01000000
BOOL.8 r3,r3,r4
LD r4,r2,#SY_USED
LA r5,0x01000000
BOOL.8 r4,r4,r5
CMP r3,r4
JMP[NE] @smsg_no
LD r1,r1,#SY_ARG
LD r2,r2,#SY_ARG
MOVI r3,0
smsg_l:
LD r4,r0,#W_SS_A
LD r4,r4,#SY_NP
CMP r3,r4
JMP[GE] @smsg_yes
SHL r4,r3,1
ADDI r4,r4,1
ADD r5,r1,r4
LD r7,r5,0
ADD r6,r2,r4
LD r6,r6,0
CMP r7,r6
JMP[NE] @smsg_no
ADD r3,r3,r13
JMP @smsg_l
smsg_yes:
MOVI r1,1
JMP @smsg_d
smsg_no:
MOVI r1,0
smsg_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; lookup_tie_check: r1=current candidate entry, r2=best symbol index ->
; r1=1 when the tied candidates have different signatures, 0 for
; prototype/definition duplicates or same signature.  Callers defer the
; !C0061 ambiguity diagnostic until the scan finishes so a later candidate
; with a strictly better score can supersede a lower-scoring tie.
lookup_tie_check:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
ADD r2,r1,r0
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_same_sig
CMP r1,r0
JMP[NE] @ltc_same
MOVI r1,1
JMP @ltc_d
ltc_same:
MOVI r1,0
ltc_d:
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; sym_ctor_lookup_typed: r1=class type, r2=kind(0 ctor,1 dtor),
; r3=argc, r4=arg-type array -> r1=symbol index or -1
sym_ctor_lookup_typed:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CTL_TY
ST r2,r0,#W_CTL_KIND
ST r3,r0,#W_CTL_ARGC
ST r4,r0,#W_CTL_ARGS
; synthesize the mangled ctor/dtor token
LA r4,#NCC_TSAVE+#TK_TEXT
LD r2,r0,#W_CTL_KIND
CMP r2,r0
JMP[NE] @sclt_dtor
LA r1,0x726F7463
JMP @sclt_put
sclt_dtor:
LA r1,0x726F7464
sclt_put:
ST r1,r4,0
LD r1,r0,#W_CTL_TY
ADD r2,r4,r0
MOVI r3,4
CALL @mangle_to_buf
CALL @mtok_from_buf
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
ST r1,r0,#W_CTL_BEST
ST r1,r0,#W_CTL_SYM
ST r0,r0,#W_CTL_TIE
ST r0,r0,#W_CTL_BREFQ
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#W_CTL_IDX
sclt_scan:
LD r1,r0,#W_CTL_IDX
CMPS r1,r0
JMP[LT] @sclt_done
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
ST r3,r0,#W_CTL_ENT
LD r4,r3,#SY_KIND
MOVI r5,#SK_FUNC
CMP r4,r5
JMP[NE] @sclt_next
LD r4,r3,#SY_HASH
LD r5,r0,#L_HASH
CMP r4,r5
JMP[NE] @sclt_next
ADD r1,r3,r0
LA r4,#NCC_TSAVE
LA r2,#NCC_TSAVE+#TK_TEXT
LD r3,r4,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @sclt_next
LD r3,r0,#W_CTL_ENT
LD r4,r3,#SY_NP
LD r5,r0,#W_CTL_ARGC
ADD r5,r5,r13
CMP r4,r5
JMP[NE] @sclt_next
; implicit-only conversion lookup skips explicit constructors
LD r1,r0,#W_CTOR_IMPLICIT
CMP r1,r0
JMP[EQ] @sclt_exp_ok
LD r4,r3,#SY_USED
LA r5,0x02000000
BOOL.8 r4,r4,r5
CMP r4,r0
JMP[NE] @sclt_next
sclt_exp_ok:
ST r0,r0,#W_CTL_SCORE
ST r0,r0,#W_CTL_I
ST r0,r0,#W_CTL_CREFQ
LD r3,r0,#W_CTL_ENT
LD r3,r3,#SY_ARG
ST r3,r0,#W_CTL_PARS
sclt_pl:
LD r1,r0,#W_CTL_I
LD r2,r0,#W_CTL_ARGC
CMP r1,r2
JMP[GE] @sclt_cand
ADD r2,r1,r13
SHL r2,r2,1
ADDI r2,r2,1
LD r3,r0,#W_CTL_PARS
ADD r3,r3,r2
LD r2,r3,0
LD r3,r0,#W_CTL_ARGS
ADD r3,r3,r1
LD r1,r3,0
CALL @ty_match_score
CMPS r1,r0
JMP[LT] @sclt_next
LD r2,r0,#W_TMS_REFQ
LD r3,r0,#W_CTL_CREFQ
ADD r3,r3,r2
ST r3,r0,#W_CTL_CREFQ
LD r2,r0,#W_CTL_SCORE
ADD r2,r2,r1
ST r2,r0,#W_CTL_SCORE
LD r1,r0,#W_CTL_I
ADD r1,r1,r13
ST r1,r0,#W_CTL_I
JMP @sclt_pl
sclt_cand:
LD r1,r0,#W_CTL_SCORE
LD r2,r0,#W_CTL_BEST
CMPS r1,r2
JMP[GT] @sclt_take_clear
JMP[LT] @sclt_next
LD r1,r0,#W_CTL_CREFQ
LD r2,r0,#W_CTL_BREFQ
CMPS r1,r2
JMP[GT] @sclt_take_clear
JMP[LT] @sclt_next
LD r1,r0,#W_CTL_ENT
LD r2,r0,#W_CTL_SYM
CALL @lookup_tie_check
CMP r1,r0
JMP[EQ] @sclt_tie_ok
MOVI r1,1
ST r1,r0,#W_CTL_TIE
sclt_tie_ok:
; tie: prefer defined (SY_ENTRY nonzero) over prototype if best undefined
LD r3,r0,#W_CTL_ENT
LD r4,r3,#SY_ENTRY
CMP r4,r0
JMP[EQ] @sclt_next
LD r3,r0,#W_CTL_SYM
CMPS r3,r0
JMP[LT] @sclt_take
SHL r3,r3,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_ENTRY
CMP r4,r0
JMP[NE] @sclt_next
JMP @sclt_take
sclt_take_clear:
ST r0,r0,#W_CTL_TIE
sclt_take:
LD r1,r0,#W_CTL_SCORE
ST r1,r0,#W_CTL_BEST
LD r1,r0,#W_CTL_CREFQ
ST r1,r0,#W_CTL_BREFQ
LD r1,r0,#W_CTL_IDX
ST r1,r0,#W_CTL_SYM
sclt_next:
LD r1,r0,#W_CTL_IDX
SUB r1,r1,r13
ST r1,r0,#W_CTL_IDX
JMP @sclt_scan
sclt_done:
; probe mode: return the best implicit candidate (or -1) without ambiguity or
; access diagnostics so conversion-path ambiguity checks can run read-only
LD r1,r0,#W_CTL_PROBE
CMP r1,r0
JMP[EQ] @sclt_normal_done
LD r1,r0,#W_CTL_SYM
JMP @sclt_d
sclt_normal_done:
LD r1,r0,#W_CTL_TIE
CMP r1,r0
JMP[EQ] @sclt_noamb
MOVI r1,97
CALL @p_err
sclt_noamb:
LD r1,r0,#W_CTL_SYM
CMPS r1,r0
JMP[LT] @sclt_none
CALL @sym_entry
LD r2,r1,#SY_CLS
CMP r2,r0
JMP[EQ] @sclt_ok
LD r2,r0,#W_CTL_TY
LD r3,r0,#W_CURTHIS
CMP r2,r3
JMP[EQ] @sclt_ok
LD r1,r0,#W_CTL_TY
CALL @friend_allowed
CMP r1,r0
JMP[NE] @sclt_ok
MOVI r1,88
CALL @p_err
sclt_ok:
LD r1,r0,#W_CTL_SYM
JMP @sclt_d
sclt_none:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
sclt_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; copy_ctor_lookup: r1=class type -> r1=copy ctor symbol or -1
copy_ctor_lookup:
ST r15,r14,0
ADD r14,r14,r13
LA r2,#NCC_COPYARG
ST r1,r2,0
MOVI r2,0
MOVI r3,1
LA r4,#NCC_COPYARG
CALL @sym_ctor_lookup_typed
SUB r14,r14,r13
LD r15,r14,0
RET

; conv_ctor_lookup: r1=class type, r2=source type -> r1=ctor symbol or -1.
; Finds the best implicit one-argument constructor; explicit constructors are
; skipped and matched only to diagnose implicit use with !C005D.
conv_ctor_lookup:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CC_TGT
ST r2,r0,#W_CC_SRC
LD r1,r0,#W_CC_SRC
CALL @ty_arg_encode
LA r3,#NCC_CCARG
ST r1,r3,0
; implicit conversions skip explicit constructors; direct/explicit
; conversions (W_CONV_EXPLICIT=1) rank all constructors
LD r1,r0,#W_CONV_EXPLICIT
CMP r1,r0
JMP[NE] @ccl_filter_clear
MOVI r1,1
JMP @ccl_filter_set
ccl_filter_clear:
MOVI r1,0
ccl_filter_set:
ST r1,r0,#W_CTOR_IMPLICIT
LD r1,r0,#W_CC_TGT
MOVI r2,0
MOVI r3,1
LA r4,#NCC_CCARG
CALL @sym_ctor_lookup_typed
ST r0,r0,#W_CTOR_IMPLICIT
ST r1,r0,#W_CC_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @ccl_d
; no implicit candidate: look for an explicit match to diagnose
LD r1,r0,#W_CC_TGT
MOVI r2,0
MOVI r3,1
LA r4,#NCC_CCARG
CALL @sym_ctor_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @ccl_d
ST r1,r0,#W_CC_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @ccl_d_ok
MOVI r1,93
CALL @p_err
ccl_d_ok:
LD r1,r0,#W_CC_SYM
JMP @ccl_d
ccl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; sym_method_lookup_typed: r1=mangled token addr, r2=argc, r3=arg-types
; -> r1=best method symbol or -1. Parameters skip the hidden this (index 0).
sym_method_lookup_typed:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MLT_TOK
ST r2,r0,#W_MLT_ARGC
ST r3,r0,#W_MLT_ARGS
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
ST r1,r0,#W_MLT_BEST
ST r1,r0,#W_MLT_SYM
ST r0,r0,#W_MLT_RQMIS
ST r0,r0,#W_MLT_CONSTMIS
ST r0,r0,#W_MLT_CVQ
ST r0,r0,#W_MLT_BCVQ
ST r0,r0,#W_MLT_TIE
ST r0,r0,#W_MLT_BREFQ
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#W_MLT_IDX
sml_scan:
LD r1,r0,#W_MLT_IDX
CMPS r1,r0
JMP[LT] @sml_done
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
ST r3,r0,#W_MLT_ENT
LD r4,r3,#SY_KIND
MOVI r5,#SK_FUNC
CMP r4,r5
JMP[NE] @sml_next
; token hash/len match
LD r1,r0,#W_MLT_TOK
LD r2,r1,#TK_HASH
LD r4,r3,#SY_HASH
CMP r2,r4
JMP[NE] @sml_next
LD r2,r1,#TK_LEN
LD r4,r3,#SY_LEN
CMP r2,r4
JMP[NE] @sml_next
LD r3,r0,#W_MLT_ENT
ADD r1,r3,r0
LD r2,r0,#W_MLT_TOK
ADDI r2,r2,8
LD r3,r0,#W_MLT_TOK
LD r3,r3,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @sml_next
LD r3,r0,#W_MLT_ENT
LD r4,r3,#SY_USED
LA r5,0x40000000
BOOL.8 r4,r4,r5
CMP r4,r0
MOVI r5,0
MOVI[NE] r5,1
ST r5,r0,#W_MLT_CSTAT
LD r4,r3,#SY_NP
LD r5,r0,#W_MLT_ARGC
LD r6,r0,#W_MLT_CSTAT
CMP r6,r0
JMP[NE] @sml_static_np
ADD r5,r5,r13
sml_static_np:
CMP r4,r5
JMP[NE] @sml_next
; ref-qualifier filter: 0 unqualified, 1 lvalue-only, 2 rvalue-only
LD r3,r0,#W_MLT_ENT
LD r4,r3,#SY_RQ
CMP r4,r0
JMP[EQ] @sml_rq_ok
CMP r4,r13
JMP[NE] @sml_rq_rval
LD r5,r0,#W_MT_RVCUR
CMP r5,r0
JMP[EQ] @sml_rq_ok
MOVI r5,1
ST r5,r0,#W_MLT_RQMIS
JMP @sml_next
sml_rq_rval:
LD r5,r0,#W_MT_RVCUR
CMP r5,r0
JMP[NE] @sml_rq_ok
MOVI r5,1
ST r5,r0,#W_MLT_RQMIS
JMP @sml_next
sml_rq_ok:
; const-qualified method filter: static methods ignore receiver constness;
; const receivers only see const methods; non-const receivers prefer
; non-const overloads on a score tie
LD r3,r0,#W_MLT_ENT
LD r4,r3,#SY_USED
LA r5,0x40000000
BOOL.8 r5,r4,r5
CMP r5,r0
JMP[NE] @sml_const_static
LA r5,0x01000000
BOOL.8 r4,r4,r5
CMP r4,r0
JMP[EQ] @sml_const_nonconst
LD r5,r0,#W_MT_RCCONST
CMP r5,r0
JMP[NE] @sml_const_ok
ST r0,r0,#W_MLT_CVQ
JMP @sml_const_ok
sml_const_nonconst:
LD r5,r0,#W_MT_RCCONST
CMP r5,r0
JMP[NE] @sml_const_skip
MOVI r5,1
ST r5,r0,#W_MLT_CVQ
JMP @sml_const_ok
sml_const_skip:
MOVI r5,1
ST r5,r0,#W_MLT_CONSTMIS
JMP @sml_next
sml_const_static:
ST r0,r0,#W_MLT_CVQ
sml_const_ok:
ST r0,r0,#W_MLT_SCORE
ST r0,r0,#W_MLT_I
ST r0,r0,#W_MLT_CREFQ
LD r3,r3,#SY_ARG
ST r3,r0,#W_MLT_PARS
sml_pl:
LD r1,r0,#W_MLT_I
LD r2,r0,#W_MLT_ARGC
CMP r1,r2
JMP[GE] @sml_cand
LD r2,r0,#W_MLT_I
LD r3,r0,#W_MLT_CSTAT
CMP r3,r0
JMP[NE] @sml_pidx
ADD r2,r2,r13
sml_pidx:
SHL r2,r2,1
ADDI r2,r2,1
LD r3,r0,#W_MLT_PARS
ADD r3,r3,r2
LD r2,r3,0
LD r3,r0,#W_MLT_I
LD r4,r0,#W_MLT_ARGS
ADD r4,r4,r3
LD r1,r4,0
CALL @ty_match_score
CMPS r1,r0
JMP[LT] @sml_next
LD r2,r0,#W_TMS_REFQ
LD r3,r0,#W_MLT_CREFQ
ADD r3,r3,r2
ST r3,r0,#W_MLT_CREFQ
LD r2,r0,#W_MLT_SCORE
ADD r2,r2,r1
ST r2,r0,#W_MLT_SCORE
LD r1,r0,#W_MLT_I
ADD r1,r1,r13
ST r1,r0,#W_MLT_I
JMP @sml_pl
sml_cand:
LD r1,r0,#W_MLT_SCORE
LD r2,r0,#W_MLT_BEST
CMPS r1,r2
JMP[GT] @sml_take_clear
JMP[LT] @sml_next
LD r1,r0,#W_MLT_CREFQ
LD r2,r0,#W_MLT_BREFQ
CMPS r1,r2
JMP[GT] @sml_take_clear
JMP[LT] @sml_next
LD r1,r0,#W_MLT_CVQ
LD r2,r0,#W_MLT_BCVQ
CMPS r1,r2
JMP[GT] @sml_take_clear
JMP[LT] @sml_next
LD r1,r0,#W_MLT_ENT
LD r2,r0,#W_MLT_SYM
CALL @lookup_tie_check
CMP r1,r0
JMP[EQ] @sml_tie_ok
MOVI r1,1
ST r1,r0,#W_MLT_TIE
sml_tie_ok:
LD r3,r0,#W_MLT_ENT
LD r4,r3,#SY_ENTRY
CMP r4,r0
JMP[EQ] @sml_next
LD r3,r0,#W_MLT_SYM
CMPS r3,r0
JMP[LT] @sml_take
SHL r3,r3,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_ENTRY
CMP r4,r0
JMP[NE] @sml_next
JMP @sml_take
sml_take_clear:
ST r0,r0,#W_MLT_TIE
sml_take:
LD r1,r0,#W_MLT_SCORE
ST r1,r0,#W_MLT_BEST
LD r1,r0,#W_MLT_CREFQ
ST r1,r0,#W_MLT_BREFQ
LD r1,r0,#W_MLT_CVQ
ST r1,r0,#W_MLT_BCVQ
LD r1,r0,#W_MLT_IDX
ST r1,r0,#W_MLT_SYM
sml_next:
LD r1,r0,#W_MLT_IDX
SUB r1,r1,r13
ST r1,r0,#W_MLT_IDX
JMP @sml_scan
sml_done:
LD r1,r0,#W_MLT_TIE
CMP r1,r0
JMP[EQ] @sml_noamb
; joint operator ranking defers member ambiguity until member wins
LD r2,r0,#W_OVL_CTX
CMP r2,r0
JMP[NE] @sml_noamb
MOVI r1,97
CALL @p_err
sml_noamb:
LD r1,r0,#W_MLT_SYM
SUB r14,r14,r13
LD r15,r14,0
RET

; call_arg_record: r1=arg type -> record for current free-call depth
call_arg_record:
ST r15,r14,0
ADD r14,r14,r13
CALL @ty_arg_encode
LD r2,r0,#W_CALL_DEPTH
SUB r2,r2,r13
LA r3,#NCC_FARGC
ADD r3,r3,r2
LD r4,r3,0
MOVI r5,32
CMP r4,r5
JMP[GE] @car_d
SHL r5,r2,5
ADD r5,r5,r4
LA r6,#NCC_FARGS
ADD r6,r6,r5
ST r1,r6,0
ADD r4,r4,r13
ST r4,r3,0
car_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; sym_call_lookup_typed: r1=name token addr, r2=argc, r3=arg-types
; -> r1=best free-function symbol or -1
sym_call_lookup_typed:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_FNC_TOK
ST r2,r0,#W_FNC_ARGC
ST r3,r0,#W_FNC_ARGS
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
ST r1,r0,#W_FNC_BEST
ST r1,r0,#W_FNC_SYM
ST r0,r0,#W_FNC_TIE
ST r0,r0,#W_FNC_S0
ST r0,r0,#W_FNC_S1
ST r0,r0,#W_FNC_BREFQ
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#W_FNC_IDX
snc_scan:
LD r1,r0,#W_FNC_IDX
CMPS r1,r0
JMP[LT] @snc_done
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
ST r3,r0,#W_FNC_ENT
LD r4,r3,#SY_KIND
MOVI r5,#SK_FUNC
CMP r4,r5
JMP[NE] @snc_next
LD r1,r0,#W_FNC_TOK
LD r2,r1,#TK_HASH
LD r4,r3,#SY_HASH
CMP r2,r4
JMP[NE] @snc_next
LD r2,r1,#TK_LEN
LD r4,r3,#SY_LEN
CMP r2,r4
JMP[NE] @snc_next
LD r3,r0,#W_FNC_ENT
ADD r1,r3,r0
LD r2,r0,#W_FNC_TOK
ADDI r2,r2,8
LD r3,r0,#W_FNC_TOK
LD r3,r3,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @snc_next
LD r3,r0,#W_FNC_ENT
LD r4,r3,#SY_NP
LD r5,r0,#W_FNC_ARGC
CMP r4,r5
JMP[NE] @snc_next
LD r3,r0,#W_FNC_ENT
LD r3,r3,#SY_ARG
ST r3,r0,#W_FNC_PARS
; operator lookup: if an applicable built-in binary operator exists, reject
; free candidates without an exact/derived class anchor (avoids mixing two
; user-defined conversions and hijacking built-in operators)
LD r1,r0,#W_OVL_CTX
CMP r1,r0
JMP[EQ] @snc_score_start
LD r1,r0,#W_FNC_ARGC
MOVI r2,2
CMP r1,r2
JMP[NE] @snc_score_start
LD r3,r0,#W_FNC_PARS
LD r1,r3,1
ST r1,r0,#W_OFE_P0
LD r3,r0,#W_FNC_PARS
LD r1,r3,3
ST r1,r0,#W_OFE_P1
LD r1,r0,#W_OFE_P0
LD r3,r0,#W_FNC_ARGS
LD r2,r3,0
CALL @param_arg_class_anchor
ST r1,r0,#W_OFE_ANCH
LD r1,r0,#W_OFE_P1
LD r3,r0,#W_FNC_ARGS
LD r2,r3,1
CALL @param_arg_class_anchor
CMP r1,r0
JMP[EQ] @snc_gate_bi
MOVI r1,1
ST r1,r0,#W_OFE_ANCH
snc_gate_bi:
LD r3,r0,#W_FNC_ARGS
LD r1,r3,0
CALL @ty_builtin_scalar_ok
CMP r1,r0
JMP[EQ] @snc_score_start
LD r3,r0,#W_FNC_ARGS
LD r1,r3,1
CALL @ty_builtin_scalar_ok
CMP r1,r0
JMP[EQ] @snc_score_start
LD r1,r0,#W_OFE_ANCH
CMP r1,r0
JMP[EQ] @snc_next
snc_score_start:
ST r0,r0,#W_FNC_SCORE
ST r0,r0,#W_FNC_I
ST r0,r0,#W_FNC_C0
ST r0,r0,#W_FNC_C1
ST r0,r0,#W_FNC_CREFQ
snc_pl:
LD r1,r0,#W_FNC_I
LD r2,r0,#W_FNC_ARGC
CMP r1,r2
JMP[GE] @snc_cand
SHL r2,r1,1
ADDI r2,r2,1
LD r3,r0,#W_FNC_PARS
ADD r3,r3,r2
LD r2,r3,0
LD r3,r0,#W_FNC_ARGS
ADD r3,r3,r1
LD r1,r3,0
CALL @ty_match_score
CMPS r1,r0
JMP[LT] @snc_next
LD r2,r0,#W_TMS_REFQ
LD r3,r0,#W_FNC_CREFQ
ADD r3,r3,r2
ST r3,r0,#W_FNC_CREFQ
; save per-argument component score for joint partial-order ranking
LD r2,r0,#W_FNC_I
CMP r2,r0
JMP[NE] @snc_comp1
ST r1,r0,#W_FNC_C0
JMP @snc_comp_done
snc_comp1:
MOVI r3,1
CMP r2,r3
JMP[NE] @snc_comp_done
ST r1,r0,#W_FNC_C1
snc_comp_done:
LD r2,r0,#W_FNC_SCORE
ADD r2,r2,r1
ST r2,r0,#W_FNC_SCORE
LD r1,r0,#W_FNC_I
ADD r1,r1,r13
ST r1,r0,#W_FNC_I
JMP @snc_pl
snc_cand:
LD r1,r0,#W_FNC_SCORE
LD r2,r0,#W_FNC_BEST
CMPS r1,r2
JMP[GT] @snc_take_clear
JMP[LT] @snc_next
LD r1,r0,#W_FNC_CREFQ
LD r2,r0,#W_FNC_BREFQ
CMPS r1,r2
JMP[GT] @snc_take_clear
JMP[LT] @snc_next
LD r1,r0,#W_FNC_ENT
LD r2,r0,#W_FNC_SYM
CALL @lookup_tie_check
CMP r1,r0
JMP[EQ] @snc_tie_ok
MOVI r1,1
ST r1,r0,#W_FNC_TIE
snc_tie_ok:
LD r3,r0,#W_FNC_ENT
LD r4,r3,#SY_ENTRY
CMP r4,r0
JMP[EQ] @snc_next
LD r3,r0,#W_FNC_SYM
CMPS r3,r0
JMP[LT] @snc_take
SHL r3,r3,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_ENTRY
CMP r4,r0
JMP[NE] @snc_next
JMP @snc_take
snc_take_clear:
ST r0,r0,#W_FNC_TIE
snc_take:
LD r1,r0,#W_FNC_SCORE
ST r1,r0,#W_FNC_BEST
LD r1,r0,#W_FNC_CREFQ
ST r1,r0,#W_FNC_BREFQ
LD r1,r0,#W_FNC_IDX
ST r1,r0,#W_FNC_SYM
LD r1,r0,#W_FNC_C0
ST r1,r0,#W_FNC_S0
LD r1,r0,#W_FNC_C1
ST r1,r0,#W_FNC_S1
snc_next:
LD r1,r0,#W_FNC_IDX
SUB r1,r1,r13
ST r1,r0,#W_FNC_IDX
JMP @snc_scan
snc_done:
LD r1,r0,#W_FNC_TIE
CMP r1,r0
JMP[EQ] @snc_noamb
; joint operator ranking defers free ambiguity until best candidate is chosen
LD r2,r0,#W_OVL_CTX
CMP r2,r0
JMP[NE] @snc_noamb
MOVI r1,97
CALL @p_err
snc_noamb:
LD r1,r0,#W_FNC_SYM
SUB r14,r14,r13
LD r15,r14,0
RET

; link_proto_entry: after a definition body is emitted, bind matching
; earlier undefined prototypes (same name/arity/param types) to its code
link_proto_entry:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FUNCSYM
ST r1,r0,#W_LP_NEWSYM
CALL @sym_entry
ST r1,r0,#W_LP_NEWENT
LD r2,r1,#SY_ARG
ST r2,r0,#W_LP_NEWPAR
LD r2,r1,#SY_NP
ST r2,r0,#W_LP_NP
LD r2,r1,#SY_LEN
ST r2,r0,#W_LP_LEN
LD r2,r1,#SY_NAME
LA r3,#NCC_NAME
ADD r2,r3,r2
ST r2,r0,#W_LP_NAME
LD r2,r1,#SY_ENTRY
ST r2,r0,#W_LP_FENTRY
LD r2,r1,#SY_NL
ST r2,r0,#W_LP_NL
ST r0,r0,#W_LP_IDX
lp_l:
LD r1,r0,#W_LP_IDX
LD r2,r0,#W_SYMUSED
CMP r1,r2
JMP[GE] @lp_d
LD r2,r0,#W_LP_NEWSYM
CMP r1,r2
JMP[EQ] @lp_next
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
ST r3,r0,#W_LP_ENT
LD r4,r3,#SY_KIND
MOVI r5,#SK_FUNC
CMP r4,r5
JMP[NE] @lp_next
LD r4,r3,#SY_ENTRY
CMP r4,r0
JMP[NE] @lp_next
LD r4,r3,#SY_HASH
LD r5,r0,#W_LP_NEWENT
LD r5,r5,#SY_HASH
CMP r4,r5
JMP[NE] @lp_next
LD r4,r3,#SY_LEN
LD r5,r0,#W_LP_LEN
CMP r4,r5
JMP[NE] @lp_next
ADD r1,r3,r0
LD r2,r0,#W_LP_NAME
LD r3,r0,#W_LP_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @lp_next
; const qualification must match the prototype
LD r3,r0,#W_LP_ENT
LD r4,r3,#SY_USED
LA r5,0x01000000
BOOL.8 r4,r4,r5
LD r3,r0,#W_LP_NEWENT
LD r6,r3,#SY_USED
LA r7,0x01000000
BOOL.8 r6,r6,r7
CMP r4,r6
JMP[NE] @lp_next
LD r3,r0,#W_LP_ENT
LD r4,r3,#SY_NP
LD r5,r0,#W_LP_NP
CMP r4,r5
JMP[NE] @lp_next
LD r4,r3,#SY_ARG
ST r4,r0,#W_LP_CANDPAR
ST r0,r0,#W_LP_I
lp_pl:
LD r1,r0,#W_LP_I
LD r2,r0,#W_LP_NP
CMP r1,r2
JMP[GE] @lp_link
SHL r2,r1,1
ADDI r2,r2,1
LD r3,r0,#W_LP_NEWPAR
ADD r3,r3,r2
LD r4,r3,0
LD r3,r0,#W_LP_CANDPAR
ADD r3,r3,r2
LD r5,r3,0
CMP r4,r5
JMP[NE] @lp_next
LD r1,r0,#W_LP_I
ADD r1,r1,r13
ST r1,r0,#W_LP_I
JMP @lp_pl
lp_link:
LD r3,r0,#W_LP_ENT
LD r4,r0,#W_LP_FENTRY
ST r4,r3,#SY_ENTRY
LD r4,r0,#W_LP_NL
ST r4,r3,#SY_NL
; copy full signature metadata from the definition symbol
LD r2,r0,#W_LP_NEWENT
LD r4,r2,#SY_TYPE
ST r4,r3,#SY_TYPE
LD r4,r2,#SY_NP
ST r4,r3,#SY_NP
LD r4,r2,#SY_ARG
ST r4,r3,#SY_ARG
; inherit virtual marker/slot from the matching prototype
LD r3,r0,#W_LP_ENT
LD r4,r3,#SY_USED
LA r5,0x3E000000
BOOL.8 r4,r4,r5
CMP r4,r0
JMP[EQ] @lp_next
ST r4,r0,#W_VF_FLAGS
LD r4,r3,#SY_AUX
ST r4,r0,#W_VF_AUX
LD r2,r0,#W_LP_NEWENT
LD r3,r2,#SY_USED
LD r4,r0,#W_VF_FLAGS
BOOL.14 r3,r3,r4
ST r3,r2,#SY_USED
LD r4,r0,#W_VF_AUX
ST r4,r2,#SY_AUX
JMP @lp_next
lp_next:
LD r1,r0,#W_LP_IDX
ADD r1,r1,r13
ST r1,r0,#W_LP_IDX
JMP @lp_l
lp_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; friend_add: r1=kind(0 class,1 function), r2=name hash, r3=name len
friend_add:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_FR_K
ST r2,r0,#W_FR_H
ST r3,r0,#W_FR_L
LD r2,r0,#W_FRIEND_N
MOVI r3,#NCC_FRIENDMAX
CMP r2,r3
JMP[GE] @fad_d
SHL r3,r2,2
LA r4,#NCC_FRIENDS
ADD r4,r4,r3
LD r1,r0,#W_STRUCTID
ST r1,r4,0
LD r1,r0,#W_FR_K
ST r1,r4,1
LD r1,r0,#W_FR_H
ST r1,r4,2
LD r1,r0,#W_FR_L
ST r1,r4,3
ADD r2,r2,r13
ST r2,r0,#W_FRIEND_N
fad_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; base_hdr: r1=class type -> r1=persistent direct base header ptr or 0
base_hdr:
LA r2,#NCC_BASEPTR
ADD r2,r2,r1
LD r1,r2,0
RET

; base_count: r1=class type -> r1=direct base count (0 for non-classes)
base_count:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_BH_CLS
CALL @base_hdr
CMP r1,r0
JMP[NE] @bcnt_has
MOVI r1,0
JMP @bcnt_d
bcnt_has:
LD r1,r1,0
bcnt_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; base_rec: r1=class type, r2=direct base index -> r1=record addr or 0.
; Record fields: 0 base type, 1 access, 2 subobject byte offset, 3 unused.
base_rec:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_BH_CLS
ST r2,r0,#W_BH_IDX
CALL @base_hdr
CMP r1,r0
JMP[EQ] @brec_none
LD r2,r1,0
LD r3,r0,#W_BH_IDX
CMP r3,r2
JMP[GE] @brec_none
SHL r3,r3,2
ADD r1,r1,r3
ADDI r1,r1,1
JMP @brec_d
brec_none:
MOVI r1,0
brec_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; class_base_offset: r1=derived class, r2=target base class -> r1=byte
; offset of target within derived (0 for equal) or -1 when not a base.
class_base_offset:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -6 r15, -5 cur, -4 tgt, -3 count, -2 idx, -1 rec
ADDI r3,r14,-5
LD r1,r3,0
ADDI r3,r14,-4
LD r2,r3,0
CMP r1,r2
JMP[NE] @cbo_chk
MOVI r1,0
JMP @cbo_ret
cbo_chk:
ADDI r3,r14,-5
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @cbo_none
ADDI r3,r14,-5
LD r1,r3,0
CALL @base_count
ADDI r3,r14,-3
ST r1,r3,0
cbo_loop:
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
CMP r1,r2
JMP[GE] @cbo_none
ADDI r3,r14,-5
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @cbo_none
ADDI r3,r14,-1
ST r1,r3,0
LD r1,r1,0
ADDI r3,r14,-4
LD r2,r3,0
CMP r1,r2
JMP[NE] @cbo_recurse
ADDI r3,r14,-1
LD r6,r3,0
LD r1,r6,2
JMP @cbo_ret
cbo_recurse:
ADDI r3,r14,-1
LD r6,r3,0
LD r1,r6,0
ADDI r3,r14,-4
LD r2,r3,0
CALL @class_base_offset
CMPS r1,r0
JMP[LT] @cbo_next
ADDI r3,r14,-1
LD r6,r3,0
LD r2,r6,2
ADD r1,r1,r2
JMP @cbo_ret
cbo_next:
ADDI r3,r14,-2
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @cbo_loop
cbo_none:
LA r1,0xFFFFFFFF
cbo_ret:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; base_conv_offset: r1=target type, r2=source type -> r1=byte offset for a
; derived-to-base pointer/reference conversion (0 when not a base conversion)
base_conv_offset:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CVO_TGT
ST r2,r0,#W_CVO_SRC
ST r0,r0,#W_CVO_OFF
LD r1,r0,#W_CVO_TGT
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @cvo_ptr
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @cvo_ref
JMP @cvo_d
cvo_ptr:
LD r1,r0,#W_CVO_TGT
CALL @ty_base
ST r1,r0,#W_CVO_TB
LD r1,r0,#W_CVO_SRC
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @cvo_d
LD r1,r0,#W_CVO_SRC
CALL @ty_base
ST r1,r0,#W_CVO_SB
JMP @cvo_cmp
cvo_ref:
LD r1,r0,#W_CVO_TGT
CALL @ty_base
ST r1,r0,#W_CVO_TB
LD r1,r0,#W_CVO_SRC
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @cvo_ref_self
LD r1,r0,#W_CVO_SRC
CALL @ty_base
ST r1,r0,#W_CVO_SB
JMP @cvo_cmp
cvo_ref_self:
LD r1,r0,#W_CVO_SRC
ST r1,r0,#W_CVO_SB
cvo_cmp:
LD r1,r0,#W_CVO_TB
CMP r1,r0
JMP[EQ] @cvo_d
LD r1,r0,#W_CVO_SB
CMP r1,r0
JMP[EQ] @cvo_d
LD r1,r0,#W_CVO_TB
LD r2,r0,#W_CVO_SB
CMP r1,r2
JMP[EQ] @cvo_d
LD r1,r0,#W_CVO_SB
LD r2,r0,#W_CVO_TB
CALL @class_base_offset
CMPS r1,r0
JMP[LT] @cvo_d
ST r1,r0,#W_CVO_OFF
cvo_d:
LD r1,r0,#W_CVO_OFF
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_pair_add_offset: r1=byte offset; add to the low word of the pointer/
; reference pair on top of the eval stack (no-op when offset is 0)
emit_pair_add_offset:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_PAO_OFF
CMP r1,r0
JMP[EQ] @epao_d
LA r1,#I_PUSH
LD r2,r0,#W_PAO_OFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
epao_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; effective_member_access: r1=lookup class L, r2=declaring class C,
; r3=original member access (0 public, 1 private, 2 protected) ->
; r1=packed ((level << 24) | owner class type).  Composes the base access
; specifiers along the L..C inheritance path; a private edge turns public/
; protected members into private members of the derived class.
effective_member_access:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -5 r15, -4 L, -3 C, -2 access, -1 base index
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
CMP r1,r2
JMP[NE] @ema_recurse
; base case: original access, owner declaring class
ADDI r3,r14,-2
LD r1,r3,0
SHL r1,r1,24
ADDI r3,r14,-3
LD r2,r3,0
LA r3,0xFFFFFF
BOOL.8 r2,r2,r3
BOOL.14 r1,r1,r2
JMP @ema_d
ema_recurse:
ADDI r3,r14,-4
LD r1,r3,0
CALL @base_count
ADDI r3,r14,-1
LD r2,r3,0
CMP r2,r1
JMP[GE] @ema_notfound
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @ema_notfound
LD r1,r1,0
ST r1,r0,#W_EA_BT
ADDI r3,r14,-3
LD r2,r3,0
CALL @class_derives_from
CMP r1,r0
JMP[EQ] @ema_next
; recurse through the matching base branch
LD r1,r0,#W_EA_BT
ADDI r3,r14,-3
LD r2,r3,0
ADDI r3,r14,-2
LD r3,r3,0
CALL @effective_member_access
ST r1,r0,#W_EA_PACK
; edge access is the access specifier of L's direct base record
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @base_rec
LD r1,r1,1
ST r1,r0,#W_EA_EDGE
LD r1,r0,#W_EA_PACK
SHR r2,r1,24
ST r2,r0,#W_EA_LVL
LA r3,0xFFFFFF
BOOL.8 r1,r1,r3
ST r1,r0,#W_EA_OWN
LD r1,r0,#W_EA_LVL
CMP r1,r0
JMP[NE] @ema_notpub
; public member of base: apply this inheritance edge
LD r2,r0,#W_EA_EDGE
CMP r2,r0
JMP[NE] @ema_edge_restrict
MOVI r1,0
ST r1,r0,#W_EA_LVL
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_EA_OWN
JMP @ema_pack
ema_edge_restrict:
ST r2,r0,#W_EA_LVL
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_EA_OWN
JMP @ema_pack
ema_notpub:
LD r1,r0,#W_EA_LVL
MOVI r2,2
CMP r1,r2
JMP[NE] @ema_pack
; protected member of base: private edge makes it private of L
LD r2,r0,#W_EA_EDGE
CMP r2,r0
JMP[EQ] @ema_pack
MOVI r1,2
CMP r2,r1
JMP[EQ] @ema_pack
MOVI r1,1
ST r1,r0,#W_EA_LVL
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_EA_OWN
ema_pack:
LD r1,r0,#W_EA_LVL
SHL r1,r1,24
LD r2,r0,#W_EA_OWN
BOOL.14 r1,r1,r2
JMP @ema_d
ema_next:
ADDI r3,r14,-1
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @ema_recurse
ema_notfound:
ADDI r3,r14,-2
LD r1,r3,0
SHL r1,r1,24
ADDI r3,r14,-4
LD r2,r3,0
LA r3,0xFFFFFF
BOOL.8 r2,r2,r3
BOOL.14 r1,r1,r2
ema_d:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; class_derives_from: r1=derived type, r2=base type -> 1 if equal or
; the single-inheritance chain includes base.
class_derives_from:
ST r15,r14,0
ADD r14,r14,r13
CALL @class_base_offset
CMPS r1,r0
JMP[LT] @cdrf_no
MOVI r1,1
JMP @cdrf_d
cdrf_no:
MOVI r1,0
cdrf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; base_conv_check: r1=target type, r2=source type.  When an implicit or
; explicit static conversion (pointer cast or reference binding) converts a
; derived object/pointer to a base class, apply the composed base-specifier
; accessibility rules; reject inaccessible conversions with error 88.
base_conv_check:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_BCV_TGT
ST r2,r0,#W_BCV_SRC
LD r1,r0,#W_BCV_TGT
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @bcc_ptr_mode
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @bcc_d
MOVI r1,2
ST r1,r0,#W_BCV_KIND
JMP @bcc_tb
bcc_ptr_mode:
MOVI r1,1
ST r1,r0,#W_BCV_KIND
bcc_tb:
LD r1,r0,#W_BCV_TGT
CALL @ty_base
ST r1,r0,#W_BCV_TB
LD r1,r0,#W_BCV_KIND
MOVI r2,1
CMP r1,r2
JMP[EQ] @bcc_src_ptr
; reference binding: source is the referent class or a source TY_REF
LD r1,r0,#W_BCV_SRC
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @bcc_src_self
LD r1,r0,#W_BCV_SRC
CALL @ty_base
ST r1,r0,#W_BCV_SB
JMP @bcc_cmp
bcc_src_self:
LD r1,r0,#W_BCV_SRC
ST r1,r0,#W_BCV_SB
JMP @bcc_cmp
bcc_src_ptr:
LD r1,r0,#W_BCV_SRC
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @bcc_d
LD r1,r0,#W_BCV_SRC
CALL @ty_base
ST r1,r0,#W_BCV_SB
bcc_cmp:
LD r1,r0,#W_BCV_TB
LD r2,r0,#W_BCV_SB
CMP r1,r2
JMP[EQ] @bcc_d
LD r1,r0,#W_BCV_SB
LD r2,r0,#W_BCV_TB
CALL @class_derives_from
CMP r1,r0
JMP[EQ] @bcc_d
; effective access of an invented public member of the target base
LD r1,r0,#W_BCV_SB
LD r2,r0,#W_BCV_TB
MOVI r3,0
CALL @effective_member_access
ST r1,r0,#W_BCV_PACK
SHR r2,r1,24
CMP r2,r0
JMP[EQ] @bcc_d
ST r2,r0,#W_BCV_LVL
LA r3,0xFFFFFF
BOOL.8 r1,r1,r3
ST r1,r0,#W_BCV_OWN
LD r2,r0,#W_CURTHIS
LD r3,r0,#W_BCV_OWN
CMP r2,r3
JMP[EQ] @bcc_d
LD r1,r0,#W_BCV_OWN
CALL @friend_allowed
CMP r1,r0
JMP[NE] @bcc_d
LD r1,r0,#W_BCV_LVL
MOVI r2,2
CMP r1,r2
JMP[NE] @bcc_bad
LD r1,r0,#W_CURTHIS
LD r2,r0,#W_BCV_OWN
CALL @class_derives_from
CMP r1,r0
JMP[NE] @bcc_d
bcc_bad:
MOVI r1,88
CALL @p_err
bcc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; friend_allowed: r1=owner class type id -> r1=1 if current class/function
; is a friend of the owner class
friend_allowed:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_FR_OWNER
LD r1,r0,#W_CURTHIS
CMP r1,r0
JMP[EQ] @fa_func
; current context is a method in class W_CURTHIS: find its tag symbol name
ST r0,r0,#W_FR_I
fa_cl_l:
LD r1,r0,#W_FR_I
LD r2,r0,#W_SYMUSED
CMP r1,r2
JMP[GE] @fa_no
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_KIND
MOVI r5,#SK_TYPE
CMP r4,r5
JMP[NE] @fa_cl_next
LD r4,r3,#SY_TYPE
LD r5,r0,#W_CURTHIS
CMP r4,r5
JMP[NE] @fa_cl_next
LD r4,r3,#SY_HASH
ST r4,r0,#W_FR_HASH
LD r4,r3,#SY_LEN
ST r4,r0,#W_FR_LEN
ST r0,r0,#W_FR_KIND
JMP @fa_scan_start
fa_cl_next:
LD r1,r0,#W_FR_I
ADD r1,r1,r13
ST r1,r0,#W_FR_I
JMP @fa_cl_l
fa_func:
; free function context uses the current function symbol's name
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[EQ] @fa_no
CALL @sym_entry
LD r2,r1,#SY_KIND
MOVI r3,#SK_FUNC
CMP r2,r3
JMP[NE] @fa_no
LD r2,r1,#SY_HASH
ST r2,r0,#W_FR_HASH
LD r2,r1,#SY_LEN
ST r2,r0,#W_FR_LEN
MOVI r1,1
ST r1,r0,#W_FR_KIND
fa_scan_start:
LD r2,r0,#W_FRIEND_N
ST r2,r0,#W_FR_I
fa_l:
LD r1,r0,#W_FR_I
CMP r1,r0
JMP[EQ] @fa_no
SUB r1,r1,r13
ST r1,r0,#W_FR_I
SHL r2,r1,2
LA r3,#NCC_FRIENDS
ADD r3,r3,r2
LD r4,r3,0
LD r5,r0,#W_FR_OWNER
CMP r4,r5
JMP[NE] @fa_l
LD r4,r3,1
LD r5,r0,#W_FR_KIND
CMP r4,r5
JMP[NE] @fa_l
LD r4,r3,2
LD r5,r0,#W_FR_HASH
CMP r4,r5
JMP[NE] @fa_l
LD r4,r3,3
LD r5,r0,#W_FR_LEN
CMP r4,r5
JMP[NE] @fa_l
MOVI r1,1
JMP @fa_d
fa_no:
MOVI r1,0
fa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- C++ conversion operators --------------------------------------
; conv_tok_set: r1=type id -> W_TKA synthetic method name token
; "cv" followed by 4 uppercase hex digits of the type id.
conv_tok_set:
ADD r5,r1,r0
MOVI r2,3
ST r2,r0,#W_TKA+#TK_KIND
ST r0,r0,#W_TKA+#TK_VAL
MOVI r2,6
ST r2,r0,#W_TKA+#TK_LEN
LA r2,0x00007663
; byte 2: type>>12 nibble
SHR r3,r5,12
MOVI r4,15
BOOL.8 r3,r3,r4
MOVI r4,10
CMP r3,r4
JMP[LT] @cts_d0
ADDI r3,r3,55
JMP @cts_s0
cts_d0:
ADDI r3,r3,48
cts_s0:
SHL r3,r3,16
BOOL.14 r2,r2,r3
; byte 3: type>>8 nibble
SHR r3,r5,8
MOVI r4,15
BOOL.8 r3,r3,r4
MOVI r4,10
CMP r3,r4
JMP[LT] @cts_d1
ADDI r3,r3,55
JMP @cts_s1
cts_d1:
ADDI r3,r3,48
cts_s1:
SHL r3,r3,24
BOOL.14 r2,r2,r3
LA r6,#W_TKA+#TK_TEXT
ST r2,r6,0
; word 1 byte 0: type>>4 nibble, byte 1: type nibble
MOVI r2,0
SHR r3,r5,4
MOVI r4,15
BOOL.8 r3,r3,r4
MOVI r4,10
CMP r3,r4
JMP[LT] @cts_d2
ADDI r3,r3,55
JMP @cts_s2
cts_d2:
ADDI r3,r3,48
cts_s2:
BOOL.14 r2,r2,r3
MOVI r4,15
BOOL.8 r3,r5,r4
MOVI r4,10
CMP r3,r4
JMP[LT] @cts_d3
ADDI r3,r3,55
JMP @cts_s3
cts_d3:
ADDI r3,r3,48
cts_s3:
SHL r3,r3,8
BOOL.14 r2,r2,r3
ST r2,r6,1
MOVI r2,0
ST r2,r6,2
RET

; pss_convop_try: current token "operator" followed by a type (not '='):
; parse a conversion operator declaration/definition, synthesize the
; cv<type> method name, and defer/direct-emit it as a zero-argument method.
pss_convop_try:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pcv_no
LA r2,@ncc_s_operator
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pcv_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcv_peek_ok
LD r1,r0,#W_TKB+1
MOVI r2,#P_ASSIGN
CMP r1,r2
JMP[EQ] @pcv_no
pcv_peek_ok:
CALL @p_adv
CALL @p_typespec
ST r1,r0,#W_STYPE
CALL @p_ptr_suffix
ST r1,r0,#W_STYPE
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcv_bad
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pcv_bad
; nested class: emit directly; top-level: defer body replay
LD r1,r0,#W_STYPE
CALL @conv_res_add
LD r1,r0,#W_SSDEPTH
MOVI r2,1
CMP r1,r2
JMP[NE] @pcv_direct
CALL @p_lex_save
; build modified snapshot state: current token name = synthetic cv token,
; lookahead token = '(' for p_func to consume after the method name
LD r1,r0,#W_STYPE
CALL @conv_tok_set
LA r1,#W_TKB
LA r2,#ISO_SAVE+5
MOVI r3,#TKSZ
CALL @tok_copy
MOVI r1,1
ST r1,r0,#W_HAVE
; allocate defer record
LD r1,r0,#W_DEFER_N
MOVI r2,#NCC_DEFERMAX
CMP r1,r2
JMP[LT] @pcv_room
MOVI r1,27
CALL @p_err
pcv_room:
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_DEFER
ADD r2,r3,r2
ST r2,r0,#W_DEFER_ENT
ADD r1,r2,r0
CALL @snap_save
LD r2,r0,#W_DEFER_ENT
LD r1,r0,#W_STRUCTID
ST r1,r2,149
LD r1,r0,#W_STYPE
ST r1,r2,150
LD r1,r0,#W_ACCESS
ST r1,r2,151
ST r0,r2,152
LD r3,r0,#W_VIRT_DECL
ST r3,r2,155
LD r3,r0,#W_DECL_EXPLICIT
ST r3,r2,156
LD r1,r0,#W_DEFER_N
ADD r1,r1,r13
ST r1,r0,#W_DEFER_N
; restore real parser state at '(' and skip this member's tokens
CALL @p_lex_restore
MOVI r1,0
ST r1,r0,#W_DEFER_KINDS
CALL @defer_skip_member
LD r2,r0,#W_DEFER_ENT
ST r1,r2,153
MOVI r1,1
JMP @pcv_d
pcv_direct:
LA r1,#W_TKB
LA r2,#W_TKA
CALL @tok_copy
LD r1,r0,#W_STYPE
CALL @conv_tok_set
MOVI r1,1
ST r1,r0,#W_HAVE
LD r1,r0,#W_STRUCTID
LD r2,r0,#W_STYPE
CALL @p_method_define
LD r1,r0,#W_LASTFUNC
CALL @sym_entry
LD r2,r0,#W_ACCESS
ST r2,r1,#SY_CLS
LD r2,r0,#W_DECL_EXPLICIT
CMP r2,r0
JMP[EQ] @pcv_dir_noexp
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
pcv_dir_noexp:
MOVI r1,1
JMP @pcv_d
pcv_bad:
MOVI r1,23
CALL @p_err
pcv_no:
MOVI r1,0
pcv_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; conv_res_add: r1=result type -> record its base type id in NCC_CVRES
; (deduplicated) so conversion-operator scans only probe declared results.
conv_res_add:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CV_SBASE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @cra_have
LD r1,r0,#W_CV_SBASE
CALL @ty_base
ST r1,r0,#W_CV_SBASE
cra_have:
LD r1,r0,#W_CV_SBASE
LD r2,r0,#W_CVRES_N
MOVI r3,0
cra_l:
CMP r3,r2
JMP[GE] @cra_add
LA r4,#NCC_CVRES
ADD r4,r4,r3
LD r5,r4,0
CMP r5,r1
JMP[EQ] @cra_d
ADD r3,r3,r13
JMP @cra_l
cra_add:
MOVI r4,#NCC_CVRESMAX
CMP r2,r4
JMP[GE] @cra_d
LA r4,#NCC_CVRES
ADD r4,r4,r2
ST r1,r4,0
ADD r2,r2,r13
ST r2,r0,#W_CVRES_N
cra_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; try_user_conv_op: r1=target type, r2=source type.  When source is a class
; with a conversion operator matching target, emit the conversion call on the
; source object lvalue on the eval stack and leave the converted value.
try_user_conv_op:
ST r15,r14,0
ADD r14,r14,r13
LD r3,r0,#W_CV_RCCONST
ST r3,r14,0
ADD r14,r14,r13
LD r3,r0,#W_CV_CONSTMIS
ST r3,r14,0
ADD r14,r14,r13
LD r3,r0,#W_LCONST
ST r3,r0,#W_CV_RCCONST
ST r0,r0,#W_CV_CONSTMIS
ST r1,r0,#W_CV_TGT
ST r2,r0,#W_CV_SRC
; reference-typed source expressions refer to their class object
LD r1,r0,#W_CV_SRC
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tuc_src_norm_done
LD r1,r0,#W_CV_SRC
CALL @ty_base
ST r1,r0,#W_CV_SRC
tuc_src_norm_done:
; source must be struct/class
LD r1,r0,#W_CV_SRC
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tuc_no
; target must not be array (class/union/reference conversion targets allowed)
LD r1,r0,#W_CV_TGT
CALL @ty_kind
ST r1,r0,#W_CV_TK
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @tuc_no
; save parser token; try exact cv<target> first, then scan builtin
; conversion-operator result types that standard-convert to target
LA r1,#NCC_CVTOK
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
ST r1,r0,#W_CV_SYM
ST r0,r0,#W_CV_OTY
ST r0,r0,#W_CV_TIE
ST r0,r0,#W_CV_FB
LD r1,r0,#W_CV_TGT
CALL @conv_tok_set
LD r1,r0,#W_CV_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @tuc_scan_check
; exact cv<target> found: in an implicit context skip an explicit candidate
; (saving it as fallback) so an implicit conversion operator can win; an
; explicit cast context accepts the exact explicit operator directly
LD r1,r0,#W_CONV_EXPLICIT
CMP r1,r0
JMP[NE] @tuc_exact_hit
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @tuc_exact_hit
MOVI r1,1
ST r1,r0,#W_CV_FB
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CV_FSYM
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_CV_FSCAN
LD r1,r0,#W_CV_TGT
ST r1,r0,#W_CV_FOTY
JMP @tuc_scan_check
tuc_scan_check:
; reference targets scan class/union referents; other targets scan so
; class-valued conversion-operator results can chain to target classes
LD r1,r0,#W_CV_TK
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tuc_scan
LD r1,r0,#W_CV_TGT
CALL @ty_base
ST r1,r0,#W_CV_RBASE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tuc_scan
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tuc_scan
JMP @tuc_restore
tuc_exact_hit:
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CV_SYM
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_CV_SCAN
LD r1,r0,#W_CV_TGT
ST r1,r0,#W_CV_OTY
JMP @tuc_restore
tuc_scan:
; one user-defined conversion per sequence while ranking declared results
MOVI r1,1
ST r1,r0,#W_CCQ_DEPTH
ST r0,r0,#W_CV_IDX
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
ST r1,r0,#W_CV_BEST
; a prvalue conversion-operator result cannot bind to a non-const lvalue ref
LD r1,r0,#W_CV_TGT
CALL @ty_is_nonconst_lref
CMP r1,r0
JMP[NE] @tuc_rstart
tuc_scan_l:
LD r1,r0,#W_CV_IDX
LD r2,r0,#W_CVRES_N
CMPS r1,r2
JMP[GE] @tuc_scan_done
LA r3,#NCC_CVRES
ADD r3,r3,r1
LD r1,r3,0
ST r1,r0,#W_CV_I
; value-returning conversion operator
LD r1,r0,#W_CV_I
CALL @conv_tok_set
LD r1,r0,#W_CV_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @tuc_scan_next
; implicit conversion contexts skip explicit conversion operators
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @tuc_scan_exp_ok
LD r1,r0,#W_CONV_EXPLICIT
CMP r1,r0
JMP[NE] @tuc_scan_exp_ok
; remember a viable explicit candidate as fallback for !C005D
LD r1,r0,#W_CV_FB
CMP r1,r0
JMP[NE] @tuc_scan_next
LD r1,r0,#W_ARG_RVAL
ST r1,r0,#W_TUC_RVAL
MOVI r1,1
ST r1,r0,#W_ARG_RVAL
LD r1,r0,#W_CV_I
LD r2,r0,#W_CV_TGT
CALL @ty_match_score
ST r1,r0,#W_TUC_SCORE
LD r1,r0,#W_TUC_RVAL
ST r1,r0,#W_ARG_RVAL
LD r1,r0,#W_TUC_SCORE
CMPS r1,r0
JMP[LT] @tuc_scan_next
MOVI r1,1
ST r1,r0,#W_CV_FB
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CV_FSYM
LD r1,r0,#W_CV_I
ST r1,r0,#W_CV_FOTY
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_CV_FSCAN
JMP @tuc_scan_next
tuc_scan_exp_ok:
; a conversion operator value result is a prvalue; rank it as an rvalue
LD r1,r0,#W_ARG_RVAL
ST r1,r0,#W_TUC_RVAL
MOVI r1,1
ST r1,r0,#W_ARG_RVAL
LD r1,r0,#W_CV_I
LD r2,r0,#W_CV_TGT
CALL @ty_match_score
ST r1,r0,#W_TUC_SCORE
LD r1,r0,#W_TUC_RVAL
ST r1,r0,#W_ARG_RVAL
LD r1,r0,#W_TUC_SCORE
CMPS r1,r0
JMP[LT] @tuc_scan_next
LD r2,r0,#W_CV_BEST
CMPS r1,r2
JMP[GT] @tuc_scan_take
JMP[LT] @tuc_scan_next
; equal best rank: a distinct implicit conversion operator is ambiguous
LD r2,r0,#W_MT_SYM
LD r3,r0,#W_CV_SYM
CMP r2,r3
JMP[EQ] @tuc_scan_next
MOVI r1,1
ST r1,r0,#W_CV_TIE
JMP @tuc_scan_next
tuc_scan_take:
ST r1,r0,#W_CV_BEST
ST r0,r0,#W_CV_TIE
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CV_SYM
LD r1,r0,#W_CV_I
ST r1,r0,#W_CV_OTY
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_CV_SCAN
tuc_scan_next:
LD r1,r0,#W_CV_IDX
ADD r1,r1,r13
ST r1,r0,#W_CV_IDX
JMP @tuc_scan_l
tuc_scan_done:
; second pass: reference conversion operators (operator T&/T&&)
tuc_rstart:
ST r0,r0,#W_CV_IDX
tuc_rscan_l:
LD r1,r0,#W_CV_IDX
LD r2,r0,#W_CVRES_N
CMPS r1,r2
JMP[GE] @tuc_rscan_done
LA r3,#NCC_CVRES
ADD r3,r3,r1
LD r1,r3,0
ST r1,r0,#W_CV_I
LD r1,r0,#W_CV_I
CALL @ty_ref
ST r1,r0,#W_CV_RTY
LD r1,r0,#W_CV_RTY
CALL @conv_tok_set
LD r1,r0,#W_CV_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @tuc_rscan_next
; implicit conversion contexts skip explicit conversion operators
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @tuc_rscan_exp_ok
LD r1,r0,#W_CONV_EXPLICIT
CMP r1,r0
JMP[NE] @tuc_rscan_exp_ok
; remember a viable explicit reference candidate as fallback for !C005D
LD r1,r0,#W_CV_FB
CMP r1,r0
JMP[NE] @tuc_rscan_next
LD r1,r0,#W_CV_I
LD r2,r0,#W_CV_TGT
CALL @ty_match_score
CMPS r1,r0
JMP[LT] @tuc_rscan_next
MOVI r1,1
ST r1,r0,#W_CV_FB
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CV_FSYM
LD r1,r0,#W_CV_RTY
ST r1,r0,#W_CV_FOTY
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_CV_FSCAN
JMP @tuc_rscan_next
tuc_rscan_exp_ok:
LD r1,r0,#W_CV_I
LD r2,r0,#W_CV_TGT
CALL @ty_match_score
CMPS r1,r0
JMP[LT] @tuc_rscan_next
; slightly below an equivalent value-returning conversion operator
SUB r1,r1,r13
LD r2,r0,#W_CV_BEST
CMPS r1,r2
JMP[GT] @tuc_rscan_take
JMP[LT] @tuc_rscan_next
; equal best rank: a distinct reference conversion operator is ambiguous
LD r2,r0,#W_MT_SYM
LD r3,r0,#W_CV_SYM
CMP r2,r3
JMP[EQ] @tuc_rscan_next
MOVI r1,1
ST r1,r0,#W_CV_TIE
JMP @tuc_rscan_next
tuc_rscan_take:
ST r1,r0,#W_CV_BEST
ST r0,r0,#W_CV_TIE
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CV_SYM
LD r1,r0,#W_CV_RTY
ST r1,r0,#W_CV_OTY
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_CV_SCAN
tuc_rscan_next:
LD r1,r0,#W_CV_IDX
ADD r1,r1,r13
ST r1,r0,#W_CV_IDX
JMP @tuc_rscan_l
tuc_rscan_done:
tuc_restore:
LA r1,#W_TKA
LA r2,#NCC_CVTOK
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ST r0,r0,#W_CCQ_DEPTH
; probe mode: report whether an implicit conversion-operator candidate exists
; without restoring an explicit fallback or emitting diagnostics/IR
LD r1,r0,#W_CV_PROBE
CMP r1,r0
JMP[EQ] @tuc_not_probe
ST r0,r0,#W_CV_PROBE
LD r1,r0,#W_CV_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @tuc_probe_no
MOVI r1,1
JMP @tuc_d
tuc_probe_no:
MOVI r1,0
JMP @tuc_d
tuc_not_probe:
; if no implicit conversion was found, fall back to the remembered explicit
; exact operator so the existing !C005D diagnostic reports the implicit use
LD r1,r0,#W_CV_FB
CMP r1,r0
JMP[EQ] @tuc_fb_done
LD r1,r0,#W_CV_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @tuc_fb_done
LD r1,r0,#W_CV_FSYM
ST r1,r0,#W_CV_SYM
LD r1,r0,#W_CV_FSCAN
ST r1,r0,#W_CV_SCAN
LD r1,r0,#W_CV_FOTY
ST r1,r0,#W_CV_OTY
tuc_fb_done:
LD r1,r0,#W_CV_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @tuc_no
; distinct conversion operators tied for the best implicit conversion rank
LD r1,r0,#W_CV_TIE
CMP r1,r0
JMP[EQ] @tuc_no_tie
; during direct free-call argument parsing the tentative overload may still
; be replaced by overload resolution: defer the diagnostic to the call site
LD r1,r0,#W_CALLFTYPE
CMP r1,r0
JMP[NE] @tuc_tie_report
LD r1,r0,#W_CALL_DEPTH
CMP r1,r0
JMP[EQ] @tuc_tie_report
SUB r1,r1,r13
LA r2,#NCC_CVFLAGS
ADD r2,r2,r1
MOVI r3,1
ST r3,r2,0
JMP @tuc_no_tie
tuc_tie_report:
MOVI r1,97
CALL @p_err
tuc_no_tie:
; restore selected method lookup state for receiver adjust/emit
LD r1,r0,#W_CV_SYM
ST r1,r0,#W_MT_SYM
LD r1,r0,#W_CV_SCAN
ST r1,r0,#W_MT_SCAN
LD r1,r0,#W_CV_SRC
ST r1,r0,#W_MT_LOOKUP
; explicit conversion operators are only usable in explicit casts
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @tuc_exp_ok
LD r1,r0,#W_CONV_EXPLICIT
CMP r1,r0
JMP[NE] @tuc_exp_ok
MOVI r1,93
CALL @p_err
tuc_exp_ok:
; normalize receiver lvalue to a pointer pair on the eval stack
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @tuc_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
tuc_pair:
CALL @emit_method_this_adjust
; virtual dispatch if the selected conversion operator is virtual
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x20000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @tuc_direct
LD r1,r0,#W_CV_SRC
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @tuc_direct
LD r2,r1,1
ST r2,r0,#W_VP_VPTR
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r1,r1,#SY_AUX
ST r1,r0,#W_VP_SLOT
LD r2,r0,#W_VP_VPTR
SHL r2,r2,16
BOOL.14 r1,r1,r2
MOVI r2,512
BOOL.14 r1,r1,r2
ST r1,r0,#W_VP_PACK
LA r1,#I_VCALL
LD r2,r0,#W_VP_PACK
CALL @ir_emit
JMP @tuc_emit_done
tuc_direct:
LA r1,#I_CALL
LD r2,r0,#W_MT_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
tuc_emit_done:
; reference conversion result is a referent address pair (lvalue/xvalue)
LD r1,r0,#W_CV_TGT
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @tuc_tgt_ref_prep
; class/union conversion result is target temporary address or converted base
LD r1,r0,#W_CV_TGT
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tuc_tgt_agg_prep
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tuc_tgt_agg_prep
LD r1,r0,#W_CV_OTY
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @tuc_val_from_ref
LD r1,r0,#W_CV_OTY
ST r1,r0,#W_ETYPE
; chain operator result through standard conversion to requested target
LD r2,r0,#W_CV_TGT
CMP r1,r2
JMP[EQ] @tuc_conv_done
LD r1,r0,#W_CV_TGT
CALL @px_cast_stack
LD r1,r0,#W_CV_TGT
ST r1,r0,#W_ETYPE
JMP @tuc_conv_done
tuc_val_from_ref:
; reference-returning conversion operator: load referent value then convert
LD r1,r0,#W_CV_OTY
CALL @ty_base
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
ST r0,r0,#W_LBIT
CALL @p_emit_rv
LD r1,r0,#W_CV_TGT
CALL @px_cast_stack
LD r1,r0,#W_CV_TGT
ST r1,r0,#W_ETYPE
tuc_conv_done:
MOVI r1,1
JMP @tuc_d
tuc_tgt_ref_prep:
; target is a reference; chain operator result to the target base subobject
LD r1,r0,#W_CV_TGT
CALL @ty_base
ST r1,r0,#W_CV_RBASE
LD r1,r0,#W_CV_OTY
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @tuc_tref_refres
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tuc_tref_valres
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tuc_tref_valres
JMP @tuc_tgt_ref
tuc_tref_refres:
LD r1,r0,#W_CV_OTY
LD r2,r0,#W_CV_TGT
CMP r1,r2
JMP[EQ] @tuc_tgt_ref
LD r1,r0,#W_CV_TGT
LD r2,r0,#W_CV_OTY
CALL @base_conv_check
LD r1,r0,#W_CV_TGT
LD r2,r0,#W_CV_OTY
CALL @base_conv_offset
CALL @emit_pair_add_offset
JMP @tuc_tgt_ref
tuc_tref_valres:
; class value result: register temp, widen to pair, adjust base subobject
LD r1,r0,#W_CV_OTY
LD r2,r0,#W_CV_RBASE
CMP r1,r2
JMP[EQ] @tuc_tref_valok
LD r1,r0,#W_CV_TGT
LD r2,r0,#W_CV_OTY
CALL @base_conv_check
tuc_tref_valok:
LD r1,r0,#W_CV_OTY
CALL @temp_register_runtime
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_CV_OTY
LD r2,r0,#W_CV_RBASE
CMP r1,r2
JMP[EQ] @tuc_tgt_ref
LD r1,r0,#W_CV_TGT
LD r2,r0,#W_CV_OTY
CALL @base_conv_offset
CALL @emit_pair_add_offset
JMP @tuc_tgt_ref
tuc_tgt_agg_prep:
; class/union target: exact value result uses normal temp registration
LD r1,r0,#W_CV_OTY
LD r2,r0,#W_CV_TGT
CMP r1,r2
JMP[EQ] @tuc_tgt_agg
LD r1,r0,#W_CV_TGT
CALL @ty_ref
ST r1,r0,#W_CV_RBASE
LD r1,r0,#W_CV_OTY
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @tuc_tagg_refres
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tuc_tagg_valres
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tuc_tagg_valres
JMP @tuc_tgt_agg
tuc_tagg_refres:
; reference result: adjust pair to target base and drop high word
LD r1,r0,#W_CV_RBASE
LD r2,r0,#W_CV_OTY
CALL @base_conv_check
LD r1,r0,#W_CV_RBASE
LD r2,r0,#W_CV_OTY
CALL @base_conv_offset
CALL @emit_pair_add_offset
LA r1,#I_POP
CALL @ir_op
JMP @tuc_tgt_agg_noreg
tuc_tagg_valres:
; derived class value result: temp cleanup for source, adjust to base
LD r1,r0,#W_CV_RBASE
LD r2,r0,#W_CV_OTY
CALL @base_conv_check
LD r1,r0,#W_CV_OTY
CALL @temp_register_runtime
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_CV_RBASE
LD r2,r0,#W_CV_OTY
CALL @base_conv_offset
CALL @emit_pair_add_offset
LA r1,#I_POP
CALL @ir_op
JMP @tuc_tgt_agg_noreg
tuc_tgt_agg_noreg:
LD r1,r0,#W_CV_TGT
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,1
ST r1,r0,#W_LVAL
ST r1,r0,#W_RVAL
MOVI r1,1
JMP @tuc_d
tuc_tgt_agg:
LD r1,r0,#W_CV_TGT
CALL @temp_register_runtime
LD r1,r0,#W_CV_TGT
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,1
ST r1,r0,#W_LVAL
ST r1,r0,#W_RVAL
MOVI r1,1
JMP @tuc_d
tuc_tgt_ref:
LD r1,r0,#W_CV_TGT
CALL @ty_base
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
LD r1,r0,#W_CV_TGT
CALL @ty_is_rref
CMP r1,r0
JMP[EQ] @tuc_tref_lval
LD r1,r0,#W_CV_TGT
ST r1,r0,#W_ETYPE
tuc_tref_lval:
ST r0,r0,#W_RVAL
MOVI r1,2
ST r1,r0,#W_LVAL
ST r0,r0,#W_LBIT
MOVI r1,1
JMP @tuc_d
tuc_no:
MOVI r1,0
tuc_d:
; a const receiver that only matched non-const conversion operators fails
CMP r1,r0
JMP[NE] @tuc_d_restore
LD r2,r0,#W_CV_CONSTMIS
CMP r2,r0
JMP[EQ] @tuc_d_restore
LD r2,r0,#W_CV_PROBE
CMP r2,r0
JMP[NE] @tuc_d_restore
MOVI r1,72
CALL @p_err
MOVI r1,0
tuc_d_restore:
ADDI r14,r14,-1
LD r3,r14,0
ST r3,r0,#W_CV_CONSTMIS
ADDI r14,r14,-1
LD r3,r14,0
ST r3,r0,#W_CV_RCCONST
SUB r14,r14,r13
LD r15,r14,0
RET

; conv_path_guard: r1=target type, r2=source type.  For a class source and a
; class (or reference-to-class) target, probe implicit conversion-operator and
; converting-constructor candidates without emitting IR or diagnostics.
; Returns 1 when only the conversion-operator path is implicit-viable, 2 when
; only the converting-constructor path is implicit-viable, 0 when neither (or
; both explicit-only) applies, and reports !C0061 when both implicit paths are
; viable.  Parser/overload/lookup scratch and probe flags are restored.
conv_path_guard:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CVP_TGT
ST r2,r0,#W_CVP_SRC
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_CVP_MTSP
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_CVP_MSCN
LD r1,r0,#W_MT_LOOKUP
ST r1,r0,#W_CVP_MLKP
LD r1,r0,#W_MT_RET
ST r1,r0,#W_CVP_MRET
LD r1,r0,#W_CTOR_IMPLICIT
ST r1,r0,#W_CVP_IMP
LD r1,r0,#W_CCQ_DEPTH
ST r1,r0,#W_CVP_DEP
LD r1,r0,#W_CONV_EXPLICIT
ST r1,r0,#W_CVP_EXP
ST r0,r0,#W_CONV_EXPLICIT
; normalize a reference source type to its referent class type
LD r1,r0,#W_CVP_SRC
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @cpg_src_norm_done
LD r1,r0,#W_CVP_SRC
CALL @ty_base
ST r1,r0,#W_CVP_SRC
cpg_src_norm_done:
LD r1,r0,#W_CVP_SRC
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @cpg_none
; target must be a struct or reference to a struct
LD r1,r0,#W_CVP_TGT
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @cpg_tgt_ok
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @cpg_none
LD r1,r0,#W_CVP_TGT
CALL @ty_base
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @cpg_none
cpg_tgt_ok:
; normalize the target to its class type; identity and derived-to-base
; conversions use copy/move constructors, not conversion-operator vs
; converting-constructor ambiguity
LD r1,r0,#W_CVP_TGT
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @cpg_tbase_raw
LD r1,r0,#W_CVP_TGT
CALL @ty_base
JMP @cpg_tbase_ready
cpg_tbase_raw:
LD r1,r0,#W_CVP_TGT
cpg_tbase_ready:
ST r1,r0,#W_CVP_BASE
LD r2,r0,#W_CVP_SRC
CMP r1,r2
JMP[EQ] @cpg_none
LD r1,r0,#W_CVP_SRC
LD r2,r0,#W_CVP_BASE
CALL @class_derives_from
CMP r1,r0
JMP[NE] @cpg_none
; probe implicit conversion operators (read-only probe mode)
MOVI r1,1
ST r1,r0,#W_CV_PROBE
LD r1,r0,#W_CVP_TGT
LD r2,r0,#W_CVP_SRC
CALL @try_user_conv_op
ST r1,r0,#W_CVP_OP
ST r0,r0,#W_CV_PROBE
; converting constructors yield prvalues and cannot bind a non-const T&
LD r1,r0,#W_CVP_TGT
CALL @ty_is_nonconst_lref
CMP r1,r0
JMP[NE] @cpg_ct_zero
; probe implicit converting constructors for the target class
LA r3,#NCC_CCARG
LD r4,r0,#W_CVP_SRC
ST r4,r3,0
LD r1,r0,#W_CVP_BASE
MOVI r2,0
MOVI r3,1
LA r4,#NCC_CCARG
MOVI r5,1
ST r5,r0,#W_CTOR_IMPLICIT
ST r5,r0,#W_CCQ_DEPTH
ST r5,r0,#W_CTL_PROBE
CALL @sym_ctor_lookup_typed
ST r0,r0,#W_CTL_PROBE
LD r2,r0,#W_CVP_DEP
ST r2,r0,#W_CCQ_DEPTH
LD r2,r0,#W_CVP_IMP
ST r2,r0,#W_CTOR_IMPLICIT
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @cpg_ct_zero
MOVI r1,1
ST r1,r0,#W_CVP_CT
JMP @cpg_eval
cpg_ct_zero:
ST r0,r0,#W_CVP_CT
cpg_eval:
LD r1,r0,#W_CVP_OP
LD r2,r0,#W_CVP_CT
CMP r1,r0
JMP[EQ] @cpg_op_zero
CMP r2,r0
JMP[EQ] @cpg_set_op
; both implicit conversion paths are viable
MOVI r1,97
CALL @p_err
cpg_set_op:
MOVI r3,1
JMP @cpg_restore
cpg_op_zero:
CMP r2,r0
JMP[EQ] @cpg_none
MOVI r3,2
JMP @cpg_restore
cpg_none:
MOVI r3,0
cpg_restore:
ST r0,r0,#W_CTL_PROBE
ST r0,r0,#W_CV_PROBE
LD r1,r0,#W_CVP_MTSP
ST r1,r0,#W_MT_SYM
LD r1,r0,#W_CVP_MSCN
ST r1,r0,#W_MT_SCAN
LD r1,r0,#W_CVP_MLKP
ST r1,r0,#W_MT_LOOKUP
LD r1,r0,#W_CVP_MRET
ST r1,r0,#W_MT_RET
LD r1,r0,#W_CVP_IMP
ST r1,r0,#W_CTOR_IMPLICIT
LD r1,r0,#W_CVP_DEP
ST r1,r0,#W_CCQ_DEPTH
LD r1,r0,#W_CVP_EXP
ST r1,r0,#W_CONV_EXPLICIT
ADD r1,r3,r0
SUB r14,r14,r13
LD r15,r14,0
RET

; temp_register_runtime: r1=class type; a runtime object pointer is on top
; of the eval stack.  Registers a mode-2/3 cleanup entry with a per-frame or
; global guard word and preserves the object pointer on the eval stack.
temp_register_runtime:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: type -6, mode -5, slot -4, dtor -3, guard -2, guard-mode -1
ADDI r3,r14,-6
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @trr_d
ADDI r3,r14,-6
LD r1,r3,0
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @trr_have_dtor
ADDI r3,r14,-3
ST r0,r3,0
JMP @trr_after_dtor
trr_have_dtor:
ADDI r3,r14,-3
ST r1,r3,0
trr_after_dtor:
LD r2,r0,#W_TMPN
MOVI r3,128
CMP r2,r3
JMP[GE] @trr_d
; allocate runtime pointer slot and its per-invocation/global guard
LD r4,r0,#W_FUNCSYM
CMP r4,r0
JMP[EQ] @trr_gslot
LD r4,r0,#W_REF_STATIC
CMP r4,r0
JMP[NE] @trr_gslot
; frame pointer slot + frame guard slot at offset 80 + 4*index
CALL @arr_temp
ADDI r3,r14,-4
ST r1,r3,0
MOVI r1,2
ADDI r3,r14,-5
ST r1,r3,0
LD r2,r0,#W_TG_N
MOVI r3,32
CMP r2,r3
JMP[LT] @trr_tg_room
MOVI r1,71
CALL @p_err
trr_tg_room:
SHL r3,r2,2
ADDI r3,r3,80
ADDI r4,r14,-2
ST r3,r4,0
MOVI r1,1
ADDI r4,r14,-1
ST r1,r4,0
ADD r2,r2,r13
ST r2,r0,#W_TG_N
JMP @trr_slot_done
trr_gslot:
LD r1,r0,#W_GLOBP
MOVI r2,4
CALL @px_align_up
ADDI r3,r14,-4
ST r1,r3,0
ADD r2,r1,r0
ADDI r2,r2,4
LA r3,#C_GLOBEND
CMP r2,r3
JMP[LT] @trr_groom
MOVI r1,71
CALL @p_err
trr_groom:
ST r2,r0,#W_GLOBP
MOVI r1,3
ADDI r3,r14,-5
ST r1,r3,0
; allocate global guard word for the global pointer-slot entry
LD r1,r0,#W_GLOBP
MOVI r2,4
CALL @px_align_up
ADDI r3,r14,-2
ST r1,r3,0
ADD r2,r1,r0
ADDI r2,r2,4
LA r3,#C_GLOBEND
CMP r2,r3
JMP[LT] @trr_guard_ok
MOVI r1,71
CALL @p_err
trr_guard_ok:
ST r2,r0,#W_GLOBP
ADDI r3,r14,-1
ST r0,r3,0
trr_slot_done:
; preserve top pointer while storing it into the slot
LA r1,#I_DUP
CALL @ir_op
ADDI r3,r14,-5
LD r2,r3,0
MOVI r3,2
CMP r2,r3
JMP[NE] @trr_addr_g
ADDI r3,r14,-4
LD r1,r3,0
CALL @px_addr_l
JMP @trr_store
trr_addr_g:
ADDI r3,r14,-4
LD r1,r3,0
CALL @px_addr_g
trr_store:
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
; append 6-word entry [mode,slot,type,dtor,guard,gmode]
LD r2,r0,#W_TMPN
SHL r3,r2,2
ADD r3,r3,r2
ADD r3,r3,r2
LA r4,#NCC_TEMPS
ADD r4,r4,r3
ADDI r3,r14,-5
LD r5,r3,0
ST r5,r4,0
ADDI r3,r14,-4
LD r5,r3,0
ST r5,r4,1
ADDI r3,r14,-6
LD r5,r3,0
ST r5,r4,2
ADDI r3,r14,-3
LD r5,r3,0
ST r5,r4,3
ADDI r3,r14,-2
LD r5,r3,0
ST r5,r4,4
ADDI r3,r14,-1
LD r5,r3,0
ST r5,r4,5
ADD r2,r2,r13
ST r2,r0,#W_TMPN
; set runtime guard = 1
ADDI r3,r14,-1
LD r2,r3,0
CMP r2,r0
JMP[EQ] @trr_set_g
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_addr_l
JMP @trr_set_go
trr_set_g:
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_addr_g
trr_set_go:
LA r1,#I_PUSH
MOVI r2,1
CALL @ir_emit
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
trr_d:
ADDI r14,r14,-6
SUB r14,r14,r13
LD r15,r14,0
RET

; temp_register: r1=mode(0 frame,1 global), r2=base offset/address, r3=type.
; Registers a constructed class temporary with a user destructor as a pending
; full-expression cleanup using a frame-local guard for frame temporaries so
; recursive invocations at the same site have independent guards.
temp_register:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: mode -6, base -5, type -4, dtor -3, guard -2, guard-mode -1
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @treg_d
ADDI r3,r14,-4
LD r1,r3,0
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @treg_have_dtor
ADDI r3,r14,-3
ST r0,r3,0
JMP @treg_after_dtor
treg_have_dtor:
ADDI r3,r14,-3
ST r1,r3,0
treg_after_dtor:
LD r2,r0,#W_TMPN
MOVI r3,128
CMP r2,r3
JMP[GE] @treg_d
; allocate frame-local or global guard word according to temp mode
ADDI r3,r14,-6
LD r2,r3,0
CMP r2,r0
JMP[NE] @treg_gguard
LD r2,r0,#W_TG_N
MOVI r3,32
CMP r2,r3
JMP[LT] @treg_tg_room
MOVI r1,71
CALL @p_err
treg_tg_room:
SHL r3,r2,2
ADDI r3,r3,80
ADDI r4,r14,-2
ST r3,r4,0
MOVI r1,1
ADDI r4,r14,-1
ST r1,r4,0
ADD r2,r2,r13
ST r2,r0,#W_TG_N
JMP @treg_guard_ready
treg_gguard:
LD r1,r0,#W_GLOBP
MOVI r2,4
CALL @px_align_up
ADDI r3,r14,-2
ST r1,r3,0
ADD r2,r1,r0
ADDI r2,r2,4
LA r3,#C_GLOBEND
CMP r2,r3
JMP[LT] @treg_room
MOVI r1,71
CALL @p_err
treg_room:
ST r2,r0,#W_GLOBP
ADDI r3,r14,-1
ST r0,r3,0
treg_guard_ready:
; append 6-word entry [mode,base,type,dtor,guard,gmode]
LD r2,r0,#W_TMPN
SHL r3,r2,2
ADD r3,r3,r2
ADD r3,r3,r2
LA r4,#NCC_TEMPS
ADD r4,r4,r3
ADDI r3,r14,-6
LD r5,r3,0
ST r5,r4,0
ADDI r3,r14,-5
LD r5,r3,0
ST r5,r4,1
ADDI r3,r14,-4
LD r5,r3,0
ST r5,r4,2
ADDI r3,r14,-3
LD r5,r3,0
ST r5,r4,3
ADDI r3,r14,-2
LD r5,r3,0
ST r5,r4,4
ADDI r3,r14,-1
LD r5,r3,0
ST r5,r4,5
ADD r2,r2,r13
ST r2,r0,#W_TMPN
; set runtime guard = 1 at construction
ADDI r3,r14,-1
LD r2,r3,0
CMP r2,r0
JMP[EQ] @treg_set_g
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_addr_l
JMP @treg_set_go
treg_set_g:
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_addr_g
treg_set_go:
LA r1,#I_PUSH
MOVI r2,1
CALL @ir_emit
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
treg_d:
ADDI r14,r14,-6
SUB r14,r14,r13
LD r15,r14,0
RET

; temp_flush: emit destructor calls for pending temporaries newest-first and
; reset the pending list.  Balanced on the eval stack so surrounding values
; (conditions, return values) stay intact.
temp_flush:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TMPN
ST r1,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
tfl_l:
ADDI r3,r14,-3
LD r1,r3,0
CMPS r1,r0
JMP[LE] @tfl_done
SUB r1,r1,r13
ADDI r3,r14,-3
ST r1,r3,0
; entry = NCC_TEMPS + i*6
SHL r2,r1,2
ADD r2,r2,r1
ADD r2,r2,r1
LA r3,#NCC_TEMPS
ADD r3,r3,r2
ADDI r4,r14,-2
ST r3,r4,0
; check runtime guard (frame-local offset or global word); skip if zero
LD r2,r3,5
CMP r2,r0
JMP[EQ] @tfl_gchk_g
LD r1,r3,4
CALL @px_addr_l
JMP @tfl_gchk_ld
tfl_gchk_g:
LD r1,r3,4
CALL @px_addr_g
tfl_gchk_ld:
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ADDI r3,r14,-1
ST r2,r3,0
ADDI r3,r14,-2
LD r3,r3,0
LD r2,r3,3
CMP r2,r0
JMP[EQ] @tfl_implicit
; explicit user destructor: push this pair and call it
LD r2,r3,0
MOVI r4,2
CMP r2,r4
JMP[GE] @tfl_ptrslot
CMP r2,r0
JMP[NE] @tfl_global
LD r1,r3,1
CALL @emit_this_off
JMP @tfl_call
tfl_global:
LD r1,r3,1
CALL @px_addr_g
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @tfl_call
tfl_ptrslot:
CMP r2,r4
JMP[NE] @tfl_ps_g
LD r1,r3,1
CALL @px_addr_l
JMP @tfl_ps_ld
tfl_ps_g:
LD r1,r3,1
CALL @px_addr_g
tfl_ps_ld:
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
tfl_call:
ADDI r3,r14,-2
LD r3,r3,0
LD r2,r3,3
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
JMP @tfl_clr
tfl_implicit:
; no user destructor: destroy class-typed members/bases via DI override
LD r1,r0,#W_DI_ACTIVE
ST r1,r0,#W_TF_ODIA
LD r1,r0,#W_DI_MODE
ST r1,r0,#W_TF_ODIM
LD r1,r0,#W_DI_ADDR
ST r1,r0,#W_TF_ODID
MOVI r1,1
ST r1,r0,#W_DI_ACTIVE
ADDI r3,r14,-2
LD r3,r3,0
LD r2,r3,0
MOVI r4,2
CMP r2,r4
JMP[NE] @tfl_im_m3
MOVI r2,4
JMP @tfl_im_mset
tfl_im_m3:
MOVI r4,3
CMP r2,r4
JMP[NE] @tfl_im_mset
MOVI r2,5
tfl_im_mset:
ST r2,r0,#W_DI_MODE
LD r2,r3,1
ST r2,r0,#W_DI_ADDR
MOVI r1,0
ADDI r3,r14,-2
LD r3,r3,0
LD r2,r3,2
CALL @emit_dtors_at_this
LD r1,r0,#W_TF_ODIA
ST r1,r0,#W_DI_ACTIVE
LD r1,r0,#W_TF_ODIM
ST r1,r0,#W_DI_MODE
LD r1,r0,#W_TF_ODID
ST r1,r0,#W_DI_ADDR
tfl_clr:
; clear guard back to zero for future loop iterations/calls
ADDI r3,r14,-2
LD r3,r3,0
LD r2,r3,5
CMP r2,r0
JMP[EQ] @tfl_clr_g
LD r1,r3,4
CALL @px_addr_l
JMP @tfl_clr_go
tfl_clr_g:
LD r1,r3,4
CALL @px_addr_g
tfl_clr_go:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
; patch JZ past dtor/clear to here
CALL @ir_here
ADD r4,r1,r0
ADDI r3,r14,-1
LD r1,r3,0
ADD r2,r4,r0
CALL @ir_patch
JMP @tfl_l
tfl_done:
ST r0,r0,#W_TMPN
ADDI r14,r14,-3
SUB r14,r14,r13
LD r15,r14,0
RET

; try_conv_ctor_ref_lvalue: r1=target class type, r2=source lvalue type.
; Source lvalue address is on the eval stack (W_LVAL=1/2).  When the target
; has an implicit conversion constructor taking that source by reference,
; construct a temporary passing the original lvalue address pair so mutations
; propagate to the source object.  Returns 1 and leaves the temp class rvalue
; on the stack (W_ETYPE=W_LTYPE=target, W_LVAL=1), or 0 if not applicable.
try_conv_ctor_ref_lvalue:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CC_TGT
ST r2,r0,#W_CC_SRC
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @tcr_no
LD r1,r0,#W_CC_TGT
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tcr_no
LD r1,r0,#W_CC_SRC
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tcr_no
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tcr_no
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @tcr_no
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @tcr_no
; single user-defined conversion in conversion-constructor lookup
LD r1,r0,#W_CCQ_DEPTH
ST r1,r0,#W_CC_SDEP
MOVI r1,1
ST r1,r0,#W_CCQ_DEPTH
LD r1,r0,#W_CC_TGT
LD r2,r0,#W_CC_SRC
CALL @conv_ctor_lookup
LD r2,r0,#W_CC_SDEP
ST r2,r0,#W_CCQ_DEPTH
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @tcr_no
ST r1,r0,#W_CC_SYM
; selected parameter must be a reference
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r2,r2,3
ADD r1,r2,r0
CALL @ty_kind
MOVI r3,#TY_REF
CMP r1,r3
JMP[NE] @tcr_no
; bind the original lvalue only when the referenced base matches the source;
; a scalar/pointer base requiring a standard conversion falls back to the
; value conversion path (materializing a temporary)
LD r1,r0,#W_CC_SYM
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r2,r2,3
ADD r1,r2,r0
CALL @ty_base
LD r2,r0,#W_CC_SRC
CMP r1,r2
JMP[EQ] @tcr_bind_ok
ST r1,r0,#W_CC_PTY
CALL @ty_kind
CALL @kind_is_arith
CMP r1,r0
JMP[NE] @tcr_no
LD r1,r0,#W_CC_PTY
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @tcr_no
tcr_bind_ok:
LD r1,r0,#W_CC_TGT
CALL @check_not_abstract
; allocate temp object plus a 2-word scratch save area
LD r1,r0,#W_CC_TGT
CALL @ty_align
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_CC_TGT
CALL @ty_size
ST r1,r0,#W_TY_COUNT
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[EQ] @tcr_global
LD r1,r0,#W_REF_STATIC
CMP r1,r0
JMP[NE] @tcr_global
MOVI r1,0
ST r1,r0,#W_CC_MODE
LD r1,r0,#W_LOCALB
LD r2,r0,#W_TY_TMP
CALL @px_align_up
ST r1,r0,#W_CC_BASE
LD r1,r0,#W_TY_COUNT
MOVI r2,4
CALL @px_align_up
LD r2,r0,#W_CC_BASE
ADD r1,r1,r2
ST r1,r0,#W_CC_SCR
ADDI r1,r1,8
ST r1,r0,#W_LOCALB
JMP @tcr_alloc_done
tcr_global:
MOVI r1,1
ST r1,r0,#W_CC_MODE
LD r1,r0,#W_GLOBP
LD r2,r0,#W_TY_TMP
CALL @px_align_up
ST r1,r0,#W_CC_BASE
LD r1,r0,#W_TY_COUNT
MOVI r2,4
CALL @px_align_up
LD r2,r0,#W_CC_BASE
ADD r1,r1,r2
ST r1,r0,#W_CC_SCR
ADDI r1,r1,8
LA r2,#C_GLOBEND
CMP r1,r2
JMP[LT] @tcr_groom
MOVI r1,71
CALL @p_err
tcr_groom:
ST r1,r0,#W_GLOBP
tcr_alloc_done:
; normalize source lvalue address to a 2-word pair
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @tcr_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
tcr_pair:
; stash top two address words (high then low) into scratch
MOVI r1,2
ST r1,r0,#W_CC_WORDS
MOVI r1,1
ST r1,r0,#W_CC_I
tcr_save_l:
LD r1,r0,#W_CC_I
CMPS r1,r0
JMP[LT] @tcr_saved
SHL r2,r1,2
LD r1,r0,#W_CC_SCR
ADD r1,r1,r2
LD r2,r0,#W_CC_MODE
CMP r2,r0
JMP[NE] @tcr_sv_g
CALL @px_addr_l
JMP @tcr_sv_st
tcr_sv_g:
CALL @px_addr_g
tcr_sv_st:
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
LD r1,r0,#W_CC_I
SUB r1,r1,r13
ST r1,r0,#W_CC_I
JMP @tcr_save_l
tcr_saved:
; push hidden this pair for the temporary object
LD r1,r0,#W_CC_BASE
LD r2,r0,#W_CC_MODE
CMP r2,r0
JMP[NE] @tcr_this_g
CALL @px_addr_l
JMP @tcr_this_pair
tcr_this_g:
CALL @px_addr_g
tcr_this_pair:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
; reload source lvalue address pair in order
ST r0,r0,#W_CC_I
tcr_load_l:
LD r1,r0,#W_CC_I
LD r2,r0,#W_CC_WORDS
CMP r1,r2
JMP[GE] @tcr_args_loaded
SHL r2,r1,2
LD r1,r0,#W_CC_SCR
ADD r1,r1,r2
LD r2,r0,#W_CC_MODE
CMP r2,r0
JMP[NE] @tcr_ld_g
CALL @px_addr_l
JMP @tcr_ld_ld
tcr_ld_g:
CALL @px_addr_g
tcr_ld_ld:
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LD r1,r0,#W_CC_I
ADD r1,r1,r13
ST r1,r0,#W_CC_I
JMP @tcr_load_l
tcr_args_loaded:
LD r2,r0,#W_CC_SYM
MOVI r3,4
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
; register temporary destructor if the class has a user dtor
LD r1,r0,#W_CC_MODE
LD r2,r0,#W_CC_BASE
LD r3,r0,#W_CC_TGT
CALL @temp_register
; leave temp object address as class rvalue
LD r1,r0,#W_CC_BASE
LD r2,r0,#W_CC_MODE
CMP r2,r0
JMP[NE] @tcr_ret_g
CALL @px_addr_l
JMP @tcr_ret_done
tcr_ret_g:
CALL @px_addr_g
tcr_ret_done:
LD r1,r0,#W_CC_TGT
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,1
ST r1,r0,#W_LVAL
ST r1,r0,#W_RVAL
MOVI r1,1
JMP @tcr_d
tcr_no:
MOVI r1,0
tcr_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; try_refconv_lvalue_cast: r1=target type; source expression after p_assign
; has an lvalue address on the eval stack (W_LVAL!=0).  When the target is
; a class and the source is a non-class lvalue with a conversion constructor
; taking a reference parameter, construct a temporary binding the original
; source lvalue so non-const mutations propagate.  Returns 1 with the class
; temporary rvalue state on the stack, or 0 leaving the expression intact.
try_refconv_lvalue_cast:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_RC_TGT
LD r2,r0,#W_LVAL
CMP r2,r0
JMP[EQ] @trl_no
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @trl_no
LD r1,r0,#W_RC_TGT
LD r2,r0,#W_LTYPE
CALL @try_conv_ctor_ref_lvalue
JMP @trl_d
trl_no:
MOVI r1,0
trl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; try_conv_ctor: r1=target class type, r2=source type; source value is on
; the eval stack.  Applies an implicit one-argument conversion constructor,
; building a temporary object (frame-local inside functions, globals for
; file-scope initializers) and leaving its address as a class rvalue
; (W_ETYPE=W_LTYPE=target, W_LVAL=1).  Returns 1 when applied.
try_conv_ctor:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CC_TGT
ST r2,r0,#W_CC_SRC
LD r1,r0,#W_CC_TGT
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tcc_no
ST r0,r0,#W_CC_CLASS
LD r1,r0,#W_CC_SRC
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tcc_src_class
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tcc_src_class
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @tcc_no
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @tcc_src_ok
; source reference type: allow rvalue reference to class value (xvalue)
LD r1,r0,#W_CC_SRC
CALL @ty_is_rref
CMP r1,r0
JMP[EQ] @tcc_no
LD r1,r0,#W_CC_SRC
CALL @ty_base
ST r1,r0,#W_CC_SRC
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tcc_src_class
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tcc_src_class
JMP @tcc_no
tcc_src_class:
MOVI r1,1
ST r1,r0,#W_CC_CLASS
tcc_src_ok:
; the lookup below is itself the single user-defined conversion in an
; implicit conversion sequence; nested user-defined conversions are not
; allowed, so block conversion-constructor/conversion-operator scoring
LD r1,r0,#W_CCQ_DEPTH
ST r1,r0,#W_CC_SDEP
MOVI r1,1
ST r1,r0,#W_CCQ_DEPTH
LD r1,r0,#W_CC_TGT
LD r2,r0,#W_CC_SRC
CALL @conv_ctor_lookup
LD r2,r0,#W_CC_SDEP
ST r2,r0,#W_CCQ_DEPTH
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @tcc_no
ST r1,r0,#W_CC_SYM
; record whether the selected parameter is a reference (bind to scratch)
; and normalize reference parameters to their referenced base type
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r2,r2,3
ADD r1,r2,r0
ST r1,r0,#W_CC_PTY
CALL @ty_kind
MOVI r3,#TY_REF
CMP r1,r3
JMP[NE] @tcc_not_ref
MOVI r1,1
ST r1,r0,#W_CC_PARREF
LD r1,r0,#W_CC_PTY
CALL @ty_base
ST r1,r0,#W_CC_PTY
JMP @tcc_ref_done
tcc_not_ref:
ST r0,r0,#W_CC_PARREF
tcc_ref_done:
; scalar/pointer parameter (by value or reference base): apply the required
; standard conversion to the source value before saving and passing it
LD r1,r0,#W_CC_SRC
LD r2,r0,#W_CC_PTY
CMP r1,r2
JMP[EQ] @tcc_conv_done
LD r1,r0,#W_CC_PTY
CALL @ty_kind
CALL @kind_is_arith
CMP r1,r0
JMP[NE] @tcc_conv_do
LD r1,r0,#W_CC_PTY
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @tcc_conv_done
tcc_conv_do:
LD r1,r0,#W_CC_TGT
ST r1,r0,#W_CC_STGT
LD r1,r0,#W_CC_SRC
ST r1,r0,#W_ETYPE
LD r1,r0,#W_CC_PTY
CALL @px_cast_stack
LD r1,r0,#W_CC_STGT
ST r1,r0,#W_CC_TGT
LD r1,r0,#W_CC_PTY
ST r1,r0,#W_CC_SRC
ST r1,r0,#W_ETYPE
tcc_conv_done:
LD r1,r0,#W_CC_TGT
CALL @check_not_abstract
; allocate temp object plus a 2-word source save area
LD r1,r0,#W_CC_TGT
CALL @ty_align
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_CC_TGT
CALL @ty_size
ST r1,r0,#W_TY_COUNT
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[EQ] @tcc_global
LD r1,r0,#W_REF_STATIC
CMP r1,r0
JMP[NE] @tcc_global
MOVI r1,0
ST r1,r0,#W_CC_MODE
LD r1,r0,#W_LOCALB
LD r2,r0,#W_TY_TMP
CALL @px_align_up
ST r1,r0,#W_CC_BASE
LD r1,r0,#W_TY_COUNT
MOVI r2,4
CALL @px_align_up
LD r2,r0,#W_CC_BASE
ADD r1,r1,r2
ST r1,r0,#W_CC_SCR
ADDI r1,r1,8
ST r1,r0,#W_LOCALB
JMP @tcc_alloc_done
tcc_global:
MOVI r1,1
ST r1,r0,#W_CC_MODE
LD r1,r0,#W_GLOBP
LD r2,r0,#W_TY_TMP
CALL @px_align_up
ST r1,r0,#W_CC_BASE
LD r1,r0,#W_TY_COUNT
MOVI r2,4
CALL @px_align_up
LD r2,r0,#W_CC_BASE
ADD r1,r1,r2
ST r1,r0,#W_CC_SCR
ADDI r1,r1,8
LA r2,#C_GLOBEND
CMP r1,r2
JMP[LT] @tcc_groom
MOVI r1,71
CALL @p_err
tcc_groom:
ST r1,r0,#W_GLOBP
tcc_alloc_done:
; class source: normalize the object address to a pair, adjust it to the
; target parameter base subobject, and save the two-word address as the
; constructor argument (used by both by-value and reference class params)
LD r1,r0,#W_CC_CLASS
CMP r1,r0
JMP[EQ] @tcc_prep_scalar
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @tcc_cls_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
tcc_cls_pair:
; exact class match needs no base-subobject adjustment
LD r1,r0,#W_CC_PTY
LD r2,r0,#W_CC_SRC
CMP r1,r2
JMP[EQ] @tcc_cls_noadj
LD r1,r0,#W_CC_PTY
CALL @ty_ptr
ST r1,r0,#W_CC_CTGT
LD r1,r0,#W_CC_CTGT
LD r2,r0,#W_CC_SRC
CALL @base_conv_check
LD r1,r0,#W_CC_CTGT
LD r2,r0,#W_CC_SRC
CALL @base_conv_offset
CALL @emit_pair_add_offset
tcc_cls_noadj:
MOVI r1,2
ST r1,r0,#W_CC_WORDS
JMP @tcc_save_begin
tcc_prep_scalar:
; a double source on the eval stack is high-word then low-word, while a
; reference argument needs little-endian memory (low at offset 0, high at
; offset 4); swap once so the generic save loop below writes memory order
LD r1,r0,#W_CC_PARREF
CMP r1,r0
JMP[EQ] @tcc_no_dswap
LD r1,r0,#W_CC_SRC
CALL @ty_kind
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[NE] @tcc_no_dswap
LA r1,#I_SWAP
CALL @ir_op
tcc_no_dswap:
; save source value words into the scratch area (top word first)
LD r1,r0,#W_CC_SRC
CALL @mt_words
ST r1,r0,#W_CC_WORDS
tcc_save_begin:
LD r1,r0,#W_CC_WORDS
SUB r1,r1,r13
ST r1,r0,#W_CC_I
tcc_save_l:
LD r1,r0,#W_CC_I
CMPS r1,r0
JMP[LT] @tcc_saved
SHL r2,r1,2
LD r1,r0,#W_CC_SCR
ADD r1,r1,r2
LD r2,r0,#W_CC_MODE
CMP r2,r0
JMP[NE] @tcc_sv_g
CALL @px_addr_l
JMP @tcc_sv_st
tcc_sv_g:
CALL @px_addr_g
tcc_sv_st:
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
LD r1,r0,#W_CC_I
SUB r1,r1,r13
ST r1,r0,#W_CC_I
JMP @tcc_save_l
tcc_saved:
; push hidden this pair for the temporary object
LD r1,r0,#W_CC_BASE
LD r2,r0,#W_CC_MODE
CMP r2,r0
JMP[NE] @tcc_this_g
CALL @px_addr_l
JMP @tcc_this_pair
tcc_this_g:
CALL @px_addr_g
tcc_this_pair:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
; reload source argument words in order, or pass the scratch address pair
; when the selected constructor parameter is a reference; class source
; arguments always reload their saved object-address pair
LD r1,r0,#W_CC_CLASS
CMP r1,r0
JMP[NE] @tcc_load_words
LD r1,r0,#W_CC_PARREF
CMP r1,r0
JMP[NE] @tcc_load_ref
tcc_load_words:
ST r0,r0,#W_CC_I
tcc_load_l:
LD r1,r0,#W_CC_I
LD r2,r0,#W_CC_WORDS
CMP r1,r2
JMP[GE] @tcc_args_loaded
SHL r2,r1,2
LD r1,r0,#W_CC_SCR
ADD r1,r1,r2
LD r2,r0,#W_CC_MODE
CMP r2,r0
JMP[NE] @tcc_ld_g
CALL @px_addr_l
JMP @tcc_ld_ld
tcc_ld_g:
CALL @px_addr_g
tcc_ld_ld:
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LD r1,r0,#W_CC_I
ADD r1,r1,r13
ST r1,r0,#W_CC_I
JMP @tcc_load_l
tcc_args_loaded:
LD r2,r0,#W_CC_WORDS
ADDI r2,r2,2
ST r2,r0,#W_CC_CALLW
JMP @tcc_do_call
tcc_load_ref:
LD r1,r0,#W_CC_SCR
LD r2,r0,#W_CC_MODE
CMP r2,r0
JMP[NE] @tcc_ref_g
CALL @px_addr_l
JMP @tcc_ref_hi
tcc_ref_g:
CALL @px_addr_g
tcc_ref_hi:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r1,4
ST r1,r0,#W_CC_CALLW
tcc_do_call:
LD r2,r0,#W_CC_CALLW
SHL r2,r2,16
LD r3,r0,#W_CC_SYM
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
; register temporary destructor if the class has a user dtor
LD r1,r0,#W_CC_MODE
LD r2,r0,#W_CC_BASE
LD r3,r0,#W_CC_TGT
CALL @temp_register
; leave the temp object's address as the class rvalue
LD r1,r0,#W_CC_BASE
LD r2,r0,#W_CC_MODE
CMP r2,r0
JMP[NE] @tcc_ret_g
CALL @px_addr_l
JMP @tcc_ret_done
tcc_ret_g:
CALL @px_addr_g
tcc_ret_done:
LD r1,r0,#W_CC_TGT
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,1
ST r1,r0,#W_LVAL
ST r1,r0,#W_RVAL
MOVI r1,1
JMP @tcc_d
tcc_no:
MOVI r1,0
tcc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; op_token_set: r1=canonical binary operator id (1..16) -> W_TKA holds a
; synthetic 3-byte method name "op" + (0x80+id), avoiding identifier clashes.
op_token_set:
ADD r5,r1,r0
MOVI r2,0x0000706F
MOVI r3,0x80
ADD r3,r3,r5
SHL r3,r3,16
BOOL.14 r2,r2,r3
MOVI r3,3
ST r3,r0,#W_TKA+#TK_KIND
ST r0,r0,#W_TKA+#TK_VAL
MOVI r3,3
ST r3,r0,#W_TKA+#TK_LEN
ST r2,r0,#W_TKA+#TK_TEXT
ST r0,r0,#W_TKA+#TK_TEXT+1
ST r0,r0,#W_TKA+#TK_LINE
ST r0,r0,#W_TKA+#TK_AUX
ST r0,r0,#W_TKA+#TK_AUXHI
; FNV-1a hash of the three name bytes ('o','p',0x80+id)
LA r6,@k_fnv0
LD r2,r6,0
LA r6,@k_fnvp
LD r6,r6,0
MOVI r3,0x6F
BOOL.6 r2,r2,r3
MUL r2,r2,r6
MOVI r3,0x70
BOOL.6 r2,r2,r3
MUL r2,r2,r6
MOVI r3,0x80
ADD r3,r3,r5
BOOL.6 r2,r2,r3
MUL r2,r2,r6
ST r2,r0,#W_TKA+#TK_HASH
RET

; p_opname: current token "operator" followed by a punctuator -> replace the
; token stream with a synthetic method name and lookahead '('; r1=1 if found.
p_opname:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pon_no
LA r2,@ncc_s_operator
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pon_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pon_no
LD r1,r0,#W_TKB+1
MOVI r2,#P_PLUS
CMP r1,r2
JMP[EQ] @pon_1
MOVI r2,#P_MINUS
CMP r1,r2
JMP[EQ] @pon_2
MOVI r2,#P_STAR
CMP r1,r2
JMP[EQ] @pon_3
MOVI r2,#P_SLASH
CMP r1,r2
JMP[EQ] @pon_4
MOVI r2,#P_PCT
CMP r1,r2
JMP[EQ] @pon_5
MOVI r2,#P_SHL
CMP r1,r2
JMP[EQ] @pon_6
MOVI r2,#P_SHR
CMP r1,r2
JMP[EQ] @pon_7
MOVI r2,#P_AMP
CMP r1,r2
JMP[EQ] @pon_8
MOVI r2,#P_BAR
CMP r1,r2
JMP[EQ] @pon_9
MOVI r2,#P_CARET
CMP r1,r2
JMP[EQ] @pon_10
MOVI r2,#P_LT
CMP r1,r2
JMP[EQ] @pon_11
MOVI r2,#P_GT
CMP r1,r2
JMP[EQ] @pon_12
MOVI r2,#P_LE
CMP r1,r2
JMP[EQ] @pon_13
MOVI r2,#P_GE
CMP r1,r2
JMP[EQ] @pon_14
MOVI r2,#P_EQ
CMP r1,r2
JMP[EQ] @pon_15
MOVI r2,#P_NE
CMP r1,r2
JMP[EQ] @pon_16
MOVI r2,#P_ASSIGN
CMP r1,r2
JMP[EQ] @pon_asgn
MOVI r2,#P_BANG
CMP r1,r2
JMP[EQ] @pon_17
MOVI r2,#P_TILDE
CMP r1,r2
JMP[EQ] @pon_18
MOVI r2,#P_PLUSEQ
CMP r1,r2
JMP[EQ] @pon_19
MOVI r2,#P_MINUSEQ
CMP r1,r2
JMP[EQ] @pon_20
MOVI r2,#P_STAREQ
CMP r1,r2
JMP[EQ] @pon_21
MOVI r2,#P_SLASHEQ
CMP r1,r2
JMP[EQ] @pon_22
MOVI r2,#P_PCTEQ
CMP r1,r2
JMP[EQ] @pon_23
MOVI r2,#P_SHLEQ
CMP r1,r2
JMP[EQ] @pon_24
MOVI r2,#P_SHREQ
CMP r1,r2
JMP[EQ] @pon_25
MOVI r2,#P_AMPEQ
CMP r1,r2
JMP[EQ] @pon_26
MOVI r2,#P_BAREQ
CMP r1,r2
JMP[EQ] @pon_27
MOVI r2,#P_CARETEQ
CMP r1,r2
JMP[EQ] @pon_28
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pon_29
MOVI r2,#P_DEC
CMP r1,r2
JMP[EQ] @pon_30
MOVI r2,#P_ARROW
CMP r1,r2
JMP[EQ] @pon_31
MOVI r2,#P_LAND
CMP r1,r2
JMP[EQ] @pon_32
MOVI r2,#P_LOR
CMP r1,r2
JMP[EQ] @pon_33
MOVI r2,#P_LBRACK
CMP r1,r2
JMP[EQ] @pon_sub
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @pon_call
JMP @pon_no
pon_1:
LA r1,1
JMP @pon_go
pon_2:
LA r1,2
JMP @pon_go
pon_3:
LA r1,3
JMP @pon_go
pon_4:
LA r1,4
JMP @pon_go
pon_5:
LA r1,5
JMP @pon_go
pon_6:
LA r1,6
JMP @pon_go
pon_7:
LA r1,7
JMP @pon_go
pon_8:
LA r1,8
JMP @pon_go
pon_9:
LA r1,9
JMP @pon_go
pon_10:
LA r1,10
JMP @pon_go
pon_11:
LA r1,11
JMP @pon_go
pon_12:
LA r1,12
JMP @pon_go
pon_13:
LA r1,13
JMP @pon_go
pon_14:
LA r1,14
JMP @pon_go
pon_15:
LA r1,15
JMP @pon_go
pon_16:
LA r1,16
JMP @pon_go
pon_17:
LA r1,17
JMP @pon_go
pon_18:
LA r1,18
JMP @pon_go
pon_19:
MOVI r1,#OP_ADDEQ
JMP @pon_go
pon_20:
MOVI r1,#OP_SUBEQ
JMP @pon_go
pon_21:
MOVI r1,#OP_MULEQ
JMP @pon_go
pon_22:
MOVI r1,#OP_DIVEQ
JMP @pon_go
pon_23:
MOVI r1,#OP_MODEQ
JMP @pon_go
pon_24:
MOVI r1,#OP_SHLEQ
JMP @pon_go
pon_25:
MOVI r1,#OP_SHREQ
JMP @pon_go
pon_26:
MOVI r1,#OP_ANDEQ
JMP @pon_go
pon_27:
MOVI r1,#OP_OREQ
JMP @pon_go
pon_28:
MOVI r1,#OP_XOREQ
JMP @pon_go
pon_29:
MOVI r1,#OP_INC
JMP @pon_go
pon_30:
MOVI r1,#OP_DEC
JMP @pon_go
pon_31:
MOVI r1,#OP_ARROW
JMP @pon_go
pon_32:
MOVI r1,#OP_LAND
JMP @pon_go
pon_33:
MOVI r1,#OP_LOR
JMP @pon_go
pon_sub:
; current "operator", lookahead '[' -> consume "[ ]" and synthesize OP_SUBSCR
CALL @p_adv
CALL @p_adv
MOVI r1,#P_RBRACK
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pon_sub_bad
CALL @p_adv
LA r1,#W_TKB
LA r2,#W_TKA
CALL @tok_copy
MOVI r1,#OP_SUBSCR
CALL @op_token_set
MOVI r1,1
ST r1,r0,#W_HAVE
MOVI r1,1
JMP @pon_d
pon_sub_bad:
MOVI r1,23
CALL @p_err
pon_call:
; current "operator", lookahead '(' -> consume "()" and synthesize OP_CALL
CALL @p_adv
CALL @p_adv
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pon_sub_bad
CALL @p_adv
LA r1,#W_TKB
LA r2,#W_TKA
CALL @tok_copy
MOVI r1,#OP_CALL
CALL @op_token_set
MOVI r1,1
ST r1,r0,#W_HAVE
MOVI r1,1
JMP @pon_d
pon_go:
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_adv
LA r1,#W_TKB
LA r2,#W_TKA
CALL @tok_copy
SUB r14,r14,r13
LD r1,r14,0
CALL @op_token_set
MOVI r1,1
ST r1,r0,#W_HAVE
MOVI r1,1
JMP @pon_d
pon_asgn:
CALL @p_opasgn_name
JMP @pon_d
pon_no:
MOVI r1,0
pon_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_convop_name: current token "operator" followed by a type-id -> parse the
; conversion type, copy the following '(' into the lookahead, synthesize the
; cv<type> method name token, and set W_HAVE; r1=1 if found.
p_convop_name:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pcn_no
LA r2,@ncc_s_operator
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pcn_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[EQ] @pcn_no
CALL @p_adv
CALL @p_typespec
CALL @p_ptr_suffix
ADDI r3,r14,-1
ST r1,r3,0
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pcn_bad
LA r1,#W_TKB
LA r2,#W_TKA
CALL @tok_copy
ADDI r3,r14,-1
LD r1,r3,0
CALL @conv_tok_set
MOVI r1,1
ST r1,r0,#W_HAVE
MOVI r1,1
JMP @pcn_d
pcn_bad:
MOVI r1,23
CALL @p_err
pcn_no:
MOVI r1,0
pcn_d:
ADDI r14,r14,-1
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- C++ operator= support -----------------------------------------
; p_opasgn_name: current token "operator" and peek '=' -> replace the token
; stream with synthesized method name "asgn" and lookahead '(' -> r1=1.
p_opasgn_name:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @poa_no
LA r2,@ncc_s_operator
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @poa_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @poa_no
LD r1,r0,#W_TKB+1
MOVI r2,#P_ASSIGN
CMP r1,r2
JMP[NE] @poa_no
CALL @p_adv
CALL @p_adv
; W_TKA now holds '('; stash it in W_TKB and synthesize the method name
LA r1,#W_TKB
LA r2,#W_TKA
CALL @tok_copy
MOVI r1,3
ST r1,r0,#W_TKA+#TK_KIND
ST r0,r0,#W_TKA+#TK_VAL
MOVI r1,4
ST r1,r0,#W_TKA+#TK_LEN
LA r1,#W_TKA+#TK_TEXT
LA r2,0x6E677361
ST r2,r1,0
MOVI r2,0
ST r2,r1,1
MOVI r1,1
ST r1,r0,#W_HAVE
MOVI r1,1
JMP @poa_d
poa_no:
MOVI r1,0
poa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mt_lookup_asgn: r1=class type -> r1=1 when operator= exists; sets W_MT_SYM
mt_lookup_asgn:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_OPA_TY
LA r1,#NCC_TOKSAVE
LA r2,#W_TKA
CALL @tok_copy
MOVI r1,4
ST r1,r0,#W_TKA+#TK_LEN
LA r1,#W_TKA+#TK_TEXT
LA r2,0x6E677361
ST r2,r1,0
MOVI r2,0
ST r2,r1,1
LD r1,r0,#W_OPA_TY
CALL @mt_lookup
ST r1,r0,#W_OPA_FOUND
LA r1,#W_TKA
LA r2,#NCC_TOKSAVE
CALL @tok_copy
LD r1,r0,#W_OPA_FOUND
SUB r14,r14,r13
LD r15,r14,0
RET

; asgn_overload_count: NCC_TSAVE holds mangled operator= token -> count
; matching method symbols in the symbol table.
asgn_overload_count:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#L_TMP0
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#L_TMP1
aoc_l:
LD r1,r0,#L_TMP1
CMPS r1,r0
JMP[LT] @aoc_done
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
ST r3,r0,#W_MLT_ENT
LD r4,r3,#SY_KIND
MOVI r5,#SK_FUNC
CMP r4,r5
JMP[NE] @aoc_next
LD r1,r0,#W_MLT_ENT
LA r2,#NCC_TSAVE
LD r4,r2,#TK_HASH
LD r5,r1,#SY_HASH
CMP r4,r5
JMP[NE] @aoc_next
LD r4,r2,#TK_LEN
LD r5,r1,#SY_LEN
CMP r4,r5
JMP[NE] @aoc_next
ADD r1,r1,r0
LA r2,#NCC_TSAVE+#TK_TEXT
LA r4,#NCC_TSAVE
LD r3,r4,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @aoc_next
LD r1,r0,#L_TMP0
ADD r1,r1,r13
ST r1,r0,#L_TMP0
aoc_next:
LD r1,r0,#L_TMP1
SUB r1,r1,r13
ST r1,r0,#L_TMP1
JMP @aoc_l
aoc_done:
LD r1,r0,#L_TMP0
SUB r14,r14,r13
LD r15,r14,0
RET

; pss_opasgn_try: inline class-body operator= definition
pss_opasgn_try:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_opname
CMP r1,r0
JMP[EQ] @pssot_no
LD r1,r0,#W_SSDEPTH
MOVI r2,1
CMP r1,r2
JMP[NE] @pssot_direct
MOVI r1,0
LD r2,r0,#W_STRUCTID
LD r3,r0,#W_STYPE
LD r4,r0,#W_ACCESS
CALL @defer_member_begin
MOVI r1,1
JMP @pssot_d
pssot_direct:
LD r1,r0,#W_STRUCTID
LD r2,r0,#W_STYPE
CALL @p_method_define
LD r1,r0,#W_LASTFUNC
CALL @sym_entry
LD r2,r0,#W_ACCESS
ST r2,r1,#SY_CLS
MOVI r1,1
JMP @pssot_d
pssot_no:
MOVI r1,0
pssot_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- default member initializers / constructor init lists -----------
; ty_has_implicit_init: r1=type -> 1 when a class has default member
; initializers or any class-typed member needing implicit construction.
ty_has_implicit_init:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_II_TYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tii_no
; polymorphic classes always need implicit vptr initialization
LD r1,r0,#W_II_TYPE
CALL @virt_entry_find
CMP r1,r0
JMP[NE] @tii_yes
; base class requiring default construction makes implicit init needed
LD r1,r0,#W_II_TYPE
CALL @ty_base
CMP r1,r0
JMP[EQ] @tii_no_base
ST r1,r0,#W_II_BASETY
LD r1,r0,#W_II_BASETY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @tii_yes
LD r1,r0,#W_II_BASETY
CALL @ty_has_implicit_init
CMP r1,r0
JMP[NE] @tii_yes
tii_no_base:
LD r1,r0,#W_II_TYPE
CALL @ty_has_defmem
CMP r1,r0
JMP[NE] @tii_yes
LD r1,r0,#W_II_TYPE
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_II_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_II_N
ST r0,r0,#W_II_I
tii_l:
LD r1,r0,#W_II_I
LD r2,r0,#W_II_N
CMP r1,r2
JMP[GE] @tii_no
SHL r2,r1,2
LD r3,r0,#W_II_MEM
ADD r3,r3,r2
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @tii_next
LD r2,r3,2
ST r2,r0,#W_II_CTY
LD r1,r0,#W_II_CTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tii_mstruct
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @tii_marray
JMP @tii_next
tii_mstruct:
LD r1,r0,#W_II_CTY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @tii_yes
; recurse into member type, saving loop state
LD r1,r0,#W_II_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_II_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_II_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_II_CTY
CALL @ty_has_implicit_init
ST r1,r0,#W_II_TMP2
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_II_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_II_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_II_MEM
LD r1,r0,#W_II_TMP2
CMP r1,r0
JMP[NE] @tii_yes
JMP @tii_next
tii_marray:
LD r1,r0,#W_II_CTY
CALL @ty_base
ST r1,r0,#W_II_ELEM
LD r1,r0,#W_II_ELEM
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tii_next
LD r1,r0,#W_II_ELEM
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @tii_yes
; recurse on element type, saving loop state
LD r1,r0,#W_II_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_II_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_II_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_II_ELEM
CALL @ty_has_implicit_init
ST r1,r0,#W_II_TMP2
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_II_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_II_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_II_MEM
LD r1,r0,#W_II_TMP2
CMP r1,r0
JMP[NE] @tii_yes
tii_next:
LD r1,r0,#W_II_I
ADD r1,r1,r13
ST r1,r0,#W_II_I
JMP @tii_l
tii_yes:
MOVI r1,1
JMP @tii_d
tii_no:
MOVI r1,0
tii_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_ctor_direct: r1=mode(0 local,1 global), r2=address base,
; r3=type -> emits default ctor call if present, r1=1 else 0.
emit_ctor_direct:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CD_MODE
ST r2,r0,#W_CD_ADDR
ST r3,r0,#W_CD_TYPE
LD r1,r0,#W_CD_TYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @ecd_no
LD r1,r0,#W_CD_TYPE
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @ecd_no
ST r1,r0,#W_CD_SYM
LD r1,r0,#W_CD_MODE
CMP r1,r0
JMP[NE] @ecd_global
LD r1,r0,#W_CD_ADDR
CALL @px_addr_l
JMP @ecd_pair
ecd_global:
LD r1,r0,#W_CD_ADDR
CALL @px_addr_g
ecd_pair:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_CALL
LD r2,r0,#W_CD_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
MOVI r1,1
JMP @ecd_d
ecd_no:
MOVI r1,0
ecd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_mfunc_reorder_far: reorder eval stack [obj_lo,obj_hi,sym] into
; [sym,obj_lo,obj_hi] for a bound member-function-pointer call
emit_mfunc_reorder_far:
ST r15,r14,0
ADD r14,r14,r13
CALL @arr_temp
ST r1,r0,#W_MF_TLO
CALL @arr_temp
ST r1,r0,#W_MF_THI
CALL @arr_temp
ST r1,r0,#W_MF_TSYM
LD r1,r0,#W_MF_TSYM
CALL @art_st_off
LD r1,r0,#W_MF_THI
CALL @art_st_off
LD r1,r0,#W_MF_TLO
CALL @art_st_off
LD r1,r0,#W_MF_TSYM
CALL @art_ld_off
LD r1,r0,#W_MF_TLO
CALL @art_ld_off
LD r1,r0,#W_MF_THI
CALL @art_ld_off
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_base_construct_direct: r1=mode, r2=base, r3=class type,
; r4=extra offset. Constructs the immediate base subobject of class type
; at the same object address (base offset 0) before derived members.
emit_base_construct_direct:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
ST r4,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -8 r15, -7 mode, -6 base, -5 class, -4 extra,
;        -3 base index, -2 base type, -1 base total extra
ADDI r3,r14,-5
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @ebcd_d
ebcd_l:
ADDI r3,r14,-5
LD r1,r3,0
CALL @base_count
ADDI r3,r14,-3
LD r2,r3,0
CMP r2,r1
JMP[GE] @ebcd_d
ADDI r3,r14,-5
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @ebcd_d
ADD r6,r1,r0
LD r1,r6,0
ADDI r3,r14,-2
ST r1,r3,0
LD r2,r6,2
ADDI r3,r14,-4
LD r3,r3,0
ADD r2,r2,r3
ADDI r3,r14,-1
ST r2,r3,0
; user default ctor of this direct base?
ADDI r3,r14,-2
LD r1,r3,0
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @ebcd_rec
; found: emit direct ctor call at base + extra + base offset
ADDI r3,r14,-7
LD r1,r3,0
ADDI r3,r14,-6
LD r2,r3,0
ADDI r3,r14,-1
LD r4,r3,0
ADD r2,r2,r4
ADDI r3,r14,-2
LD r3,r3,0
CALL @emit_ctor_direct
JMP @ebcd_next
ebcd_rec:
; recursively construct implicit base subobject (saving outer W_ID_*)
LD r1,r0,#W_ID_MODE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_TY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_EXTRA
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ALLOW_ABSTRACT
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,1
ST r1,r0,#W_ALLOW_ABSTRACT
ADDI r3,r14,-15
LD r1,r3,0
ADDI r3,r14,-14
LD r2,r3,0
ADDI r3,r14,-10
LD r3,r3,0
ADDI r5,r14,-9
LD r4,r5,0
CALL @emit_implicit_construct_direct
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ALLOW_ABSTRACT
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_MEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_EXTRA
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_TY
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_BASE
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_MODE
ebcd_next:
ADDI r3,r14,-3
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @ebcd_l
ebcd_d:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET
; emit_implicit_construct_direct: r1=mode, r2=base, r3=class type,
; r4=extra byte offset. Emits default member stores, default ctor calls
; for class-typed members (including member arrays), recursively.
emit_implicit_construct_direct:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ID_MODE
ST r2,r0,#W_ID_BASE
ST r3,r0,#W_ID_TY
ST r4,r0,#W_ID_EXTRA
LD r1,r0,#W_ID_TY
CALL @check_not_abstract
; construct base subobject before derived member initializers/members
LD r1,r0,#W_ID_MODE
LD r2,r0,#W_ID_BASE
LD r3,r0,#W_ID_TY
LD r4,r0,#W_ID_EXTRA
CALL @emit_base_construct_direct
; set object vptr/vtable id for polymorphic classes before member init
LD r1,r0,#W_ID_MODE
LD r2,r0,#W_ID_BASE
LD r3,r0,#W_ID_TY
LD r4,r0,#W_ID_EXTRA
CALL @emit_vptr_store_direct
; scalar default member initializers at this level
LD r1,r0,#W_ID_MODE
LD r2,r0,#W_ID_BASE
LD r3,r0,#W_ID_TY
LD r4,r0,#W_ID_EXTRA
CALL @emit_defmem_direct
LD r1,r0,#W_ID_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @eic_d
LD r1,r0,#W_ID_TY
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_ID_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_ID_N
ST r0,r0,#W_ID_I
eic_l:
LD r1,r0,#W_ID_I
LD r2,r0,#W_ID_N
CMP r1,r2
JMP[GE] @eic_d
SHL r2,r1,2
LD r3,r0,#W_ID_MEM
ADD r3,r3,r2
ST r3,r0,#W_ID_ENT
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @eic_next
; members with default initializers were already constructed by defmem
LD r1,r0,#W_ID_ENT
LD r1,r1,3
LA r2,0x20000000
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @eic_next
LD r3,r0,#W_ID_ENT
LD r2,r3,1
ST r2,r0,#W_ID_OFF
LD r2,r3,2
ST r2,r0,#W_ID_CTY
LD r1,r0,#W_ID_CTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @eic_struct
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @eic_array
JMP @eic_next
eic_struct:
; member address = base + extra + offset
LD r1,r0,#W_ID_BASE
LD r2,r0,#W_ID_EXTRA
ADD r1,r1,r2
LD r2,r0,#W_ID_OFF
ADD r1,r1,r2
ST r1,r0,#W_ID_ADDR
; try user default constructor
LD r1,r0,#W_ID_MODE
LD r2,r0,#W_ID_ADDR
LD r3,r0,#W_ID_CTY
CALL @emit_ctor_direct
CMP r1,r0
JMP[NE] @eic_next
; no user ctor: recurse when member has implicit initialization
LD r1,r0,#W_ID_CTY
CALL @ty_has_implicit_init
CMP r1,r0
JMP[EQ] @eic_next
; save outer state, recurse with extra += member offset
LD r1,r0,#W_ID_MODE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_TY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_EXTRA
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_MODE
LD r2,r0,#W_ID_BASE
LD r3,r0,#W_ID_CTY
LD r4,r0,#W_ID_EXTRA
LD r5,r0,#W_ID_OFF
ADD r4,r4,r5
CALL @emit_implicit_construct_direct
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_MEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_EXTRA
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_TY
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_BASE
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_MODE
JMP @eic_next
eic_array:
LD r1,r0,#W_ID_CTY
CALL @ty_base
ST r1,r0,#W_ID_ELEM
LD r1,r0,#W_ID_ELEM
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @eic_next
LD r1,r0,#W_ID_CTY
CALL @ty_count
ST r1,r0,#W_ID_CNT
LD r1,r0,#W_ID_ELEM
CALL @ty_size
ST r1,r0,#W_ID_ELEMESZ
ST r0,r0,#W_ID_J
eic_arr_l:
LD r1,r0,#W_ID_J
LD r2,r0,#W_ID_CNT
CMP r1,r2
JMP[GE] @eic_next
; address = base + extra + off + j*esz
LD r1,r0,#W_ID_BASE
LD r2,r0,#W_ID_EXTRA
ADD r1,r1,r2
LD r2,r0,#W_ID_OFF
ADD r1,r1,r2
LD r2,r0,#W_ID_J
LD r3,r0,#W_ID_ELEMESZ
MUL r2,r2,r3
ADD r1,r1,r2
ST r1,r0,#W_ID_ADDR
LD r1,r0,#W_ID_MODE
LD r2,r0,#W_ID_ADDR
LD r3,r0,#W_ID_ELEM
CALL @emit_ctor_direct
CMP r1,r0
JMP[NE] @eic_arr_next
LD r1,r0,#W_ID_ELEM
CALL @ty_has_implicit_init
CMP r1,r0
JMP[EQ] @eic_arr_next
; recurse for element with saved outer state
LD r1,r0,#W_ID_MODE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_TY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_EXTRA
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_J
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ID_MODE
LD r2,r0,#W_ID_BASE
LD r3,r0,#W_ID_ELEM
LD r4,r0,#W_ID_EXTRA
LD r5,r0,#W_ID_OFF
ADD r4,r4,r5
LD r5,r0,#W_ID_J
LD r6,r0,#W_ID_ELEMESZ
MUL r5,r5,r6
ADD r4,r4,r5
CALL @emit_implicit_construct_direct
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_J
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_MEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_EXTRA
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_TY
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_BASE
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ID_MODE
eic_arr_next:
LD r1,r0,#W_ID_J
ADD r1,r1,r13
ST r1,r0,#W_ID_J
JMP @eic_arr_l
eic_next:
LD r1,r0,#W_ID_I
ADD r1,r1,r13
ST r1,r0,#W_ID_I
JMP @eic_l
eic_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; clean_append: r1=offset, r2=type, r3=count -> append a local cleanup entry
clean_append:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CA_OFF
ST r2,r0,#W_CA_TY
ST r3,r0,#W_CA_CNT
LD r2,r0,#W_CLEAN_N
MOVI r3,128
CMP r2,r3
JMP[GE] @ca_d
ADD r3,r2,r2
ADD r3,r3,r2
LA r4,#NCC_CLEAN
ADD r4,r4,r3
LD r1,r0,#W_CA_OFF
ST r1,r4,0
LD r1,r0,#W_CA_TY
ST r1,r4,1
LD r1,r0,#W_CA_CNT
ST r1,r4,2
ADD r2,r2,r13
ST r2,r0,#W_CLEAN_N
ca_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; local_append_bases_at: r1=frame base offset, r2=class type. Appends
; cleanup entries for direct bases in declaration order (reversed at exit).
local_append_bases_at:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -6 r15, -5 baseoff, -4 class, -3 idx, -2 bt, -1 toff
lab_l:
ADDI r3,r14,-4
LD r1,r3,0
CALL @base_count
ADDI r3,r14,-3
LD r2,r3,0
CMP r2,r1
JMP[GE] @lab_d
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @lab_d
ADD r6,r1,r0
LD r1,r6,0
ADDI r3,r14,-2
ST r1,r3,0
LD r2,r6,2
ADDI r3,r14,-5
LD r3,r3,0
ADD r2,r2,r3
ADDI r3,r14,-1
ST r2,r3,0
ADDI r3,r14,-2
LD r1,r3,0
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @lab_rec
ADDI r3,r14,-1
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
MOVI r3,1
CALL @clean_append
JMP @lab_next
lab_rec:
ADDI r3,r14,-1
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
CALL @local_append_dtors
lab_next:
ADDI r3,r14,-3
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @lab_l
lab_d:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; local_append_dtors: r1=base frame offset, r2=class type. Appends cleanup
; entries for class-typed members when the class has no user destructor.
local_append_dtors:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_LD_BASE
ST r2,r0,#W_LD_TY
LD r1,r0,#W_LD_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @lad_d
; register base cleanups first so reverse cleanup destroys them last
LD r1,r0,#W_LD_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LD_TY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LD_BASE
LD r2,r0,#W_LD_TY
CALL @local_append_bases_at
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_LD_TY
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_LD_BASE
LD r1,r0,#W_LD_TY
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_LD_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_LD_N
ST r0,r0,#W_LD_I
lad_l:
LD r1,r0,#W_LD_I
LD r2,r0,#W_LD_N
CMP r1,r2
JMP[GE] @lad_d
SHL r2,r1,2
LD r3,r0,#W_LD_MEM
ADD r3,r3,r2
ST r3,r0,#W_LD_ENT
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @lad_next
LD r2,r3,1
ST r2,r0,#W_LD_OFF
LD r2,r3,2
ST r2,r0,#W_LD_CTY
LD r1,r0,#W_LD_CTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @lad_struct
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @lad_array
JMP @lad_next
lad_struct:
LD r1,r0,#W_LD_CTY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @lad_struct_rec
LD r1,r0,#W_LD_BASE
LD r2,r0,#W_LD_OFF
ADD r1,r1,r2
LD r2,r0,#W_LD_CTY
MOVI r3,1
CALL @clean_append
JMP @lad_next
lad_struct_rec:
; save MEM/N/I around recursive traversal
LD r1,r0,#W_LD_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LD_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LD_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LD_BASE
LD r2,r0,#W_LD_OFF
ADD r1,r1,r2
LD r2,r0,#W_LD_CTY
CALL @local_append_dtors
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_LD_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_LD_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_LD_MEM
JMP @lad_next
lad_array:
LD r1,r0,#W_LD_CTY
CALL @ty_base
ST r1,r0,#W_LD_ELEM
LD r1,r0,#W_LD_ELEM
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @lad_next
LD r1,r0,#W_LD_CTY
CALL @ty_count
ST r1,r0,#W_LD_CNT
LD r1,r0,#W_LD_ELEM
CALL @ty_size
ST r1,r0,#W_LD_ESZ
LD r1,r0,#W_LD_ELEM
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @lad_array_rec
LD r1,r0,#W_LD_BASE
LD r2,r0,#W_LD_OFF
ADD r1,r1,r2
LD r2,r0,#W_LD_ELEM
LD r3,r0,#W_LD_CNT
CALL @clean_append
JMP @lad_next
lad_array_rec:
ST r0,r0,#W_LD_J
lad_ar_l:
LD r1,r0,#W_LD_J
LD r2,r0,#W_LD_CNT
CMP r1,r2
JMP[GE] @lad_next
; save MEM/N/I/J around recursion
LD r1,r0,#W_LD_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LD_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LD_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LD_J
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LD_BASE
LD r2,r0,#W_LD_OFF
ADD r1,r1,r2
LD r2,r0,#W_LD_J
LD r3,r0,#W_LD_ESZ
MUL r2,r2,r3
ADD r1,r1,r2
LD r2,r0,#W_LD_ELEM
CALL @local_append_dtors
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_LD_J
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_LD_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_LD_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_LD_MEM
LD r1,r0,#W_LD_J
ADD r1,r1,r13
ST r1,r0,#W_LD_J
JMP @lad_ar_l
lad_next:
LD r1,r0,#W_LD_I
ADD r1,r1,r13
ST r1,r0,#W_LD_I
JMP @lad_l
lad_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; global_append_bases_for: r1=base byte addr, r2=class type, r3=guard.
; Registers direct base teardowns in declaration order (reverse at exit).
global_append_bases_for:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -6 r15, -5 baseaddr, -4 class, -3 guard, -2 idx, -1 addr/type scratch
gab_l:
ADDI r3,r14,-4
LD r1,r3,0
CALL @base_count
ADDI r3,r14,-2
LD r2,r3,0
CMP r2,r1
JMP[GE] @gab_d
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @gab_d
ADD r6,r1,r0
LD r1,r6,0
ST r1,r0,#W_GB_BT
LD r2,r6,2
ADDI r3,r14,-5
LD r3,r3,0
ADD r2,r2,r3
ST r2,r0,#W_GB_ADDR
LD r1,r0,#W_GB_BT
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @gab_rec
ST r1,r0,#W_GD_SYM
LD r1,r0,#W_GB_BT
CALL @ty_size
ST r1,r0,#W_GD_SZ
LD r1,r0,#W_GB_ADDR
LD r2,r0,#W_GD_SYM
ADDI r3,r14,-3
LD r3,r3,0
MOVI r4,1
LD r5,r0,#W_GD_SZ
MOVI r6,0
MOVI r7,0
CALL @gdst_register
JMP @gab_next
gab_rec:
LD r1,r0,#W_GB_ADDR
LD r2,r0,#W_GB_BT
ADDI r3,r14,-3
LD r3,r3,0
CALL @global_append_class_dtors
gab_next:
ADDI r3,r14,-2
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @gab_l
gab_d:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; global_append_class_dtors: r1=base byte addr, r2=class type, r3=guard
; registers destructor entries for class-typed members recursively.
global_append_class_dtors:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_GD_BASE
ST r2,r0,#W_GD_TY
ST r3,r0,#W_GD_GUARD
LD r1,r0,#W_GD_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @gad_d
; register base teardowns before derived members (reverse teardown order)
LD r1,r0,#W_GD_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_TY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_GUARD
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_BASE
LD r2,r0,#W_GD_TY
LD r3,r0,#W_GD_GUARD
CALL @global_append_bases_for
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_GUARD
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_TY
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_BASE
LD r1,r0,#W_GD_TY
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_GD_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_GD_N
ST r0,r0,#W_GD_I
gad_l:
LD r1,r0,#W_GD_I
LD r2,r0,#W_GD_N
CMP r1,r2
JMP[GE] @gad_d
SHL r2,r1,2
LD r3,r0,#W_GD_MEM
ADD r3,r3,r2
ST r3,r0,#W_GD_ENT
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @gad_next
LD r2,r3,1
ST r2,r0,#W_GD_OFF
LD r2,r3,2
ST r2,r0,#W_GD_CTY
LD r1,r0,#W_GD_CTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @gad_struct
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @gad_array
JMP @gad_next
gad_struct:
LD r1,r0,#W_GD_CTY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
ST r1,r0,#W_GD_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @gad_struct_rec
LD r1,r0,#W_GD_CTY
CALL @ty_size
ST r1,r0,#W_GD_SZ
LD r1,r0,#W_GD_BASE
LD r2,r0,#W_GD_OFF
ADD r1,r1,r2
LD r2,r0,#W_GD_SYM
LD r3,r0,#W_GD_GUARD
MOVI r4,1
LD r5,r0,#W_GD_SZ
MOVI r6,0
MOVI r7,0
CALL @gdst_register
JMP @gad_next
gad_struct_rec:
; save MEM/N/I around recursion
LD r1,r0,#W_GD_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_BASE
LD r2,r0,#W_GD_OFF
ADD r1,r1,r2
LD r2,r0,#W_GD_CTY
LD r3,r0,#W_GD_GUARD
CALL @global_append_class_dtors
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_MEM
JMP @gad_next
gad_array:
LD r1,r0,#W_GD_CTY
CALL @ty_base
ST r1,r0,#W_GD_ELEM
LD r1,r0,#W_GD_ELEM
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @gad_next
LD r1,r0,#W_GD_CTY
CALL @ty_count
ST r1,r0,#W_GD_CNT
LD r1,r0,#W_GD_ELEM
CALL @ty_size
ST r1,r0,#W_GD_ESZ
LD r1,r0,#W_GD_ELEM
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
ST r1,r0,#W_GD_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @gad_array_rec
LD r1,r0,#W_GD_BASE
LD r2,r0,#W_GD_OFF
ADD r1,r1,r2
LD r2,r0,#W_GD_SYM
LD r3,r0,#W_GD_GUARD
LD r4,r0,#W_GD_CNT
LD r5,r0,#W_GD_ESZ
MOVI r6,0
MOVI r7,0
CALL @gdst_register
JMP @gad_next
gad_array_rec:
ST r0,r0,#W_GD_J
gad_ar_l:
LD r1,r0,#W_GD_J
LD r2,r0,#W_GD_CNT
CMP r1,r2
JMP[GE] @gad_next
; save MEM/N/I/J
LD r1,r0,#W_GD_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_J
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_GD_BASE
LD r2,r0,#W_GD_OFF
ADD r1,r1,r2
LD r2,r0,#W_GD_J
LD r3,r0,#W_GD_ESZ
MUL r2,r2,r3
ADD r1,r1,r2
LD r2,r0,#W_GD_ELEM
LD r3,r0,#W_GD_GUARD
CALL @global_append_class_dtors
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_J
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_GD_MEM
LD r1,r0,#W_GD_J
ADD r1,r1,r13
ST r1,r0,#W_GD_J
JMP @gad_ar_l
gad_next:
LD r1,r0,#W_GD_I
ADD r1,r1,r13
ST r1,r0,#W_GD_I
JMP @gad_l
gad_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_member_definit_begin: r1=member symbol index, r2=style (0 expression,
; 1 braced); current token is the first token of a default member
; initializer. Snapshots the initializer, marks the member as
; default-initialized, and skips the declaration tokens through the
; top-level semicolon (not consumed).
p_member_definit_begin:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_DI_SYM
ST r2,r0,#W_DI_STYLE
LD r1,r0,#W_DEFINIT_N
MOVI r2,#NCC_DEFINITMAX
CMP r1,r2
JMP[LT] @pmdb_room
MOVI r1,27
CALL @p_err
pmdb_room:
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_DEFINIT
ADD r2,r3,r2
ST r2,r0,#W_DI_REC
ADD r1,r1,r13
ST r1,r0,#W_DEFINIT_N
LD r1,r0,#W_DI_REC
CALL @snap_save
LD r2,r0,#W_DI_REC
LD r1,r0,#W_STRUCTID
ST r1,r2,149
LD r1,r0,#W_DI_SYM
ST r1,r2,150
LD r1,r0,#W_DI_STYLE
ST r1,r2,151
MOVI r1,1
ST r1,r0,#W_DI_DEFMARK
ST r0,r0,#W_DI_DEPTH
pmdb_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pmdb_next
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @pmdb_open
MOVI r2,#P_LBRACK
CMP r1,r2
JMP[EQ] @pmdb_open
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @pmdb_open
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @pmdb_close
MOVI r2,#P_RBRACK
CMP r1,r2
JMP[EQ] @pmdb_close
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[EQ] @pmdb_close
MOVI r2,#P_SEMI
CMP r1,r2
JMP[NE] @pmdb_next
LD r1,r0,#W_DI_DEPTH
CMP r1,r0
JMP[EQ] @pmdb_d
pmdb_next:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @pmdb_d
CALL @p_adv
JMP @pmdb_l
pmdb_open:
LD r1,r0,#W_DI_DEPTH
ADD r1,r1,r13
ST r1,r0,#W_DI_DEPTH
JMP @pmdb_next
pmdb_close:
LD r1,r0,#W_DI_DEPTH
CMP r1,r0
JMP[EQ] @pmdb_next
SUB r1,r1,r13
ST r1,r0,#W_DI_DEPTH
JMP @pmdb_next
pmdb_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; definit_find: r1=class type, r2=member symbol index -> record address or 0
definit_find:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_DI_TY
ST r2,r0,#W_DI_SYM
ST r0,r0,#W_DI_I
df_l:
LD r1,r0,#W_DI_I
LD r2,r0,#W_DEFINIT_N
CMP r1,r2
JMP[GE] @df_no
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_DEFINIT
ADD r2,r3,r2
LD r3,r2,149
LD r4,r0,#W_DI_TY
CMP r3,r4
JMP[NE] @df_next
LD r3,r2,150
LD r4,r0,#W_DI_SYM
CMP r3,r4
JMP[NE] @df_next
ADD r1,r2,r0
JMP @df_d
df_next:
LD r1,r0,#W_DI_I
ADD r1,r1,r13
ST r1,r0,#W_DI_I
JMP @df_l
df_no:
MOVI r1,0
df_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_definit_store: r1=class type, r2=member symbol index,
; r3=member type, r4=address words on eval stack (1 direct/2 far pair).
; Target address must already be on the eval stack. Replays the member's
; default-expression snapshot, casts, and stores when a record exists;
; returns r1=1 on success or r1=0 when the member has no expression record.
emit_definit_store:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_DI_TY
ST r2,r0,#W_DI_SYM
ST r3,r0,#W_DI_MEMTY
ST r4,r0,#W_DI_AW
LD r1,r0,#W_DI_TY
LD r2,r0,#W_DI_SYM
CALL @definit_find
ST r1,r0,#W_DI_REC
CMP r1,r0
JMP[EQ] @eds_no
LA r1,#NCC_DI_SAVE
CALL @snap_save
LD r1,r0,#W_STRUCTID
ST r1,r0,#W_DI_SSTRUCT
LD r1,r0,#W_CURTHIS
ST r1,r0,#W_DI_SCURTHIS
LD r1,r0,#W_LOCALB
ST r1,r0,#W_DI_SLOCALB
LD r1,r0,#W_SCOPEID
ST r1,r0,#W_DI_SSCOPE
MOVI r1,1
ST r1,r0,#W_DI_ACTIVE
LD r1,r0,#W_DI_REC
CALL @snap_restore
LD r1,r0,#W_DI_TY
ST r1,r0,#W_STRUCTID
ST r1,r0,#W_CURTHIS
; evaluate in a fresh empty scope so caller locals/parameters cannot shadow
; class members or globals referenced by the default member initializer
LD r2,r0,#W_NEXTSCOPE
LA r3,#W_SCOPEPAR
ADD r3,r3,r2
ST r0,r3,0
ST r2,r0,#W_SCOPEID
ADD r2,r2,r13
ST r2,r0,#W_NEXTSCOPE
; reference member default initializer binds a referent address pair
LD r1,r0,#W_DI_MEMTY
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @eds_ref
; class-typed braced default initializer constructs through a constructor
LD r1,r0,#W_DI_MEMTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @eds_class
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @eds_class
LD r1,r0,#W_DI_REC
LD r2,r1,151
CMP r2,r0
JMP[NE] @eds_braced
CALL @p_assign
CALL @p_emit_rv
JMP @eds_gotval
eds_braced:
MOVI r1,#P_LBRACE
MOVI r2,35
CALL @p_expect_p
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @eds_brace_expr
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
; empty braces: zero-initialize scalar/pointer/double
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_DI_MEMTY
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @eds_zero_pair
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @eds_zero_pair
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @eds_zero_pair
JMP @eds_store_now
eds_zero_pair:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @eds_store_now
eds_brace_expr:
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
eds_gotval:
LD r1,r0,#W_DI_MEMTY
CALL @px_cast_stack
eds_store_now:
ST r0,r0,#W_LBIT
LD r1,r0,#W_DI_MEMTY
MOVI r2,0
LD r3,r0,#W_DI_AW
CALL @px_emit_store
JMP @eds_after_emit
eds_ref:
LD r1,r0,#W_DI_REC
LD r2,r1,151
CMP r2,r0
JMP[NE] @eds_ref_brace
CALL @p_assign
JMP @eds_ref_have
eds_ref_brace:
MOVI r1,#P_LBRACE
MOVI r2,35
CALL @p_expect_p
CALL @p_assign
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
eds_ref_have:
LD r1,r0,#W_DI_MEMTY
LD r2,r0,#W_LTYPE
CALL @try_user_conv_op
CALL @ref_bind_pair
ST r0,r0,#W_LBIT
LD r1,r0,#W_DI_MEMTY
CALL @ty_base
CALL @ty_ptr
MOVI r2,0
LD r3,r0,#W_DI_AW
CALL @px_emit_store
JMP @eds_after_emit
eds_class:
; make sure a pointer pair is on the eval stack (direct addresses get high=0)
LD r2,r0,#W_DI_AW
CMP r2,r13
JMP[NE] @eds_class_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
eds_class_pair:
; style 1 is braced initialization (current token '{'); style 0 expects
; an explicit Type(args) / Type{args} constructor expression
LD r1,r0,#W_DI_REC
LD r2,r1,151
CMP r2,r0
JMP[NE] @eds_class_braced
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @eds_class_copy
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @eds_class_copy
CALL @sym_entry
LD r2,r1,#SY_TYPE
LD r3,r0,#W_DI_MEMTY
CMP r2,r3
JMP[NE] @eds_class_copy
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @eds_class_bad
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @eds_class_paren
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @eds_class_bad
MOVI r1,1
ST r1,r0,#W_CTOR_BRACE
JMP @eds_class_go
eds_class_paren:
ST r0,r0,#W_CTOR_BRACE
JMP @eds_class_go
eds_class_braced:
MOVI r1,1
ST r1,r0,#W_CTOR_BRACE
eds_class_go:
LD r1,r0,#W_DI_MEMTY
ST r1,r0,#W_CTOR_TY
CALL @p_ctor_args_emit
ST r0,r0,#W_CTOR_BRACE
JMP @eds_after_emit
eds_class_copy:
; Trial-parse the initializer expression to classify same-class copy
; construction versus a conversion-constructor initializer.
LA r1,#NCC_DISAVE
CALL @snap_save
LA r3,#NCC_DISAVE
LD r1,r0,#W_IRPC
ST r1,r3,149
LD r1,r0,#W_LOCALB
ST r1,r3,150
LD r1,r0,#W_GLOBP
ST r1,r3,151
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r0,#W_DI_TRIAL
LA r1,#NCC_DISAVE
CALL @snap_restore
LA r3,#NCC_DISAVE
LD r1,r3,149
ST r1,r0,#W_IRPC
LD r1,r3,150
ST r1,r0,#W_LOCALB
LD r1,r3,151
ST r1,r0,#W_GLOBP
LD r1,r0,#W_DI_TRIAL
LD r2,r0,#W_DI_MEMTY
CMP r1,r2
JMP[EQ] @eds_class_same
; different type: drop the high address word, convert the RHS through a
; conversion constructor, and store the resulting class value.
LA r1,#I_POP
CALL @ir_op
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_DI_MEMTY
CALL @px_cast_stack
ST r0,r0,#W_LBIT
LD r1,r0,#W_DI_MEMTY
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @eds_after_emit
eds_class_same:
; copy-initialize the class member from an existing object expression
LD r1,r0,#W_DI_MEMTY
CALL @copy_ctor_lookup
ST r1,r0,#W_CTOR_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @eds_copy_memcpy
; user copy constructor: target pair is already on the stack
CALL @p_assign
LD r1,r0,#W_LTYPE
LD r2,r0,#W_DI_MEMTY
CMP r1,r2
JMP[NE] @eds_class_bad
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @eds_copy_ok
MOVI r1,65
CALL @p_err
eds_copy_ok:
MOVI r2,1
CMP r1,r2
JMP[NE] @eds_copy_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
eds_copy_pair:
LA r1,#I_CALL
LD r2,r0,#W_CTOR_SYM
MOVI r3,4
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
JMP @eds_after_emit
eds_copy_memcpy:
; no user copy constructor: emit a raw aggregate copy
LA r1,#I_POP
CALL @ir_op
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_LTYPE
LD r2,r0,#W_DI_MEMTY
CMP r1,r2
JMP[NE] @eds_class_bad
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @eds_class_bad
MOVI r2,2
CMP r1,r2
JMP[NE] @eds_copy_low_ok
LA r1,#I_POP
CALL @ir_op
eds_copy_low_ok:
LD r1,r0,#W_DI_MEMTY
CALL @ty_size
ST r1,r0,#W_DI_CPYSZ
LA r1,#I_PUSH
LD r2,r0,#W_DI_CPYSZ
CALL @ir_emit
LA r1,#I_MEMCPY
CALL @ir_op
JMP @eds_after_emit
eds_class_bad:
MOVI r1,31
CALL @p_err
eds_after_emit:
ST r0,r0,#W_DI_ACTIVE
LD r1,r0,#W_DI_SSTRUCT
ST r1,r0,#W_STRUCTID
LD r1,r0,#W_DI_SCURTHIS
ST r1,r0,#W_CURTHIS
; Keep temporaries allocated while replaying default member initializers in
; the current function's frame; only restore the saved local base outside a
; function (file-scope/global emission).
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[NE] @eds_keep_localb
LD r1,r0,#W_DI_SLOCALB
ST r1,r0,#W_LOCALB
eds_keep_localb:
LD r1,r0,#W_DI_SSCOPE
ST r1,r0,#W_SCOPEID
LA r1,#NCC_DI_SAVE
CALL @snap_restore
MOVI r1,1
JMP @eds_d
eds_no:
MOVI r1,0
eds_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_has_defmem: r1=type -> r1=1 when struct has members with default init
ty_has_defmem:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_INIT_TY2
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @thd_no
LD r1,r0,#W_INIT_TY2
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_INIT_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_INIT_N
ST r0,r0,#W_INIT_I
thd_l:
LD r1,r0,#W_INIT_I
LD r2,r0,#W_INIT_N
CMP r1,r2
JMP[GE] @thd_no
SHL r2,r1,2
LD r3,r0,#W_INIT_MEM
ADD r3,r3,r2
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @thd_next
LA r5,0x20000000
BOOL.8 r4,r4,r5
CMP r4,r0
JMP[NE] @thd_yes
thd_next:
LD r1,r0,#W_INIT_I
ADD r1,r1,r13
ST r1,r0,#W_INIT_I
JMP @thd_l
thd_yes:
MOVI r1,1
JMP @thd_d
thd_no:
MOVI r1,0
thd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_defmem_direct: r1=mode(0 local offset,1 global addr), r2=base,
; r3=struct type, r4=extra byte offset. Emits constant default stores.
emit_defmem_direct:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_INIT_KIND
ST r2,r0,#W_INIT_BASE
ST r3,r0,#W_INIT_TY2
ST r4,r0,#W_INIT_TOTAL
LD r1,r0,#W_INIT_TY2
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @edd_d
LD r1,r0,#W_INIT_TY2
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_INIT_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_INIT_N
ST r0,r0,#W_INIT_I
edd_l:
LD r1,r0,#W_INIT_I
LD r2,r0,#W_INIT_N
CMP r1,r2
JMP[GE] @edd_d
SHL r2,r1,2
LD r3,r0,#W_INIT_MEM
ADD r3,r3,r2
ST r3,r0,#W_INIT_MEMB
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @edd_next
LA r5,0x20000000
BOOL.8 r2,r4,r5
CMP r2,r0
JMP[EQ] @edd_next
; expression-backed default initializer?
LD r1,r0,#W_INIT_TY2
LD r3,r0,#W_INIT_MEMB
LD r2,r3,0
CALL @definit_find
CMP r1,r0
JMP[NE] @edd_expr
LD r3,r0,#W_INIT_MEMB
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_SCOPE
ST r2,r0,#W_INIT_VAL
LD r3,r0,#W_INIT_MEMB
LD r1,r3,2
ST r1,r0,#W_INIT_TMP
CALL @ty_size
MOVI r2,4
CMP r1,r2
JMP[GT] @edd_next
LD r3,r0,#W_INIT_MEMB
LD r1,r3,1
LD r2,r0,#W_INIT_TOTAL
ADD r1,r1,r2
LD r2,r0,#W_INIT_BASE
ADD r1,r1,r2
ST r1,r0,#W_INIT_TMP2
LD r1,r0,#W_INIT_KIND
CMP r1,r0
JMP[NE] @edd_glob
LD r1,r0,#W_INIT_TMP2
CALL @px_addr_l
JMP @edd_addr
edd_glob:
LD r1,r0,#W_INIT_TMP2
CALL @px_addr_g
edd_addr:
LA r1,#I_PUSH
LD r2,r0,#W_INIT_VAL
CALL @ir_emit
LD r1,r0,#W_INIT_TMP
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @edd_next
edd_expr:
LD r1,r0,#W_INIT_KIND
ST r1,r0,#W_DI_MODE
LD r1,r0,#W_INIT_BASE
LD r2,r0,#W_INIT_TOTAL
ADD r1,r1,r2
ST r1,r0,#W_DI_ADDR
LD r3,r0,#W_INIT_MEMB
LD r1,r3,1
LD r2,r0,#W_INIT_TOTAL
ADD r1,r1,r2
LD r2,r0,#W_INIT_BASE
ADD r1,r1,r2
ST r1,r0,#W_INIT_TMP2
LD r1,r0,#W_INIT_KIND
CMP r1,r0
JMP[NE] @edd_expr_glob
LD r1,r0,#W_INIT_TMP2
CALL @px_addr_l
JMP @edd_expr_addr
edd_expr_glob:
LD r1,r0,#W_INIT_TMP2
CALL @px_addr_g
edd_expr_addr:
LD r1,r0,#W_INIT_TY2
LD r3,r0,#W_INIT_MEMB
LD r2,r3,0
LD r3,r3,2
MOVI r4,1
CALL @emit_definit_store
edd_next:
LD r1,r0,#W_INIT_I
ADD r1,r1,r13
ST r1,r0,#W_INIT_I
JMP @edd_l
edd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_defmem_this: r1=class type; emits default constant member stores
; through the current method's hidden this pointer.
emit_defmem_this:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_INIT_TY2
LD r1,r0,#W_INIT_TY2
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @edt_d
LD r1,r0,#W_INIT_TY2
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_INIT_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_INIT_N
ST r0,r0,#W_INIT_I
edt_l:
LD r1,r0,#W_INIT_I
LD r2,r0,#W_INIT_N
CMP r1,r2
JMP[GE] @edt_d
SHL r2,r1,2
LD r3,r0,#W_INIT_MEM
ADD r3,r3,r2
ST r3,r0,#W_INIT_MEMB
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @edt_next
LA r5,0x20000000
BOOL.8 r2,r4,r5
CMP r2,r0
JMP[EQ] @edt_next
LD r1,r0,#W_INIT_TY2
LD r3,r0,#W_INIT_MEMB
LD r2,r3,0
CALL @definit_find
CMP r1,r0
JMP[NE] @edt_expr
LD r3,r0,#W_INIT_MEMB
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_SCOPE
ST r2,r0,#W_INIT_VAL
LD r3,r0,#W_INIT_MEMB
LD r1,r3,2
ST r1,r0,#W_INIT_TMP
CALL @ty_size
MOVI r2,4
CMP r1,r2
JMP[GT] @edt_next
LD r3,r0,#W_INIT_MEMB
LD r1,r3,1
ST r1,r0,#W_INIT_OFF
CALL @p_emit_this_ptr
LA r1,#I_PUSH
LD r2,r0,#W_INIT_OFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LA r1,#I_PUSH
LD r2,r0,#W_INIT_VAL
CALL @ir_emit
ST r0,r0,#W_LBIT
LD r1,r0,#W_INIT_TMP
MOVI r2,0
MOVI r3,2
CALL @px_emit_store
JMP @edt_next
edt_expr:
MOVI r1,2
ST r1,r0,#W_DI_MODE
ST r0,r0,#W_DI_ADDR
LD r3,r0,#W_INIT_MEMB
LD r1,r3,1
ST r1,r0,#W_INIT_OFF
CALL @p_emit_this_ptr
LA r1,#I_PUSH
LD r2,r0,#W_INIT_OFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LD r1,r0,#W_INIT_TY2
LD r3,r0,#W_INIT_MEMB
LD r2,r3,0
LD r3,r3,2
MOVI r4,2
CALL @emit_definit_store
edt_next:
LD r1,r0,#W_INIT_I
ADD r1,r1,r13
ST r1,r0,#W_INIT_I
JMP @edt_l
edt_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_defmem_at_this: r1=base offset, r2=class type. Emits default
; member initializer stores through this + base + member offset.
emit_defmem_at_this:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_DF_BASE
ST r2,r0,#W_DF_TYPE
LD r1,r0,#W_DF_TYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @dfa_d
LD r1,r0,#W_DF_TYPE
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_DF_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_DF_N
ST r0,r0,#W_DF_I
dfa_l:
LD r1,r0,#W_DF_I
LD r2,r0,#W_DF_N
CMP r1,r2
JMP[GE] @dfa_d
SHL r2,r1,2
LD r3,r0,#W_DF_MEM
ADD r3,r3,r2
ST r3,r0,#W_DF_MEMB
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @dfa_next
LA r5,0x20000000
BOOL.8 r2,r4,r5
CMP r2,r0
JMP[EQ] @dfa_next
LD r1,r0,#W_DF_TYPE
LD r3,r0,#W_DF_MEMB
LD r2,r3,0
CALL @definit_find
CMP r1,r0
JMP[NE] @dfa_expr
LD r3,r0,#W_DF_MEMB
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_SCOPE
ST r2,r0,#W_DF_VAL
LD r3,r0,#W_DF_MEMB
LD r2,r3,1
ST r2,r0,#W_DF_OFF
LD r2,r3,2
ST r2,r0,#W_DF_TY
LD r1,r0,#W_DF_TY
CALL @ty_size
MOVI r2,4
CMP r1,r2
JMP[GT] @dfa_next
LD r1,r0,#W_DF_BASE
LD r2,r0,#W_DF_OFF
ADD r1,r1,r2
ST r1,r0,#W_DF_OFF
CALL @p_emit_this_ptr
LA r1,#I_PUSH
LD r2,r0,#W_DF_OFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LA r1,#I_PUSH
LD r2,r0,#W_DF_VAL
CALL @ir_emit
ST r0,r0,#W_LBIT
LD r1,r0,#W_DF_TY
MOVI r2,0
MOVI r3,2
CALL @px_emit_store
JMP @dfa_next
dfa_expr:
MOVI r1,2
ST r1,r0,#W_DI_MODE
LD r1,r0,#W_DF_BASE
ST r1,r0,#W_DI_ADDR
LD r3,r0,#W_DF_MEMB
LD r2,r3,1
ST r2,r0,#W_DF_OFF
LD r2,r3,2
ST r2,r0,#W_DF_TY
LD r1,r0,#W_DF_BASE
LD r2,r0,#W_DF_OFF
ADD r1,r1,r2
ST r1,r0,#W_DF_OFF
CALL @p_emit_this_ptr
LA r1,#I_PUSH
LD r2,r0,#W_DF_OFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LD r1,r0,#W_DF_TYPE
LD r3,r0,#W_DF_MEMB
LD r2,r3,0
LD r3,r3,2
MOVI r4,2
CALL @emit_definit_store
dfa_next:
LD r1,r0,#W_DF_I
ADD r1,r1,r13
ST r1,r0,#W_DF_I
JMP @dfa_l
dfa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_ctor_call_this_offset: r1=this-relative offset, W_EM_SYM=ctor sym
emit_ctor_call_this_offset:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_EM_EOFF
CALL @p_emit_this_ptr
LA r1,#I_PUSH
LD r2,r0,#W_EM_EOFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LA r1,#I_CALL
LD r2,r0,#W_EM_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_member_ctors_at_this: r1=base offset, r2=type, r3=check explicit list
; recursively constructs class-typed members (and arrays) through this.
emit_member_ctors_at_this:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_EM_BASE
ST r2,r0,#W_EM_TY
ST r3,r0,#W_EM_CHECK
LD r1,r0,#W_EM_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @emc_d
LD r1,r0,#W_EM_TY
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_EM_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_EM_N
ST r0,r0,#W_EM_I
emc_l:
LD r1,r0,#W_EM_I
LD r2,r0,#W_EM_N
CMP r1,r2
JMP[GE] @emc_d
SHL r2,r1,2
LD r3,r0,#W_EM_MEM
ADD r3,r3,r2
ST r3,r0,#W_EM_ENT
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @emc_next
LD r2,r3,1
ST r2,r0,#W_EM_OFF
LD r2,r3,2
ST r2,r0,#W_EM_CTY
; top-level explicit initializer list skips named members
LD r1,r0,#W_EM_CHECK
CMP r1,r0
JMP[EQ] @emc_dispatch
ST r0,r0,#W_EM_EXJ
emc_ex_l:
LD r1,r0,#W_EM_EXJ
LD r2,r0,#W_INIT_EXN
CMP r1,r2
JMP[GE] @emc_dispatch
LA r4,#NCC_EXPL
ADD r4,r4,r1
LD r5,r4,0
LD r6,r0,#W_EM_OFF
CMP r5,r6
JMP[EQ] @emc_next
LD r1,r0,#W_EM_EXJ
ADD r1,r1,r13
ST r1,r0,#W_EM_EXJ
JMP @emc_ex_l
emc_dispatch:
; members with default initializers were already handled by emit_defmem
LD r1,r0,#W_EM_ENT
LD r1,r1,3
LA r2,0x20000000
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @emc_next
LD r1,r0,#W_EM_CTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @emc_struct
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @emc_array
JMP @emc_next
emc_struct:
; member relative offset = base + off
LD r1,r0,#W_EM_BASE
LD r2,r0,#W_EM_OFF
ADD r1,r1,r2
ST r1,r0,#W_EM_OFF
LD r1,r0,#W_EM_CTY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @emc_struct_rec
ST r1,r0,#W_EM_SYM
LD r1,r0,#W_EM_OFF
CALL @emit_ctor_call_this_offset
JMP @emc_next
emc_struct_rec:
; no user ctor: defaults + recursive member construction
LD r1,r0,#W_EM_OFF
LD r2,r0,#W_EM_CTY
CALL @emit_defmem_at_this
LD r1,r0,#W_EM_CTY
CALL @ty_has_implicit_init
CMP r1,r0
JMP[EQ] @emc_next
LD r1,r0,#W_EM_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_TY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_CHECK
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_OFF
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_CTY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_ELEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_CNT
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_ESZ
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_J
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_OFF
LD r2,r0,#W_EM_CTY
MOVI r3,0
CALL @emit_member_ctors_at_this
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_J
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_ESZ
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_CNT
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_ELEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_CTY
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_OFF
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_MEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_CHECK
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_TY
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_BASE
JMP @emc_next
emc_array:
LD r1,r0,#W_EM_CTY
CALL @ty_base
ST r1,r0,#W_EM_ELEM
LD r1,r0,#W_EM_ELEM
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @emc_next
LD r1,r0,#W_EM_CTY
CALL @ty_count
ST r1,r0,#W_EM_CNT
LD r1,r0,#W_EM_ELEM
CALL @ty_size
ST r1,r0,#W_EM_ESZ
ST r0,r0,#W_EM_J
emc_arr_l:
LD r1,r0,#W_EM_J
LD r2,r0,#W_EM_CNT
CMP r1,r2
JMP[GE] @emc_next
; element relative offset = base + off + j*esz
LD r1,r0,#W_EM_BASE
LD r2,r0,#W_EM_OFF
ADD r1,r1,r2
LD r2,r0,#W_EM_J
LD r3,r0,#W_EM_ESZ
MUL r2,r2,r3
ADD r1,r1,r2
ST r1,r0,#W_EM_EOFF
LD r1,r0,#W_EM_ELEM
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @emc_arr_rec
ST r1,r0,#W_EM_SYM
LD r1,r0,#W_EM_EOFF
CALL @emit_ctor_call_this_offset
JMP @emc_arr_next
emc_arr_rec:
LD r1,r0,#W_EM_EOFF
LD r2,r0,#W_EM_ELEM
CALL @emit_defmem_at_this
LD r1,r0,#W_EM_ELEM
CALL @ty_has_implicit_init
CMP r1,r0
JMP[EQ] @emc_arr_next
; save state and recurse on element
LD r1,r0,#W_EM_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_TY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_CHECK
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_OFF
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_CTY
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_ELEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_CNT
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_ESZ
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_J
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_EM_EOFF
LD r2,r0,#W_EM_ELEM
MOVI r3,0
CALL @emit_member_ctors_at_this
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_J
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_ESZ
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_CNT
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_ELEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_CTY
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_OFF
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_MEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_CHECK
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_TY
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_EM_BASE
emc_arr_next:
LD r1,r0,#W_EM_J
ADD r1,r1,r13
ST r1,r0,#W_EM_J
JMP @emc_arr_l
emc_next:
LD r1,r0,#W_EM_I
ADD r1,r1,r13
ST r1,r0,#W_EM_I
JMP @emc_l
emc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

emit_implicit_members:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,0
LD r2,r0,#W_METHODTYPE
MOVI r3,1
CALL @emit_member_ctors_at_this
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_dtor_call_offset: r1=this-relative offset, W_ED_SYM=dtor symbol
emit_dtor_call_offset:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ED_COFF
CALL @p_emit_this_ptr
LA r1,#I_PUSH
LD r2,r0,#W_ED_COFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LA r1,#I_CALL
LD r2,r0,#W_ED_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_class_bases_dtor_at: r1=class type, r2=this-relative byte offset.
; Destroys direct bases in reverse declaration order.
emit_class_bases_dtor_at:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -4 r15, -3 class, -2 offset, -1 index (-1 done)
ADDI r3,r14,-3
LD r1,r3,0
CALL @base_count
SUB r1,r1,r13
ADDI r3,r14,-1
ST r1,r3,0
edb_l:
ADDI r3,r14,-1
LD r1,r3,0
CMPS r1,r0
JMP[LT] @edb_d
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @edb_d
ADD r6,r1,r0
LD r1,r6,0
ST r1,r0,#W_DB_TY
LD r2,r6,2
ADDI r3,r14,-2
LD r3,r3,0
ADD r2,r2,r3
ST r2,r0,#W_DB_OFF
LD r1,r0,#W_DB_TY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @edb_rec
ST r1,r0,#W_ED_SYM
LD r1,r0,#W_DB_OFF
CALL @emit_dtor_call_offset
JMP @edb_next
edb_rec:
LD r1,r0,#W_DB_OFF
LD r2,r0,#W_DB_TY
CALL @emit_dtors_at_this
edb_next:
ADDI r3,r14,-1
LD r1,r3,0
SUB r1,r1,r13
ST r1,r3,0
JMP @edb_l
edb_d:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_dtors_at_this: r1=this-relative offset, r2=class type. Destroys
; class-typed members in reverse declaration order, using user destructors
; or recursive implicit member destruction.
emit_dtors_at_this:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ED_BASE
ST r2,r0,#W_ED_TY
LD r1,r0,#W_ED_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @edat_d
LD r1,r0,#W_ED_TY
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_ED_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_ED_N
LD r1,r0,#W_ED_N
ST r1,r0,#W_ED_I
edat_l:
LD r1,r0,#W_ED_I
CMP r1,r0
JMP[EQ] @edat_base
SUB r1,r1,r13
ST r1,r0,#W_ED_I
SHL r2,r1,2
LD r3,r0,#W_ED_MEM
ADD r3,r3,r2
ST r3,r0,#W_ED_ENT
LD r4,r3,3
LA r5,0x80000000
CMP r4,r5
JMP[EQ] @edat_l
LD r2,r3,1
ST r2,r0,#W_ED_OFF
LD r2,r3,2
ST r2,r0,#W_ED_CTY
LD r1,r0,#W_ED_CTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @edat_struct
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @edat_array
JMP @edat_l
edat_struct:
LD r1,r0,#W_ED_CTY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @edat_struct_rec
ST r1,r0,#W_ED_SYM
LD r1,r0,#W_ED_BASE
LD r2,r0,#W_ED_OFF
ADD r1,r1,r2
CALL @emit_dtor_call_offset
JMP @edat_l
edat_struct_rec:
; recurse for a member type without user destructor
LD r1,r0,#W_ED_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_ELEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_CNT
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_ESZ
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_J
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_BASE
LD r2,r0,#W_ED_OFF
ADD r1,r1,r2
LD r2,r0,#W_ED_CTY
CALL @emit_dtors_at_this
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_J
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_ESZ
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_CNT
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_ELEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_OFF
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_BASE
JMP @edat_l
edat_array:
LD r1,r0,#W_ED_CTY
CALL @ty_base
ST r1,r0,#W_ED_ELEM
LD r1,r0,#W_ED_ELEM
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @edat_l
LD r1,r0,#W_ED_CTY
CALL @ty_count
ST r1,r0,#W_ED_CNT
LD r1,r0,#W_ED_ELEM
CALL @ty_size
ST r1,r0,#W_ED_ESZ
LD r1,r0,#W_ED_ELEM
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @edat_array_rec_chk
ST r1,r0,#W_ED_SYM
LD r1,r0,#W_ED_CNT
ST r1,r0,#W_ED_J
edat_al:
LD r1,r0,#W_ED_J
CMP r1,r0
JMP[EQ] @edat_l
SUB r1,r1,r13
ST r1,r0,#W_ED_J
LD r2,r0,#W_ED_ESZ
MUL r2,r1,r2
LD r3,r0,#W_ED_BASE
LD r4,r0,#W_ED_OFF
ADD r3,r3,r4
ADD r2,r2,r3
ADD r1,r2,r0
CALL @emit_dtor_call_offset
JMP @edat_al
edat_array_rec_chk:
LD r1,r0,#W_ED_ELEM
CALL @ty_has_implicit_init
CMP r1,r0
JMP[EQ] @edat_l
LD r1,r0,#W_ED_CNT
ST r1,r0,#W_ED_J
edat_arl:
LD r1,r0,#W_ED_J
CMP r1,r0
JMP[EQ] @edat_l
SUB r1,r1,r13
ST r1,r0,#W_ED_J
; save loop state across recursion (including updated J)
LD r1,r0,#W_ED_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_ELEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_CNT
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_ESZ
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_J
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ED_OFF
ST r1,r14,0
ADD r14,r14,r13
LD r2,r0,#W_ED_J
LD r3,r0,#W_ED_ESZ
MUL r2,r2,r3
LD r1,r0,#W_ED_BASE
LD r3,r0,#W_ED_OFF
ADD r1,r1,r3
ADD r1,r1,r2
LD r2,r0,#W_ED_ELEM
CALL @emit_dtors_at_this
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_OFF
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_J
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_ESZ
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_CNT
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_ELEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_I
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_N
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_MEM
SUB r14,r14,r13
LD r2,r14,0
ST r2,r0,#W_ED_BASE
JMP @edat_arl
edat_base:
; destroy direct base subobjects in reverse declaration order
LD r1,r0,#W_ED_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @edat_d
LD r1,r0,#W_ED_TY
LD r2,r0,#W_ED_BASE
CALL @emit_class_bases_dtor_at
edat_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; synth_implicit_dtor: r1=class type -> r1=implicit destructor symbol.
; Creates and emits a destructor that destroys class-typed members and the
; base subobject (without a user body) for polymorphic classes.
synth_implicit_dtor:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SD_CLS
; save current parser token and compiler globals clobbered by emission
LA r1,#NCC_SDTOK
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_METHODTYPE
ST r1,r0,#W_SD_OLDMT
LD r1,r0,#W_THIS_SYM
ST r1,r0,#W_SD_OLDTHIS
LD r1,r0,#W_CURTHIS
ST r1,r0,#W_SD_OLDCUR
LD r1,r0,#W_LOCALB
ST r1,r0,#W_SD_OLDLOC
LD r1,r0,#W_FRAMEB
ST r1,r0,#W_SD_OLDFR
LD r1,r0,#W_FUNCRET
ST r1,r0,#W_SD_OLDRET
LD r1,r0,#W_FORCENEW
ST r1,r0,#W_SD_OLDFORCE
LD r1,r0,#W_FUNCARG
ST r1,r0,#W_SD_OLDFA
LD r1,r0,#W_FUNCNP
ST r1,r0,#W_SD_OLDFNP
LD r1,r0,#W_NO_THIS
ST r1,r0,#W_SD_OLDNOTHIS
; build mangled M<cls>_dtor token
LA r4,#NCC_TSAVE+#TK_TEXT
LA r1,0x726F7464
ST r1,r4,0
LD r1,r0,#W_SD_CLS
ADD r2,r4,r0
MOVI r3,4
CALL @mangle_to_buf
ST r1,r0,#W_SD_LEN
LD r1,r0,#W_SD_LEN
CALL @mtok_to_cur
MOVI r1,1
ST r1,r0,#W_FORCENEW
MOVI r1,#SK_FUNC
CALL @sym_get_cur
ST r1,r0,#W_SD_SYM
ST r0,r0,#W_FORCENEW
; hidden this parameter/local and function signature
LD r1,r0,#W_SD_CLS
ST r1,r0,#W_METHODTYPE
ST r0,r0,#W_NO_THIS
ST r0,r0,#W_FUNCNP
LD r2,r0,#W_PARAMP
ST r2,r0,#W_FUNCARG
CALL @pfu_add_this
LD r1,r0,#W_FUNCARG
ST r1,r0,#W_SD_ARG
LD r1,r0,#W_SD_SYM
CALL @sym_entry
LD r2,r0,#W_SD_ARG
ST r2,r1,#SY_ARG
MOVI r2,1
ST r2,r1,#SY_NP
MOVI r2,#T_VOID
ST r2,r1,#SY_TYPE
ST r0,r1,#SY_CLS
ST r0,r1,#SY_ENTRY
; emit the destructor body with implicit member/base destruction
LD r1,r0,#W_SD_CLS
ST r1,r0,#W_CURTHIS
MOVI r1,#T_VOID
ST r1,r0,#W_FUNCRET
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_SD_SKIP
CALL @ir_here
ST r1,r0,#W_SD_ENTRY
MOVI r1,0
LD r2,r0,#W_SD_CLS
CALL @emit_dtors_at_this
CALL @px_ret_zero
CALL @px_ret_emit
CALL @ir_here
ST r1,r0,#W_SD_END
LD r1,r0,#W_SD_SKIP
LD r2,r0,#W_SD_END
CALL @ir_patch
LD r1,r0,#W_LOCALB
MOVI r2,8
CALL @px_align_up
ST r1,r0,#W_SD_NL
LD r1,r0,#W_SD_SYM
CALL @sym_entry
LD r2,r0,#W_SD_ENTRY
ST r2,r1,#SY_ENTRY
LD r2,r0,#W_SD_NL
ST r2,r1,#SY_NL
; restore compiler state
LD r1,r0,#W_SD_OLDMT
ST r1,r0,#W_METHODTYPE
LD r1,r0,#W_SD_OLDTHIS
ST r1,r0,#W_THIS_SYM
LD r1,r0,#W_SD_OLDCUR
ST r1,r0,#W_CURTHIS
LD r1,r0,#W_SD_OLDLOC
ST r1,r0,#W_LOCALB
LD r1,r0,#W_SD_OLDFR
ST r1,r0,#W_FRAMEB
LD r1,r0,#W_SD_OLDRET
ST r1,r0,#W_FUNCRET
LD r1,r0,#W_SD_OLDFORCE
ST r1,r0,#W_FORCENEW
LD r1,r0,#W_SD_OLDFA
ST r1,r0,#W_FUNCARG
LD r1,r0,#W_SD_OLDFNP
ST r1,r0,#W_FUNCNP
LD r1,r0,#W_SD_OLDNOTHIS
ST r1,r0,#W_NO_THIS
LA r1,#W_TKA
LA r2,#NCC_SDTOK
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_SD_SYM
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_member_dtors: destruct class-typed members in reverse declaration
; order (called at destructor exit)
emit_member_dtors:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,0
LD r2,r0,#W_METHODTYPE
CALL @emit_dtors_at_this
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_implicit_object_at: r1=class type, r2=this-relative byte offset.
; Constructs direct bases (default ctors or recursive implicit construction),
; applies the class default member initializers, and constructs its members.
emit_implicit_object_at:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -4 r15, -3 class, -2 offset, -1 base index
eio_bl:
ADDI r3,r14,-3
LD r1,r3,0
CALL @base_count
ADDI r3,r14,-1
LD r2,r3,0
CMP r2,r1
JMP[GE] @eio_def
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @eio_def
ADD r6,r1,r0
LD r1,r6,0
ST r1,r0,#W_EIO_BT
LD r2,r6,2
ADDI r3,r14,-2
LD r3,r3,0
ADD r2,r2,r3
ST r2,r0,#W_EIO_TOFF
LD r1,r0,#W_EIO_BT
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @eio_rec
ST r1,r0,#W_EM_SYM
LD r1,r0,#W_EIO_TOFF
CALL @emit_ctor_call_this_offset
JMP @eio_bnext
eio_rec:
LD r1,r0,#W_EIO_BT
LD r2,r0,#W_EIO_TOFF
CALL @emit_implicit_object_at
eio_bnext:
ADDI r3,r14,-1
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @eio_bl
eio_def:
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
CALL @emit_defmem_at_this
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
MOVI r3,0
CALL @emit_member_ctors_at_this
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_base_construct_this: r1=derived class type; constructs all direct base
; subobjects at the current constructor's this pointer in declaration order.
emit_base_construct_this:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_BT_CLS
ST r0,r0,#W_BT_I
LD r1,r0,#W_BT_CLS
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @ebct_d
ebct_l:
LD r1,r0,#W_BT_CLS
CALL @base_count
LD r2,r0,#W_BT_I
CMP r2,r1
JMP[GE] @ebct_d
LD r1,r0,#W_BT_CLS
LD r2,r0,#W_BT_I
CALL @base_rec
CMP r1,r0
JMP[EQ] @ebct_d
ST r1,r0,#W_BT_REC
LD r6,r0,#W_BT_REC
LD r1,r6,0
ST r1,r0,#W_BT_BT
LD r1,r6,2
ST r1,r0,#W_BT_OFF
LD r1,r0,#W_BT_BT
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @ebct_rec
ST r1,r0,#W_EM_SYM
LD r1,r0,#W_BT_OFF
CALL @emit_ctor_call_this_offset
JMP @ebct_next
ebct_rec:
LD r1,r0,#W_BT_BT
LD r2,r0,#W_BT_OFF
CALL @emit_implicit_object_at
ebct_next:
LD r1,r0,#W_BT_I
ADD r1,r1,r13
ST r1,r0,#W_BT_I
JMP @ebct_l
ebct_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ctor_base_init_head: r1=derived type, current token is ':' ->
; 1 when the first mem-initializer is the immediate base type name followed
; by '(' or '{', i.e. an explicit base constructor initializer.
ctor_base_init_head:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CB_DER
CALL @p_lex_save
ST r0,r0,#W_CB_RES
LD r1,r0,#W_CB_DER
CALL @ty_base
ST r1,r0,#W_CB_BASE
CMP r1,r0
JMP[EQ] @cbih_done
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @cbih_done
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @cbih_done
CALL @sym_entry
LD r1,r1,#SY_TYPE
LD r2,r0,#W_CB_BASE
CMP r1,r2
JMP[NE] @cbih_done
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @cbih_done
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @cbih_yes
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @cbih_done
cbih_yes:
MOVI r1,1
ST r1,r0,#W_CB_RES
cbih_done:
CALL @p_lex_restore
LD r1,r0,#W_CB_RES
SUB r14,r14,r13
LD r15,r14,0
RET

; ctor_item_base_index: current token is a mem-initializer name ->
; r1=direct base index when it names a direct base type followed by
; '(' or '{', otherwise -1.
ctor_item_base_index:
ST r15,r14,0
ADD r14,r14,r13
LA r1,0xFFFFFFFF
ST r1,r0,#W_CBI_RES
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @cib_done
LD r1,r0,#W_METHODTYPE
CALL @base_count
CMP r1,r0
JMP[EQ] @cib_done
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @cib_done
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @cib_delim_ok
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @cib_done
cib_delim_ok:
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @cib_done
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_CB_BASE
ST r0,r0,#W_CBI_IDX
cib_loop:
LD r1,r0,#W_METHODTYPE
CALL @base_count
LD r2,r0,#W_CBI_IDX
CMP r2,r1
JMP[GE] @cib_done
LD r1,r0,#W_METHODTYPE
LD r2,r0,#W_CBI_IDX
CALL @base_rec
CMP r1,r0
JMP[EQ] @cib_done
LD r2,r1,0
LD r3,r0,#W_CB_BASE
CMP r2,r3
JMP[NE] @cib_next
LD r1,r0,#W_CBI_IDX
ST r1,r0,#W_CBI_RES
JMP @cib_done
cib_next:
LD r1,r0,#W_CBI_IDX
ADD r1,r1,r13
ST r1,r0,#W_CBI_IDX
JMP @cib_loop
cib_done:
LD r1,r0,#W_CBI_RES
SUB r14,r14,r13
LD r15,r14,0
RET
; ctor_skip_group: current token is '(' '{' or '['; skip through the
; matching closing delimiter and advance to the following token.
ctor_skip_group:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,1
ST r1,r0,#W_CBI_DEPTH
csg_l:
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @csg_bad
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @csg_l
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @csg_inc
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @csg_inc
MOVI r2,#P_LBRACK
CMP r1,r2
JMP[EQ] @csg_inc
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @csg_dec
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[EQ] @csg_dec
MOVI r2,#P_RBRACK
CMP r1,r2
JMP[NE] @csg_l
csg_dec:
LD r1,r0,#W_CBI_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_CBI_DEPTH
CMP r1,r0
JMP[NE] @csg_l
CALL @p_adv
JMP @csg_d
csg_inc:
LD r1,r0,#W_CBI_DEPTH
ADD r1,r1,r13
ST r1,r0,#W_CBI_DEPTH
JMP @csg_l
csg_bad:
MOVI r1,23
CALL @p_err
csg_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ctor_base_init_scan: current token is ':' -> r1=1 when the mem-initializer
; list contains any direct base type initializer; snapshots each explicit
; base item at NCC_CDSNAP + index*200, sets NCC_BSEEN[index], restores list
; start and returns whether any was found.
ctor_base_init_scan:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#NCC_CDSNAP0
CALL @snap_save
ST r0,r0,#W_CBI_FOUND
; clear seen flags
MOVI r1,0
LA r2,#NCC_BSEEN
MOVI r3,16
cbs_clr:
ST r1,r2,0
ADDI r2,r2,1
SUB r3,r3,r13
CMP r3,r0
JMP[NE] @cbs_clr
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @cbs_done
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLON
CMP r1,r2
JMP[NE] @cbs_done
CALL @p_adv
cbs_l:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @cbs_done
CALL @ctor_item_base_index
CMPS r1,r0
JMP[LT] @cbs_notbase
ST r1,r0,#W_CBI_IDX
; snapshot parser state at this base item
MOVI r2,200
MUL r3,r1,r2
LA r4,#NCC_CDSNAP
ADD r4,r4,r3
ADD r1,r4,r0
CALL @snap_save
; mark seen
LD r1,r0,#W_CBI_IDX
LA r2,#NCC_BSEEN
ADD r2,r2,r1
MOVI r3,1
ST r3,r2,0
MOVI r1,1
ST r1,r0,#W_CBI_FOUND
; skip the base item
CALL @p_adv
CALL @ctor_skip_group
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @cbs_done
LD r1,r0,#W_TKA+1
MOVI r2,#P_COMMA
CMP r1,r2
JMP[NE] @cbs_done
CALL @p_adv
JMP @cbs_l
cbs_notbase:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[EQ] @cbs_done
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @cbs_done
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @cbs_group
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @cbs_group
MOVI r2,#P_LBRACK
CMP r1,r2
JMP[EQ] @cbs_group
JMP @cbs_done
cbs_group:
CALL @ctor_skip_group
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @cbs_done
LD r1,r0,#W_TKA+1
MOVI r2,#P_COMMA
CMP r1,r2
JMP[NE] @cbs_done
CALL @p_adv
JMP @cbs_l
cbs_done:
LA r1,#NCC_CDSNAP0
CALL @snap_restore
LD r1,r0,#W_CBI_FOUND
SUB r14,r14,r13
LD r15,r14,0
RET
; emit_one_base_construct_this: r1=base type, r2=base-relative offset.
; Constructs one direct base subobject through the current this pointer,
; calling its user default ctor at the offset or recursively constructing it.
emit_one_base_construct_this:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ONE_BT
ST r2,r0,#W_ONE_OFF
LD r1,r0,#W_ONE_BT
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @oab_rec
ST r1,r0,#W_EM_SYM
LD r1,r0,#W_ONE_OFF
CALL @emit_ctor_call_this_offset
JMP @oab_d
oab_rec:
LD r1,r0,#W_ONE_BT
LD r2,r0,#W_ONE_OFF
CALL @emit_implicit_object_at
oab_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ctor_base_init_emit_all: emit all direct base initializers in declaration
; order, using saved snapshots for explicit ones and default construction
; for the rest, then apply derived default member initializers.
ctor_base_init_emit_all:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_CBI_J
cbea_l:
LD r1,r0,#W_METHODTYPE
CALL @base_count
LD r2,r0,#W_CBI_J
CMP r2,r1
JMP[GE] @cbea_done
LD r1,r0,#W_METHODTYPE
LD r2,r0,#W_CBI_J
CALL @base_rec
CMP r1,r0
JMP[EQ] @cbea_done
LD r2,r1,0
ST r2,r0,#W_CBI_BT
LD r2,r1,2
ST r2,r0,#W_CBI_OFF
; explicit initializer snapshot?
LD r1,r0,#W_CBI_J
LA r2,#NCC_BSEEN
ADD r2,r2,r1
LD r3,r2,0
CMP r3,r0
JMP[EQ] @cbea_default
; restore this base item's snapshot
MOVI r2,200
MUL r3,r1,r2
LA r4,#NCC_CDSNAP
ADD r4,r4,r3
ADD r1,r4,r0
CALL @snap_restore
LD r1,r0,#W_CBI_BT
ST r1,r0,#W_CB_BASE
CALL @p_adv
ST r0,r0,#W_CTOR_BRACE
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @cbea_bad
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @cbea_call
MOVI r1,1
ST r1,r0,#W_CTOR_BRACE
cbea_call:
LD r1,r0,#W_CBI_BT
ST r1,r0,#W_CTOR_TY
LD r1,r0,#W_ALLOW_ABSTRACT
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,1
ST r1,r0,#W_ALLOW_ABSTRACT
CALL @p_emit_this_ptr
LD r1,r0,#W_CBI_OFF
CALL @emit_pair_add_offset
CALL @p_ctor_args_emit
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ALLOW_ABSTRACT
ST r0,r0,#W_CTOR_BRACE
JMP @cbea_next
cbea_default:
LD r1,r0,#W_CBI_BT
LD r2,r0,#W_CBI_OFF
CALL @emit_one_base_construct_this
cbea_next:
LD r1,r0,#W_CBI_J
ADD r1,r1,r13
ST r1,r0,#W_CBI_J
JMP @cbea_l
cbea_done:
LD r1,r0,#W_METHODTYPE
CALL @emit_defmem_this
JMP @cbea_ret
cbea_bad:
MOVI r1,23
CALL @p_err
cbea_ret:
SUB r14,r14,r13
LD r15,r14,0
RET
; p_ctor_init_emits: constructor entry; apply default member initializers
; and an optional ": member(expr), ..." initializer list.
p_ctor_init_emits:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_INIT_EXN
; no mem-initializer list: default-construct base, apply derived defaults
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcie_no_list
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLON
CMP r1,r2
JMP[NE] @pcie_no_list
; find an explicit base initializer anywhere in the list; base construction
; always runs before derived member initializers/initializers defaults
CALL @ctor_base_init_scan
CMP r1,r0
JMP[EQ] @pcie_list_default_base
CALL @ctor_base_init_emit_all
LA r1,#NCC_CDSNAP0
CALL @snap_restore
CALL @p_adv
JMP @pcie_l
pcie_no_list:
LD r1,r0,#W_METHODTYPE
CALL @emit_base_construct_this
LD r1,r0,#W_METHODTYPE
CALL @emit_defmem_this
JMP @pcie_implicit
pcie_list_default_base:
LD r1,r0,#W_METHODTYPE
CALL @emit_base_construct_this
LD r1,r0,#W_METHODTYPE
CALL @emit_defmem_this
CALL @p_adv
pcie_l:
; skip explicit base initializers when walking the list for members
CALL @ctor_item_base_index
CMPS r1,r0
JMP[LT] @pcie_member
CALL @p_adv
CALL @ctor_skip_group
JMP @pcie_next
pcie_member:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pcie_bad
ST r0,r0,#W_ML_SOFT
LD r1,r0,#W_METHODTYPE
CALL @p_member_lookup
ST r1,r0,#W_INIT_OFF
ST r2,r0,#W_INIT_TY
; remember explicit member offsets to avoid implicit default construction
LD r2,r0,#W_INIT_EXN
MOVI r3,64
CMP r2,r3
JMP[GE] @pcie_expl_done
LA r4,#NCC_EXPL
ADD r4,r4,r2
LD r5,r0,#W_INIT_OFF
ST r5,r4,0
ADD r2,r2,r13
ST r2,r0,#W_INIT_EXN
pcie_expl_done:
; class-typed member with a constructor: construct in place
LD r1,r0,#W_INIT_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pcie_scalar
LD r1,r0,#W_INIT_TY
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pcie_scalar
; this member address pair + constructor arg list
CALL @p_emit_this_ptr
LA r1,#I_PUSH
LD r2,r0,#W_INIT_OFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LD r1,r0,#W_INIT_TY
ST r1,r0,#W_CTOR_TY
ST r0,r0,#W_CTOR_BRACE
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcie_mcall
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @pcie_mcall
MOVI r1,1
ST r1,r0,#W_CTOR_BRACE
pcie_mcall:
CALL @p_ctor_args_emit
ST r0,r0,#W_CTOR_BRACE
JMP @pcie_next
pcie_scalar:
CALL @p_emit_this_ptr
LA r1,#I_PUSH
LD r2,r0,#W_INIT_OFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
; reference members bind the referenced lvalue address pair
LD r1,r0,#W_INIT_TY
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pcie_ref
; '(' expression ')' or '{' expression '}' / empty braces
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcie_scalar_paren
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @pcie_scalar_paren
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcie_sbrace_expr
LD r1,r0,#W_TKA+1
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[NE] @pcie_sbrace_expr
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
CALL @p_adv
JMP @pcie_scalar_done
pcie_sbrace_expr:
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
JMP @pcie_scalar_done
pcie_scalar_paren:
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
pcie_scalar_done:
LD r1,r0,#W_INIT_TY
CALL @px_cast_stack
ST r0,r0,#W_LBIT
LD r1,r0,#W_INIT_TY
MOVI r2,0
MOVI r3,2
CALL @px_emit_store
JMP @pcie_next
pcie_ref:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcie_ref_paren
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @pcie_ref_paren
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcie_ref_bexpr
LD r1,r0,#W_TKA+1
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[NE] @pcie_ref_bexpr
MOVI r1,84
CALL @p_err
pcie_ref_bexpr:
CALL @p_assign
LD r1,r0,#W_INIT_TY
LD r2,r0,#W_LTYPE
CALL @try_user_conv_op
CALL @ref_bind_pair
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
JMP @pcie_ref_store
pcie_ref_paren:
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_assign
LD r1,r0,#W_INIT_TY
LD r2,r0,#W_LTYPE
CALL @try_user_conv_op
CALL @ref_bind_pair
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
pcie_ref_store:
ST r0,r0,#W_LBIT
LD r1,r0,#W_INIT_TY
CALL @ty_base
CALL @ty_ptr
MOVI r2,0
MOVI r3,2
CALL @px_emit_store
JMP @pcie_next
pcie_next:
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pcie_l
pcie_implicit:
CALL @emit_vptr_store_this
CALL @emit_implicit_members
JMP @pcie_d
pcie_bad:
MOVI r1,23
CALL @p_err
pcie_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; new T / new T[n]: malloc(sizeof T) / malloc(n * sizeof T), typed T*.
; n is a 32-bit size in this phase; the high eval word is dropped.
pu_new:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
ST r0,r0,#W_NEW_PLACE
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pu_new_not_place
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pu_new_not_place
CALL @p_adv
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
MOVI r1,1
ST r1,r0,#W_NEW_PLACE
pu_new_not_place:
CALL @p_typespec
CALL @p_ptr_suffix
ST r1,r0,#W_NEWTY
LD r1,r0,#W_NEWTY
CALL @check_not_abstract
LD r1,r0,#W_NEW_PLACE
CMP r1,r0
JMP[NE] @pu_place
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[NE] @pu_new_arr
LD r1,r0,#W_NEWTY
CALL @ty_size
ST r1,r0,#W_TY_TMP
LA r1,#I_PUSH
LD r2,r0,#W_TY_TMP
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
; class types construct through a constructor when one exists
LD r1,r0,#W_NEWTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pu_new_valuechk
CALL @pu_new_malloc
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pu_new_class_def
LA r1,#I_DUP2
CALL @ir_op
LD r1,r0,#W_NEWTY
ST r1,r0,#W_CTOR_TY
CALL @p_ctor_args_emit
JMP @pu_new_type
pu_new_class_def:
LD r1,r0,#W_NEWTY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pu_new_type
ST r1,r0,#W_CTOR_SYM
LA r1,#I_DUP2
CALL @ir_op
LD r2,r0,#W_CTOR_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
JMP @pu_new_type
pu_new_valuechk:
; new T(init): drop the high word, keep the pointer for the store and result
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pu_new_plain
CALL @pu_new_malloc
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_POP
CALL @ir_op
LA r1,#I_DUP
CALL @ir_op
CALL @p_adv
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_NEWTY
CALL @ty_store_code
ADD r2,r1,r0
LA r1,#I_STORE
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @pu_new_type
pu_new_plain:
CALL @pu_new_malloc
JMP @pu_new_type
pu_place:
; placement new: target pointer pair is already on the eval stack
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[NE] @pu_place_arr
LD r1,r0,#W_NEWTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pu_place_scalar
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pu_place_class_def
LA r1,#I_DUP2
CALL @ir_op
LD r1,r0,#W_NEWTY
ST r1,r0,#W_CTOR_TY
CALL @p_ctor_args_emit
JMP @pu_new_type
pu_place_class_def:
LD r1,r0,#W_NEWTY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pu_new_type
ST r1,r0,#W_CTOR_SYM
LA r1,#I_DUP2
CALL @ir_op
LD r2,r0,#W_CTOR_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
JMP @pu_new_type
pu_place_arr:
; placement array: evaluate the bound (for side effects) and construct
; class elements in place with their default constructor if present.
CALL @p_adv
LA r1,#I_DUP2
CALL @ir_op
LA r1,#I_POP
CALL @ir_op
CALL @arr_temp
ST r1,r0,#W_ARR_OP
LD r1,r0,#W_ARR_OP
CALL @art_st_off
CALL @p_assign
CALL @p_emit_rv
CALL @arr_temp
ST r1,r0,#W_ARR_ON
LD r1,r0,#W_ARR_ON
CALL @art_st_off
MOVI r1,#P_RBRACK
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_NEWTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pu_place_arr_done
ST r0,r0,#W_ARR_HDR
LD r1,r0,#W_NEWTY
CALL @ty_size
ST r1,r0,#W_ARR_ESZ
LD r1,r0,#W_NEWTY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
ST r1,r0,#W_ARR_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pu_place_arr_done
CALL @arr_emit_ctor_loop
pu_place_arr_done:
JMP @pu_new_type
pu_place_scalar:
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pu_new_type
LA r1,#I_POP
CALL @ir_op
LA r1,#I_DUP
CALL @ir_op
CALL @p_adv
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_NEWTY
CALL @px_cast_stack
LD r1,r0,#W_NEWTY
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @pu_new_type
pu_new_arr:
CALL @p_adv
CALL @p_assign
CALL @p_emit_rv
; class arrays carry a length cookie and run a default-ctor loop
LD r1,r0,#W_NEWTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pna_struct
LD r1,r0,#W_NEWTY
CALL @ty_size
ST r1,r0,#W_TY_TMP
LA r1,#I_PUSH
LD r2,r0,#W_TY_TMP
CALL @ir_emit
LA r1,#I_MUL
CALL @ir_op
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r1,#P_RBRACK
MOVI r2,10
CALL @p_expect_p
CALL @pu_new_malloc
JMP @pu_new_type
pna_struct:
; save element count in a frame temp
CALL @arr_temp
ST r1,r0,#W_ARR_ON
LD r1,r0,#W_ARR_ON
CALL @art_st_off
CALL @arr_temp
ST r1,r0,#W_ARR_OP
; header bytes and element size
LD r1,r0,#W_NEWTY
CALL @arr_hdr_size
ST r1,r0,#W_ARR_HDR
LD r1,r0,#W_NEWTY
CALL @ty_size
ST r1,r0,#W_ARR_ESZ
; raw = malloc(n * esz + hdr)
LD r1,r0,#W_ARR_ON
CALL @art_ld_off
LD r1,r0,#W_ARR_ESZ
CALL @art_push_imm
LA r1,#I_MUL
CALL @ir_op
LD r1,r0,#W_ARR_HDR
CALL @art_push_imm
LA r1,#I_ADD
CALL @ir_op
MOVI r1,0
CALL @art_push_imm
MOVI r1,#P_RBRACK
MOVI r2,10
CALL @p_expect_p
CALL @pu_new_malloc
; drop pointer high word and save raw base
LA r1,#I_POP
CALL @ir_op
LD r1,r0,#W_ARR_OP
CALL @art_st_off
; store count at raw base
LD r1,r0,#W_ARR_OP
CALL @art_ld_off
LD r1,r0,#W_ARR_ON
CALL @art_ld_off
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
; default constructor loop when one exists
LD r1,r0,#W_NEWTY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
ST r1,r0,#W_ARR_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pna_noctor
CALL @arr_emit_ctor_loop
pna_noctor:
; result = raw + hdr, as a two-word pointer pair
LD r1,r0,#W_ARR_OP
CALL @art_ld_off
LD r1,r0,#W_ARR_HDR
CALL @art_push_imm
LA r1,#I_ADD
CALL @ir_op
MOVI r1,0
CALL @art_push_imm
JMP @pu_new_type
pu_new_type:
LD r1,r0,#W_NEWTY
CALL @ty_ptr
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
ST r0,r0,#W_NEW_PLACE
SUB r14,r14,r13
LD r15,r14,0
JMP @pu_done
; pu_new_malloc: emit malloc(size) where the size pair is already on the
; eval stack; result is the pointer pair.  r1 must stay free for p_err.
pu_new_malloc:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_MALLOCSYM
CMP r2,r0
JMP[EQ] @pnm_nosym
SUB r2,r2,r13
MOVI r3,1
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
SUB r14,r14,r13
LD r15,r14,0
RET
pnm_nosym:
MOVI r1,3
JMP @p_err
; static_cast<T>(e) / reinterpret_cast / const_cast: lower to the existing
; C cast machinery.  dynamic_cast<T*>(e) has its own runtime hierarchy check.
pu_dynamic_cast:
; save outer cast kind and mark this cast as dynamic_cast (5)
LD r1,r0,#W_CAST_KIND
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,5
ST r1,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CAST_KIND
CALL @p_adv
MOVI r1,#P_LT
MOVI r2,9
CALL @p_expect_p
CALL @p_cast_type
ST r1,r0,#W_CASTTYPE
LD r1,r0,#W_CASTTYPE
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,#P_GT
MOVI r2,10
CALL @p_expect_p
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
LD r1,r0,#W_CASTTYPE
CALL @expect_set
CALL @p_assign
CALL @expect_leave
CALL @p_emit_rv
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
; restore target type and current cast kind after nested operand casts
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_CASTTYPE
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_CAST_KIND
; reference-to-polymorphic-class runtime cast
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pdc_ref
; pointer-to-polymorphic-class runtime cast when both sides have vclasses
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pdc_fallback
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pdc_fallback
LD r1,r0,#W_CASTTYPE
CALL @ty_base
ST r1,r0,#W_DYN_TCLS
LD r1,r0,#W_ETYPE
CALL @ty_base
ST r1,r0,#W_DYN_SCLS
LD r1,r0,#W_DYN_TCLS
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @pdc_fallback
LD r2,r1,4
ST r2,r0,#W_DYN_TID
LD r1,r0,#W_DYN_SCLS
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @pdc_fallback
LD r2,r1,1
ST r2,r0,#W_DYN_VOFF
; check base conversion access and pointer const rules for static upcasts
LD r1,r0,#W_CASTTYPE
LD r2,r0,#W_ETYPE
CALL @base_conv_check
LD r1,r0,#W_CASTTYPE
LD r2,r0,#W_ETYPE
CALL @ptr_const_check
CMP r1,r0
JMP[NE] @pdc_ptr_const_ok
MOVI r1,11
CALL @p_err
pdc_ptr_const_ok:
LA r1,#I_DYNCAST
LD r2,r0,#W_DYN_TID
LD r3,r0,#W_DYN_VOFF
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
JMP @pdc_done
pdc_ref:
; reference dynamic_cast: operand must be a polymorphic class lvalue
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pdc_fallback
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @pdc_fallback
LD r1,r0,#W_CASTTYPE
CALL @ty_base
ST r1,r0,#W_DYN_TCLS
LD r1,r0,#W_DYN_TCLS
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @pdc_fallback
LD r2,r1,4
ST r2,r0,#W_DYN_TID
LD r1,r0,#W_ETYPE
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @pdc_fallback
LD r2,r1,1
ST r2,r0,#W_DYN_VOFF
CALL @ref_cast_const_check
LD r1,r0,#W_CASTTYPE
LD r2,r0,#W_ETYPE
CALL @base_conv_check
; normalize lvalue address to a pointer pair
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @pdc_ref_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pdc_ref_pair:
LA r1,#I_DYNCAST
LD r2,r0,#W_DYN_TID
LD r3,r0,#W_DYN_VOFF
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r3,0x80000000
BOOL.14 r2,r2,r3
CALL @ir_emit
LD r1,r0,#W_DYN_TCLS
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
ST r0,r0,#W_LBIT
; explicit reference cast result constness comes from the target referent
LD r1,r0,#W_CASTTYPE
CALL @ty_is_cref
ST r1,r0,#W_LCONST
; restore outer cast kind before continuing postfix parsing
ADDI r14,r14,-3
LD r1,r14,0
ST r1,r0,#W_CAST_KIND
CALL @p_postfix_loop
JMP @pu_done
pdc_fallback:
LD r1,r0,#W_CASTTYPE
CALL @px_cast_stack
pdc_done:
; restore outer cast kind
ADDI r14,r14,-3
LD r1,r14,0
ST r1,r0,#W_CAST_KIND
LD r1,r0,#W_CASTTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_postfix_loop
JMP @pu_done
; static_cast<T>(e) / reinterpret_cast / const_cast: type is parsed inside
; angle brackets.
pu_cpp_cast:
; select cast kind before consuming the keyword, saving the outer kind and
; this cast's kind on the parser stack across nested casts in the operand
LD r1,r0,#W_TKA+1
MOVI r2,#KW_STATIC_CAST
CMP r1,r2
JMP[EQ] @puc_kind_static
MOVI r2,#KW_REINTERPRET_CAST
CMP r1,r2
JMP[EQ] @puc_kind_reinterp
MOVI r1,4
JMP @puc_kind_set
puc_kind_static:
MOVI r1,2
JMP @puc_kind_set
puc_kind_reinterp:
MOVI r1,3
puc_kind_set:
LD r2,r0,#W_CAST_KIND
ST r2,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CAST_KIND
CALL @p_adv
MOVI r1,#P_LT
MOVI r2,9
CALL @p_expect_p
CALL @p_cast_type
ST r1,r0,#W_CASTTYPE
LD r1,r0,#W_CASTTYPE
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,#P_GT
MOVI r2,10
CALL @p_expect_p
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
LD r1,r0,#W_CASTTYPE
CALL @expect_set
CALL @p_assign
CALL @expect_leave
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @puc_cast_keep_lv
CALL @p_emit_rv
puc_cast_keep_lv:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
; restore target type and this cast's kind after nested operand casts
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_CASTTYPE
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_CAST_KIND
; validate const_cast target/source categories
LD r1,r0,#W_CAST_KIND
MOVI r2,4
CMP r1,r2
JMP[NE] @puc_cast_kind_ok
CALL @constcast_validate
puc_cast_kind_ok:
LD r1,r0,#W_CASTTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @puc_cast_norm
CALL @ref_cast_const_check
CALL @emit_ref_cast_result
ADDI r14,r14,-3
LD r1,r14,0
ST r1,r0,#W_CAST_KIND
CALL @p_postfix_loop
JMP @pu_done
puc_cast_norm:
LD r1,r0,#W_CONV_EXPLICIT
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,1
ST r1,r0,#W_CONV_EXPLICIT
LD r1,r0,#W_CASTTYPE
CALL @px_cast_stack
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CONV_EXPLICIT
ADDI r14,r14,-3
LD r1,r14,0
ST r1,r0,#W_CAST_KIND
LD r1,r0,#W_CASTTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
CALL @p_postfix_loop
JMP @pu_done
pu_ptr:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pu_post
LD r1,r0,#W_TKA+1
MOVI r2,#P_PLUS
CMP r1,r2
JMP[EQ] @pu_plus
MOVI r2,#P_MINUS
CMP r1,r2
JMP[EQ] @pu_minus
MOVI r2,#P_BANG
CMP r1,r2
JMP[EQ] @pu_lnot
MOVI r2,#P_TILDE
CMP r1,r2
JMP[EQ] @pu_not
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pu_incdec
MOVI r2,#P_DEC
CMP r1,r2
JMP[EQ] @pu_incdec
MOVI r2,#P_AMP
CMP r1,r2
JMP[EQ] @pu_addr
MOVI r2,#P_STAR
CMP r1,r2
JMP[EQ] @pu_deref
JMP @pu_post
pu_plus:
CALL @p_adv
CALL @p_unary
CALL @p_emit_rv
MOVI r1,#BIN_ADD
CALL @try_overload_unop
CMP r1,r0
JMP[NE] @pu_done
CALL @px_op_convert_class
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pu_plus_cls_ok
MOVI r1,69
CALL @p_err
pu_plus_cls_ok:
LD r1,r0,#W_ETYPE
CALL @px_promote
ST r1,r0,#W_ETYPE
JMP @pu_done
pu_minus:
CALL @p_adv
CALL @p_unary
CALL @p_emit_rv
MOVI r1,#BIN_SUB
CALL @try_overload_unop
CMP r1,r0
JMP[NE] @pu_done
CALL @px_op_convert_class
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pu_minus_cls_ok
MOVI r1,69
CALL @p_err
pu_minus_cls_ok:
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pu_minus_d
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[NE] @pu_minus_int
LA r1,#I_FNEG
CALL @ir_op
JMP @pu_done
pu_minus_d:
LA r1,#I_DNEG
CALL @ir_op
JMP @pu_done
pu_minus_int:
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[NE] @pu_minus_i
LA r1,#I_LLNEG
MOVI r2,0
CALL @ir_emit
JMP @pu_done
pu_minus_i:
LD r1,r0,#W_ETYPE
CALL @px_promote
ST r1,r0,#W_ETYPE
LA r1,#I_NEG
CALL @ir_op
JMP @pu_done
pu_lnot:
CALL @p_adv
CALL @p_unary
CALL @p_emit_rv
MOVI r1,#OP_UNOT
CALL @try_overload_unop
CMP r1,r0
JMP[NE] @pu_done
CALL @px_conv_bool_class
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pu_lnot_d
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pu_lnot_ll
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pu_lnot_i
pu_lnot_ll:
LA r1,#I_LLBOOL
MOVI r2,0
CALL @ir_emit
JMP @pu_lnot_i
pu_lnot_d:
LA r1,#I_DBOOL
MOVI r2,0
CALL @ir_emit
pu_lnot_i:
LA r1,#I_LNOT
CALL @ir_op
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
JMP @pu_done
pu_not:
CALL @p_adv
CALL @p_unary
CALL @p_emit_rv
MOVI r1,#OP_UBITNOT
CALL @try_overload_unop
CMP r1,r0
JMP[NE] @pu_done
CALL @px_op_convert_class
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pu_not_cls_ok
MOVI r1,69
CALL @p_err
pu_not_cls_ok:
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[NE] @pu_not_i
LA r1,#I_PUSH
LA r2,0xFFFFFFFF
CALL @ir_emit
LA r1,#I_PUSH
LA r2,0xFFFFFFFF
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_XOR
CALL @ir_emit
JMP @pu_done
pu_not_i:
LD r1,r0,#W_ETYPE
CALL @px_promote
ST r1,r0,#W_ETYPE
LA r1,#I_NOT
CALL @ir_op
JMP @pu_done
pu_addr:
CALL @p_adv
; &Class::member -> data member pointer (or &Class::static_data)
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pu_addr_generic
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pu_addr_generic
LD r1,r0,#W_TKB+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @pu_addr_generic
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pu_addr_generic
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_MP_CLS
CALL @p_adv
CALL @p_adv
MOVI r1,1
ST r1,r0,#W_ML_SOFT
LD r1,r0,#W_MP_CLS
CALL @p_member_lookup
ST r1,r0,#W_MP_OFF
ST r2,r0,#W_MP_MEMTY
ST r0,r0,#W_ML_SOFT
LD r2,r0,#W_MP_MEMTY
CMP r2,r0
JMP[EQ] @pu_addr_qmethod
LD r3,r0,#W_MEMBIT
LA r4,0x40000000
CMP r3,r4
JMP[EQ] @pu_addr_qstatic
LA r1,#I_PUSH
LD r2,r0,#W_MP_OFF
CALL @ir_emit
LD r1,r0,#W_MP_MEMTY
LD r2,r0,#W_MP_CLS
CALL @ty_memptr
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
ST r0,r0,#W_LCONST
JMP @pu_done
pu_addr_qstatic:
LD r1,r0,#W_MP_OFF
CALL @px_addr_g
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_MP_MEMTY
CALL @ty_ptr
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pu_done
pu_addr_qmethod:
; &Class::method -> symbol index (member function pointer for non-static
; methods; ordinary function pointer for static methods), resolving
; overloads against the expected target type when present
LD r1,r0,#W_MP_CLS
LD r2,r0,#W_EXPECT_TY
CALL @mf_find_addr
CMPS r1,r0
JMP[LT] @pu_addr_qbad
ST r1,r0,#W_MP_OFF
CALL @p_adv
LD r1,r0,#W_MFT_STATIC
CMP r1,r0
JMP[NE] @pu_addr_qsm
LD r1,r0,#W_MP_OFF
CALL @ty_func_from_method
ST r1,r0,#W_MF_FTYPE
LD r1,r0,#W_MP_CLS
LD r2,r0,#W_MF_FTYPE
CALL @ty_mfunc
ST r1,r0,#W_ETYPE
LA r1,#I_PUSH
LD r2,r0,#W_MP_OFF
CALL @ir_emit
ST r0,r0,#W_LVAL
ST r0,r0,#W_LCONST
JMP @pu_done
pu_addr_qsm:
; static method address: ordinary pointer-to-function value (symbol pair)
LD r1,r0,#W_MP_OFF
CALL @ty_func_from_method
CALL @ty_ptr
ST r1,r0,#W_ETYPE
LA r1,#I_PUSH
LD r2,r0,#W_MP_OFF
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
ST r0,r0,#W_LVAL
ST r0,r0,#W_LCONST
JMP @pu_done
pu_addr_qbad:
MOVI r1,72
CALL @p_err
pu_addr_generic:
CALL @p_unary
; class operand: overloaded unary operator&()
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pu_addr_not_class
MOVI r1,#BIN_AND
CALL @try_overload_unop
CMP r1,r0
JMP[NE] @pu_done
pu_addr_not_class:
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pu_addr_ok
; &func: the function designator is already a pointer value
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pu_addr_err
LD r1,r0,#W_ETYPE
CALL @ty_base
CALL @ty_kind
MOVI r2,#TY_FUNC
CMP r1,r2
JMP[EQ] @pu_addr_func
pu_addr_err:
MOVI r1,34
CALL @p_err
pu_addr_func:
ST r0,r0,#W_LVAL
JMP @pu_done
pu_addr_ok:
LD r1,r0,#W_LTYPE
LD r2,r0,#W_LCONST
CMP r2,r0
JMP[NE] @pu_addr_const
CALL @ty_ptr
JMP @pu_addr_ty_done
pu_addr_const:
CALL @ty_ptr_const
pu_addr_ty_done:
ST r1,r0,#W_ETYPE
LD r2,r0,#W_LVAL
MOVI r3,2
CMP r2,r3
JMP[EQ] @pu_addr_far
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pu_addr_far:
ST r0,r0,#W_LVAL
JMP @pu_done
pu_deref:
CALL @p_adv
CALL @p_unary
CALL @p_emit_rv
; class operand: overloaded unary operator*()
MOVI r1,#BIN_MUL
CALL @try_overload_unop
CMP r1,r0
JMP[NE] @pu_done
; class operand without member operator*(): try a pointer conversion operator
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pu_deref_no_cls_conv
CALL @px_op_convert_class_ptr
pu_deref_no_cls_conv:
LD r1,r0,#W_ETYPE
CALL @ty_is_funcptr
CMP r1,r0
JMP[NE] @pu_done
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pu_deref_ok
MOVI r1,68
CALL @p_err
pu_deref_ok:
LD r1,r0,#W_ETYPE
CALL @ty_ptr_is_const
ST r1,r0,#W_LCONST
LD r1,r0,#W_ETYPE
CALL @ty_base
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_RVAL
MOVI r1,2
ST r1,r0,#W_LVAL
JMP @pu_done
pu_sizeof:
CALL @p_adv
; sizeof on a string literal: type char[N], N includes the NUL (decoded
; lengths sum; adjacent literals concatenate).  Handled lexically so the
; literal keeps its char* value form elsewhere.
LD r1,r0,#W_TKA
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @pu_sz_chkparen
CALL @p_strlit_len
ST r1,r0,#W_TY_ID
JMP @pu_sz_push
pu_sz_chkparen:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pu_sz_afterparen
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pu_sz_afterparen
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @pu_sz_afterparen
CALL @p_adv
CALL @p_strlit_len
ST r1,r0,#W_TY_ID
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
JMP @pu_sz_push
pu_sz_afterparen:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pu_sz_simple
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pu_sz_simple
CALL @p_peek
LA r1,#W_TKB
CALL @p_tok_is_type
CMP r1,r0
JMP[NE] @pu_sz_paren_type
CALL @peek_std_type_info
CMP r1,r0
JMP[EQ] @pu_sz_paren_name
pu_sz_paren_type:
CALL @p_adv
CALL @p_typespec
CALL @p_ptr_suffix
CALL @ty_size
ST r1,r0,#W_TY_ID
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
JMP @pu_sz_push
pu_sz_paren_name:
LD r1,r0,#W_TKB
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pu_sz_expr
CALL @p_adv
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pu_sz_paren_expr
LD r1,r0,#W_TKB+1
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[NE] @pu_sz_paren_expr
CALL @p_sizeof_name
ST r1,r0,#W_TY_ID
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
JMP @pu_sz_push
pu_sz_paren_expr:
; same ISO no-evaluation rule as pu_sz_expr (operand code is rewound)
LD r1,r0,#W_IRPC
ST r1,r14,0
ADD r14,r14,r13
ST r0,r0,#W_STRLIT
CALL @p_unary
LD r1,r0,#W_STRLIT
CMP r1,r0
JMP[NE] @szp_str
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @szp_etype
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @szp_etype
LD r1,r0,#W_LTYPE
CALL @ty_size
ST r1,r0,#W_TY_ID
JMP @szp_have
szp_str:
LD r1,r0,#W_STRLIT
ST r1,r0,#W_TY_ID
JMP @szp_have
szp_etype:
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ty_size
ST r1,r0,#W_TY_ID
szp_have:
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_IRPC
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
JMP @pu_sz_push
pu_sz_simple:
CALL @p_is_type
CMP r1,r0
JMP[EQ] @pu_sz_ident
CALL @p_typespec
CALL @p_ptr_suffix
CALL @ty_size
ST r1,r0,#W_TY_ID
JMP @pu_sz_push
pu_sz_ident:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pu_sz_expr
CALL @p_sizeof_name
ST r1,r0,#W_TY_ID
JMP @pu_sz_push
pu_sz_expr:
; ISO C: the operand of sizeof is not evaluated.  Parse it for its type,
; then rewind the IR write pointer so no operand code runs (nested
; sizeof operands save/restore their own pointer on the frame stack).
LD r1,r0,#W_IRPC
ST r1,r14,0
ADD r14,r14,r13
ST r0,r0,#W_STRLIT
CALL @p_unary
; ISO C: a string literal operand has type char[N] (recorded by
; pp_string); real array lvalues keep their array type as well.
LD r1,r0,#W_STRLIT
CMP r1,r0
JMP[NE] @szs_str
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @szs_etype
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @szs_etype
LD r1,r0,#W_LTYPE
CALL @ty_size
ST r1,r0,#W_TY_ID
JMP @szs_have
szs_str:
LD r1,r0,#W_STRLIT
ST r1,r0,#W_TY_ID
JMP @szs_have
szs_etype:
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ty_size
ST r1,r0,#W_TY_ID
szs_have:
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_IRPC
pu_sz_push:
LD r2,r0,#W_TY_ID
LA r1,#I_PUSH
CALL @ir_emit
MOVI r2,0
LA r1,#I_PUSH
CALL @ir_emit
MOVI r1,#T_ULONGLONG
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pu_done


p_strlit_len:
ST r15,r14,0
ADD r14,r14,r13
CALL @str_add_cur
ST r1,r0,#W_STRLIT
CALL @p_adv
psl_more:
LD r1,r0,#W_TKA
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @psl_done
LD r1,r0,#W_STRP
SUB r1,r1,r13
ST r1,r0,#W_STRP
CALL @str_add_cur
CALL @p_adv
JMP @psl_more
psl_done:
LD r1,r0,#W_STRP
LD r2,r0,#W_STRLIT
SUB r1,r1,r2
SUB r14,r14,r13
LD r15,r14,0
RET

; _Alignof(type-name): C11 alignment query. Returns size_t-compatible uint.
pu_alignof:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_is_type
CMP r1,r0
JMP[NE] @pua_type
CALL @p_peek
LA r1,#W_TKB
CALL @p_tok_is_type
CMP r1,r0
JMP[EQ] @pua_bad
pua_type:
CALL @p_typespec
CALL @p_ptr_suffix
CALL @ty_align
ST r1,r0,#W_TY_ID
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r2,r0,#W_TY_ID
LA r1,#I_PUSH
CALL @ir_emit
MOVI r2,0
LA r1,#I_PUSH
CALL @ir_emit
MOVI r1,#T_ULONGLONG
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pu_done
pua_bad:
MOVI r1,79
CALL @p_err

; _Generic(controlling, type: expr, ..., default: expr)
; The controlling expression is parsed for its type but its IR is discarded,
; so it is not evaluated. Only the selected association is compiled.
pu_generic:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
LD r1,r0,#W_IRPC
ST r1,r0,#W_GEN_TMP
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r0,#W_GEN_TYPE
LD r1,r0,#W_GEN_TMP
ST r1,r0,#W_IRPC
ST r0,r0,#W_LVAL
MOVI r1,#P_COMMA
MOVI r2,24
CALL @p_expect_p
ST r0,r0,#W_GEN_DONE
pug_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pug_assoc
LD r1,r0,#W_TKA+1
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @pug_close
pug_assoc:
MOVI r1,#KW_DEFAULT
CALL @p_at_k
CMP r1,r0
JMP[NE] @pug_default
CALL @p_typespec
CALL @p_ptr_suffix
ST r1,r0,#W_ISO_TMP
MOVI r1,#P_COLON
MOVI r2,12
CALL @p_expect_p
LD r1,r0,#W_GEN_DONE
CMP r1,r0
JMP[NE] @pug_skip
LD r1,r0,#W_ISO_TMP
LD r2,r0,#W_GEN_TYPE
CMP r1,r2
JMP[NE] @pug_skip
CALL @p_assign
MOVI r1,1
ST r1,r0,#W_GEN_DONE
JMP @pug_after
pug_default:
CALL @p_adv
MOVI r1,#P_COLON
MOVI r2,12
CALL @p_expect_p
LD r1,r0,#W_GEN_DONE
CMP r1,r0
JMP[NE] @pug_skip
CALL @p_assign
MOVI r1,1
ST r1,r0,#W_GEN_DONE
JMP @pug_after
pug_skip:
CALL @p_skip_generic
pug_after:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pug_syn
LD r1,r0,#W_TKA+1
MOVI r2,#P_COMMA
CMP r1,r2
JMP[NE] @pug_end_assoc
CALL @p_adv
JMP @pug_l
pug_end_assoc:
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @pug_close
pug_syn:
MOVI r1,81
CALL @p_err
pug_close:
CALL @p_adv
LD r1,r0,#W_GEN_DONE
CMP r1,r0
JMP[NE] @pug_ok
MOVI r1,82
CALL @p_err
pug_ok:
JMP @pu_done

; p_skip_generic: skip a balanced token sequence, stopping BEFORE a top-level
; ',' or ')' (used for unselected _Generic associations).
p_skip_generic:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_SCAN_DEPTH
psg_l:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @psg_d
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @psg_adv
LD r1,r0,#W_TKA+1
LD r2,r0,#W_SCAN_DEPTH
CMP r2,r0
JMP[NE] @psg_nest
MOVI r2,#P_COMMA
CMP r1,r2
JMP[EQ] @psg_d
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @psg_d
psg_nest:
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @psg_up
MOVI r2,#P_LBRACK
CMP r1,r2
JMP[EQ] @psg_up
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @psg_up
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @psg_dn
MOVI r2,#P_RBRACK
CMP r1,r2
JMP[EQ] @psg_dn
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[EQ] @psg_dn
JMP @psg_adv
psg_up:
LD r2,r0,#W_SCAN_DEPTH
ADD r2,r2,r13
ST r2,r0,#W_SCAN_DEPTH
JMP @psg_adv
psg_dn:
LD r2,r0,#W_SCAN_DEPTH
SUB r2,r2,r13
ST r2,r0,#W_SCAN_DEPTH
psg_adv:
CALL @p_adv
JMP @psg_l
psg_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_sizeof_name: current identifier -> r1 = object type size; consumes it
p_sizeof_name:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @psn_one
CALL @sym_lookup_var
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @psn_one
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @psn_sz
LD r1,r0,#W_TY_ID
CALL @ty_base
ST r1,r0,#W_TY_ID
psn_sz:
LD r1,r0,#W_TY_ID
CALL @ty_size
ST r1,r0,#W_TY_ID
CALL @p_adv
LD r1,r0,#W_TY_ID
JMP @psn_d
psn_one:
MOVI r1,1
psn_d:
SUB r14,r14,r13
LD r15,r14,0
RET

pu_incdec:
LD r1,r0,#W_TKA+1
ST r1,r0,#W_TY_RET
CALL @p_adv
CALL @p_unary
; class operand: overloaded prefix operator++() / operator--()
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pu_inc_scalar
CALL @p_emit_rv
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[NE] @pu_inc_opdec
MOVI r1,#OP_INC
JMP @pu_inc_opgo
pu_inc_opdec:
MOVI r1,#OP_DEC
pu_inc_opgo:
CALL @try_overload_unop
CMP r1,r0
JMP[NE] @pu_done
MOVI r1,69
CALL @p_err
pu_inc_scalar:
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pu_inc_lval_ok
MOVI r1,11
CALL @p_err
pu_inc_lval_ok:
LD r1,r0,#W_LCONST
CMP r1,r0
JMP[EQ] @pu_inc_ok
MOVI r1,11
CALL @p_err
pu_inc_ok:
LD r1,r0,#W_LTYPE
ST r1,r0,#W_TY_ID
CALL @px_inc_step
ST r1,r0,#W_TY_COUNT
ADD r2,r1,r0
LD r4,r0,#W_LVAL
MOVI r5,2
CMP r4,r5
JMP[EQ] @pu_inc_dup2
LA r1,#I_DUP
CALL @ir_op
JMP @pu_inc_dup_done
pu_inc_dup2:
LA r1,#I_DUP2
CALL @ir_op
pu_inc_dup_done:
LD r1,r0,#W_TY_ID
CALL @px_emit_load
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pu_inc_ll
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pu_inc_ll
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pu_inc_dbl
LA r1,#I_PUSH
LD r2,r0,#W_TY_COUNT
CALL @ir_emit
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pu_inc_add
LA r1,#I_SUB
JMP @pu_inc_op
pu_inc_add:
LA r1,#I_ADD
pu_inc_op:
CALL @ir_op
LD r1,r0,#W_TY_ID
MOVI r2,1
LD r3,r0,#W_LVAL
CALL @px_emit_store
LD r1,r0,#W_TY_ID
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
; NB: the prefix operator token was already consumed at entry; do not
; advance again or the following token (often ';') is swallowed.
JMP @pu_done
pu_inc_dbl:
LA r1,#I_PUSH
MOVI r2,1
CALL @ir_emit
LA r1,#I_I2D
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pu_dbl_add
LA r1,#I_DSUB
JMP @pu_dbl_op
pu_dbl_add:
LA r1,#I_DADD
pu_dbl_op:
CALL @ir_op
LD r1,r0,#W_TY_ID
MOVI r2,1
LD r3,r0,#W_LVAL
CALL @px_emit_store
LD r1,r0,#W_TY_ID
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pu_done
pu_inc_ll:
LA r1,#I_PUSH
LD r2,r0,#W_TY_COUNT
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_TY_RET
MOVI r2,#P_INC
CMP r1,r2
JMP[EQ] @pu_ll_add
MOVI r2,#BIN_SUB
JMP @pu_ll_op
pu_ll_add:
MOVI r2,#BIN_ADD
pu_ll_op:
LA r1,#I_LLOP
CALL @ir_emit
LD r1,r0,#W_TY_ID
MOVI r2,1
LD r3,r0,#W_LVAL
CALL @px_emit_store
LD r1,r0,#W_TY_ID
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pu_done
pu_post:
CALL @p_postfix
pu_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_op_convert_class: after p_emit_rv, if the operand is a class lvalue
; with implicit conversion operators to builtin scalar or pointer types,
; emit the conversion when exactly one such operator exists; scalar
; conversion operators take precedence when both categories are declared.
; Multiple distinct implicit conversion operators are ambiguous for C++
; built-in operators and report !C0061.  Parser token is saved/restored.
px_op_convert_class:
ST r15,r14,0
ADD r14,r14,r13
LD r3,r0,#W_CV_RCCONST
ST r3,r14,0
ADD r14,r14,r13
LD r3,r0,#W_LCONST
ST r3,r0,#W_CV_RCCONST
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pocc_d
LD r1,r0,#W_LTYPE
ST r1,r0,#W_OP_SRC
; save parser token around synthesized cv<type> scans
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ST r0,r0,#W_OP_BTY
ST r0,r0,#W_OP_AMB
MOVI r1,2
ST r1,r0,#W_OP_I
pocc_l:
LD r1,r0,#W_OP_I
MOVI r2,15
CMPS r1,r2
JMP[GE] @pocc_scalar_done
; value-returning operator<T>
LD r1,r0,#W_OP_I
CALL @conv_tok_set
LD r1,r0,#W_OP_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @pocc_try_ref
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @pocc_try_ref
LD r1,r0,#W_OP_I
ST r1,r0,#W_OP_TY
CALL @pocc_take_cand
pocc_try_ref:
; reference-returning operator<T&>
LD r1,r0,#W_OP_I
CALL @ty_ref
ST r1,r0,#W_OP_TY
LD r1,r0,#W_OP_TY
CALL @conv_tok_set
LD r1,r0,#W_OP_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @pocc_next
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @pocc_next
CALL @pocc_take_cand
pocc_next:
LD r1,r0,#W_OP_I
ADD r1,r1,r13
ST r1,r0,#W_OP_I
JMP @pocc_l
pocc_scalar_done:
; only fall back to declared pointer conversion operators when no scalar
; conversion candidate (or scalar ambiguity) was found
LD r1,r0,#W_OP_BTY
CMP r1,r0
JMP[NE] @pocc_scan_done
LD r1,r0,#W_OP_AMB
CMP r1,r0
JMP[NE] @pocc_scan_done
pocc_ptr_scan:
ST r0,r0,#W_OP_I
pocc_ptr_l:
LD r1,r0,#W_OP_I
LD r2,r0,#W_CVRES_N
CMPS r1,r2
JMP[GE] @pocc_scan_done
LA r3,#NCC_CVRES
ADD r3,r3,r1
LD r1,r3,0
ST r1,r0,#W_OP_TY
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pocc_ptr_next
; value-returning pointer operator<T*>
LD r1,r0,#W_OP_TY
CALL @conv_tok_set
LD r1,r0,#W_OP_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @pocc_ptr_ref
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @pocc_ptr_ref
CALL @pocc_take_cand
pocc_ptr_ref:
; reference-returning operator<T*&>
LD r1,r0,#W_OP_TY
CALL @ty_ref
ST r1,r0,#W_OP_TY
LD r1,r0,#W_OP_TY
CALL @conv_tok_set
LD r1,r0,#W_OP_SRC
CALL @mt_lookup_conv
CMP r1,r0
JMP[EQ] @pocc_ptr_next
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @pocc_ptr_next
CALL @pocc_take_cand
pocc_ptr_next:
LD r1,r0,#W_OP_I
ADD r1,r1,r13
ST r1,r0,#W_OP_I
JMP @pocc_ptr_l
pocc_scan_done:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_OP_BTY
CMP r1,r0
JMP[EQ] @pocc_d
LD r1,r0,#W_OP_AMB
CMP r1,r0
JMP[EQ] @pocc_emit
MOVI r1,97
CALL @p_err
pocc_emit:
LD r1,r0,#W_OP_BTY
LD r2,r0,#W_OP_SRC
CALL @try_user_conv_op
CMP r1,r0
JMP[EQ] @pocc_d
CALL @p_emit_rv
pocc_d:
ADDI r14,r14,-1
LD r3,r14,0
ST r3,r0,#W_CV_RCCONST
SUB r14,r14,r13
LD r15,r14,0
RET

; px_op_convert_class_ptr: pointer-only variant for contexts that require a
; built-in pointer operand (unary *, subscripting, or a binary operator with
; a pointer on the other side) even when scalar conversion operators coexist.
px_op_convert_class_ptr:
ST r15,r14,0
ADD r14,r14,r13
LD r3,r0,#W_CV_RCCONST
ST r3,r14,0
ADD r14,r14,r13
LD r3,r0,#W_LCONST
ST r3,r0,#W_CV_RCCONST
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pocc_d
LD r1,r0,#W_LTYPE
ST r1,r0,#W_OP_SRC
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ST r0,r0,#W_OP_BTY
ST r0,r0,#W_OP_AMB
JMP @pocc_ptr_scan

; pocc_take_cand: record W_OP_TY as the sole scalar conversion target, or
; flag ambiguity if a distinct implicit conversion operator was already seen.
pocc_take_cand:
LD r1,r0,#W_OP_BTY
CMP r1,r0
JMP[NE] @ptc_amb
LD r1,r0,#W_OP_TY
ST r1,r0,#W_OP_BTY
RET
ptc_amb:
MOVI r1,1
ST r1,r0,#W_OP_AMB
RET

; op_free_exists: r1=token ptr, r2=class type -> r1=1 if any SK_FUNC with
; this name has a first parameter that accepts the class (ref or by value)
op_free_exists:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: token -3, class type -2, scan index -1
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ADDI r3,r14,-1
ST r1,r3,0
ofe_l:
ADDI r3,r14,-1
LD r2,r3,0
CMPS r2,r0
JMP[LT] @ofe_no
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r5,r3,r4
LD r1,r5,#SY_KIND
MOVI r2,#SK_FUNC
CMP r1,r2
JMP[NE] @ofe_next
ADDI r3,r14,-3
LD r6,r3,0
LD r1,r6,#TK_HASH
LD r2,r5,#SY_HASH
CMP r1,r2
JMP[NE] @ofe_next
LD r1,r6,#TK_LEN
LD r2,r5,#SY_LEN
CMP r1,r2
JMP[NE] @ofe_next
ADD r1,r5,r0
ADDI r2,r6,8
LD r3,r6,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @ofe_next
; check first parameter type accepts the class type
ADDI r3,r14,-1
LD r2,r3,0
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r5,r3,r4
LD r2,r5,#SY_ARG
CMP r2,r0
JMP[EQ] @ofe_next
LD r1,r2,1
ADDI r3,r14,-2
LD r2,r3,0
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @ofe_next
MOVI r1,1
JMP @ofe_d
ofe_next:
ADDI r3,r14,-1
LD r1,r3,0
SUB r1,r1,r13
ST r1,r3,0
JMP @ofe_l
ofe_no:
MOVI r1,0
ofe_d:
ADDI r14,r14,-3
SUB r14,r14,r13
LD r15,r14,0
RET

; op_free_exists2: r1=token ptr, r2=left type, r3=right type -> r1=1 if a
; free function with this operator name has exactly two parameters accepting
; the left and right operand types (used for scalar-LHS/class-RHS logical ops).
op_free_exists2:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: token -4, left type -3, right type -2, scan index -1
ADDI r3,r14,-1
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r3,0
ofe2_l:
ADDI r3,r14,-1
LD r2,r3,0
CMPS r2,r0
JMP[LT] @ofe2_no
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r5,r3,r4
LD r1,r5,#SY_KIND
MOVI r2,#SK_FUNC
CMP r1,r2
JMP[NE] @ofe2_next
ADDI r3,r14,-4
LD r6,r3,0
LD r1,r6,#TK_HASH
LD r2,r5,#SY_HASH
CMP r1,r2
JMP[NE] @ofe2_next
LD r1,r6,#TK_LEN
LD r2,r5,#SY_LEN
CMP r1,r2
JMP[NE] @ofe2_next
ADD r1,r5,r0
ADDI r2,r6,8
LD r3,r6,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @ofe2_next
ADDI r3,r14,-1
LD r2,r3,0
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r5,r3,r4
LD r1,r5,#SY_NP
MOVI r2,2
CMP r1,r2
JMP[NE] @ofe2_next
LD r2,r5,#SY_ARG
CMP r2,r0
JMP[EQ] @ofe2_next
; rank against an applicable built-in operator: require an exact/derived
; class anchor on at least one parameter/argument pair
LD r1,r2,1
ST r1,r0,#W_OFE_P0
LD r1,r2,3
ST r1,r0,#W_OFE_P1
LD r1,r0,#W_OFE_P0
ADDI r3,r14,-3
LD r2,r3,0
CALL @param_arg_class_anchor
ST r1,r0,#W_OFE_ANCH
LD r1,r0,#W_OFE_P1
ADDI r3,r14,-2
LD r2,r3,0
CALL @param_arg_class_anchor
CMP r1,r0
JMP[EQ] @ofe2_anchor_done
MOVI r1,1
ST r1,r0,#W_OFE_ANCH
ofe2_anchor_done:
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_builtin_scalar_ok
CMP r1,r0
JMP[EQ] @ofe2_vals_ok
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_builtin_scalar_ok
CMP r1,r0
JMP[EQ] @ofe2_vals_ok
LD r1,r0,#W_OFE_ANCH
CMP r1,r0
JMP[EQ] @ofe2_next
ofe2_vals_ok:
ADDI r3,r14,-1
LD r2,r3,0
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r5,r3,r4
LD r2,r5,#SY_ARG
LD r1,r2,1
ADDI r3,r14,-3
LD r2,r3,0
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @ofe2_next
ADDI r3,r14,-1
LD r2,r3,0
SHL r3,r2,4
LA r4,#NCC_SYMB
ADD r5,r3,r4
LD r2,r5,#SY_ARG
LD r1,r2,3
ADDI r3,r14,-2
LD r2,r3,0
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @ofe2_next
MOVI r1,1
JMP @ofe2_d
ofe2_next:
ADDI r3,r14,-1
LD r1,r3,0
SUB r1,r1,r13
ST r1,r3,0
JMP @ofe2_l
ofe2_no:
MOVI r1,0
ofe2_d:
ADDI r14,r14,-4
SUB r14,r14,r13
LD r15,r14,0
RET

; op_scalar_conv_ok: r1=target type, r2=source type -> 1 when scalar standard
; conversion between the two types is supported by operator argument casting.
op_scalar_conv_ok:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SCV_T
ST r2,r0,#W_SCV_S
; identical type ids are always accepted (including exact enum matches)
LD r1,r0,#W_SCV_T
LD r2,r0,#W_SCV_S
CMP r1,r2
JMP[EQ] @osc_yes
LD r1,r0,#W_SCV_T
CALL @ty_kind
ST r1,r0,#W_SCV_TK
MOVI r2,#TY_INT
CMP r1,r2
JMP[EQ] @osc_t_ok
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[EQ] @osc_t_ok
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @osc_t_ok
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @osc_t_ok
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @osc_t_ok
JMP @osc_no
osc_t_ok:
LD r1,r0,#W_SCV_S
CALL @ty_kind
ST r1,r0,#W_SCV_SK
MOVI r2,#TY_INT
CMP r1,r2
JMP[EQ] @osc_yes
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[EQ] @osc_yes
MOVI r2,#TY_ENUM
CMP r1,r2
JMP[EQ] @osc_yes
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @osc_yes
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @osc_yes
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @osc_yes
osc_no:
MOVI r1,0
JMP @osc_d
osc_yes:
MOVI r1,1
osc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; op_stash_value: r1=value type; pop a one- or two-word value from the eval
; stack into a fresh frame temp pair and return r1=temp base offset.  Word
; order is preserved for both LL (lo,hi) and double (hi,lo) stack layouts.
op_stash_value:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -2 value type, -1 temp base offset
CALL @arr_temp
ADDI r3,r14,-1
ST r1,r3,0
CALL @arr_temp
ADDI r3,r14,-2
LD r1,r3,0
CALL @mt_words
MOVI r2,1
CMP r1,r2
JMP[NE] @osv_two
ADDI r3,r14,-1
LD r1,r3,0
CALL @px_addr_l
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
JMP @osv_ret
osv_two:
; stack [.., deeper, top]: top -> base+4, then deeper -> base
ADDI r3,r14,-1
LD r1,r3,0
ADDI r1,r1,4
CALL @px_addr_l
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
ADDI r3,r14,-1
LD r1,r3,0
CALL @px_addr_l
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
osv_ret:
ADDI r3,r14,-1
LD r1,r3,0
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; op_reload_value: r1=value type, r2=temp base offset; push the saved value
; back on the eval stack in its original one- or two-word order.
op_reload_value:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
; slots: -2 value type, -1 temp base offset
ADDI r3,r14,-2
LD r1,r3,0
CALL @mt_words
MOVI r2,1
CMP r1,r2
JMP[NE] @orv_two
ADDI r3,r14,-1
LD r1,r3,0
CALL @px_addr_l
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
JMP @orv_d
orv_two:
; reload deeper word (base) then top word (base+4)
ADDI r3,r14,-1
LD r1,r3,0
CALL @px_addr_l
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
ADDI r3,r14,-1
LD r1,r3,0
ADDI r1,r1,4
CALL @px_addr_l
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
orv_d:
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; op_cast_arg: r1=target type, r2=source type; value on eval stack.  For a
; class source, mark the one-word object address as an lvalue so
; px_cast_stack/try_user_conv_op can emit the conversion operator call, then
; preserve caller method-lookup state across the conversion lookup.
op_cast_arg:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
; slots: target -2, source -1
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_OPC_SYM_S
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_OPC_SCN_S
LD r1,r0,#W_MT_LOOKUP
ST r1,r0,#W_OPC_LKP_S
LD r1,r0,#W_MT_RET
ST r1,r0,#W_OPC_RET_S
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @oca_notclass
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_LTYPE
MOVI r1,1
ST r1,r0,#W_LVAL
ST r0,r0,#W_LBIT
oca_notclass:
ADDI r3,r14,-1
LD r2,r3,0
ADDI r3,r14,-2
LD r1,r3,0
ST r2,r0,#W_ETYPE
ST r1,r0,#W_TY_ID
CALL @px_cast_stack
LD r1,r0,#W_OPC_SYM_S
ST r1,r0,#W_MT_SYM
LD r1,r0,#W_OPC_SCN_S
ST r1,r0,#W_MT_SCAN
LD r1,r0,#W_OPC_LKP_S
ST r1,r0,#W_MT_LOOKUP
LD r1,r0,#W_OPC_RET_S
ST r1,r0,#W_MT_RET
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; op_class_conv_to: r1=operand type, r2=target class/union type -> r1=1 when
; an implicit conversion operator returning the target class or an implicit
; conversion constructor of the target class can convert the operand.  Saves
; and restores W_MT_* lookup state around the conversion probes.
op_class_conv_to:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
; slots: operand -2, target -1
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_OP_SYM_S
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_OP_SCN_S
LD r1,r0,#W_MT_LOOKUP
ST r1,r0,#W_OP_LKP_S
LD r1,r0,#W_MT_RET
ST r1,r0,#W_OP_RET_S
; conversion operator only applies when operand is a class/struct
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @occt_tryctor
; derived-to-base by-value/reference class conversion
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @class_derives_from
CMP r1,r0
JMP[NE] @occt_yes
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
MOVI r3,2
CALL @ty_convop_score
CMPS r1,r0
JMP[GE] @occt_yes
; class sources only convert through conversion operators here
ST r0,r0,#W_OP_SCV_S
JMP @occt_restore
occt_tryctor:
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_convctor_score
CMPS r1,r0
JMP[GE] @occt_yes
ST r0,r0,#W_OP_SCV_S
JMP @occt_restore
occt_yes:
MOVI r1,1
ST r1,r0,#W_OP_SCV_S
occt_restore:
LD r1,r0,#W_OP_SYM_S
ST r1,r0,#W_MT_SYM
LD r1,r0,#W_OP_SCN_S
ST r1,r0,#W_MT_SCAN
LD r1,r0,#W_OP_LKP_S
ST r1,r0,#W_MT_LOOKUP
LD r1,r0,#W_OP_RET_S
ST r1,r0,#W_MT_RET
LD r1,r0,#W_OP_SCV_S
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; op_free_arg_conv: r1=parameter type, r2=operand type -> 0 reject,
; 1 by-value argument (possibly needing a scalar cast), 2 class reference
; (exact base or derived-to-base conversion with access checking).
op_free_arg_conv:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: param -3, operand -2, target class -1
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
CALL @op_free_arg_kind
CMP r1,r0
JMP[NE] @ofac_d
; parameter reference?
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @ofac_nonref
; reference target class/union
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-1
ST r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @ofac_ref_class
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @ofac_no
ofac_ref_class:
; derived-to-base reference binding when operand is a class type
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @ofac_ref_conv
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @class_derives_from
CMP r1,r0
JMP[EQ] @ofac_ref_conv
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
CALL @base_conv_check
MOVI r1,2
JMP @ofac_d
ofac_ref_conv:
; class operands probe conversion operators against the reference target so
; derived class results can chain to the base referent; scalar operands use
; the base target for conversion-constructor lookup
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @ofac_ref_ctor_tgt
ADDI r3,r14,-3
LD r2,r3,0
JMP @ofac_ref_probe
ofac_ref_ctor_tgt:
ADDI r3,r14,-1
LD r2,r3,0
ofac_ref_probe:
ADDI r3,r14,-2
LD r1,r3,0
CALL @op_class_conv_to
CMP r1,r0
JMP[EQ] @ofac_no
MOVI r1,4
JMP @ofac_d
ofac_nonref:
; by-value target class requiring conversion?
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @ofac_byval_class
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @ofac_byval_class
JMP @ofac_scalar
ofac_byval_class:
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
CALL @op_class_conv_to
CMP r1,r0
JMP[EQ] @ofac_no
MOVI r1,3
JMP @ofac_d
ofac_scalar:
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
CALL @op_scalar_conv_ok
CMP r1,r0
JMP[NE] @ofac_yes
; class operand with an implicit conversion operator to an arithmetic target
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @ofac_no
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_kind
CALL @kind_is_arith
CMP r1,r0
JMP[EQ] @ofac_no
; preserve method-lookup state while probing conversion operators
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_OP_SYM_S
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_OP_SCN_S
LD r1,r0,#W_MT_LOOKUP
ST r1,r0,#W_OP_LKP_S
LD r1,r0,#W_MT_RET
ST r1,r0,#W_OP_RET_S
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
MOVI r3,2
CALL @ty_convop_score
ST r1,r0,#W_OP_SCV_S
LD r1,r0,#W_OP_SYM_S
ST r1,r0,#W_MT_SYM
LD r1,r0,#W_OP_SCN_S
ST r1,r0,#W_MT_SCAN
LD r1,r0,#W_OP_LKP_S
ST r1,r0,#W_MT_LOOKUP
LD r1,r0,#W_OP_RET_S
ST r1,r0,#W_MT_RET
LD r1,r0,#W_OP_SCV_S
CMPS r1,r0
JMP[LT] @ofac_no
ofac_yes:
MOVI r1,1
JMP @ofac_d
ofac_no:
MOVI r1,0
ofac_d:
ADDI r14,r14,-3
SUB r14,r14,r13
LD r15,r14,0
RET

; op_free_arg_kind: r1=parameter type, r2=operand type -> 0 reject,
; 1 one-word by-value argument, 2 reference argument needing a high zero word.
op_free_arg_kind:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
; slots: -2 param type, -1 operand type
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @ofak_ref
; by-value: parameter and operand types must match exactly
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CMP r1,r2
JMP[NE] @ofak_no
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @ofak_one
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @ofak_one
MOVI r2,#TY_INT
CMP r1,r2
JMP[EQ] @ofak_one
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[EQ] @ofak_one
MOVI r2,#TY_ENUM
CMP r1,r2
JMP[EQ] @ofak_one
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @ofak_one
JMP @ofak_no
ofak_ref:
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @ofak_no
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-1
LD r2,r3,0
CMP r1,r2
JMP[NE] @ofak_no
MOVI r1,2
JMP @ofak_d
ofak_one:
MOVI r1,1
JMP @ofak_d
ofak_no:
MOVI r1,0
ofak_d:
ADDI r14,r14,-2
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_builtin_scalar_ok: r1=type -> r1=1 when the type can participate in a
; built-in arithmetic/logical binary operator (scalar arithmetic kind or class
; with an implicit conversion operator to an arithmetic type).
ty_builtin_scalar_ok:
ST r15,r14,0
ADD r14,r14,r13
ADD r2,r1,r0
MOVI r1,#T_INT
CALL @op_free_arg_conv
CMP r1,r0
MOVI r1,0
JMP[EQ] @tbso_d
MOVI r1,1
tbso_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; param_arg_class_anchor: r1=parameter type, r2=argument type -> r1=1 when
; the argument is an exact/derived class match for the parameter itself or
; its reference base class (used to avoid mixing two user-defined conversions
; in a free-operator candidate when a built-in operator is also viable).
param_arg_class_anchor:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -3 param, -2 arg, -1 ref base
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @paca_notref
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_base
ADDI r3,r14,-1
ST r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @paca_ref_class
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @paca_no
paca_ref_class:
; exact class/union object matches the reference base
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CMP r1,r2
JMP[EQ] @paca_yes
; derived class object to base class reference
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @paca_no
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @class_derives_from
CMP r1,r0
JMP[NE] @paca_yes
JMP @paca_no
paca_notref:
; by-value class/union parameter matches only the same class type
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @paca_bv
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @paca_no
paca_bv:
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
CMP r1,r2
JMP[EQ] @paca_yes
JMP @paca_no
paca_yes:
MOVI r1,1
JMP @paca_d
paca_no:
MOVI r1,0
paca_d:
ADDI r14,r14,-3
SUB r14,r14,r13
LD r15,r14,0
RET

; op_lookup_method: r1=class type, r2=argc, r3=arg-types ptr; current token is
; a synthetic operator method name.  Performs typed method lookup over the
; class and its base graph (mangled name + argument types, arity and
; ref-qualifier filtering), records W_MT_SYM/W_MT_RET/W_MT_SCAN, rejects
; static methods and applies member access control.  W_MT_LOOKUP must hold
; the original receiver class for this adjustment.  Returns 1 when found.
op_lookup_method:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: class -10, argc -9, args -8, base-index -7, found -6,
;        saved-sym -5, ret -4, scan -3, score -2, tie -1
; operator dispatch treats the receiver as an lvalue for ref-qualification;
; the caller supplies receiver constness in W_MT_RCCONST
ST r0,r0,#W_MT_RVCUR
LD r3,r0,#W_TKA+#TK_LEN
LA r2,#W_TKA+#TK_TEXT
CALL @mangle_to_buf
CALL @mtok_from_buf
LA r1,#NCC_TSAVE
ADDI r3,r14,-9
LD r2,r3,0
ADDI r3,r14,-8
LD r3,r3,0
CALL @sym_method_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @olm_bases
ST r1,r0,#W_MT_SYM
CALL @sym_entry
; reject static member operator candidates
LD r2,r1,#SY_USED
LA r3,0x40000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @olm_no
LD r2,r1,#SY_TYPE
ST r2,r0,#W_MT_RET
; declaring class is the pointee of the hidden this parameter type
LD r2,r1,#SY_ARG
LD r2,r2,1
ST r2,r0,#W_OP_SRC
LD r1,r0,#W_OP_SRC
CALL @ty_base
ST r1,r0,#W_MT_SCAN
; member access control (same checks as mt_search)
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r3,r1,#SY_CLS
LD r1,r0,#W_MT_LOOKUP
LD r2,r0,#W_MT_SCAN
CALL @effective_member_access
ST r1,r0,#W_EA_PACK
SHR r2,r1,24
CMP r2,r0
JMP[EQ] @olm_acc_ok
ST r2,r0,#W_EA_LVL
LA r3,0xFFFFFF
BOOL.8 r1,r1,r3
ST r1,r0,#W_EA_OWN
LD r2,r0,#W_CURTHIS
LD r3,r0,#W_EA_OWN
CMP r2,r3
JMP[EQ] @olm_acc_ok
LD r1,r0,#W_EA_OWN
CALL @friend_allowed
CMP r1,r0
JMP[NE] @olm_acc_ok
LD r1,r0,#W_EA_LVL
MOVI r2,2
CMP r1,r2
JMP[NE] @olm_acc_bad
LD r1,r0,#W_CURTHIS
LD r2,r0,#W_EA_OWN
CALL @class_derives_from
CMP r1,r0
JMP[NE] @olm_acc_ok
olm_acc_bad:
MOVI r1,88
CALL @p_err
olm_acc_ok:
MOVI r1,1
JMP @olm_d
olm_bases:
ADDI r3,r14,-10
LD r1,r3,0
CALL @base_count
ADDI r3,r14,-7
LD r2,r3,0
CMP r2,r1
JMP[GE] @olm_bases_done
ADDI r3,r14,-10
LD r1,r3,0
ADDI r3,r14,-7
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @olm_bases_next
LD r1,r1,0
ADDI r3,r14,-9
LD r2,r3,0
ADDI r3,r14,-8
LD r3,r3,0
CALL @op_lookup_method
CMP r1,r0
JMP[EQ] @olm_bases_next
; compare candidate against previously saved base candidate by score
ADDI r3,r14,-6
LD r1,r3,0
CMP r1,r0
JMP[NE] @olm_base_cmp
MOVI r1,1
ADDI r3,r14,-6
ST r1,r3,0
LD r1,r0,#W_MT_SYM
ADDI r3,r14,-5
ST r1,r3,0
LD r1,r0,#W_MT_RET
ADDI r3,r14,-4
ST r1,r3,0
LD r1,r0,#W_MT_SCAN
ADDI r3,r14,-3
ST r1,r3,0
LD r1,r0,#W_MLT_BEST
ADDI r3,r14,-2
ST r1,r3,0
LD r1,r0,#W_MLT_TIE
ADDI r3,r14,-1
ST r1,r3,0
JMP @olm_bases_next
olm_base_cmp:
LD r1,r0,#W_MLT_BEST
ADDI r3,r14,-2
LD r2,r3,0
CMPS r1,r2
JMP[GT] @olm_base_take
JMP[LT] @olm_bases_next
; equal scores from distinct base subobjects are ambiguous
MOVI r1,1
ADDI r3,r14,-1
ST r1,r3,0
JMP @olm_bases_next
olm_base_take:
LD r1,r0,#W_MT_SYM
ADDI r3,r14,-5
ST r1,r3,0
LD r1,r0,#W_MT_RET
ADDI r3,r14,-4
ST r1,r3,0
LD r1,r0,#W_MT_SCAN
ADDI r3,r14,-3
ST r1,r3,0
LD r1,r0,#W_MLT_BEST
ADDI r3,r14,-2
ST r1,r3,0
LD r1,r0,#W_MLT_TIE
ADDI r3,r14,-1
ST r1,r3,0
olm_bases_next:
ADDI r3,r14,-7
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @olm_bases
olm_bases_done:
ADDI r3,r14,-6
LD r1,r3,0
CMP r1,r0
JMP[EQ] @olm_no
ADDI r3,r14,-5
LD r1,r3,0
ST r1,r0,#W_MT_SYM
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_MT_RET
ADDI r3,r14,-3
LD r1,r3,0
ST r1,r0,#W_MT_SCAN
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_MLT_BEST
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_MLT_TIE
MOVI r1,1
JMP @olm_d
olm_no:
MOVI r1,0
olm_d:
ADDI r14,r14,-10
SUB r14,r14,r13
LD r15,r14,0
RET

; try_overload_unop: r1=canonical operator id; the class operand value is on
; top of the eval stack with its type in W_LTYPE.  Looks up a zero-argument
; member operator (arity 0) via typed lookup, emits the hidden-this call and
; applies p_set_call_result; returns 1 when a member operator was emitted.
try_overload_unop:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ARG_RVAL
ST r1,r0,#W_OP_OLDRV
ST r0,r0,#W_ARG_RVAL
; slots: -3 op id, -2 sym, -1 ret
MOVI r1,1
ST r1,r0,#W_OVL_CTX
ST r0,r0,#W_OPJ_MEM
; save receiver lvalue state and constness across operator lookup/emission
LD r1,r0,#W_LVAL
ST r1,r0,#W_OPJ_LLVAL
LD r1,r0,#W_LCONST
ST r1,r0,#W_OPJ_LCONST
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ADDI r3,r14,-3
LD r1,r3,0
CALL @op_token_set
; member operator (only for class operands)
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tou_try_free
LD r4,r0,#W_OPJ_LCONST
ST r4,r0,#W_MT_RCCONST
LD r1,r0,#W_LTYPE
ST r1,r0,#W_MT_LOOKUP
MOVI r2,0
MOVI r3,0
CALL @op_lookup_method
CMP r1,r0
JMP[EQ] @tou_try_free
; capture selected member operator before probing free candidates
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_OPJ_SYM
LD r1,r0,#W_MT_RET
ST r1,r0,#W_OPJ_RET
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_OPJ_MCLS
LD r1,r0,#W_MLT_TIE
ST r1,r0,#W_OPJ_MTIE
; unary member score: implicit object conversion only
LD r1,r0,#W_OPJ_MCLS
LD r2,r0,#W_LTYPE
CMP r1,r2
MOVI r1,100
MOVI[NE] r1,50
ST r1,r0,#W_OPJ_MSCORE
MOVI r1,1
ST r1,r0,#W_OPJ_MEM
tou_try_free:
; non-member unary operator for class operands
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tou_restore_no
LA r3,#NCC_FOPARG
LD r1,r0,#W_LTYPE
ST r1,r3,0
LA r1,#W_TKA
MOVI r2,1
LA r3,#NCC_FOPARG
CALL @sym_call_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @tou_restore_no
ADDI r3,r14,-2
ST r1,r3,0
LD r2,r0,#W_FNC_BEST
ST r2,r0,#W_OPJ_FSCORE
LD r2,r0,#W_FNC_TIE
ST r2,r0,#W_OPJ_FTIE
CALL @sym_entry
LD r1,r1,#SY_TYPE
ADDI r3,r14,-1
ST r1,r3,0
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r2,1
LA r3,#NCC_FOPARG
ST r1,r3,4
LD r2,r0,#W_LTYPE
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @tou_restore_no
LA r3,#NCC_FOPARG
ST r1,r3,2
MOVI r2,2
CMP r1,r2
JMP[NE] @tou_free_off_zero
LA r4,#NCC_FOPARG
LD r1,r4,4
LD r2,r0,#W_LTYPE
CALL @base_conv_offset
LA r4,#NCC_FOPARG
ST r1,r4,12
JMP @tou_free_off_done
tou_free_off_zero:
LA r4,#NCC_FOPARG
ST r0,r4,12
tou_free_off_done:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
; ---- choose between member and free unary candidates by overload score ----
LD r1,r0,#W_OPJ_MEM
CMP r1,r0
JMP[EQ] @tou_choose_free
LD r1,r0,#W_OPJ_MSCORE
LD r2,r0,#W_OPJ_FSCORE
CMPS r1,r2
JMP[GT] @tou_choose_member
JMP[LT] @tou_choose_free
; equal member/free scores are ambiguous
MOVI r1,97
CALL @p_err
ST r0,r0,#W_OPJ_MTIE
JMP @tou_choose_member
tou_choose_free:
LD r1,r0,#W_OPJ_FTIE
CMP r1,r0
JMP[EQ] @tou_free_emit
MOVI r1,97
CALL @p_err
JMP @tou_free_emit
tou_choose_member:
LD r1,r0,#W_OPJ_MTIE
CMP r1,r0
JMP[EQ] @tou_member_restore
MOVI r1,97
CALL @p_err
tou_member_restore:
LD r1,r0,#W_OPJ_SYM
ADDI r3,r14,-2
ST r1,r3,0
LD r1,r0,#W_OPJ_RET
ADDI r3,r14,-1
ST r1,r3,0
LD r1,r0,#W_LTYPE
ST r1,r0,#W_MT_LOOKUP
LD r2,r0,#W_OPJ_MCLS
ST r2,r0,#W_MT_SCAN
LD r2,r0,#W_OPJ_SYM
ST r2,r0,#W_MT_SYM
LD r2,r0,#W_OPJ_RET
ST r2,r0,#W_MT_RET
JMP @tou_member_emit
tou_free_emit:
LA r3,#NCC_FOPARG
LD r1,r3,2
MOVI r2,2
CMP r1,r2
JMP[EQ] @tou_free_ref
MOVI r2,4
CMP r1,r2
JMP[EQ] @tou_free_refconv
JMP @tou_free_byval
tou_free_ref:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r4,#NCC_FOPARG
LD r1,r4,12
CALL @emit_pair_add_offset
MOVI r2,2
JMP @tou_free_call
tou_free_refconv:
LA r4,#NCC_FOPARG
LD r1,r4,4
CALL @ty_base
LD r2,r0,#W_LTYPE
CALL @op_cast_arg
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
MOVI r2,2
JMP @tou_free_call
tou_free_byval:
; convert class/by-value operand to selected parameter if types differ
LD r2,r0,#W_LTYPE
LA r4,#NCC_FOPARG
LD r1,r4,4
CMP r2,r1
JMP[EQ] @tou_free_nocast
CALL @op_cast_arg
tou_free_nocast:
LA r4,#NCC_FOPARG
LD r1,r4,4
CALL @mt_words
ADD r2,r1,r0
tou_free_call:
SHL r2,r2,16
ADDI r3,r14,-2
LD r3,r3,0
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
MOVI r1,1
JMP @tou_d
tou_member_emit:
; hidden this pair: push high word unless receiver already left a far pair
LD r1,r0,#W_OPJ_LLVAL
MOVI r2,2
CMP r1,r2
JMP[EQ] @tou_member_pair_ok
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
tou_member_pair_ok:
CALL @emit_method_this_adjust
; call selected member operator with 2 argument words (this pair)
MOVI r2,2
SHL r2,r2,16
ADDI r3,r14,-2
LD r3,r3,0
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
MOVI r1,1
JMP @tou_d
tou_restore_no:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_OPJ_MEM
CMP r1,r0
JMP[NE] @tou_choose_member
MOVI r1,0
tou_d:
LD r2,r0,#W_OP_OLDRV
ST r2,r0,#W_ARG_RVAL
ST r0,r0,#W_OVL_CTX
ADDI r14,r14,-3
SUB r14,r14,r13
LD r15,r14,0
RET

; op_partial_pick: compare member components (r1=m0, r3=m1) against free
; components (r2=f0, r4=f1) using per-argument dominance -> r1=1 member
; better, 2 free better, 0 ambiguous/tie.
op_partial_pick:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_PP_M0
ST r2,r0,#W_PP_F0
ST r3,r0,#W_PP_M1
ST r4,r0,#W_PP_F1
; member dominates when >= on both and > on at least one
LD r1,r0,#W_PP_M0
LD r2,r0,#W_PP_F0
CMPS r1,r2
JMP[LT] @opp_try_free
LD r1,r0,#W_PP_M1
LD r2,r0,#W_PP_F1
CMPS r1,r2
JMP[LT] @opp_try_free
LD r1,r0,#W_PP_M0
LD r2,r0,#W_PP_F0
CMPS r1,r2
JMP[GT] @opp_member
LD r1,r0,#W_PP_M1
LD r2,r0,#W_PP_F1
CMPS r1,r2
JMP[GT] @opp_member
JMP @opp_tie
opp_try_free:
; free dominates when >= on both (not all-equal was handled above)
LD r1,r0,#W_PP_F0
LD r2,r0,#W_PP_M0
CMPS r1,r2
JMP[LT] @opp_tie
LD r1,r0,#W_PP_F1
LD r2,r0,#W_PP_M1
CMPS r1,r2
JMP[LT] @opp_tie
JMP @opp_free
opp_member:
MOVI r1,1
JMP @opp_d
opp_free:
MOVI r1,2
JMP @opp_d
opp_tie:
MOVI r1,0
opp_d:
SUB r14,r14,r13
LD r15,r14,0
RET

try_overload_binop:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ARG_RVAL
ST r1,r0,#W_OP_OLDRV
ST r0,r0,#W_ARG_RVAL
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
MOVI r1,1
ST r1,r0,#W_OVL_CTX
ST r0,r0,#W_OPJ_MEM
LD r1,r0,#W_PB_LLVAL
ST r1,r0,#W_OPJ_LLVAL
LD r1,r0,#W_PB_LCONST
ST r1,r0,#W_OPJ_LCONST
; slots: kind -6, left -5, right -4, temp -3, ret -2, sym -1
; ---- member operator attempt: class LHS + one-word scalar RHS ----
ADDI r3,r14,-5
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tob_try_free
; right operand may be a class value or any arithmetic scalar (1 or 2 words)
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tob_rhs_ok
CALL @kind_is_arith
CMP r1,r0
JMP[NE] @tob_rhs_ok
JMP @tob_try_free
tob_rhs_ok:
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ADDI r3,r14,-6
LD r1,r3,0
CALL @op_token_set
LA r3,#NCC_OPQSAVE
LD r2,r3,4
LA r3,#W_TKA
ST r2,r3,4
LD r4,r0,#W_OPJ_LCONST
ST r4,r0,#W_MT_RCCONST
ADDI r3,r14,-5
LD r1,r3,0
ST r1,r0,#W_MT_LOOKUP
MOVI r2,1
ADDI r3,r14,-4
CALL @op_lookup_method
CMP r1,r0
JMP[EQ] @tob_restore_try_free
; capture selected member operator before probing free candidates
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_OPJ_SYM
LD r1,r0,#W_MT_RET
ST r1,r0,#W_OPJ_RET
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_OPJ_MCLS
LD r1,r0,#W_MLT_TIE
ST r1,r0,#W_OPJ_MTIE
LD r1,r0,#W_OPJ_SYM
CALL @sym_entry
LD r1,r1,#SY_ARG
LD r2,r1,3
ST r2,r0,#W_OPJ_PTY
LD r1,r0,#W_OPJ_PTY
ADDI r3,r14,-4
LD r2,r3,0
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @tob_restore_try_free
ST r1,r0,#W_OPJ_PKIND
MOVI r2,2
CMP r1,r2
JMP[NE] @tob_member_offzero
LD r1,r0,#W_OPJ_PTY
ADDI r3,r14,-4
LD r2,r3,0
CALL @base_conv_offset
ST r1,r0,#W_OPJ_POFF
JMP @tob_member_offdone
tob_member_offzero:
ST r0,r0,#W_OPJ_POFF
tob_member_offdone:
; member score: implicit object conversion plus explicit parameter conversion
LD r1,r0,#W_OPJ_MCLS
ADDI r3,r14,-5
LD r2,r3,0
CMP r1,r2
MOVI r1,100
MOVI[NE] r1,50
ST r1,r0,#W_OPJ_MSCORE
ST r1,r0,#W_OPJ_M0
LD r1,r0,#W_OPJ_PTY
ADDI r3,r14,-4
LD r2,r3,0
CALL @ty_match_score
CMPS r1,r0
JMP[GE] @tob_member_score_ok
MOVI r1,0
tob_member_score_ok:
ST r1,r0,#W_OPJ_M1
LD r2,r0,#W_OPJ_MSCORE
ADD r2,r2,r1
ST r2,r0,#W_OPJ_MSCORE
MOVI r1,1
ST r1,r0,#W_OPJ_MEM
JMP @tob_restore_try_free
tob_restore_try_free:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
tob_try_free:
; ---- non-member operator attempt: class operand + scalar/class operand ----
ADDI r3,r14,-5
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tob_l_scalar
LA r3,#NCC_FOPARG
MOVI r1,1
ST r1,r3,4
JMP @tob_l_done
tob_l_scalar:
CALL @kind_is_arith
CMP r1,r0
JMP[EQ] @tob_no
LA r3,#NCC_FOPARG
ST r0,r3,4
tob_l_done:
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @tob_r_scalar
LA r3,#NCC_FOPARG
MOVI r1,1
ST r1,r3,5
JMP @tob_r_done
tob_r_scalar:
CALL @kind_is_arith
CMP r1,r0
JMP[EQ] @tob_no
LA r3,#NCC_FOPARG
ST r0,r3,5
tob_r_done:
LA r3,#NCC_FOPARG
LD r1,r3,4
LD r2,r3,5
BOOL.14 r1,r1,r2
CMP r1,r0
JMP[EQ] @tob_no
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ADDI r3,r14,-6
LD r1,r3,0
CALL @op_token_set
LA r3,#NCC_OPQSAVE
LD r2,r3,4
LA r3,#W_TKA
ST r2,r3,4
LA r3,#NCC_FOPARG
ADDI r2,r14,-5
LD r1,r2,0
ST r1,r3,0
ADDI r2,r14,-4
LD r1,r2,0
ST r1,r3,1
LA r1,#W_TKA
MOVI r2,2
LA r3,#NCC_FOPARG
CALL @sym_call_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @tob_free_restore_no
ADDI r3,r14,-1
ST r1,r3,0
LD r2,r0,#W_FNC_BEST
ST r2,r0,#W_OPJ_FSCORE
LD r2,r0,#W_FNC_TIE
ST r2,r0,#W_OPJ_FTIE
LD r2,r0,#W_FNC_S0
ST r2,r0,#W_OPJ_F0
LD r2,r0,#W_FNC_S1
ST r2,r0,#W_OPJ_F1
CALL @sym_entry
LD r1,r1,#SY_TYPE
ADDI r3,r14,-2
ST r1,r3,0
; validate parameter 0, save param type and argument kind
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r2,1
LA r3,#NCC_FOPARG
ST r1,r3,4
ADDI r3,r14,-5
LD r2,r3,0
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @tob_free_restore_no
LA r3,#NCC_FOPARG
ST r1,r3,2
; unless reference, offset is zero
MOVI r2,2
CMP r1,r2
JMP[NE] @tob_free_off0_zero
LA r4,#NCC_FOPARG
LD r1,r4,4
ADDI r3,r14,-5
LD r2,r3,0
CALL @base_conv_offset
LA r4,#NCC_FOPARG
ST r1,r4,12
JMP @tob_free_off0_done
tob_free_off0_zero:
LA r4,#NCC_FOPARG
ST r0,r4,12
tob_free_off0_done:
; validate parameter 1
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r2,3
LA r3,#NCC_FOPARG
ST r1,r3,5
ADDI r3,r14,-4
LD r2,r3,0
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @tob_free_restore_no
LA r3,#NCC_FOPARG
ST r1,r3,3
MOVI r2,2
CMP r1,r2
JMP[NE] @tob_free_off1_zero
LA r4,#NCC_FOPARG
LD r1,r4,5
ADDI r3,r14,-4
LD r2,r3,0
CALL @base_conv_offset
LA r4,#NCC_FOPARG
ST r1,r4,13
JMP @tob_free_off1_done
tob_free_off1_zero:
LA r4,#NCC_FOPARG
ST r0,r4,13
tob_free_off1_done:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
; ---- choose between member and free operator candidates by overload score ----
LD r1,r0,#W_OPJ_MEM
CMP r1,r0
JMP[EQ] @tob_choose_free
LD r1,r0,#W_OPJ_M0
LD r2,r0,#W_OPJ_F0
LD r3,r0,#W_OPJ_M1
LD r4,r0,#W_OPJ_F1
CALL @op_partial_pick
CMP r1,r13
JMP[EQ] @tob_choose_member
MOVI r2,2
CMP r1,r2
JMP[EQ] @tob_choose_free
; ambiguous member/free partial order
MOVI r1,97
CALL @p_err
ST r0,r0,#W_OPJ_MTIE
JMP @tob_choose_member
tob_choose_free:
LD r1,r0,#W_OPJ_FTIE
CMP r1,r0
JMP[EQ] @tob_free_emit
MOVI r1,97
CALL @p_err
JMP @tob_free_emit
tob_choose_member:
LD r1,r0,#W_OPJ_MTIE
CMP r1,r0
JMP[EQ] @tob_member_restore
MOVI r1,97
CALL @p_err
tob_member_restore:
LD r1,r0,#W_OPJ_SYM
ADDI r3,r14,-1
ST r1,r3,0
LD r1,r0,#W_OPJ_RET
ADDI r3,r14,-2
ST r1,r3,0
ADDI r3,r14,-5
LD r1,r3,0
ST r1,r0,#W_MT_LOOKUP
LD r2,r0,#W_OPJ_MCLS
ST r2,r0,#W_MT_SCAN
LD r2,r0,#W_OPJ_SYM
ST r2,r0,#W_MT_SYM
LD r2,r0,#W_OPJ_RET
ST r2,r0,#W_MT_RET
LD r1,r0,#W_OPJ_PTY
ST r1,r0,#W_OP_PTY
LD r1,r0,#W_OPJ_PKIND
ST r1,r0,#W_OP_PKIND
LD r1,r0,#W_OPJ_POFF
ST r1,r0,#W_OP_POFF
JMP @tob_member_found
tob_free_emit:
; save right then left operand words into frame temps (1 or 2 words each)
LA r4,#NCC_FOPARG
LD r1,r4,1
CALL @op_stash_value
LA r4,#NCC_FOPARG
ST r1,r4,9
LA r4,#NCC_FOPARG
LD r1,r4,0
CALL @op_stash_value
LA r4,#NCC_FOPARG
ST r1,r4,8
; ---- rebuild left argument in parameter ABI form ----
LA r4,#NCC_FOPARG
LD r2,r4,8
LD r1,r4,0
CALL @op_reload_value
LA r4,#NCC_FOPARG
LD r1,r4,2
MOVI r2,2
CMP r1,r2
JMP[EQ] @tob_free_lref
MOVI r2,4
CMP r1,r2
JMP[EQ] @tob_free_lrefconv
LA r4,#NCC_FOPARG
LD r1,r4,4
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tob_free_lstruct
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tob_free_lstruct
LA r4,#NCC_FOPARG
LD r2,r4,0
LD r1,r4,4
CMP r2,r1
JMP[EQ] @tob_free_lscalar_done
CALL @op_cast_arg
tob_free_lscalar_done:
LA r4,#NCC_FOPARG
LD r1,r4,4
CALL @mt_words
LA r4,#NCC_FOPARG
ST r1,r4,6
JMP @tob_free_ldone
tob_free_lstruct:
; class by-value exact or converted temp address
LA r4,#NCC_FOPARG
LD r2,r4,0
LD r1,r4,4
CMP r2,r1
JMP[EQ] @tob_free_lstruct_done
CALL @op_cast_arg
tob_free_lstruct_done:
LA r4,#NCC_FOPARG
MOVI r1,1
ST r1,r4,6
JMP @tob_free_ldone
tob_free_lref:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r4,#NCC_FOPARG
LD r1,r4,12
CALL @emit_pair_add_offset
LA r4,#NCC_FOPARG
MOVI r1,2
ST r1,r4,6
JMP @tob_free_ldone
tob_free_lrefconv:
LA r4,#NCC_FOPARG
LD r1,r4,4
CALL @ty_base
LA r4,#NCC_FOPARG
LD r2,r4,0
CALL @op_cast_arg
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r4,#NCC_FOPARG
MOVI r1,2
ST r1,r4,6
tob_free_ldone:
; ---- rebuild right argument in parameter ABI form ----
LA r4,#NCC_FOPARG
LD r2,r4,9
LD r1,r4,1
CALL @op_reload_value
LA r4,#NCC_FOPARG
LD r1,r4,3
MOVI r2,2
CMP r1,r2
JMP[EQ] @tob_free_rref
MOVI r2,4
CMP r1,r2
JMP[EQ] @tob_free_rrefconv
LA r4,#NCC_FOPARG
LD r1,r4,5
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tob_free_rstruct
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tob_free_rstruct
LA r4,#NCC_FOPARG
LD r2,r4,1
LD r1,r4,5
CMP r2,r1
JMP[EQ] @tob_free_rscalar_done
CALL @op_cast_arg
tob_free_rscalar_done:
LA r4,#NCC_FOPARG
LD r1,r4,5
CALL @mt_words
LA r4,#NCC_FOPARG
ST r1,r4,7
JMP @tob_free_rdone
tob_free_rstruct:
; class by-value exact or converted temp address
LA r4,#NCC_FOPARG
LD r2,r4,1
LD r1,r4,5
CMP r2,r1
JMP[EQ] @tob_free_rstruct_done
CALL @op_cast_arg
tob_free_rstruct_done:
LA r4,#NCC_FOPARG
MOVI r1,1
ST r1,r4,7
JMP @tob_free_rdone
tob_free_rref:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r4,#NCC_FOPARG
LD r1,r4,13
CALL @emit_pair_add_offset
LA r4,#NCC_FOPARG
MOVI r1,2
ST r1,r4,7
JMP @tob_free_rdone
tob_free_rrefconv:
LA r4,#NCC_FOPARG
LD r1,r4,5
CALL @ty_base
LA r4,#NCC_FOPARG
LD r2,r4,1
CALL @op_cast_arg
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r4,#NCC_FOPARG
MOVI r1,2
ST r1,r4,7
tob_free_rdone:
LA r4,#NCC_FOPARG
LD r1,r4,6
LD r2,r4,7
ADD r2,r2,r1
SHL r2,r2,16
ADDI r3,r14,-1
LD r3,r3,0
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
MOVI r1,1
JMP @tob_d
tob_free_restore_no:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_OPJ_MEM
CMP r1,r0
JMP[EQ] @tob_no
JMP @tob_choose_member
tob_member_found:
; save right operand words into a frame temp: [left,right] -> [left]
ADDI r3,r14,-4
LD r1,r3,0
CALL @op_stash_value
ADDI r3,r14,-3
ST r1,r3,0
; hidden this pair high word unless receiver already left a far pair
LD r1,r0,#W_OPJ_LLVAL
MOVI r2,2
CMP r1,r2
JMP[EQ] @tob_member_pair_ok
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
tob_member_pair_ok:
CALL @emit_method_this_adjust
; reload right operand value in source word order
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
CALL @op_reload_value
; reference class parameter: direct pair or converted temporary pair
LD r1,r0,#W_OP_PKIND
MOVI r2,2
CMP r1,r2
JMP[EQ] @tob_member_ref_direct
MOVI r2,4
CMP r1,r2
JMP[EQ] @tob_member_ref_conv
JMP @tob_member_byval
tob_member_ref_direct:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_OP_POFF
CALL @emit_pair_add_offset
JMP @tob_member_argwords
tob_member_ref_conv:
LD r1,r0,#W_OP_PTY
CALL @ty_base
ADDI r3,r14,-4
LD r2,r3,0
CALL @op_cast_arg
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @tob_member_argwords
tob_member_byval:
; class by-value parameter: exact one-word address or converted temp
LD r1,r0,#W_OP_PTY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @tob_member_cls_byval
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @tob_member_cls_byval
JMP @tob_member_scalar_byval
tob_member_cls_byval:
ADDI r3,r14,-4
LD r2,r3,0
LD r1,r0,#W_OP_PTY
CMP r2,r1
JMP[EQ] @tob_member_argwords
CALL @op_cast_arg
JMP @tob_member_argwords
tob_member_scalar_byval:
; convert scalar/class right operand to selected parameter type if different
ADDI r3,r14,-4
LD r2,r3,0
LD r1,r0,#W_OP_PTY
CMP r2,r1
JMP[EQ] @tob_member_argwords
CALL @op_cast_arg
tob_member_argwords:
LD r1,r0,#W_OP_PTY
CALL @mt_words
MOVI r2,2
ADD r2,r2,r1
SHL r2,r2,16
ADDI r3,r14,-1
LD r3,r3,0
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
MOVI r1,1
JMP @tob_d
tob_no:
MOVI r1,0
tob_d:
LD r2,r0,#W_OP_OLDRV
ST r2,r0,#W_ARG_RVAL
ST r0,r0,#W_OVL_CTX
ADDI r14,r14,-6
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ binary
; p_binop: r1=bin kind, r2=left type, r3=right type; stack [left,right].
p_binop:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r3,r14,0
ADD r14,r14,r13
ST r4,r0,#W_PB_LLVAL
ST r5,r0,#W_PB_LCONST
LD r1,r0,#W_LVAL
ST r1,r0,#W_PB_RLVAL
LD r1,r0,#W_PB_NOOVL
CMP r1,r0
JMP[NE] @pb_skip_ovl
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-2
LD r2,r3,0
ADDI r3,r14,-1
LD r3,r3,0
CALL @try_overload_binop
CMP r1,r0
JMP[NE] @pb_done
pb_skip_ovl:
; ---- deferred conversion-operator fallback for built-in operators ----
; right operand class conversion (top of eval stack)
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pb_conv_right_done
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
LD r1,r0,#W_PB_RLVAL
ST r1,r0,#W_LVAL
ST r0,r0,#W_LBIT
; pointer conversion target when the other operand is already a pointer
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pb_conv_right_generic
CALL @px_op_convert_class_ptr
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pb_conv_right_after
pb_conv_right_generic:
CALL @px_op_convert_class
pb_conv_right_after:
LD r1,r0,#W_ETYPE
ADDI r3,r14,-1
ST r1,r3,0
pb_conv_right_done:
; left operand class conversion, stashing right operand if needed
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pb_conv_done
; skip rare far-pair class right which cannot be stashed one-word
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pb_conv_left_go
LD r1,r0,#W_PB_RLVAL
MOVI r2,2
CMP r1,r2
JMP[EQ] @pb_conv_done
pb_conv_left_go:
ADDI r3,r14,-1
LD r1,r3,0
CALL @op_stash_value
ST r1,r0,#W_PB_RTMP
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
LD r1,r0,#W_PB_LLVAL
ST r1,r0,#W_LVAL
ST r0,r0,#W_LBIT
; pointer conversion target when the (already converted) right type is ptr
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pb_conv_left_generic
CALL @px_op_convert_class_ptr
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pb_conv_left_after
pb_conv_left_generic:
CALL @px_op_convert_class
pb_conv_left_after:
LD r1,r0,#W_ETYPE
ADDI r3,r14,-2
ST r1,r3,0
ADDI r3,r14,-1
LD r1,r3,0
LD r2,r0,#W_PB_RTMP
CALL @op_reload_value
pb_conv_done:
; class operands without a usable implicit conversion are invalid operands
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pb_bad_operand
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pb_bad_operand
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pb_bad_operand
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pb_bad_operand
JMP @pb_conv_checked
pb_bad_operand:
MOVI r1,69
CALL @ncc_err
pb_conv_checked:
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
ST r1,r0,#W_TY_KIND
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
ST r1,r0,#W_TY_COUNT
MOVI r2,#TY_PTR
LD r1,r0,#W_TY_KIND
CMP r1,r2
JMP[EQ] @pb_lptr
LD r1,r0,#W_TY_COUNT
CMP r1,r2
JMP[EQ] @pb_rptr
JMP @pb_scalar
pb_lptr:
ADDI r3,r14,-3
LD r1,r3,0
MOVI r2,#BIN_ADD
CMP r1,r2
JMP[EQ] @pb_pl_add
MOVI r2,#BIN_SUB
CMP r1,r2
JMP[EQ] @pb_pl_sub
JMP @pb_ptr_cmp
pb_pl_add:
MOVI r2,#TY_LL
LD r1,r0,#W_TY_COUNT
CMP r1,r2
JMP[EQ] @pb_pla_pair
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pb_pla_pair
; one-word offset: scale, widen to a pair, add
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_step_size
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_MUL
CALL @ir_op
LA r1,#I_LLEXT
MOVI r2,0
CALL @ir_emit
JMP @pb_pla_op
pb_pla_pair:
; offset already a pair: scale the pair by the element size
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_step_size
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_MUL
CALL @ir_emit
pb_pla_op:
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_pl_sub:
MOVI r2,#TY_PTR
LD r1,r0,#W_TY_COUNT
CMP r1,r2
JMP[EQ] @pb_pp_diff
MOVI r2,#TY_LL
LD r1,r0,#W_TY_COUNT
CMP r1,r2
JMP[EQ] @pb_pls_pair
; one-word offset
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_step_size
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_MUL
CALL @ir_op
LA r1,#I_LLEXT
MOVI r2,0
CALL @ir_emit
JMP @pb_pls_op
pb_pls_pair:
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_step_size
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_MUL
CALL @ir_emit
pb_pls_op:
LA r1,#I_LLOP
MOVI r2,#BIN_SUB
CALL @ir_emit
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_pp_diff:
LA r1,#I_LLOP
MOVI r2,#BIN_SUB
CALL @ir_emit
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_step_size
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_DIV
CALL @ir_emit
MOVI r1,#T_LONGLONG
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_rptr:
ADDI r3,r14,-3
LD r1,r3,0
MOVI r2,#BIN_ADD
CMP r1,r2
JMP[EQ] @pb_rp_add
MOVI r2,#BIN_LT
CMP r1,r2
JMP[EQ] @pb_ptr_cmp
MOVI r2,#BIN_GT
CMP r1,r2
JMP[EQ] @pb_ptr_cmp
MOVI r2,#BIN_LE
CMP r1,r2
JMP[EQ] @pb_ptr_cmp
MOVI r2,#BIN_GE
CMP r1,r2
JMP[EQ] @pb_ptr_cmp
MOVI r2,#BIN_EQ
CMP r1,r2
JMP[EQ] @pb_ptr_cmp
MOVI r2,#BIN_NE
CMP r1,r2
JMP[EQ] @pb_ptr_cmp
MOVI r1,69
CALL @p_err
pb_rp_add:
; left integer (one word or pair) + right pointer pair
MOVI r2,#TY_LL
LD r1,r0,#W_TY_KIND
CMP r1,r2
JMP[EQ] @pb_rpa_pair
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pb_rpa_pair
LA r1,#I_LLEXT
MOVI r2,2
CALL @ir_emit
pb_rpa_pair:
LA r1,#I_SWAP2
CALL @ir_op
ADDI r3,r14,-1
LD r1,r3,0
CALL @px_step_size
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_MUL
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_ptr_cmp:
; widen a one-word side, then compare the two pairs as unsigned.
MOVI r2,#TY_LL
LD r1,r0,#W_TY_COUNT
CMP r1,r2
JMP[EQ] @pb_pc_right_pair
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pb_pc_right_pair
LA r1,#I_LLEXT
MOVI r2,0
CALL @ir_emit
pb_pc_right_pair:
MOVI r2,#TY_LL
LD r1,r0,#W_TY_KIND
CMP r1,r2
JMP[EQ] @pb_pc_left_pair
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pb_pc_left_pair
LA r1,#I_LLEXT
MOVI r2,2
CALL @ir_emit
pb_pc_left_pair:
ADDI r3,r14,-3
LD r2,r3,0
LA r3,0x100
ADD r2,r2,r3
LA r1,#I_LLOP
CALL @ir_emit
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_scalar:
MOVI r2,#TY_DOUBLE
LD r1,r0,#W_TY_KIND
CMP r1,r2
JMP[EQ] @pb_double
LD r1,r0,#W_TY_COUNT
CMP r1,r2
JMP[EQ] @pb_double
MOVI r2,#TY_FLOAT
LD r1,r0,#W_TY_KIND
CMP r1,r2
JMP[EQ] @pb_float
LD r1,r0,#W_TY_COUNT
CMP r1,r2
JMP[EQ] @pb_float
MOVI r2,#TY_LL
LD r1,r0,#W_TY_KIND
CMP r1,r2
JMP[EQ] @pb_ll
LD r1,r0,#W_TY_COUNT
CMP r1,r2
JMP[EQ] @pb_ll
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_common
ST r1,r0,#W_TY_RET
LA r1,#I_SWAP
CALL @ir_op
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_ETYPE
LD r1,r0,#W_TY_RET
CALL @px_cast_stack
LA r1,#I_SWAP
CALL @ir_op
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_ETYPE
LD r1,r0,#W_TY_RET
CALL @px_cast_stack
ADDI r3,r14,-3
LD r1,r3,0
MOVI r2,#BIN_ADD
CMP r1,r2
JMP[EQ] @pb_i_add
MOVI r2,#BIN_SUB
CMP r1,r2
JMP[EQ] @pb_i_sub
MOVI r2,#BIN_MUL
CMP r1,r2
JMP[EQ] @pb_i_mul
MOVI r2,#BIN_DIV
CMP r1,r2
JMP[EQ] @pb_i_div
MOVI r2,#BIN_MOD
CMP r1,r2
JMP[EQ] @pb_i_mod
MOVI r2,#BIN_SHL
CMP r1,r2
JMP[EQ] @pb_i_shl
MOVI r2,#BIN_SHR
CMP r1,r2
JMP[EQ] @pb_i_shr
MOVI r2,#BIN_AND
CMP r1,r2
JMP[EQ] @pb_i_and
MOVI r2,#BIN_OR
CMP r1,r2
JMP[EQ] @pb_i_or
MOVI r2,#BIN_XOR
CMP r1,r2
JMP[EQ] @pb_i_xor
JMP @pb_cmp_emit
pb_i_add:
LA r1,#I_ADD
JMP @pb_i_emit
pb_i_sub:
LA r1,#I_SUB
JMP @pb_i_emit
pb_i_mul:
LA r1,#I_MUL
JMP @pb_i_emit
pb_i_div:
LD r1,r0,#W_TY_RET
CALL @ty_sign
CMP r1,r0
JMP[EQ] @pb_i_divu
LA r1,#I_DIV
JMP @pb_i_emit
pb_i_divu:
LA r1,#I_DIVU
JMP @pb_i_emit
pb_i_mod:
LD r1,r0,#W_TY_RET
CALL @ty_sign
CMP r1,r0
JMP[EQ] @pb_i_modu
LA r1,#I_MOD
JMP @pb_i_emit
pb_i_modu:
LA r1,#I_MODU
JMP @pb_i_emit
pb_i_shl:
LA r1,#I_SHL
JMP @pb_i_emit
pb_i_shr:
ADDI r3,r14,-2
LD r1,r3,0
CALL @px_promote
CALL @ty_sign
CMP r1,r0
JMP[EQ] @pb_i_shru
LA r1,#I_SHR
JMP @pb_i_emit
pb_i_shru:
LA r1,#I_SHRU
JMP @pb_i_emit
pb_i_and:
LA r1,#I_AND
JMP @pb_i_emit
pb_i_or:
LA r1,#I_OR
JMP @pb_i_emit
pb_i_xor:
LA r1,#I_XOR
JMP @pb_i_emit
pb_i_emit:
CALL @ir_op
LD r1,r0,#W_TY_RET
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_cmp_emit:
MOVI r2,#BIN_EQ
CMP r1,r2
JMP[EQ] @pb_c_eq
MOVI r2,#BIN_NE
CMP r1,r2
JMP[EQ] @pb_c_ne
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
ST r1,r0,#W_TY_KIND
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
ST r1,r0,#W_TY_COUNT
MOVI r3,#TY_PTR
CMP r1,r3
JMP[EQ] @pb_c_unsigned
LD r2,r0,#W_TY_KIND
CMP r2,r3
JMP[EQ] @pb_c_unsigned
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_common
CALL @ty_sign
CMP r1,r0
JMP[EQ] @pb_c_unsigned
ADDI r3,r14,-3
LD r1,r3,0
MOVI r2,#BIN_LT
CMP r1,r2
JMP[EQ] @pb_c_lt
MOVI r2,#BIN_GT
CMP r1,r2
JMP[EQ] @pb_c_gt
MOVI r2,#BIN_LE
CMP r1,r2
JMP[EQ] @pb_c_le
LA r1,#I_GE
JMP @pb_c_go
pb_c_unsigned:
ADDI r3,r14,-3
LD r1,r3,0
MOVI r2,#BIN_LT
CMP r1,r2
JMP[EQ] @pb_c_ltu
MOVI r2,#BIN_GT
CMP r1,r2
JMP[EQ] @pb_c_gtu
MOVI r2,#BIN_LE
CMP r1,r2
JMP[EQ] @pb_c_leu
LA r1,#I_GEU
JMP @pb_c_go
pb_c_lt:
LA r1,#I_LT
JMP @pb_c_go
pb_c_gt:
LA r1,#I_GT
JMP @pb_c_go
pb_c_le:
LA r1,#I_LE
JMP @pb_c_go
pb_c_ltu:
LA r1,#I_LTU
JMP @pb_c_go
pb_c_gtu:
LA r1,#I_GTU
JMP @pb_c_go
pb_c_leu:
LA r1,#I_LEU
JMP @pb_c_go
pb_c_eq:
LA r1,#I_EQ
JMP @pb_c_go
pb_c_ne:
LA r1,#I_NE
pb_c_go:
CALL @ir_op
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_double:
; Promote each operand to a binary64 pair in place.  The right operand is on
; top (depth 0); after it becomes a pair the left operand starts at depth 2.
LD r1,r0,#W_TY_COUNT
CALL @px_kind_type
ADD r2,r1,r0
MOVI r1,#T_DOUBLE
MOVI r3,0
CALL @px_cast_at
LD r1,r0,#W_TY_KIND
CALL @px_kind_type
ADD r2,r1,r0
MOVI r1,#T_DOUBLE
MOVI r3,2
CALL @px_cast_at
LD r1,r0,#W_TY_KIND
ST r1,r0,#W_ETYPE
ADDI r3,r14,-3
LD r1,r3,0
MOVI r2,#BIN_ADD
CMP r1,r2
JMP[EQ] @pb_d_add
MOVI r2,#BIN_SUB
CMP r1,r2
JMP[EQ] @pb_d_sub
MOVI r2,#BIN_MUL
CMP r1,r2
JMP[EQ] @pb_d_mul
MOVI r2,#BIN_DIV
CMP r1,r2
JMP[EQ] @pb_d_div
MOVI r2,#BIN_LT
CMP r1,r2
JMP[EQ] @pb_d_lt
MOVI r2,#BIN_GT
CMP r1,r2
JMP[EQ] @pb_d_gt
MOVI r2,#BIN_LE
CMP r1,r2
JMP[EQ] @pb_d_le
MOVI r2,#BIN_GE
CMP r1,r2
JMP[EQ] @pb_d_ge
MOVI r2,#BIN_EQ
CMP r1,r2
JMP[EQ] @pb_d_eq
MOVI r2,#BIN_NE
CMP r1,r2
JMP[EQ] @pb_d_ne
MOVI r1,69
CALL @ncc_err
pb_d_add:
LA r1,#I_DADD
JMP @pb_d_arith
pb_d_sub:
LA r1,#I_DSUB
JMP @pb_d_arith
pb_d_mul:
LA r1,#I_DMUL
JMP @pb_d_arith
pb_d_div:
LA r1,#I_DDIV
pb_d_arith:
CALL @ir_op
MOVI r1,#T_DOUBLE
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_d_lt:
LA r1,#I_DLT
JMP @pb_d_go
pb_d_gt:
LA r1,#I_DGT
JMP @pb_d_go
pb_d_le:
LA r1,#I_DLE
JMP @pb_d_go
pb_d_ge:
LA r1,#I_DGE
JMP @pb_d_go
pb_d_eq:
LA r1,#I_DEQ
JMP @pb_d_go
pb_d_ne:
LA r1,#I_DNE
pb_d_go:
CALL @ir_op
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
JMP @pb_done

pb_float:
; convert long long operands to float first (pair is two words)
MOVI r2,#TY_LL
LD r1,r0,#W_TY_KIND
CMP r1,r2
JMP[NE] @pbf_lnotll
LA r1,#I_LLI2F
MOVI r2,1
CALL @ir_emit
MOVI r1,#T_FLOAT
ADDI r3,r14,-2
ST r1,r3,0
JMP @pbf_both
pbf_lnotll:
MOVI r2,#TY_LL
LD r1,r0,#W_TY_COUNT
CMP r1,r2
JMP[NE] @pbf_both
LA r1,#I_LLI2F
MOVI r2,0
CALL @ir_emit
MOVI r1,#T_FLOAT
ADDI r3,r14,-1
ST r1,r3,0
pbf_both:
LA r1,#I_SWAP
CALL @ir_op
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_ETYPE
MOVI r1,#T_FLOAT
CALL @px_cast_stack
LA r1,#I_SWAP
CALL @ir_op
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_ETYPE
MOVI r1,#T_FLOAT
CALL @px_cast_stack
ADDI r3,r14,-3
LD r1,r3,0
MOVI r2,#BIN_ADD
CMP r1,r2
JMP[EQ] @pb_f_add
MOVI r2,#BIN_SUB
CMP r1,r2
JMP[EQ] @pb_f_sub
MOVI r2,#BIN_MUL
CMP r1,r2
JMP[EQ] @pb_f_mul
MOVI r2,#BIN_DIV
CMP r1,r2
JMP[EQ] @pb_f_div
MOVI r2,#BIN_LT
CMP r1,r2
JMP[EQ] @pb_f_lt
MOVI r2,#BIN_GT
CMP r1,r2
JMP[EQ] @pb_f_gt
MOVI r2,#BIN_LE
CMP r1,r2
JMP[EQ] @pb_f_le
MOVI r2,#BIN_GE
CMP r1,r2
JMP[EQ] @pb_f_ge
MOVI r2,#BIN_EQ
CMP r1,r2
JMP[EQ] @pb_f_eq
LA r1,#I_FNE
JMP @pb_f_go
pb_f_add:
LA r1,#I_FADD
JMP @pb_f_arith
pb_f_sub:
LA r1,#I_FSUB
JMP @pb_f_arith
pb_f_mul:
LA r1,#I_FMUL
JMP @pb_f_arith
pb_f_div:
LA r1,#I_FDIV
pb_f_arith:
CALL @ir_op
MOVI r1,#T_FLOAT
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_f_lt:
LA r1,#I_FLT
JMP @pb_f_go
pb_f_gt:
LA r1,#I_FGT
JMP @pb_f_go
pb_f_le:
LA r1,#I_FLE
JMP @pb_f_go
pb_f_ge:
LA r1,#I_FGE
JMP @pb_f_go
pb_f_eq:
LA r1,#I_FEQ
pb_f_go:
CALL @ir_op
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_ll:
; widen the right operand if needed (depth 0)
LD r1,r0,#W_TY_COUNT
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pb_ll_left
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_sign
CMP r1,r0
JMP[EQ] @pb_ll_ru
MOVI r2,0
JMP @pb_ll_rg
pb_ll_ru:
LA r2,0x10000
pb_ll_rg:
LA r1,#I_LLEXT
CALL @ir_emit
pb_ll_left:
; widen the left operand if needed (depth 2)
LD r1,r0,#W_TY_KIND
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pb_ll_op
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_sign
CMP r1,r0
JMP[EQ] @pb_ll_lu
MOVI r2,2
JMP @pb_ll_lg
pb_ll_lu:
LA r2,0x10002
pb_ll_lg:
LA r1,#I_LLEXT
CALL @ir_emit
pb_ll_op:
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @ty_common
ST r1,r0,#W_TY_RET
CALL @ty_sign
ST r1,r0,#W_TY_SIGN
ADDI r3,r14,-3
LD r1,r3,0
LD r2,r0,#W_TY_SIGN
CMP r2,r0
JMP[NE] @pb_ll_go2
MOVI r3,0x100
BOOL.14 r1,r1,r3
pb_ll_go2:
ADD r2,r1,r0
LA r1,#I_LLOP
CALL @ir_emit
ADDI r3,r14,-3
LD r1,r3,0
MOVI r2,#BIN_LT
CMP r1,r2
JMP[LT] @pb_ll_val
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
JMP @pb_done
pb_ll_val:
LD r1,r0,#W_TY_RET
ST r1,r0,#W_ETYPE
pb_done:
ADDI r14,r14,-3
SUB r14,r14,r13
LD r15,r14,0
RET

; generic left-associative level macros are written out for clarity
p_mul:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_unary
pmul_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pmul_d
LD r1,r0,#W_TKA+1
MOVI r2,#P_STAR
CMP r1,r2
JMP[EQ] @pml_star
MOVI r2,#P_SLASH
CMP r1,r2
JMP[EQ] @pml_slash
MOVI r2,#P_PCT
CMP r1,r2
JMP[EQ] @pml_pct
JMP @pmul_d
pml_star:
MOVI r1,#BIN_MUL
JMP @pml_go
pml_slash:
MOVI r1,#BIN_DIV
JMP @pml_go
pml_pct:
MOVI r1,#BIN_MOD
pml_go:
ST r1,r14,0
ADD r14,r14,r13
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_unary
CALL @p_emit_rv
ADDI r3,r14,-1
LD r5,r3,0
ADDI r3,r3,-1
LD r4,r3,0
ADDI r3,r3,-1
LD r2,r3,0
ADDI r3,r3,-1
LD r1,r3,0
LD r3,r0,#W_ETYPE
CALL @p_binop
ADDI r14,r14,-4
JMP @pmul_l
pmul_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_add:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_mul
pal_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pal_d
LD r1,r0,#W_TKA+1
MOVI r2,#P_PLUS
CMP r1,r2
JMP[EQ] @pal_plus
MOVI r2,#P_MINUS
CMP r1,r2
JMP[EQ] @pal_minus
JMP @pal_d
pal_plus:
MOVI r1,#BIN_ADD
JMP @pal_go
pal_minus:
MOVI r1,#BIN_SUB
pal_go:
ST r1,r14,0
ADD r14,r14,r13
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_mul
CALL @p_emit_rv
ADDI r3,r14,-1
LD r5,r3,0
ADDI r3,r3,-1
LD r4,r3,0
ADDI r3,r3,-1
LD r2,r3,0
ADDI r3,r3,-1
LD r1,r3,0
LD r3,r0,#W_ETYPE
CALL @p_binop
ADDI r14,r14,-4
JMP @pal_l
pal_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_shift:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_add
psl_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @psl_d
LD r1,r0,#W_TKA+1
MOVI r2,#P_SHL
CMP r1,r2
JMP[EQ] @psl_shl
MOVI r2,#P_SHR
CMP r1,r2
JMP[EQ] @psl_shr
JMP @psl_d
psl_shl:
MOVI r1,#BIN_SHL
JMP @psl_go
psl_shr:
MOVI r1,#BIN_SHR
psl_go:
ST r1,r14,0
ADD r14,r14,r13
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_add
CALL @p_emit_rv
ADDI r3,r14,-1
LD r5,r3,0
ADDI r3,r3,-1
LD r4,r3,0
ADDI r3,r3,-1
LD r2,r3,0
ADDI r3,r3,-1
LD r1,r3,0
LD r3,r0,#W_ETYPE
CALL @p_binop
ADDI r14,r14,-4
JMP @psl_l
psl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_rel:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_shift
prl_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @prl_d
LD r1,r0,#W_TKA+1
MOVI r2,#P_LT
CMP r1,r2
JMP[EQ] @prl_lt
MOVI r2,#P_GT
CMP r1,r2
JMP[EQ] @prl_gt
MOVI r2,#P_LE
CMP r1,r2
JMP[EQ] @prl_le
MOVI r2,#P_GE
CMP r1,r2
JMP[EQ] @prl_ge
JMP @prl_d
prl_lt:
MOVI r1,#BIN_LT
JMP @prl_go
prl_gt:
MOVI r1,#BIN_GT
JMP @prl_go
prl_le:
MOVI r1,#BIN_LE
JMP @prl_go
prl_ge:
MOVI r1,#BIN_GE
prl_go:
ST r1,r14,0
ADD r14,r14,r13
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_shift
CALL @p_emit_rv
ADDI r3,r14,-1
LD r5,r3,0
ADDI r3,r3,-1
LD r4,r3,0
ADDI r3,r3,-1
LD r2,r3,0
ADDI r3,r3,-1
LD r1,r3,0
LD r3,r0,#W_ETYPE
CALL @p_binop
ADDI r14,r14,-4
JMP @prl_l
prl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_eq:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_rel
pel_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pel_d
LD r1,r0,#W_TKA+1
MOVI r2,#P_EQ
CMP r1,r2
JMP[EQ] @pel_eq
MOVI r2,#P_NE
CMP r1,r2
JMP[EQ] @pel_ne
JMP @pel_d
pel_eq:
MOVI r1,#BIN_EQ
JMP @pel_go
pel_ne:
MOVI r1,#BIN_NE
pel_go:
ST r1,r14,0
ADD r14,r14,r13
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_rel
CALL @p_emit_rv
ADDI r3,r14,-1
LD r5,r3,0
ADDI r3,r3,-1
LD r4,r3,0
ADDI r3,r3,-1
LD r2,r3,0
ADDI r3,r3,-1
LD r1,r3,0
LD r3,r0,#W_ETYPE
CALL @p_binop
ADDI r14,r14,-4
JMP @pel_l
pel_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_band:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_eq
pbal_l:
MOVI r1,#P_AMP
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pbal_d
CALL @p_emit_rv
MOVI r1,#BIN_AND
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_eq
CALL @p_emit_rv
ADDI r3,r14,-1
LD r5,r3,0
ADDI r3,r3,-1
LD r4,r3,0
ADDI r3,r3,-1
LD r2,r3,0
ADDI r3,r3,-1
LD r1,r3,0
LD r3,r0,#W_ETYPE
CALL @p_binop
ADDI r14,r14,-4
JMP @pbal_l
pbal_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_bxor:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_band
pbxl_l:
MOVI r1,#P_CARET
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pbxl_d
CALL @p_emit_rv
MOVI r1,#BIN_XOR
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_band
CALL @p_emit_rv
ADDI r3,r14,-1
LD r5,r3,0
ADDI r3,r3,-1
LD r4,r3,0
ADDI r3,r3,-1
LD r2,r3,0
ADDI r3,r3,-1
LD r1,r3,0
LD r3,r0,#W_ETYPE
CALL @p_binop
ADDI r14,r14,-4
JMP @pbxl_l
pbxl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_bor:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_bxor
pbol_l:
MOVI r1,#P_BAR
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pbol_d
CALL @p_emit_rv
MOVI r1,#BIN_OR
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_bxor
CALL @p_emit_rv
ADDI r3,r14,-1
LD r5,r3,0
ADDI r3,r3,-1
LD r4,r3,0
ADDI r3,r3,-1
LD r2,r3,0
ADDI r3,r3,-1
LD r1,r3,0
LD r3,r0,#W_ETYPE
CALL @p_binop
ADDI r14,r14,-4
JMP @pbol_l
pbol_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_land:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_bor
pll_l:
MOVI r1,#P_LAND
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pll_d
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pll_try_rhs_class
; class LHS: try a member operator&& first; free operator candidates are
; checked after trial-parsing the RHS (to rank against built-in conversions)
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
MOVI r1,#OP_LAND
CALL @op_token_set
ST r0,r0,#W_MT_RVCUR
LD r4,r0,#W_LCONST
ST r4,r0,#W_MT_RCCONST
LD r1,r0,#W_ETYPE
CALL @mt_lookup
CMP r1,r0
JMP[NE] @pll_have_op
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
JMP @pll_free_trial
pll_have_op:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_bor
CALL @p_emit_rv
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_PB_LCONST
ADDI r3,r14,-3
LD r1,r3,0
ST r1,r0,#W_PB_LLVAL
ADDI r3,r14,-1
LD r2,r3,0
ADDI r14,r14,-3
LD r3,r0,#W_ETYPE
MOVI r1,#OP_LAND
CALL @try_overload_binop
CMP r1,r0
JMP[EQ] @pll_op_bad
JMP @pll_l
pll_op_bad:
MOVI r1,69
CALL @p_err
pll_try_rhs_class:
; non-class LHS: only a free operator with scalar LHS + class RHS diverts
CALL @kind_is_arith
CMP r1,r0
JMP[EQ] @pll_builtin
pll_free_trial:
; save LHS lvalue/constness/type on frame while trial-parsing RHS
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
; nested snapshot slot = NCC_LANDSAVE + W_LAND_DEPTH*160
LD r1,r0,#W_LAND_DEPTH
MOVI r2,#NCC_LANDMAX
CMP r1,r2
JMP[GE] @pll_rc_drop_builtin
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_LANDSAVE
ADD r2,r3,r2
ADD r1,r2,r0
CALL @snap_save
LD r1,r0,#W_LAND_DEPTH
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_LANDSAVE
ADD r2,r3,r2
LD r1,r0,#W_IRPC
ST r1,r2,149
LD r1,r0,#W_LOCALB
ST r1,r2,150
LD r1,r0,#W_GLOBP
ST r1,r2,151
LD r1,r0,#W_STRP
ST r1,r2,152
LD r1,r0,#W_TMPN
ST r1,r2,153
LD r1,r0,#W_LAND_DEPTH
ADD r1,r1,r13
ST r1,r0,#W_LAND_DEPTH
CALL @p_adv
CALL @p_bor
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LAND_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_LAND_DEPTH
LD r1,r0,#W_LAND_DEPTH
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_LANDSAVE
ADD r2,r3,r2
LD r1,r2,149
ST r1,r0,#W_IRPC
LD r1,r2,150
ST r1,r0,#W_LOCALB
LD r1,r2,151
ST r1,r0,#W_GLOBP
LD r1,r2,152
ST r1,r0,#W_STRP
LD r1,r2,153
ST r1,r0,#W_TMPN
ADD r1,r2,r0
CALL @snap_restore
; class LHS accepts any RHS; scalar LHS only diverts for class RHS
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pll_trial_rhs_ok
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pll_rc_drop2_builtin
pll_trial_rhs_ok:
; check for a free operator matching (LHS type, RHS type)
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
MOVI r1,#OP_LAND
CALL @op_token_set
LA r3,#NCC_OPQSAVE
LD r2,r3,4
LA r3,#W_TKA
ST r2,r3,4
LA r1,#W_TKA
ADDI r3,r14,-2
LD r2,r3,0
ADDI r3,r14,-1
LD r3,r3,0
CALL @op_free_exists2
ST r1,r0,#W_LAND_FOUND
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_LAND_FOUND
CMP r1,r0
JMP[EQ] @pll_rc_drop2_builtin
; overload exists: actual RHS parse, then free-operator dispatch
CALL @p_adv
CALL @p_bor
CALL @p_emit_rv
ADDI r3,r14,-3
LD r1,r3,0
ST r1,r0,#W_PB_LCONST
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_PB_LLVAL
ADDI r3,r14,-2
LD r2,r3,0
ADDI r14,r14,-4
LD r3,r0,#W_ETYPE
MOVI r1,#OP_LAND
CALL @try_overload_binop
CMP r1,r0
JMP[EQ] @pll_op_bad
JMP @pll_l
pll_rc_drop_builtin:
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_LCONST
ADDI r3,r14,-3
LD r1,r3,0
ST r1,r0,#W_LVAL
ADDI r14,r14,-3
JMP @pll_builtin
pll_rc_drop2_builtin:
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ADDI r3,r14,-3
LD r1,r3,0
ST r1,r0,#W_LCONST
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_LVAL
ADDI r14,r14,-4
JMP @pll_builtin
pll_builtin:
CALL @px_cond_bool
CALL @p_adv
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
CALL @p_bor
CALL @p_emit_rv
CALL @px_cond_bool
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
LA r1,#I_PUSH
MOVI r2,1
CALL @ir_emit
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#R_T0
CALL @ir_here
ST r1,r0,#R_T1
SUB r14,r14,r13
LD r1,r14,0
LD r2,r0,#R_T1
CALL @ir_patch
CALL @ir_here
ST r1,r0,#R_T1
SUB r14,r14,r13
LD r1,r14,0
LD r2,r0,#R_T1
CALL @ir_patch
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
CALL @ir_here
ST r1,r0,#R_T1
LD r1,r0,#R_T0
LD r2,r0,#R_T1
CALL @ir_patch
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pll_l
pll_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_lor:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_land
plol_l:
MOVI r1,#P_LOR
CALL @p_at_p
CMP r1,r0
JMP[EQ] @plol_d
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @plol_try_rhs_class
; class LHS: try a member operator|| first; free operator candidates are
; checked after trial-parsing the RHS (to rank against built-in conversions)
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
MOVI r1,#OP_LOR
CALL @op_token_set
ST r0,r0,#W_MT_RVCUR
LD r4,r0,#W_LCONST
ST r4,r0,#W_MT_RCCONST
LD r1,r0,#W_ETYPE
CALL @mt_lookup
CMP r1,r0
JMP[NE] @plol_have_op
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
JMP @plol_free_trial
plol_have_op:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_land
CALL @p_emit_rv
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_PB_LCONST
ADDI r3,r14,-3
LD r1,r3,0
ST r1,r0,#W_PB_LLVAL
ADDI r3,r14,-1
LD r2,r3,0
ADDI r14,r14,-3
LD r3,r0,#W_ETYPE
MOVI r1,#OP_LOR
CALL @try_overload_binop
CMP r1,r0
JMP[EQ] @plol_op_bad
JMP @plol_l
plol_op_bad:
MOVI r1,69
CALL @p_err
plol_try_rhs_class:
; non-class LHS: only a free operator with scalar LHS + class RHS diverts
CALL @kind_is_arith
CMP r1,r0
JMP[EQ] @plol_builtin
plol_free_trial:
; save LHS lvalue/constness/type on frame while trial-parsing RHS
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LCONST
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
; nested snapshot slot = NCC_LANDSAVE + W_LAND_DEPTH*160
LD r1,r0,#W_LAND_DEPTH
MOVI r2,#NCC_LANDMAX
CMP r1,r2
JMP[GE] @plol_rc_drop_builtin
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_LANDSAVE
ADD r2,r3,r2
ADD r1,r2,r0
CALL @snap_save
LD r1,r0,#W_LAND_DEPTH
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_LANDSAVE
ADD r2,r3,r2
LD r1,r0,#W_IRPC
ST r1,r2,149
LD r1,r0,#W_LOCALB
ST r1,r2,150
LD r1,r0,#W_GLOBP
ST r1,r2,151
LD r1,r0,#W_STRP
ST r1,r2,152
LD r1,r0,#W_TMPN
ST r1,r2,153
LD r1,r0,#W_LAND_DEPTH
ADD r1,r1,r13
ST r1,r0,#W_LAND_DEPTH
CALL @p_adv
CALL @p_land
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LAND_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_LAND_DEPTH
LD r1,r0,#W_LAND_DEPTH
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_LANDSAVE
ADD r2,r3,r2
LD r1,r2,149
ST r1,r0,#W_IRPC
LD r1,r2,150
ST r1,r0,#W_LOCALB
LD r1,r2,151
ST r1,r0,#W_GLOBP
LD r1,r2,152
ST r1,r0,#W_STRP
LD r1,r2,153
ST r1,r0,#W_TMPN
ADD r1,r2,r0
CALL @snap_restore
; class LHS accepts any RHS; scalar LHS only diverts for class RHS
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @plol_trial_rhs_ok
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @plol_rc_drop2_builtin
plol_trial_rhs_ok:
; check for a free operator matching (LHS type, RHS type)
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
MOVI r1,#OP_LOR
CALL @op_token_set
LA r3,#NCC_OPQSAVE
LD r2,r3,4
LA r3,#W_TKA
ST r2,r3,4
LA r1,#W_TKA
ADDI r3,r14,-2
LD r2,r3,0
ADDI r3,r14,-1
LD r3,r3,0
CALL @op_free_exists2
ST r1,r0,#W_LAND_FOUND
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_LAND_FOUND
CMP r1,r0
JMP[EQ] @plol_rc_drop2_builtin
; overload exists: actual RHS parse, then free-operator dispatch
CALL @p_adv
CALL @p_land
CALL @p_emit_rv
ADDI r3,r14,-3
LD r1,r3,0
ST r1,r0,#W_PB_LCONST
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_PB_LLVAL
ADDI r3,r14,-2
LD r2,r3,0
ADDI r14,r14,-4
LD r3,r0,#W_ETYPE
MOVI r1,#OP_LOR
CALL @try_overload_binop
CMP r1,r0
JMP[EQ] @plol_op_bad
JMP @plol_l
plol_rc_drop_builtin:
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_LCONST
ADDI r3,r14,-3
LD r1,r3,0
ST r1,r0,#W_LVAL
ADDI r14,r14,-3
JMP @plol_builtin
plol_rc_drop2_builtin:
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
ADDI r3,r14,-3
LD r1,r3,0
ST r1,r0,#W_LCONST
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_LVAL
ADDI r14,r14,-4
JMP @plol_builtin
plol_builtin:
CALL @px_cond_bool
CALL @p_adv
LA r1,#I_JNZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
CALL @p_land
CALL @p_emit_rv
CALL @px_cond_bool
LA r1,#I_JNZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#R_T0
CALL @ir_here
ST r1,r0,#R_T1
SUB r14,r14,r13
LD r1,r14,0
LD r2,r0,#R_T1
CALL @ir_patch
CALL @ir_here
ST r1,r0,#R_T1
SUB r14,r14,r13
LD r1,r14,0
LD r2,r0,#R_T1
CALL @ir_patch
LA r1,#I_PUSH
MOVI r2,1
CALL @ir_emit
CALL @ir_here
ST r1,r0,#R_T1
LD r1,r0,#R_T0
LD r2,r0,#R_T1
CALL @ir_patch
MOVI r1,#T_INT
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @plol_l
plol_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_cond:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_lor
MOVI r1,#P_QUESTION
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pc_d
CALL @p_emit_rv
CALL @px_cond_bool
CALL @p_adv
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
CALL @p_expr
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,#P_COLON
MOVI r2,12
CALL @p_expect_p
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
CALL @ir_here
ADD r4,r1,r0
ADDI r3,r14,-3
LD r1,r3,0
ADD r2,r4,r0
CALL @ir_patch
CALL @p_cond
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pc_ptr
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pc_ptr_from_mid
MOVI r1,#T_INT
JMP @pc_set_type
pc_ptr_from_mid:
ADDI r3,r14,-2
LD r1,r3,0
JMP @pc_set_type
pc_ptr:
LD r1,r0,#W_TY_ID
pc_set_type:
ST r1,r0,#W_ETYPE
CALL @ir_here
ADD r4,r1,r0
ADDI r3,r14,-1
LD r1,r3,0
ADD r2,r4,r0
CALL @ir_patch
ADDI r14,r14,-3
ST r0,r0,#W_LVAL
JMP @pc_d
pc_d:
CALL @expr_update_argcat
SUB r14,r14,r13
LD r15,r14,0
RET

; p_compop: assignment punct -> BIN kind
p_compop:
MOVI r2,#P_PLUSEQ
CMP r1,r2
JMP[EQ] @pco_add
MOVI r2,#P_MINUSEQ
CMP r1,r2
JMP[EQ] @pco_sub
MOVI r2,#P_STAREQ
CMP r1,r2
JMP[EQ] @pco_mul
MOVI r2,#P_SLASHEQ
CMP r1,r2
JMP[EQ] @pco_div
MOVI r2,#P_PCTEQ
CMP r1,r2
JMP[EQ] @pco_mod
MOVI r2,#P_SHLEQ
CMP r1,r2
JMP[EQ] @pco_shl
MOVI r2,#P_SHREQ
CMP r1,r2
JMP[EQ] @pco_shr
MOVI r2,#P_AMPEQ
CMP r1,r2
JMP[EQ] @pco_and
MOVI r2,#P_BAREQ
CMP r1,r2
JMP[EQ] @pco_or
MOVI r1,#BIN_XOR
RET
pco_add:
MOVI r1,#BIN_ADD
RET
pco_sub:
MOVI r1,#BIN_SUB
RET
pco_mul:
MOVI r1,#BIN_MUL
RET
pco_div:
MOVI r1,#BIN_DIV
RET
pco_mod:
MOVI r1,#BIN_MOD
RET
pco_shl:
MOVI r1,#BIN_SHL
RET
pco_shr:
MOVI r1,#BIN_SHR
RET
pco_and:
MOVI r1,#BIN_AND
RET
pco_or:
MOVI r1,#BIN_OR
RET

; assignment: the lvalue's byte address is on the eval stack
p_assign:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_cond
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @pas_d
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pas_d
LD r1,r0,#W_TKA+1
CALL @p_is_assign
CMP r1,r0
JMP[EQ] @pas_d
LD r2,r0,#W_LCONST
CMP r2,r0
JMP[EQ] @pas_ok
MOVI r1,11
CALL @p_err
pas_ok:
LD r1,r0,#W_LTYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA+1
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LBIT
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
ST r1,r14,0
ADD r14,r14,r13
ST r1,r0,#W_AWSAVE
CALL @p_adv
ADDI r3,r14,-3
LD r1,r3,0
MOVI r2,#P_ASSIGN
CMP r1,r2
JMP[EQ] @pas_simple
; compound: class LHS dispatches a member compound-assignment operator
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pas_comp_struct
; scalar compound: duplicate address, load old, RHS, binop, cast, store-keep
LD r1,r14,-1
MOVI r2,2
CMP r1,r2
JMP[EQ] @pas_comp_far
LA r1,#I_DUP
CALL @ir_op
JMP @pas_comp_dup_done
pas_comp_far:
LA r1,#I_DUP2
CALL @ir_op
pas_comp_dup_done:
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_LBIT
ADDI r3,r14,-4
LD r1,r3,0
CALL @px_emit_load
CALL @p_assign
CALL @p_emit_rv
MOVI r1,1
ST r1,r0,#W_PB_NOOVL
ADDI r3,r14,-3
LD r1,r3,0
CALL @p_compop
ADDI r3,r14,-4
LD r2,r3,0
LD r3,r0,#W_ETYPE
MOVI r4,0
MOVI r5,0
CALL @p_binop
ST r0,r0,#W_PB_NOOVL
ADDI r3,r14,-4
LD r1,r3,0
CALL @px_cast_stack
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_LBIT
ADDI r3,r14,-4
LD r1,r3,0
MOVI r2,1
LD r3,r0,#W_AWSAVE
CALL @px_emit_store
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_ETYPE
ADDI r14,r14,-4
ST r0,r0,#W_LVAL
JMP @pas_d
pas_comp_struct:
; widen LHS address word to hidden-this pair
LD r1,r0,#W_AWSAVE
MOVI r2,1
CMP r1,r2
JMP[NE] @pcs_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pcs_pair:
CALL @p_assign
CALL @p_emit_rv
; RHS must be arithmetic scalar or class/struct operand
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pcs_rhs_ok
CALL @kind_is_arith
CMP r1,r0
JMP[EQ] @pcs_bad
pcs_rhs_ok:
LD r1,r0,#W_ETYPE
ST r1,r0,#W_ASG_ARG
; operator-overload probes rank both explicit operands with lvalue category
ST r0,r0,#W_ARG_RVAL
; stash RHS value in a frame temp, leaving this pair on the eval stack
LD r1,r0,#W_ETYPE
CALL @op_stash_value
ST r1,r0,#W_CP_TMP
; jointly rank member and free compound-assignment operators
MOVI r1,1
ST r1,r0,#W_OVL_CTX
ST r0,r0,#W_OPJ_MEM
; synthesize compound operator token and typed-lookup member operator
LA r1,#NCC_OPQSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
ADDI r3,r14,-3
LD r1,r3,0
CALL @p_compop
ADDI r1,r1,18
CALL @op_token_set
LA r3,#NCC_OPQSAVE
LD r2,r3,4
LA r3,#W_TKA
ST r2,r3,4
ST r0,r0,#W_MT_RCCONST
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_MT_LOOKUP
MOVI r2,1
LA r3,#W_ASG_ARG
CALL @op_lookup_method
CMP r1,r0
JMP[EQ] @pcs_try_free
; capture selected member operator before probing free candidates
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_OPJ_SYM
LD r1,r0,#W_MT_RET
ST r1,r0,#W_OPJ_RET
LD r1,r0,#W_MT_SCAN
ST r1,r0,#W_OPJ_MCLS
LD r1,r0,#W_MLT_TIE
ST r1,r0,#W_OPJ_MTIE
; validate selected parameter for scalar/class/conversion RHS
LD r1,r0,#W_MT_SYM
CALL @sym_entry
LD r1,r1,#SY_ARG
LD r2,r1,3
ST r2,r0,#W_OPJ_PTY
LD r1,r0,#W_OPJ_PTY
LD r2,r0,#W_ASG_ARG
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @pcs_member_abandon
ST r1,r0,#W_OPJ_PKIND
MOVI r2,2
CMP r1,r2
JMP[NE] @pcs_member_cls_off0
LD r1,r0,#W_OPJ_PTY
LD r2,r0,#W_ASG_ARG
CALL @base_conv_offset
ST r1,r0,#W_OPJ_POFF
JMP @pcs_member_scored
pcs_member_cls_off0:
ST r0,r0,#W_OPJ_POFF
pcs_member_scored:
; member score: implicit object conversion plus explicit parameter conversion
LD r1,r0,#W_OPJ_MCLS
ADDI r3,r14,-4
LD r2,r3,0
CMP r1,r2
MOVI r1,100
MOVI[NE] r1,50
ST r1,r0,#W_OPJ_MSCORE
ST r1,r0,#W_OPJ_M0
LD r1,r0,#W_OPJ_PTY
LD r2,r0,#W_ASG_ARG
CALL @ty_match_score
CMPS r1,r0
JMP[GE] @pcs_member_score_ok
MOVI r1,0
pcs_member_score_ok:
ST r1,r0,#W_OPJ_M1
LD r2,r0,#W_OPJ_MSCORE
ADD r2,r2,r1
ST r2,r0,#W_OPJ_MSCORE
MOVI r1,1
ST r1,r0,#W_OPJ_MEM
JMP @pcs_try_free
pcs_member_abandon:
; token is still the synthetic operator token for the free probe
JMP @pcs_try_free
pcs_member_valok:
; restore member candidate state and emit the selected member operator
LD r1,r0,#W_OPJ_SYM
ST r1,r0,#W_MT_SYM
LD r1,r0,#W_OPJ_RET
ST r1,r0,#W_MT_RET
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_MT_LOOKUP
LD r1,r0,#W_OPJ_MCLS
ST r1,r0,#W_MT_SCAN
LD r1,r0,#W_OPJ_PTY
ST r1,r0,#W_OP_PTY
LD r1,r0,#W_OPJ_PKIND
ST r1,r0,#W_OP_PKIND
LD r1,r0,#W_OPJ_POFF
ST r1,r0,#W_OP_POFF
ST r0,r0,#W_OVL_CTX
; adjust hidden-this pair, reload RHS value, widen/cast and call
CALL @emit_method_this_adjust
LD r1,r0,#W_ASG_ARG
LD r2,r0,#W_CP_TMP
CALL @op_reload_value
LD r1,r0,#W_OP_PKIND
MOVI r2,2
CMP r1,r2
JMP[EQ] @pcs_member_ref_direct
MOVI r2,4
CMP r1,r2
JMP[EQ] @pcs_member_ref_conv
JMP @pcs_member_byval_arg
pcs_member_ref_direct:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_OP_POFF
CALL @emit_pair_add_offset
JMP @pcs_member_argwords
pcs_member_ref_conv:
LD r1,r0,#W_OP_PTY
CALL @ty_base
LD r2,r0,#W_ASG_ARG
CALL @op_cast_arg
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @pcs_member_argwords
pcs_member_byval_arg:
LD r2,r0,#W_ASG_ARG
LD r1,r0,#W_OP_PTY
CMP r2,r1
JMP[EQ] @pcs_member_argwords
CALL @op_cast_arg
pcs_member_argwords:
LD r1,r0,#W_OP_PTY
CALL @mt_words
MOVI r2,2
ADD r2,r2,r1
SHL r2,r2,16
LD r3,r0,#W_MT_SYM
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LD r1,r0,#W_MT_RET
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
ADDI r14,r14,-4
JMP @pas_d
pcs_try_free:
; W_TKA is already the synthetic compound operator token; the LHS value is a
; widened reference pair and RHS type/value are in W_ASG_ARG/W_CP_TMP.
LA r3,#NCC_FOPARG
ADDI r2,r14,-4
LD r1,r2,0
ST r1,r3,0
LD r1,r0,#W_ASG_ARG
ST r1,r3,1
LA r1,#W_TKA
MOVI r2,2
LA r3,#NCC_FOPARG
CALL @sym_call_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pcs_restore_bad
LA r3,#NCC_FOPARG
ST r1,r3,2
LD r2,r0,#W_FNC_BEST
ST r2,r0,#W_OPJ_FSCORE
LD r2,r0,#W_FNC_TIE
ST r2,r0,#W_OPJ_FTIE
LD r2,r0,#W_FNC_S0
ST r2,r0,#W_OPJ_F0
LD r2,r0,#W_FNC_S1
ST r2,r0,#W_OPJ_F1
CALL @sym_entry
LD r1,r1,#SY_TYPE
LA r3,#NCC_FOPARG
ST r1,r3,3
; validate (Class&, RHS) parameters, allowing derived-to-base first refs
LA r3,#NCC_FOPARG
LD r1,r3,2
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r2,1
LA r3,#NCC_FOPARG
ST r1,r3,4
ADDI r3,r14,-4
LD r2,r3,0
CALL @op_free_arg_conv
MOVI r2,2
CMP r1,r2
JMP[NE] @pcs_restore_bad
LA r3,#NCC_FOPARG
LD r1,r3,2
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r2,3
LA r3,#NCC_FOPARG
ST r1,r3,5
LD r2,r0,#W_ASG_ARG
CALL @op_free_arg_conv
CMP r1,r0
JMP[EQ] @pcs_restore_bad
LA r3,#NCC_FOPARG
ST r1,r3,14
MOVI r2,2
CMP r1,r2
JMP[NE] @pcs_free_p1_off0
LA r4,#NCC_FOPARG
LD r1,r4,5
LD r2,r0,#W_ASG_ARG
CALL @base_conv_offset
LA r4,#NCC_FOPARG
ST r1,r4,15
JMP @pcs_free_p1_done
pcs_free_p1_off0:
LA r4,#NCC_FOPARG
ST r0,r4,15
pcs_free_p1_done:
LA r4,#NCC_FOPARG
LD r1,r4,4
ADDI r3,r14,-4
LD r2,r3,0
CALL @base_conv_offset
LA r4,#NCC_FOPARG
ST r1,r4,12
; restore token, then choose between member and free candidates by score
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_OPJ_MEM
CMP r1,r0
JMP[EQ] @pcs_choose_free
LD r1,r0,#W_OPJ_M0
LD r2,r0,#W_OPJ_F0
LD r3,r0,#W_OPJ_M1
LD r4,r0,#W_OPJ_F1
CALL @op_partial_pick
CMP r1,r13
JMP[EQ] @pcs_choose_member
MOVI r2,2
CMP r1,r2
JMP[EQ] @pcs_choose_free
; ambiguous member/free partial order
MOVI r1,97
CALL @p_err
ST r0,r0,#W_OPJ_MTIE
JMP @pcs_choose_member
pcs_choose_free:
LD r1,r0,#W_OPJ_FTIE
CMP r1,r0
JMP[EQ] @pcs_free_emit_go
MOVI r1,97
CALL @p_err
pcs_free_emit_go:
ST r0,r0,#W_OVL_CTX
LA r4,#NCC_FOPARG
LD r1,r4,12
CALL @emit_pair_add_offset
LD r1,r0,#W_ASG_ARG
LD r2,r0,#W_CP_TMP
CALL @op_reload_value
LA r4,#NCC_FOPARG
LD r1,r4,14
MOVI r2,2
CMP r1,r2
JMP[EQ] @pcs_free_ref_direct
MOVI r2,4
CMP r1,r2
JMP[EQ] @pcs_free_ref_conv
JMP @pcs_free_byval_arg
pcs_free_ref_direct:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r4,#NCC_FOPARG
LD r1,r4,15
CALL @emit_pair_add_offset
JMP @pcs_free_argwords
pcs_free_ref_conv:
LA r4,#NCC_FOPARG
LD r1,r4,5
CALL @ty_base
LD r2,r0,#W_ASG_ARG
CALL @op_cast_arg
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @pcs_free_argwords
pcs_free_byval_arg:
LA r4,#NCC_FOPARG
LD r2,r0,#W_ASG_ARG
LD r1,r4,5
CMP r2,r1
JMP[EQ] @pcs_free_argwords
CALL @op_cast_arg
pcs_free_argwords:
LA r4,#NCC_FOPARG
LD r1,r4,5
CALL @mt_words
MOVI r2,2
ADD r2,r2,r1
SHL r2,r2,16
LA r3,#NCC_FOPARG
LD r3,r3,2
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r3,#NCC_FOPARG
LD r1,r3,3
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
ADDI r14,r14,-4
JMP @pas_d
pcs_choose_member:
LD r1,r0,#W_OPJ_MTIE
CMP r1,r0
JMP[EQ] @pcs_member_valok
MOVI r1,97
CALL @p_err
JMP @pcs_member_valok
pcs_restore_bad:
LA r1,#W_TKA
LA r2,#NCC_OPQSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r1,r0,#W_OPJ_MEM
CMP r1,r0
JMP[NE] @pcs_choose_member
pcs_bad:
MOVI r1,69
CALL @p_err
pas_simple:
ST r0,r0,#W_MT_RCCONST
LD r1,r0,#W_LTYPE
ST r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pas_simple_union
LD r1,r0,#W_TY_ID
CALL @mt_lookup_asgn
CMP r1,r0
JMP[EQ] @pas_struct
; copy mangled operator= token before any trial parsing
LA r1,#NCC_ASGTOK
LA r2,#NCC_TSAVE
CALL @tok_copy
CALL @asgn_overload_count
CMP r1,r13
JMP[LE] @pas_opasgn
; overloaded operator=: trial-parse RHS type and select typed overload
LD r1,r0,#W_MT_SYM
ST r1,r0,#W_ASG_SYM
LD r1,r0,#W_ASG_DEPTH
MOVI r2,6
CMP r1,r2
JMP[GE] @pas_oa_restore_sym
; snapshot slot = NCC_ASGSAVE + depth*160
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_ASGSAVE
ADD r2,r3,r2
ST r2,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ASG_DEPTH
ADD r1,r1,r13
ST r1,r0,#W_ASG_DEPTH
ADDI r3,r14,-1
LD r4,r3,0
LD r1,r0,#W_IRPC
ST r1,r4,149
LD r1,r0,#W_LOCALB
ST r1,r4,150
LD r1,r0,#W_GLOBP
ST r1,r4,151
ADDI r3,r14,-1
LD r1,r3,0
CALL @snap_save
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r0,#W_ASG_ARG
ADDI r3,r14,-1
LD r1,r3,0
CALL @snap_restore
ADDI r3,r14,-1
LD r4,r3,0
LD r1,r4,149
ST r1,r0,#W_IRPC
LD r1,r4,150
ST r1,r0,#W_LOCALB
LD r1,r4,151
ST r1,r0,#W_GLOBP
SUB r14,r14,r13
LD r1,r0,#W_ASG_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_ASG_DEPTH
; typed operator= lookup with trial RHS type
LA r3,#NCC_ASGARG
LD r1,r0,#W_ASG_ARG
ST r1,r3,0
LA r1,#NCC_ASGTOK
MOVI r2,1
LA r3,#NCC_ASGARG
CALL @sym_method_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pas_oa_use_sym
pas_oa_restore_sym:
LD r1,r0,#W_ASG_SYM
ST r1,r0,#W_MT_SYM
JMP @pas_opasgn
pas_oa_use_sym:
ST r1,r0,#W_MT_SYM
JMP @pas_opasgn
pas_simple_union:
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pas_struct
ADDI r3,r14,-4
LD r1,r3,0
CALL @expect_set
CALL @p_assign
CALL @expect_leave
CALL @p_emit_rv
ADDI r3,r14,-4
LD r1,r3,0
CALL @px_cast_stack
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_LBIT
ADDI r3,r14,-4
LD r1,r3,0
MOVI r2,1
LD r3,r0,#W_AWSAVE
CALL @px_emit_store
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_ETYPE
ADDI r14,r14,-4
ST r0,r0,#W_LVAL
JMP @pas_d
pas_opasgn:
; saved W_LVAL (W_AWSAVE) is the lhs address word count; widen to pair
LD r1,r0,#W_AWSAVE
MOVI r2,1
CMP r1,r2
JMP[NE] @pas_oa_lhs_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pas_oa_lhs_pair:
; preserve operator= symbol in the saved L_BIT slot across RHS parsing
ADDI r3,r14,-2
LD r1,r0,#W_MT_SYM
ST r1,r3,0
CALL @p_assign
; reference-parameter conversion ctor from an lvalue RHS
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @pas_oa_no_refconv
ADDI r3,r14,-4
LD r1,r3,0
LD r2,r0,#W_LTYPE
CALL @try_conv_ctor_ref_lvalue
CMP r1,r0
JMP[NE] @pas_oa_after_refconv
pas_oa_no_refconv:
CALL @p_emit_rv
pas_oa_after_refconv:
; implicit conversion constructor for class assignment from another type
ADDI r3,r14,-4
LD r2,r3,0
LD r1,r0,#W_ETYPE
CMP r1,r2
JMP[EQ] @pas_oa_conv_ok
; reference expression to same class (rvalue/lvalue ref) passes through
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pas_oa_do_conv
LD r1,r0,#W_ETYPE
CALL @ty_base
ADDI r3,r14,-4
LD r2,r3,0
CMP r1,r2
JMP[EQ] @pas_oa_conv_ok
pas_oa_do_conv:
ADDI r3,r14,-4
LD r1,r3,0
CALL @px_cast_stack
pas_oa_conv_ok:
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pas_oa_rhs_ok
MOVI r1,65
CALL @p_err
pas_oa_rhs_ok:
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @pas_oa_rhs_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pas_oa_rhs_pair:
LA r1,#I_CALL
ADDI r3,r14,-2
LD r2,r3,0
MOVI r3,4
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
; result is a reference lvalue: pair address, far lvalue of the class type
ADDI r3,r14,-4
LD r1,r3,0
ADDI r14,r14,-4
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
ST r0,r0,#W_RVAL
ST r0,r0,#W_LBIT
JMP @pas_d
pas_struct:
ADDI r14,r14,-4
ST r0,r0,#W_LBIT
LD r1,r0,#W_TY_ID
CALL @ty_size
ST r1,r0,#W_TY_TMP
CALL @p_cond
; reference-parameter conversion ctor from an lvalue RHS
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @pas_struct_no_refconv
LD r1,r0,#W_TY_ID
LD r2,r0,#W_LTYPE
CALL @try_conv_ctor_ref_lvalue
CMP r1,r0
JMP[NE] @pas_struct_no_refconv
; loading the scalar/class lvalue overwrites W_TY_ID and W_TY_TMP; keep the
; assignment target class and copy size across p_emit_rv
LD r1,r0,#W_TY_ID
ST r1,r0,#W_CC_TGT
LD r1,r0,#W_TY_TMP
ST r1,r0,#W_CC_STGT
CALL @p_emit_rv
LD r1,r0,#W_CC_TGT
ST r1,r0,#W_TY_ID
LD r1,r0,#W_CC_STGT
ST r1,r0,#W_TY_TMP
pas_struct_no_refconv:
; implicit conversion constructor when RHS type differs from the class
LD r1,r0,#W_ETYPE
LD r2,r0,#W_TY_ID
CMP r1,r2
JMP[EQ] @pas_struct_conv_ok
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pas_struct_do_conv
LD r1,r0,#W_ETYPE
CALL @ty_base
LD r2,r0,#W_TY_ID
CMP r1,r2
JMP[EQ] @pas_struct_conv_ok
pas_struct_do_conv:
LD r1,r0,#W_TY_ID
CALL @px_cast_stack
pas_struct_conv_ok:
; conversion paths reuse W_TY_TMP as scratch; recompute the target copy size
LD r1,r0,#W_TY_ID
CALL @ty_size
ST r1,r0,#W_TY_TMP
; far RHS pair: drop high word so MEMCPY consumes one-word source address
LD r1,r0,#W_LVAL
MOVI r2,2
CMP r1,r2
JMP[NE] @pas_struct_lvalchk
LA r1,#I_POP
CALL @ir_op
pas_struct_lvalchk:
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pas_struct_ok
MOVI r1,65
CALL @p_err
pas_struct_ok:
LA r1,#I_PUSH
LD r2,r0,#W_TY_TMP
CALL @ir_emit
LA r1,#I_MEMCPY
CALL @ir_op
LD r1,r0,#W_TY_ID
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pas_d
pas_d:
; record the value category of the completed expression for reference matching
CALL @expr_update_argcat
SUB r14,r14,r13
LD r15,r14,0
RET

; expr_update_argcat: compute W_ARG_RVAL from current expression result state
expr_update_argcat:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @eua_lv
MOVI r1,1
ST r1,r0,#W_ARG_RVAL
JMP @eua_done
eua_lv:
LD r1,r0,#W_RVAL
CMP r1,r0
JMP[NE] @eua_rv
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @eua_zero
LD r1,r0,#W_ETYPE
CALL @ty_sign
MOVI r2,1
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @eua_zero
eua_rv:
MOVI r1,1
ST r1,r0,#W_ARG_RVAL
JMP @eua_done
eua_zero:
ST r0,r0,#W_ARG_RVAL
eua_done:
SUB r14,r14,r13
LD r15,r14,0
RET

p_is_assign:
MOVI r2,#P_ASSIGN
CMP r1,r2
JMP[EQ] @pia_y
MOVI r2,#P_PLUSEQ
CMP r1,r2
JMP[LT] @pia_n
MOVI r2,#P_CARETEQ
CMP r1,r2
JMP[GT] @pia_n
pia_y:
MOVI r1,1
RET
pia_n:
MOVI r1,0
RET

p_expr:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_assign
pex_l:
MOVI r1,#P_COMMA
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pex_d
CALL @p_emit_rv
CALL @px_discard
CALL @p_adv
CALL @p_assign
JMP @pex_l
pex_d:
SUB r14,r14,r13
LD r15,r14,0
RET
; ================================================================== STATEMENTS
; p_block: current token is '{'
p_block:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CLEAN_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_SCOPEID
LD r2,r0,#W_NEXTSCOPE
LA r3,#W_SCOPEPAR
ADD r3,r3,r2
ST r1,r3,0
ST r2,r0,#W_SCOPEID
ADD r2,r2,r13
ST r2,r0,#W_NEXTSCOPE
MOVI r1,#P_LBRACE
MOVI r2,20
CALL @p_expect_p
pb_l:
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pb_d
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[NE] @pb_s
MOVI r1,21
CALL @p_err
pb_s:
MOVI r1,1
ST r1,r0,#W_STMT_DIRECT
CALL @p_stmt
JMP @pb_l
pb_d:
CALL @p_adv
ST r0,r0,#W_DECL_DIRECT
CALL @temp_flush
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_CLEAN_STOP
CALL @emit_cleanups
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_CLEAN_N
SUB r14,r14,r13
LD r1,r0,#W_SCOPEID
LA r2,#W_SCOPEPAR
ADD r2,r2,r1
LD r1,r2,0
ST r1,r0,#W_SCOPEID
SUB r14,r14,r13
LD r15,r14,0
RET

; p_stmt
p_stmt:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_STMT_DIRECT
ST r1,r0,#W_DECL_DIRECT
ST r0,r0,#W_STMT_DIRECT
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pst_typeck
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pst_typeck
LD r1,r0,#W_TKB+1
MOVI r2,#P_COLON
CMP r1,r2
JMP[EQ] @pst_label
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @pst_typeck
; allow std::type_info local declarations, otherwise expression (std::move)
CALL @std_type_info_ahead
CMP r1,r0
JMP[NE] @pst_decl
JMP @pst_expr
pst_typeck:
CALL @p_is_type
CMP r1,r0
JMP[NE] @pst_decl
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pst_kw
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @pst_block
MOVI r2,#P_SEMI
CMP r1,r2
JMP[EQ] @pst_empty
JMP @pst_expr
pst_block:
CALL @p_block
JMP @pst_d
pst_empty:
CALL @p_adv
JMP @pst_d
pst_kw:
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @pst_expr
LD r1,r0,#W_TKA+1
MOVI r2,#KW_STATIC_ASSERT
CMP r1,r2
JMP[EQ] @pst_sa
MOVI r2,#KW_IF
CMP r1,r2
JMP[EQ] @pst_if
MOVI r2,#KW_WHILE
CMP r1,r2
JMP[EQ] @pst_while
MOVI r2,#KW_FOR
CMP r1,r2
JMP[EQ] @pst_for
MOVI r2,#KW_DO
CMP r1,r2
JMP[EQ] @pst_do
MOVI r2,#KW_RETURN
CMP r1,r2
JMP[EQ] @pst_ret
MOVI r2,#KW_BREAK
CMP r1,r2
JMP[EQ] @pst_break
MOVI r2,#KW_CONTINUE
CMP r1,r2
JMP[EQ] @pst_cont
MOVI r2,#KW_SWITCH
CMP r1,r2
JMP[EQ] @pst_switch
MOVI r2,#KW_CASE
CMP r1,r2
JMP[EQ] @pst_case
MOVI r2,#KW_DEFAULT
CMP r1,r2
JMP[EQ] @pst_default
MOVI r2,#KW_GOTO
CMP r1,r2
JMP[EQ] @pst_goto
MOVI r2,#KW_DELETE
CMP r1,r2
JMP[EQ] @pst_delete
CALL @p_is_type
CMP r1,r0
JMP[NE] @pst_decl
JMP @pst_expr
pst_if:
CALL @p_if
JMP @pst_d
pst_while:
CALL @p_while
JMP @pst_d
pst_for:
CALL @p_for
JMP @pst_d
pst_do:
CALL @p_do
JMP @pst_d
pst_ret:
CALL @p_return
JMP @pst_d
pst_break:
CALL @p_break
JMP @pst_d
pst_cont:
CALL @p_continue
JMP @pst_d
pst_switch:
CALL @p_switch
JMP @pst_d
pst_case:
CALL @p_case
JMP @pst_d
pst_default:
CALL @p_default
JMP @pst_d
pst_goto:
CALL @p_goto
JMP @pst_d
; delete p / delete[] p: free(low word of p), discard the result.
pst_delete:
ST r0,r0,#W_DELARR
CALL @p_adv
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pstd_go
CALL @p_adv
MOVI r1,#P_RBRACK
MOVI r2,10
CALL @p_expect_p
MOVI r1,1
ST r1,r0,#W_DELARR
pstd_go:
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_DELARR
CMP r1,r0
JMP[NE] @pstd_arr
; scalar delete: call the class destructor when one exists
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pstd_noctor
LD r1,r0,#W_ETYPE
CALL @ty_base
ST r1,r0,#W_CTOR_TY
LD r1,r0,#W_CTOR_TY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pstd_noctor
ST r1,r0,#W_CTOR_SYM
; virtual destructor: dispatch through object vtable slot
LD r1,r0,#W_CTOR_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x20000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @pstd_dtor_direct
LD r1,r0,#W_CTOR_SYM
CALL @sym_entry
LD r1,r1,#SY_AUX
ST r1,r0,#W_VP_SLOT
LD r1,r0,#W_CTOR_TY
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @pstd_dtor_direct
LD r2,r1,1
ST r2,r0,#W_VP_VPTR
LA r1,#I_DUP2
CALL @ir_op
; pack (vptr_off<<16) | (2 words this <<8) | dtor slot
LD r1,r0,#W_VP_SLOT
LD r2,r0,#W_VP_VPTR
SHL r2,r2,16
BOOL.14 r1,r1,r2
MOVI r2,512
BOOL.14 r1,r1,r2
ST r1,r0,#W_VP_PACK
LA r1,#I_VCALL
LD r2,r0,#W_VP_PACK
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
JMP @pstd_noctor
pstd_dtor_direct:
LA r1,#I_DUP2
CALL @ir_op
LD r2,r0,#W_CTOR_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
pstd_noctor:
; pointer pair [lo,hi]: drop hi, leave lo for free()
LA r1,#I_POP
CALL @ir_op
JMP @pstd_callfree
pstd_arr:
; delete[]: struct elements carry a count cookie and destroy newest-first
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pstd_noctor
LD r1,r0,#W_ETYPE
CALL @ty_base
ST r1,r0,#W_ARR_TY
LD r1,r0,#W_ARR_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pstd_noctor
; drop pointer high word and save the user pointer low word
LA r1,#I_POP
CALL @ir_op
CALL @arr_temp
ST r1,r0,#W_ARR_OP
LD r1,r0,#W_ARR_OP
CALL @art_st_off
LD r1,r0,#W_ARR_TY
CALL @arr_hdr_size
ST r1,r0,#W_ARR_HDR
LD r1,r0,#W_ARR_TY
CALL @ty_size
ST r1,r0,#W_ARR_ESZ
; destructor lookup; no destructor means just free the raw block
LD r1,r0,#W_ARR_TY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
ST r1,r0,#W_ARR_SYM
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pstd_arr_raw
; count = *(unsigned int*)(user - hdr)
LD r1,r0,#W_ARR_OP
CALL @art_ld_off
LD r1,r0,#W_ARR_HDR
CALL @art_push_imm
LA r1,#I_SUB
CALL @ir_op
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
CALL @arr_temp
ST r1,r0,#W_ARR_ON
LD r1,r0,#W_ARR_ON
CALL @art_st_off
CALL @arr_emit_dtor_loop
pstd_arr_raw:
; free raw base = user - hdr (single word on the eval stack)
LD r1,r0,#W_ARR_OP
CALL @art_ld_off
LD r1,r0,#W_ARR_HDR
CALL @art_push_imm
LA r1,#I_SUB
CALL @ir_op
pstd_callfree:
LD r2,r0,#W_FREESYM
CMP r2,r0
JMP[EQ] @pstd_nosym
SUB r2,r2,r13
MOVI r3,1
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
MOVI r1,#P_SEMI
MOVI r2,22
CALL @p_expect_p
JMP @pst_d
pstd_nosym:
MOVI r1,3
CALL @p_err
pst_label:
CALL @p_label
JMP @pst_d
pst_sa:
CALL @p_static_assert
JMP @pst_d
pst_decl:
CALL @p_decl
CALL @temp_flush
JMP @pst_d
pst_expr:
CALL @p_expr
CALL @p_emit_rv
CALL @px_discard
CALL @temp_flush
MOVI r1,#P_SEMI
MOVI r2,22
CALL @p_expect_p
pst_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_const_add: r1=name hash; record as const
px_const_add:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_DECL_CONST
LD r2,r0,#W_CN_N
MOVI r3,0
pxca_l:
CMP r3,r2
JMP[GE] @pxca_add
LA r4,#NCTAB
ADD r4,r4,r3
LD r5,r4,0
LD r6,r0,#W_DECL_CONST
CMP r5,r6
JMP[EQ] @pxca_d
ADD r3,r3,r13
JMP @pxca_l
pxca_add:
MOVI r6,64
CMP r2,r6
JMP[GE] @pxca_d
LA r4,#NCTAB
ADD r4,r4,r2
LD r6,r0,#W_DECL_CONST
ST r6,r4,0
ADD r2,r2,r13
ST r2,r0,#W_CN_N
pxca_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_const_sym: r1=symbol index; apply pending const mark
px_const_sym:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_MARK_CONST
CMP r2,r0
JMP[EQ] @pxcs_d
ST r0,r0,#W_MARK_CONST
ST r1,r0,#W_CONSTSYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x80000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
LD r1,r0,#W_CONSTSYM
pxcs_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_decl_mark: mark current identifier const when W_TCONST after pointer/
; reference suffix holds top-level object/referent constness
px_decl_mark:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_TCONST
CMP r2,r0
JMP[EQ] @pxdm_d
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pxdm_d
MOVI r1,1
ST r1,r0,#W_MARK_CONST
pxdm_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_const_check: r1=name hash -> W_LCONST
px_const_check:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_LCONST
ST r1,r0,#W_DECL_HASH
LD r2,r0,#W_CN_N
MOVI r3,0
pxcc_l:
CMP r3,r2
JMP[GE] @pxcc_d
LA r4,#NCTAB
ADD r4,r4,r3
LD r5,r4,0
LD r6,r0,#W_DECL_HASH
CMP r5,r6
JMP[NE] @pxcc_n
MOVI r5,1
ST r5,r0,#W_LCONST
JMP @pxcc_d
pxcc_n:
ADD r3,r3,r13
JMP @pxcc_l
pxcc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_flat_agg: r1=type -> 1 if struct/union with only scalar members
p_flat_agg:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_EL_MTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pfa_go
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pfa_go
MOVI r1,0
JMP @pfa_d
pfa_go:
; classes with constructors are not flat aggregates and must not be elided
LD r1,r0,#W_EL_MTYPE
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pfa_no
LD r1,r0,#W_EL_MTYPE
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_EL_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_EL_NMEM
MOVI r1,0
ST r1,r0,#W_EL_M
pfa_l:
LD r1,r0,#W_EL_M
LD r2,r0,#W_EL_NMEM
CMP r1,r2
JMP[GE] @pfa_yes
LD r2,r0,#W_EL_MEM
SHL r3,r1,2
ADD r2,r2,r3
LD r1,r2,2
ST r1,r0,#W_EL_MTYPE
CALL @ty_bitwidth
CMP r2,r0
JMP[NE] @pfa_no
LD r1,r0,#W_EL_MTYPE
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @pfa_no
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pfa_no
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pfa_no
LD r1,r0,#W_EL_M
ADD r1,r1,r13
ST r1,r0,#W_EL_M
JMP @pfa_l
pfa_yes:
MOVI r1,1
JMP @pfa_d
pfa_no:
MOVI r1,0
pfa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_elide_elems: r1=elem type r2=count r3=base offset r4=global
p_elide_elems:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_EL_ELEM
ST r2,r0,#W_EL_COUNT
ST r3,r0,#W_EL_BASE
ST r4,r0,#W_EL_GLB
MOVI r1,1
ST r1,r0,#W_EL_FIRST
LD r1,r0,#W_EL_ELEM
CALL @ty_size
ST r1,r0,#W_EL_ESIZE
LD r1,r0,#W_EL_ELEM
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_EL_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_EL_NMEM
ST r0,r0,#W_EL_I
el_i:
LD r1,r0,#W_EL_I
LD r2,r0,#W_EL_COUNT
CMP r1,r2
JMP[GE] @el_done
ST r0,r0,#W_EL_M
el_m:
LD r1,r0,#W_EL_M
LD r2,r0,#W_EL_NMEM
CMP r1,r2
JMP[GE] @el_next_i
LD r2,r0,#W_EL_MEM
LD r1,r0,#W_EL_M
SHL r1,r1,2
ADD r2,r2,r1
LD r3,r2,1
LD r4,r2,2
ST r4,r0,#W_EL_MTYPE
LD r5,r0,#W_EL_I
LD r6,r0,#W_EL_ESIZE
MUL r5,r5,r6
ADD r5,r5,r3
LD r6,r0,#W_EL_BASE
ADD r5,r5,r6
ST r5,r0,#W_EL_OFF
LD r1,r0,#W_EL_FIRST
CMP r1,r0
JMP[NE] @el_nocomma
MOVI r1,#P_COMMA
MOVI r2,24
CALL @p_expect_p
el_nocomma:
LD r1,r0,#W_EL_GLB
LD r2,r0,#W_EL_OFF
LD r3,r0,#W_EL_MTYPE
CALL @p_decl_store_addr
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_EL_MTYPE
CALL @px_cast_stack
LD r2,r0,#W_EL_MEM
LD r1,r0,#W_EL_M
SHL r1,r1,2
ADD r2,r2,r1
LD r2,r2,3
ST r2,r0,#W_LBIT
LD r1,r0,#W_EL_MTYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
ST r0,r0,#W_EL_FIRST
LD r1,r0,#W_EL_ELEM
CALL @ty_kind
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @el_next_i
LD r1,r0,#W_EL_M
ADD r1,r1,r13
ST r1,r0,#W_EL_M
JMP @el_m
el_next_i:
LD r1,r0,#W_EL_I
ADD r1,r1,r13
ST r1,r0,#W_EL_I
JMP @el_i
el_done:
MOVI r1,#P_COMMA
CALL @p_take_p
SUB r14,r14,r13
LD r15,r14,0
RET

; p_arr_pre: r1=array type; give an unsized array a provisional capacity
p_arr_pre:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_EL_ELEM
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pap_d
LD r1,r0,#W_EL_ELEM
CALL @ty_count
CMP r1,r0
JMP[NE] @pap_d
LD r1,r0,#W_EL_ELEM
CALL @ty_base
ST r1,r0,#W_EL_OFF
CALL @ty_size
ST r1,r0,#W_EL_ESIZE
MOVI r2,256
MUL r1,r1,r2
ST r1,r0,#W_EL_COUNT
LD r1,r0,#W_EL_ELEM
CALL @ty_addr
MOVI r2,256
ST r2,r1,#TY_COUNT
LD r2,r0,#W_EL_COUNT
ST r2,r1,#TY_SIZE
pap_d:
LD r1,r0,#W_EL_ELEM
SUB r14,r14,r13
LD r15,r14,0
RET

; p_arr_fix: r1=symbol index r2=actual element count; shrink an inferred array
p_arr_fix:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_EL_BASE
ST r2,r0,#W_EL_COUNT
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_EL_ELEM
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @paf_d
LD r1,r0,#W_EL_ELEM
CALL @ty_base
CALL @ty_size
ST r1,r0,#W_EL_ESIZE
LD r1,r0,#W_EL_ELEM
CALL @ty_addr
ST r1,r0,#W_EL_MEM
LD r2,r0,#W_EL_COUNT
ST r2,r1,#TY_COUNT
LD r1,r0,#W_EL_ESIZE
MUL r1,r1,r2
ST r1,r0,#W_EL_OFF
LD r2,r0,#W_EL_MEM
ST r1,r2,#TY_SIZE
LD r2,r0,#W_EL_BASE
CALL @sym_entry
LD r2,r0,#W_EL_OFF
ST r2,r1,#SY_SIZE
paf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_decl: local declarations (one or more declarators)
; px_align_up: r1=value r2=align(1|2|4) -> r1 aligned up
px_align_up:
MOVI r3,1
CMP r2,r3
JMP[EQ] @pxa_d
ADD r3,r1,r2
ADDI r3,r3,-1
DIVU r4,r3,r2
MUL r1,r4,r2
RET
pxa_d:
RET

; p_array_suffix: r1=element type -> array type (multi-dimensional aware)
p_array_suffix:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
ST r0,r0,#W_ARRND
pasu_l:
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pasu_wrap
CALL @p_adv
MOVI r1,#P_RBRACK
CALL @p_at_p
CMP r1,r0
JMP[NE] @pasu_zero
CALL @p_cexpr
JMP @pasu_get
pasu_zero:
MOVI r1,0
pasu_get:
LD r2,r0,#W_ARRND
MOVI r3,8
CMP r2,r3
JMP[LT] @pasu_room
MOVI r1,70
CALL @p_err
pasu_room:
LA r3,#W_ARRDIM
ADD r3,r3,r2
ST r1,r3,0
ADD r2,r2,r13
ST r2,r0,#W_ARRND
MOVI r1,#P_RBRACK
MOVI r2,33
CALL @p_expect_p
JMP @pasu_l
pasu_wrap:
LD r3,r0,#W_ARRND
SUB r3,r3,r13
ST r3,r0,#W_ARRND
pasu_wl:
LD r3,r0,#W_ARRND
CMPS r3,r0
JMP[LT] @pasu_done
LA r4,#W_ARRDIM
ADD r4,r4,r3
LD r2,r4,0
LD r1,r0,#W_TY_TMP
CALL @ty_array
ST r1,r0,#W_TY_TMP
LD r3,r0,#W_ARRND
SUB r3,r3,r13
ST r3,r0,#W_ARRND
JMP @pasu_wl
pasu_done:
LD r1,r0,#W_TY_TMP
SUB r14,r14,r13
LD r15,r14,0
RET

; p_zero_range: r1=global? r2=address/offset r3=size
p_zero_range:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
ST r2,r0,#W_TY_ID
ST r3,r0,#W_TY_BASE
LD r1,r0,#W_TY_TMP
CMP r1,r0
JMP[EQ] @pzr_local
LD r1,r0,#W_TY_ID
CALL @px_addr_g
JMP @pzr_go
pzr_local:
LD r1,r0,#W_TY_ID
CALL @px_addr_l
pzr_go:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_PUSH
LD r2,r0,#W_TY_BASE
CALL @ir_emit
LA r1,#I_MEMSET
CALL @ir_op
SUB r14,r14,r13
LD r15,r14,0
RET

; emit scalar store for a declaration: r1=global? r2=address/offset r3=type
p_decl_store_addr:
ST r15,r14,0
ADD r14,r14,r13
ST r3,r0,#W_TY_ID
CMP r1,r0
JMP[EQ] @pdsa_local
ADD r1,r2,r0
CALL @px_addr_g
JMP @pdsa_go
pdsa_local:
ADD r1,r2,r0
CALL @px_addr_l
pdsa_go:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_struct_init: r1=global flag, r2=base address/offset, r3=type id.
; Current token is '{'. Initialises members in declaration order; unions
; initialise the first member only.
; p_struct_init: r1=global flag, r2=base address/offset, r3=type id.
; Current token is '{'. Initialises members in declaration order; unions
; initialise the first member only.
; p_str_init: r1=global flag, r2=base address/offset, r3=char array type,
; current token is a string literal. Zero-fill then copy string bytes.
p_str_init:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SIGLB
ST r2,r0,#W_SSIZE
ST r3,r0,#W_STRUCTID
LD r1,r0,#W_STRUCTID
CALL @ty_base
ST r1,r0,#W_STYPE
LD r1,r0,#W_STRUCTID
CALL @ty_size
ST r1,r0,#W_MSIZE
LD r1,r0,#W_SIGLB
LD r2,r0,#W_SSIZE
LD r3,r0,#W_MSIZE
CALL @p_zero_range
LD r1,r0,#W_SIGLB
LD r2,r0,#W_SSIZE
LD r3,r0,#W_STYPE
CALL @p_decl_store_addr
LD r1,r0,#W_TKA+3
ST r1,r0,#W_SOFF
CALL @str_add_cur
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LD r3,r0,#W_SOFF
ADD r3,r3,r13
LD r4,r0,#W_MSIZE
CMP r3,r4
JMP[LE] @psti_n
ADD r3,r4,r0
psti_n:
LA r1,#I_PUSH
ADD r2,r3,r0
CALL @ir_emit
LA r1,#I_MEMCPY
CALL @ir_op
CALL @p_adv
SUB r14,r14,r13
LD r15,r14,0
RET

p_wstr_init:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SIGLB
ST r2,r0,#W_SSIZE
ST r3,r0,#W_STRUCTID
LD r1,r0,#W_STRUCTID
CALL @ty_base
ST r1,r0,#W_STYPE
LD r1,r0,#W_STRUCTID
CALL @ty_size
ST r1,r0,#W_MSIZE
LD r1,r0,#W_SIGLB
LD r2,r0,#W_SSIZE
LD r3,r0,#W_MSIZE
CALL @p_zero_range
LD r1,r0,#W_SIGLB
LD r2,r0,#W_SSIZE
LD r3,r0,#W_STYPE
CALL @p_decl_store_addr
LD r1,r0,#W_TKA+3
ADD r1,r1,r13
SHL r1,r1,2
ST r1,r0,#W_SOFF
CALL @str_add_cur_wide
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LD r3,r0,#W_SOFF
LD r4,r0,#W_MSIZE
CMP r3,r4
JMP[LE] @pwsti_n
ADD r3,r4,r0
pwsti_n:
LA r1,#I_PUSH
ADD r2,r3,r0
CALL @ir_emit
LA r1,#I_MEMCPY
CALL @ir_op
CALL @p_adv
SUB r14,r14,r13
LD r15,r14,0
RET

p_struct_init:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SIGLB
ST r2,r0,#W_SSIZE
ST r3,r0,#W_STRUCTID
; zero the whole object first
LD r1,r0,#W_SIGLB
LD r2,r0,#W_SSIZE
LD r3,r0,#W_STRUCTID
CALL @ty_size
ADD r3,r1,r0
CALL @p_zero_range
; member table
LD r1,r0,#W_STRUCTID
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_SMEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_SNMEM
ST r0,r0,#W_SALIGN
CALL @p_adv
psi_l:
MOVI r1,#P_DOT
CALL @p_at_p
CMP r1,r0
JMP[NE] @psi_desig
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @psi_normal
LD r1,r0,#W_STRUCTID
CALL @p_flat_agg
CMP r1,r0
JMP[EQ] @psi_normal
LD r1,r0,#W_STRUCTID
MOVI r2,1
LD r3,r0,#W_SSIZE
LD r4,r0,#W_SIGLB
CALL @p_elide_elems
JMP @psi_done
psi_normal:
LD r1,r0,#W_SALIGN
LD r2,r0,#W_SNMEM
CMP r1,r2
JMP[GE] @psi_done
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @psi_done
JMP @psi_load
psi_desig:
CALL @p_adv
LD r1,r0,#W_STRUCTID
CALL @p_member_lookup
LD r1,r0,#W_MEMIDX
ST r1,r0,#W_SALIGN
MOVI r1,#P_ASSIGN
MOVI r2,21
CALL @p_expect_p
psi_load:
; member entry: [symidx, offset, type, 0]
LD r2,r0,#W_SMEM
LD r1,r0,#W_SALIGN
SHL r1,r1,2
ADD r2,r2,r1
LD r3,r2,1
ST r3,r0,#W_SOFF
LD r3,r2,2
ST r3,r0,#W_STYPE
LD r2,r0,#W_SSIZE
LD r3,r0,#W_SOFF
ADD r2,r2,r3
LD r1,r0,#W_SIGLB
LD r3,r0,#W_STYPE
CALL @p_decl_store_addr
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @psi_mem_plain
LD r1,r0,#W_STYPE
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @psi_mem_nested
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @psi_mem_nested
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @psi_mem_nested
JMP @psi_mem_plain
psi_mem_nested:
LD r1,r0,#W_STYPE
CALL @p_init_braced
JMP @psi_mem_next
psi_mem_plain:
LD r1,r0,#W_STYPE
CALL @ty_bitwidth
CMP r2,r0
JMP[EQ] @psi_mem_norm
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_STYPE
CALL @px_cast_stack
LD r2,r0,#W_SMEM
LD r1,r0,#W_SALIGN
SHL r1,r1,2
ADD r2,r2,r1
LD r2,r2,3
ST r2,r0,#W_LBIT
LD r1,r0,#W_STYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @psi_mem_next
psi_mem_norm:
LD r1,r0,#W_STYPE
CALL @p_init_value
psi_mem_next:
; union: stop after one member
LD r1,r0,#W_STRUCTID
CALL @ty_addr
LD r2,r1,#TY_KIND
MOVI r3,#TY_UNION
CMP r2,r3
JMP[EQ] @psi_union_done
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[EQ] @psi_done
LD r1,r0,#W_SALIGN
ADD r1,r1,r13
ST r1,r0,#W_SALIGN
JMP @psi_l
psi_union_done:
MOVI r1,#P_COMMA
CALL @p_take_p
psi_done:
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
SUB r14,r14,r13
LD r15,r14,0
RET


; ------------------------------------------------------------------ nested initializers

; p_tok_agg_match: r1=aggregate type -> 1 if the current identifier
; resolves to a variable or function of exactly that aggregate type.
p_tok_agg_match:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ELT_TYPE
ST r0,r0,#W_ELT_TMP
; functional brace cast T{...} of the same aggregate type counts as a
; whole-object initializer expression
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pam_d
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pam_try_var
LD r1,r0,#W_TKB+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @pam_try_var
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pam_d
CALL @sym_entry
LD r1,r1,#SY_TYPE
LD r2,r0,#W_ELT_TYPE
CMP r1,r2
JMP[NE] @pam_d
MOVI r1,1
ST r1,r0,#W_ELT_TMP
JMP @pam_d
pam_try_var:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pam_d
CALL @sym_lookup_var
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[EQ] @pam_func
CALL @sym_entry
LD r1,r1,#SY_TYPE
LD r2,r0,#W_ELT_TYPE
CMP r1,r2
JMP[NE] @pam_d
MOVI r1,1
ST r1,r0,#W_ELT_TMP
JMP @pam_d
pam_func:
CALL @sym_lookup_func
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[EQ] @pam_d
CALL @sym_entry
LD r1,r1,#SY_TYPE
LD r2,r0,#W_ELT_TYPE
CMP r1,r2
JMP[NE] @pam_d
MOVI r1,1
ST r1,r0,#W_ELT_TMP
pam_d:
LD r1,r0,#W_ELT_TMP
SUB r14,r14,r13
LD r15,r14,0
RET

; p_str_init_stack: r1=char array type; destination on the eval stack.
; Copies the current string literal into that destination.
p_str_init_stack:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ELT_TYPE
CALL @ty_size
ST r1,r0,#W_ELT_N
LA r1,#I_DUP
CALL @ir_op
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_PUSH
LD r2,r0,#W_ELT_N
CALL @ir_emit
LA r1,#I_MEMSET
CALL @ir_op
LD r1,r0,#W_TKA+3
ST r1,r0,#W_ELT_OFF
CALL @str_add_cur
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LD r3,r0,#W_ELT_OFF
LD r4,r0,#W_ELT_N
CMP r3,r4
JMP[LE] @psis_n
ADD r3,r4,r0
psis_n:
LA r1,#I_PUSH
ADD r2,r3,r0
CALL @ir_emit
LA r1,#I_MEMCPY
CALL @ir_op
CALL @p_adv
SUB r14,r14,r13
LD r15,r14,0
RET

; p_elide_into: r1=aggregate type; destination address on the eval stack.
; Consumes the destination and parses comma-separated initializers for the
; object's scalar leaves, without consuming the comma that follows it.
p_elide_into:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ELT_TYPE
; a braced subobject may appear at any depth
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @elt_brace
LD r1,r0,#W_ELT_TYPE
CALL @ty_kind
ST r1,r0,#W_ELT_KIND
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @elt_arr
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @elt_str
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @elt_str
JMP @elt_scalar
elt_brace:
LD r1,r0,#W_ELT_TYPE
CALL @p_init_braced
JMP @elt_d
elt_scalar:
LD r1,r0,#W_ELT_TYPE
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_ELT_TYPE
CALL @px_cast_stack
LD r1,r0,#W_ELT_BIT
ST r1,r0,#W_LBIT
LD r1,r0,#W_ELT_TYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @elt_d
elt_arr:
LD r1,r0,#W_ELT_TYPE
CALL @ty_base
ST r1,r0,#W_ELT_ELEM
CALL @ty_size
ST r1,r0,#W_ELT_ESZ
LD r1,r0,#W_ELT_TYPE
CALL @ty_count
ST r1,r0,#W_ELT_N
ST r0,r0,#W_ELT_I
elt_a_l:
LD r1,r0,#W_ELT_I
LD r2,r0,#W_ELT_N
CMP r1,r2
JMP[GE] @elt_pop
LD r1,r0,#W_ELT_I
CMP r1,r0
JMP[EQ] @elt_a_first
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[EQ] @elt_pop
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @elt_pop
elt_a_first:
ST r0,r0,#W_ELT_BIT
LA r1,#I_DUP
CALL @ir_op
LA r1,#I_PUSH
LD r2,r0,#W_ELT_I
LD r3,r0,#W_ELT_ESZ
MUL r2,r2,r3
CALL @ir_emit
LA r1,#I_ADD
CALL @ir_op
LD r1,r0,#W_ELT_TYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_ELEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_ESZ
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_ELEM
CALL @p_elide_into
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_I
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_N
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_ESZ
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_ELEM
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_TYPE
LD r1,r0,#W_ELT_I
ADD r1,r1,r13
ST r1,r0,#W_ELT_I
JMP @elt_a_l
elt_str:
LD r1,r0,#W_ELT_TYPE
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_ELT_MEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_ELT_NMEM
ST r0,r0,#W_ELT_I
elt_s_l:
LD r1,r0,#W_ELT_I
LD r2,r0,#W_ELT_NMEM
CMP r1,r2
JMP[GE] @elt_pop
LD r1,r0,#W_ELT_I
CMP r1,r0
JMP[EQ] @elt_s_first
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[EQ] @elt_pop
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @elt_pop
elt_s_first:
LD r2,r0,#W_ELT_MEM
LD r1,r0,#W_ELT_I
SHL r1,r1,2
ADD r2,r2,r1
LD r3,r2,1
ST r3,r0,#W_ELT_OFF
LD r3,r2,2
ST r3,r0,#W_ELT_MT
LD r3,r2,3
ST r3,r0,#W_ELT_BIT
LA r1,#I_DUP
CALL @ir_op
LA r1,#I_PUSH
LD r2,r0,#W_ELT_OFF
CALL @ir_emit
LA r1,#I_ADD
CALL @ir_op
LD r1,r0,#W_ELT_TYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_MEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_NMEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_I
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_KIND
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ELT_MT
CALL @p_elide_into
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_KIND
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_I
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_NMEM
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_MEM
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ELT_TYPE
LD r1,r0,#W_ELT_KIND
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @elt_pop
LD r1,r0,#W_ELT_I
ADD r1,r1,r13
ST r1,r0,#W_ELT_I
JMP @elt_s_l
elt_pop:
LA r1,#I_POP
CALL @ir_op
elt_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_init_value: r1=type; destination address is on the eval stack.
; Parses a braced initializer or a scalar/aggregate expression, and consumes
; the destination address.
p_init_value:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ITYPE
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @piv_brace
LD r1,r0,#W_ITYPE
CALL @ty_kind
ST r1,r0,#W_ELT_KIND
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @piv_agg
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @piv_agg
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @piv_arr
CALL @p_assign
LD r1,r0,#W_ITYPE
CALL @try_refconv_lvalue_cast
CMP r1,r0
JMP[NE] @piv_sc_store
CALL @p_emit_rv
LD r1,r0,#W_ITYPE
CALL @px_cast_stack
piv_sc_store:
LD r1,r0,#W_ITYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @piv_d
piv_arr:
LD r1,r0,#W_TKA
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @piv_arr_elide
LD r1,r0,#W_ITYPE
CALL @ty_base
CALL @ty_size
MOVI r2,1
CMP r1,r2
JMP[NE] @piv_arr_elide
LD r1,r0,#W_ITYPE
CALL @p_str_init_stack
JMP @piv_d
piv_arr_elide:
LD r1,r0,#W_ITYPE
CALL @p_elide_into
JMP @piv_d
piv_agg:
; a class with a user constructor initializes the element through its
; constructor/conversion constructor instead of aggregate member elision
LD r1,r0,#W_ITYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @piv_agg_noc
LD r1,r0,#W_ITYPE
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @piv_agg_noc
CALL @p_assign
LD r1,r0,#W_ITYPE
CALL @try_refconv_lvalue_cast
CMP r1,r0
JMP[NE] @piv_ac_store
CALL @p_emit_rv
LD r1,r0,#W_ITYPE
CALL @px_cast_stack
piv_ac_store:
LD r1,r0,#W_ITYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @piv_d
piv_agg_noc:
; an expression of the same aggregate type copies the whole object;
; otherwise a brace-elided list feeds its scalar leaves
LD r1,r0,#W_ITYPE
CALL @p_tok_agg_match
CMP r1,r0
JMP[EQ] @piv_agg_elide
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_ITYPE
CALL @ty_size
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_MEMCPY
CALL @ir_op
JMP @piv_d
piv_agg_elide:
LD r1,r0,#W_ITYPE
CALL @p_elide_into
JMP @piv_d
piv_brace:
LD r1,r0,#W_ITYPE
CALL @p_init_braced
piv_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_init_braced: r1=aggregate type; destination address on the eval stack.
p_init_braced:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ITYPE
; a class with a user constructor consumes the braced element as a
; constructor call (this pair is completed with high=0 then args parsed)
LD r1,r0,#W_ITYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pib_noc_ctor
LD r1,r0,#W_ITYPE
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pib_noc_ctor
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_ITYPE
ST r1,r0,#W_CTOR_TY
MOVI r1,1
ST r1,r0,#W_CTOR_BRACE
ST r1,r0,#W_CTOR_NOEXP
CALL @p_ctor_args_emit
ST r0,r0,#W_CTOR_BRACE
ST r0,r0,#W_CTOR_NOEXP
SUB r14,r14,r13
LD r15,r14,0
RET
pib_noc_ctor:
; zero the object (keep the base address on the stack)
CALL @ty_size
ST r1,r0,#W_INUM
LA r1,#I_DUP
CALL @ir_op
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_PUSH
LD r2,r0,#W_INUM
CALL @ir_emit
LA r1,#I_MEMSET
CALL @ir_op
MOVI r1,#P_LBRACE
MOVI r2,35
CALL @p_expect_p
LD r1,r0,#W_ITYPE
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @pib_array
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pib_struct
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pib_struct
; braced scalar: keep one copy of the object address for pib_close
LA r1,#I_DUP
CALL @ir_op
CALL @p_assign
LD r1,r0,#W_ITYPE
CALL @try_refconv_lvalue_cast
CMP r1,r0
JMP[NE] @pib_sc_store
CALL @p_emit_rv
LD r1,r0,#W_ITYPE
CALL @px_cast_stack
pib_sc_store:
LD r1,r0,#W_ITYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @pib_close
pib_struct:
LD r1,r0,#W_ITYPE
CALL @ty_addr
LD r2,r1,#TY_MEM
ST r2,r0,#W_INMEM
LD r2,r1,#TY_NMEM
ST r2,r0,#W_INNMEM
MOVI r1,0
ST r1,r0,#W_II
pib_s_l:
MOVI r1,#P_DOT
CALL @p_at_p
CMP r1,r0
JMP[NE] @pib_s_desig
LD r1,r0,#W_II
LD r2,r0,#W_INNMEM
CMP r1,r2
JMP[GE] @pib_close
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pib_close
JMP @pib_s_load
pib_s_desig:
CALL @p_adv
LD r1,r0,#W_ITYPE
CALL @p_member_lookup
LD r1,r0,#W_MEMIDX
ST r1,r0,#W_II
MOVI r1,#P_ASSIGN
MOVI r2,21
CALL @p_expect_p
pib_s_load:
LD r2,r0,#W_INMEM
LD r1,r0,#W_II
SHL r1,r1,2
ADD r2,r2,r1
LD r1,r2,1
ST r1,r0,#W_INOFF
LD r1,r2,2
ST r1,r0,#W_INTYPE
LA r1,#I_DUP
CALL @ir_op
LA r1,#I_PUSH
LD r2,r0,#W_INOFF
CALL @ir_emit
LA r1,#I_ADD
CALL @ir_op
; save this level's loop state across a nested initializer
LD r1,r0,#W_ITYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_INMEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_INNMEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_II
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_INTYPE
CALL @ty_bitwidth
CMP r2,r0
JMP[EQ] @pib_s_norm
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_INTYPE
CALL @px_cast_stack
LD r2,r0,#W_INMEM
LD r1,r0,#W_II
SHL r1,r1,2
ADD r2,r2,r1
LD r2,r2,3
ST r2,r0,#W_LBIT
LD r1,r0,#W_INTYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @pib_s_norm2
pib_s_norm:
LD r1,r0,#W_INTYPE
CALL @p_init_value
pib_s_norm2:
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_II
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_INNMEM
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_INMEM
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ITYPE
LD r1,r0,#W_II
ADD r1,r1,r13
ST r1,r0,#W_II
; union: only the first member
LD r1,r0,#W_ITYPE
CALL @ty_kind
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pib_close
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pib_close
JMP @pib_s_l
pib_array:
LD r1,r0,#W_ITYPE
CALL @ty_count
ST r1,r0,#W_INNUM
LD r1,r0,#W_ITYPE
CALL @ty_base
ST r1,r0,#W_IELEM
CALL @ty_size
ST r1,r0,#W_IESZ
MOVI r1,0
ST r1,r0,#W_II
pib_a_l:
LD r1,r0,#W_II
LD r2,r0,#W_INNUM
CMP r1,r2
JMP[GE] @pib_close
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pib_close
LA r1,#I_DUP
CALL @ir_op
LA r1,#I_PUSH
LD r2,r0,#W_II
LD r3,r0,#W_IESZ
MUL r2,r2,r3
CALL @ir_emit
LA r1,#I_ADD
CALL @ir_op
; save loop state across a nested initializer
LD r1,r0,#W_ITYPE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_INNUM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_IELEM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_IESZ
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_II
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_IELEM
CALL @p_init_value
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_II
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_IESZ
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_IELEM
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_INNUM
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ITYPE
LD r1,r0,#W_II
ADD r1,r1,r13
ST r1,r0,#W_II
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pib_close
JMP @pib_a_l
pib_close:
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
LA r1,#I_POP
CALL @ir_op
SUB r14,r14,r13
LD r15,r14,0
RET

; p_infer_str_array: r1=type. If it is an unsized char array followed by
; '=' and a string literal, return a sized array type; else return r1.
p_infer_str_array:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pisa_orig
LD r1,r0,#W_TY_TMP
CALL @ty_count
CMP r1,r0
JMP[NE] @pisa_orig
MOVI r1,#P_ASSIGN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pisa_orig
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_WSTRING
CMP r1,r2
JMP[EQ] @pisa_wide
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @pisa_orig
LD r1,r0,#W_TY_TMP
CALL @ty_base
ST r1,r0,#W_TY_ID
CALL @ty_size
MOVI r2,1
CMP r1,r2
JMP[NE] @pisa_orig
LD r2,r0,#W_TKB+3
ADD r2,r2,r13
LD r1,r0,#W_TY_ID
CALL @ty_array
JMP @pisa_d
pisa_wide:
LD r1,r0,#W_TY_TMP
CALL @ty_base
ST r1,r0,#W_TY_ID
CALL @ty_size
MOVI r2,4
CMP r1,r2
JMP[NE] @pisa_orig
LD r2,r0,#W_TKB+3
ADD r2,r2,r13
LD r1,r0,#W_TY_ID
CALL @ty_array
JMP @pisa_d
pisa_orig:
LD r1,r0,#W_TY_TMP
pisa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_is_funcptr: r1=type -> r1=1 for pointer-to-function
ty_is_funcptr:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @tif_n
LD r1,r0,#W_TY_TMP
CALL @ty_base
CALL @ty_kind
MOVI r2,#TY_FUNC
CMP r1,r2
JMP[NE] @tif_n
MOVI r1,1
JMP @tif_d
tif_n:
MOVI r1,0
tif_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ty_funcptr_ret: r1=pointer-to-function -> r1=return type
ty_funcptr_ret:
ST r15,r14,0
ADD r14,r14,r13
CALL @ty_base
CALL @ty_base
SUB r14,r14,r13
LD r15,r14,0
RET

; p_at_funcptr_decl: 1 if the declarator starts with '(' '*'
p_at_funcptr_decl:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pafpd_n
CALL @p_lex_save
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pafpd_check_member
LD r1,r0,#W_TKA+1
MOVI r2,#P_STAR
CMP r1,r2
JMP[NE] @pafpd_no_r
MOVI r1,1
ST r1,r0,#W_PAF_RES
JMP @pafpd_done
pafpd_check_member:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pafpd_no_r
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pafpd_no_r
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @pafpd_no_r
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pafpd_no_r
LD r1,r0,#W_TKA+1
MOVI r2,#P_STAR
CMP r1,r2
JMP[NE] @pafpd_no_r
MOVI r1,1
ST r1,r0,#W_PAF_RES
JMP @pafpd_done
pafpd_no_r:
ST r0,r0,#W_PAF_RES
pafpd_done:
CALL @p_lex_restore
LD r1,r0,#W_PAF_RES
JMP @pafpd_d
pafpd_n:
MOVI r1,0
pafpd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_fp_ptr_quals: current token follows a pointer star in a function-pointer
; declarator; consumes optional const/volatile/restrict qualifiers and
; returns r1=1 when const was present, else 0.
p_fp_ptr_quals:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,0
ST r1,r14,0
ADD r14,r14,r13
pfpq_l:
MOVI r1,#KW_CONST
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pfpq_vol
ADDI r3,r14,-1
MOVI r2,1
ST r2,r3,0
CALL @p_adv
JMP @pfpq_l
pfpq_vol:
MOVI r1,#KW_VOLATILE
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pfpq_res
CALL @p_adv
JMP @pfpq_l
pfpq_res:
MOVI r1,#KW_RESTRICT
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pfpq_done
CALL @p_adv
JMP @pfpq_l
pfpq_done:
ADDI r3,r14,-1
LD r1,r3,0
ADDI r14,r14,-1
SUB r14,r14,r13
LD r15,r14,0
RET

; p_funcptr_param_list: current token '('; parses a parameter type list,
; appending parameter type ids contiguously to the W_FPTYPEP arena and
; returning r1=count.  Supports nested function-pointer parameter types.
p_funcptr_param_list:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
LA r1,0xFFFFFFFF
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pfpl_params_done
MOVI r1,#KW_VOID
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pfpl_param_l
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pfpl_param_l
LD r1,r0,#W_TKB+1
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[NE] @pfpl_param_l
CALL @p_adv
JMP @pfpl_params_done
pfpl_param_l:
CALL @p_typespec
ST r1,r14,0
ADD r14,r14,r13
CALL @p_at_funcptr_decl
CMP r1,r0
JMP[EQ] @pfpl_plain
ADDI r14,r14,-1
LD r1,r14,0
CALL @p_funcptr_type
JMP @pfpl_got
pfpl_plain:
ADDI r14,r14,-1
LD r1,r14,0
CALL @p_ptr_suffix
pfpl_got:
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pfpl_noid
CALL @p_adv
pfpl_noid:
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pfpl_param_l
pfpl_params_done:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
; stack contains sentinel followed by param types in order; copy them to the
; arena contiguously after any nested parameter arrays already appended
LA r8,0xFFFFFFFF
ADDI r5,r14,0
pfpl_scan:
ADDI r5,r5,-1
LD r7,r5,0
CMP r7,r8
JMP[NE] @pfpl_scan
ADDI r6,r5,1
LD r2,r0,#W_FPTYPEP
ADDI r1,r2,0
pfpl_copy:
CMP r6,r14
JMP[EQ] @pfpl_copy_done
LD r3,r6,0
ST r3,r1,0
ADDI r6,r6,1
ADDI r1,r1,1
JMP @pfpl_copy
pfpl_copy_done:
ST r1,r0,#W_FPTYPEP
SUB r1,r1,r2
ADDI r14,r5,0
SUB r14,r14,r13
LD r15,r14,0
RET

; p_funcptr_type: r1=return/base type, current token '(' starts an abstract
; or named function/member-function pointer declarator.  Parses pointer
; layers, optional reference, name and parameter list, and returns the full
; nested type id.
p_funcptr_type:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,0
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r0,r0,#W_FP_TCMASK
MOVI r1,1
ST r1,r0,#W_FP_TCBIT
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_memptr_pending
CMP r1,r0
JMP[EQ] @pfat_plain
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pfat_cls_ok
MOVI r1,23
CALL @p_err
pfat_cls_ok:
CALL @sym_entry
LD r1,r1,#SY_TYPE
ADDI r5,r14,-5
ST r1,r5,0
MOVI r1,1
ADDI r5,r14,-6
ST r1,r5,0
CALL @p_adv
MOVI r1,#P_COLONCOLON
MOVI r2,24
CALL @p_expect_p
MOVI r1,#P_STAR
MOVI r2,36
CALL @p_expect_p
JMP @pfat_first_star
pfat_plain:
MOVI r1,#P_STAR
MOVI r2,36
CALL @p_expect_p
pfat_first_star:
MOVI r1,1
ADDI r5,r14,-4
ST r1,r5,0
CALL @p_fp_ptr_quals
CMP r1,r0
JMP[EQ] @pfat_fs_nobit
LD r2,r0,#W_FP_TCMASK
LD r3,r0,#W_FP_TCBIT
ADD r2,r2,r3
ST r2,r0,#W_FP_TCMASK
pfat_fs_nobit:
LD r2,r0,#W_FP_TCBIT
ADD r2,r2,r2
ST r2,r0,#W_FP_TCBIT
pfat_stars:
MOVI r1,#P_STAR
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pfat_chk_land
CALL @p_adv
ADDI r5,r14,-4
LD r1,r5,0
ADDI r1,r1,1
ADDI r5,r14,-4
ST r1,r5,0
CALL @p_fp_ptr_quals
CMP r1,r0
JMP[EQ] @pfat_star_nobit
LD r2,r0,#W_FP_TCMASK
LD r3,r0,#W_FP_TCBIT
ADD r2,r2,r3
ST r2,r0,#W_FP_TCMASK
pfat_star_nobit:
LD r2,r0,#W_FP_TCBIT
ADD r2,r2,r2
ST r2,r0,#W_FP_TCBIT
JMP @pfat_stars
pfat_chk_land:
MOVI r1,#P_LAND
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pfat_chk_amp
MOVI r1,2
ADDI r5,r14,-3
ST r1,r5,0
CALL @p_adv
JMP @pfat_after_ref
pfat_chk_amp:
MOVI r1,#P_AMP
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pfat_after_ref
MOVI r1,1
ADDI r5,r14,-3
ST r1,r5,0
CALL @p_adv
pfat_after_ref:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pfat_no_name
CALL @p_adv
pfat_no_name:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_FP_TCMASK
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FP_TCBIT
ST r1,r14,0
ADD r14,r14,r13
CALL @p_funcptr_param_list
ADDI r3,r14,-2
LD r2,r3,0
ST r2,r0,#W_FP_TCMASK
ADDI r3,r14,-1
LD r2,r3,0
ST r2,r0,#W_FP_TCBIT
ADDI r14,r14,-2
ADDI r5,r14,-2
ST r1,r5,0
ADDI r5,r14,-6
LD r1,r5,0
CMP r1,r0
JMP[EQ] @pfat_no_const
MOVI r1,#KW_CONST
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pfat_no_const
MOVI r1,1
ADDI r5,r14,-1
ST r1,r5,0
CALL @p_adv
pfat_no_const:
ADDI r5,r14,-7
LD r1,r5,0
ADDI r5,r14,-2
LD r2,r5,0
CALL @ty_func
ST r1,r0,#W_FP_TMP
LD r1,r0,#W_FP_TMP
LD r2,r0,#W_FPTYPEP
ADDI r5,r14,-2
LD r3,r5,0
SUB r2,r2,r3
CALL @ty_func_set_params
ADDI r5,r14,-1
LD r2,r5,0
CMP r2,r0
JMP[EQ] @pfat_no_cflag
LD r1,r0,#W_FP_TMP
MOVI r2,1
CALL @ty_func_set_const
ST r1,r0,#W_FP_TMP
pfat_no_cflag:
ADDI r5,r14,-6
LD r1,r5,0
CMP r1,r0
JMP[EQ] @pfat_plain_base
ADDI r5,r14,-5
LD r1,r5,0
LD r2,r0,#W_FP_TMP
CALL @ty_mfunc
ST r1,r0,#W_FP_TMP
JMP @pfat_wrap
pfat_plain_base:
LD r1,r0,#W_FP_TMP
CALL @ty_ptr
ST r1,r0,#W_FP_TMP
pfat_wrap:
ADDI r5,r14,-4
LD r2,r5,0
MOVI r3,1
CMP r2,r3
JMP[LE] @pfat_wrap_done
ADDI r2,r2,-1
ADDI r5,r14,-4
ST r2,r5,0
LD r1,r0,#W_FP_TCMASK
MOVI r2,1
BOOL.8 r1,r1,r2
LD r3,r0,#W_FP_TCMASK
SHR r3,r3,1
ST r3,r0,#W_FP_TCMASK
CMP r1,r0
JMP[NE] @pfat_wrap_const
LD r1,r0,#W_FP_TMP
CALL @ty_ptr
JMP @pfat_wrap_store
pfat_wrap_const:
LD r1,r0,#W_FP_TMP
CALL @ty_ptr_const
pfat_wrap_store:
ST r1,r0,#W_FP_TMP
JMP @pfat_wrap
pfat_wrap_done:
ADDI r5,r14,-3
LD r2,r5,0
CMP r2,r0
JMP[EQ] @pfat_ref_done
LD r1,r0,#W_FP_TMP
MOVI r3,2
CMP r2,r3
JMP[EQ] @pfat_rref
CALL @ty_ref
JMP @pfat_ref_store
pfat_rref:
CALL @ty_rref
pfat_ref_store:
ST r1,r0,#W_FP_TMP
pfat_ref_done:
LD r1,r0,#W_FP_TMP
ADDI r14,r14,-7
SUB r14,r14,r13
LD r15,r14,0
RET

; p_cast_type: parse a type-id for casts, including nested function-pointer
; and member-function-pointer declarators.  Returns r1 = type id.
p_cast_type:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_typespec
ST r1,r0,#W_CT_RET
CALL @p_at_funcptr_decl
CMP r1,r0
JMP[EQ] @pct_plain
LD r1,r0,#W_CT_RET
CALL @p_funcptr_type
JMP @pct_done
pct_plain:
LD r1,r0,#W_CT_RET
CALL @p_ptr_suffix
CALL @p_array_suffix
pct_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_funcptr_decl: r1=return type, r2=global flag (1=global)
; Parses ( * name ) ( params ) and allocates a 4-byte pointer variable.
p_funcptr_decl:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_OUTER
ST r0,r0,#W_FPDEF
ST r1,r0,#W_FPRET
ST r2,r0,#W_FPGLOBAL
ST r0,r0,#W_MF_FLAG
ST r0,r0,#W_MF_CLS
ST r0,r0,#W_FP_STARS
ST r0,r0,#W_FP_REF
ST r0,r0,#W_FP_OBJ_CONST
ST r0,r0,#W_FP_DECMASK
MOVI r1,1
ST r1,r0,#W_FP_DECBIT
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
; member function pointer declarator (Class::*name)
CALL @p_memptr_pending
CMP r1,r0
JMP[EQ] @pfpd_plain_ptr
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pfpd_mp_tyok
MOVI r1,23
CALL @p_err
pfpd_mp_tyok:
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_MF_CLS
MOVI r1,1
ST r1,r0,#W_MF_FLAG
CALL @p_adv
MOVI r1,#P_COLONCOLON
MOVI r2,24
CALL @p_expect_p
MOVI r1,#P_STAR
MOVI r2,36
CALL @p_expect_p
JMP @pfpd_first_star
pfpd_plain_ptr:
MOVI r1,#P_STAR
MOVI r2,36
CALL @p_expect_p
pfpd_first_star:
MOVI r1,1
ST r1,r0,#W_FP_STARS
CALL @p_fp_ptr_quals
ST r1,r0,#W_FP_OBJ_CONST
CMP r1,r0
JMP[EQ] @pfpd_fs_nobit
LD r2,r0,#W_FP_DECMASK
LD r3,r0,#W_FP_DECBIT
ADD r2,r2,r3
ST r2,r0,#W_FP_DECMASK
pfpd_fs_nobit:
LD r2,r0,#W_FP_DECBIT
ADD r2,r2,r2
ST r2,r0,#W_FP_DECBIT
pfpd_stars:
MOVI r1,#P_STAR
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pfpd_chk_ref
CALL @p_adv
LD r1,r0,#W_FP_STARS
ADDI r1,r1,1
ST r1,r0,#W_FP_STARS
CALL @p_fp_ptr_quals
ST r1,r0,#W_FP_OBJ_CONST
CMP r1,r0
JMP[EQ] @pfpd_star_nobit
LD r2,r0,#W_FP_DECMASK
LD r3,r0,#W_FP_DECBIT
ADD r2,r2,r3
ST r2,r0,#W_FP_DECMASK
pfpd_star_nobit:
LD r2,r0,#W_FP_DECBIT
ADD r2,r2,r2
ST r2,r0,#W_FP_DECBIT
JMP @pfpd_stars
pfpd_chk_ref:
MOVI r1,#P_LAND
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pfpd_chk_amp
MOVI r1,2
ST r1,r0,#W_FP_REF
CALL @p_adv
JMP @pfpd_name
pfpd_chk_amp:
MOVI r1,#P_AMP
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pfpd_name
MOVI r1,1
ST r1,r0,#W_FP_REF
CALL @p_adv
pfpd_name:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pfpd_nm
MOVI r1,23
CALL @p_err
pfpd_nm:
LD r1,r0,#W_FPGLOBAL
MOVI r2,2
CMP r1,r2
JMP[EQ] @pfpd_typedef
CMP r1,r0
JMP[EQ] @pfpd_local
MOVI r1,#SK_GLOBAL
CALL @sym_get_cur
JMP @pfpd_sym
pfpd_local:
MOVI r1,#SK_LOCAL
CALL @sym_new_cur
JMP @pfpd_sym
pfpd_typedef:
MOVI r1,#SK_TYPE
CALL @sym_get_cur
pfpd_sym:
ST r1,r0,#W_FPSYM
CALL @p_adv
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pfpd_outer
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
pfpd_second:
CALL @p_funcptr_param_list
ST r1,r0,#W_FPNP
LD r3,r0,#W_FPNP
LD r2,r0,#W_FPTYPEP
SUB r2,r2,r3
ST r2,r0,#W_FPSTART
ST r0,r0,#W_FP_CONST
LD r1,r0,#W_MF_FLAG
CMP r1,r0
JMP[EQ] @pfpd_after_const
MOVI r1,#KW_CONST
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pfpd_after_const
MOVI r1,1
ST r1,r0,#W_FP_CONST
CALL @p_adv
pfpd_after_const:
LD r1,r0,#W_FPRET
LD r2,r0,#W_FPNP
CALL @ty_func
ST r1,r0,#W_TY_TMP
LD r2,r0,#W_FPSTART
LD r3,r0,#W_FPNP
CALL @ty_func_set_params
LD r1,r0,#W_FP_CONST
CMP r1,r0
JMP[EQ] @pfpd_no_const
LD r1,r0,#W_TY_TMP
MOVI r2,1
CALL @ty_func_set_const
ST r1,r0,#W_TY_TMP
pfpd_no_const:
LD r1,r0,#W_MF_FLAG
CMP r1,r0
JMP[EQ] @pfpd_make_ptr
LD r1,r0,#W_MF_CLS
LD r2,r0,#W_TY_TMP
CALL @ty_mfunc
ST r1,r0,#W_FPTR_TYPE
JMP @pfpd_wrap
pfpd_make_ptr:
LD r1,r0,#W_TY_TMP
CALL @ty_ptr
ST r1,r0,#W_FPTR_TYPE
pfpd_wrap:
LD r2,r0,#W_FP_STARS
MOVI r3,1
CMP r2,r3
JMP[LE] @pfpd_wrap_done
ADDI r2,r2,-1
ST r2,r0,#W_FP_STARS
LD r1,r0,#W_FP_DECMASK
MOVI r2,1
BOOL.8 r1,r1,r2
LD r3,r0,#W_FP_DECMASK
SHR r3,r3,1
ST r3,r0,#W_FP_DECMASK
CMP r1,r0
JMP[NE] @pfpd_wrap_const
LD r1,r0,#W_FPTR_TYPE
CALL @ty_ptr
JMP @pfpd_wrap_store
pfpd_wrap_const:
LD r1,r0,#W_FPTR_TYPE
CALL @ty_ptr_const
pfpd_wrap_store:
ST r1,r0,#W_FPTR_TYPE
JMP @pfpd_wrap
pfpd_wrap_done:
LD r2,r0,#W_FP_REF
CMP r2,r0
JMP[EQ] @pfpd_type_done
LD r1,r0,#W_FPTR_TYPE
MOVI r3,2
CMP r2,r3
JMP[EQ] @pfpd_ref_rref
CALL @ty_ref
JMP @pfpd_ref_store
pfpd_ref_rref:
CALL @ty_rref
pfpd_ref_store:
ST r1,r0,#W_FPTR_TYPE
pfpd_type_done:
LD r1,r0,#W_OUTER
CMP r1,r0
JMP[NE] @pfpd_outer_final
LD r1,r0,#W_FPTR_TYPE
CALL @ty_size
ST r1,r0,#W_FPSZ
LD r1,r0,#W_FPTR_TYPE
CALL @ty_align
ST r1,r0,#W_FPAL
LD r1,r0,#W_FPSYM
CALL @sym_entry
LD r2,r0,#W_FPTR_TYPE
ST r2,r1,#SY_TYPE
LD r2,r0,#W_FPSZ
ST r2,r1,#SY_SIZE
ST r0,r1,#SY_CLS
LD r1,r0,#W_FPGLOBAL
MOVI r2,2
CMP r1,r2
JMP[EQ] @pfpd_setaux
CMP r1,r0
JMP[EQ] @pfpd_alloc_l
LD r1,r0,#W_GLOBP
LD r2,r0,#W_FPAL
CALL @px_align_up
ST r1,r0,#W_TY_BASE
LD r2,r0,#W_FPSZ
ADD r2,r1,r2
ST r2,r0,#W_GLOBP
JMP @pfpd_setaux
pfpd_alloc_l:
LD r1,r0,#W_LOCALB
LD r2,r0,#W_FPAL
CALL @px_align_up
ST r1,r0,#W_TY_BASE
LD r2,r0,#W_FPSZ
ADD r2,r1,r2
ST r2,r0,#W_LOCALB
pfpd_setaux:
LD r1,r0,#W_FPGLOBAL
MOVI r2,2
CMP r1,r2
JMP[EQ] @pfpd_td_mark
LD r1,r0,#W_FPSYM
CALL @sym_entry
LD r2,r0,#W_TY_BASE
ST r2,r1,#SY_AUX
LD r2,r0,#W_FP_OBJ_CONST
CMP r2,r0
JMP[EQ] @pfpd_ret
LD r2,r1,#SY_USED
LA r3,0x80000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
JMP @pfpd_ret
pfpd_td_mark:
LD r2,r0,#W_FP_OBJ_CONST
CMP r2,r0
JMP[EQ] @pfpd_ret
LD r1,r0,#W_FPSYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x80000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
pfpd_ret:
LD r1,r0,#W_FPTR_TYPE
SUB r14,r14,r13
LD r15,r14,0
RET

pfpd_outer:
MOVI r1,1
ST r1,r0,#W_OUTER
LD r1,r0,#W_FPSYM
ST r1,r0,#W_FUNCSYM
ST r0,r0,#W_SCOPEID
MOVI r1,1
ST r1,r0,#W_NEXTSCOPE
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,208
ST r1,r0,#W_LOCALB
ST r0,r0,#W_TG_N
LD r1,r0,#W_PARAMP
ST r1,r0,#W_FUNCARG
ST r0,r0,#W_FPNP
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @fpof_params_done
MOVI r1,#KW_VOID
CALL @p_at_k
CMP r1,r0
JMP[NE] @fpof_voidchk
JMP @fpof_param_l
fpof_voidchk:
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @fpof_param_l
LD r1,r0,#W_TKB+1
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[NE] @fpof_param_l
CALL @p_adv
JMP @fpof_params_done
fpof_param_l:
CALL @p_typespec
ST r1,r0,#W_TY_ID
CALL @p_at_funcptr_decl
CMP r1,r0
JMP[EQ] @fpof_plain
LD r1,r0,#W_TY_ID
MOVI r2,0
CALL @p_funcptr_decl
LD r2,r0,#W_FUNCARG
LD r3,r0,#W_FPNP
ADD r3,r3,r3
ADD r2,r2,r3
LD r3,r0,#W_TY_BASE
ST r3,r2,0
LD r3,r0,#W_FPTR_TYPE
ST r3,r2,1
ADDI r2,r2,2
ST r2,r0,#W_PARAMP
LD r3,r0,#W_FPNP
ADD r3,r3,r13
ST r3,r0,#W_FPNP
JMP @fpof_param_next
fpof_plain:
LD r1,r0,#W_TY_ID
CALL @p_ptr_suffix
ST r1,r0,#W_TY_ID
LD r2,r0,#W_TCONST
ST r2,r0,#W_DECL_CONST
CALL @px_decl_mark
MOVI r2,0
ST r2,r0,#W_TY_BASE
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @fpof_no_name
MOVI r1,#SK_LOCAL
CALL @sym_new_cur
CALL @px_const_sym
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TY_ID
CALL @p_array_suffix
ST r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @fpof_alloc
LD r1,r0,#W_TY_ID
CALL @ty_base
CALL @ty_ptr
ST r1,r0,#W_TY_ID
fpof_alloc:
LD r1,r0,#W_TY_ID
CALL @ty_size
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_TY_ID
CALL @ty_align
ST r1,r0,#W_TY_COUNT
LD r1,r0,#W_LOCALB
LD r2,r0,#W_TY_COUNT
CALL @px_align_up
ST r1,r0,#W_TY_BASE
LD r2,r0,#W_TY_TMP
ADD r2,r1,r2
ST r2,r0,#W_LOCALB
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_TY_BASE
ST r2,r1,#SY_AUX
ST r0,r1,#SY_CLS
LD r2,r0,#W_TY_ID
ST r2,r1,#SY_TYPE
LD r2,r0,#W_TY_TMP
ST r2,r1,#SY_SIZE
ADDI r14,r14,-1
fpof_no_name:
LD r2,r0,#W_FUNCARG
LD r3,r0,#W_FPNP
ADD r3,r3,r3
ADD r2,r2,r3
LD r3,r0,#W_TY_BASE
ST r3,r2,0
LD r3,r0,#W_TY_ID
ST r3,r2,1
ADDI r2,r2,2
ST r2,r0,#W_PARAMP
LD r3,r0,#W_FPNP
ADD r3,r3,r13
ST r3,r0,#W_FPNP
fpof_param_next:
ST r0,r0,#W_MARK_CONST
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @fpof_param_l
fpof_params_done:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
LD r1,r0,#W_FPNP
ST r1,r0,#W_FPNP1
JMP @pfpd_second

pfpd_outer_final:
LD r1,r0,#W_FPSYM
CALL @sym_entry
MOVI r3,#SK_FUNC
ST r3,r1,#SY_KIND
LD r3,r0,#W_FPTR_TYPE
ST r3,r1,#SY_TYPE
LD r3,r0,#W_FPNP1
ST r3,r1,#SY_NP
LD r3,r0,#W_FUNCARG
ST r3,r1,#SY_ARG
ST r0,r1,#SY_ENTRY
ST r0,r1,#SY_SIZE
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pfpd_outer_body
JMP @pfpd_ret
pfpd_outer_body:
MOVI r1,1
ST r1,r0,#W_FPDEF
LD r1,r0,#W_FPTR_TYPE
ST r1,r0,#W_FUNCRET
LD r1,r0,#W_FPNP1
ST r1,r0,#W_FUNCNP
LD r1,r0,#W_FPSYM
ST r1,r0,#W_FUNCSYM
ST r1,r14,0
ADD r14,r14,r13
JMP @pfu_body

; p_funcptr_init: optional '= expr' initializer for the function pointer
; declared by p_funcptr_decl (W_FPSYM/W_FPGLOBAL). Emits the store.
p_funcptr_init:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,#P_ASSIGN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pfpi_d
CALL @p_adv
LD r1,r0,#W_FPGLOBAL
MOVI r2,2
CMP r1,r2
JMP[EQ] @pfpi_d
LD r1,r0,#W_FPTR_TYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pfpi_norm
LD r1,r0,#W_FPSYM
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r1,r0,#W_FPGLOBAL
CMP r1,r0
JMP[NE] @pfpi_ref_g
MOVI r1,0
JMP @pfpi_ref_addr
pfpi_ref_g:
MOVI r1,1
pfpi_ref_addr:
LD r3,r0,#W_FPTR_TYPE
CALL @p_decl_store_addr
LD r1,r0,#W_FPTR_TYPE
ST r1,r0,#W_TY_ID
CALL @p_ref_init_value
JMP @pfpi_d
pfpi_norm:
LD r1,r0,#W_FPSYM
CALL @sym_entry
LD r1,r1,#SY_AUX
LD r2,r0,#W_FPGLOBAL
CMP r2,r0
JMP[NE] @pfpi_g
CALL @px_addr_l
JMP @pfpi_val
pfpi_g:
CALL @px_addr_g
pfpi_val:
LD r1,r0,#W_FPTR_TYPE
CALL @expect_set
CALL @p_assign
CALL @expect_leave
CALL @p_emit_rv
LD r1,r0,#W_FPTR_TYPE
CALL @px_cast_stack
LD r1,r0,#W_FPTR_TYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
pfpi_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_set_call_result: W_ETYPE holds the call's return type. Struct/union
; results leave a byte address on the eval stack and are lvalues.
p_set_call_result:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_LCONST
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pscr_agg
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pscr_agg
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pscr_ref
ST r0,r0,#W_LVAL
MOVI r1,1
ST r1,r0,#W_RVAL
JMP @pscr_d
pscr_ref:
LD r1,r0,#W_ETYPE
ST r1,r0,#W_PSCR_REF
CALL @ty_base
ST r1,r0,#W_LTYPE
; propagate referent constness from the reference return type
LD r1,r0,#W_PSCR_REF
CALL @ty_sign
MOVI r2,2
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[EQ] @pscr_ref_nc
MOVI r1,1
ST r1,r0,#W_LCONST
pscr_ref_nc:
; rvalue-reference returns expose an xvalue-ref type; lvalue refs expose base
LD r1,r0,#W_PSCR_REF
CALL @ty_is_rref
ST r1,r0,#W_RVAL
CMP r1,r0
JMP[EQ] @pscr_ref_lval
LD r1,r0,#W_PSCR_REF
JMP @pscr_ref_set
pscr_ref_lval:
LD r1,r0,#W_LTYPE
pscr_ref_set:
ST r1,r0,#W_ETYPE
MOVI r1,2
ST r1,r0,#W_LVAL
JMP @pscr_d
pscr_agg:
LD r1,r0,#W_ETYPE
CALL @temp_register_runtime
LD r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,1
ST r1,r0,#W_LVAL
ST r1,r0,#W_RVAL
pscr_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; tok_is_str: r1=current token text, r2=packed string -> 1/0
tok_is_str:
LA r1,#W_TKA+#TK_TEXT
SHL r1,r1,2
SHL r2,r2,2
tis_l:
LDB r3,r1,0
LDB r4,r2,0
CMP r3,r4
JMP[NE] @tis_n
CMP r3,r0
JMP[EQ] @tis_y
ADD r1,r1,r13
ADD r2,r2,r13
JMP @tis_l
tis_y:
MOVI r1,1
RET
tis_n:
MOVI r1,0
RET

; local declarations
p_decl:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_ALIGNAS
CALL @p_typespec
ST r1,r0,#W_TY_RET
ST r0,r0,#W_MARK_CONST
LD r2,r0,#W_TCONST
ST r2,r0,#W_DECL_CONST
CALL @p_at_funcptr_decl
CMP r1,r0
JMP[EQ] @pd_one
LD r1,r0,#W_TY_RET
MOVI r2,0
LD r3,r0,#W_SCLASS
MOVI r4,3
CMP r3,r4
JMP[NE] @pd_fp_go
MOVI r2,2
pd_fp_go:
CALL @p_funcptr_decl
CALL @p_funcptr_init
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
SUB r14,r14,r13
LD r15,r14,0
RET
pd_one:
; "(*name)[" is a pointer-to-array declarator, not a function pointer
MOVI r1,#P_LPAREN
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pd_one_plain
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pd_one_plain
LD r1,r0,#W_TKB+1
MOVI r2,#P_STAR
CMP r1,r2
JMP[EQ] @pd_paren_ptr
pd_one_plain:
LD r1,r0,#W_TY_RET
CALL @p_ptr_suffix
ST r1,r0,#W_TY_ID
CALL @px_decl_mark
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pd_ident
MOVI r1,23
CALL @p_err
pd_ident:
; block-scope function prototype: name followed by '('
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pd_not_proto
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pd_not_proto
; a class type with a constructor makes name(args) an object declaration
LD r1,r0,#W_TY_ID
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pd_func_proto
MOVI r1,1
ST r1,r0,#W_CTORARG
pd_not_proto:
LD r1,r0,#W_SCLASS
MOVI r2,3
CMP r1,r2
JMP[EQ] @pd_typedef
MOVI r1,#SK_LOCAL
CALL @sym_new_cur
CALL @px_const_sym
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TY_ID
CALL @p_array_suffix
ST r1,r0,#W_TY_ID
pd_after_suffix:
CALL @p_infer_str_array
ST r1,r0,#W_TY_ID
CALL @p_arr_pre
ST r1,r0,#W_TY_BASE
CALL @ty_size
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_TY_ID
CALL @ty_align
ST r1,r0,#W_TY_COUNT
LD r2,r0,#W_ALIGNAS
CMP r2,r1
JMP[LE] @pd_al_ok
ST r2,r0,#W_TY_COUNT
pd_al_ok:
; allocate
LD r1,r0,#W_SCLASS
MOVI r2,2
CMP r1,r2
JMP[EQ] @pd_extern
MOVI r2,1
CMP r1,r2
JMP[EQ] @pd_static
; auto local
LD r1,r0,#W_LOCALB
LD r2,r0,#W_TY_COUNT
CALL @px_align_up
ST r1,r0,#W_TY_BASE
LD r2,r0,#W_TY_TMP
ADD r2,r1,r2
ST r2,r0,#W_LOCALB
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_TY_BASE
ST r2,r1,#SY_AUX
ST r0,r1,#SY_CLS
JMP @pd_allocd
pd_static:
LD r1,r0,#W_GLOBP
LD r2,r0,#W_TY_COUNT
CALL @px_align_up
ST r1,r0,#W_TY_BASE
LD r2,r0,#W_TY_TMP
ADD r2,r1,r2
LA r3,#C_GLOBEND
CMP r2,r3
JMP[LT] @pd_sroom
MOVI r1,71
CALL @p_err
pd_sroom:
ST r2,r0,#W_GLOBP
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_TY_BASE
ST r2,r1,#SY_AUX
MOVI r2,1
ST r2,r1,#SY_CLS
JMP @pd_allocd
pd_extern:
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
ST r0,r1,#SY_AUX
MOVI r2,2
ST r2,r1,#SY_CLS
pd_allocd:
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_TY_ID
ST r2,r1,#SY_TYPE
LD r2,r0,#W_TY_TMP
ST r2,r1,#SY_SIZE
; constructor call syntax: name(args)
LD r1,r0,#W_CTORARG
CMP r1,r0
JMP[EQ] @pd_ctor_done
ST r0,r0,#W_CTORARG
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
ST r2,r0,#W_CTOR_OFF
LD r2,r1,#SY_TYPE
ST r2,r0,#W_CTOR_TY
LD r2,r1,#SY_CLS
MOVI r3,1
CMP r2,r3
JMP[EQ] @pd_ctor_static
LD r1,r0,#W_CTOR_OFF
CALL @emit_this_off
CALL @p_ctor_args_emit
JMP @pd_afterinit
pd_ctor_static:
; local static object with ctor args: guard, zero once, construct globally
CALL @guard_alloc
ST r1,r0,#W_GCTOR_GUARD
LD r1,r0,#W_GCTOR_GUARD
CALL @px_addr_g
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_JNZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_GARR_L1
LD r1,r0,#W_CTOR_TY
CALL @ty_size
ST r1,r0,#W_GARR_Z
MOVI r1,1
LD r2,r0,#W_CTOR_OFF
LD r3,r0,#W_GARR_Z
CALL @p_zero_range
LD r1,r0,#W_CTOR_OFF
CALL @px_addr_g
MOVI r1,0
CALL @art_push_imm
CALL @p_ctor_args_emit
LD r1,r0,#W_GCTOR_GUARD
CALL @px_addr_g
MOVI r1,1
CALL @art_push_imm
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
CALL @ir_here
ST r1,r0,#W_GARR_L2
LD r1,r0,#W_GARR_L1
LD r2,r0,#W_GARR_L2
CALL @ir_patch
LD r1,r0,#W_CTOR_OFF
LD r2,r0,#W_CTOR_TY
LD r3,r0,#W_GCTOR_GUARD
CALL @gobj_reg_for_type
JMP @pd_afterinit
pd_ctor_done:
; direct-list-initialization: name{...}
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pd_not_direct_brace
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @pd_not_direct_brace
CALL @pd_direct_brace
JMP @pd_afterinit
pd_not_direct_brace:
; initializer
MOVI r1,#P_ASSIGN
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pd_noinit
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pd_not_str
LD r1,r0,#W_TY_ID
CALL @ty_base
CALL @ty_size
MOVI r2,1
CMP r1,r2
JMP[NE] @pd_not_str
LD r1,r0,#W_TKA
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @pd_not_str
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_TYPE
MOVI r1,0
CALL @p_str_init
JMP @pd_afterinit
pd_not_str:
LD r1,r0,#W_TKA
MOVI r2,#K_WSTRING
CMP r1,r2
JMP[NE] @pd_not_wstr
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pd_not_wstr
LD r1,r0,#W_TY_ID
CALL @ty_base
CALL @ty_size
MOVI r2,4
CMP r1,r2
JMP[NE] @pd_not_wstr
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_TYPE
MOVI r1,0
CALL @p_wstr_init
JMP @pd_afterinit
pd_not_wstr:
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pd_struct_init
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pd_struct_init
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pd_scalar_eq_brace_chk
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pd_scalar_init
JMP @pd_array_eq_brace
pd_scalar_eq_brace_chk:
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pd_scalar_init
CALL @pd_direct_brace
JMP @pd_afterinit
pd_array_eq_brace:
; zero the array then fill the brace list
LD r1,r0,#W_SCLASS
MOVI r2,1
CMP r1,r2
JMP[EQ] @pd_arr_static
ST r0,r0,#W_TY_SIGN
JMP @pd_arr_zero
pd_arr_static:
MOVI r1,1
ST r1,r0,#W_TY_SIGN
pd_arr_zero:
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_SIZE
LD r1,r0,#W_TY_SIGN
CALL @p_zero_range
CALL @p_adv
; brace elision for arrays of flat aggregates
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_EL_ELEM
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_AUX
ST r1,r0,#W_EL_BASE
LD r1,r0,#W_EL_ELEM
CALL @ty_base
ST r1,r0,#W_EL_OFF
LD r1,r0,#W_EL_OFF
CALL @p_flat_agg
CMP r1,r0
JMP[EQ] @pd_ai_normal
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pd_ai_normal
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[NE] @pd_ai_normal
LD r1,r0,#W_EL_ELEM
CALL @ty_count
ADD r2,r1,r0
LD r1,r0,#W_EL_OFF
LD r3,r0,#W_EL_BASE
MOVI r4,0
CALL @p_elide_elems
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
JMP @pd_afterinit
pd_ai_normal:
MOVI r1,0
ST r1,r14,0
ADD r14,r14,r13
pd_ai_l:
ST r0,r0,#W_ARRMAX
ST r0,r0,#W_DESOFF
LA r1,0xFFFFFFFF
ST r1,r0,#W_DESTYPE
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[NE] @pd_ai_desig
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pd_ai_done
JMP @pd_ai_elem
pd_ai_desig:
CALL @p_adv
CALL @p_cexpr
ST r1,r0,#W_DESIDX
MOVI r1,#P_RBRACK
MOVI r2,33
CALL @p_expect_p
MOVI r1,#P_DOT
CALL @p_at_p
CMP r1,r0
JMP[NE] @pd_ai_member
JMP @pd_ai_setidx
pd_ai_member:
CALL @p_adv
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
CALL @ty_base
CALL @p_member_lookup
ST r1,r0,#W_DESOFF
ST r2,r0,#W_DESTYPE
pd_ai_setidx:
MOVI r1,#P_ASSIGN
MOVI r2,21
CALL @p_expect_p
ADDI r3,r14,-1
LD r4,r0,#W_DESIDX
ST r4,r3,0
pd_ai_elem:
; element type and size from the array symbol
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
CALL @ty_base
ST r1,r0,#W_TY_RET
LD r1,r0,#W_TY_RET
CALL @ty_size
ST r1,r0,#W_ELEMSZ
LD r1,r0,#W_DESTYPE
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[EQ] @pd_ai_tyok
ST r1,r0,#W_TY_RET
pd_ai_tyok:
LD r1,r0,#W_ELEMSZ
ADDI r3,r14,-1
LD r4,r3,0
MUL r4,r4,r1
LD r1,r0,#W_DESOFF
ADD r4,r4,r1
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
ADD r2,r2,r4
LD r1,r0,#W_SCLASS
MOVI r3,1
CMP r1,r3
JMP[EQ] @pd_ai_g
MOVI r1,0
CALL @p_decl_store_addr
JMP @pd_ai_val
pd_ai_g:
MOVI r1,1
CALL @p_decl_store_addr
pd_ai_val:
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pd_ai_plain
LD r1,r0,#W_TY_RET
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @pd_ai_nested
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pd_ai_nested
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pd_ai_nested
JMP @pd_ai_plain
pd_ai_nested:
LD r1,r0,#W_TY_RET
CALL @p_init_braced
JMP @pd_ai_next
pd_ai_plain:
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
CALL @ty_base
ST r1,r0,#W_TY_RET
LD r1,r0,#W_DESTYPE
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[EQ] @pd_ai_pv
ST r1,r0,#W_TY_RET
pd_ai_pv:
LD r1,r0,#W_TY_RET
CALL @p_init_value
pd_ai_next:
ADDI r3,r14,-1
LD r4,r3,0
ADD r4,r4,r13
LD r5,r0,#W_ARRMAX
CMPS r4,r5
JMP[LE] @pd_ai_mx
ST r4,r0,#W_ARRMAX
pd_ai_mx:
ST r0,r0,#W_DESOFF
LA r1,0xFFFFFFFF
ST r1,r0,#W_DESTYPE
ADDI r3,r14,-1
LD r4,r3,0
ADD r4,r4,r13
ST r4,r3,0
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pd_ai_l
pd_ai_done:
ADDI r3,r14,-2
LD r1,r3,0
LD r2,r0,#W_ARRMAX
CALL @p_arr_fix
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
ADDI r14,r14,-1
JMP @pd_afterinit
; ref_bind_pair: after parsing an lvalue expression in W_LVAL/W_LTYPE,
; require a bindable lvalue (error 84 otherwise) and leave a pointer pair
; to the referent on the eval stack.
ref_bind_pair:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @rbp_ok
MOVI r1,84
CALL @p_err
rbp_ok:
MOVI r2,1
CMP r1,r2
JMP[NE] @rbp_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
rbp_pair:
SUB r14,r14,r13
LD r15,r14,0
RET

; deref_ref_lvalue: if W_LTYPE is TY_REF, load the referent pointer pair
; from the current slot lvalue (near W_LVAL=1 or far W_LVAL=2) and turn
; the expression into a far lvalue of the referenced base type.
deref_ref_lvalue:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @deref_ref_d
LD r1,r0,#W_LTYPE
CALL @ty_base
ST r1,r0,#W_DRL_BASE
CALL @ty_ptr
CALL @px_emit_load
LD r1,r0,#W_DRL_BASE
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LBIT
MOVI r1,2
ST r1,r0,#W_LVAL
deref_ref_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ref_arg_materialize: r1=target reference type; a non-lvalue source value is
; on top of the eval stack (W_ETYPE source, W_LVAL=0).  Materializes a
; temporary for reference-parameter binding: scalar/pointer/enum targets
; allocate frame/global hidden storage and store the converted value; class
; targets invoke try_conv_ctor for a conversion-constructor temporary (whose
; cleanup is registered with the full-expression temp list).  On success
; returns 1 with the temporary address as a one-word lvalue (W_LTYPE/W_ETYPE
; base type, W_LVAL=1); returns 0 if no temporary can be materialized.
ref_arg_materialize:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_RAM_TGT
CALL @ty_is_nonconst_lref
CMP r1,r0
JMP[NE] @ram_no
LD r1,r0,#W_RAM_TGT
CALL @ty_base
ST r1,r0,#W_RI_BASE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @ram_class
CALL @kind_is_arith
CMP r1,r0
JMP[NE] @ram_src_chk
LD r1,r0,#W_RI_BASE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @ram_no
ram_src_chk:
; class/union/array/reference source values are not materialized here
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @ram_no
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @ram_no
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @ram_no
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @ram_no
LD r1,r0,#W_ETYPE
ST r1,r0,#W_RI_SRC
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[EQ] @ram_ms_global
ST r0,r0,#W_RI_GMODE
LD r1,r0,#W_RI_BASE
CALL @ty_align
ST r1,r0,#W_RI_TMPOFF
LD r1,r0,#W_LOCALB
LD r2,r0,#W_RI_TMPOFF
CALL @px_align_up
ST r1,r0,#W_RI_TMPOFF
LD r1,r0,#W_RI_BASE
CALL @ty_size
LD r2,r0,#W_RI_TMPOFF
ADD r2,r1,r2
ST r2,r0,#W_LOCALB
JMP @ram_ms_alloc_done
ram_ms_global:
MOVI r1,1
ST r1,r0,#W_RI_GMODE
LD r1,r0,#W_RI_BASE
CALL @ty_align
ST r1,r0,#W_RI_TMPOFF
LD r1,r0,#W_GLOBP
LD r2,r0,#W_RI_TMPOFF
CALL @px_align_up
ST r1,r0,#W_RI_TMPOFF
LD r1,r0,#W_RI_BASE
CALL @ty_size
LD r2,r0,#W_RI_TMPOFF
ADD r2,r1,r2
LA r3,#C_GLOBEND
CMP r2,r3
JMP[LT] @ram_ms_groom
MOVI r1,71
CALL @p_err
ram_ms_groom:
ST r2,r0,#W_GLOBP
ram_ms_alloc_done:
LD r1,r0,#W_RI_SRC
CALL @op_stash_value
ST r1,r0,#W_RI_STASH
LD r1,r0,#W_RI_TMPOFF
LD r2,r0,#W_RI_GMODE
CMP r2,r0
JMP[NE] @ram_ms_dst_g
CALL @px_addr_l
JMP @ram_ms_dst_done
ram_ms_dst_g:
CALL @px_addr_g
ram_ms_dst_done:
LD r1,r0,#W_RI_SRC
LD r2,r0,#W_RI_STASH
CALL @op_reload_value
LD r1,r0,#W_RI_SRC
ST r1,r0,#W_ETYPE
LD r1,r0,#W_RI_BASE
CALL @px_cast_stack
LD r1,r0,#W_RI_BASE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
LD r1,r0,#W_RI_TMPOFF
LD r2,r0,#W_RI_GMODE
CMP r2,r0
JMP[NE] @ram_ms_src_g
CALL @px_addr_l
JMP @ram_ms_src_done
ram_ms_src_g:
CALL @px_addr_g
ram_ms_src_done:
LD r1,r0,#W_RI_BASE
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,1
ST r1,r0,#W_LVAL
ST r0,r0,#W_RVAL
MOVI r1,1
JMP @ram_d
ram_class:
LD r1,r0,#W_RI_BASE
LD r2,r0,#W_ETYPE
CALL @try_conv_ctor
CMP r1,r0
JMP[NE] @ram_d
ram_no:
MOVI r1,0
ram_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ref_arg_lvalue_convert: r1=target reference type.  When an lvalue argument
; (W_LVAL!=0) of scalar/pointer kind is bound to a reference parameter whose
; base differs from the source type, load the lvalue value and materialize a
; converted temporary through ref_arg_materialize.  Returns 1 when a temporary
; was produced (address lvalue on the stack), 0 when no conversion is
; needed/applicable, -1 when conversion was required but failed.
ref_arg_lvalue_convert:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_RLV_TGT
LD r2,r0,#W_LVAL
CMP r2,r0
JMP[EQ] @ralc_no
LD r1,r0,#W_RLV_TGT
CMP r1,r0
JMP[EQ] @ralc_no
; only scalar/pointer/class lvalue sources need conversion here; derived
; class references and conversion-operator matches keep existing paths
LD r1,r0,#W_LTYPE
CALL @ty_kind
CALL @kind_is_arith
CMP r1,r0
JMP[NE] @ralc_srcok
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @ralc_srcok
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @ralc_src_class
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @ralc_no
ralc_src_class:
; class source to class reference target: same/derived binds directly;
; otherwise try a conversion constructor to build a class temporary
LD r1,r0,#W_RLV_TGT
CALL @ty_base
ST r1,r0,#W_RLV_KBASE
LD r2,r0,#W_LTYPE
CMP r1,r2
JMP[EQ] @ralc_no
LD r1,r0,#W_LTYPE
LD r2,r0,#W_RLV_KBASE
CALL @class_derives_from
CMP r1,r0
JMP[NE] @ralc_no
LD r1,r0,#W_RLV_KBASE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @ralc_cls_ctor
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @ralc_no
ralc_cls_ctor:
LD r1,r0,#W_RLV_TGT
CALL @ty_is_nonconst_lref
CMP r1,r0
JMP[NE] @ralc_fail
LD r1,r0,#W_RLV_KBASE
LD r2,r0,#W_LTYPE
CALL @try_conv_ctor
CMP r1,r0
JMP[EQ] @ralc_fail
MOVI r1,1
JMP @ralc_d
ralc_srcok:
LD r1,r0,#W_RLV_TGT
CALL @ty_base
LD r2,r0,#W_LTYPE
CMP r1,r2
JMP[EQ] @ralc_no
; structurally matching function-pointer chain types need no conversion
CALL @ty_fp_chain_cmp
MOVI r2,1
CMP r1,r2
JMP[EQ] @ralc_no
LD r1,r0,#W_RLV_TGT
CALL @ty_base
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @ralc_do
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @ralc_chk_tptr
MOVI r2,#TY_BOOL
CMP r1,r2
JMP[EQ] @ralc_do
CALL @kind_is_arith
CMP r1,r0
JMP[EQ] @ralc_no
; arithmetic target: source must be arithmetic for a standard conversion
LD r1,r0,#W_LTYPE
CALL @ty_kind
CALL @kind_is_arith
CMP r1,r0
JMP[NE] @ralc_do
JMP @ralc_fail
ralc_chk_tptr:
; pointer target: source must also be a pointer
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @ralc_do
JMP @ralc_fail
ralc_do:
LD r1,r0,#W_RLV_TGT
CALL @ty_is_nonconst_lref
CMP r1,r0
JMP[NE] @ralc_fail
CALL @p_emit_rv
LD r1,r0,#W_RLV_TGT
CALL @ref_arg_materialize
CMP r1,r0
JMP[EQ] @ralc_fail
MOVI r1,1
JMP @ralc_d
ralc_fail:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
JMP @ralc_d
ralc_no:
MOVI r1,0
ralc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ref_ext_global_temp: r1=guard address (0 for unconditional global temp).
; If the newest pending temporary is a mode-1 global object or a mode-3
; runtime pointer slot, remove it from NCC_TEMPS and register its destructor
; in the global teardown list.
; frame slots: guard -4, slot -3, type -2, dtor -1
ref_ext_global_temp:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
LD r2,r0,#W_TMPN
CMP r2,r0
JMP[EQ] @regt_done
SUB r2,r2,r13
SHL r3,r2,2
ADD r3,r3,r2
ADD r3,r3,r2
LA r4,#NCC_TEMPS
ADD r4,r4,r3
LD r5,r4,0
MOVI r6,1
CMP r5,r6
JMP[EQ] @regt_mode1
MOVI r6,3
CMP r5,r6
JMP[NE] @regt_done
; mode-3 global pointer slot: record slot/type/dtor, register slot teardown
ST r2,r0,#W_TMPN
LD r1,r4,1
ADDI r3,r14,-3
ST r1,r3,0
LD r1,r4,2
ADDI r3,r14,-2
ST r1,r3,0
LD r1,r4,3
ADDI r3,r14,-1
ST r1,r3,0
; element size for the entry
ADDI r3,r14,-2
LD r1,r3,0
CALL @ty_size
ADD r5,r1,r0
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CMP r2,r0
MOVI r6,1
MOVI[EQ] r6,2
ADDI r3,r14,-4
LD r3,r3,0
MOVI r4,1
ADDI r7,r14,-2
LD r7,r7,0
CALL @gdst_register
JMP @regt_done
regt_mode1:
ST r2,r0,#W_TMPN
LD r1,r4,1
LD r2,r4,2
ADDI r3,r14,-4
LD r3,r3,0
CALL @gobj_reg_for_type
regt_done:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; p_ref_init_value: store the address of the initializer lvalue into a
; reference slot.  On entry the slot address is on the stack (from
; p_decl_store_addr) and W_TY_ID is the TY_REF type; the current token is
; the initializer expression after '='.  Consumes slot address + value.
p_ref_init_value:
ST r15,r14,0
ADD r14,r14,r13
; frame slots: saved pending-temp count -2, target reference type -1
LD r1,r0,#W_TMPN
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TY_ID
ST r1,r14,0
ADD r14,r14,r13
; static-local references initialize once under a guard and allocate class
; temporaries in global storage so their lifetime can extend to exit
ST r0,r0,#W_REF_STATIC
ST r0,r0,#W_REF_GUARD
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[EQ] @pri_static_ctx_done
LD r1,r0,#W_SCLASS
MOVI r2,1
CMP r1,r2
JMP[NE] @pri_static_ctx_done
MOVI r1,1
ST r1,r0,#W_REF_STATIC
CALL @guard_alloc
ST r1,r0,#W_REF_GUARD
CALL @px_addr_g
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_JNZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_REF_L1
pri_static_ctx_done:
CALL @p_assign
; resolve conversion-operator vs converting-constructor ambiguity
ADDI r3,r14,-1
LD r1,r3,0
LD r2,r0,#W_LTYPE
CALL @conv_path_guard
MOVI r2,2
CMP r1,r2
JMP[EQ] @pri_skip_op
; class source with a conversion operator returning the target reference
ADDI r3,r14,-1
LD r1,r3,0
LD r2,r0,#W_LTYPE
CALL @try_user_conv_op
pri_skip_op:
; lvalue scalar/pointer/class requiring conversion for the reference base
ADDI r3,r14,-1
LD r1,r3,0
CALL @ref_arg_lvalue_convert
CMPS r1,r0
JMP[GT] @pri_mat_done
JMP[LT] @pri_conv_err
; existing lvalue initializers must satisfy lvalue-reference binding rules
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @pri_need_temp
ADDI r3,r14,-1
LD r1,r3,0
CALL @ref_lvalue_bind_ok
CMP r1,r0
JMP[NE] @pri_mat_done
JMP @pri_conv_err
pri_need_temp:
; materializing a temporary requires a const-lvalue or rvalue reference
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_ref_temp_ok
CMP r1,r0
JMP[EQ] @pri_conv_err
; rvalue reference initializer: materialize a temporary for scalar values
; (frame/global storage) or for scalar-to-class conversion constructors
ADDI r3,r14,-1
LD r1,r3,0
CALL @ty_base
ST r1,r0,#W_RI_BASE
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pri_mat_done
LD r1,r0,#W_RI_BASE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pri_mat_scalar
; class reference bound to scalar conversion-constructor temporary
; (frame-local or static/global storage chosen by try_conv_ctor)
LD r1,r0,#W_RI_BASE
LD r2,r0,#W_ETYPE
CALL @try_conv_ctor
JMP @pri_mat_done
pri_mat_scalar:
; scalar/pointer/enum temporary: allocate hidden storage and store the
; converted initializer value, leaving its address as a temporary lvalue
LD r1,r0,#W_ETYPE
ST r1,r0,#W_RI_SRC
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[EQ] @pri_ms_global
LD r1,r0,#W_REF_STATIC
CMP r1,r0
JMP[NE] @pri_ms_global
LD r1,r0,#W_SCLASS
MOVI r2,1
CMP r1,r2
JMP[EQ] @pri_ms_global
ST r0,r0,#W_RI_GMODE
LD r1,r0,#W_RI_BASE
CALL @ty_align
ST r1,r0,#W_RI_TMPOFF
LD r1,r0,#W_LOCALB
LD r2,r0,#W_RI_TMPOFF
CALL @px_align_up
ST r1,r0,#W_RI_TMPOFF
LD r1,r0,#W_RI_BASE
CALL @ty_size
LD r2,r0,#W_RI_TMPOFF
ADD r2,r1,r2
ST r2,r0,#W_LOCALB
JMP @pri_ms_alloc_done
pri_ms_global:
MOVI r1,1
ST r1,r0,#W_RI_GMODE
LD r1,r0,#W_RI_BASE
CALL @ty_align
ST r1,r0,#W_RI_TMPOFF
LD r1,r0,#W_GLOBP
LD r2,r0,#W_RI_TMPOFF
CALL @px_align_up
ST r1,r0,#W_RI_TMPOFF
LD r1,r0,#W_RI_BASE
CALL @ty_size
LD r2,r0,#W_RI_TMPOFF
ADD r2,r1,r2
LA r3,#C_GLOBEND
CMP r2,r3
JMP[LT] @pri_ms_groom
MOVI r1,71
CALL @p_err
pri_ms_groom:
ST r2,r0,#W_GLOBP
pri_ms_alloc_done:
LD r1,r0,#W_RI_SRC
CALL @op_stash_value
ST r1,r0,#W_RI_STASH
LD r1,r0,#W_RI_TMPOFF
LD r2,r0,#W_RI_GMODE
CMP r2,r0
JMP[NE] @pri_ms_dst_g
CALL @px_addr_l
JMP @pri_ms_dst_done
pri_ms_dst_g:
CALL @px_addr_g
pri_ms_dst_done:
LD r1,r0,#W_RI_SRC
LD r2,r0,#W_RI_STASH
CALL @op_reload_value
LD r1,r0,#W_RI_SRC
ST r1,r0,#W_ETYPE
LD r1,r0,#W_RI_BASE
CALL @px_cast_stack
LD r1,r0,#W_RI_BASE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
LD r1,r0,#W_RI_TMPOFF
LD r2,r0,#W_RI_GMODE
CMP r2,r0
JMP[NE] @pri_ms_src_g
CALL @px_addr_l
JMP @pri_ms_src_done
pri_ms_src_g:
CALL @px_addr_g
pri_ms_src_done:
LD r1,r0,#W_RI_BASE
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
MOVI r1,1
ST r1,r0,#W_LVAL
ST r0,r0,#W_RVAL
pri_mat_done:
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_TY_ID
LD r2,r0,#W_LTYPE
CALL @base_conv_check
ADDI r3,r14,-1
LD r1,r3,0
LD r2,r0,#W_LTYPE
CALL @base_conv_offset
ST r1,r0,#W_RI_OFF
pri_lval_chk:
ADDI r14,r14,-1
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pri_ok
MOVI r1,84
CALL @p_err
pri_ok:
MOVI r2,1
CMP r1,r2
JMP[NE] @pri_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pri_pair:
LD r1,r0,#W_RI_OFF
CALL @emit_pair_add_offset
LD r1,r0,#W_TY_ID
CALL @ty_base
CALL @ty_ptr
ST r1,r0,#W_TY_ID
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
; lifetime extension: static/file-scope class temporaries register global
; destructors; local direct-block references move the last pending temp into
; NCC_XTEMPS with a scope cleanup sentinel.
LD r1,r0,#W_REF_STATIC
CMP r1,r0
JMP[EQ] @pri_ext_chk_global
LD r1,r0,#W_REF_GUARD
CALL @ref_ext_global_temp
; mark static initialization complete
LD r1,r0,#W_REF_GUARD
CALL @px_addr_g
MOVI r1,1
CALL @art_push_imm
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
; normal path skips the slot-address POP used by later calls
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_REF_L2
CALL @ir_here
ST r1,r0,#W_REF_SKIP
LD r1,r0,#W_REF_L1
LD r2,r0,#W_REF_SKIP
CALL @ir_patch
LA r1,#I_POP
CALL @ir_op
CALL @ir_here
ST r1,r0,#W_REF_DONE
LD r1,r0,#W_REF_L2
LD r2,r0,#W_REF_DONE
CALL @ir_patch
JMP @pri_ext_done
pri_ext_chk_global:
LD r1,r0,#W_FUNCSYM
CMP r1,r0
JMP[NE] @pri_ext_local
MOVI r1,0
CALL @ref_ext_global_temp
JMP @pri_ext_done
pri_ext_local:
LD r1,r0,#W_DECL_DIRECT
CMP r1,r0
JMP[EQ] @pri_ext_done
ADDI r3,r14,-1
LD r1,r3,0
LD r2,r0,#W_TMPN
CMPS r2,r1
JMP[LE] @pri_ext_done
; pop last temporary record (index = W_TMPN - 1)
SUB r2,r2,r13
ST r2,r0,#W_TMPN
; copy its 6-word record into NCC_XTEMPS[W_XT_N]
LD r1,r0,#W_XT_N
MOVI r3,#NCC_XTEMPSMAX
CMP r1,r3
JMP[LT] @pri_xt_room
MOVI r1,71
CALL @p_err
pri_xt_room:
SHL r3,r1,2
ADD r3,r3,r1
ADD r3,r3,r1
LA r4,#NCC_XTEMPS
ADD r4,r4,r3
SHL r3,r2,2
ADD r3,r3,r2
ADD r3,r3,r2
LA r5,#NCC_TEMPS
ADD r5,r5,r3
LD r6,r5,0
ST r6,r4,0
LD r6,r5,1
ST r6,r4,1
LD r6,r5,2
ST r6,r4,2
LD r6,r5,3
ST r6,r4,3
LD r6,r5,4
ST r6,r4,4
LD r6,r5,5
ST r6,r4,5
ADD r1,r1,r13
ST r1,r0,#W_XT_N
SUB r1,r1,r13
MOVI r2,0
MOVI r3,0
CALL @clean_append
pri_ext_done:
ST r0,r0,#W_REF_STATIC
ST r0,r0,#W_REF_GUARD
pri_noext:
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET
pri_conv_err:
MOVI r1,84
CALL @p_err
; pd_brace_ctor_common: list-initialize a class object by calling a
; constructor with the arguments inside the current '{...}'.
; uses W_BR_TY, W_BR_AUX, W_BR_STATIC; current token is '{'.
pd_brace_ctor_common:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_BR_TY
ST r1,r0,#W_CTOR_TY
LD r1,r0,#W_BR_AUX
ST r1,r0,#W_CTOR_OFF
LD r1,r0,#W_BR_STATIC
CMP r1,r0
JMP[NE] @pbc_static
; automatic local: this address pair on the eval stack
LD r1,r0,#W_CTOR_OFF
CALL @emit_this_off
MOVI r1,1
ST r1,r0,#W_CTOR_BRACE
CALL @p_ctor_args_emit
ST r0,r0,#W_CTOR_BRACE
JMP @pbc_d
pbc_static:
; static local: guard, zero once, construct with global this, register dtor
CALL @guard_alloc
ST r1,r0,#W_GCTOR_GUARD
LD r1,r0,#W_GCTOR_GUARD
CALL @px_addr_g
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_JNZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_GARR_L1
LD r1,r0,#W_CTOR_TY
CALL @ty_size
ST r1,r0,#W_GARR_Z
MOVI r1,1
LD r2,r0,#W_CTOR_OFF
LD r3,r0,#W_GARR_Z
CALL @p_zero_range
LD r1,r0,#W_CTOR_OFF
CALL @px_addr_g
MOVI r1,0
CALL @art_push_imm
MOVI r1,1
ST r1,r0,#W_CTOR_BRACE
CALL @p_ctor_args_emit
ST r0,r0,#W_CTOR_BRACE
LD r1,r0,#W_GCTOR_GUARD
CALL @px_addr_g
MOVI r1,1
CALL @art_push_imm
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
CALL @ir_here
ST r1,r0,#W_GARR_L2
LD r1,r0,#W_GARR_L1
LD r2,r0,#W_GARR_L2
CALL @ir_patch
LD r1,r0,#W_CTOR_OFF
LD r2,r0,#W_CTOR_TY
LD r3,r0,#W_GCTOR_GUARD
CALL @gobj_reg_for_type
pbc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; pde_brace_init: file-scope list-initialization; symbol pushed by caller
pde_brace_init:
ST r15,r14,0
ADD r14,r14,r13
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_TYPE
ST r2,r0,#W_BR_TY
LD r2,r1,#SY_AUX
ST r2,r0,#W_BR_AUX
LD r1,r0,#W_BR_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pdebi_not_struct
LD r1,r0,#W_BR_TY
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pdebi_ctor
JMP @pdebi_agg
pdebi_not_struct:
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pdebi_agg
JMP @pdebi_scalar
pdebi_ctor:
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r3,r1,#SY_SIZE
LD r2,r1,#SY_AUX
MOVI r1,1
CALL @p_zero_range
LD r1,r0,#W_BR_AUX
CALL @px_addr_g
MOVI r1,0
CALL @art_push_imm
LD r1,r0,#W_BR_TY
ST r1,r0,#W_CTOR_TY
LD r1,r0,#W_BR_AUX
ST r1,r0,#W_CTOR_OFF
MOVI r1,1
ST r1,r0,#W_CTOR_BRACE
CALL @p_ctor_args_emit
ST r0,r0,#W_CTOR_BRACE
LD r1,r0,#W_BR_AUX
LD r2,r0,#W_BR_TY
MOVI r3,0
CALL @gobj_reg_for_type
JMP @pdebi_d
pdebi_agg:
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r3,r1,#SY_SIZE
LD r2,r1,#SY_AUX
MOVI r1,1
CALL @p_zero_range
MOVI r1,1
LD r2,r0,#W_BR_AUX
LD r3,r0,#W_BR_TY
CALL @p_struct_init
JMP @pdebi_d
pdebi_scalar:
LD r1,r0,#W_BR_AUX
CALL @px_addr_g
MOVI r1,#P_LBRACE
MOVI r2,20
CALL @p_expect_p
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pdebi_sexpr
LD r1,r0,#W_TKA+1
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[NE] @pdebi_sexpr
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_BR_TY
CALL @ty_size
MOVI r2,4
CMP r1,r2
JMP[LE] @pdebi_sz1
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pdebi_sz1:
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
JMP @pdebi_sstore
pdebi_sexpr:
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
LD r1,r0,#W_BR_TY
CALL @px_cast_stack
pdebi_sstore:
LD r1,r0,#W_BR_TY
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
pdebi_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; pd_direct_brace: direct-list-initialization name{...} (current token '{')
pd_direct_brace:
ST r15,r14,0
ADD r14,r14,r13
; recover the symbol from the caller frame
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_TYPE
ST r2,r0,#W_BR_TY
LD r2,r1,#SY_AUX
ST r2,r0,#W_BR_AUX
LD r2,r1,#SY_CLS
MOVI r3,1
CMP r2,r3
JMP[NE] @pdb_not_static
MOVI r2,1
JMP @pdb_static_set
pdb_not_static:
MOVI r2,0
pdb_static_set:
ST r2,r0,#W_BR_STATIC
; type kind dispatch
LD r1,r0,#W_BR_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pdb_struct
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pdb_agg
JMP @pdb_scalar
pdb_struct:
; user constructor? then list-initialise by constructor call
LD r1,r0,#W_BR_TY
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pdb_ctor
pdb_agg:
LD r1,r0,#W_BR_STATIC
LD r2,r0,#W_BR_AUX
LD r3,r0,#W_BR_TY
CALL @p_struct_init
JMP @pdb_d
pdb_ctor:
CALL @pd_brace_ctor_common
JMP @pdb_d
pdb_scalar:
; scalar list-init: empty zero or a single expression
LD r1,r0,#W_BR_STATIC
LD r2,r0,#W_BR_AUX
CALL @p_decl_store_addr
MOVI r1,#P_LBRACE
MOVI r2,20
CALL @p_expect_p
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pdb_scalar_expr
LD r1,r0,#W_TKA+1
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[NE] @pdb_scalar_expr
; empty {} value-initialises to zero
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_BR_TY
CALL @ty_size
MOVI r2,4
CMP r1,r2
JMP[LE] @pdb_zero_one
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pdb_zero_one:
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
JMP @pdb_scalar_store
pdb_scalar_expr:
CALL @p_assign
CALL @p_emit_rv
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
LD r1,r0,#W_BR_TY
CALL @px_cast_stack
pdb_scalar_store:
LD r1,r0,#W_BR_TY
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
pdb_d:
SUB r14,r14,r13
LD r15,r14,0
RET

pd_scalar_init:
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_TYPE
ST r2,r0,#W_SI_AUX
ST r3,r0,#W_TY_ID
ST r3,r0,#W_DECLTYPE
LD r1,r0,#W_DECLTYPE
CALL @check_not_abstract
; local class copy initialization: trial-parse initializer first, then use
; a typed constructor lookup for same-class copy/move construction.
LD r1,r0,#W_DECLTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pd_si_nocopy
LA r1,#NCC_SISAVE
CALL @snap_save
LA r3,#NCC_SISAVE
LD r1,r0,#W_IRPC
ST r1,r3,149
LD r1,r0,#W_LOCALB
ST r1,r3,150
LD r1,r0,#W_GLOBP
ST r1,r3,151
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
ST r1,r0,#W_SI_TRIAL
LA r1,#NCC_SISAVE
CALL @snap_restore
LA r3,#NCC_SISAVE
LD r1,r3,149
ST r1,r0,#W_IRPC
LD r1,r3,150
ST r1,r0,#W_LOCALB
LD r1,r3,151
ST r1,r0,#W_GLOBP
; direct copy/move constructor only for target class or reference to target
LD r1,r0,#W_SI_TRIAL
LD r2,r0,#W_DECLTYPE
CMP r1,r2
JMP[EQ] @pd_si_ctor_lookup
LD r1,r0,#W_SI_TRIAL
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pd_si_nocopy
LD r1,r0,#W_SI_TRIAL
CALL @ty_base
LD r2,r0,#W_DECLTYPE
CMP r1,r2
JMP[NE] @pd_si_nocopy
pd_si_ctor_lookup:
LA r3,#NCC_SIARG
LD r1,r0,#W_SI_TRIAL
ST r1,r3,0
LD r1,r0,#W_DECLTYPE
MOVI r2,0
MOVI r3,1
LA r4,#NCC_SIARG
CALL @sym_ctor_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pd_si_nocopy
ST r1,r0,#W_SI_SYM
LD r1,r0,#W_SCLASS
MOVI r2,1
CMP r1,r2
JMP[EQ] @pd_si_cp_g
MOVI r1,0
ST r1,r0,#W_SI_MODE
LD r1,r0,#W_SI_AUX
CALL @px_addr_l
JMP @pd_si_cp_this
pd_si_cp_g:
MOVI r1,1
ST r1,r0,#W_SI_MODE
LD r1,r0,#W_SI_AUX
CALL @px_addr_g
pd_si_cp_this:
; complete this address pair and parse the source lvalue
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pd_si_cp_rhs
MOVI r1,65
CALL @p_err
pd_si_cp_rhs:
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @pd_si_cp_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pd_si_cp_pair:
LA r1,#I_CALL
LD r2,r0,#W_SI_SYM
MOVI r3,4
SHL r3,r3,16
BOOL.14 r2,r2,r3
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
JMP @pd_afterinit
pd_si_nocopy:
LD r1,r0,#W_SCLASS
MOVI r3,1
CMP r1,r3
JMP[EQ] @pd_si_g
MOVI r1,0
LD r2,r0,#W_SI_AUX
CALL @p_decl_store_addr
JMP @pd_si_val
pd_si_g:
MOVI r1,1
LD r2,r0,#W_SI_AUX
CALL @p_decl_store_addr
pd_si_val:
LD r1,r0,#W_DECLTYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pd_si_norm
LD r1,r0,#W_DECLTYPE
ST r1,r0,#W_TY_ID
CALL @p_ref_init_value
JMP @pd_afterinit
pd_si_norm:
LD r1,r0,#W_DECLTYPE
CALL @expect_set
CALL @p_assign
CALL @expect_leave
; conversion ctor with reference parameter from lvalue preserves mutation
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @pd_si_norm_rv
LD r1,r0,#W_DECLTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pd_si_norm_rv
LD r1,r0,#W_DECLTYPE
LD r2,r0,#W_LTYPE
CALL @try_conv_ctor_ref_lvalue
CMP r1,r0
JMP[NE] @pd_si_norm_done
pd_si_norm_rv:
CALL @p_emit_rv
LD r1,r0,#W_DECLTYPE
CALL @px_cast_stack
pd_si_norm_done:
; a class target must yield the target class or a derived class; a scalar
; or unrelated-class source with no conversion constructor is an error
LD r1,r0,#W_DECLTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pd_si_store
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pd_si_srcraw
LD r1,r0,#W_ETYPE
CALL @ty_base
JMP @pd_si_srcset
pd_si_srcraw:
LD r1,r0,#W_ETYPE
pd_si_srcset:
ST r1,r0,#W_RLV_KBASE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pd_si_chksrc
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @pd_si_badconv
pd_si_chksrc:
LD r1,r0,#W_RLV_KBASE
LD r2,r0,#W_DECLTYPE
CMP r1,r2
JMP[EQ] @pd_si_store
CALL @class_derives_from
CMP r1,r0
JMP[NE] @pd_si_store
pd_si_badconv:
MOVI r1,84
CALL @p_err
pd_si_store:
LD r1,r0,#W_DECLTYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @pd_afterinit
pd_noinit:
; default constructor for auto class locals
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_CLS
CMP r2,r0
JMP[NE] @pd_noinit_static
LD r2,r1,#SY_TYPE
ST r2,r0,#W_CTOR_TY
LD r2,r1,#SY_AUX
ST r2,r0,#W_CTOR_OFF
; reject abstract local objects and arrays of abstract classes
LD r1,r0,#W_CTOR_TY
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pdn_abs_scalar
LD r1,r0,#W_CTOR_TY
CALL @ty_base
CALL @check_not_abstract
JMP @pdn_abs_done
pdn_abs_scalar:
LD r1,r0,#W_CTOR_TY
CALL @check_not_abstract
pdn_abs_done:
; array of class type: default-construct each element (constant bound)
LD r1,r0,#W_CTOR_TY
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pd_noinit_scalar
LD r1,r0,#W_CTOR_TY
CALL @ty_count
ST r1,r0,#W_CLEAN_CNT
MOVI r2,256
CMP r1,r2
JMP[GT] @pd_noinit_ref
LD r1,r0,#W_CTOR_TY
CALL @ty_base
ST r1,r0,#W_CTOR_TY
LD r1,r0,#W_CTOR_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pd_noinit_ref
LD r1,r0,#W_CTOR_TY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pd_noinit_arr_def
ST r1,r0,#W_CTOR_SYM
LD r1,r0,#W_CTOR_TY
CALL @ty_size
ST r1,r0,#W_CLEAN_ESZ
LD r1,r0,#W_CTOR_OFF
ST r1,r0,#W_CLEAN_OFF
ST r0,r0,#W_CLEAN_J
pd_na_l:
LD r1,r0,#W_CLEAN_J
LD r2,r0,#W_CLEAN_CNT
CMP r1,r2
JMP[GE] @pd_noinit_ref
LD r2,r0,#W_CLEAN_ESZ
MUL r2,r1,r2
LD r3,r0,#W_CLEAN_OFF
ADD r2,r2,r3
ST r2,r0,#W_CTOR_OFF
ADD r1,r2,r0
CALL @emit_this_off
LD r2,r0,#W_CTOR_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
LD r1,r0,#W_CLEAN_J
ADD r1,r1,r13
ST r1,r0,#W_CLEAN_J
JMP @pd_na_l
pd_noinit_arr_def:
; class array without a default ctor: apply implicit member init per element
LD r1,r0,#W_CTOR_TY
ST r1,r0,#W_IMP_TY
LD r1,r0,#W_CTOR_OFF
ST r1,r0,#W_IMP_OFF
LD r1,r0,#W_IMP_TY
CALL @ty_has_implicit_init
CMP r1,r0
JMP[EQ] @pd_noinit_ref
LD r1,r0,#W_IMP_TY
CALL @ty_size
ST r1,r0,#W_CLEAN_ESZ
ST r0,r0,#W_CLEAN_J
pd_nad_l:
LD r1,r0,#W_CLEAN_J
LD r2,r0,#W_CLEAN_CNT
CMP r1,r2
JMP[GE] @pd_noinit_ref
LD r2,r0,#W_CLEAN_ESZ
MUL r2,r1,r2
LD r3,r0,#W_IMP_OFF
ADD r2,r2,r3
ST r2,r0,#W_CLEAN_OFF
MOVI r1,0
LD r2,r0,#W_CLEAN_OFF
LD r3,r0,#W_IMP_TY
MOVI r4,0
CALL @emit_implicit_construct_direct
LD r1,r0,#W_CLEAN_J
ADD r1,r1,r13
ST r1,r0,#W_CLEAN_J
JMP @pd_nad_l
pd_noinit_scalar:
LD r1,r0,#W_CTOR_TY
MOVI r2,0
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pd_noinit_scalar_def
ST r1,r0,#W_CTOR_SYM
LD r1,r0,#W_CTOR_OFF
CALL @emit_this_off
LD r2,r0,#W_CTOR_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
JMP @pd_noinit_ref
pd_noinit_scalar_def:
; no user default ctor: apply implicit member construction/defaults
LD r1,r0,#W_CTOR_TY
ST r1,r0,#W_IMP_TY
LD r1,r0,#W_CTOR_OFF
ST r1,r0,#W_IMP_OFF
LD r1,r0,#W_IMP_TY
CALL @ty_has_implicit_init
CMP r1,r0
JMP[EQ] @pd_noinit_ref
MOVI r1,0
LD r2,r0,#W_IMP_OFF
LD r3,r0,#W_IMP_TY
MOVI r4,0
CALL @emit_implicit_construct_direct
JMP @pd_noinit_ref
pd_noinit_static:
; function-local static class object: construct once under a guard
LD r2,r1,#SY_CLS
MOVI r3,1
CMP r2,r3
JMP[NE] @pd_noinit_ref
LD r2,r1,#SY_TYPE
ST r2,r0,#W_GCTOR_TY
LD r2,r1,#SY_AUX
ST r2,r0,#W_GCTOR_BASE
LD r1,r0,#W_GCTOR_TY
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @pdns_arr
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pd_noinit_ref
JMP @pdns_go
pdns_arr:
LD r1,r0,#W_GCTOR_TY
CALL @ty_base
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pd_noinit_ref
pdns_go:
CALL @guard_alloc
ST r1,r0,#W_GCTOR_GUARD
LD r1,r0,#W_GCTOR_BASE
LD r2,r0,#W_GCTOR_TY
LD r3,r0,#W_GCTOR_GUARD
CALL @gobj_construct
pd_noinit_ref:
; C locals are uninitialised; static locals/globals are zeroed by the loader
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pd_noinit_ok
MOVI r1,87
CALL @p_err
pd_noinit_ok:
JMP @pd_afterinit
pd_struct_init:
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pd_scalar_init
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_TYPE
; a class with a constructor: list-initialization calls the constructor
ST r2,r0,#W_BR_AUX
ST r3,r0,#W_BR_TY
LD r2,r1,#SY_CLS
MOVI r4,1
CMP r2,r4
JMP[NE] @pdsi_not_static
MOVI r2,1
JMP @pdsi_static_set
pdsi_not_static:
MOVI r2,0
pdsi_static_set:
ST r2,r0,#W_BR_STATIC
LD r1,r0,#W_BR_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pdsi_agg
LD r1,r0,#W_BR_TY
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pdsi_agg
CALL @pd_brace_ctor_common
JMP @pd_afterinit
pdsi_agg:
LD r1,r0,#W_BR_STATIC
LD r2,r0,#W_BR_AUX
LD r3,r0,#W_BR_TY
CALL @p_struct_init
JMP @pd_afterinit
pd_afterinit:
CALL @reg_local_dtor
ADDI r14,r14,-1
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pd_one
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
SUB r14,r14,r13
LD r15,r14,0
RET
pd_func_proto:
; Lightweight block-scope prototype: consume "name(params);" without
; creating a function body, locals, or a new scope.  The definition or a
; file-scope declaration supplies the callable symbol.
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pdp_done
MOVI r1,#KW_VOID
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pdp_param
CALL @p_adv
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pdp_done
pdp_param:
CALL @p_typespec
ST r1,r0,#W_TY_ID
CALL @p_ptr_suffix
ST r1,r0,#W_TY_ID
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pdp_noname
CALL @p_adv
pdp_noname:
LD r1,r0,#W_TY_ID
CALL @p_array_suffix
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pdp_param
pdp_done:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
SUB r14,r14,r13
LD r15,r14,0
RET

pd_paren_ptr:
; current '('; parse ( * name ) then [N] and build pointer-to-array
CALL @p_adv
MOVI r1,#P_STAR
MOVI r2,36
CALL @p_expect_p
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pp_name
MOVI r1,23
CALL @p_err
pp_name:
MOVI r1,#SK_LOCAL
CALL @sym_new_cur
CALL @px_const_sym
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pp_not_array
LD r1,r0,#W_TY_RET
CALL @p_array_suffix
CALL @ty_ptr
ST r1,r0,#W_TY_ID
JMP @pd_after_suffix
pp_not_array:
LD r1,r0,#W_TY_RET
CALL @ty_ptr
ST r1,r0,#W_TY_ID
JMP @pd_after_suffix

pd_typedef:
MOVI r1,#SK_TYPE
CALL @sym_get_cur
CALL @px_const_sym
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TY_ID
CALL @p_array_suffix
ST r1,r0,#W_TY_ID
CALL @ty_size
ST r1,r0,#W_TY_TMP
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_TY_ID
ST r2,r1,#SY_TYPE
LD r2,r0,#W_TY_TMP
ST r2,r1,#SY_SIZE
ST r0,r1,#SY_CLS
JMP @pd_afterinit

; ---- break / continue ----------------------------------------------
p_break:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
LA r1,#I_JMP
CALL @ir_op
LD r1,r0,#W_BRK_N
MOVI r2,64
CMP r1,r2
JMP[LT] @pbr_ok
MOVI r1,25
CALL @p_err
pbr_ok:
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
LA r3,#W_BRK_TAB
ADD r3,r3,r1
ST r2,r3,0
ADD r1,r1,r13
ST r1,r0,#W_BRK_N
SUB r14,r14,r13
LD r15,r14,0
RET

p_continue:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
LA r1,#I_JMP
CALL @ir_op
LD r1,r0,#W_CNT_N
MOVI r2,64
CMP r1,r2
JMP[LT] @pcn_ok
MOVI r1,25
CALL @p_err
pcn_ok:
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
LA r3,#W_CNT_TAB
ADD r3,r3,r1
ST r2,r3,0
ADD r1,r1,r13
ST r1,r0,#W_CNT_N
SUB r14,r14,r13
LD r15,r14,0
RET

; p_patch_cont: r1=base, r2=target
p_patch_cont:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#R_T0
ST r2,r0,#R_T1
ppc_l:
LD r1,r0,#R_T0
LD r2,r0,#W_CNT_N
CMP r1,r2
JMP[GE] @ppc_d
LA r3,#W_CNT_TAB
ADD r3,r3,r1
LD r1,r3,0
LD r2,r0,#R_T1
CALL @ir_patch
LD r1,r0,#R_T0
ADD r1,r1,r13
ST r1,r0,#R_T0
JMP @ppc_l
ppc_d:
SUB r14,r14,r13
LD r15,r14,0
RET
; p_patch_brk: r1=base, r2=target
p_patch_brk:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#R_T0
ST r2,r0,#R_T1
ppb_l:
LD r1,r0,#R_T0
LD r2,r0,#W_BRK_N
CMP r1,r2
JMP[GE] @ppb_d
LA r3,#W_BRK_TAB
ADD r3,r3,r1
LD r1,r3,0
LD r2,r0,#R_T1
CALL @ir_patch
LD r1,r0,#R_T0
ADD r1,r1,r13
ST r1,r0,#R_T0
JMP @ppb_l
ppb_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- goto / labels ------------------------------------------------
p_label:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,#SK_LABEL
CALL @sym_get_cur
ST r1,r0,#W_TMP
CALL @sym_entry
LD r2,r1,#SY_ENTRY
CMP r2,r0
JMP[EQ] @plb_new
MOVI r1,74
CALL @p_err
plb_new:
LD r1,r0,#W_TMP
CALL @sym_entry
ST r1,r0,#W_TMP2
LD r2,r0,#W_FUNCSYM
ST r2,r1,#SY_NP
MOVI r2,#T_VOID
ST r2,r1,#SY_TYPE
CALL @ir_here
LD r2,r0,#W_TMP2
ST r1,r2,#SY_ENTRY
CALL @p_adv
MOVI r1,#P_COLON
MOVI r2,12
CALL @p_expect_p
CALL @p_stmt
SUB r14,r14,r13
LD r15,r14,0
RET

p_goto:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pgo_name
MOVI r1,23
CALL @p_err
pgo_name:
MOVI r1,#SK_LABEL
CALL @sym_get_cur
ST r1,r14,0
ADD r14,r14,r13
CALL @sym_entry
LD r2,r0,#W_FUNCSYM
ST r2,r1,#SY_NP
CALL @p_adv
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_GOTO_N
LA r3,#NCC_GOTOMAX
CMP r2,r3
JMP[LT] @pgo_room
MOVI r1,75
CALL @p_err
pgo_room:
SHL r3,r2,1
LA r4,#NCC_GOTOB
ADD r4,r4,r3
SUB r14,r14,r13
LD r1,r14,0
ST r1,r4,0
LD r1,r0,#W_IRPC
ADDI r1,r1,-2
ST r1,r4,1
LD r1,r0,#W_GOTO_N
ADD r1,r1,r13
ST r1,r0,#W_GOTO_N
SUB r14,r14,r13
LD r15,r14,0
RET

; p_goto_resolve: called at the end of a function body
p_goto_resolve:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_TMP
pgr_l:
LD r1,r0,#W_TMP
LD r2,r0,#W_GOTO_N
CMP r1,r2
JMP[GE] @pgr_d
SHL r3,r1,1
LA r4,#NCC_GOTOB
ADD r4,r4,r3
LD r5,r4,0
LD r6,r4,1
ST r6,r0,#W_TMP2
ADD r1,r5,r0
CALL @sym_entry
LD r1,r1,#SY_ENTRY
CMP r1,r0
JMP[NE] @pgr_have
MOVI r1,76
CALL @p_err
pgr_have:
ST r1,r0,#W_TMP3
LD r1,r0,#W_TMP2
LD r2,r0,#W_TMP3
CALL @ir_patch
LD r1,r0,#W_TMP
ADD r1,r1,r13
ST r1,r0,#W_TMP
JMP @pgr_l
pgr_d:
ST r0,r0,#W_GOTO_N
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- switch --------------------------------------------------------
p_switch:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_expr
CALL @p_emit_rv
CALL @px_switch_cond_class
CALL @temp_flush
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
; reserve a 4-byte temporary in the current frame
LD r1,r0,#W_LOCALB
MOVI r2,4
CALL @px_align_up
ST r1,r0,#W_SWTMP
ADDI r2,r1,4
ST r2,r0,#W_LOCALB
; save the enclosing switch state
LD r1,r0,#W_CASEBASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_DEFSET
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_DEFTGT
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CASE_N
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_BRK_N
ST r1,r14,0
ADD r14,r14,r13
; evaluate value into the temporary
LD r1,r0,#W_SWTMP
CALL @px_addr_l
LA r1,#I_SWAP
CALL @ir_op
LA r1,#I_STORE
MOVI r2,#SZ_32
CALL @ir_emit
; new switch state
LD r1,r0,#W_CASE_N
ST r1,r0,#W_CASEBASE
ST r0,r0,#W_DEFSET
ST r0,r0,#W_DEFTGT
; jump over the body to the dispatch table
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_SWDISP
CALL @p_stmt
; fallthrough jumps over the dispatch table
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_SWFALL
; dispatch table starts here
CALL @ir_here
ST r1,r0,#W_SWNO
LD r1,r0,#W_SWDISP
LD r2,r0,#W_SWNO
CALL @ir_patch
LD r1,r0,#W_CASEBASE
ST r1,r0,#W_SWI
sw_disp_l:
LD r1,r0,#W_SWI
LD r2,r0,#W_CASE_N
CMP r1,r2
JMP[GE] @sw_disp_done
SHL r3,r1,1
LA r4,#NCC_CASEB
ADD r4,r4,r3
LD r5,r4,0
LD r6,r4,1
ST r5,r0,#W_TMP
ST r6,r0,#W_TMP2
LD r1,r0,#W_SWTMP
CALL @px_addr_l
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_PUSH
LD r2,r0,#W_TMP
CALL @ir_emit
LA r1,#I_EQ
CALL @ir_op
LA r1,#I_JNZ
LD r2,r0,#W_TMP2
CALL @ir_emit
LD r1,r0,#W_SWI
ADD r1,r1,r13
ST r1,r0,#W_SWI
JMP @sw_disp_l
sw_disp_done:
LD r1,r0,#W_DEFSET
CMP r1,r0
JMP[EQ] @sw_nodef
LA r1,#I_JMP
LD r2,r0,#W_DEFTGT
CALL @ir_emit
JMP @sw_here
sw_nodef:
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_SWEND
sw_here:
CALL @ir_here
ST r1,r0,#W_SWNO
LD r1,r0,#W_SWFALL
LD r2,r0,#W_SWNO
CALL @ir_patch
LD r1,r0,#W_DEFSET
CMP r1,r0
JMP[NE] @sw_patch_brk
LD r1,r0,#W_SWEND
LD r2,r0,#W_SWNO
CALL @ir_patch
sw_patch_brk:
; patch breaks belonging to this switch
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_TMP
ST r1,r0,#W_SWSAVE
sw_brk_l:
LD r1,r0,#W_TMP
LD r2,r0,#W_BRK_N
CMP r1,r2
JMP[GE] @sw_brk_done
LA r3,#W_BRK_TAB
ADD r3,r3,r1
LD r4,r3,0
LD r5,r0,#W_SWNO
ST r5,r0,#W_TMP2
ADD r1,r4,r0
LD r2,r0,#W_TMP2
CALL @ir_patch
LD r1,r0,#W_TMP
ADD r1,r1,r13
ST r1,r0,#W_TMP
JMP @sw_brk_l
sw_brk_done:
; W_TMP is the patching cursor now; restore from the untouched saved copy
LD r1,r0,#W_SWSAVE
ST r1,r0,#W_BRK_N
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CASE_N
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_DEFTGT
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_DEFSET
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CASEBASE
SUB r14,r14,r13
LD r15,r14,0
RET

p_case:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_cexpr
ST r1,r0,#W_TMP
MOVI r1,#P_COLON
MOVI r2,12
CALL @p_expect_p
CALL @ir_here
ST r1,r0,#W_TMP2
LD r1,r0,#W_CASE_N
LA r2,#NCC_CASEMAX
CMP r1,r2
JMP[LT] @pcs_room
MOVI r1,73
CALL @p_err
pcs_room:
SHL r2,r1,1
LA r3,#NCC_CASEB
ADD r3,r3,r2
LD r2,r0,#W_TMP
ST r2,r3,0
LD r2,r0,#W_TMP2
ST r2,r3,1
ADD r1,r1,r13
ST r1,r0,#W_CASE_N
CALL @p_stmt
SUB r14,r14,r13
LD r15,r14,0
RET

p_default:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
MOVI r1,#P_COLON
MOVI r2,12
CALL @p_expect_p
CALL @ir_here
ST r1,r0,#W_DEFTGT
MOVI r1,1
ST r1,r0,#W_DEFSET
CALL @p_stmt
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- if ------------------------------------------------------------
p_if:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_expr
CALL @p_emit_rv
CALL @px_cond_bool
CALL @temp_flush
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
CALL @p_stmt
MOVI r1,#KW_ELSE
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pif_noelse
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r14,0
ADD r14,r14,r13
; patch the JZ to here
CALL @ir_here
ADD r4,r1,r0
ADDI r3,r14,-2
LD r1,r3,0
ADD r2,r4,r0
CALL @ir_patch
CALL @p_adv
CALL @p_stmt
CALL @ir_here
ADD r4,r1,r0
ADDI r3,r14,-1
LD r1,r3,0
ADD r2,r4,r0
CALL @ir_patch
ADDI r14,r14,-2
JMP @pif_d
pif_noelse:
CALL @ir_here
ADD r4,r1,r0
ADDI r3,r14,-1
LD r1,r3,0
ADD r2,r4,r0
CALL @ir_patch
ADDI r14,r14,-1
pif_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_while:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @loop_enter
MOVI r1,2
CALL @loop_set_here
CALL @p_expr
CALL @p_emit_rv
CALL @px_cond_bool
CALL @temp_flush
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
MOVI r1,3
CALL @loop_set
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
CALL @p_stmt
MOVI r1,2
CALL @loop_get
ADD r2,r1,r0
LA r1,#I_JMP
CALL @ir_emit
MOVI r1,5
CALL @loop_set_here
MOVI r1,1
CALL @loop_get
ST r1,r0,#R_T0
MOVI r1,2
CALL @loop_get
ADD r2,r1,r0
LD r1,r0,#R_T0
CALL @p_patch_cont
MOVI r1,0
CALL @loop_get
ST r1,r0,#R_T0
MOVI r1,5
CALL @loop_get
ADD r2,r1,r0
LD r1,r0,#R_T0
CALL @p_patch_brk
MOVI r1,3
CALL @loop_get
ST r1,r0,#R_T0
MOVI r1,5
CALL @loop_get
ADD r2,r1,r0
LD r1,r0,#R_T0
CALL @ir_patch
CALL @loop_leave
SUB r14,r14,r13
LD r15,r14,0
RET

p_for:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_DECL_DIRECT
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @loop_enter
MOVI r1,#P_SEMI
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pf_init
; empty init clause: consume its semicolon
CALL @p_adv
JMP @pf_cond
pf_init:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pf_init_type
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pf_init_type
LD r1,r0,#W_TKB+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[EQ] @pf_expinit
pf_init_type:
CALL @p_is_type
CMP r1,r0
JMP[EQ] @pf_expinit
CALL @p_decl
CALL @temp_flush
JMP @pf_cond
pf_expinit:
CALL @p_expr
CALL @p_emit_rv
CALL @px_discard
CALL @temp_flush
MOVI r1,#P_SEMI
MOVI r2,22
CALL @p_expect_p
pf_cond:
MOVI r1,2
CALL @loop_set_here
MOVI r1,#P_SEMI
CALL @p_at_p
CMP r1,r0
JMP[NE] @pf_condtrue
CALL @p_expr
CALL @p_emit_rv
JMP @pf_condtest
pf_condtrue:
LA r1,#I_PUSH
MOVI r2,1
CALL @ir_emit
pf_condtest:
CALL @px_cond_bool
CALL @temp_flush
LA r1,#I_JZ
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
MOVI r1,3
CALL @loop_set
MOVI r1,#P_SEMI
MOVI r2,22
CALL @p_expect_p
; post expression emitted here, skipped on the first pass
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
MOVI r1,6
CALL @loop_set
MOVI r1,4
CALL @loop_set_here
; an empty post clause is legal: for(;;) and for(;cond;)
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pf_nopost
CALL @p_expr
CALL @p_emit_rv
CALL @px_discard
CALL @temp_flush
pf_nopost:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
MOVI r1,2
CALL @loop_get
ADD r2,r1,r0
LA r1,#I_JMP
CALL @ir_emit
; body starts here
MOVI r1,5
CALL @loop_set_here
MOVI r1,6
CALL @loop_get
ST r1,r0,#R_T0
MOVI r1,5
CALL @loop_get
ADD r2,r1,r0
LD r1,r0,#R_T0
CALL @ir_patch
CALL @p_stmt
MOVI r1,4
CALL @loop_get
ADD r2,r1,r0
LA r1,#I_JMP
CALL @ir_emit
; end
MOVI r1,7
CALL @loop_set_here
MOVI r1,1
CALL @loop_get
ST r1,r0,#R_T0
MOVI r1,4
CALL @loop_get
ADD r2,r1,r0
LD r1,r0,#R_T0
CALL @p_patch_cont
MOVI r1,0
CALL @loop_get
ST r1,r0,#R_T0
MOVI r1,7
CALL @loop_get
ADD r2,r1,r0
LD r1,r0,#R_T0
CALL @p_patch_brk
MOVI r1,3
CALL @loop_get
ST r1,r0,#R_T0
MOVI r1,7
CALL @loop_get
ADD r2,r1,r0
LD r1,r0,#R_T0
CALL @ir_patch
CALL @loop_leave
SUB r14,r14,r13
LD r15,r14,0
RET

p_do:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @loop_enter
MOVI r1,2
CALL @loop_set_here
CALL @p_stmt
MOVI r1,#KW_WHILE
MOVI r2,26
CALL @p_expect_k
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,4
CALL @loop_set_here
CALL @p_expr
CALL @p_emit_rv
CALL @px_cond_bool
CALL @temp_flush
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
MOVI r1,2
CALL @loop_get
ADD r2,r1,r0
LA r1,#I_JNZ
CALL @ir_emit
MOVI r1,5
CALL @loop_set_here
MOVI r1,1
CALL @loop_get
ST r1,r0,#R_T0
MOVI r1,4
CALL @loop_get
ADD r2,r1,r0
LD r1,r0,#R_T0
CALL @p_patch_cont
MOVI r1,0
CALL @loop_get
ST r1,r0,#R_T0
MOVI r1,5
CALL @loop_get
ADD r2,r1,r0
LD r1,r0,#R_T0
CALL @p_patch_brk
CALL @loop_leave
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- loop context ------------------------------------------------
loop_enter:
LD r1,r0,#W_LOOPN
MOVI r2,32
CMP r1,r2
JMP[LT] @len_ok
MOVI r1,27
JMP @ncc_err
len_ok:
SHL r2,r1,3
LA r3,#W_LOOPS
ADD r2,r2,r3
LD r3,r0,#W_BRK_N
ST r3,r2,0
LD r3,r0,#W_CNT_N
ST r3,r2,1
ST r0,r2,2
ST r0,r2,3
ST r0,r2,4
ST r0,r2,5
ST r0,r2,6
ST r0,r2,7
ADD r1,r1,r13
ST r1,r0,#W_LOOPN
RET
loop_leave:
LD r1,r0,#W_LOOPN
SUB r1,r1,r13
ST r1,r0,#W_LOOPN
RET
; loop_get: r1=field -> r1=value
loop_get:
LD r2,r0,#W_LOOPN
SUB r2,r2,r13
SHL r2,r2,3
LA r3,#W_LOOPS
ADD r2,r2,r3
ADD r2,r2,r1
LD r1,r2,0
RET
; loop_set: r1=field r2=value
loop_set:
LD r3,r0,#W_LOOPN
SUB r3,r3,r13
SHL r3,r3,3
LA r4,#W_LOOPS
ADD r3,r3,r4
ADD r3,r3,r1
ST r2,r3,0
RET
; loop_set_here: r1=field, value = current IR position
loop_set_here:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TMP2
CALL @ir_here
ADD r2,r1,r0
LD r1,r0,#W_TMP2
CALL @loop_set
SUB r14,r14,r13
LD r15,r14,0
RET

p_expect_k:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,#L_TMP0
CALL @p_at_k
CMP r1,r0
JMP[NE] @pek2_ok
LD r1,r0,#L_TMP0
CALL @p_err
pek2_ok:
CALL @p_adv
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- return ------------------------------------------------------
p_return:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
MOVI r1,#P_SEMI
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pret_val
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @pret_go
pret_val:
LD r1,r0,#W_FUNCRET
CALL @expect_set
CALL @p_expr
CALL @expect_leave
LD r1,r0,#W_FUNCRET
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pret_val_norm
; reference return: resolve conversion-operator vs constructor ambiguity,
; then preserve/obtain the lvalue address pair
LD r1,r0,#W_FUNCRET
LD r2,r0,#W_LTYPE
CALL @conv_path_guard
MOVI r2,2
CMP r1,r2
JMP[EQ] @pret_ref_ctor
LD r1,r0,#W_FUNCRET
LD r2,r0,#W_LTYPE
CALL @try_user_conv_op
JMP @pret_ref_after
pret_ref_ctor:
LD r1,r0,#W_FUNCRET
CALL @ty_base
LD r2,r0,#W_LTYPE
CALL @try_conv_ctor
CMP r1,r0
JMP[NE] @pret_ref_after
MOVI r1,84
CALL @p_err
pret_ref_after:
LD r1,r0,#W_FUNCRET
LD r2,r0,#W_LTYPE
CALL @base_conv_check
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[NE] @pret_ref_ok
MOVI r1,84
CALL @p_err
pret_ref_ok:
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @pret_ref_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pret_ref_pair:
LD r1,r0,#W_FUNCRET
LD r2,r0,#W_LTYPE
CALL @base_conv_offset
CALL @emit_pair_add_offset
LD r1,r0,#W_FUNCRET
ST r1,r0,#W_ETYPE
JMP @pret_go
pret_val_norm:
; class return conversion from an lvalue source preserves the original
; lvalue binding so reference-parameter conversion constructors mutate it
LD r1,r0,#W_FUNCRET
CALL @try_refconv_lvalue_cast
CMP r1,r0
JMP[NE] @pret_after_emit
CALL @p_emit_rv
pret_after_emit:
; class return type: apply a conversion constructor for non-class values
LD r1,r0,#W_FUNCRET
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pret_no_cconv
LD r1,r0,#W_ETYPE
LD r2,r0,#W_FUNCRET
CMP r1,r2
JMP[EQ] @pret_no_cconv
LD r1,r0,#W_FUNCRET
CALL @px_cast_stack
pret_no_cconv:
LD r1,r0,#W_FUNCRET
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pret_struct
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pret_struct
LD r1,r0,#W_FUNCRET
CALL @ty_kind
CMP r1,r0
JMP[NE] @pret_cast
CALL @px_discard
CALL @px_ret_zero
JMP @pret_go
pret_cast:
LD r1,r0,#W_FUNCRET
CALL @px_cast_stack
JMP @pret_go
pret_struct:
LD r1,r0,#W_FUNCRET
CALL @ty_size
ADD r2,r1,r0
LA r1,#I_RETSTRUCT
CALL @ir_emit
pret_go:
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
CALL @temp_flush
LD r1,r0,#W_CLEAN_BASE
ST r1,r0,#W_CLEAN_STOP
CALL @emit_cleanups
LD r1,r0,#W_DEFKIND
MOVI r2,2
CMP r1,r2
JMP[NE] @pret_no_mdtor
CALL @emit_member_dtors
pret_no_mdtor:
CALL @px_ret_emit
SUB r14,r14,r13
LD r15,r14,0
RET

; external declarations and function definitions
; px_ret_emit: I_RET with a 2-word operand for long long returns
px_ret_emit:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FUNCRET
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pxre_two
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxre_two
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pxre_two
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pxre_two
JMP @pxre_one
pxre_two:
LA r1,#I_RET
MOVI r2,2
CALL @ir_emit
JMP @pxre_d
pxre_one:
LA r1,#I_RET
CALL @ir_op
pxre_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_ret_zero: push a zero return value (two words for long long)
px_ret_zero:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_FUNCRET
CALL @ty_kind
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pxrz_two
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pxrz_two
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pxrz_two
MOVI r2,#TY_DOUBLE
CMP r1,r2
JMP[EQ] @pxrz_two
JMP @pxrz_one
pxrz_two:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pxrz_one:
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
SUB r14,r14,r13
LD r15,r14,0
RET

; px_call_push/pop preserve the outer call symbol across a nested argument
; expression, so px_arg_cast sees the call being parsed, not its last callee.
px_call_push:
LD r1,r0,#W_CALLSP
MOVI r4,5
MUL r2,r1,r4
LA r3,#W_CALLSAVE
ADD r2,r2,r3
LD r3,r0,#W_ARGIDX
ST r3,r2,0
LD r3,r0,#W_CALLSYM
ST r3,r2,1
LD r3,r0,#W_CALLFTYPE
ST r3,r2,2
LD r3,r0,#W_CMF_FLAG
ST r3,r2,3
LD r3,r0,#W_CMF_VOFF
ST r3,r2,4
ADD r1,r1,r13
ST r1,r0,#W_CALLSP
RET
px_call_pop:
LD r1,r0,#W_CALLSP
SUB r1,r1,r13
ST r1,r0,#W_CALLSP
MOVI r4,5
MUL r2,r1,r4
LA r3,#W_CALLSAVE
ADD r2,r2,r3
LD r3,r2,0
ST r3,r0,#W_ARGIDX
LD r3,r2,1
ST r3,r0,#W_CALLSYM
LD r3,r2,2
ST r3,r0,#W_CALLFTYPE
LD r3,r2,3
ST r3,r0,#W_CMF_FLAG
LD r3,r2,4
ST r3,r0,#W_CMF_VOFF
RET

; px_builtin_ptr_arg: builtins keep 32-bit pointer arguments (low word only).
; The caller's pointer value is already a low-first pair; drop the high word
; before the builtin's one-word argument list is counted.
px_builtin_ptr_arg:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CALLSYM
CMP r1,r0
JMP[EQ] @pbpa_d
CALL @sym_entry
LD r2,r1,#SY_KIND
MOVI r3,#SK_BUILTIN
CMP r2,r3
JMP[NE] @pbpa_d
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_PTR
CMP r1,r2
JMP[NE] @pbpa_d
LA r1,#I_LLTRUNC
MOVI r2,0
CALL @ir_emit
MOVI r1,#T_UINT
ST r1,r0,#W_ETYPE
pbpa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; px_arg_cast: cast the current call argument to its declared parameter type
; and apply the default float->double promotion on variadic calls.
; px_arg_ref_param: r1=1 and W_TLL=param type when the current argument's
; parameter is TY_REF, else r1=0.  Mirrors px_arg_cast's two lookups
; (direct SY_ARG table and function-pointer CALLFTYPE).
px_arg_ref_param:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_TLL
LD r1,r0,#W_CALLSYM
CMP r1,r0
JMP[NE] @pxarp_direct
LD r1,r0,#W_CALLFTYPE
CMP r1,r0
JMP[EQ] @pxarp_no
SHL r2,r1,3
LA r3,#NCC_TYPEB
ADD r2,r2,r3
LD r3,r2,#TY_NMEM
LD r4,r0,#W_ARGIDX
CMP r4,r3
JMP[GE] @pxarp_no
LD r2,r2,#TY_MEM
ADD r2,r2,r4
LD r1,r2,0
JMP @pxarp_check
pxarp_direct:
CALL @sym_entry
LD r2,r1,#SY_ARG
CMP r2,r0
JMP[EQ] @pxarp_no
LD r3,r1,#SY_NP
MOVI r5,0xFFFF
CMP r3,r5
JMP[NE] @pxarp_np
LD r3,r1,#SY_NL
pxarp_np:
LD r4,r0,#W_ARGIDX
CMP r4,r3
JMP[GE] @pxarp_no
SHL r4,r4,1
ADD r2,r2,r4
LD r1,r2,1
pxarp_check:
ST r1,r0,#W_TLL
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pxarp_yes
pxarp_no:
MOVI r1,0
SUB r14,r14,r13
LD r15,r14,0
RET
pxarp_yes:
MOVI r1,1
SUB r14,r14,r13
LD r15,r14,0
RET
px_arg_cast:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CALLSYM
CMP r1,r0
JMP[EQ] @pxac_prom_done
CALL @sym_entry
LD r2,r1,#SY_NP
MOVI r3,0xFFFF
CMP r2,r3
JMP[NE] @pxac_finite
; variadic builtin: SY_NL holds the number of fixed leading arguments
LD r2,r1,#SY_NL
LD r3,r0,#W_ARGIDX
CMP r3,r2
JMP[LT] @pxac_prom_done
JMP @pxac_prom
pxac_finite:
LD r3,r1,#SY_OFF
CMP r3,r0
JMP[EQ] @pxac_prom_done
LD r3,r0,#W_ARGIDX
CMP r3,r2
JMP[LT] @pxac_prom_done
pxac_prom:
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_FLOAT
CMP r1,r2
JMP[NE] @pxac_prom_done
MOVI r1,#T_DOUBLE
CALL @px_cast_stack
MOVI r1,#T_DOUBLE
ST r1,r0,#W_ETYPE
pxac_prom_done:
LD r1,r0,#W_CALLSYM
CMP r1,r0
JMP[NE] @pxac_direct
LD r1,r0,#W_CALLFTYPE
CMP r1,r0
JMP[EQ] @pxac_d
SHL r2,r1,3
LA r3,#NCC_TYPEB
ADD r2,r2,r3
LD r3,r2,#TY_NMEM
LD r4,r0,#W_ARGIDX
CMP r4,r3
JMP[GE] @pxac_d
LD r2,r2,#TY_MEM
ADD r2,r2,r4
LD r1,r2,0
ST r1,r0,#W_TLL
CALL @px_cast_stack
LD r1,r0,#W_TLL
ST r1,r0,#W_ETYPE
JMP @pxac_d
pxac_direct:
LD r1,r0,#W_CALLSYM
CALL @sym_entry
LD r2,r1,#SY_ARG
CMP r2,r0
JMP[EQ] @pxac_d
LD r3,r1,#SY_NP
MOVI r5,0xFFFF
CMP r3,r5
JMP[NE] @pxac_fixed_np
LD r3,r1,#SY_NL
pxac_fixed_np:
LD r4,r0,#W_ARGIDX
CMP r4,r3
JMP[GE] @pxac_d
SHL r4,r4,1
ADD r2,r2,r4
LD r1,r2,1
CMP r1,r0
JMP[EQ] @pxac_d
ST r1,r0,#W_TLL
CALL @px_cast_stack
LD r1,r0,#W_TLL
ST r1,r0,#W_ETYPE
pxac_d:
LD r1,r0,#W_ARGIDX
ADD r1,r1,r13
ST r1,r0,#W_ARGIDX
SUB r14,r14,r13
LD r15,r14,0
RET

; p_decl_external: r1=base type, current token begins a declarator or name
p_decl_external:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_RET
ST r1,r0,#W_DECLBASE
ST r0,r0,#W_MARK_CONST
LD r2,r0,#W_TCONST
ST r2,r0,#W_DECL_CONST
; consume pointer stars/qualifiers on the base type before looking for
; a function-pointer declarator, so "RET *(*name)(...)" is recognised.
; Keep the unsuffixed base in W_DECLBASE and remember that the first
; declarator's stars are already consumed.
LD r1,r0,#W_TY_RET
CALL @p_ptr_suffix
ST r1,r0,#W_TY_TMP
MOVI r1,1
ST r1,r0,#W_DECLFLAG
CALL @p_at_funcptr_decl
CMP r1,r0
JMP[EQ] @pde_not_fp
LD r1,r0,#W_TY_TMP
MOVI r2,1
LD r3,r0,#W_SCLASS
MOVI r4,3
CMP r3,r4
JMP[NE] @pde_fp_go
MOVI r2,2
pde_fp_go:
CALL @p_funcptr_decl
LD r2,r0,#W_FPDEF
CMP r2,r0
JMP[NE] @pde_d
CALL @p_funcptr_init
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
JMP @pde_d
pde_not_fp:
LD r1,r0,#W_TY_TMP
ST r1,r0,#W_TY_RET
MOVI r1,#P_SEMI
CALL @p_at_p
CMP r1,r0
JMP[NE] @pde_type_only
LD r1,r0,#W_SCLASS
MOVI r2,3
CMP r1,r2
JMP[EQ] @pde_typedef
pde_one:
LD r1,r0,#W_DECLFLAG
CMP r1,r0
JMP[EQ] @pde_one_stars
ST r0,r0,#W_DECLFLAG
JMP @pde_one_have
pde_one_stars:
LD r1,r0,#W_DECLBASE
ST r1,r0,#W_TY_RET
LD r1,r0,#W_TY_RET
CALL @p_ptr_suffix
ST r1,r0,#W_TY_RET
pde_one_have:
LD r1,r0,#W_TY_RET
ST r1,r0,#W_TY_ID
CALL @px_decl_mark
; out-of-line constructor/destructor: Class::Class(...) / Class::~Class(...)
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pde_name_chk
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @pde_name_chk
CALL @p_ctor_outofline
JMP @pde_d
pde_name_chk:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pde_name_bad
CALL @p_opname
CMP r1,r0
JMP[NE] @pde_opname_func
JMP @pde_name
pde_name_bad:
MOVI r1,23
CALL @p_err
pde_opname_func:
JMP @pde_func
pde_name:
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pde_name_norm
LD r1,r0,#W_TKB+1
MOVI r2,#P_COLONCOLON
CMP r1,r2
JMP[NE] @pde_name_norm
; out-of-line method definition: Class::method(...)
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pde_name_norm
CALL @sym_entry
LD r3,r1,#SY_TYPE
ST r3,r14,0
ADD r14,r14,r13
CALL @p_adv
CALL @p_adv
CALL @p_opname
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pde_static_def
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @pde_method_define
; out-of-line static data member definition: T Class::name [= init];
pde_static_def:
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_STAT_CLS
LD r2,r0,#W_CURTHIS
ST r2,r0,#W_STAT_OLDTHIS
ST r1,r0,#W_CURTHIS
ST r0,r0,#W_ML_SOFT
LD r1,r0,#W_STAT_CLS
CALL @p_member_lookup
ST r2,r0,#W_STAT_TYPE
ST r1,r0,#W_STAT_ADDR
LD r2,r0,#W_STAT_OLDTHIS
ST r2,r0,#W_CURTHIS
LD r3,r0,#W_MEMBIT
LA r4,0x40000000
CMP r3,r4
JMP[EQ] @pde_st_ok
MOVI r1,72
CALL @p_err
pde_st_ok:
MOVI r1,#P_ASSIGN
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pde_st_noinit
LD r1,r0,#W_STAT_ADDR
CALL @px_addr_g
CALL @p_assign
LD r1,r0,#W_STAT_TYPE
CALL @try_refconv_lvalue_cast
CMP r1,r0
JMP[NE] @pde_st_store
CALL @p_emit_rv
LD r1,r0,#W_STAT_TYPE
CALL @px_cast_stack
pde_st_store:
LD r1,r0,#W_STAT_TYPE
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
pde_st_noinit:
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
JMP @pde_d
pde_method_define:
SUB r14,r14,r13
LD r1,r14,0
LD r2,r0,#W_TY_ID
CALL @p_method_define
JMP @pde_d
pde_name_norm:
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pde_var
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @pde_maybe_ctor
JMP @pde_var
; pde_class_func_p: current token is a declarator name and its lookahead is
; '(' -> 1 when the parenthesized tokens look like a function parameter list
; (empty list or starting with a type specifier/type name), 0 when they look
; like constructor arguments for a global object.
pde_class_func_p:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_lex_save
CALL @p_adv
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcfp_not_rparen
LD r1,r0,#W_TKA+1
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @pcfp_yes
pcfp_not_rparen:
LA r1,#W_TKA
CALL @p_tok_is_type
CMP r1,r0
JMP[EQ] @pcfp_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pcfp_yes
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @pcfp_no
JMP @pcfp_yes
pcfp_yes:
MOVI r1,1
JMP @pcfp_restore
pcfp_no:
MOVI r1,0
pcfp_restore:
ST r1,r0,#L_TMP0
CALL @p_lex_restore
LD r1,r0,#L_TMP0
SUB r14,r14,r13
LD r15,r14,0
RET

pde_maybe_ctor:
; Class name(args); declares a constructed global object when the type has
; a constructor; otherwise fall through to a function declaration.
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pde_func
; distinguish a class-returning function declaration/definition from a
; constructed global object by inspecting the first token inside '('.
CALL @pde_class_func_p
CMP r1,r0
JMP[NE] @pde_func
LD r1,r0,#W_TY_ID
MOVI r2,0
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pde_func
MOVI r1,1
ST r1,r0,#W_CTORARG
pde_var:
MOVI r1,#SK_GLOBAL
CALL @sym_get_cur
CALL @px_const_sym
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TY_ID
CALL @p_array_suffix
ST r1,r0,#W_TY_ID
CALL @p_infer_str_array
ST r1,r0,#W_TY_ID
CALL @p_arr_pre
CALL @ty_size
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_TY_ID
CALL @ty_align
ST r1,r0,#W_TY_COUNT
LD r2,r0,#W_ALIGNAS
CMP r2,r1
JMP[LE] @pde_al_ok
ST r2,r0,#W_TY_COUNT
pde_al_ok:
LD r1,r0,#W_SCLASS
MOVI r2,2
CMP r1,r2
JMP[EQ] @pde_extern
; allocate in the byte globals region
LD r1,r0,#W_GLOBP
LD r2,r0,#W_TY_COUNT
CALL @px_align_up
ST r1,r0,#W_TY_BASE
LD r2,r0,#W_TY_TMP
ADD r2,r1,r2
LA r3,#C_GLOBEND
CMP r2,r3
JMP[LT] @pde_room
MOVI r1,71
CALL @p_err
pde_room:
ST r2,r0,#W_GLOBP
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_TY_BASE
ST r2,r1,#SY_AUX
JMP @pde_settype
pde_extern:
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
CMP r2,r0
JMP[NE] @pde_settype
ST r0,r1,#SY_AUX
pde_settype:
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_TY_ID
ST r2,r1,#SY_TYPE
LD r2,r0,#W_TY_TMP
ST r2,r1,#SY_SIZE
; constructor-args declaration: Class obj(args);
LD r1,r0,#W_CTORARG
CMP r1,r0
JMP[EQ] @pde_noctorargs
ST r0,r0,#W_CTORARG
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
ST r2,r0,#W_GCTOR_BASE
LD r3,r1,#SY_SIZE
MOVI r1,1
CALL @p_zero_range
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_TYPE
ST r2,r0,#W_CTOR_TY
LD r1,r0,#W_GCTOR_BASE
CALL @px_addr_g
MOVI r1,0
CALL @art_push_imm
CALL @p_ctor_args_emit
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_TYPE
LD r1,r0,#W_GCTOR_BASE
MOVI r3,0
CALL @gobj_reg_for_type
JMP @pde_after
pde_noctorargs:
; direct-list-initialization: Class obj{...};
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pde_not_direct_brace
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @pde_not_direct_brace
CALL @pde_brace_init
JMP @pde_after
pde_not_direct_brace:
MOVI r1,#P_ASSIGN
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pde_zero
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pde_not_str
LD r1,r0,#W_TY_ID
CALL @ty_base
CALL @ty_size
MOVI r2,1
CMP r1,r2
JMP[NE] @pde_not_str
LD r1,r0,#W_TKA
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @pde_not_str
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_TYPE
MOVI r1,1
CALL @p_str_init
JMP @pde_after
pde_not_str:
LD r1,r0,#W_TKA
MOVI r2,#K_WSTRING
CMP r1,r2
JMP[NE] @pde_not_wstr
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pde_not_wstr
LD r1,r0,#W_TY_ID
CALL @ty_base
CALL @ty_size
MOVI r2,4
CMP r1,r2
JMP[NE] @pde_not_wstr
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_TYPE
MOVI r1,1
CALL @p_wstr_init
JMP @pde_after
pde_not_wstr:
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pde_struct_init
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pde_struct_init
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pde_scalar_eq_brace_chk
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pde_scalar
; zero + brace list
MOVI r1,1
ADDI r3,r14,-1
LD r2,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_SIZE
CALL @p_zero_range
CALL @p_adv
; brace elision for arrays of flat aggregates
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_EL_ELEM
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_AUX
ST r1,r0,#W_EL_BASE
LD r1,r0,#W_EL_ELEM
CALL @ty_base
ST r1,r0,#W_EL_OFF
LD r1,r0,#W_EL_OFF
CALL @p_flat_agg
CMP r1,r0
JMP[EQ] @pde_ai_normal
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pde_ai_normal
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[NE] @pde_ai_normal
LD r1,r0,#W_EL_ELEM
CALL @ty_count
ADD r2,r1,r0
LD r1,r0,#W_EL_OFF
LD r3,r0,#W_EL_BASE
MOVI r4,1
CALL @p_elide_elems
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
JMP @pde_after
pde_ai_normal:
MOVI r1,0
ST r1,r14,0
ADD r14,r14,r13
pde_ai_l:
ST r0,r0,#W_ARRMAX
ST r0,r0,#W_DESOFF
LA r1,0xFFFFFFFF
ST r1,r0,#W_DESTYPE
MOVI r1,#P_LBRACK
CALL @p_at_p
CMP r1,r0
JMP[NE] @pde_ai_desig
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pde_ai_done
JMP @pde_ai_elem
pde_ai_desig:
CALL @p_adv
CALL @p_cexpr
ST r1,r0,#W_DESIDX
MOVI r1,#P_RBRACK
MOVI r2,33
CALL @p_expect_p
MOVI r1,#P_DOT
CALL @p_at_p
CMP r1,r0
JMP[NE] @pde_ai_member
JMP @pde_ai_setidx
pde_ai_member:
CALL @p_adv
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
CALL @ty_base
CALL @p_member_lookup
ST r1,r0,#W_DESOFF
ST r2,r0,#W_DESTYPE
pde_ai_setidx:
MOVI r1,#P_ASSIGN
MOVI r2,21
CALL @p_expect_p
ADDI r3,r14,-1
LD r4,r0,#W_DESIDX
ST r4,r3,0
pde_ai_elem:
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
CALL @ty_base
ST r1,r0,#W_TY_COUNT
LD r1,r0,#W_TY_COUNT
CALL @ty_size
ST r1,r0,#W_ELEMSZ
LD r1,r0,#W_DESTYPE
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[EQ] @pde_ai_tyok
ST r1,r0,#W_TY_COUNT
pde_ai_tyok:
LD r1,r0,#W_ELEMSZ
ADDI r3,r14,-1
LD r4,r3,0
MUL r4,r4,r1
LD r1,r0,#W_DESOFF
ADD r4,r4,r1
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
ADD r2,r2,r4
MOVI r1,1
CALL @p_decl_store_addr
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pde_ai_plain
LD r1,r0,#W_TY_COUNT
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[EQ] @pde_ai_nested
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pde_ai_nested
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pde_ai_nested
JMP @pde_ai_plain
pde_ai_nested:
LD r1,r0,#W_TY_COUNT
CALL @p_init_braced
JMP @pde_ai_next
pde_ai_plain:
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
CALL @ty_base
ST r1,r0,#W_TY_COUNT
LD r1,r0,#W_DESTYPE
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[EQ] @pde_ai_pv
ST r1,r0,#W_TY_COUNT
pde_ai_pv:
LD r1,r0,#W_TY_COUNT
CALL @p_init_value
pde_ai_next:
ADDI r3,r14,-1
LD r4,r3,0
ADD r4,r4,r13
LD r5,r0,#W_ARRMAX
CMPS r4,r5
JMP[LE] @pde_ai_mx
ST r4,r0,#W_ARRMAX
pde_ai_mx:
ST r0,r0,#W_DESOFF
LA r1,0xFFFFFFFF
ST r1,r0,#W_DESTYPE
ADDI r3,r14,-1
LD r4,r3,0
ST r4,r0,#W_NLOC
ADD r4,r4,r13
ST r4,r3,0
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pde_ai_l
pde_ai_done:
ADDI r3,r14,-2
LD r1,r3,0
LD r2,r0,#W_ARRMAX
CALL @p_arr_fix
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
ADDI r14,r14,-1
JMP @pde_after
pde_struct_init:
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pde_scalar
CALL @pde_brace_init
JMP @pde_after
pde_scalar_eq_brace_chk:
MOVI r1,#P_LBRACE
CALL @p_at_p
CMP r1,r0
JMP[EQ] @pde_scalar
CALL @pde_brace_init
JMP @pde_after
pde_scalar:
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_AUX
LD r3,r1,#SY_TYPE
ST r3,r0,#W_TY_ID
MOVI r1,1
CALL @p_decl_store_addr
LD r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pde_sc_norm
CALL @p_ref_init_value
JMP @pde_after
pde_sc_norm:
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
CALL @expect_set
CALL @p_assign
CALL @expect_leave
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_TY_ID
LD r1,r0,#W_TY_ID
CALL @try_refconv_lvalue_cast
CMP r1,r0
JMP[NE] @pde_sc_store
CALL @p_emit_rv
LD r1,r0,#W_TY_ID
CALL @px_cast_stack
pde_sc_store:
LD r1,r0,#W_TY_ID
MOVI r2,0
MOVI r3,1
CALL @px_emit_store
JMP @pde_after
pde_zero:
; C zero-initialises file-scope storage
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r3,r1,#SY_TYPE
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pde_zero_ok
MOVI r1,87
CALL @p_err
pde_zero_ok:
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_SIZE
CMP r2,r0
JMP[EQ] @pde_after
LD r2,r1,#SY_AUX
LD r3,r1,#SY_SIZE
MOVI r1,1
CALL @p_zero_range
; static-storage class objects: run default ctor / register destructor
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_AUX
ST r1,r0,#W_GCTOR_BASE
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_TYPE
LD r1,r0,#W_GCTOR_BASE
MOVI r3,0
CALL @gobj_construct
pde_after:
CALL @temp_flush
ADDI r14,r14,-1
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pde_one_more
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
JMP @pde_d
pde_one_more:
LD r1,r0,#W_DECLBASE
ST r1,r0,#W_TY_RET
ST r0,r0,#W_DECLFLAG
JMP @pde_one
pde_func:
LD r1,r0,#W_TY_ID
CALL @p_func
JMP @pde_d
pde_typedef:
LD r1,r0,#W_TY_RET
CALL @p_ptr_suffix
ST r1,r0,#W_TY_ID
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pdt_name
MOVI r1,23
CALL @p_err
pdt_name:
LD r2,r0,#W_TCONST
CMP r2,r0
JMP[EQ] @pdt_nc
MOVI r2,1
ST r2,r0,#W_MARK_CONST
pdt_nc:
MOVI r1,#SK_TYPE
CALL @sym_get_cur
CALL @px_const_sym
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TY_ID
CALL @p_array_suffix
ST r1,r0,#W_TY_ID
CALL @ty_size
ST r1,r0,#W_TY_TMP
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_TY_ID
ST r2,r1,#SY_TYPE
LD r2,r0,#W_TY_TMP
ST r2,r1,#SY_SIZE
ST r0,r1,#SY_CLS
ADDI r14,r14,-1
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pde_typedef_more
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
pde_d:
SUB r14,r14,r13
LD r15,r14,0
RET
pde_typedef_more:
LD r1,r0,#W_DECLBASE
ST r1,r0,#W_TY_RET
ST r0,r0,#W_DECLFLAG
JMP @pde_typedef
pde_type_only:
CALL @p_adv
JMP @pde_d


; ================================================================== C++ METHODS
; Names are mangled as "M<4 hex type id>_<method>"; the type id comes from
; the class/struct table, so nested and anonymous classes stay unique.

; mang_putc: r1=char -> append to NCC_MANG, update L_HASH/W_MLEN
mang_putc:
ST r1,r0,#W_MCH
LD r2,r0,#L_HASH
BOOL.6 r2,r2,r1
LA r3,@k_fnvp
LD r3,r3,0
MUL r2,r2,r3
ST r2,r0,#L_HASH
LD r1,r0,#W_MCH
LD r2,r0,#W_MLEN
SHR r3,r2,2
LA r4,#NCC_MANG
ADD r4,r4,r3
; SHL has no register-shift form on NaN16: branch on the byte position
MOVI r5,3
BOOL.8 r5,r2,r5
CMP r5,r0
JMP[EQ] @mp_or
SHL r1,r1,8
CMP r5,r13
JMP[EQ] @mp_or
SHL r1,r1,8
MOVI r6,2
CMP r5,r6
JMP[EQ] @mp_or
SHL r1,r1,8
mp_or:
LD r6,r4,0
BOOL.14 r1,r1,r6
ST r1,r4,0
ADD r2,r2,r13
ST r2,r0,#W_MLEN
RET

; mang_hexnib: r1=0..15 -> append uppercase hex digit
mang_hexnib:
ST r15,r14,0
ADD r14,r14,r13
MOVI r2,15
BOOL.8 r1,r1,r2
MOVI r2,10
CMP r1,r2
JMP[LT] @mhn_digit
ADDI r1,r1,55
JMP @mhn_put
mhn_digit:
ADDI r1,r1,48
mhn_put:
CALL @mang_putc
SUB r14,r14,r13
LD r15,r14,0
RET

; mangle_to_buf: r1=type id r2=name text ptr r3=len
; -> packed name in NCC_MANG, r1=len, L_HASH set
mangle_to_buf:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MT_TYID
ST r2,r0,#W_MT_TXT
ST r3,r0,#W_MT_LEN
LA r3,#NCC_MANG
MOVI r4,32
mtb_zero:
ST r0,r3,0
ADD r3,r3,r13
SUB r4,r4,r13
CMP r4,r0
JMP[NE] @mtb_zero
LA r1,@k_fnv0
LD r1,r1,0
ST r1,r0,#L_HASH
ST r0,r0,#W_MLEN
MOVI r1,77
CALL @mang_putc
LD r1,r0,#W_MT_TYID
SHR r1,r1,12
CALL @mang_hexnib
LD r1,r0,#W_MT_TYID
SHR r1,r1,8
CALL @mang_hexnib
LD r1,r0,#W_MT_TYID
SHR r1,r1,4
CALL @mang_hexnib
LD r1,r0,#W_MT_TYID
CALL @mang_hexnib
MOVI r1,95
CALL @mang_putc
ST r0,r0,#W_MI
mtb_name_l:
LD r1,r0,#W_MI
LD r2,r0,#W_MT_LEN
CMP r1,r2
JMP[GE] @mtb_done
LD r3,r0,#W_MT_TXT
SHR r4,r1,2
ADD r3,r3,r4
LD r5,r3,0
MOVI r6,3
BOOL.8 r6,r1,r6
; SHR also lacks a register-shift form: branch on the byte position
CMP r6,r0
JMP[EQ] @mbe_b0
SHR r5,r5,8
CMP r6,r13
JMP[EQ] @mbe_b0
SHR r5,r5,8
MOVI r7,2
CMP r6,r7
JMP[EQ] @mbe_b0
SHR r5,r5,8
mbe_b0:
MOVI r6,255
BOOL.8 r5,r5,r6
ADD r1,r5,r0
CALL @mang_putc
LD r1,r0,#W_MI
ADD r1,r1,r13
ST r1,r0,#W_MI
JMP @mtb_name_l
mtb_done:
LD r1,r0,#W_MLEN
SUB r14,r14,r13
LD r15,r14,0
RET

; mtok_from_buf: r1=len -> NCC_TSAVE token from NCC_MANG/L_HASH
mtok_from_buf:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MT_LEN
; NCC_TSAVE is above the 20-bit immediate-offset range: use a base register
LA r4,#NCC_TSAVE
MOVI r2,3
ST r2,r4,#TK_KIND
ST r0,r4,#TK_VAL
LD r2,r0,#L_HASH
ST r2,r4,#TK_HASH
ST r1,r4,#TK_LEN
ST r0,r4,#TK_LINE
ST r0,r4,#TK_AUX
ADDI r3,r1,3
SHR r3,r3,2
LA r1,#NCC_TSAVE+#TK_TEXT
LA r2,#NCC_MANG
BCOPY r1,r2,r3
SUB r14,r14,r13
LD r15,r14,0
RET

; mtok_to_cur: r1=len -> current token from NCC_MANG/L_HASH
mtok_to_cur:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MT_LEN
MOVI r2,3
ST r2,r0,#W_TKA+#TK_KIND
ST r0,r0,#W_TKA+#TK_VAL
LD r2,r0,#L_HASH
ST r2,r0,#W_TKA+#TK_HASH
ST r1,r0,#W_TKA+#TK_LEN
ST r0,r0,#W_TKA+#TK_LINE
ADDI r3,r1,3
SHR r3,r3,2
LA r1,#W_TKA+#TK_TEXT
LA r2,#NCC_MANG
BCOPY r1,r2,r3
SUB r14,r14,r13
LD r15,r14,0
RET

; pfu_add_this: create the hidden first parameter "this" for a method
pfu_add_this:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#NCC_TSAVE
LA r2,#W_TKA
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LA r1,0x73696874
ST r1,r0,#W_TKA+#TK_TEXT
MOVI r1,4
ST r1,r0,#W_TKA+#TK_LEN
LA r1,0xDA2BD281
ST r1,r0,#W_TKA+#TK_HASH
MOVI r1,3
ST r1,r0,#W_TKA+#TK_KIND
ST r0,r0,#W_TKA+#TK_VAL
MOVI r1,#SK_LOCAL
CALL @sym_new_cur
ST r1,r0,#W_MT_SYM
ST r1,r0,#W_THIS_SYM
LD r1,r0,#W_METHODTYPE
CALL @ty_ptr
ST r1,r0,#W_MT_RET
CALL @ty_size
ST r1,r0,#W_MT_LEN
LD r1,r0,#W_MT_SYM
CALL @sym_entry
MOVI r2,208
ST r2,r1,#SY_AUX
LD r2,r0,#W_MT_RET
ST r2,r1,#SY_TYPE
LD r2,r0,#W_MT_LEN
ST r2,r1,#SY_SIZE
ST r0,r1,#SY_CLS
LA r1,#W_TKA
LA r2,#NCC_TSAVE
MOVI r3,#TKSZ
BCOPY r1,r2,r3
LD r2,r0,#W_FUNCARG
LD r3,r0,#W_FUNCNP
ADD r3,r3,r3
ADD r2,r2,r3
MOVI r3,208
ST r3,r2,0
LD r3,r0,#W_MT_RET
ST r3,r2,1
ADDI r2,r2,2
ST r2,r0,#W_PARAMP
LD r3,r0,#W_FUNCNP
ADD r3,r3,r13
ST r3,r0,#W_FUNCNP
MOVI r2,208
LD r3,r0,#W_MT_LEN
ADD r2,r2,r3
ST r2,r0,#W_LOCALB
SUB r14,r14,r13
LD r15,r14,0
RET


; p_method_define: r1=class type id, r2=return type; current token is the
; method name.  Mangles M<type>_<name>, installs it as the current token and
; runs p_func with the hidden this parameter.  Used for in-class definitions
; and out-of-line C::m definitions.
p_method_define:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_METHODTYPE
ST r2,r14,0
ADD r14,r14,r13
; W_METHODTYPE is the type id; rebuild the mangled token from it
LD r3,r0,#W_TKA+#TK_LEN
LA r2,#W_TKA+#TK_TEXT
CALL @mangle_to_buf
CALL @mtok_to_cur
LD r1,r0,#W_CTORDEF
CMP r1,r0
JMP[EQ] @pmd_noforce
MOVI r1,1
ST r1,r0,#W_FORCENEW
pmd_noforce:
SUB r14,r14,r13
LD r1,r14,0
CALL @p_func
ST r0,r0,#W_METHODTYPE
SUB r14,r14,r13
LD r15,r14,0
RET


; ---- deferred inline method parsing ---------------------------------
; snap_save: r1=dest (word addr) -> save lexer cursor + current/lookahead tokens
; layout: 0..4 L_WP,L_BI,L_LINE,L_TOKP,W_HAVE; 5..76 W_TKA; 77..148 W_TKB
snap_save:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SNAP_BASE
LD r2,r0,#L_WP
ST r2,r1,0
LD r2,r0,#L_BI
ST r2,r1,1
LD r2,r0,#L_LINE
ST r2,r1,2
LD r2,r0,#L_TOKP
ST r2,r1,3
LD r2,r0,#W_HAVE
ST r2,r1,4
LD r1,r0,#W_SNAP_BASE
ADDI r1,r1,5
LA r2,#W_TKA
CALL @tok_copy
LD r1,r0,#W_SNAP_BASE
ADDI r1,r1,77
LA r2,#W_TKB
CALL @tok_copy
SUB r14,r14,r13
LD r15,r14,0
RET

; snap_restore: r1=src
snap_restore:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_SNAP_BASE
LD r2,r1,0
ST r2,r0,#L_WP
LD r2,r1,1
ST r2,r0,#L_BI
LD r2,r1,2
ST r2,r0,#L_LINE
LD r2,r1,3
ST r2,r0,#L_TOKP
LD r2,r1,4
ST r2,r0,#W_HAVE
LA r1,#W_TKA
LD r2,r0,#W_SNAP_BASE
ADDI r2,r2,5
CALL @tok_copy
LA r1,#W_TKB
LD r2,r0,#W_SNAP_BASE
ADDI r2,r2,77
CALL @tok_copy
SUB r14,r14,r13
LD r15,r14,0
RET

; defer_skip_member: after snapshot, consume a member method/ctor from its
; name token through its matching body '}' or prototype ';' -> r1=1 def,0 proto
; defer_skip_ctor: constructor version of defer_skip_member that handles
; mem-initializer lists containing braced initializers before the body '{'
defer_skip_ctor:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
ST r0,r0,#W_DEFER_DEPTH
dsc_pl:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @dsc_bad
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @dsc_pnext
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @dsc_popen
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @dsc_pclose
JMP @dsc_pnext
dsc_popen:
LD r2,r0,#W_DEFER_DEPTH
ADD r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
JMP @dsc_pnext
dsc_pclose:
LD r2,r0,#W_DEFER_DEPTH
SUB r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
CMP r2,r0
JMP[NE] @dsc_pnext
CALL @p_adv
JMP @dsc_after_params
dsc_pnext:
CALL @p_adv
JMP @dsc_pl
dsc_after_params:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @dsc_bad
LD r1,r0,#W_TKA+1
MOVI r2,#P_COLON
CMP r1,r2
JMP[EQ] @dsc_colon
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @dsc_body
MOVI r2,#P_SEMI
CMP r1,r2
JMP[EQ] @dsc_semi
JMP @dsc_bad
dsc_colon:
CALL @p_adv
dsc_item:
; consume member/base identifier, then one balanced (...) or {...} group
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @dsc_bad
CALL @p_adv
ST r0,r0,#W_DEFER_DEPTH
dsc_args:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @dsc_bad
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @dsc_anext
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @dsc_ainc
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @dsc_ainc
MOVI r2,#P_LBRACK
CMP r1,r2
JMP[EQ] @dsc_ainc
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @dsc_adec
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[EQ] @dsc_adec
MOVI r2,#P_RBRACK
CMP r1,r2
JMP[EQ] @dsc_adec
JMP @dsc_anext
dsc_ainc:
LD r2,r0,#W_DEFER_DEPTH
ADD r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
JMP @dsc_anext
dsc_adec:
LD r2,r0,#W_DEFER_DEPTH
SUB r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
CMP r2,r0
JMP[NE] @dsc_anext
CALL @p_adv
JMP @dsc_after_item
dsc_anext:
CALL @p_adv
JMP @dsc_args
dsc_after_item:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @dsc_bad
LD r1,r0,#W_TKA+1
MOVI r2,#P_COMMA
CMP r1,r2
JMP[EQ] @dsc_comma
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @dsc_body
MOVI r2,#P_SEMI
CMP r1,r2
JMP[EQ] @dsc_semi
JMP @dsc_bad
dsc_comma:
CALL @p_adv
JMP @dsc_item
dsc_body:
ST r0,r0,#W_DEFER_DEPTH
dsc_body_l:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @dsc_bad
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @dsc_body_next
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @dsc_body_rb
LD r2,r0,#W_DEFER_DEPTH
ADD r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
JMP @dsc_body_next
dsc_body_rb:
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[NE] @dsc_body_next
LD r2,r0,#W_DEFER_DEPTH
CMP r2,r0
JMP[EQ] @dsc_body_next
SUB r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
CMP r2,r0
JMP[NE] @dsc_body_next
CALL @p_adv
MOVI r1,1
JMP @dsc_d
dsc_body_next:
CALL @p_adv
JMP @dsc_body_l
dsc_semi:
CALL @p_adv
MOVI r1,0
JMP @dsc_d
dsc_bad:
MOVI r1,23
CALL @p_err
dsc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

defer_skip_member:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_DEFER_KINDS
MOVI r2,1
CMP r1,r2
JMP[NE] @dsm_generic
CALL @defer_skip_ctor
JMP @dsm_d
dsm_generic:
CALL @p_adv
ST r0,r0,#W_DEFER_DEPTH
dsm_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @dsm_next
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @dsm_rb
LD r2,r0,#W_DEFER_DEPTH
ADD r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
JMP @dsm_next
dsm_rb:
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[NE] @dsm_semi
LD r2,r0,#W_DEFER_DEPTH
CMP r2,r0
JMP[EQ] @dsm_next
SUB r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
CMP r2,r0
JMP[NE] @dsm_next
CALL @p_adv
MOVI r1,1
JMP @dsm_d
dsm_semi:
MOVI r2,#P_SEMI
CMP r1,r2
JMP[NE] @dsm_next
LD r2,r0,#W_DEFER_DEPTH
CMP r2,r0
JMP[NE] @dsm_next
CALL @p_adv
MOVI r1,0
JMP @dsm_d
dsm_next:
CALL @p_adv
JMP @dsm_l
dsm_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; skip_func_body_tokens: current token is ':' or '{'; skip balanced body.
skip_func_body_tokens:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_DEFER_DEPTH
sfb_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @sfb_next
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @sfb_rb
LD r2,r0,#W_DEFER_DEPTH
ADD r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
JMP @sfb_next
sfb_rb:
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[NE] @sfb_next
LD r2,r0,#W_DEFER_DEPTH
CMP r2,r0
JMP[EQ] @sfb_next
SUB r2,r2,r13
ST r2,r0,#W_DEFER_DEPTH
CMP r2,r0
JMP[NE] @sfb_next
CALL @p_adv
JMP @sfb_d
sfb_next:
CALL @p_adv
JMP @sfb_l
sfb_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; defer_member_begin: r1=kind(0 method,1 ctor,2 dtor), r2=class type,
; r3=return type, r4=access; current parser state is at the member name token.
defer_member_begin:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_DEFER_KINDS
ST r2,r0,#W_DEFER_CLS
ST r3,r0,#W_DEFER_RET
ST r4,r0,#W_DEFER_ACC
LD r1,r0,#W_DEFER_N
MOVI r2,#NCC_DEFERMAX
CMP r1,r2
JMP[LT] @dmb_room
MOVI r1,27
CALL @p_err
dmb_room:
; entry = NCC_DEFER + n*160
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_DEFER
ADD r2,r3,r2
ST r2,r0,#W_DEFER_ENT
ADD r1,r2,r0
CALL @snap_save
LD r2,r0,#W_DEFER_ENT
LD r1,r0,#W_DEFER_CLS
ST r1,r2,149
LD r1,r0,#W_DEFER_RET
ST r1,r2,150
LD r1,r0,#W_DEFER_ACC
ST r1,r2,151
LD r1,r0,#W_DEFER_KINDS
ST r1,r2,152
LD r1,r0,#W_VIRT_DECL
ST r1,r2,155
LD r3,r0,#W_DECL_EXPLICIT
ST r3,r2,156
CALL @defer_skip_member
LD r2,r0,#W_DEFER_ENT
ST r1,r2,153
LD r1,r0,#W_DEFER_N
ADD r1,r1,r13
ST r1,r0,#W_DEFER_N
SUB r14,r14,r13
LD r15,r14,0
RET

; defer_replay: r1=class type; two-pass replay of deferred inline methods
defer_replay:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_DEFER_CLS
; save outer parser token/lexer state
LA r1,#NCC_DSNAPOUT
CALL @snap_save
; save parser context globals to NCC_DSAVE
LA r3,#NCC_DSAVE
LD r2,r0,#W_STRUCTID
ST r2,r3,0
LD r2,r0,#W_ACCESS
ST r2,r3,1
LD r2,r0,#W_SSPKIND
ST r2,r3,2
LD r2,r0,#W_MEMBP
ST r2,r3,3
LD r2,r0,#W_SMEM
ST r2,r3,4
LD r2,r0,#W_SNMEM
ST r2,r3,5
LD r2,r0,#W_SDOWN
ST r2,r3,6
LD r2,r0,#W_SSIZE
ST r2,r3,7
LD r2,r0,#W_SALIGN
ST r2,r3,8
LD r2,r0,#W_STRUCTKIND
ST r2,r3,9
LD r2,r0,#W_SCLASS
ST r2,r3,10
LD r2,r0,#W_ANON_OFF
ST r2,r3,11
LD r2,r0,#W_SCOPEID
ST r2,r3,12
LD r2,r0,#W_NEXTSCOPE
ST r2,r3,13
LD r2,r0,#W_LOCALB
ST r2,r3,14
LD r2,r0,#W_FRAMEB
ST r2,r3,15
LD r2,r0,#W_LOOPN
ST r2,r3,16
LD r2,r0,#W_GOTO_N
ST r2,r3,17
LD r1,r0,#W_DEFER_N
ST r1,r0,#W_DEFER_TOTAL
; during replay the active class context is the replay class
LD r1,r0,#W_DEFER_CLS
ST r1,r0,#W_STRUCTID
; ---------- phase 1: register signatures for every deferred member ----
ST r0,r0,#W_DEFER_I
pdr_p1_l:
LD r1,r0,#W_DEFER_I
LD r2,r0,#W_DEFER_TOTAL
CMP r1,r2
JMP[GE] @pdr_p1_done
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_DEFER
ADD r2,r3,r2
ST r2,r0,#W_DEFER_ENT
ADD r1,r2,r0
CALL @snap_restore
LD r2,r0,#W_DEFER_ENT
LD r1,r2,149
ST r1,r0,#W_DEFER_MTY
LD r1,r2,150
ST r1,r0,#W_DEFER_MRET
LD r1,r2,151
ST r1,r0,#W_DEFER_MACC
LD r1,r2,152
ST r1,r0,#W_DEFER_MKIND
MOVI r1,1
ST r1,r0,#W_DEFER_SIG
LD r1,r0,#W_DEFER_MKIND
ST r1,r0,#W_DEFKIND
ST r0,r0,#W_CTORDEF
ST r0,r0,#W_NO_THIS
MOVI r2,3
CMP r1,r2
JMP[NE] @pdr_p1_not_static
MOVI r2,1
ST r2,r0,#W_NO_THIS
pdr_p1_not_static:
LD r1,r0,#W_DEFER_MKIND
MOVI r2,1
CMP r1,r2
JMP[NE] @pdr_p1_noctor
MOVI r2,1
ST r2,r0,#W_CTORDEF
pdr_p1_noctor:
; force a fresh symbol for every deferred member signature so overloads
; remain distinct
MOVI r1,1
ST r1,r0,#W_FORCENEW
LD r1,r0,#W_DEFER_MTY
LD r2,r0,#W_DEFER_MRET
CALL @p_method_define
ST r0,r0,#W_DEFER_SIG
ST r0,r0,#W_DEFKIND
ST r0,r0,#W_CTORDEF
ST r0,r0,#W_FORCENEW
LD r1,r0,#W_LASTFUNC
LD r2,r0,#W_DEFER_ENT
ST r1,r2,154
CALL @sym_entry
LD r2,r0,#W_DEFER_MACC
ST r2,r1,#SY_CLS
LD r2,r0,#W_DEFER_ENT
LD r2,r2,156
CMP r2,r0
JMP[EQ] @pdr_p1_noexp
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
pdr_p1_noexp:
LD r1,r0,#W_DEFER_I
ADD r1,r1,r13
ST r1,r0,#W_DEFER_I
JMP @pdr_p1_l
pdr_p1_done:
; finalize virtual slots/override markers before method bodies are emitted
LD r1,r0,#W_DEFER_CLS
LD r2,r0,#W_DEFER_TOTAL
CALL @virt_finalize_class
; ---------- phase 2: emit bodies for definitions ----------------------
ST r0,r0,#W_DEFER_I
pdr_p2_l:
LD r1,r0,#W_DEFER_I
LD r2,r0,#W_DEFER_TOTAL
CMP r1,r2
JMP[GE] @pdr_p2_done
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_DEFER
ADD r2,r3,r2
ST r2,r0,#W_DEFER_ENT
LD r3,r2,153
CMP r3,r0
JMP[EQ] @pdr_p2_next
ADD r1,r2,r0
CALL @snap_restore
LD r2,r0,#W_DEFER_ENT
LD r1,r2,149
ST r1,r0,#W_DEFER_MTY
LD r1,r2,150
ST r1,r0,#W_DEFER_MRET
LD r1,r2,151
ST r1,r0,#W_DEFER_MACC
LD r1,r2,152
ST r1,r0,#W_DEFER_MKIND
ST r0,r0,#W_DEFER_SIG
LD r1,r0,#W_DEFER_MKIND
ST r1,r0,#W_DEFKIND
ST r0,r0,#W_CTORDEF
ST r0,r0,#W_FORCENEW
ST r0,r0,#W_NO_THIS
MOVI r2,3
CMP r1,r2
JMP[NE] @pdr_p2_not_static
MOVI r2,1
ST r2,r0,#W_NO_THIS
pdr_p2_not_static:
LD r2,r0,#W_DEFER_ENT
LD r1,r2,154
ST r1,r0,#W_PRESET_SYM
LD r1,r0,#W_DEFER_MTY
LD r2,r0,#W_DEFER_MRET
CALL @p_method_define
ST r0,r0,#W_DEFKIND
ST r0,r0,#W_CTORDEF
ST r0,r0,#W_PRESET_SYM
LD r1,r0,#W_LASTFUNC
CALL @sym_entry
LD r2,r0,#W_DEFER_MACC
ST r2,r1,#SY_CLS
pdr_p2_next:
LD r1,r0,#W_DEFER_I
ADD r1,r1,r13
ST r1,r0,#W_DEFER_I
JMP @pdr_p2_l
pdr_p2_done:
; restore outer parser token/lexer state and context globals
LA r1,#NCC_DSNAPOUT
CALL @snap_restore
LA r3,#NCC_DSAVE
LD r2,r3,0
ST r2,r0,#W_STRUCTID
LD r2,r3,1
ST r2,r0,#W_ACCESS
LD r2,r3,2
ST r2,r0,#W_SSPKIND
LD r2,r3,3
ST r2,r0,#W_MEMBP
LD r2,r3,4
ST r2,r0,#W_SMEM
LD r2,r3,5
ST r2,r0,#W_SNMEM
LD r2,r3,6
ST r2,r0,#W_SDOWN
LD r2,r3,7
ST r2,r0,#W_SSIZE
LD r2,r3,8
ST r2,r0,#W_SALIGN
LD r2,r3,9
ST r2,r0,#W_STRUCTKIND
LD r2,r3,10
ST r2,r0,#W_SCLASS
LD r2,r3,11
ST r2,r0,#W_ANON_OFF
LD r2,r3,12
ST r2,r0,#W_SCOPEID
LD r2,r3,13
ST r2,r0,#W_NEXTSCOPE
LD r2,r3,14
ST r2,r0,#W_LOCALB
LD r2,r3,15
ST r2,r0,#W_FRAMEB
LD r2,r3,16
ST r2,r0,#W_LOOPN
LD r2,r3,17
ST r2,r0,#W_GOTO_N
ST r0,r0,#W_DEFER_N
ST r0,r0,#W_DEFER_SIG
ST r0,r0,#W_DEFER_DEPTH
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- C++ constructors and destructors ---------------------------------
; ctor/dtor symbols are mangled M<type>_ctor and M<type>_dtor; the parser
; synthesizes the "ctor"/"dtor" name token and reuses p_method_define.

; pss_friend_decl: parse friend class/struct or friend function declaration
pss_friend_decl:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @pfd_func
LD r1,r0,#W_TKA+1
MOVI r2,#KW_CLASS
CMP r1,r2
JMP[EQ] @pfd_class
MOVI r2,#KW_STRUCT
CMP r1,r2
JMP[EQ] @pfd_class
MOVI r2,#KW_UNION
CMP r1,r2
JMP[EQ] @pfd_class
JMP @pfd_func
pfd_class:
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[EQ] @pfd_class_name
MOVI r1,23
CALL @p_err
pfd_class_name:
MOVI r1,0
LD r2,r0,#W_TKA+2
LD r3,r0,#W_TKA+3
CALL @friend_add
CALL @p_adv
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
JMP @pfd_d
; friend_func_has_body: current token is a function name identifier ->
; r1=1 when the matching parameter list is followed by '{'.
friend_func_has_body:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_lex_save
CALL @p_adv
ST r0,r0,#W_FR_HASBODY
ST r0,r0,#W_FRDEF_I
ffhb_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @ffhb_next
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @ffhb_inc
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @ffhb_dec
JMP @ffhb_next
ffhb_inc:
LD r1,r0,#W_FRDEF_I
ADD r1,r1,r13
ST r1,r0,#W_FRDEF_I
JMP @ffhb_next
ffhb_dec:
LD r1,r0,#W_FRDEF_I
SUB r1,r1,r13
ST r1,r0,#W_FRDEF_I
CMP r1,r0
JMP[NE] @ffhb_next
; consumed matching ')': advance to following token and check '{'
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @ffhb_done
LD r1,r0,#W_TKA+1
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[NE] @ffhb_done
MOVI r1,1
ST r1,r0,#W_FR_HASBODY
JMP @ffhb_done
ffhb_next:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @ffhb_done
CALL @p_adv
JMP @ffhb_l
ffhb_done:
CALL @p_lex_restore
LD r1,r0,#W_FR_HASBODY
SUB r14,r14,r13
LD r15,r14,0
RET

pfd_func:
CALL @p_typespec
CALL @p_ptr_suffix
ST r1,r0,#W_FR_RET
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pfd_func_bad
CALL @p_opname
CMP r1,r0
JMP[NE] @pfd_func_name
JMP @pfd_func_ident
pfd_func_bad:
MOVI r1,23
CALL @p_err
pfd_func_ident:
pfd_func_name:
MOVI r1,1
LD r2,r0,#W_TKA+2
LD r3,r0,#W_TKA+3
CALL @friend_add
CALL @friend_func_has_body
ST r1,r0,#W_FR_HASBODY
CMP r1,r0
JMP[EQ] @pfd_func_proto
; inline friend definition: snapshot at name token for deferred body replay
LD r1,r0,#W_FRDEF_N
MOVI r2,#NCC_FRDEFMAX
CMP r1,r2
JMP[LT] @pfd_fr_room
MOVI r1,27
CALL @p_err
pfd_fr_room:
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_FRDEF
ADD r2,r3,r2
ST r2,r0,#W_FR_RECADDR
ADD r1,r1,r13
ST r1,r0,#W_FRDEF_N
LD r1,r0,#W_FR_RECADDR
CALL @snap_save
LD r2,r0,#W_FR_RECADDR
LD r1,r0,#W_FR_RET
ST r1,r2,149
pfd_func_proto:
ST r0,r0,#W_METHODTYPE
ST r0,r0,#W_NO_THIS
ST r0,r0,#W_PRESET_SYM
MOVI r1,1
ST r1,r0,#W_DEFER_SIG
LD r1,r0,#W_FR_RET
CALL @p_func
ST r0,r0,#W_DEFER_SIG
LD r1,r0,#W_FR_HASBODY
CMP r1,r0
JMP[EQ] @pfd_d
LD r2,r0,#W_FR_RECADDR
LD r1,r0,#W_LASTFUNC
ST r1,r2,151
JMP @pfd_d
pfd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; friend_replay: replay deferred inline friend definitions after the class
; completes (and after method defer_replay registered/emitted members).
friend_replay:
ST r15,r14,0
ADD r14,r14,r13
LA r1,#NCC_FRSOUT
CALL @snap_save
LA r3,#NCC_FRSAVE
LD r2,r0,#W_STRUCTID
ST r2,r3,0
LD r2,r0,#W_ACCESS
ST r2,r3,1
LD r2,r0,#W_SSPKIND
ST r2,r3,2
LD r2,r0,#W_MEMBP
ST r2,r3,3
LD r2,r0,#W_SMEM
ST r2,r3,4
LD r2,r0,#W_SNMEM
ST r2,r3,5
LD r2,r0,#W_SDOWN
ST r2,r3,6
LD r2,r0,#W_SSIZE
ST r2,r3,7
LD r2,r0,#W_SALIGN
ST r2,r3,8
LD r2,r0,#W_STRUCTKIND
ST r2,r3,9
LD r2,r0,#W_SCLASS
ST r2,r3,10
LD r2,r0,#W_ANON_OFF
ST r2,r3,11
LD r2,r0,#W_SCOPEID
ST r2,r3,12
LD r2,r0,#W_NEXTSCOPE
ST r2,r3,13
LD r2,r0,#W_LOCALB
ST r2,r3,14
LD r2,r0,#W_FRAMEB
ST r2,r3,15
LD r2,r0,#W_LOOPN
ST r2,r3,16
LD r2,r0,#W_GOTO_N
ST r2,r3,17
LD r2,r0,#W_CURTHIS
ST r2,r3,18
LD r2,r0,#W_FUNCSYM
ST r2,r3,19
ST r0,r0,#W_FRDEF_I
frr_l:
LD r1,r0,#W_FRDEF_I
LD r2,r0,#W_FRDEF_N
CMP r1,r2
JMP[GE] @frr_done
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_FRDEF
ADD r2,r3,r2
ST r2,r0,#W_FR_RECADDR
ADD r1,r2,r0
CALL @snap_restore
LD r2,r0,#W_FR_RECADDR
LD r1,r2,151
ST r1,r0,#W_PRESET_SYM
ST r0,r0,#W_METHODTYPE
ST r0,r0,#W_NO_THIS
ST r0,r0,#W_DEFER_SIG
ST r0,r0,#W_FORCENEW
LD r1,r2,149
CALL @p_func
LD r1,r0,#W_FRDEF_I
ADD r1,r1,r13
ST r1,r0,#W_FRDEF_I
JMP @frr_l
frr_done:
LA r1,#NCC_FRSOUT
CALL @snap_restore
LA r3,#NCC_FRSAVE
LD r2,r3,0
ST r2,r0,#W_STRUCTID
LD r2,r3,1
ST r2,r0,#W_ACCESS
LD r2,r3,2
ST r2,r0,#W_SSPKIND
LD r2,r3,3
ST r2,r0,#W_MEMBP
LD r2,r3,4
ST r2,r0,#W_SMEM
LD r2,r3,5
ST r2,r0,#W_SNMEM
LD r2,r3,6
ST r2,r0,#W_SDOWN
LD r2,r3,7
ST r2,r0,#W_SSIZE
LD r2,r3,8
ST r2,r0,#W_SALIGN
LD r2,r3,9
ST r2,r0,#W_STRUCTKIND
LD r2,r3,10
ST r2,r0,#W_SCLASS
LD r2,r3,11
ST r2,r0,#W_ANON_OFF
LD r2,r3,12
ST r2,r0,#W_SCOPEID
LD r2,r3,13
ST r2,r0,#W_NEXTSCOPE
LD r2,r3,14
ST r2,r0,#W_LOCALB
LD r2,r3,15
ST r2,r0,#W_FRAMEB
LD r2,r3,16
ST r2,r0,#W_LOOPN
LD r2,r3,17
ST r2,r0,#W_GOTO_N
LD r2,r3,18
ST r2,r0,#W_CURTHIS
LD r2,r3,19
ST r2,r0,#W_FUNCSYM
ST r0,r0,#W_FRDEF_N
ST r0,r0,#W_PRESET_SYM
ST r0,r0,#W_DEFER_SIG
ST r0,r0,#W_FORCENEW
SUB r14,r14,r13
LD r15,r14,0
RET

; pss_ctor_try: in a class body, recognize ClassName(...) and ~ClassName(...)
pss_ctor_try:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[EQ] @pctt_tilde
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pctt_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pctt_no
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pctt_no
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pctt_no
CALL @sym_entry
LD r1,r1,#SY_TYPE
LD r2,r0,#W_STRUCTID
CMP r1,r2
JMP[NE] @pctt_no
LA r1,0x726F7463
ST r1,r0,#W_TKA+#TK_TEXT
MOVI r1,4
ST r1,r0,#W_TKA+#TK_LEN
MOVI r1,3
ST r1,r0,#W_TKA+#TK_KIND
ST r0,r0,#W_TKA+#TK_VAL
; defer inline definitions/prototypes until the class is complete
LD r1,r0,#W_SSDEPTH
MOVI r2,1
CMP r1,r2
JMP[NE] @pctt_ctor_direct
MOVI r1,1
LD r2,r0,#W_STRUCTID
MOVI r3,#T_VOID
LD r4,r0,#W_ACCESS
CALL @defer_member_begin
JMP @pctt_ret1
pctt_ctor_direct:
LD r1,r0,#W_STRUCTID
MOVI r2,#T_VOID
MOVI r1,1
ST r1,r0,#W_CTORDEF
ST r1,r0,#W_DEFKIND
LD r1,r0,#W_STRUCTID
MOVI r2,#T_VOID
CALL @p_method_define
ST r0,r0,#W_CTORDEF
ST r0,r0,#W_DEFKIND
JMP @pctt_access
pctt_tilde:
LD r1,r0,#W_TKA+1
MOVI r2,#P_TILDE
CMP r1,r2
JMP[NE] @pctt_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pctt_no
CALL @p_adv
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pctt_bad
CALL @sym_entry
LD r1,r1,#SY_TYPE
LD r2,r0,#W_STRUCTID
CMP r1,r2
JMP[NE] @pctt_bad
LA r1,0x726F7464
ST r1,r0,#W_TKA+#TK_TEXT
MOVI r1,4
ST r1,r0,#W_TKA+#TK_LEN
MOVI r1,3
ST r1,r0,#W_TKA+#TK_KIND
ST r0,r0,#W_TKA+#TK_VAL
LD r1,r0,#W_SSDEPTH
MOVI r2,1
CMP r1,r2
JMP[NE] @pctt_dtor_direct
MOVI r1,2
LD r2,r0,#W_STRUCTID
MOVI r3,#T_VOID
LD r4,r0,#W_ACCESS
CALL @defer_member_begin
JMP @pctt_ret1
pctt_dtor_direct:
LD r1,r0,#W_STRUCTID
MOVI r2,#T_VOID
MOVI r3,2
ST r3,r0,#W_DEFKIND
CALL @p_method_define
ST r0,r0,#W_DEFKIND
pctt_access:
LD r1,r0,#W_LASTFUNC
CALL @sym_entry
LD r2,r0,#W_ACCESS
ST r2,r1,#SY_CLS
LD r2,r0,#W_DECL_EXPLICIT
CMP r2,r0
JMP[EQ] @pctt_acc_noexp
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
pctt_acc_noexp:
MOVI r1,1
JMP @pctt_d
pctt_ret1:
MOVI r1,1
JMP @pctt_d
pctt_bad:
MOVI r1,23
CALL @p_err
pctt_no:
MOVI r1,0
pctt_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; p_ctor_outofline: current token is "::" after a Class type specifier.
; Parses Class::Class(...) and Class::~Class(...) definitions.
p_ctor_outofline:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pco_not_conv
LA r2,@ncc_s_operator
CALL @tok_is_str
CMP r1,r0
JMP[NE] @pco_convop
pco_not_conv:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[EQ] @pco_tilde
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pco_bad
CALL @sym_entry
LD r1,r1,#SY_TYPE
LD r2,r0,#W_DECLBASE
CMP r1,r2
JMP[NE] @pco_bad
LA r1,0x726F7463
ST r1,r0,#W_TKA+#TK_TEXT
MOVI r1,4
ST r1,r0,#W_TKA+#TK_LEN
MOVI r1,3
ST r1,r0,#W_TKA+#TK_KIND
ST r0,r0,#W_TKA+#TK_VAL
MOVI r1,1
ST r1,r0,#W_CTORDEF
ST r1,r0,#W_DEFKIND
LD r1,r0,#W_DECLBASE
MOVI r2,#T_VOID
CALL @p_method_define
ST r0,r0,#W_CTORDEF
ST r0,r0,#W_DEFKIND
JMP @pco_d
pco_tilde:
LD r1,r0,#W_TKA+1
MOVI r2,#P_TILDE
CMP r1,r2
JMP[NE] @pco_bad
CALL @p_adv
MOVI r1,#SK_TYPE
CALL @sym_find_cur
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pco_bad
CALL @sym_entry
LD r1,r1,#SY_TYPE
LD r2,r0,#W_DECLBASE
CMP r1,r2
JMP[NE] @pco_bad
LA r1,0x726F7464
ST r1,r0,#W_TKA+#TK_TEXT
MOVI r1,4
ST r1,r0,#W_TKA+#TK_LEN
MOVI r1,3
ST r1,r0,#W_TKA+#TK_KIND
ST r0,r0,#W_TKA+#TK_VAL
MOVI r1,1
ST r1,r0,#W_CTORDEF
LD r1,r0,#W_DECLBASE
MOVI r2,#T_VOID
MOVI r3,2
ST r3,r0,#W_DEFKIND
CALL @p_method_define
ST r0,r0,#W_CTORDEF
ST r0,r0,#W_DEFKIND
JMP @pco_d
pco_convop:
CALL @p_adv
CALL @p_typespec
ST r1,r0,#W_STYPE
CALL @p_ptr_suffix
ST r1,r0,#W_STYPE
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pco_bad
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pco_bad
LA r1,#W_TKB
LA r2,#W_TKA
CALL @tok_copy
LD r1,r0,#W_STYPE
CALL @conv_res_add
LD r1,r0,#W_STYPE
CALL @conv_tok_set
MOVI r1,1
ST r1,r0,#W_HAVE
ST r0,r0,#W_CTORDEF
ST r0,r0,#W_DEFKIND
LD r1,r0,#W_DECLBASE
LD r2,r0,#W_STYPE
CALL @p_method_define
ST r0,r0,#W_DEFKIND
ST r0,r0,#W_CTORDEF
JMP @pco_d
pco_bad:
MOVI r1,23
CALL @p_err
pco_d:
SUB r14,r14,r13
LD r15,r14,0
RET



; reg_local_dtor: register a function-scope object whose class has a dtor.
; Called with the local's symbol pushed at [r14-1]; only auto locals.
reg_local_dtor:
ST r15,r14,0
ADD r14,r14,r13
ADDI r3,r14,-2
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_CLS
CMP r2,r0
JMP[NE] @rld_d
LD r2,r1,#SY_TYPE
ST r2,r0,#W_CTOR_TY
LD r2,r1,#SY_AUX
ST r2,r0,#W_CTOR_OFF
MOVI r1,1
ST r1,r0,#W_CLEAN_CNT
; arrays: count elements and use the base type
LD r1,r0,#W_CTOR_TY
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @rld_chkst
LD r1,r0,#W_CTOR_TY
CALL @ty_count
ST r1,r0,#W_CLEAN_CNT
LD r1,r0,#W_CTOR_TY
CALL @ty_base
ST r1,r0,#W_CTOR_TY
rld_chkst:
LD r1,r0,#W_CTOR_TY
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @rld_d
LD r1,r0,#W_CTOR_TY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @rld_implicit
LD r1,r0,#W_CTOR_OFF
LD r2,r0,#W_CTOR_TY
LD r3,r0,#W_CLEAN_CNT
CALL @clean_append
JMP @rld_d
rld_implicit:
; no user destructor: register destructors for class-typed members
LD r1,r0,#W_CTOR_TY
CALL @ty_size
ST r1,r0,#W_RD_SZ
LD r1,r0,#W_CTOR_TY
ST r1,r0,#W_RD_TY
LD r1,r0,#W_CTOR_OFF
ST r1,r0,#W_RD_BASE
LD r1,r0,#W_CLEAN_CNT
ST r1,r0,#W_RD_CNT
ST r0,r0,#W_RD_I
rld_imp_l:
LD r1,r0,#W_RD_I
LD r2,r0,#W_RD_CNT
CMP r1,r2
JMP[GE] @rld_d
LD r2,r0,#W_RD_SZ
MUL r2,r1,r2
LD r3,r0,#W_RD_BASE
ADD r2,r2,r3
ADD r1,r2,r0
LD r2,r0,#W_RD_TY
CALL @local_append_dtors
LD r1,r0,#W_RD_I
ADD r1,r1,r13
ST r1,r0,#W_RD_I
JMP @rld_imp_l
rld_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_cleanups: call destructors for entries [BASE, N) newest-first.
emit_cleanups:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CLEAN_N
ST r1,r0,#W_CLEAN_I
ecl_l:
LD r1,r0,#W_CLEAN_I
LD r2,r0,#W_CLEAN_STOP
CMP r1,r2
JMP[LE] @ecl_d
SUB r1,r1,r13
ST r1,r0,#W_CLEAN_I
; entry = NCC_CLEAN + index*3
ADD r2,r1,r1
ADD r2,r2,r1
LA r3,#NCC_CLEAN
ADD r3,r3,r2
; count 0 marks an extended-temporary cleanup sentinel: offset is the
; NCC_XTEMPS record index and destruction reuses temp_flush's guarded path
LD r2,r3,2
CMP r2,r0
JMP[NE] @ecl_normal
LD r4,r3,0
SHL r5,r4,2
ADD r5,r5,r4
ADD r5,r5,r4
LA r6,#NCC_XTEMPS
ADD r5,r6,r5
LA r6,#NCC_TEMPS
LD r1,r5,0
ST r1,r6,0
LD r1,r5,1
ST r1,r6,1
LD r1,r5,2
ST r1,r6,2
LD r1,r5,3
ST r1,r6,3
LD r1,r5,4
ST r1,r6,4
LD r1,r5,5
ST r1,r6,5
MOVI r1,1
ST r1,r0,#W_TMPN
CALL @temp_flush
JMP @ecl_l
ecl_normal:
LD r2,r3,0
ST r2,r0,#W_CLEAN_OFF
LD r2,r3,1
ST r2,r0,#W_CTOR_TY
LD r2,r3,2
ST r2,r0,#W_CLEAN_CNT
LD r1,r0,#W_CTOR_TY
MOVI r2,1
MOVI r3,0
CALL @sym_ctor_lookup
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @ecl_l
ST r1,r0,#W_CTOR_SYM
LD r1,r0,#W_CTOR_TY
CALL @ty_size
ST r1,r0,#W_CLEAN_ESZ
LD r1,r0,#W_CLEAN_CNT
SUB r1,r1,r13
ST r1,r0,#W_CLEAN_J
ecl_el:
LD r1,r0,#W_CLEAN_J
CMPS r1,r0
JMP[LT] @ecl_l
LD r2,r0,#W_CLEAN_J
LD r3,r0,#W_CLEAN_ESZ
MUL r2,r2,r3
LD r3,r0,#W_CLEAN_OFF
ADD r2,r2,r3
ST r2,r0,#W_CTOR_OFF
LD r1,r0,#W_CTOR_OFF
CALL @emit_this_off
LD r2,r0,#W_CTOR_SYM
MOVI r3,2
SHL r3,r3,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
LD r1,r0,#W_CLEAN_J
SUB r1,r1,r13
ST r1,r0,#W_CLEAN_J
JMP @ecl_el
ecl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; sym_ctor_lookup: r1=class type id, r2=0 ctor / 1 dtor, r3=arity
; (-1 = any) -> r1=symbol index or -1.  Constructors share one mangled
; name, so the scan matches the hidden-this signature (SY_NP = 1 + arity).
sym_ctor_lookup:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CTOR_TY
ST r2,r0,#W_CTOR_KIND
ST r3,r0,#W_CTOR_ARITY
LA r4,#NCC_TSAVE+#TK_TEXT
CMP r2,r0
JMP[NE] @scl_dtor
LA r1,0x726F7463
JMP @scl_put
scl_dtor:
LA r1,0x726F7464
scl_put:
ST r1,r4,0
LD r1,r0,#W_CTOR_TY
ADD r2,r4,r0
MOVI r3,4
CALL @mangle_to_buf
CALL @mtok_from_buf
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#W_CTOR_IDX
scl_scan:
LD r1,r0,#W_CTOR_IDX
CMPS r1,r0
JMP[LT] @scl_no
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_KIND
MOVI r5,#SK_FUNC
CMP r4,r5
JMP[NE] @scl_next
LD r4,r3,#SY_HASH
LD r5,r0,#L_HASH
CMP r4,r5
JMP[NE] @scl_next
ADD r1,r3,r0
LA r4,#NCC_TSAVE
LA r2,#NCC_TSAVE+#TK_TEXT
LD r3,r4,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @scl_next
LD r2,r0,#W_CTOR_ARITY
CMPS r2,r0
JMP[LT] @scl_hit
LD r1,r0,#W_CTOR_IDX
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
LD r4,r3,#SY_NP
ADD r2,r2,r13
CMP r4,r2
JMP[NE] @scl_next
scl_hit:
LD r1,r0,#W_CTOR_IDX
ST r1,r0,#W_CTOR_SYM
CALL @sym_entry
LD r2,r1,#SY_CLS
CMP r2,r0
JMP[EQ] @scl_ok
LD r2,r0,#W_CTOR_TY
LD r3,r0,#W_CURTHIS
CMP r2,r3
JMP[EQ] @scl_ok
LD r1,r0,#W_CTOR_TY
CALL @friend_allowed
CMP r1,r0
JMP[NE] @scl_ok
MOVI r1,88
CALL @p_err
scl_ok:
LD r1,r0,#W_CTOR_SYM
JMP @scl_d
scl_next:
LD r1,r0,#W_CTOR_IDX
SUB r1,r1,r13
ST r1,r0,#W_CTOR_IDX
JMP @scl_scan
scl_no:
MOVI r1,0xFFFF
SHL r1,r1,16
ADDI r1,r1,-1
scl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_this_off: r1=frame offset -> push this pointer pair
emit_this_off:
ST r15,r14,0
ADD r14,r14,r13
CALL @px_addr_l
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
SUB r14,r14,r13
LD r15,r14,0
RET

; lookahead_arg_count: current token is '(' or '{' -> number of top-level
; arguments up to the matching close delimiter, without consuming input.
lookahead_arg_count:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_lex_save
ST r0,r0,#W_CTA_DEPTH
ST r0,r0,#W_CTA_CNT
ST r0,r0,#W_CTA_HAS
CALL @p_adv
lac_l:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @lac_endchk
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @lac_set_has
LD r1,r0,#W_TKA+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[EQ] @lac_open
MOVI r2,#P_LBRACK
CMP r1,r2
JMP[EQ] @lac_open
MOVI r2,#P_LBRACE
CMP r1,r2
JMP[EQ] @lac_open
LD r3,r0,#W_CTA_DEPTH
CMP r3,r0
JMP[NE] @lac_close_nested
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @lac_endchk
MOVI r2,#P_RBRACK
CMP r1,r2
JMP[EQ] @lac_endchk
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[EQ] @lac_endchk
JMP @lac_set_has
lac_close_nested:
MOVI r2,#P_RPAREN
CMP r1,r2
JMP[EQ] @lac_dec
MOVI r2,#P_RBRACK
CMP r1,r2
JMP[EQ] @lac_dec
MOVI r2,#P_RBRACE
CMP r1,r2
JMP[EQ] @lac_dec
JMP @lac_set_has
lac_open:
LD r1,r0,#W_CTA_DEPTH
ADD r1,r1,r13
ST r1,r0,#W_CTA_DEPTH
MOVI r1,1
ST r1,r0,#W_CTA_HAS
JMP @lac_next
lac_dec:
LD r1,r0,#W_CTA_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_CTA_DEPTH
MOVI r1,1
ST r1,r0,#W_CTA_HAS
JMP @lac_next
lac_set_has:
; top-level comma separates arguments
LD r3,r0,#W_CTA_DEPTH
CMP r3,r0
JMP[NE] @lac_mark_has
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @lac_mark_has
LD r1,r0,#W_TKA+1
MOVI r2,#P_COMMA
CMP r1,r2
JMP[NE] @lac_mark_has
LD r1,r0,#W_CTA_CNT
ADD r1,r1,r13
ST r1,r0,#W_CTA_CNT
ST r0,r0,#W_CTA_HAS
JMP @lac_next
lac_mark_has:
MOVI r1,1
ST r1,r0,#W_CTA_HAS
lac_next:
CALL @p_adv
JMP @lac_l
lac_endchk:
LD r1,r0,#W_CTA_HAS
CMP r1,r0
JMP[EQ] @lac_finish
LD r1,r0,#W_CTA_CNT
ADD r1,r1,r13
ST r1,r0,#W_CTA_CNT
lac_finish:
CALL @p_lex_restore
LD r1,r0,#W_CTA_CNT
SUB r14,r14,r13
LD r15,r14,0
RET

; ctor_arg_uniform_ref: r1=class type, r2=arity, r3=arg index ->
; r1=1 when every matching constructor symbol of that arity has a TY_REF
; parameter at that index (so argument emission can pass an address pair).
ctor_arg_uniform_ref:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_CTA_CLS
ST r2,r0,#W_CTA_N
ST r3,r0,#W_CTA_K
ST r0,r0,#W_CTA_TYPE
ST r0,r0,#W_CTA_DIFF
LA r4,#NCC_TSAVE+#TK_TEXT
LA r1,0x726F7463
ST r1,r4,0
LD r1,r0,#W_CTA_CLS
ADD r2,r4,r0
MOVI r3,4
CALL @mangle_to_buf
CALL @mtok_from_buf
ST r0,r0,#W_CTA_FOUND
MOVI r1,1
ST r1,r0,#W_CTA_REF
LD r1,r0,#W_SYMUSED
SUB r1,r1,r13
ST r1,r0,#W_CTA_IDX
caur_l:
LD r1,r0,#W_CTA_IDX
CMPS r1,r0
JMP[LT] @caur_done
SHL r3,r1,4
LA r4,#NCC_SYMB
ADD r3,r3,r4
ST r3,r0,#W_CTA_ENT
LD r4,r3,#SY_KIND
MOVI r5,#SK_FUNC
CMP r4,r5
JMP[NE] @caur_next
LD r4,r3,#SY_HASH
LD r5,r0,#L_HASH
CMP r4,r5
JMP[NE] @caur_next
ADD r1,r3,r0
LA r4,#NCC_TSAVE
LA r2,#NCC_TSAVE+#TK_TEXT
LD r3,r4,#TK_LEN
CALL @sym_name_eq
CMP r1,r0
JMP[EQ] @caur_next
LD r1,r0,#W_CTA_ENT
LD r4,r1,#SY_NP
LD r5,r0,#W_CTA_N
ADD r5,r5,r13
CMP r4,r5
JMP[NE] @caur_next
MOVI r1,1
ST r1,r0,#W_CTA_FOUND
LD r1,r0,#W_CTA_K
ADD r1,r1,r13
SHL r1,r1,1
ADDI r1,r1,1
LD r2,r0,#W_CTA_ENT
LD r2,r2,#SY_ARG
ADD r2,r2,r1
LD r1,r2,0
ST r1,r0,#W_CTA_CUR
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @caur_nonref
; all matching constructors take references; remember a common parameter
; type when they agree so base-conversion access can be checked later.
; Once two matching constructors differ, keep the common type unset so a
; later constructor cannot re-establish a spurious uniform parameter type.
LD r1,r0,#W_CTA_DIFF
CMP r1,r0
JMP[NE] @caur_next
LD r1,r0,#W_CTA_TYPE
CMP r1,r0
JMP[NE] @caur_have_type
LD r1,r0,#W_CTA_CUR
ST r1,r0,#W_CTA_TYPE
JMP @caur_next
caur_have_type:
LD r1,r0,#W_CTA_TYPE
LD r2,r0,#W_CTA_CUR
CMP r1,r2
JMP[EQ] @caur_next
ST r0,r0,#W_CTA_TYPE
MOVI r1,1
ST r1,r0,#W_CTA_DIFF
JMP @caur_next
caur_nonref:
ST r0,r0,#W_CTA_REF
JMP @caur_done
caur_next:
LD r1,r0,#W_CTA_IDX
SUB r1,r1,r13
ST r1,r0,#W_CTA_IDX
JMP @caur_l
caur_done:
LD r1,r0,#W_CTA_FOUND
CMP r1,r0
JMP[EQ] @caur_no
LD r1,r0,#W_CTA_REF
JMP @caur_d
caur_no:
MOVI r1,0
caur_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ctarg_record: r1=argument type -> append to current depth type array
ctarg_record:
ST r15,r14,0
ADD r14,r14,r13
CALL @ty_arg_encode
LD r2,r0,#W_CTOR_DEPTH
SUB r2,r2,r13
LA r3,#NCC_CTARGC
ADD r3,r3,r2
LD r4,r3,0
MOVI r5,32
CMP r4,r5
JMP[GE] @ctar_d
SHL r5,r2,5
ADD r5,r5,r4
LA r6,#NCC_CTARGS
ADD r6,r6,r5
ST r1,r6,0
ADD r4,r4,r13
ST r4,r3,0
ctar_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ctor_snap_ptr: r1=depth index -> r1=NCC_CTORSNAP base for that depth
ctor_snap_ptr:
SHL r2,r1,7
SHL r3,r1,5
ADD r2,r2,r3
LA r3,#NCC_CTORSNAP
ADD r1,r3,r2
RET

; cta_rtyp_set/get: per-depth selected constructor parameter type scratch
cta_rtyp_set:
LD r2,r0,#W_CTOR_DEPTH
SUB r2,r2,r13
LA r3,#NCC_CTA_RTYP
ADD r3,r3,r2
ST r1,r3,0
RET
cta_rtyp_get:
LD r2,r0,#W_CTOR_DEPTH
SUB r2,r2,r13
LA r3,#NCC_CTA_RTYP
ADD r3,r3,r2
LD r1,r3,0
RET

; cta_sym_set/get: per-depth selected constructor symbol scratch
cta_sym_set:
LD r2,r0,#W_CTOR_DEPTH
SUB r2,r2,r13
LA r3,#NCC_CTA_SYM
ADD r3,r3,r2
ST r1,r3,0
RET
cta_sym_get:
LD r2,r0,#W_CTOR_DEPTH
SUB r2,r2,r13
LA r3,#NCC_CTA_SYM
ADD r3,r3,r2
LD r1,r3,0
RET

; class_value_slice / ctor_arg_class_slice: r1=target class, r2=source type
; -> 1 after adjusting the class-value address on the eval stack to the
; accessible base subobject when source derives from target.  Far lvalue
; address pairs are adjusted then reduced to a one-word object address;
; result type/depth state is updated to the target class.
class_value_slice:
ctor_arg_class_slice:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -5 r15, -4 target, -3 source, -2 target-ptr, -1 source-ptr
ADDI r3,r14,-4
LD r1,r3,0
ADDI r3,r14,-3
LD r2,r3,0
CMP r1,r2
JMP[EQ] @cacs_no
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @cacs_tgt_ok
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @cacs_no
cacs_tgt_ok:
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @cacs_no
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-4
LD r2,r3,0
CALL @class_derives_from
CMP r1,r0
JMP[EQ] @cacs_no
; pointer types carry the same base-specifier accessibility rule
ADDI r3,r14,-4
LD r1,r3,0
CALL @ty_ptr
ADDI r3,r14,-2
ST r1,r3,0
ADDI r3,r14,-3
LD r1,r3,0
CALL @ty_ptr
ADDI r3,r14,-1
ST r1,r3,0
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @base_conv_check
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @base_conv_offset
LD r2,r0,#W_LVAL
MOVI r3,2
CMP r2,r3
JMP[EQ] @cacs_pair
; one-word object address (near lvalue or class value): add offset directly
CMP r1,r0
JMP[EQ] @cacs_one_norm
ADD r2,r1,r0
LA r1,#I_PUSH
CALL @ir_emit
LA r1,#I_ADD
CALL @ir_op
cacs_one_norm:
MOVI r1,1
ST r1,r0,#W_LVAL
JMP @cacs_yes
cacs_pair:
; far lvalue address pair: adjust low word, then drop high word so the
; by-value class value is a one-word object address
CMP r1,r0
JMP[EQ] @cacs_pair_pop
CALL @emit_pair_add_offset
cacs_pair_pop:
LA r1,#I_POP
CALL @ir_op
MOVI r1,1
ST r1,r0,#W_LVAL
cacs_yes:
ADDI r3,r14,-4
LD r1,r3,0
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
MOVI r1,1
JMP @cacs_d
cacs_no:
MOVI r1,0
cacs_d:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; p_ctor_args_emit: current token is "("; this pair already on the stack.
; Parses arguments, resolves the constructor by arity and emits the call.
p_ctor_args_emit:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CTOR_TY
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,2
ST r1,r14,0
ADD r14,r14,r13
; third slot: nesting depth for argument-type arrays
LD r1,r0,#W_CTOR_DEPTH
ST r1,r14,0
ADD r14,r14,r13
; snapshot parser/IR/frame/temp state for optional selected-parameter reparse
LD r1,r0,#W_CTOR_DEPTH
CALL @ctor_snap_ptr
CALL @snap_save
LD r1,r0,#W_CTOR_DEPTH
CALL @ctor_snap_ptr
LD r2,r0,#W_IRPC
ST r2,r1,149
LD r2,r0,#W_LOCALB
ST r2,r1,150
LD r2,r0,#W_GLOBP
ST r2,r1,151
LD r2,r0,#W_TMPN
ST r2,r1,152
LD r2,r0,#W_XT_N
ST r2,r1,153
LD r2,r0,#W_TG_N
ST r2,r1,154
LD r2,r0,#W_GUARD_N
ST r2,r1,155
LD r2,r0,#W_CLEAN_N
ST r2,r1,156
LD r2,r0,#W_STRP
ST r2,r1,157
; per-depth flags: bit0 reparse, bit1 brace delimiter
LD r2,r0,#W_CTOR_DEPTH
LA r3,#NCC_CTA_FLAGS
ADD r3,r3,r2
LD r4,r0,#W_CTOR_BRACE
CMP r4,r0
JMP[EQ] @pca_flags_nobrace
MOVI r4,2
ST r4,r3,0
JMP @pca_flags_done
pca_flags_nobrace:
ST r0,r3,0
pca_flags_done:
LA r3,#NCC_CTA_SYM
ADD r3,r3,r2
ST r0,r3,0
; clear arg count for this depth
LA r3,#NCC_CTARGC
ADD r3,r3,r2
ST r0,r3,0
; count arguments by lookahead and remember arity/arg index for this depth
CALL @lookahead_arg_count
LD r2,r0,#W_CTOR_DEPTH
LA r3,#NCC_CTA_ARITY
ADD r3,r3,r2
ST r1,r3,0
LA r3,#NCC_CTA_ARGI
ADD r3,r3,r2
ST r0,r3,0
ADD r2,r2,r13
ST r2,r0,#W_CTOR_DEPTH
; open delimiter: '(' normally, '{' for list-initialization
LD r1,r0,#W_CTOR_BRACE
CMP r1,r0
JMP[NE] @pca_open_brace
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
JMP @pca_open_done
pca_open_brace:
MOVI r1,#P_LBRACE
MOVI r2,20
CALL @p_expect_p
pca_open_done:
; empty argument list?
LD r1,r0,#W_CTOR_BRACE
CMP r1,r0
JMP[NE] @pca_chk_brace
MOVI r1,#P_RPAREN
JMP @pca_chk_tok
pca_chk_brace:
MOVI r1,#P_RBRACE
pca_chk_tok:
CALL @p_at_p
CMP r1,r0
JMP[NE] @pca_done
pca_l:
; selected-parameter reparse pass?
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r2,#NCC_CTA_FLAGS
ADD r2,r2,r1
LD r3,r2,0
MOVI r4,1
BOOL.8 r3,r3,r4
CMP r3,r0
JMP[NE] @pcr_l
; if every matching constructor of this arity takes a reference at this
; argument index, bind and pass the argument address pair directly
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r2,#NCC_CTA_ARITY
ADD r2,r2,r1
LD r2,r2,0
LA r3,#NCC_CTA_ARGI
ADD r3,r3,r1
LD r3,r3,0
ADDI r4,r14,-3
LD r1,r4,0
CALL @ctor_arg_uniform_ref
CMP r1,r0
JMP[EQ] @pca_norm_arg
; save uniform ref parameter type for this constructor-call depth
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r2,#NCC_CTA_RTYP
ADD r2,r2,r1
LD r3,r0,#W_CTA_TYPE
ST r3,r2,0
JMP @pca_ref_arg
pca_norm_arg:
CALL @p_assign
CALL @p_emit_rv
LD r1,r0,#W_ETYPE
CALL @ctarg_record
JMP @pca_arg_after_rec
pca_ref_arg:
CALL @p_assign
LD r1,r0,#W_ETYPE
CALL @ctarg_record
; effective target reference type: common uniform parameter type, or the
; selected constructor's reference parameter when overloaded constructors
; have differing reference parameter types
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r2,#NCC_CTA_RTYP
ADD r2,r2,r1
LD r1,r2,0
ST r1,r0,#W_PCA_RTYP
CMP r1,r0
JMP[NE] @pca_ref_have_ty
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r2,#NCC_CTARGC
ADD r2,r2,r1
LD r3,r2,0
LA r2,#NCC_CTA_ARITY
ADD r2,r2,r1
LD r4,r2,0
CMP r3,r4
JMP[NE] @pca_ref_have_ty
SHL r6,r1,5
LA r4,#NCC_CTARGS
ADD r4,r4,r6
ADDI r6,r14,-3
LD r1,r6,0
MOVI r2,0
CALL @sym_ctor_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @pca_ref_have_ty
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r3,#NCC_CTA_ARGI
ADD r3,r3,r1
LD r3,r3,0
SHL r3,r3,1
ADDI r3,r3,3
ADD r2,r2,r3
LD r1,r2,0
ST r1,r0,#W_PCA_RTYP
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pca_ref_have_ty
ST r0,r0,#W_PCA_RTYP
pca_ref_have_ty:
; resolve conversion-operator vs converting-constructor ambiguity
LD r1,r0,#W_PCA_RTYP
CMP r1,r0
JMP[EQ] @pca_ref_noop
LD r2,r0,#W_LTYPE
CALL @conv_path_guard
MOVI r2,2
CMP r1,r2
JMP[EQ] @pca_ref_noop
LD r1,r0,#W_PCA_RTYP
LD r2,r0,#W_LTYPE
CALL @try_user_conv_op
pca_ref_noop:
; lvalue scalar/pointer/class needing conversion to the target reference base
LD r1,r0,#W_PCA_RTYP
CALL @ref_arg_lvalue_convert
CMPS r1,r0
JMP[GT] @pca_ref_conv_temp
JMP[LT] @pca_ref_err
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @pca_ref_need_temp
LD r1,r0,#W_PCA_RTYP
CALL @ref_lvalue_bind_ok
CMP r1,r0
JMP[NE] @pca_ref_ok
JMP @pca_ref_err
pca_ref_need_temp:
; non-lvalue argument: materialize an addressable temporary of the selected
; reference base (or the argument's own type when unresolved)
LD r1,r0,#W_PCA_RTYP
CMP r1,r0
JMP[NE] @pca_ref_mat_typed
LD r1,r0,#W_ETYPE
CALL @ty_ref
pca_ref_mat_typed:
CALL @ref_arg_materialize
CMP r1,r0
JMP[NE] @pca_ref_conv_temp
pca_ref_err:
MOVI r1,85
CALL @p_err
pca_ref_conv_temp:
; a materialized temporary is a prvalue for rvalue-reference matching
MOVI r1,1
ST r1,r0,#W_ARG_RVAL
pca_ref_ok:
; class-reference conversions may change the argument type (conversion
; operator or converting constructor); update the recorded type.  Scalar
; targets keep their original argument type so standard conversion scoring
; still sees the source type.
LD r1,r0,#W_PCA_RTYP
CMP r1,r0
JMP[EQ] @pca_ref_rec_done
LD r1,r0,#W_PCA_RTYP
CALL @ty_base
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pca_ref_rec_do
MOVI r2,#TY_UNION
CMP r1,r2
JMP[NE] @pca_ref_rec_done
pca_ref_rec_do:
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r3,#NCC_CTARGC
ADD r3,r3,r1
LD r4,r3,0
CMP r4,r0
JMP[EQ] @pca_ref_rec_done
SUB r4,r4,r13
SHL r2,r1,5
ADD r2,r2,r4
LA r3,#NCC_CTARGS
ADD r3,r3,r2
ADD r7,r3,r0
LD r1,r0,#W_ETYPE
CALL @ty_arg_encode
ST r1,r7,0
pca_ref_rec_done:
LD r1,r0,#W_PCA_RTYP
CMP r1,r0
JMP[EQ] @pca_ref_chk_done
LD r2,r0,#W_LTYPE
CALL @base_conv_check
pca_ref_chk_done:
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @pca_ref_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pca_ref_pair:
LD r1,r0,#W_PCA_RTYP
CMP r1,r0
JMP[EQ] @pca_ref_nooff
LD r2,r0,#W_LTYPE
CALL @base_conv_offset
CALL @emit_pair_add_offset
pca_ref_nooff:
LD r1,r0,#W_LTYPE
CALL @ty_base
CALL @ty_ptr
ST r1,r0,#W_ETYPE
ST r0,r0,#W_LVAL
JMP @pca_arg_after_rec
; second pass: parse argument and convert to selected constructor parameter
pcr_l:
CALL @cta_sym_get
ST r1,r0,#W_CTOR_SYM
LD r1,r0,#W_CTOR_SYM
CALL @sym_entry
LD r1,r1,#SY_ARG
ST r1,r0,#W_CR_PARS
LD r2,r0,#W_CTOR_DEPTH
SUB r2,r2,r13
LA r3,#NCC_CTA_ARGI
ADD r3,r3,r2
LD r3,r3,0
SHL r4,r3,1
ADDI r4,r4,3
ADD r1,r1,r4
LD r1,r1,0
CALL @cta_rtyp_set
CALL @p_assign
CALL @cta_rtyp_get
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pcr_ref
; by-value class/scalar conversion to the selected parameter type
CALL @cta_rtyp_get
CALL @try_refconv_lvalue_cast
CMP r1,r0
JMP[NE] @pcr_words
CALL @p_emit_rv
CALL @cta_rtyp_get
LD r2,r0,#W_ETYPE
CMP r1,r2
JMP[EQ] @pcr_setty
CALL @ctor_arg_class_slice
CMP r1,r0
JMP[NE] @pcr_setty
CALL @cta_rtyp_get
CALL @px_cast_stack
; a class-involved conversion must actually have produced the target type
CALL @cta_rtyp_get
LD r2,r0,#W_ETYPE
CMP r1,r2
JMP[EQ] @pcr_setty
CALL @cta_rtyp_get
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pcr_badconv
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pcr_badconv
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pcr_badconv
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pcr_badconv
JMP @pcr_setty
pcr_badconv:
MOVI r1,41
CALL @p_err
pcr_setty:
CALL @cta_rtyp_get
ST r1,r0,#W_ETYPE
ST r1,r0,#W_LTYPE
pcr_words:
JMP @pca_arg_after_rec
pcr_ref:
CALL @cta_rtyp_get
ST r1,r0,#W_PCA_RTYP
JMP @pca_ref_have_ty

pca_arg_after_rec:
; restore brace delimiter flag for current depth after nested constructor calls
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r2,#NCC_CTA_FLAGS
ADD r2,r2,r1
LD r2,r2,0
MOVI r3,2
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @pca_arg_brace0
MOVI r2,1
ST r2,r0,#W_CTOR_BRACE
JMP @pca_arg_brace_done
pca_arg_brace0:
ST r0,r0,#W_CTOR_BRACE
pca_arg_brace_done:
; class-typed arguments are passed as address pairs for reference params
LD r1,r0,#W_ETYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[EQ] @pca_struct_arg
MOVI r2,#TY_UNION
CMP r1,r2
JMP[EQ] @pca_struct_arg
LD r1,r0,#W_ETYPE
CALL @mt_words
JMP @pca_words_ok
pca_struct_arg:
; class by-value parameters use a one-word object address; a far lvalue
; arrives as a low-first pair, so drop its high word
LD r1,r0,#W_LVAL
MOVI r2,2
CMP r1,r2
JMP[NE] @pca_struct_pair
LA r1,#I_POP
CALL @ir_op
pca_struct_pair:
MOVI r1,1
pca_words_ok:
ADDI r3,r14,-2
LD r2,r3,0
ADD r2,r2,r1
ST r2,r3,0
; advance argument index for this constructor-call depth
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r2,#NCC_CTA_ARGI
ADD r2,r2,r1
LD r3,r2,0
ADD r3,r3,r13
ST r3,r2,0
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pca_done
; braced-init-list allows a trailing comma before the closing brace
LD r1,r0,#W_CTOR_BRACE
CMP r1,r0
JMP[EQ] @pca_l
MOVI r1,#P_RBRACE
CALL @p_at_p
CMP r1,r0
JMP[NE] @pca_done
JMP @pca_l
pca_done:
; close delimiter
LD r1,r0,#W_CTOR_BRACE
CMP r1,r0
JMP[NE] @pca_close_brace
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
JMP @pca_close_done
pca_close_brace:
MOVI r1,#P_RBRACE
MOVI r2,35
CALL @p_expect_p
pca_close_done:
; reparsed selected-parameter pass already chose and checked the constructor
ADDI r3,r14,-1
LD r1,r3,0
LA r2,#NCC_CTA_FLAGS
ADD r2,r2,r1
LD r2,r2,0
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @pca_resolve
LA r2,#NCC_CTA_SYM
ADD r2,r2,r1
LD r1,r2,0
ST r1,r0,#W_CTOR_SYM
JMP @pca_emit_call
pca_resolve:
; resolve overload by explicit argument types
ADDI r3,r14,-3
LD r1,r3,0
ADDI r3,r14,-1
LD r4,r3,0
LA r5,#NCC_CTARGC
ADD r5,r5,r4
LD r3,r5,0
SHL r2,r4,5
LA r5,#NCC_CTARGS
ADD r5,r5,r2
ADD r4,r5,r0
MOVI r2,0
CALL @sym_ctor_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @pca_have
MOVI r1,41
CALL @p_err
pca_have:
ST r1,r0,#W_CTOR_SYM
CALL @cta_sym_set
; copy-list initialization contexts reject explicit constructors
LD r2,r0,#W_CTOR_NOEXP
CMP r2,r0
JMP[EQ] @pca_exp_ok
LD r1,r0,#W_CTOR_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @pca_exp_ok
MOVI r1,93
CALL @p_err
pca_exp_ok:
ADDI r3,r14,-3
LD r1,r3,0
CALL @check_not_abstract
; determine whether any by-value parameter differs from the recorded argument
ST r0,r0,#W_CR_NEED
ST r0,r0,#W_CR_I
LD r1,r0,#W_CTOR_SYM
CALL @sym_entry
LD r1,r1,#SY_ARG
ST r1,r0,#W_CR_PARS
pca_chk_l:
LD r1,r0,#W_CR_I
ADDI r3,r14,-1
LD r2,r3,0
LA r3,#NCC_CTA_ARITY
ADD r3,r3,r2
LD r2,r3,0
CMP r1,r2
JMP[GE] @pca_chk_done
LD r2,r0,#W_CR_PARS
SHL r3,r1,1
ADDI r3,r3,3
ADD r2,r2,r3
LD r2,r2,0
ST r2,r0,#W_CR_PTY
LD r1,r2
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @pca_chk_next
LD r1,r0,#W_CR_I
ADDI r3,r14,-1
LD r4,r3,0
SHL r4,r4,5
LA r5,#NCC_CTARGS
ADD r5,r5,r4
ADD r5,r5,r1
LD r4,r5,0
LA r5,0x1FFFFFFF
BOOL.8 r4,r4,r5
LD r2,r0,#W_CR_PTY
CMP r4,r2
JMP[EQ] @pca_chk_next
MOVI r1,1
ST r1,r0,#W_CR_NEED
JMP @pca_chk_done
pca_chk_next:
LD r1,r0,#W_CR_I
ADD r1,r1,r13
ST r1,r0,#W_CR_I
JMP @pca_chk_l
pca_chk_done:
LD r1,r0,#W_CR_NEED
CMP r1,r0
JMP[EQ] @pca_emit_call
; restore parser/IR/frame/temp state and reparse with selected parameters
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
CALL @ctor_snap_ptr
CALL @snap_restore
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
CALL @ctor_snap_ptr
LD r2,r1,149
ST r2,r0,#W_IRPC
LD r2,r1,150
ST r2,r0,#W_LOCALB
LD r2,r1,151
ST r2,r0,#W_GLOBP
LD r2,r1,152
ST r2,r0,#W_TMPN
LD r2,r1,153
ST r2,r0,#W_XT_N
LD r2,r1,154
ST r2,r0,#W_TG_N
LD r2,r1,155
ST r2,r0,#W_GUARD_N
LD r2,r1,156
ST r2,r0,#W_CLEAN_N
LD r2,r1,157
ST r2,r0,#W_STRP
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
LA r2,#NCC_CTA_FLAGS
ADD r2,r2,r1
LD r3,r2,0
MOVI r4,2
BOOL.8 r5,r3,r4
CMP r5,r0
JMP[EQ] @pca_rb0
MOVI r5,1
ST r5,r0,#W_CTOR_BRACE
JMP @pca_rb1
pca_rb0:
ST r0,r0,#W_CTOR_BRACE
pca_rb1:
MOVI r4,1
BOOL.14 r3,r3,r4
ST r3,r2,0
LA r2,#NCC_CTA_ARGI
ADD r2,r2,r1
ST r0,r2,0
LA r2,#NCC_CTARGC
ADD r2,r2,r1
ST r0,r2,0
LA r2,#NCC_CTA_RTYP
ADD r2,r2,r1
ST r0,r2,0
MOVI r2,2
ADDI r3,r14,-2
ST r2,r3,0
LD r1,r0,#W_CTOR_BRACE
CMP r1,r0
JMP[NE] @pca_ropen_brace
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
JMP @pca_ropen_done
pca_ropen_brace:
MOVI r1,#P_LBRACE
MOVI r2,20
CALL @p_expect_p
pca_ropen_done:
JMP @pcr_l
pca_emit_call:
ADDI r3,r14,-2
LD r2,r3,0
LD r3,r0,#W_CTOR_SYM
SHL r2,r2,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
LA r1,#I_POP
CALL @ir_op
LD r1,r0,#W_CTOR_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_CTOR_DEPTH
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; pss_method_try: called after p_ptr_suffix in a member declaration.
; Current token is IDENT and peek is "(": parse an in-class method.
pss_method_try:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pssmt_no
; "operator()" is an operator name, not a method called "operator"
LA r2,@ncc_s_operator
CALL @tok_is_str
CMP r1,r0
JMP[NE] @pssmt_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pssmt_no
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pssmt_no
LD r1,r0,#W_STRUCTID
CMP r1,r0
JMP[EQ] @pssmt_no
LD r3,r0,#W_TKA+#TK_LEN
MOVI r2,48
CMP r3,r2
JMP[GT] @pssmt_no
LD r1,r0,#W_SSDEPTH
MOVI r2,1
CMP r1,r2
JMP[NE] @pssmt_direct
; static method definitions use deferred kind 3 (no hidden this)
MOVI r1,0
LD r2,r0,#W_SCLASS
MOVI r3,1
CMP r2,r3
JMP[NE] @pssmt_kind_set
MOVI r1,3
pssmt_kind_set:
LD r2,r0,#W_STRUCTID
LD r3,r0,#W_STYPE
LD r4,r0,#W_ACCESS
CALL @defer_member_begin
MOVI r1,1
JMP @pssmt_d
pssmt_direct:
LD r1,r0,#W_SCLASS
MOVI r2,1
CMP r1,r2
JMP[NE] @pssmt_direct_norm
MOVI r1,1
ST r1,r0,#W_NO_THIS
pssmt_direct_norm:
LD r1,r0,#W_STRUCTID
LD r2,r0,#W_STYPE
CALL @p_method_define
LD r1,r0,#W_LASTFUNC
CALL @sym_entry
LD r2,r0,#W_ACCESS
ST r2,r1,#SY_CLS
MOVI r1,1
JMP @pssmt_d
pssmt_no:
MOVI r1,0
pssmt_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mt_words: r1=type -> r1=words on the eval stack
mt_words:
ST r15,r14,0
ADD r14,r14,r13
CALL @ty_kind
MOVI r2,1
MOVI r3,#TY_LL
CMP r1,r3
JMP[EQ] @mtw_two
MOVI r3,#TY_PTR
CMP r1,r3
JMP[EQ] @mtw_two
MOVI r3,#TY_REF
CMP r1,r3
JMP[EQ] @mtw_two
MOVI r3,#TY_DOUBLE
CMP r1,r3
JMP[EQ] @mtw_two
JMP @mtw_d
mtw_two:
MOVI r2,2
mtw_d:
ADD r1,r2,r0
SUB r14,r14,r13
LD r15,r14,0
RET

; mt_lookup: r1=type id, current token = method name -> 1 if found
; (searches the single-inheritance base chain; base subobject is at offset 0)
; mt_search: recursive method lookup over the base graph. r1=class type;
; accumulates matches in W_MTS_COUNT and records the first in W_MT_*.
mt_search:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r0,r14,0
ADD r14,r14,r13
; slots: -3 r15, -2 class, -1 base loop index
ADDI r3,r14,-2
LD r1,r3,0
CMP r1,r0
JMP[EQ] @mts_d
LD r3,r0,#W_TKA+#TK_LEN
MOVI r2,48
CMP r3,r2
JMP[GT] @mts_bases
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_MT_TYID
LD r3,r0,#W_TKA+#TK_LEN
LA r2,#W_TKA+#TK_TEXT
CALL @mangle_to_buf
CALL @mtok_from_buf
MOVI r1,#SK_FUNC
LA r2,#NCC_TSAVE
LD r3,r0,#W_MT_RCCONST
MOVI r4,2
CMP r3,r4
JMP[EQ] @mts_find_cv
MOVI r4,3
CMP r3,r4
JMP[EQ] @mts_find_cv
CALL @sym_find_tok
JMP @mts_find_done
mts_find_cv:
CALL @sym_find_tok_cv
mts_find_done:
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[EQ] @mts_bases
ST r1,r0,#W_MTS_SYM
CALL @sym_entry
LD r1,r1,#SY_TYPE
ST r1,r0,#W_MTS_RET
LD r1,r0,#W_MTS_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x40000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @mts_st1
MOVI r3,0
JMP @mts_stset
mts_st1:
MOVI r3,1
mts_stset:
ST r3,r0,#W_MTS_STATIC
; method access: compose base inheritance specifiers with method access
LD r1,r0,#W_MTS_SYM
CALL @sym_entry
LD r3,r1,#SY_CLS
LD r1,r0,#W_MT_LOOKUP
ADDI r2,r14,-2
LD r2,r2,0
CALL @effective_member_access
ST r1,r0,#W_EA_PACK
SHR r2,r1,24
CMP r2,r0
JMP[EQ] @mts_acc_ok
ST r2,r0,#W_EA_LVL
LA r3,0xFFFFFF
BOOL.8 r1,r1,r3
ST r1,r0,#W_EA_OWN
LD r2,r0,#W_CURTHIS
LD r3,r0,#W_EA_OWN
CMP r2,r3
JMP[EQ] @mts_acc_ok
LD r1,r0,#W_EA_OWN
CALL @friend_allowed
CMP r1,r0
JMP[NE] @mts_acc_ok
LD r1,r0,#W_EA_LVL
MOVI r2,2
CMP r1,r2
JMP[NE] @mts_acc_bad
LD r1,r0,#W_CURTHIS
LD r2,r0,#W_EA_OWN
CALL @class_derives_from
CMP r1,r0
JMP[NE] @mts_acc_ok
mts_acc_bad:
LD r2,r0,#W_CV_PROBE
CMP r2,r0
JMP[NE] @mts_acc_ok
LD r2,r0,#W_CTL_PROBE
CMP r2,r0
JMP[NE] @mts_acc_ok
MOVI r1,88
CALL @p_err
mts_acc_ok:
LD r1,r0,#W_MTS_COUNT
CMP r1,r0
JMP[NE] @mts_count
LD r1,r0,#W_MTS_SYM
ST r1,r0,#W_MT_SYM
LD r1,r0,#W_MTS_RET
ST r1,r0,#W_MT_RET
LD r1,r0,#W_MTS_STATIC
ST r1,r0,#W_MT_STATIC
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_MT_SCAN
mts_count:
LD r1,r0,#W_MTS_COUNT
ADD r1,r1,r13
ST r1,r0,#W_MTS_COUNT
JMP @mts_d
mts_bases:
ADDI r3,r14,-1
ST r0,r3,0
mts_base_l:
ADDI r3,r14,-2
LD r1,r3,0
CALL @base_count
ADDI r3,r14,-1
LD r2,r3,0
CMP r2,r1
JMP[GE] @mts_d
ADDI r3,r14,-2
LD r1,r3,0
ADDI r3,r14,-1
LD r2,r3,0
CALL @base_rec
CMP r1,r0
JMP[EQ] @mts_d
LD r1,r1,0
CALL @mt_search
ADDI r3,r14,-1
LD r1,r3,0
ADD r1,r1,r13
ST r1,r3,0
JMP @mts_base_l
mts_d:
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; mt_lookup: r1=type id, current token = method name -> 1 if found
; Searches the class and all direct/indirect bases; reports ambiguity.
mt_lookup:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_MT_LOOKUP
ST r1,r0,#W_MT_SCAN
ST r0,r0,#W_MT_STATIC
ST r0,r0,#W_MTS_COUNT
LD r1,r0,#W_MT_LOOKUP
CALL @mt_search
LD r1,r0,#W_MTS_COUNT
CMP r1,r0
JMP[EQ] @mtl_no
MOVI r2,1
CMP r1,r2
JMP[GT] @mtl_ambig
MOVI r1,1
JMP @mtl_d
mtl_ambig:
LD r1,r0,#W_CV_PROBE
CMP r1,r0
JMP[NE] @mtl_probe_yes
LD r1,r0,#W_CTL_PROBE
CMP r1,r0
JMP[NE] @mtl_probe_yes
MOVI r1,91
CALL @p_err
JMP @mtl_no
mtl_probe_yes:
MOVI r1,1
JMP @mtl_d
mtl_no:
MOVI r1,0
mtl_d:
SUB r14,r14,r13
LD r15,r14,0
RET
; mt_args_emit: from the "(" after a method name, parse arguments, emit the
; call with the leading this word(s), and type the result.
mt_args_emit:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MT_SYM
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MT_RET
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MT_WORDS
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MT_WORDS
ST r1,r0,#W_MT_LEAD
; snapshot parser/IR/frame state for optional argument-conversion reparse
LA r1,#NCC_MSAVE
CALL @snap_save
LA r3,#NCC_MSAVE
LD r1,r0,#W_IRPC
ST r1,r3,149
LD r1,r0,#W_LOCALB
ST r1,r3,150
LD r1,r0,#W_GLOBP
ST r1,r3,151
; preserve the mangled method token produced by mt_lookup at this call depth
LD r1,r0,#W_MT_DEPTH
MOVI r2,16
CMP r1,r2
JMP[LT] @mta_depth_ok
MOVI r1,16
CALL @p_err
mta_depth_ok:
; remember receiver static class type and receiver value category
LD r1,r0,#W_MT_DEPTH
LA r2,#NCC_METHV
ADD r2,r2,r1
LD r3,r0,#W_MT_LOOKUP
ST r3,r2,0
LD r1,r0,#W_MT_DEPTH
LA r2,#NCC_METHRV
ADD r2,r2,r1
LD r3,r0,#W_MT_RVCUR
ST r3,r2,0
LD r1,r0,#W_MT_DEPTH
LA r2,#NCC_METHRC
ADD r2,r2,r1
LD r3,r0,#W_MT_RCCONST
ST r3,r2,0
LD r1,r0,#W_MT_DEPTH
SHL r2,r1,7
LA r3,#NCC_METHTOK
ADD r2,r3,r2
ST r2,r0,#W_MLT_TOK
ADD r1,r2,r0
LA r2,#NCC_TSAVE
CALL @tok_copy
LD r1,r0,#W_MT_DEPTH
LA r2,#NCC_MARGC
ADD r2,r2,r1
ST r0,r2,0
ADD r1,r1,r13
ST r1,r0,#W_MT_DEPTH
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @mta_done
mta_l:
CALL @p_assign
CALL @p_emit_rv
; record argument type for overload resolution
LD r1,r0,#W_MT_DEPTH
SUB r1,r1,r13
LA r2,#NCC_MARGC
ADD r2,r2,r1
LD r3,r2,0
MOVI r4,32
CMP r3,r4
JMP[GE] @mta_rec_done
SHL r4,r1,5
ADD r4,r4,r3
LA r5,#NCC_MARGS
ADD r5,r5,r4
LD r1,r0,#W_ETYPE
CALL @ty_arg_encode
ST r1,r5,0
ADD r3,r3,r13
ST r3,r2,0
mta_rec_done:
LD r1,r0,#W_ETYPE
CALL @mt_words
ADDI r3,r14,-1
LD r2,r3,0
ADD r2,r2,r1
ST r2,r3,0
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @mta_l
mta_done:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
; restore receiver value category for typed method overload resolution
LD r1,r0,#W_MT_DEPTH
SUB r1,r1,r13
LA r2,#NCC_METHRV
ADD r2,r2,r1
LD r3,r2,0
ST r3,r0,#W_MT_RVCUR
LD r1,r0,#W_MT_DEPTH
SUB r1,r1,r13
LA r2,#NCC_METHRC
ADD r2,r2,r1
LD r3,r2,0
ST r3,r0,#W_MT_RCCONST
; resolve overloaded method by recorded argument types
LD r1,r0,#W_MT_DEPTH
SUB r1,r1,r13
SHL r2,r1,7
LA r3,#NCC_METHTOK
ADD r2,r3,r2
LA r3,#NCC_MARGC
ADD r3,r3,r1
LD r4,r3,0
SHL r5,r1,5
LA r6,#NCC_MARGS
ADD r5,r6,r5
ADD r1,r2,r0
ADD r2,r4,r0
ADD r3,r5,r0
CALL @sym_method_lookup_typed
MOVI r2,0xFFFF
SHL r2,r2,16
ADDI r2,r2,-1
CMP r1,r2
JMP[NE] @mta_have_res
LD r1,r0,#W_MLT_RQMIS
CMP r1,r0
JMP[EQ] @mta_chk_const
MOVI r1,94
CALL @p_err
JMP @mta_no_res
mta_chk_const:
LD r1,r0,#W_MLT_CONSTMIS
CMP r1,r0
JMP[EQ] @mta_no_res
MOVI r1,72
CALL @p_err
JMP @mta_no_res
mta_have_res:
ADDI r3,r14,-3
ST r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_TYPE
ADDI r3,r14,-2
ST r2,r3,0
mta_no_res:
; check whether a class-typed parameter needs a conversion-constructor cast;
; if so, rewind and reparse the argument list with casts to selected params.
ST r0,r0,#W_MT_NEED
ST r0,r0,#W_MT_ARGI
mcr_chk_l:
LD r1,r0,#W_MT_DEPTH
SUB r1,r1,r13
LA r2,#NCC_MARGC
ADD r2,r2,r1
LD r3,r2,0
LD r1,r0,#W_MT_ARGI
CMP r1,r3
JMP[GE] @mcr_chk_done
; fetch selected method parameter type for this explicit argument index
ADDI r3,r14,-3
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r0,#W_MT_ARGI
SHL r1,r1,1
ADDI r1,r1,3
ADD r2,r2,r1
LD r3,r2,0
ST r3,r0,#W_MT_PTY
; fetch recorded argument type
LD r2,r0,#W_MT_DEPTH
SUB r2,r2,r13
SHL r2,r2,5
LA r3,#NCC_MARGS
ADD r3,r3,r2
LD r1,r0,#W_MT_ARGI
ADD r3,r3,r1
LD r4,r3,0
LD r2,r0,#W_MT_PTY
CMP r2,r4
JMP[NE] @mcr_chk_need
; equal types: reference parameters still reparse to emit binding
LD r1,r0,#W_MT_PTY
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @mcr_chk_next
mcr_chk_need:
MOVI r1,1
ST r1,r0,#W_MT_NEED
mcr_chk_next:
LD r1,r0,#W_MT_ARGI
ADD r1,r1,r13
ST r1,r0,#W_MT_ARGI
JMP @mcr_chk_l
mcr_chk_done:
LD r1,r0,#W_MT_NEED
CMP r1,r0
JMP[EQ] @mcr_done
; restore parser/IR/frame state and reparse arguments with casts
LA r1,#NCC_MSAVE
CALL @snap_restore
LA r3,#NCC_MSAVE
LD r1,r3,149
ST r1,r0,#W_IRPC
LD r1,r3,150
ST r1,r0,#W_LOCALB
LD r1,r3,151
ST r1,r0,#W_GLOBP
ADDI r3,r14,-1
LD r2,r0,#W_MT_LEAD
ST r2,r3,0
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @mcr_done
ST r0,r0,#W_MT_ARGI
mcr_arg_l:
; save outer arg index across nested calls during argument parsing
LD r1,r0,#W_MT_ARGI
ST r1,r14,0
ADD r14,r14,r13
CALL @p_assign
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_MT_ARGI
; fetch selected parameter type
ADDI r3,r14,-3
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_ARG
LD r1,r0,#W_MT_ARGI
SHL r1,r1,1
ADDI r1,r1,3
ADD r2,r2,r1
LD r1,r2,0
ST r1,r0,#W_MT_PTY
; reference parameters bind an address pair (or conversion-op reference)
LD r1,r0,#W_MT_PTY
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[EQ] @mcr_arg_ref
; lvalue-preserving conversion for class by-value arguments
LD r1,r0,#W_MT_PTY
CALL @try_refconv_lvalue_cast
CMP r1,r0
JMP[NE] @mcr_cast_skip
CALL @p_emit_rv
LD r1,r0,#W_MT_PTY
CALL @px_cast_stack
LD r1,r0,#W_MT_PTY
ST r1,r0,#W_ETYPE
JMP @mcr_cast_skip
mcr_arg_ref:
; resolve conversion-operator vs converting-constructor ambiguity
LD r1,r0,#W_MT_PTY
LD r2,r0,#W_LTYPE
CALL @conv_path_guard
MOVI r2,2
CMP r1,r2
JMP[EQ] @mcr_ref_noop
; class source with a conversion operator returning the parameter reference
LD r1,r0,#W_MT_PTY
LD r2,r0,#W_LTYPE
CALL @try_user_conv_op
mcr_ref_noop:
; lvalue scalar/pointer/class requiring conversion to the reference base
LD r1,r0,#W_MT_PTY
CALL @ref_arg_lvalue_convert
CMPS r1,r0
JMP[GT] @mcr_ref_ok
JMP[LT] @mcr_ref_err
LD r1,r0,#W_LVAL
CMP r1,r0
JMP[EQ] @mcr_ref_need_temp
LD r1,r0,#W_MT_PTY
CALL @ref_lvalue_bind_ok
CMP r1,r0
JMP[NE] @mcr_ref_ok
JMP @mcr_ref_err
mcr_ref_need_temp:
LD r1,r0,#W_MT_PTY
CALL @ref_arg_materialize
CMP r1,r0
JMP[NE] @mcr_ref_ok
mcr_ref_err:
MOVI r1,85
CALL @p_err
mcr_ref_ok:
LD r1,r0,#W_MT_PTY
LD r2,r0,#W_LTYPE
CALL @base_conv_check
LD r1,r0,#W_LVAL
MOVI r2,1
CMP r1,r2
JMP[NE] @mcr_ref_pair
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
mcr_ref_pair:
LD r1,r0,#W_MT_PTY
LD r2,r0,#W_LTYPE
CALL @base_conv_offset
CALL @emit_pair_add_offset
LD r1,r0,#W_MT_PTY
ST r1,r0,#W_ETYPE
mcr_cast_skip:
CALL @mt_words
ADDI r3,r14,-1
LD r2,r3,0
ADD r2,r2,r1
ST r2,r3,0
LD r1,r0,#W_MT_ARGI
ADD r1,r1,r13
ST r1,r0,#W_MT_ARGI
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @mcr_arg_l
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
mcr_done:
LD r1,r0,#W_MT_DEPTH
SUB r1,r1,r13
ST r1,r0,#W_MT_DEPTH
; virtual call through vtable id stored in object when selected method is
; marked virtual and receiver static type is polymorphic
ADDI r3,r14,-3
LD r1,r3,0
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x20000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @mta_emit_direct
LD r1,r0,#W_MT_DEPTH
LA r2,#NCC_METHV
ADD r2,r2,r1
LD r1,r2,0
CALL @virt_entry_find
CMP r1,r0
JMP[EQ] @mta_emit_direct
LD r2,r1,1
ST r2,r0,#W_VP_VPTR
ADDI r3,r14,-3
LD r1,r3,0
CALL @sym_entry
LD r1,r1,#SY_AUX
ST r1,r0,#W_VP_SLOT
ADDI r3,r14,-1
LD r2,r3,0
MOVI r3,255
CMP r2,r3
JMP[GT] @mta_emit_direct
SHL r2,r2,8
BOOL.14 r1,r1,r2
LD r2,r0,#W_VP_VPTR
SHL r2,r2,16
BOOL.14 r1,r1,r2
ST r1,r0,#W_VP_PACK
LA r1,#I_VCALL
LD r2,r0,#W_VP_PACK
CALL @ir_emit
JMP @mta_after_emit
mta_emit_direct:
ADDI r3,r14,-1
LD r2,r3,0
ADDI r3,r14,-3
LD r3,r3,0
SHL r2,r2,16
BOOL.14 r2,r2,r3
LA r1,#I_CALL
CALL @ir_emit
mta_after_emit:
ADDI r3,r14,-2
LD r1,r3,0
ST r1,r0,#W_ETYPE
CALL @p_set_call_result
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_method_this_adjust: add the byte offset from the receiver static
; class to the declaring class of the selected method on the this pair
; currently on top of the eval stack.
emit_method_this_adjust:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MT_LOOKUP
LD r2,r0,#W_MT_SCAN
CALL @class_base_offset
CMPS r1,r0
JMP[LT] @emta_d
CALL @emit_pair_add_offset
emta_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; mfunc_receiver_check: r1=mfunc type, r2=receiver const flag -> reports
; !C0048 when a non-const member-function pointer is bound to a const receiver.
mfunc_receiver_check:
ST r15,r14,0
ADD r14,r14,r13
CMP r2,r0
JMP[EQ] @mrc_ok
CALL @ty_count
CALL @ty_func_is_const
CMP r1,r0
JMP[NE] @mrc_ok
MOVI r1,72
CALL @p_err
mrc_ok:
SUB r14,r14,r13
LD r15,r14,0
RET

; emit_mfunc_obj_adjust: adjust the receiver pair on top of the eval stack
; by the offset from the object expression class (W_MP_OBJTY) to the member
; function pointer class (ty_base of W_MF_MTYPE).
emit_mfunc_obj_adjust:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_MF_MTYPE
CALL @ty_base
ST r1,r0,#W_MP_MCLS
LD r1,r0,#W_MP_OBJTY
LD r2,r0,#W_MP_MCLS
CALL @class_base_offset
CMPS r1,r0
JMP[LT] @emfoa_d
CALL @emit_pair_add_offset
emfoa_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; pxf_meth_dot: object address already on the eval stack (W_TA=lvalue kind)
pxf_meth_dot:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pmd_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pmd_no
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pmd_no
LD r1,r0,#W_LTYPE
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pmd_no
CALL @expr_is_rvalue
ST r1,r0,#W_MT_RVCUR
LD r1,r0,#W_LCONST
ST r1,r0,#W_MT_RCCONST
LD r1,r0,#W_LTYPE
CALL @mt_lookup
CMP r1,r0
JMP[EQ] @pmd_no
; static method through obj.method: discard object address, no this arg
LD r1,r0,#W_MT_STATIC
CMP r1,r0
JMP[EQ] @pmd_instance
LD r1,r0,#W_TA
MOVI r2,2
CMP r1,r2
JMP[EQ] @pmd_static_two
LA r1,#I_POP
CALL @ir_op
JMP @pmd_static_done
pmd_static_two:
LA r1,#I_POP
CALL @ir_op
LA r1,#I_POP
CALL @ir_op
pmd_static_done:
ST r0,r0,#W_MT_WORDS
CALL @mt_args_emit
MOVI r1,1
JMP @pmd_d
pmd_instance:
LD r1,r0,#W_TA
MOVI r2,2
CMP r1,r2
JMP[EQ] @pmd_ptr
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
pmd_ptr:
CALL @emit_method_this_adjust
MOVI r1,2
ST r1,r0,#W_MT_WORDS
CALL @mt_args_emit
MOVI r1,1
JMP @pmd_d
pmd_no:
MOVI r1,0
pmd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; pxf_meth_ptr: pointer pair already on the stack; W_TY_TMP = object type
pxf_meth_ptr:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pmp_no
CALL @p_peek
LD r1,r0,#W_TKB
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pmp_no
LD r1,r0,#W_TKB+1
MOVI r2,#P_LPAREN
CMP r1,r2
JMP[NE] @pmp_no
LD r1,r0,#W_TY_TMP
CALL @ty_kind
MOVI r2,#TY_STRUCT
CMP r1,r2
JMP[NE] @pmp_no
ST r0,r0,#W_MT_RVCUR
LD r1,r0,#W_TY_TMP
CALL @mt_lookup
CMP r1,r0
JMP[EQ] @pmp_no
LD r1,r0,#W_MT_STATIC
CMP r1,r0
JMP[EQ] @pmp_instance
; static method through pointer: drop pointer pair, no this arg
LA r1,#I_POP
CALL @ir_op
LA r1,#I_POP
CALL @ir_op
ST r0,r0,#W_MT_WORDS
CALL @mt_args_emit
MOVI r1,1
JMP @pmp_d
pmp_instance:
CALL @emit_method_this_adjust
MOVI r1,2
ST r1,r0,#W_MT_WORDS
CALL @mt_args_emit
MOVI r1,1
JMP @pmp_d
pmp_no:
MOVI r1,0
pmp_d:
SUB r14,r14,r13
LD r15,r14,0
RET


; p_emit_this_ptr: push the hidden this pointer (pair) as an rvalue
; p_emit_this_ptr: normally loads the hidden this parameter; while
; replaying a default member initializer it emits the construction target
; base pointer pair instead so member references bind to that object.
p_emit_this_ptr:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_DI_ACTIVE
CMP r2,r0
JMP[EQ] @peth_norm
LD r2,r0,#W_DI_MODE
CMP r2,r0
JMP[EQ] @peth_local
CMP r2,r13
JMP[EQ] @peth_global
MOVI r3,4
CMP r2,r3
JMP[EQ] @peth_lptr
MOVI r3,5
CMP r2,r3
JMP[EQ] @peth_gptr
CALL @p_emit_this_ptr_raw
LD r1,r0,#W_DI_ADDR
CMP r1,r0
JMP[EQ] @peth_d
LA r1,#I_PUSH
LD r2,r0,#W_DI_ADDR
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
JMP @peth_d
peth_local:
LD r1,r0,#W_DI_ADDR
CALL @px_addr_l
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @peth_d
peth_global:
LD r1,r0,#W_DI_ADDR
CALL @px_addr_g
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @peth_d
peth_lptr:
LD r1,r0,#W_DI_ADDR
CALL @px_addr_l
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @peth_d
peth_gptr:
LD r1,r0,#W_DI_ADDR
CALL @px_addr_g
LA r1,#I_LOAD
MOVI r2,#SZ_32
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
JMP @peth_d
peth_norm:
CALL @p_emit_this_ptr_raw
peth_d:
SUB r14,r14,r13
LD r15,r14,0
RET

p_emit_this_ptr_raw:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_THIS_SYM
CALL @sym_entry
LD r3,r1,#SY_AUX
LD r4,r1,#SY_TYPE
ST r4,r0,#W_LTYPE
ST r4,r0,#W_ETYPE
MOVI r5,1
ST r5,r0,#W_LVAL
ADD r1,r3,r0
CALL @px_addr_l
LD r1,r0,#W_LTYPE
CALL @px_emit_load
SUB r14,r14,r13
LD r15,r14,0
RET

; pp_bare_member: unqualified member inside a method (x for this->x).
; Current token is the identifier; consumes it on success.
pp_bare_member:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ML_SOFT
ST r1,r14,0
ADD r14,r14,r13
MOVI r1,1
ST r1,r0,#W_ML_SOFT
LD r1,r0,#W_CURTHIS
CALL @p_member_lookup
ST r1,r0,#W_MT_ACC
ST r2,r0,#W_MT_RET
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_ML_SOFT
LD r2,r0,#W_MT_RET
CMP r2,r0
JMP[EQ] @pbm_no
; static data member: global storage address, not this-relative
LD r1,r0,#W_MEMBIT
LA r2,0x40000000
CMP r1,r2
JMP[EQ] @pbm_static
CALL @p_emit_this_ptr
LA r1,#I_PUSH
LD r2,r0,#W_MT_ACC
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_LLOP
MOVI r2,#BIN_ADD
CALL @ir_emit
LD r1,r0,#W_MEMBIT
ST r1,r0,#W_LBIT
LD r1,r0,#W_MT_RET
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
; const member or const method receiver marks bare lvalue const
LD r1,r0,#W_MS_MCONST
CMP r1,r0
JMP[NE] @pbm_mc_yes
LD r1,r0,#W_M_CONST
CMP r1,r0
JMP[EQ] @pbm_mc_done
pbm_mc_yes:
MOVI r1,1
ST r1,r0,#W_LCONST
JMP @pbm_mc_done2
pbm_mc_done:
ST r0,r0,#W_LCONST
pbm_mc_done2:
MOVI r1,2
ST r1,r0,#W_LVAL
CALL @deref_ref_lvalue
MOVI r1,1
JMP @pbm_d
pbm_static:
LD r1,r0,#W_MT_ACC
CALL @px_addr_g
LD r1,r0,#W_MT_RET
ST r1,r0,#W_LTYPE
ST r1,r0,#W_ETYPE
LD r1,r0,#W_MS_MCONST
ST r1,r0,#W_LCONST
ST r0,r0,#W_LBIT
MOVI r1,1
ST r1,r0,#W_LVAL
MOVI r1,1
JMP @pbm_d
pbm_no:
MOVI r1,0
pbm_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; pp_bare_method: unqualified method call inside a method (m() for this->m())
pp_bare_method:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_MT_RVCUR
LD r1,r0,#W_M_CONST
ST r1,r0,#W_MT_RCCONST
LD r1,r0,#W_CURTHIS
CALL @mt_lookup
CMP r1,r0
JMP[EQ] @pbm2_no
LD r1,r0,#W_MT_STATIC
CMP r1,r0
JMP[EQ] @pbm2_instance
ST r0,r0,#W_MT_WORDS
CALL @mt_args_emit
MOVI r1,1
JMP @pbm2_d
pbm2_instance:
CALL @p_emit_this_ptr
CALL @emit_method_this_adjust
MOVI r1,2
ST r1,r0,#W_MT_WORDS
CALL @mt_args_emit
MOVI r1,1
JMP @pbm2_d
pbm2_no:
MOVI r1,0
pbm2_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; function definition/prototype; current token is the name, r1=return type
p_func:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_DECL_DIRECT
ST r0,r0,#W_STMT_DIRECT
ST r0,r0,#W_MARK_CONST
ST r0,r0,#W_M_OVERRIDE
ST r0,r0,#W_M_FINAL
ST r0,r0,#W_M_PURE
ST r0,r0,#W_M_RQ
ST r0,r0,#W_M_CONST
ST r0,r0,#W_PF_PRESET
LD r2,r0,#W_PRESET_SYM
CMP r2,r0
JMP[EQ] @pfu_preset_flag_done
MOVI r3,1
ST r3,r0,#W_PF_PRESET
pfu_preset_flag_done:
ST r0,r0,#W_SCOPEID
MOVI r2,1
ST r2,r0,#W_NEXTSCOPE
ST r1,r0,#W_FUNCRET
CALL @ty_kind
MOVI r2,#TY_REF
CMP r1,r2
JMP[NE] @pfu_ret_ok
; reference return values are supported (two-word address pair)
pfu_ret_ok:
; a prototype for a standard-library name (e.g. "int strlen(char*);")
; must not hide the builtin implementation
MOVI r1,#SK_BUILTIN
CALL @sym_find_cur
ST r1,r0,#W_BUILTIN_IDX
MOVI r1,#SK_FUNC
CALL @sym_find_cur
ST r1,r0,#W_EXISTFUNC
; out-of-line definition of a static method inherits no-this from prototype
LD r2,r0,#W_EXISTFUNC
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CMP r2,r3
JMP[EQ] @pfu_no_static_exist
LD r1,r0,#W_EXISTFUNC
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x40000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @pfu_no_static_exist
MOVI r2,1
ST r2,r0,#W_NO_THIS
pfu_no_static_exist:
; deferred method body replay supplies the Phase-1 symbol directly
LD r2,r0,#W_PRESET_SYM
CMP r2,r0
JMP[EQ] @pfu_normal_sym
ST r0,r0,#W_PRESET_SYM
ST r0,r0,#W_FORCENEW
ADD r1,r2,r0
JMP @pfu_have_newsym
pfu_normal_sym:
; overloads/redefinitions get a fresh symbol; link_proto_entry at the end
; of a definition body binds matching earlier prototypes to its entry
LD r2,r0,#W_EXISTFUNC
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CMP r2,r3
JMP[EQ] @pfu_no_redef
MOVI r3,1
ST r3,r0,#W_FORCENEW
pfu_no_redef:
MOVI r1,#SK_FUNC
CALL @sym_get_cur
pfu_have_newsym:
ST r1,r14,0
ADD r14,r14,r13
ST r1,r0,#W_FUNCSYM
; mark the new symbol as a static method when no-this is active
LD r2,r0,#W_NO_THIS
CMP r2,r0
JMP[EQ] @pfu_no_static_mark
LD r1,r0,#W_FUNCSYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x40000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
pfu_no_static_mark:
LD r2,r0,#W_EXISTFUNC
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CMP r2,r3
JMP[EQ] @pfu_no_exp_copy
LD r1,r0,#W_EXISTFUNC
CALL @sym_entry
LD r1,r1,#SY_CLS
ST r1,r0,#W_ACC_TMP
LD r1,r0,#W_FUNCSYM
CALL @sym_entry
LD r2,r0,#W_ACC_TMP
ST r2,r1,#SY_CLS
; out-of-line virtual method definitions inherit virtual markers/slots in
; link_proto_entry after the full signature (including const) is known
pfu_try_exp_copy:
; out-of-line definitions inherit the prototype's explicit marker
LD r1,r0,#W_PF_PRESET
CMP r1,r0
JMP[NE] @pfu_no_exp_copy
LD r1,r0,#W_EXISTFUNC
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @pfu_no_exp_copy
LD r1,r0,#W_FUNCSYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x02000000
BOOL.14 r2,r2,r3
ST r2,r1,#SY_USED
pfu_no_exp_copy:
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
MOVI r1,208
ST r1,r0,#W_LOCALB
ST r0,r0,#W_TG_N
ST r0,r0,#W_FUNCNP
LD r1,r0,#W_PARAMP
ST r1,r0,#W_FUNCARG
LD r1,r0,#W_METHODTYPE
CMP r1,r0
JMP[EQ] @pfu_this_ready
LD r1,r0,#W_NO_THIS
CMP r1,r0
JMP[NE] @pfu_this_ready
CALL @pfu_add_this
pfu_this_ready:
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pfu_done_params
MOVI r1,#KW_VOID
CALL @p_at_k
CMP r1,r0
JMP[EQ] @pfu_param_l
CALL @p_adv
MOVI r1,#P_RPAREN
CALL @p_at_p
CMP r1,r0
JMP[NE] @pfu_done_params
pfu_param_l:
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pfu_not_dots
LD r1,r0,#W_TKA+1
MOVI r2,#P_DOT
CMP r1,r2
JMP[NE] @pfu_not_dots
CALL @p_adv
LD r1,r0,#W_TKA+1
MOVI r2,#P_DOT
CMP r1,r2
JMP[NE] @pfu_bad_dots
CALL @p_adv
LD r1,r0,#W_TKA+1
MOVI r2,#P_DOT
CMP r1,r2
JMP[NE] @pfu_bad_dots
CALL @p_adv
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
MOVI r2,1
ST r2,r1,#SY_OFF
JMP @pfu_done_params
pfu_bad_dots:
MOVI r1,23
CALL @p_err
pfu_not_dots:
CALL @p_typespec
ST r1,r0,#W_TY_ID
CALL @p_at_funcptr_decl
CMP r1,r0
JMP[EQ] @pfu_plain_type
LD r1,r0,#W_TY_ID
MOVI r2,0
CALL @p_funcptr_decl
LD r2,r0,#W_FUNCARG
LD r3,r0,#W_FUNCNP
ADD r3,r3,r3
ADD r2,r2,r3
LD r3,r0,#W_TY_BASE
ST r3,r2,0
LD r3,r0,#W_FPTR_TYPE
ST r3,r2,1
ADDI r2,r2,2
ST r2,r0,#W_PARAMP
LD r3,r0,#W_FUNCNP
ADD r3,r3,r13
ST r3,r0,#W_FUNCNP
JMP @pfu_param_next
pfu_plain_type:
LD r1,r0,#W_TY_ID
CALL @p_ptr_suffix
ST r1,r0,#W_TY_ID
LD r2,r0,#W_TCONST
ST r2,r0,#W_DECL_CONST
CALL @px_decl_mark
MOVI r2,0
ST r2,r0,#W_TY_BASE
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pfu_no_name
MOVI r1,#SK_LOCAL
CALL @sym_new_cur
CALL @px_const_sym
ST r1,r14,0
ADD r14,r14,r13
CALL @p_adv
LD r1,r0,#W_TY_ID
CALL @p_array_suffix
ST r1,r0,#W_TY_ID
CALL @ty_kind
MOVI r2,#TY_ARRAY
CMP r1,r2
JMP[NE] @pfu_alloc
LD r1,r0,#W_TY_ID
CALL @ty_base
CALL @ty_ptr
ST r1,r0,#W_TY_ID
pfu_alloc:
LD r1,r0,#W_LOCALB
LD r1,r0,#W_TY_ID
CALL @ty_size
ST r1,r0,#W_TY_TMP
LD r1,r0,#W_TY_ID
CALL @ty_align
ST r1,r0,#W_TY_COUNT
LD r1,r0,#W_LOCALB
LD r2,r0,#W_TY_COUNT
CALL @px_align_up
ST r1,r0,#W_TY_BASE
LD r2,r0,#W_TY_TMP
ADD r2,r1,r2
ST r2,r0,#W_LOCALB
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_TY_BASE
ST r2,r1,#SY_AUX
ST r0,r1,#SY_CLS
LD r2,r0,#W_TY_ID
ST r2,r1,#SY_TYPE
LD r2,r0,#W_TY_TMP
ST r2,r1,#SY_SIZE
ADDI r14,r14,-1
pfu_no_name:
LD r2,r0,#W_FUNCARG
LD r3,r0,#W_FUNCNP
MUL r3,r3,r13
ADD r3,r3,r3
ADD r2,r2,r3
LD r3,r0,#W_TY_BASE
CMP r3,r0
JMP[NE] @pfu_have_off
MOVI r3,0
pfu_have_off:
ST r3,r2,0
LD r3,r0,#W_TY_ID
ST r3,r2,1
ADDI r2,r2,2
ST r2,r0,#W_PARAMP
LD r3,r0,#W_FUNCNP
ADD r3,r3,r13
ST r3,r0,#W_FUNCNP
pfu_param_next:
ST r0,r0,#W_MARK_CONST
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[NE] @pfu_param_l
pfu_done_params:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
; optional override/final/noexcept trailing specifiers, const qualifier
; and pure-virtual = 0
pfu_spec_l:
; trailing const qualifier (accepted; const-correctness is not tracked)
LD r1,r0,#W_TKA
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @pfu_spec_nocv
LD r1,r0,#W_TKA+1
MOVI r2,#KW_CONST
CMP r1,r2
JMP[NE] @pfu_spec_nocv
MOVI r1,1
ST r1,r0,#W_M_CONST
CALL @p_adv
JMP @pfu_spec_l
pfu_spec_nocv:
; trailing ref-qualifiers '&' and '&&'
LD r1,r0,#W_TKA
MOVI r2,#K_PUNCT
CMP r1,r2
JMP[NE] @pfu_spec_ident
LD r1,r0,#W_TKA+1
MOVI r2,#P_AMP
CMP r1,r2
JMP[EQ] @pfu_spec_rql
MOVI r2,#P_LAND
CMP r1,r2
JMP[EQ] @pfu_spec_rqr
JMP @pfu_spec_assign
pfu_spec_rql:
MOVI r1,1
ST r1,r0,#W_M_RQ
CALL @p_adv
JMP @pfu_spec_l
pfu_spec_rqr:
MOVI r1,2
ST r1,r0,#W_M_RQ
CALL @p_adv
JMP @pfu_spec_l
pfu_spec_ident:
LD r1,r0,#W_TKA
MOVI r2,#K_IDENT
CMP r1,r2
JMP[NE] @pfu_spec_assign
LA r2,@ncc_s_noexcept
CALL @tok_is_str
CMP r1,r0
JMP[NE] @pfu_spec_noexc
LA r2,@ncc_s_override
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pfu_spec_final_chk
MOVI r1,1
ST r1,r0,#W_M_OVERRIDE
CALL @p_adv
JMP @pfu_spec_l
pfu_spec_noexc:
CALL @p_adv
JMP @pfu_spec_l
pfu_spec_final_chk:
LA r2,@ncc_s_final
CALL @tok_is_str
CMP r1,r0
JMP[EQ] @pfu_spec_assign
MOVI r1,1
ST r1,r0,#W_M_FINAL
CALL @p_adv
JMP @pfu_spec_l
pfu_spec_assign:
MOVI r1,#P_ASSIGN
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pfu_spec_done
LD r1,r0,#W_TKA
MOVI r2,#K_INT
CMP r1,r2
JMP[NE] @pfu_spec_bad
LD r1,r0,#W_TKA+1
CMP r1,r0
JMP[NE] @pfu_spec_bad
CALL @p_adv
MOVI r1,1
ST r1,r0,#W_M_PURE
pfu_spec_done:
; stamp override/final/pure flags on the method symbol
LD r1,r0,#W_FUNCSYM
CALL @sym_entry
ST r1,r0,#W_M_ENT
LD r2,r1,#SY_USED
LD r3,r0,#W_M_OVERRIDE
CMP r3,r0
JMP[EQ] @pfu_spec_no_ov
LA r3,0x04000000
BOOL.14 r2,r2,r3
pfu_spec_no_ov:
LD r3,r0,#W_M_FINAL
CMP r3,r0
JMP[EQ] @pfu_spec_no_fin
LA r3,0x08000000
BOOL.14 r2,r2,r3
pfu_spec_no_fin:
LD r3,r0,#W_M_PURE
CMP r3,r0
JMP[EQ] @pfu_spec_no_pure
LA r3,0x10000000
BOOL.14 r2,r2,r3
pfu_spec_no_pure:
LD r3,r0,#W_M_CONST
CMP r3,r0
JMP[EQ] @pfu_spec_no_const
LA r3,0x01000000
BOOL.14 r2,r2,r3
pfu_spec_no_const:
LD r1,r0,#W_M_ENT
ST r2,r1,#SY_USED
LD r2,r0,#W_M_RQ
ST r2,r1,#SY_RQ
JMP @pfu_spec_marked
pfu_spec_bad:
MOVI r1,23
CALL @p_err
pfu_spec_marked:
; record the signature on the function symbol
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_FUNCRET
ST r2,r1,#SY_TYPE
LD r2,r0,#W_FUNCNP
ST r2,r1,#SY_NP
LD r2,r0,#W_FUNCARG
ST r2,r1,#SY_ARG
MOVI r1,#P_SEMI
CALL @p_take_p
CMP r1,r0
JMP[EQ] @pfu_body_chk
; if this prototype names a builtin, make the symbol dispatch to it
LD r2,r0,#W_BUILTIN_IDX
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CMP r2,r3
JMP[EQ] @pfu_proto_done
LD r1,r0,#W_BUILTIN_IDX
CALL @sym_entry
LD r3,r1,#SY_KIND
LD r1,r0,#W_BUILTIN_IDX
CALL @sym_entry
LD r4,r1,#SY_AUX
ADDI r5,r14,-1
LD r1,r5,0
CALL @sym_entry
ST r3,r1,#SY_KIND
ST r4,r1,#SY_AUX
pfu_try_existing:
; if an earlier definition of this name exists, reuse its entry
LD r2,r0,#W_EXISTFUNC
MOVI r3,0xFFFF
SHL r3,r3,16
ADDI r3,r3,-1
CMP r2,r3
JMP[EQ] @pfu_proto_done
LD r1,r0,#W_EXISTFUNC
CALL @sym_entry
LD r3,r1,#SY_ENTRY
CMP r3,r0
JMP[EQ] @pfu_proto_done
ADDI r5,r14,-1
LD r1,r5,0
CALL @sym_entry
ST r3,r1,#SY_ENTRY
pfu_proto_done:
JMP @pfu_d
pfu_body_chk:
LD r1,r0,#W_DEFER_SIG
CMP r1,r0
JMP[NE] @pfu_defer_body
JMP @pfu_body
pfu_defer_body:
CALL @skip_func_body_tokens
JMP @pfu_d
pfu_body:
LA r1,#I_JMP
CALL @ir_op
LD r2,r0,#W_IRPC
ADDI r2,r2,-2
ST r2,r0,#W_FSKIP
CALL @ir_here
ST r1,r0,#W_FENTRY
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_FENTRY
ST r2,r1,#SY_ENTRY
ST r0,r0,#W_GOTO_N
; zero per-invocation frame temporary guard slots (32 words at offset 80)
MOVI r1,80
CALL @px_addr_l
LA r1,#I_PUSH
MOVI r2,0
CALL @ir_emit
LA r1,#I_PUSH
MOVI r2,128
CALL @ir_emit
LA r1,#I_MEMSET
CALL @ir_op
; bare member names resolve against this class only inside a method body
LD r1,r0,#W_CURTHIS
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_METHODTYPE
ST r1,r0,#W_CURTHIS
LD r1,r0,#W_CLEAN_BASE
ST r1,r14,0
ADD r14,r14,r13
LD r1,r0,#W_CLEAN_N
ST r1,r14,0
ADD r14,r14,r13
LD r2,r0,#W_CLEAN_N
ST r2,r0,#W_CLEAN_BASE
LD r1,r0,#W_DEFKIND
MOVI r2,1
CMP r1,r2
JMP[NE] @pfu_no_cinit
CALL @p_ctor_init_emits
pfu_no_cinit:
CALL @p_block
LD r1,r0,#W_CLEAN_BASE
ST r1,r0,#W_CLEAN_STOP
CALL @emit_cleanups
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CLEAN_N
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CLEAN_BASE
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#W_CURTHIS
CALL @p_goto_resolve
LD r1,r0,#W_DEFKIND
MOVI r2,2
CMP r1,r2
JMP[NE] @pfu_no_mdtor
CALL @emit_member_dtors
pfu_no_mdtor:
CALL @px_ret_zero
CALL @px_ret_emit
CALL @ir_here
ST r1,r0,#W_FENTRY
LD r1,r0,#W_FSKIP
LD r2,r0,#W_FENTRY
CALL @ir_patch
LD r1,r0,#W_LOCALB
MOVI r2,8
CALL @px_align_up
ST r1,r0,#W_FRAMEB
ADDI r3,r14,-1
LD r1,r3,0
CALL @sym_entry
LD r2,r0,#W_FRAMEB
ST r2,r1,#SY_NL
LD r1,r0,#W_FUNCSYM
CALL @link_proto_entry
pfu_d:
ADDI r3,r14,-1
LD r1,r3,0
ST r1,r0,#W_LASTFUNC
ST r0,r0,#W_FUNCSYM
ST r0,r0,#W_NO_THIS
SUB r14,r14,r13
SUB r14,r14,r13
LD r15,r14,0
RET
; translation unit
; p_const_eval: parse a full constant expression and execute just its IR.
; Used by _Static_assert. The generated instructions are discarded afterwards.
p_const_eval:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#R_SP
ST r1,r0,#W_CNST_SAVE
LD r1,r0,#W_IRPC
ST r1,r0,#W_CNST_START
LD r1,r0,#R_FP
ST r1,r0,#W_CNST_FP
LD r1,r0,#W_IRYSTOP
ST r1,r0,#W_CNST_STOP
LD r1,r0,#W_ALARM
ST r1,r0,#W_CNST_ALARM
LA r1,#NCC_ESB
ST r1,r0,#R_SP
ST r0,r0,#R_FP
ST r0,r0,#W_IRYSTOP
ST r0,r0,#W_ALARM
CALL @p_expr
CALL @p_emit_rv
; capture the result width before the IR loop: the interpreter uses its own
; scratch globals and may not preserve W_ETYPE.
LD r1,r0,#W_ETYPE
CALL @ty_kind
ST r1,r0,#W_TY_TMP
LA r1,#I_HALT
MOVI r2,0
CALL @ir_emit
LD r1,r0,#W_CNST_START
ST r1,r0,#R_IP
CALL @ncc_ir_loop
LD r1,r0,#W_TY_TMP
MOVI r2,#TY_LL
CMP r1,r2
JMP[EQ] @pce_two
MOVI r2,#TY_PTR
CMP r1,r2
JMP[EQ] @pce_two
CALL @ni_pop
JMP @pce_store
pce_two:
CALL @ni_pop
CALL @ni_pop
pce_store:
ST r1,r0,#W_ISO_TMP
LD r1,r0,#W_CNST_START
ST r1,r0,#W_IRPC
LD r1,r0,#W_CNST_SAVE
ST r1,r0,#R_SP
LD r1,r0,#W_CNST_FP
ST r1,r0,#R_FP
LD r1,r0,#W_CNST_STOP
ST r1,r0,#W_IRYSTOP
LD r1,r0,#W_CNST_ALARM
ST r1,r0,#W_ALARM
LD r1,r0,#W_ISO_TMP
SUB r14,r14,r13
LD r15,r14,0
RET

; p_static_assert: _Static_assert(expr[, "message"]);
p_static_assert:
ST r15,r14,0
ADD r14,r14,r13
CALL @p_adv
MOVI r1,#P_LPAREN
MOVI r2,9
CALL @p_expect_p
CALL @p_const_eval
ST r1,r0,#W_ISO_TMP
MOVI r1,#P_COMMA
CALL @p_take_p
CMP r1,r0
JMP[EQ] @psa_close
LD r1,r0,#W_TKA
MOVI r2,#K_STRING
CMP r1,r2
JMP[NE] @psa_msg
CALL @p_adv
psa_close:
MOVI r1,#P_RPAREN
MOVI r2,10
CALL @p_expect_p
MOVI r1,#P_SEMI
MOVI r2,24
CALL @p_expect_p
LD r1,r0,#W_ISO_TMP
CMP r1,r0
JMP[NE] @psa_ok
MOVI r1,80
CALL @p_err
psa_ok:
SUB r14,r14,r13
LD r15,r14,0
RET
psa_msg:
MOVI r1,83
CALL @p_err

p_tu:
ST r15,r14,0
ADD r14,r14,r13
ptu_l:
LD r1,r0,#W_TKA
MOVI r2,#K_EOF
CMP r1,r2
JMP[EQ] @ptu_d
MOVI r2,#P_SEMI
CMP r1,r2
JMP[NE] @ptu_sa
CALL @p_adv
JMP @ptu_l
ptu_sa:
MOVI r2,#K_KEYWORD
CMP r1,r2
JMP[NE] @ptu_type
LD r1,r0,#W_TKA+1
MOVI r2,#KW_STATIC_ASSERT
CMP r1,r2
JMP[NE] @ptu_type
CALL @p_static_assert
JMP @ptu_l
ptu_type:
CALL @p_is_type
CMP r1,r0
JMP[NE] @ptu_go
MOVI r1,30
CALL @p_err
ptu_go:
ST r0,r0,#W_ALIGNAS
CALL @p_typespec
CALL @p_decl_external
JMP @ptu_l
ptu_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ================================================================== INTERPRETER
; Memory is byte-addressed; IR values are 32-bit. C frames live at C_STACK.
ni_push:
LD r2,r0,#R_SP
LA r3,#NCC_ESEND
CMP r2,r3
JMP[LT] @nip_ok
MOVI r1,43
JMP @ncc_err
nip_ok:
ST r1,r2,0
ADD r2,r2,r13
ST r2,r0,#R_SP
RET
ni_pop:
LD r2,r0,#R_SP
SUB r2,r2,r13
ST r2,r0,#R_SP
LD r1,r2,0
RET

; ni_pop_size: pop one 64-bit size_t pair (low word first, high on top) -> r1=low
; The guest address space is 32-bit in this phase; the high word is discarded
; after the low word has been recovered.  LL eval-stack pairs are low-first.
ni_pop_size:
ST r15,r14,0
ADD r14,r14,r13
CALL @ni_pop
CALL @ni_pop
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_loadv: r1=byte address r2=code -> r1
ni_loadv:
MOVI r3,#SZ_8S
CMP r2,r3
JMP[EQ] @nilv_8s
MOVI r3,#SZ_8U
CMP r2,r3
JMP[EQ] @nilv_8u
MOVI r3,#SZ_16S
CMP r2,r3
JMP[EQ] @nilv_16s
MOVI r3,#SZ_16U
CMP r2,r3
JMP[EQ] @nilv_16u
; 32-bit
LDB r4,r1,0
ADDI r1,r1,1
LDB r5,r1,0
SHL r5,r5,8
BOOL.14 r4,r4,r5
ADDI r1,r1,1
LDB r5,r1,0
SHL r5,r5,16
BOOL.14 r4,r4,r5
ADDI r1,r1,1
LDB r5,r1,0
SHL r5,r5,24
BOOL.14 r1,r4,r5
RET
nilv_8s:
LDB r1,r1,0
SHL r1,r1,24
SAR r1,r1,24
RET
nilv_8u:
LDB r1,r1,0
RET
nilv_16s:
LDB r4,r1,0
ADDI r1,r1,1
LDB r5,r1,0
SHL r5,r5,8
BOOL.14 r4,r4,r5
SHL r4,r4,16
SAR r1,r4,16
RET
nilv_16u:
LDB r4,r1,0
ADDI r1,r1,1
LDB r5,r1,0
SHL r5,r5,8
BOOL.14 r1,r4,r5
RET

; ni_storev: r1=byte address r2=value r3=code
ni_storev:
MOVI r4,#SZ_8S
CMP r3,r4
JMP[EQ] @nisv_8
MOVI r4,#SZ_8U
CMP r3,r4
JMP[EQ] @nisv_8
MOVI r4,#SZ_16S
CMP r3,r4
JMP[EQ] @nisv_16
MOVI r4,#SZ_16U
CMP r3,r4
JMP[EQ] @nisv_16
; 32-bit
STB r2,r1,0
SHR r2,r2,8
ADDI r1,r1,1
STB r2,r1,0
SHR r2,r2,8
ADDI r1,r1,1
STB r2,r1,0
SHR r2,r2,8
ADDI r1,r1,1
STB r2,r1,0
RET
nisv_16:
STB r2,r1,0
SHR r2,r2,8
ADDI r1,r1,1
STB r2,r1,0
RET
nisv_8:
STB r2,r1,0
RET

ni_shl:
MOVI r3,31
BOOL.8 r2,r2,r3
nsh_l:
CMP r2,r0
JMP[EQ] @nsh_d
SHL r1,r1,1
SUB r2,r2,r13
JMP @nsh_l
nsh_d:
RET
ni_sar:
MOVI r3,31
BOOL.8 r2,r2,r3
nsa_l:
CMP r2,r0
JMP[EQ] @nsa_d
SAR r1,r1,1
SUB r2,r2,r13
JMP @nsa_l
nsa_d:
RET
ni_shru:
MOVI r3,31
BOOL.8 r2,r2,r3
nsu_l:
CMP r2,r0
JMP[EQ] @nsu_d
SHR r1,r1,1
SUB r2,r2,r13
JMP @nsu_l
nsu_d:
RET

; ni_puts: r1=NUL-terminated byte string
ni_puts:
ST r15,r14,0
ADD r14,r14,r13
ni_puts_l:
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @ni_puts_d
ST r1,r14,0
ADD r14,r14,r13
ADD r1,r2,r0
CALL @ncc_putc
SUB r14,r14,r13
LD r1,r14,0
ADD r1,r1,r13
JMP @ni_puts_l
ni_puts_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ---- libc runtime -------------------------------------------------
putudec:
ST r15,r14,0
ADD r14,r14,r13
CMP r5,r0
JMP[NE] @pud_nz
MOVI r1,48
CALL @ncc_putc
JMP @pud_d
pud_nz:
MOVI r6,0
pud_l:
MOVI r7,10
DIVU r8,r5,r7
MUL r9,r8,r7
SUB r9,r5,r9
LA r10,#W_DECBUF
ADD r10,r10,r6
ST r9,r10,0
ADD r6,r6,r13
ADD r5,r8,r0
CMP r5,r0
JMP[NE] @pud_l
pud_r:
SUB r6,r6,r13
LA r10,#W_DECBUF
ADD r10,r10,r6
LD r1,r10,0
ADDI r1,r1,48
CALL @ncc_putc
CMP r6,r0
JMP[NE] @pud_r
pud_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_arg: r1=i -> r1=argument i (0-based)
ni_arg:
LD r3,r0,#W_PF_OFF
ADD r1,r1,r3
LD r2,r0,#R_SP
LD r3,r0,#W_CALLWORDS
SUB r2,r2,r3
ADD r2,r2,r1
LD r1,r2,0
RET

; ni_arg_double: consume two words at W_PF_IDX, return f32 bits in r1.
; The printf argument base has the high word at +1 and the low word at +2.
ni_arg_double:
ST r15,r0,#W_B64_RET
LD r1,r0,#W_PF_IDX
ADDI r1,r1,1
CALL @ni_arg
ST r1,r0,#W_B64_HI
LD r1,r0,#W_PF_IDX
ADDI r1,r1,2
CALL @ni_arg
LD r2,r0,#W_B64_HI
CALL @f64_d2f
LD r2,r0,#W_PF_IDX
ADDI r2,r2,2
ST r2,r0,#W_PF_IDX
LD r15,r0,#W_B64_RET
RET

; ni_arg_double64: consume two words at W_PF_IDX, return the binary64
; pair in r1=lo, r2=hi (the printf argument base has high at +1, low at +2).
ni_arg_double64:
ST r15,r0,#W_B64_RET
LD r1,r0,#W_PF_IDX
ADDI r1,r1,1
CALL @ni_arg
ST r1,r0,#W_B64_HI
LD r1,r0,#W_PF_IDX
ADDI r1,r1,2
CALL @ni_arg
ST r1,r0,#W_B64_LO
LD r2,r0,#W_B64_HI
LD r1,r0,#W_B64_LO
LD r3,r0,#W_PF_IDX
ADDI r3,r3,2
ST r3,r0,#W_PF_IDX
LD r15,r0,#W_B64_RET
RET

; nbi_push_pair: r1=lo, r2=hi -> push hi then lo on the eval stack.
nbi_push_pair:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_LO
ST r2,r0,#W_B64_HI
LD r1,r0,#W_B64_HI
CALL @ni_push
LD r1,r0,#W_B64_LO
CALL @ni_push
LD r15,r0,#W_B64_RET
RET

; nbi_push_double: r1=f32 bits -> push the binary64 pair.
nbi_push_double:
ST r15,r0,#W_B64_RET
CALL @f64_f2d
LD r15,r0,#W_B64_RET
JMP @nbi_push_pair

; ni_hexdigits: r1=value -> r2=significant nibbles (>=1)
ni_hexdigits:
MOVI r2,1
ni_hd_l:
MOVI r3,16
CMP r1,r3
JMP[LT] @ni_hd_d
SHR r1,r1,4
ADD r2,r2,r13
JMP @ni_hd_l
ni_hd_d:
RET

; ni_hexmin: r1=value r2=case(0 lower,1 upper) -> print significant hex
ni_hexmin:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_TY_TMP
ST r2,r0,#W_TY_COUNT
CALL @ni_hexdigits
ST r2,r0,#W_TY_ID
MOVI r4,8
SUB r4,r4,r2
SHL r4,r4,2
LD r1,r0,#W_TY_TMP
ADD r2,r4,r0
CALL @ni_shl
ST r1,r0,#W_TY_TMP
ni_hm_l:
LD r2,r0,#W_TY_ID
CMP r2,r0
JMP[EQ] @ni_hm_d
SUB r2,r2,r13
ST r2,r0,#W_TY_ID
LD r1,r0,#W_TY_TMP
SHR r1,r1,28
LD r2,r0,#W_TY_COUNT
CMP r2,r0
JMP[EQ] @ni_hm_low
CALL @puthex1
JMP @ni_hm_next
ni_hm_low:
CALL @puthex1l
ni_hm_next:
LD r1,r0,#W_TY_TMP
SHL r1,r1,4
ST r1,r0,#W_TY_TMP
JMP @ni_hm_l
ni_hm_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ------------------------------------------------------------------ libm sin/cos
; Correctly-rounded binary32 sin/cos for a scoped range.
;
; Internal arithmetic is a software double-float (two binary32 values hi+lo,
; about 48 significant bits). Range reduction is Cody-Waite against a
; five-part binary32 expansion of pi/2; the polynomial kernels use fdlibm's
; minimax coefficients split into hi/lo binary32 pairs.
;
; Exactness scope: |x| <= 65536 (all finite binary32 inputs in that range).
; Above that the old float32 reduction is used as a coarse fallback; those
; results are not claimed correctly rounded (and may be NaN for enormous
; finite arguments). NaN -> qNaN,
; +-Inf -> qNaN, sin(+-0) = +-0, cos(+-0) = 1.

; nix_dadd: (r1,r2) + (r3,r4) -> (r1,r2), normalised double-float.
nix_dadd:
FADD r5,r1,r3
FSUB r6,r5,r1
FSUB r7,r5,r6
FSUB r7,r1,r7
FSUB r8,r3,r6
FADD r7,r7,r8
FADD r7,r7,r2
FADD r7,r7,r4
FADD r9,r5,r7
FSUB r10,r9,r5
FSUB r2,r7,r10
ADD r1,r9,r0
RET

; nix_dsub: (r1,r2) - (r3,r4) -> (r1,r2).
nix_dsub:
LA r5,0x80000000
BOOL.6 r3,r3,r5
BOOL.6 r4,r4,r5
JMP @nix_dadd

; nix_dmul: (r1,r2) * (r3,r4) -> (r1,r2), Dekker split + TwoProduct.
nix_dmul:
LA r5,0x45800800
FMUL r6,r1,r5
FSUB r7,r6,r1
FSUB r7,r6,r7
FSUB r8,r1,r7
FMUL r11,r3,r5
FSUB r9,r11,r3
FSUB r9,r11,r9
FSUB r10,r3,r9
FMUL r11,r1,r3
FMUL r12,r7,r9
FSUB r12,r12,r11
FMUL r6,r7,r10
FADD r12,r12,r6
FMUL r6,r8,r9
FADD r12,r12,r6
FMUL r6,r8,r10
FADD r12,r12,r6
FMUL r6,r1,r4
FADD r12,r12,r6
FMUL r6,r2,r3
FADD r12,r12,r6
FADD r5,r11,r12
FSUB r6,r5,r11
FSUB r2,r12,r6
ADD r1,r5,r0
RET

; nix_ddiv: (r1,r2) / (r3,r4) -> (r1,r2).  One Newton correction.
nix_ddiv:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_DB4
ST r2,r0,#W_DB5
ST r3,r0,#W_DB6
ST r4,r0,#W_DB7
CMP r3,r0
JMP[EQ] @ndd_zero
SHR r5,r3,23
MOVI r7,255
BOOL.8 r5,r5,r7
CMP r5,r7
JMP[EQ] @ndd_binf
FDIV r6,r1,r3
; q infinite/NaN: keep the plain f32 result
SHR r5,r6,23
MOVI r7,255
BOOL.8 r5,r5,r7
CMP r5,r7
JMP[EQ] @ndd_plain
ST r6,r0,#W_DB10
ADD r1,r6,r0
MOVI r2,0
LD r3,r0,#W_DB6
LD r4,r0,#W_DB7
CALL @nix_dmul
ST r1,r0,#W_DB8
ST r2,r0,#W_DB9
LD r1,r0,#W_DB4
LD r2,r0,#W_DB5
LD r3,r0,#W_DB8
LD r4,r0,#W_DB9
CALL @nix_dsub
LD r3,r0,#W_DB6
FDIV r3,r1,r3
LD r1,r0,#W_DB10
MOVI r2,0
MOVI r4,0
CALL @nix_dadd
JMP @ndd_d
ndd_zero:
MOVI r2,0
FDIV r1,r1,r3
JMP @ndd_d
ndd_binf:
FDIV r6,r1,r3
JMP @ndd_plain
ndd_plain:
ADD r1,r6,r0
MOVI r2,0
ndd_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; nix_dcmp: compare (r1,r2) with (r3,r4).  Leaves FCMP flags for the
; caller; for equal high words the low correction decides.  Exponent-all-
; ones operands stay high-only so NaN/inf behaviour matches f32 FCMP.
nix_dcmp:
SHR r5,r1,23
MOVI r6,255
BOOL.8 r5,r5,r6
CMP r5,r6
JMP[EQ] @ndc_hi
SHR r5,r3,23
MOVI r6,255
BOOL.8 r5,r5,r6
CMP r5,r6
JMP[EQ] @ndc_hi
FCMP r1,r3
JMP[LT] @ndc_d
JMP[GT] @ndc_d
FCMP r2,r4
ndc_d:
RET
ndc_hi:
FCMP r1,r3
RET

nix_b64_add:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_add
ST r1,r0,#W_B64_LO
ST r2,r0,#W_B64_HI
LD r1,r0,#W_B64_HI
LD r2,r0,#W_B64_LO
LD r15,r0,#W_B64_RET
RET

nix_b64_sub:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_sub
ST r1,r0,#W_B64_LO
ST r2,r0,#W_B64_HI
LD r1,r0,#W_B64_HI
LD r2,r0,#W_B64_LO
LD r15,r0,#W_B64_RET
RET

nix_b64_mul:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_mul
ST r1,r0,#W_B64_LO
ST r2,r0,#W_B64_HI
LD r1,r0,#W_B64_HI
LD r2,r0,#W_B64_LO
LD r15,r0,#W_B64_RET
RET

nix_b64_div:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_div
ST r1,r0,#W_B64_LO
ST r2,r0,#W_B64_HI
LD r1,r0,#W_B64_HI
LD r2,r0,#W_B64_LO
LD r15,r0,#W_B64_RET
RET

nix_b64_lt:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_lt
LD r15,r0,#W_B64_RET
RET

nix_b64_le:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_le
LD r15,r0,#W_B64_RET
RET

nix_b64_gt:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_gt
LD r15,r0,#W_B64_RET
RET

nix_b64_ge:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_ge
LD r15,r0,#W_B64_RET
RET

nix_b64_eq:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_eq
LD r15,r0,#W_B64_RET
RET

nix_b64_ne:
ST r15,r0,#W_B64_RET
ST r1,r0,#W_B64_AHI
ST r2,r0,#W_B64_ALO
ST r3,r0,#W_B64_BHI
ST r4,r0,#W_B64_BLO
LD r1,r0,#W_B64_ALO
LD r2,r0,#W_B64_AHI
LD r3,r0,#W_B64_BLO
LD r4,r0,#W_B64_BHI
CALL @f64_ne
LD r15,r0,#W_B64_RET
RET

; nix_rsubc: r=(r1=const bits) -> W_LM_R - W_LM_ND*const, kept double-float.
nix_rsubc:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_LM_C
LD r1,r0,#W_LM_C
MOVI r2,0
LD r3,r0,#W_LM_ND
MOVI r4,0
CALL @nix_dmul
ST r1,r0,#W_LM_PH
ST r2,r0,#W_LM_PL
LD r1,r0,#W_LM_RH
LD r2,r0,#W_LM_RL
LD r3,r0,#W_LM_PH
LD r4,r0,#W_LM_PL
CALL @nix_dsub
ST r1,r0,#W_LM_RH
ST r2,r0,#W_LM_RL
SUB r14,r14,r13
LD r15,r14,0
RET

; nix_reduce: r1=x bits -> W_LM_RH/RL = x-n*pi/2, W_LM_Q = n&3.
; n = round(x*2/pi); Cody-Waite with five pi/2 parts.
nix_reduce:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_LM_X
LA r2,0x3F22F983
FMUL r3,r1,r2
LA r2,0x3F000000
LA r4,0x80000000
BOOL.8 r5,r3,r4
BOOL.14 r2,r2,r5
FADD r3,r3,r2
CVTFI r4,r3
ST r4,r0,#W_LM_N
MOVI r5,3
BOOL.8 r5,r4,r5
ST r5,r0,#W_LM_Q
CVTIF r5,r4
ST r5,r0,#W_LM_ND
ST r1,r0,#W_LM_RH
MOVI r6,0
ST r6,r0,#W_LM_RL
LA r1,0x3FC90FDB
CALL @nix_rsubc
LA r1,0xB33BBD2E
CALL @nix_rsubc
LA r1,0xA6F72CED
CALL @nix_rsubc
LA r1,0x194C5170
CALL @nix_rsubc
LA r1,0x0BDC1CD1
CALL @nix_rsubc
LD r1,r0,#W_LM_RH
LD r2,r0,#W_LM_RL
LD r3,r0,#W_LM_Q
SUB r14,r14,r13
LD r15,r14,0
RET

; nix_sin_kernel: r=W_LM_RH/RL, |r|<=pi/4 -> r1,r2 = sin(r) double-float.
nix_sin_kernel:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LM_RH
LD r2,r0,#W_LM_RL
LD r3,r0,#W_LM_RH
LD r4,r0,#W_LM_RL
CALL @nix_dmul
ST r1,r0,#W_LM_ZH
ST r2,r0,#W_LM_ZL
LA r1,0x2F2EC9D3
LA r2,0xA2260550
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = S5 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0xB2D72F34
LA r2,0xA622B9CF
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = S4 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0x3638EF1B
LA r2,0xA984E018
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = S3 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0xB9500D01
LA r2,0x2C47D3C5
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = S2 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0x3C088889
LA r2,0xAFEEF076
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = S1 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0xBE2AAAAB
LA r2,0x31AAAAAB
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; return r + r*(z*acc)
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LD r1,r0,#W_LM_RH
LD r2,r0,#W_LM_RL
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LD r1,r0,#W_LM_RH
LD r2,r0,#W_LM_RL
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
SUB r14,r14,r13
LD r15,r14,0
RET

; nix_cos_kernel: r=W_LM_RH/RL, |r|<=pi/4 -> r1,r2 = cos(r) double-float.
nix_cos_kernel:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_LM_RH
LD r2,r0,#W_LM_RL
LD r3,r0,#W_LM_RH
LD r4,r0,#W_LM_RL
CALL @nix_dmul
ST r1,r0,#W_LM_ZH
ST r2,r0,#W_LM_ZL
LA r1,0xAD47D74E
LA r2,0x1F3BE396
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = C5 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0x310F74F6
LA r2,0xA392D38F
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = C4 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0xB493F27C
LA r2,0xA61C52AD
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = C3 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0x37D00D01
LA r2,0xAAC69D4E
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = C2 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0xBAB60B61
LA r2,0x2E13EAE9
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; acc = C1 + z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0x3D2AAAAB
LA r2,0xB0AAAAAB
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dadd
ST r1,r0,#W_LM_AH
ST r2,r0,#W_LM_AL
; q = z*z*acc
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_AH
LD r4,r0,#W_LM_AL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dmul
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
; h = z/2 (exact); return 1 - (h - q)
LD r1,r0,#W_LM_ZH
LD r2,r0,#W_LM_ZL
LA r3,0x3F000000
FMUL r1,r1,r3
FMUL r2,r2,r3
ST r1,r0,#W_LM_PH
ST r2,r0,#W_LM_PL
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dsub
ST r1,r0,#W_LM_TH
ST r2,r0,#W_LM_TL
LA r1,0x3F800000
MOVI r2,0
LD r3,r0,#W_LM_TH
LD r4,r0,#W_LM_TL
CALL @nix_dsub
SUB r14,r14,r13
LD r15,r14,0
RET

; nix_sin_coarse: old float32 path, finite fallback for |x| > 65536.
nix_sin_coarse:
; reduce by 2*pi
LA r2,0x40C90FDB
FDIV r3,r1,r2
CVTFI r3,r3
CVTIF r3,r3
FMUL r3,r3,r2
FSUB r1,r1,r3
; fold into [-pi,pi]
LA r2,0x40490FDB
FCMP r1,r2
JMP[GT] @nsc_hi
LA r2,0xC0490FDB
FCMP r1,r2
JMP[LT] @nsc_lo
JMP @nsc_taylor
nsc_hi:
LA r2,0x40C90FDB
FSUB r1,r1,r2
JMP @nsc_taylor
nsc_lo:
LA r2,0x40C90FDB
FADD r1,r1,r2
nsc_taylor:
; fold into [-pi/2,pi/2]
LA r2,0x3FC90FDB
FCMP r1,r2
JMP[LE] @nsc_chkneg
LA r2,0x40490FDB
FSUB r1,r2,r1
JMP @nsc_poly
nsc_chkneg:
LA r2,0xBFC90FDB
FCMP r1,r2
JMP[GE] @nsc_poly
LA r2,0xC0490FDB
FSUB r1,r2,r1
nsc_poly:
ADD r5,r1,r0
FMUL r2,r5,r5
FMUL r3,r2,r5
LA r4,0x3E2AAAAB
FMUL r3,r3,r4
FSUB r6,r5,r3
FMUL r3,r2,r2
FMUL r3,r3,r5
LA r4,0x3C088889
FMUL r3,r3,r4
FADD r6,r6,r3
FMUL r3,r2,r2
FMUL r3,r3,r2
FMUL r3,r3,r5
LA r4,0x39500D01
FMUL r3,r3,r4
FSUB r6,r6,r3
FMUL r3,r2,r2
FMUL r3,r3,r2
FMUL r3,r3,r2
FMUL r3,r3,r5
LA r4,0x3638EF1D
FMUL r3,r3,r4
FADD r6,r6,r3
FMUL r3,r2,r2
FMUL r3,r3,r2
FMUL r3,r3,r2
FMUL r3,r3,r2
FMUL r3,r3,r5
LA r4,0x32D7322B
FMUL r3,r3,r4
FSUB r6,r6,r3
ADD r1,r6,r0
RET

; ni_sin: r1=float bits -> r1=sin(r1)
ni_sin:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_LM_X
LA r2,0x7FFFFFFF
BOOL.8 r3,r1,r2
ST r3,r0,#W_LM_AX
LA r2,0x7F800000
CMP r3,r2
JMP[GT] @ns_nan
JMP[EQ] @ns_nan
CMP r3,r0
JMP[EQ] @ns_zero
LA r2,0x47800000
CMP r3,r2
JMP[GT] @ns_coarse
LD r1,r0,#W_LM_X
CALL @nix_reduce
MOVI r2,1
BOOL.8 r4,r3,r2
CMP r4,r0
JMP[NE] @ns_cos
CALL @nix_sin_kernel
JMP @ns_sign
ns_cos:
CALL @nix_cos_kernel
ns_sign:
LD r3,r0,#W_LM_Q
MOVI r4,2
BOOL.8 r3,r3,r4
CMP r3,r0
JMP[EQ] @ns_round
LA r3,0x80000000
BOOL.6 r1,r1,r3
BOOL.6 r2,r2,r3
ns_round:
FADD r1,r1,r2
JMP @ns_done
ns_nan:
LA r1,0x7FC00000
JMP @ns_done
ns_zero:
LD r1,r0,#W_LM_X
JMP @ns_done
ns_coarse:
LD r1,r0,#W_LM_X
CALL @nix_sin_coarse
ns_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_cos: r1=float bits -> r1=cos(r1)
ni_cos:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_LM_X
LA r2,0x7FFFFFFF
BOOL.8 r3,r1,r2
ST r3,r0,#W_LM_AX
LA r2,0x7F800000
CMP r3,r2
JMP[GT] @nc_nan
JMP[EQ] @nc_nan
CMP r3,r0
JMP[EQ] @nlc_zero
LA r2,0x47800000
CMP r3,r2
JMP[GT] @nc_coarse
LD r1,r0,#W_LM_X
CALL @nix_reduce
MOVI r2,1
BOOL.8 r4,r3,r2
CMP r4,r0
JMP[NE] @nc_sin
CALL @nix_cos_kernel
JMP @nc_sign
nc_sin:
CALL @nix_sin_kernel
nc_sign:
LD r3,r0,#W_LM_Q
ADDI r3,r3,1
MOVI r4,2
BOOL.8 r3,r3,r4
CMP r3,r0
JMP[EQ] @nc_round
LA r3,0x80000000
BOOL.6 r1,r1,r3
BOOL.6 r2,r2,r3
nc_round:
FADD r1,r1,r2
JMP @nc_done
nc_nan:
LA r1,0x7FC00000
JMP @nc_done
nlc_zero:
LA r1,0x3F800000
JMP @nc_done
nc_coarse:
LD r1,r0,#W_LM_X
LA r2,0x3FC90FDB
FADD r1,r1,r2
CALL @nix_sin_coarse
nc_done:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_pad: r1=count r2=char -> emit count copies
ni_pad:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r14,0
ADD r14,r14,r13
ST r2,r14,0
ADD r14,r14,r13
nip_l:
ADDI r3,r14,-2
LD r1,r3,0
CMP r1,r0
JMP[EQ] @nip_d
SUB r1,r1,r13
ST r1,r3,0
ADDI r3,r14,-1
LD r1,r3,0
CALL @ncc_putc
JMP @nip_l
nip_d:
ADDI r14,r14,-3
LD r15,r14,0
RET

; ni_field_pre: r1=len r2=width r3=padchar -> left padding
ni_field_pre:
ST r15,r14,0
ADD r14,r14,r13
CMP r2,r1
JMP[LE] @nfp_d
SUB r1,r2,r1
ADD r2,r3,r0
CALL @ni_pad
nfp_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_field_post: r1=len r2=width -> right padding with spaces
ni_field_post:
ST r15,r14,0
ADD r14,r14,r13
CMP r2,r1
JMP[LE] @nfo_d
SUB r1,r2,r1
MOVI r2,32
CALL @ni_pad
nfo_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_field_tail: r1=len r2=width -> pad spaces only when the '-' flag is set
ni_field_tail:
ST r15,r14,0
ADD r14,r14,r13
LD r3,r0,#W_PF_FLAGS
MOVI r4,1
BOOL.8 r3,r3,r4
CMP r3,r0
JMP[EQ] @nft_d
CMP r2,r1
JMP[LE] @nft_d
SUB r1,r2,r1
MOVI r2,32
CALL @ni_pad
nft_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_decdigits: r1=value (non-negative) -> r2=digits
ni_decdigits:
MOVI r2,1
nid_l:
MOVI r3,10
CMP r1,r3
JMP[LT] @nid_d
DIVU r1,r1,r3
ADD r2,r2,r13
JMP @nid_l
nid_d:
RET

ni_printf:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_PF_ARGC
ST r0,r0,#W_PF_IDX
MOVI r1,0
CALL @ni_arg
ST r1,r0,#W_PF_FMT
npf_l:
LD r1,r0,#W_PF_FMT
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @npf_done
MOVI r3,37
CMP r2,r3
JMP[EQ] @npf_pct
ADD r1,r2,r0
CALL @ncc_putc
LD r1,r0,#W_PF_FMT
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
JMP @npf_l
npf_pct:
LD r1,r0,#W_PF_FMT
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
ST r0,r0,#W_PF_W
ST r0,r0,#W_PF_FLAGS
ST r0,r0,#W_PF_LL
ST r0,r0,#W_PF_LSTR
LA r3,0xFFFFFFFF
ST r3,r0,#W_PF_PREC
npf_flag_l:
LD r1,r0,#W_PF_FMT
LDB r2,r1,0
CMP r2,r0
JMP[EQ] @npf_done
MOVI r3,45
CMP r2,r3
JMP[NE] @npf_flag_h
LD r3,r0,#W_PF_FLAGS
MOVI r4,1
BOOL.14 r3,r3,r4
ST r3,r0,#W_PF_FLAGS
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
JMP @npf_flag_l
npf_flag_h:
MOVI r3,35
CMP r2,r3
JMP[NE] @npf_flag_z
LD r3,r0,#W_PF_FLAGS
MOVI r4,4
BOOL.14 r3,r3,r4
ST r3,r0,#W_PF_FLAGS
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
JMP @npf_flag_l
npf_flag_z:
MOVI r3,48
CMP r2,r3
JMP[NE] @npf_w_l
LD r3,r0,#W_PF_FLAGS
MOVI r4,2
BOOL.14 r3,r3,r4
ST r3,r0,#W_PF_FLAGS
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
JMP @npf_flag_l
npf_w_l:
LD r1,r0,#W_PF_FMT
LDB r2,r1,0
MOVI r3,42
CMP r2,r3
JMP[NE] @npf_w_digits
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
ST r1,r0,#W_PF_W
CMPS r1,r0
JMP[GE] @npf_w_abs
SUB r1,r0,r1
ST r1,r0,#W_PF_W
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.14 r2,r2,r3
ST r2,r0,#W_PF_FLAGS
npf_w_abs:
LD r1,r0,#W_PF_FMT
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
JMP @npf_w_d
npf_w_digits:
MOVI r3,48
CMP r2,r3
JMP[LT] @npf_w_d
MOVI r3,58
CMP r2,r3
JMP[GE] @npf_w_d
LD r3,r0,#W_PF_W
MOVI r4,10
MUL r3,r3,r4
ADDI r2,r2,-48
ADD r3,r3,r2
ST r3,r0,#W_PF_W
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
JMP @npf_w_l
npf_w_d:
LD r1,r0,#W_PF_FMT
LDB r2,r1,0
MOVI r3,46
CMP r2,r3
JMP[NE] @npf_prec_done
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
MOVI r3,0
ST r3,r0,#W_PF_PREC
npf_prec_l:
LD r1,r0,#W_PF_FMT
LDB r2,r1,0
MOVI r3,42
CMP r2,r3
JMP[NE] @npf_prec_digits
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
CMPS r1,r0
JMP[GE] @npf_prec_abs
MOVI r1,0
npf_prec_abs:
ST r1,r0,#W_PF_PREC
LD r1,r0,#W_PF_FMT
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
JMP @npf_prec_done
npf_prec_digits:
MOVI r3,48
CMP r2,r3
JMP[LT] @npf_prec_done
MOVI r3,58
CMP r2,r3
JMP[GE] @npf_prec_done
LD r3,r0,#W_PF_PREC
MOVI r4,10
MUL r3,r3,r4
ADDI r2,r2,-48
ADD r3,r3,r2
ST r3,r0,#W_PF_PREC
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
JMP @npf_prec_l
npf_prec_done:
LD r1,r0,#W_PF_FMT
LDB r2,r1,0
MOVI r3,122
CMP r2,r3
JMP[EQ] @npf_len_z
MOVI r3,108
CMP r2,r3
JMP[NE] @npf_fmt
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
LDB r2,r1,0
MOVI r3,108
CMP r2,r3
JMP[NE] @npf_single_l
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
LDB r2,r1,0
MOVI r3,1
ST r3,r0,#W_PF_LL
ST r0,r0,#W_PF_LSTR
JMP @npf_fmt
npf_single_l:
MOVI r3,1
ST r3,r0,#W_PF_LSTR
JMP @npf_fmt
npf_len_z:
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
LDB r2,r1,0
MOVI r3,1
ST r3,r0,#W_PF_LL
ST r0,r0,#W_PF_LSTR
npf_fmt:
ST r2,r0,#W_PF_CASE
MOVI r3,100
CMP r2,r3
JMP[EQ] @npf_int
MOVI r3,105
CMP r2,r3
JMP[EQ] @npf_int
MOVI r3,117
CMP r2,r3
JMP[EQ] @npf_uint
MOVI r3,111
CMP r2,r3
JMP[EQ] @npf_uint
MOVI r3,120
CMP r2,r3
JMP[EQ] @npf_hex_low
MOVI r3,88
CMP r2,r3
JMP[EQ] @npf_hex_up
MOVI r3,99
CMP r2,r3
JMP[EQ] @npf_char
MOVI r3,115
CMP r2,r3
JMP[EQ] @npf_str
MOVI r3,112
CMP r2,r3
JMP[EQ] @npf_hex_low
MOVI r3,101
CMP r2,r3
JMP[EQ] @npf_exp
MOVI r3,69
CMP r2,r3
JMP[EQ] @npf_exp
MOVI r3,102
CMP r2,r3
JMP[EQ] @npf_float
MOVI r3,70
CMP r2,r3
JMP[EQ] @npf_float
MOVI r3,103
CMP r2,r3
JMP[EQ] @npf_g
MOVI r3,71
CMP r2,r3
JMP[EQ] @npf_g
MOVI r3,37
CMP r2,r3
JMP[EQ] @npf_pctc
ADD r1,r2,r0
CALL @ncc_putc
JMP @npf_adv
npf_int:
LD r1,r0,#W_PF_LL
CMP r1,r0
JMP[NE] @npf_ll_signed
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
ST r1,r0,#W_PF_VAL
ST r0,r0,#W_PF_NEG
CMPS r1,r0
JMP[GE] @npf_i_abs
MOVI r2,1
ST r2,r0,#W_PF_NEG
SUB r1,r0,r1
npf_i_abs:
ST r1,r0,#W_PF_TMP
CALL @ni_decdigits
LA r3,0xFFFFFFFF
LD r1,r0,#W_PF_PREC
CMP r1,r3
JMP[NE] @npf_i_prec
LD r1,r0,#W_PF_NEG
ADD r2,r2,r1
ST r2,r0,#W_PF_LEN
MOVI r1,32
LD r2,r0,#W_PF_FLAGS
MOVI r3,2
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @npf_i_pad
LD r2,r0,#W_PF_NEG
CMP r2,r0
JMP[NE] @npf_i_pad
MOVI r1,48
npf_i_pad:
ST r1,r0,#W_PF_PAD
; negative zero-padded: sign first, zeros, then magnitude
LD r2,r0,#W_PF_NEG
CMP r2,r0
JMP[EQ] @npf_i_normal
LD r2,r0,#W_PF_FLAGS
MOVI r3,2
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @npf_i_normal
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npf_i_normal
MOVI r1,45
CALL @ncc_putc
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CMP r2,r1
JMP[LE] @npf_i_negmag
SUB r1,r2,r1
MOVI r2,48
CALL @ni_pad
npf_i_negmag:
LD r5,r0,#W_PF_TMP
CALL @putudec
JMP @npf_i_adv
npf_i_normal:
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npf_i_print
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
LD r3,r0,#W_PF_PAD
CALL @ni_field_pre
npf_i_print:
LD r5,r0,#W_PF_VAL
CALL @putdec
npf_i_adv:
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv
npf_i_prec:
; precision: sign, zero pad to prec digits, then digits
LD r4,r0,#W_PF_NEG
CMP r4,r0
JMP[EQ] @npf_ip_nosign
MOVI r1,45
CALL @ncc_putc
npf_ip_nosign:
LD r2,r0,#W_PF_LEN
LD r1,r0,#W_PF_PREC
LD r2,r0,#W_PF_TMP
ADD r1,r1,r0
CALL @ni_decdigits
LD r1,r0,#W_PF_PREC
SUB r1,r1,r2
CMP r1,r0
JMP[LE] @npf_ip_digits
MOVI r2,48
CALL @ni_pad
npf_ip_digits:
LD r5,r0,#W_PF_TMP
CALL @putudec
LD r2,r0,#W_PF_PREC
LD r1,r0,#W_PF_NEG
ADD r2,r2,r1
ST r2,r0,#W_PF_LEN
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv


; ---- long long printf ------------------------------------------------
npf_ll_get:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
ST r1,r0,#W_LLD0
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
ST r1,r0,#W_LLD1
SUB r14,r14,r13
LD r15,r14,0
RET

npf_ll_signed:
CALL @npf_ll_get
ST r0,r0,#W_PF_NEG
LD r2,r0,#W_LLD1
CMPS r2,r0
JMP[GE] @npf_ll_sp
MOVI r2,1
ST r2,r0,#W_PF_NEG
LD r1,r0,#W_LLD0
LD r2,r0,#W_LLD1
CALL @ll_neg_pair
ST r1,r0,#W_LLD0
ST r2,r0,#W_LLD1
npf_ll_sp:
MOVI r1,10
CALL @ll_fmt_base
JMP @npf_ll_emit

npf_ll_unsigned:
CALL @npf_ll_get
ST r0,r0,#W_PF_NEG
LD r1,r0,#W_PF_CASE
MOVI r2,111
CMP r1,r2
JMP[EQ] @npf_ll_oct
MOVI r1,10
CALL @ll_fmt_base
JMP @npf_ll_emit
npf_ll_oct:
MOVI r1,8
CALL @ll_fmt_base
JMP @npf_ll_emit

npf_ll_hex:
CALL @npf_ll_get
ST r0,r0,#W_PF_NEG
CALL @ll_fmt16
LD r3,r0,#W_PF_CASE
CMP r3,r0
JMP[NE] @npf_ll_emit
; lowercase a-f in place
LA r4,#LLFMT
MOVI r5,0
nllx_lc:
CMP r5,r2
JMP[GE] @npf_ll_emit
ADD r6,r4,r5
LDB r7,r6,0
MOVI r8,65
CMP r7,r8
JMP[LT] @nllx_n
MOVI r8,70
CMP r7,r8
JMP[GT] @nllx_n
ADDI r7,r7,32
STB r7,r6,0
nllx_n:
ADD r5,r5,r13
JMP @nllx_lc

npf_ll_emit:
ST r2,r0,#W_PF_TMP
ST r0,r0,#W_PF_VAL
LD r3,r0,#W_PF_PREC
LA r4,0xFFFFFFFF
CMP r3,r4
JMP[EQ] @nll_zpd
CMP r3,r2
JMP[LE] @nll_zpd
SUB r3,r3,r2
ST r3,r0,#W_PF_VAL
nll_zpd:
LD r1,r0,#W_PF_TMP
LD r2,r0,#W_PF_VAL
ADD r1,r1,r2
LD r3,r0,#W_PF_NEG
ADD r1,r1,r3
ST r1,r0,#W_PF_LEN
; leading spaces unless zero flag or left flag
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @nll_nolead
LD r2,r0,#W_PF_FLAGS
MOVI r3,2
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @nll_nolead
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CMP r2,r1
JMP[LE] @nll_nolead
SUB r1,r2,r1
MOVI r2,32
CALL @ni_pad
nll_nolead:
; sign
LD r2,r0,#W_PF_NEG
CMP r2,r0
JMP[EQ] @nll_nosign
MOVI r1,45
CALL @ncc_putc
nll_nosign:
; zero flag padding
LD r2,r0,#W_PF_FLAGS
MOVI r3,2
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @nll_nozero
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CMP r2,r1
JMP[LE] @nll_nozero
SUB r1,r2,r1
MOVI r2,48
CALL @ni_pad
nll_nozero:
; precision zeros
LD r1,r0,#W_PF_VAL
CMP r1,r0
JMP[EQ] @nll_digits
MOVI r2,48
CALL @ni_pad
nll_digits:
LA r4,#LLFMT
LD r5,r0,#W_PF_TMP
nll_dl:
CMP r5,r0
JMP[EQ] @nll_tail
LDB r1,r4,0
ST r4,r0,#W_PF_TMP
ST r5,r0,#W_PF_VAL
CALL @ncc_putc
LD r4,r0,#W_PF_TMP
LD r5,r0,#W_PF_VAL
ADD r4,r4,r13
SUB r5,r5,r13
JMP @nll_dl
nll_tail:
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @npf_adv
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CMP r2,r1
JMP[LE] @npf_adv
SUB r1,r2,r1
MOVI r2,32
CALL @ni_pad
JMP @npf_adv

npf_exp:
MOVI r3,101
CMP r2,r3
JMP[EQ] @npf_exp_lc
MOVI r2,1
JMP @npf_exp_set
npf_exp_lc:
MOVI r2,0
npf_exp_set:
ST r2,r0,#W_PF_CASE
CALL @ni_arg_double64
CALL @nf64_e
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npf_e_emit
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
MOVI r3,32
CALL @ni_field_pre
npf_e_emit:
CALL @nf64_emit
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv

; ni_ecalc: r1=float bits r2=precision -> r3=length; sets W_F2* and W_F2EXP
ni_ecalc:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_F2V
ST r2,r0,#W_F2P
LA r4,0xFFFFFFFF
CMP r2,r4
JMP[NE] @nec_have
MOVI r2,6
ST r2,r0,#W_F2P
nec_have:
LD r2,r0,#W_F2P
MOVI r4,9
CMP r2,r4
JMP[LE] @nec_ok
MOVI r2,9
ST r2,r0,#W_F2P
nec_ok:
LD r5,r0,#W_F2V
LA r4,0x80000000
BOOL.8 r6,r5,r4
ST r0,r0,#W_F2NEG
ST r0,r0,#W_F2SIGN2
CMP r6,r0
JMP[EQ] @nec_pos
MOVI r6,1
ST r6,r0,#W_F2NEG
ST r6,r0,#W_F2SIGN2
LA r4,0x7FFFFFFF
BOOL.8 r5,r5,r4
nec_pos:
ST r0,r0,#W_F2EXP
CMP r5,r0
JMP[EQ] @nec_zero
nec_hi:
LA r4,0x41200000
FCMP r5,r4
JMP[LT] @nec_lo
FDIV r5,r5,r4
LD r2,r0,#W_F2EXP
ADD r2,r2,r13
ST r2,r0,#W_F2EXP
JMP @nec_hi
nec_lo:
LA r4,0x3F800000
FCMP r5,r4
JMP[GE] @nec_done
LA r4,0x41200000
FMUL r5,r5,r4
LD r2,r0,#W_F2EXP
SUB r2,r2,r13
ST r2,r0,#W_F2EXP
JMP @nec_lo
nec_done:
LD r2,r0,#W_F2P
ADD r1,r5,r0
CALL @ni_fcalc
LD r2,r0,#W_F2SIGN2
ST r2,r0,#W_F2NEG
JMP @nec_len
nec_zero:
ST r0,r0,#W_F2EXP
MOVI r1,0
LD r2,r0,#W_F2P
CALL @ni_fcalc
nec_len:
; exponent digit count first (ni_decdigits clobbers r3)
LD r1,r0,#W_F2EXP
CMPS r1,r0
JMP[GE] @nec_abs
SUB r1,r0,r1
nec_abs:
CALL @ni_decdigits
ST r2,r0,#W_F2TMP
; length = sign + 1 digit + (p ? 1+p : 0) + 'e' + exp sign + max(2,digits)
LD r3,r0,#W_F2NEG
ADD r3,r3,r13
LD r1,r0,#W_F2P
CMP r1,r0
JMP[EQ] @nec_len2
ADD r3,r3,r1
ADD r3,r3,r13
nec_len2:
ADD r3,r3,r13
ADD r3,r3,r13
LD r1,r0,#W_F2TMP
MOVI r2,2
CMP r1,r2
JMP[GE] @nec_len3
MOVI r1,2
nec_len3:
ADD r3,r3,r1
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_eemit: sign mantissa e exp using W_F2* state
ni_eemit:
ST r15,r14,0
ADD r14,r14,r13
LD r4,r0,#W_F2NEG
CMP r4,r0
JMP[EQ] @nee_nosign
MOVI r1,45
CALL @ncc_putc
nee_nosign:
LD r5,r0,#W_F2I
CALL @putudec
LD r1,r0,#W_F2P
CMP r1,r0
JMP[EQ] @nee_exp
MOVI r1,46
CALL @ncc_putc
LD r1,r0,#W_F2F
CALL @ni_decdigits
LD r1,r0,#W_F2P
SUB r1,r1,r2
CMP r1,r0
JMP[LE] @nee_frac
MOVI r2,48
CALL @ni_pad
nee_frac:
LD r5,r0,#W_F2F
CALL @putudec
nee_exp:
LD r3,r0,#W_PF_CASE
MOVI r1,101
CMP r3,r0
JMP[EQ] @nee_emark
MOVI r1,69
nee_emark:
CALL @ncc_putc
LD r2,r0,#W_F2EXP
ST r2,r0,#W_F2TMP
CMPS r2,r0
JMP[GE] @nee_epos
MOVI r1,45
CALL @ncc_putc
LD r2,r0,#W_F2TMP
SUB r2,r0,r2
ST r2,r0,#W_F2TMP
JMP @nee_edigits
nee_epos:
MOVI r1,43
CALL @ncc_putc
nee_edigits:
LD r2,r0,#W_F2TMP
MOVI r1,10
CMP r2,r1
JMP[GE] @nee_e2
MOVI r1,48
CALL @ncc_putc
nee_e2:
LD r5,r0,#W_F2TMP
CALL @putudec
SUB r14,r14,r13
LD r15,r14,0
RET

; %g/%G: precision P (default 6, 0 -> 1), choose %e when X < -4 or X >= P,
; otherwise fixed with P-1-X fraction digits; trailing zeros removed unless '#'.
npf_g:
MOVI r3,103
CMP r2,r3
JMP[NE] @npfg_up
MOVI r2,0
JMP @npfg_case
npfg_up:
MOVI r2,1
npfg_case:
ST r2,r0,#W_PF_CASE
CALL @ni_arg_double64
CALL @nf64_g
LD r2,r0,#W_PF_FLAGS
MOVI r3,2
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @npfg_space
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npfg_space
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CMP r2,r1
JMP[LE] @npfg_emit
LD r4,r0,#W_PF_NEG
CMP r4,r0
JMP[EQ] @npfg_zero
MOVI r1,45
CALL @ncc_putc
ST r0,r0,#W_PF_NEG
npfg_zero:
LD r1,r0,#W_PF_W
LD r2,r0,#W_PF_LEN
SUB r1,r1,r2
MOVI r2,48
CALL @ni_pad
JMP @npfg_emit
npfg_space:
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npfg_emit
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
MOVI r3,32
CALL @ni_field_pre
npfg_emit:
CALL @nf64_emit
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv

; ni_gprec: r1 = normalized %g precision
ni_gprec:
LD r1,r0,#W_PF_PREC
LA r2,0xFFFFFFFF
CMP r1,r2
JMP[NE] @ngp_have
MOVI r1,6
ngp_have:
CMP r1,r0
JMP[NE] @ngp_d
MOVI r1,1
ngp_d:
RET

; ni_gtrim: drop trailing zero fraction digits unless '#' is set
ni_gtrim:
LD r1,r0,#W_PF_FLAGS
MOVI r2,4
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @ngt_d
LD r2,r0,#W_F2P
ngt_l:
CMP r2,r0
JMP[EQ] @ngt_d
LD r1,r0,#W_F2F
MOVI r3,10
MODU r4,r1,r3
CMP r4,r0
JMP[NE] @ngt_d
DIVU r1,r1,r3
ST r1,r0,#W_F2F
SUB r2,r2,r13
ST r2,r0,#W_F2P
JMP @ngt_l
ngt_d:
RET

; ni_glen_fix: length of the fixed %g form
ni_glen_fix:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_F2NEG
ST r1,r0,#W_F2TMP
LD r1,r0,#W_F2I
CALL @ni_decdigits
LD r3,r0,#W_F2TMP
ADD r3,r3,r2
LD r1,r0,#W_F2P
CMP r1,r0
JMP[EQ] @nglf_d
ADD r3,r3,r1
ADD r3,r3,r13
nglf_d:
ST r3,r0,#W_PF_LEN
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_glen_exp: length of the scientific %g form
ni_glen_exp:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_F2NEG
ST r1,r0,#W_F2TMP
LD r1,r0,#W_F2I
CALL @ni_decdigits
LD r3,r0,#W_F2TMP
ADD r3,r3,r2
LD r1,r0,#W_F2P
CMP r1,r0
JMP[EQ] @ngle_2
ADD r3,r3,r1
ADD r3,r3,r13
ngle_2:
ADD r3,r3,r13
ADD r3,r3,r13
LD r1,r0,#W_F2EXP
CMPS r1,r0
JMP[GE] @ngle_abs
SUB r1,r0,r1
ngle_abs:
CALL @ni_decdigits
MOVI r4,2
CMP r2,r4
JMP[GE] @ngle_3
MOVI r2,2
ngle_3:
ADD r3,r3,r2
ST r3,r0,#W_PF_LEN
SUB r14,r14,r13
LD r15,r14,0
RET

npf_float:
MOVI r3,70
CMP r2,r3
JMP[NE] @npf_f_lc
MOVI r2,1
JMP @npf_f_case
npf_f_lc:
MOVI r2,0
npf_f_case:
ST r2,r0,#W_PF_CASE
CALL @ni_arg_double64
CALL @nf64_f
; zero padding takes precedence when the '-' flag is not set
LD r2,r0,#W_PF_FLAGS
MOVI r3,2
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @npf_f_spacepad
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npf_f_spacepad
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CMP r2,r1
JMP[LE] @npf_f_emit
LD r4,r0,#W_PF_NEG
CMP r4,r0
JMP[EQ] @npf_f_zero
MOVI r1,45
CALL @ncc_putc
ST r0,r0,#W_PF_NEG
npf_f_zero:
LD r1,r0,#W_PF_W
LD r2,r0,#W_PF_LEN
SUB r1,r1,r2
MOVI r2,48
CALL @ni_pad
JMP @npf_f_emit
npf_f_spacepad:
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npf_f_emit
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
MOVI r3,32
CALL @ni_field_pre
npf_f_emit:
CALL @nf64_emit
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv

; ni_fcalc: r1=float bits r2=precision -> r3=length; sets W_F2*
ni_fcalc:
ST r15,r14,0
ADD r14,r14,r13
ST r0,r0,#W_F2BIG
ST r1,r0,#W_F2V
ST r2,r0,#W_F2P
; large magnitudes use decimal scaling instead of int32 conversion
LD r5,r0,#W_F2V
LA r4,0x7FFFFFFF
BOOL.8 r5,r5,r4
LA r4,0x4F000000
FCMP r5,r4
JMP[LT] @nfc_norm
SUB r14,r14,r13
LD r15,r14,0
JMP @ni_fbig_calc
nfc_norm:
LA r4,0xFFFFFFFF
CMP r2,r4
JMP[NE] @nfc_have
MOVI r2,6
ST r2,r0,#W_F2P
nfc_have:
LD r2,r0,#W_F2P
MOVI r4,9
CMP r2,r4
JMP[LE] @nfc_ok
MOVI r2,9
ST r2,r0,#W_F2P
nfc_ok:
LD r5,r0,#W_F2V
LA r4,0x80000000
BOOL.8 r6,r5,r4
ST r0,r0,#W_F2NEG
CMP r6,r0
JMP[EQ] @nfc_pos
MOVI r6,1
ST r6,r0,#W_F2NEG
LA r4,0x7FFFFFFF
BOOL.8 r5,r5,r4
ST r5,r0,#W_F2V
nfc_pos:
MOVI r7,1
LD r3,r0,#W_F2P
nfc_sc:
CMP r3,r0
JMP[EQ] @nfc_scd
MOVI r4,10
MUL r7,r7,r4
SUB r3,r3,r13
JMP @nfc_sc
nfc_scd:
ST r7,r0,#W_F2S
CVTIF r8,r7
CVTFI r9,r5
ST r9,r0,#W_F2I
CVTIF r10,r9
FSUB r11,r5,r10
FMUL r11,r11,r8
LA r4,0x3F000000
FADD r11,r11,r4
CVTFI r11,r11
CMP r11,r7
JMP[LT] @nfc_nc
ADD r9,r9,r13
ST r9,r0,#W_F2I
SUB r11,r11,r7
nfc_nc:
ST r11,r0,#W_F2F
; length = sign + int digits + (p ? 1+p : 0)
LD r1,r0,#W_F2I
CALL @ni_decdigits
LD r3,r0,#W_F2NEG
ADD r3,r3,r2
LD r1,r0,#W_F2P
CMP r1,r0
JMP[EQ] @nfc_d
ADD r3,r3,r1
ADD r3,r3,r13
nfc_d:
ST r3,r0,#W_F2L
ADD r1,r3,r0
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_femit: print W_F2* fixed-point state
ni_femit:
ST r15,r14,0
ADD r14,r14,r13
LD r4,r0,#W_F2BIG
CMP r4,r0
JMP[EQ] @nfe_norm
SUB r14,r14,r13
LD r15,r14,0
JMP @ni_fbig_emit
nfe_norm:
LD r4,r0,#W_F2NEG
CMP r4,r0
JMP[EQ] @nfe_nosign
MOVI r1,45
CALL @ncc_putc
nfe_nosign:
LD r5,r0,#W_F2I
CALL @putudec
LD r1,r0,#W_F2P
CMP r1,r0
JMP[EQ] @nfe_d
MOVI r1,46
CALL @ncc_putc
LD r1,r0,#W_F2F
CALL @ni_decdigits
LD r1,r0,#W_F2P
SUB r1,r1,r2
CMP r1,r0
JMP[LE] @nfe_frac
MOVI r2,48
CALL @ni_pad
nfe_frac:
LD r5,r0,#W_F2F
CALL @putudec
nfe_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_big_pair: r1=abs float bits (<2^64) -> W_LLD pair, r2=digit length at LLFMT
ni_big_pair:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#R_SP
ST r1,r2,0
ADD r2,r2,r13
ST r2,r0,#R_SP
ST r0,r0,#W_LLS
CALL @ll_from_f
LD r2,r0,#R_SP
ADDI r2,r2,-2
LD r3,r2,0
LD r4,r2,1
ST r2,r0,#R_SP
ST r3,r0,#W_LLD0
ST r4,r0,#W_LLD1
MOVI r1,10
CALL @ll_fmt_base
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_fbig_calc: r1=float bits r2=precision -> r3=length (|v| >= 2^31)
ni_fbig_calc:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_F2V
ST r2,r0,#W_F2P
MOVI r1,1
ST r1,r0,#W_F2BIG
LA r4,0xFFFFFFFF
LD r2,r0,#W_F2P
CMP r2,r4
JMP[NE] @nfb_have
MOVI r2,6
ST r2,r0,#W_F2P
nfb_have:
LD r2,r0,#W_F2P
MOVI r4,9
CMP r2,r4
JMP[LE] @nfb_ok
MOVI r2,9
ST r2,r0,#W_F2P
nfb_ok:
LD r5,r0,#W_F2V
LA r4,0x80000000
BOOL.8 r6,r5,r4
ST r0,r0,#W_F2NEG
CMP r6,r0
JMP[EQ] @nfb_pos
MOVI r6,1
ST r6,r0,#W_F2NEG
LA r4,0x7FFFFFFF
BOOL.8 r5,r5,r4
ST r5,r0,#W_F2V
nfb_pos:
LD r5,r0,#W_F2V
LA r4,0x5F800000
FCMP r5,r4
JMP[GE] @nfb_scaled
ADD r1,r5,r0
CALL @ni_big_pair
ADD r1,r2,r0
JMP @nfb_have_d
nfb_scaled:
MOVI r1,1
LA r4,0x41200000
nfb_c:
FCMP r5,r4
JMP[LT] @nfb_cd
FDIV r5,r5,r4
ADD r1,r1,r13
JMP @nfb_c
nfb_cd:
nfb_have_d:
ST r1,r0,#W_F2I
ST r5,r0,#W_F2S
LD r3,r0,#W_F2NEG
ADD r3,r3,r1
LD r1,r0,#W_F2P
CMP r1,r0
JMP[EQ] @nfb_d
ADD r3,r3,r1
ADD r3,r3,r13
nfb_d:
ST r3,r0,#W_F2L
ADD r1,r3,r0
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_fbig_emit: print W_F2* fixed-point for large magnitudes
ni_fbig_emit:
ST r15,r14,0
ADD r14,r14,r13
LD r4,r0,#W_F2NEG
CMP r4,r0
JMP[EQ] @nfe_b_nosign
MOVI r1,45
CALL @ncc_putc
nfe_b_nosign:
LD r5,r0,#W_F2V
LA r4,0x5F800000
FCMP r5,r4
JMP[GE] @nfe_b_scaled
ADD r1,r5,r0
CALL @ni_big_pair
ST r2,r0,#W_F2L
LA r4,#LLFMT
MOVI r6,0
nfe_b_lll:
LD r1,r0,#W_F2L
CMP r6,r1
JMP[GE] @nfe_b_frac0
ADD r7,r4,r6
LDB r1,r7,0
CALL @ncc_putc
ADD r6,r6,r13
JMP @nfe_b_lll
nfe_b_scaled:
LD r6,r0,#W_F2I
LD r5,r0,#W_F2S
nfe_b_int:
CVTFI r7,r5
ADDI r1,r7,48
CALL @ncc_putc
ADDI r1,r7,48
CVTIF r8,r7
FSUB r5,r5,r8
LA r4,0x41200000
FMUL r5,r5,r4
SUB r6,r6,r13
CMP r6,r0
JMP[NE] @nfe_b_int
nfe_b_frac0:
LD r1,r0,#W_F2P
CMP r1,r0
JMP[EQ] @nfe_b_d
MOVI r1,46
CALL @ncc_putc
LD r6,r0,#W_F2P
nfe_b_frac:
MOVI r1,48
CALL @ncc_putc
SUB r6,r6,r13
CMP r6,r0
JMP[NE] @nfe_b_frac
nfe_b_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_putsn: r1=ptr r2=len
ni_putsn:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_F2V
ST r2,r0,#W_F2P
nps_l:
LD r2,r0,#W_F2P
CMP r2,r0
JMP[EQ] @nps_d
LD r1,r0,#W_F2V
LDB r1,r1,0
CALL @ncc_putc
LD r1,r0,#W_F2V
ADD r1,r1,r13
ST r1,r0,#W_F2V
LD r2,r0,#W_F2P
SUB r2,r2,r13
ST r2,r0,#W_F2P
JMP @nps_l
nps_d:
SUB r14,r14,r13
LD r15,r14,0
RET

npf_uint:
LD r1,r0,#W_PF_LL
CMP r1,r0
JMP[NE] @npf_ll_unsigned
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
ST r1,r0,#W_PF_VAL
CALL @ni_decdigits
ST r2,r0,#W_PF_LEN
MOVI r1,32
LD r2,r0,#W_PF_FLAGS
MOVI r3,2
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @npf_u_pad
MOVI r1,48
npf_u_pad:
ST r1,r0,#W_PF_PAD
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npf_u_print
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
LD r3,r0,#W_PF_PAD
CALL @ni_field_pre
npf_u_print:
LD r5,r0,#W_PF_VAL
CALL @putudec
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv
npf_hex_low:
MOVI r2,0
ST r2,r0,#W_PF_CASE
JMP @npf_hex
npf_hex_up:
MOVI r2,1
ST r2,r0,#W_PF_CASE
npf_hex:
LD r1,r0,#W_PF_LL
CMP r1,r0
JMP[NE] @npf_ll_hex
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
ST r1,r0,#W_PF_VAL
CALL @ni_hexdigits
ST r2,r0,#W_PF_LEN
MOVI r1,32
LD r2,r0,#W_PF_FLAGS
MOVI r3,2
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @npf_h_pad
MOVI r1,48
npf_h_pad:
ST r1,r0,#W_PF_PAD
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npf_h_print
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
LD r3,r0,#W_PF_PAD
CALL @ni_field_pre
npf_h_print:
LD r1,r0,#W_PF_VAL
LD r2,r0,#W_PF_CASE
CALL @ni_hexmin
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv
npf_char:
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
ST r1,r0,#W_PF_VAL
MOVI r1,1
ST r1,r0,#W_PF_PAD
LD r1,r0,#W_PF_FLAGS
MOVI r2,1
BOOL.8 r1,r1,r2
CMP r1,r0
JMP[NE] @npf_c_print
MOVI r1,1
LD r2,r0,#W_PF_W
MOVI r3,32
CALL @ni_field_pre
npf_c_print:
LD r1,r0,#W_PF_VAL
MOVI r2,255
BOOL.8 r1,r1,r2
CALL @ncc_putc
MOVI r1,1
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv
npf_str:
LD r1,r0,#W_PF_LSTR
CMP r1,r0
JMP[NE] @npf_lstr
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
ST r1,r0,#W_PF_VAL
CALL @ni_strlen
ST r1,r0,#W_PF_LEN
LA r2,0xFFFFFFFF
LD r1,r0,#W_PF_PREC
CMP r1,r2
JMP[EQ] @npf_s_noprec
LD r2,r0,#W_PF_LEN
CMP r1,r2
JMP[GE] @npf_s_noprec
ST r1,r0,#W_PF_LEN
npf_s_noprec:
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npf_s_print
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
MOVI r3,32
CALL @ni_field_pre
npf_s_print:
LD r1,r0,#W_PF_VAL
LD r2,r0,#W_PF_LEN
CALL @ni_putsn
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv
npf_lstr:
LD r1,r0,#W_PF_IDX
ADD r1,r1,r13
ST r1,r0,#W_PF_IDX
CALL @ni_arg
ST r1,r0,#W_PF_VAL
ST r0,r0,#W_PF_LEN
npf_ls_l:
LD r2,r0,#W_PF_PREC
LA r3,0xFFFFFFFF
CMP r2,r3
JMP[EQ] @npf_ls_load
LD r1,r0,#W_PF_LEN
CMP r1,r2
JMP[GE] @npf_ls_have
npf_ls_load:
LD r1,r0,#W_PF_VAL
LD r2,r0,#W_PF_LEN
SHL r2,r2,2
ADD r1,r1,r2
MOVI r2,#SZ_32
CALL @ni_loadv
CMP r1,r0
JMP[EQ] @npf_ls_have
LD r2,r0,#W_PF_LEN
ADD r2,r2,r13
ST r2,r0,#W_PF_LEN
JMP @npf_ls_l
npf_ls_have:
LD r2,r0,#W_PF_FLAGS
MOVI r3,1
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @npf_ls_print
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
MOVI r3,32
CALL @ni_field_pre
npf_ls_print:
ST r0,r0,#W_PF_TMP
npf_ls_pl:
LD r1,r0,#W_PF_TMP
LD r2,r0,#W_PF_LEN
CMP r1,r2
JMP[GE] @npf_ls_tail
LD r3,r0,#W_PF_VAL
SHL r1,r1,2
ADD r1,r3,r1
MOVI r2,#SZ_32
CALL @ni_loadv
MOVI r2,255
BOOL.8 r1,r1,r2
CALL @ncc_putc
LD r1,r0,#W_PF_TMP
ADD r1,r1,r13
ST r1,r0,#W_PF_TMP
JMP @npf_ls_pl
npf_ls_tail:
LD r1,r0,#W_PF_LEN
LD r2,r0,#W_PF_W
CALL @ni_field_tail
JMP @npf_adv
npf_pctc:
MOVI r1,37
CALL @ncc_putc
npf_adv:
LD r1,r0,#W_PF_FMT
ADD r1,r1,r13
ST r1,r0,#W_PF_FMT
JMP @npf_l
npf_done:
LD r1,r0,#W_CALLWORDS
LD r2,r0,#R_SP
SUB r2,r2,r1
ST r2,r0,#R_SP
MOVI r1,0
CALL @ni_push
SUB r14,r14,r13
LD r15,r14,0
RET


; byte helpers
ni_memcpy_raw: ; r1=dst r2=src r3=n
nmm_l:
CMP r3,r0
JMP[EQ] @nmm_d
LDB r4,r2,0
STB r4,r1,0
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @nmm_l
nmm_d:
RET
ni_memset_raw: ; r1=dst r2=byte r3=n
nms_l:
CMP r3,r0
JMP[EQ] @nms_d
STB r2,r1,0
ADD r1,r1,r13
SUB r3,r3,r13
JMP @nms_l
nms_d:
RET

; ---- free-list C heap (4-byte aligned, coalescing) -----------------
; Header word: size_words | 0x80000000 when allocated.
; Block layout (word addresses): [header][payload...][footer].
; Free payload words 0/1 hold next/prev; minimum block = 4 words.
; The whole heap starts as one free block; ncc_run resets the allocator.

ni_heap_init:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_HEAP_INIT
CMP r1,r0
JMP[NE] @nhi_d
MOVI r1,1
ST r1,r0,#W_HEAP_INIT
LA r1,#C_HEAP
SHR r1,r1,2
LD r2,r0,#W_HEAP_LIMIT
CMP r2,r0
JMP[NE] @nhi_have
; start with 256 KiB and grow on demand up to C_HEAP_END
LA r2,0x7F98A0
ST r2,r0,#W_HEAP_LIMIT
nhi_have:
LD r3,r0,#W_HEAP_END
CMP r2,r3
JMP[LE] @nhi_clamp
ADD r2,r3,r0
ST r2,r0,#W_HEAP_LIMIT
nhi_clamp:
SHR r2,r2,2
SUB r2,r2,r1
CMP r2,r0
JMP[EQ] @nhi_empty
ST r2,r1,0
ADD r3,r1,r2
ADDI r3,r3,-1
ST r2,r3,0
ST r0,r1,1
ST r0,r1,2
ST r1,r0,#W_FREELIST
JMP @nhi_d
nhi_empty:
ST r0,r0,#W_FREELIST
nhi_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_heap_grow: extend the contiguous heap toward C_HEAP_END.
; r1 = requested words -> r1=1 if grown, 0 if full.
; The new tail is inserted as a free block; if the old tail is free,
; the two are merged. The C stack and N16T buffers are above C_HEAP_END.
ni_heap_grow:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ALLOC_NEED
LD r1,r0,#W_HEAP_LIMIT
CMP r1,r0
JMP[EQ] @nhg_no
LD r2,r0,#W_HEAP_END
CMP r1,r2
JMP[GE] @nhg_no
LA r3,0x40000
LD r4,r0,#W_ALLOC_NEED
SHL r4,r4,2
ADDI r4,r4,8
CMP r4,r3
JMP[LE] @nhg_use
ADD r3,r4,r0
nhg_use:
ADD r2,r1,r3
LD r5,r0,#W_HEAP_END
CMP r2,r5
JMP[LE] @nhg_fit
ADD r2,r5,r0
nhg_fit:
SUB r3,r2,r1
MOVI r4,16
CMP r3,r4
JMP[LT] @nhg_no
ST r2,r0,#W_HEAP_LIMIT
SHR r5,r1,2
SHR r6,r2,2
SUB r7,r6,r5
ST r5,r0,#W_ALLOC_OLD
ST r7,r0,#W_ALLOC_A
; If a free block ends exactly at the old limit, absorb it.
LD r1,r0,#W_FREELIST
nhg_scan:
CMP r1,r0
JMP[EQ] @nhg_new
LD r2,r1,0
ADD r3,r1,r2
LD r4,r0,#W_ALLOC_OLD
CMP r3,r4
JMP[EQ] @nhg_merge
LD r1,r1,1
JMP @nhg_scan
nhg_merge:
LD r4,r0,#W_ALLOC_A
ADD r7,r2,r4
ST r7,r0,#W_ALLOC_SIZE
ST r1,r0,#W_ALLOC_BLK
CALL @ni_fl_remove
LD r1,r0,#W_ALLOC_BLK
LD r7,r0,#W_ALLOC_SIZE
JMP @nhg_mark
nhg_new:
LD r1,r0,#W_ALLOC_OLD
LD r7,r0,#W_ALLOC_A
ST r7,r0,#W_ALLOC_SIZE
nhg_mark:
ST r7,r1,0
ADD r4,r1,r7
ADDI r4,r4,-1
ST r7,r4,0
ST r0,r1,1
ST r0,r1,2
CALL @ni_fl_insert
MOVI r1,1
JMP @nhg_d
nhg_no:
MOVI r1,0
nhg_d:
SUB r14,r14,r13
LD r15,r14,0
RET


ni_fl_insert:
LD r2,r0,#W_FREELIST
ST r2,r1,1
ST r0,r1,2
CMP r2,r0
JMP[EQ] @nfi_set
ST r1,r2,2
nfi_set:
ST r1,r0,#W_FREELIST
RET

; remove block r1 from the free list
ni_fl_remove:
LD r2,r1,1
LD r3,r1,2
CMP r3,r0
JMP[EQ] @nfr_head
ST r2,r3,1
JMP @nfr_next
nfr_head:
ST r2,r0,#W_FREELIST
nfr_next:
CMP r2,r0
JMP[EQ] @nfr_d
ST r3,r2,2
nfr_d:
RET

ni_malloc:
ST r15,r14,0
ADD r14,r14,r13
CMP r1,r0
JMP[EQ] @nm_zero
LA r2,0xFFFFFFF0
CMP r1,r2
JMP[GT] @nm_zero
ADDI r1,r1,3
SHR r1,r1,2
ADDI r1,r1,2
MOVI r2,4
CMP r1,r2
JMP[GE] @nm_min
ADD r1,r2,r0
nm_min:
ST r1,r0,#W_ALLOC_NEED
CALL @ni_heap_init
LD r2,r0,#W_FREELIST
nm_search:
CMP r2,r0
JMP[EQ] @nm_grow
LD r3,r2,0
LD r4,r0,#W_ALLOC_NEED
CMP r3,r4
JMP[GE] @nm_found
LD r2,r2,1
JMP @nm_search
nm_grow:
LD r1,r0,#W_ALLOC_NEED
CALL @ni_heap_grow
CMP r1,r0
JMP[EQ] @nm_zero
LD r2,r0,#W_FREELIST
JMP @nm_search
nm_found:
ST r2,r0,#W_ALLOC_BLK
ST r3,r0,#W_ALLOC_SIZE
ADD r1,r2,r0
CALL @ni_fl_remove
LD r1,r0,#W_ALLOC_SIZE
LD r2,r0,#W_ALLOC_NEED
SUB r5,r1,r2
MOVI r6,4
CMP r5,r6
JMP[LT] @nm_nosplit
; split: remainder at block+need
LD r2,r0,#W_ALLOC_BLK
LD r1,r0,#W_ALLOC_NEED
ADD r3,r2,r1
ST r5,r3,0
ADD r4,r3,r5
ADDI r4,r4,-1
ST r5,r4,0
ADD r1,r3,r0
CALL @ni_fl_insert
LD r2,r0,#W_ALLOC_BLK
LD r1,r0,#W_ALLOC_NEED
LA r4,0x80000000
BOOL.14 r5,r1,r4
ST r5,r2,0
ADD r4,r2,r1
ADDI r4,r4,-1
ST r1,r4,0
JMP @nm_ret
nm_nosplit:
LD r2,r0,#W_ALLOC_BLK
LD r1,r0,#W_ALLOC_SIZE
LA r4,0x80000000
BOOL.14 r5,r1,r4
ST r5,r2,0
ADD r4,r2,r1
ADDI r4,r4,-1
ST r1,r4,0
nm_ret:
LD r1,r0,#W_ALLOC_BLK
SHL r1,r1,2
ADDI r1,r1,4
JMP @nm_d
nm_zero:
MOVI r1,0
nm_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_malloc_aligned: r1=size bytes, r2=alignment bytes -> r1=aligned payload or 0
; Reserves size+align+8, then stores the raw pointer at p-4 and a magic at
; p-8 so ni_free can recover the real block. ncc's realloc always moves.
ni_malloc_aligned:
ST r15,r14,0
ADD r14,r14,r13
ST r2,r0,#W_ALIGN
MOVI r3,4
CMP r2,r3
JMP[GE] @nma_min
ADD r2,r3,r0
nma_min:
; power-of-two check: align & (align-1) == 0
SUB r3,r2,r13
BOOL.8 r3,r2,r3
CMP r3,r0
JMP[NE] @nma_bad
LA r3,0xFFFFFF00
CMP r1,r3
JMP[GT] @nma_bad
ADD r1,r1,r2
ADDI r1,r1,8
CALL @ni_malloc
CMP r1,r0
JMP[EQ] @nma_bad
LD r2,r0,#W_ALIGN
ADD r3,r1,r2
ADDI r3,r3,7
SUB r4,r0,r2
BOOL.8 r3,r3,r4
ADDI r4,r1,8
CMP r3,r4
JMP[GE] @nma_ok
ADD r3,r4,r0
nma_ok:
SHR r5,r3,2
ST r1,r5,-1
LA r6,0xA11C0DE5
ST r6,r5,-2
ADD r1,r3,r0
JMP @nma_d
nma_bad:
MOVI r1,0
nma_d:
SUB r14,r14,r13
LD r15,r14,0
RET

ni_free:
ST r15,r14,0
ADD r14,r14,r13
CMP r1,r0
JMP[EQ] @nf_d
SHR r4,r1,2
ADDI r5,r4,-2
LD r6,r5,0
LA r7,0xA11C0DE5
CMP r6,r7
JMP[NE] @nf_plain
ADDI r5,r4,-1
LD r1,r5,0
CMP r1,r0
JMP[EQ] @nf_d
nf_plain:
SHR r1,r1,2
ADDI r1,r1,-1
LD r2,r1,0
LA r3,0x80000000
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @nf_d
LA r3,0x7FFFFFFF
BOOL.8 r2,r2,r3
ST r1,r0,#W_ALLOC_BLK
ST r2,r0,#W_ALLOC_SIZE
ST r2,r1,0
ADD r3,r1,r2
ADDI r3,r3,-1
ST r2,r3,0
; coalesce with the previous block (unless this is the heap start)
LA r4,#C_HEAP
SHR r4,r4,2
CMP r1,r4
JMP[LE] @nf_next
ADDI r4,r1,-1
LD r5,r4,0
CMP r5,r0
JMP[EQ] @nf_next
SUB r6,r1,r5
LD r7,r6,0
LA r8,0x80000000
BOOL.8 r9,r7,r8
CMP r9,r0
JMP[NE] @nf_next
ADD r1,r6,r0
CALL @ni_fl_remove
LD r2,r0,#W_ALLOC_SIZE
ADD r2,r2,r5
ST r2,r0,#W_ALLOC_SIZE
ST r6,r0,#W_ALLOC_BLK
nf_next:
LD r1,r0,#W_ALLOC_BLK
LD r2,r0,#W_ALLOC_SIZE
nf_mark:
ST r2,r1,0
ADD r3,r1,r2
ADDI r3,r3,-1
ST r2,r3,0
ADD r4,r1,r2
LD r5,r0,#W_HEAP_LIMIT
SHR r5,r5,2
CMP r4,r5
JMP[GE] @nf_insert
LD r5,r4,0
LA r6,0x80000000
BOOL.8 r7,r5,r6
CMP r7,r0
JMP[NE] @nf_insert
ST r5,r0,#W_ALLOC_A
ADD r1,r4,r0
CALL @ni_fl_remove
LD r1,r0,#W_ALLOC_BLK
LD r2,r0,#W_ALLOC_SIZE
LD r5,r0,#W_ALLOC_A
ADD r2,r2,r5
ST r2,r0,#W_ALLOC_SIZE
ST r2,r1,0
ADD r3,r1,r2
ADDI r3,r3,-1
ST r2,r3,0
nf_insert:
LD r1,r0,#W_ALLOC_BLK
CALL @ni_fl_insert
nf_d:
SUB r14,r14,r13
LD r15,r14,0
RET

ni_calloc:
; r1=n r2=size
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ALLOC_A
ST r2,r0,#W_ALLOC_B
MUL r3,r1,r2
MULHU r4,r1,r2
CMP r4,r0
JMP[NE] @nc_zero
ADD r1,r3,r0
CALL @ni_malloc
CMP r1,r0
JMP[EQ] @nc_d
ST r1,r0,#W_ALLOC_NEW
LD r2,r0,#W_ALLOC_A
LD r3,r0,#W_ALLOC_B
MUL r3,r2,r3
MOVI r2,0
CALL @ni_memset_raw
LD r1,r0,#W_ALLOC_NEW
JMP @nc_d
nc_zero:
MOVI r1,0
nc_d:
SUB r14,r14,r13
LD r15,r14,0
RET

ni_realloc:
; r1=oldptr r2=newsize. Always move: malloc, copy the old payload, free.
ST r15,r14,0
ADD r14,r14,r13
CMP r1,r0
JMP[NE] @nr_old
ADD r1,r2,r0
CALL @ni_malloc
JMP @nr_d
nr_old:
CMP r2,r0
JMP[NE] @nr_need
CALL @ni_free
MOVI r1,0
JMP @nr_d
nr_need:
ST r1,r0,#W_ALLOC_OLD
ST r2,r0,#W_ALLOC_B
SHR r3,r1,2
ADDI r3,r3,-1
LD r4,r3,0
LA r5,0x7FFFFFFF
BOOL.8 r4,r4,r5
ADDI r6,r4,-2
SHL r6,r6,2
ST r6,r0,#W_ALLOC_A
LD r1,r0,#W_ALLOC_B
CALL @ni_malloc
CMP r1,r0
JMP[EQ] @nr_zero
ST r1,r0,#W_ALLOC_NEW
LD r3,r0,#W_ALLOC_A
LD r4,r0,#W_ALLOC_B
CMP r3,r4
JMP[LE] @nr_cp
ADD r3,r4,r0
nr_cp:
LD r1,r0,#W_ALLOC_NEW
LD r2,r0,#W_ALLOC_OLD
CALL @ni_memcpy_raw
LD r1,r0,#W_ALLOC_OLD
CALL @ni_free
LD r1,r0,#W_ALLOC_NEW
JMP @nr_d
nr_zero:
MOVI r1,0
nr_d:
SUB r14,r14,r13
LD r15,r14,0
RET

ni_strlen:
; r1=ptr -> r1=len
ST r1,r0,#W_TY_TMP
MOVI r2,0
nsl_l:
LDB r3,r1,0
CMP r3,r0
JMP[EQ] @nsl_d
ADD r1,r1,r13
ADD r2,r2,r13
JMP @nsl_l
nsl_d:
ADD r1,r2,r0
RET

ni_strcmp:
; r1=a r2=b
nsc_l:
LDB r3,r1,0
LDB r4,r2,0
CMP r3,r4
JMP[NE] @nsc_ne
CMP r3,r0
JMP[EQ] @nsc_eq
ADD r1,r1,r13
ADD r2,r2,r13
JMP @nsc_l
nsc_eq:
MOVI r1,0
RET
nsc_ne:
CMP r3,r4
MOVI r1,1
SUB[LT] r1,r0,r13
RET

ni_strncmp:
; r1=a r2=b r3=n
snc_l:
CMP r3,r0
JMP[EQ] @snc_eq
LDB r4,r1,0
LDB r5,r2,0
CMP r4,r5
JMP[NE] @snc_ne
CMP r4,r0
JMP[EQ] @snc_eq
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @snc_l
snc_eq:
MOVI r1,0
RET
snc_ne:
CMP r4,r5
MOVI r1,1
SUB[LT] r1,r0,r13
RET

ni_strcpy:
; r1=dst r2=src -> dst
ST r1,r0,#W_TY_TMP
nscp_l:
LDB r3,r2,0
STB r3,r1,0
CMP r3,r0
JMP[EQ] @nscp_d
ADD r1,r1,r13
ADD r2,r2,r13
JMP @nscp_l
nscp_d:
LD r1,r0,#W_TY_TMP
RET

ni_strncpy:
; r1=dst r2=src r3=n
ST r1,r0,#W_TY_TMP
sncp_l:
CMP r3,r0
JMP[EQ] @sncp_d
LDB r4,r2,0
STB r4,r1,0
CMP r4,r0
JMP[EQ] @sncp_pad
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @sncp_l
sncp_pad:
; pad the remainder with zeros
ADD r1,r1,r13
SUB r3,r3,r13
sncp_pl:
CMP r3,r0
JMP[EQ] @sncp_d
STB r0,r1,0
ADD r1,r1,r13
SUB r3,r3,r13
JMP @sncp_pl
sncp_d:
LD r1,r0,#W_TY_TMP
RET

ni_strcat:
; r1=dst r2=src -> dst
ST r1,r0,#W_TY_TMP
scat_l:
LDB r3,r1,0
CMP r3,r0
JMP[EQ] @scat_go
ADD r1,r1,r13
JMP @scat_l
scat_go:
LDB r3,r2,0
STB r3,r1,0
CMP r3,r0
JMP[EQ] @scat_d
ADD r1,r1,r13
ADD r2,r2,r13
JMP @scat_go
scat_d:
LD r1,r0,#W_TY_TMP
RET

ni_memcmp:
; r1=a r2=b r3=n
nmc_l:
CMP r3,r0
JMP[EQ] @nmc_eq
LDB r4,r1,0
LDB r5,r2,0
CMP r4,r5
JMP[NE] @nmc_ne
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @nmc_l
nmc_eq:
MOVI r1,0
RET
nmc_ne:
CMP r4,r5
MOVI r1,1
SUB[LT] r1,r0,r13
RET

ni_atoi:
; r1=ptr
MOVI r2,0
MOVI r3,0
LDB r4,r1,0
MOVI r5,45
CMP r4,r5
JMP[NE] @nai_l
MOVI r3,1
ADD r1,r1,r13
nai_l:
LDB r4,r1,0
MOVI r5,48
CMP r4,r5
JMP[LT] @nai_d
MOVI r5,58
CMP r4,r5
JMP[GE] @nai_d
MOVI r5,10
MUL r2,r2,r5
ADDI r4,r4,-48
ADD r2,r2,r4
ADD r1,r1,r13
JMP @nai_l
nai_d:
CMP r3,r0
JMP[EQ] @nai_r
SUB r2,r0,r2
nai_r:
ADD r1,r2,r0
RET

ni_builtin:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#R_T0
ST r1,r0,#W_BID_SAVE
ST r2,r0,#R_T1
ST r15,r0,#W_DB3
LD r1,r0,#W_BUILTIN_RETTYPE
CMP r1,r0
JMP[EQ] @nib_no_kind
CALL @ty_kind
ST r1,r0,#W_BUILTIN_RETKIND
ST r0,r0,#W_BUILTIN_RETTYPE
JMP @nib_have_kind
nib_no_kind:
ST r0,r0,#W_BUILTIN_RETKIND
nib_have_kind:
LD r15,r0,#W_DB3
LD r1,r0,#R_T0
MOVI r2,#B_PUTCHAR
CMP r1,r2
JMP[EQ] @nbi_putc
MOVI r2,#B_PRINTINT
CMP r1,r2
JMP[EQ] @nbi_pint
MOVI r2,#B_PUTS
CMP r1,r2
JMP[EQ] @nbi_puts
MOVI r2,#B_HEX
CMP r1,r2
JMP[EQ] @nbi_hex
MOVI r2,#B_PUTSTR
CMP r1,r2
JMP[EQ] @nbi_pstr
MOVI r2,#B_PRINTF
CMP r1,r2
JMP[EQ] @nbi_printf
MOVI r2,#B_MALLOC
CMP r1,r2
JMP[EQ] @nbi_malloc
MOVI r2,#B_FREE
CMP r1,r2
JMP[EQ] @nbi_free
MOVI r2,#B_CALLOC
CMP r1,r2
JMP[EQ] @nbi_calloc
MOVI r2,#B_REALLOC
CMP r1,r2
JMP[EQ] @nbi_realloc
MOVI r2,#B_STRLEN
CMP r1,r2
JMP[EQ] @nbi_strlen
MOVI r2,#B_STRCMP
CMP r1,r2
JMP[EQ] @nbi_strcmp
MOVI r2,#B_STRNCMP
CMP r1,r2
JMP[EQ] @nbi_strncmp
MOVI r2,#B_STRCPY
CMP r1,r2
JMP[EQ] @nbi_strcpy
MOVI r2,#B_STRNCPY
CMP r1,r2
JMP[EQ] @nbi_strncpy
MOVI r2,#B_STRCAT
CMP r1,r2
JMP[EQ] @nbi_strcat
MOVI r2,#B_MEMCPY
CMP r1,r2
JMP[EQ] @nbi_memcpy
MOVI r2,#B_MEMSET
CMP r1,r2
JMP[EQ] @nbi_memset
MOVI r2,#B_MEMCMP
CMP r1,r2
JMP[EQ] @nbi_memcmp
MOVI r2,#B_ATOI
CMP r1,r2
JMP[EQ] @nbi_atoi
MOVI r2,#B_ABS
CMP r1,r2
JMP[EQ] @nbi_abs
MOVI r2,#B_SIN
CMP r1,r2
JMP[EQ] @nbi_sin
MOVI r2,#B_COS
CMP r1,r2
JMP[EQ] @nbi_cos
MOVI r2,#B_SQRT
CMP r1,r2
JMP[EQ] @nbi_sqrt
MOVI r2,#B_FABS
CMP r1,r2
JMP[EQ] @nbi_fabs
MOVI r2,#B_POW
CMP r1,r2
JMP[EQ] @nbi_pow
MOVI r2,#B_EXP
CMP r1,r2
JMP[EQ] @nbi_exp
MOVI r2,#B_LOG
CMP r1,r2
JMP[EQ] @nbi_log
MOVI r2,#B_LOG10
CMP r1,r2
JMP[EQ] @nbi_log10
MOVI r2,#B_TANH
CMP r1,r2
JMP[EQ] @nbi_tanh
MOVI r2,#B_FLOOR
CMP r1,r2
JMP[EQ] @nbi_floor
MOVI r2,#B_CEIL
CMP r1,r2
JMP[EQ] @nbi_ceil
MOVI r2,#B_FMOD
CMP r1,r2
JMP[EQ] @nbi_fmod
MOVI r2,#B_FMIN
CMP r1,r2
JMP[EQ] @nbi_fmin
MOVI r2,#B_FMAX
CMP r1,r2
JMP[EQ] @nbi_fmax
MOVI r2,#B_TAN
CMP r1,r2
JMP[EQ] @nbi_tan
MOVI r2,#B_STRCHR
CMP r1,r2
JMP[EQ] @nbi_strchr
MOVI r2,#B_STRSTR
CMP r1,r2
JMP[EQ] @nbi_strstr
MOVI r2,#B_STRDUP
CMP r1,r2
JMP[EQ] @nbi_strdup
MOVI r2,#B_ISDIGIT
CMP r1,r2
JMP[EQ] @nbi_isdigit
MOVI r2,#B_ISALPHA
CMP r1,r2
JMP[EQ] @nbi_isalpha
MOVI r2,#B_ISSPACE
CMP r1,r2
JMP[EQ] @nbi_isspace
MOVI r2,#B_ISUPPER
CMP r1,r2
JMP[EQ] @nbi_isupper
MOVI r2,#B_ISLOWER
CMP r1,r2
JMP[EQ] @nbi_islower
MOVI r2,#B_TOUPPER
CMP r1,r2
JMP[EQ] @nbi_toupper
MOVI r2,#B_TOLOWER
CMP r1,r2
JMP[EQ] @nbi_tolower
MOVI r2,#B_RAND
CMP r1,r2
JMP[EQ] @nbi_rand
MOVI r2,#B_SRAND
CMP r1,r2
JMP[EQ] @nbi_srand
MOVI r2,#B_LABS
CMP r1,r2
JMP[EQ] @nbi_labs
MOVI r2,#B_MEMMOVE
CMP r1,r2
JMP[EQ] @nbi_memmove
MOVI r2,#B_SPRINTF
CMP r1,r2
JMP[EQ] @nbi_sprintf
MOVI r2,#B_SNPRINTF
CMP r1,r2
JMP[EQ] @nbi_snprintf
MOVI r2,#B_TIME
CMP r1,r2
JMP[EQ] @nbi_time
MOVI r2,#B_CLOCK
CMP r1,r2
JMP[EQ] @nbi_clock
MOVI r2,#B_DIFFTIME
CMP r1,r2
JMP[EQ] @nbi_difftime
MOVI r2,#B_MKTIME
CMP r1,r2
JMP[EQ] @nbi_mktime
MOVI r2,#B_LOCALTIME
CMP r1,r2
JMP[EQ] @nbi_localtime
MOVI r2,#B_GMTIME
CMP r1,r2
JMP[EQ] @nbi_gmtime
MOVI r2,#B_ASCTIME
CMP r1,r2
JMP[EQ] @nbi_asctime
MOVI r2,#B_CTIME
CMP r1,r2
JMP[EQ] @nbi_ctime
MOVI r2,#B_SETLOCALE
CMP r1,r2
JMP[EQ] @nbi_setlocale
MOVI r2,#B_LOCALECONV
CMP r1,r2
JMP[EQ] @nbi_localeconv
MOVI r2,#B_SIGNAL
CMP r1,r2
JMP[EQ] @nbi_signal
MOVI r2,#B_RAISE
CMP r1,r2
JMP[EQ] @nbi_raise
MOVI r2,#B_ATOF
CMP r1,r2
JMP[EQ] @nbi_atof
MOVI r2,#B_STRTOD
CMP r1,r2
JMP[EQ] @nbi_strtod
MOVI r2,#B_ISNAN
CMP r1,r2
JMP[EQ] @nbi_isnan
MOVI r2,#B_FOPEN
CMP r1,r2
JMP[EQ] @nbi_fopen
MOVI r2,#B_FCLOSE
CMP r1,r2
JMP[EQ] @nbi_fclose
MOVI r2,#B_FGETC
CMP r1,r2
JMP[EQ] @nbi_fgetc
MOVI r2,#B_FPUTC
CMP r1,r2
JMP[EQ] @nbi_fputc
MOVI r2,#B_FGETS
CMP r1,r2
JMP[EQ] @nbi_fgets
MOVI r2,#B_GETCHAR
CMP r1,r2
JMP[EQ] @nbi_getchar
MOVI r2,#B_GETC
CMP r1,r2
JMP[EQ] @nbi_getc
MOVI r2,#B_UNGETC
CMP r1,r2
JMP[EQ] @nbi_ungetc
MOVI r2,#B_PUTC
CMP r1,r2
JMP[EQ] @nbi_putc2
MOVI r2,#B_CLEARERR
CMP r1,r2
JMP[EQ] @nbi_clearerr
MOVI r2,#B_SETVBUF
CMP r1,r2
JMP[EQ] @nbi_setvbuf
MOVI r2,#B_VPRINTF
CMP r1,r2
JMP[EQ] @nbi_vprintf
MOVI r2,#B_VFPRINTF
CMP r1,r2
JMP[EQ] @nbi_vfprintf
MOVI r2,#B_VSPRINTF
CMP r1,r2
JMP[EQ] @nbi_vsprintf
MOVI r2,#B_VSNPRINTF
CMP r1,r2
JMP[EQ] @nbi_vsnprintf
MOVI r2,#B_ISALNUM
CMP r1,r2
JMP[EQ] @nbi_isalnum
MOVI r2,#B_ISCNTRL
CMP r1,r2
JMP[EQ] @nbi_iscntrl
MOVI r2,#B_ISGRAPH
CMP r1,r2
JMP[EQ] @nbi_isgraph
MOVI r2,#B_ISPRINT
CMP r1,r2
JMP[EQ] @nbi_isprint
MOVI r2,#B_ISPUNCT
CMP r1,r2
JMP[EQ] @nbi_ispunct
MOVI r2,#B_ISXDIGIT
CMP r1,r2
JMP[EQ] @nbi_isxdigit
MOVI r2,#B_ATOL
CMP r1,r2
JMP[EQ] @nbi_atol
MOVI r2,#B_ATOLL
CMP r1,r2
JMP[EQ] @nbi_atoll
MOVI r2,#B_ABORT
CMP r1,r2
JMP[EQ] @nbi_abort
MOVI r2,#B_SETBUF
CMP r1,r2
JMP[EQ] @nbi_setvbuf
MOVI r2,#B_WCSCHR
CMP r1,r2
JMP[EQ] @nbi_wcschr
MOVI r2,#B_WCSRCHR
CMP r1,r2
JMP[EQ] @nbi_wcsrchr
MOVI r2,#B_WCSNCMP
CMP r1,r2
JMP[EQ] @nbi_wcsncmp
MOVI r2,#B_WCSNCPY
CMP r1,r2
JMP[EQ] @nbi_wcsncpy
MOVI r2,#B_WCSNCAT
CMP r1,r2
JMP[EQ] @nbi_wcsncat
MOVI r2,#B_WCSSPN
CMP r1,r2
JMP[EQ] @nbi_wcsspn
MOVI r2,#B_WCSCSPN
CMP r1,r2
JMP[EQ] @nbi_wcscspn
MOVI r2,#B_WCSPBRK
CMP r1,r2
JMP[EQ] @nbi_wcspbrk
MOVI r2,#B_WCSSTR
CMP r1,r2
JMP[EQ] @nbi_wcsstr
MOVI r2,#B_WCSTOK
CMP r1,r2
JMP[EQ] @nbi_wcstok
MOVI r2,#B_WMEMCHR
CMP r1,r2
JMP[EQ] @nbi_wmemchr
MOVI r2,#B_WMEMCMP
CMP r1,r2
JMP[EQ] @nbi_wmemcmp
MOVI r2,#B_WMEMCPY
CMP r1,r2
JMP[EQ] @nbi_wmemcpy
MOVI r2,#B_WMEMMOVE
CMP r1,r2
JMP[EQ] @nbi_wmemmove
MOVI r2,#B_WMEMSET
CMP r1,r2
JMP[EQ] @nbi_wmemset
MOVI r2,#B_BTOWC
CMP r1,r2
JMP[EQ] @nbi_btowc
MOVI r2,#B_WCTOB
CMP r1,r2
JMP[EQ] @nbi_wctob
MOVI r2,#B_MBLEN
CMP r1,r2
JMP[EQ] @nbi_mblen
MOVI r2,#B_MBTOWC
CMP r1,r2
JMP[EQ] @nbi_mbtowc
MOVI r2,#B_WCTOMB
CMP r1,r2
JMP[EQ] @nbi_wctomb
MOVI r2,#B_MBSTOWCS
CMP r1,r2
JMP[EQ] @nbi_mbstowcs
MOVI r2,#B_WCSTOMBS
CMP r1,r2
JMP[EQ] @nbi_wcstombs
MOVI r2,#B_EXP2
CMP r1,r2
JMP[EQ] @nbi_exp2
MOVI r2,#B_LOG2
CMP r1,r2
JMP[EQ] @nbi_log2
MOVI r2,#B_LOG1P
CMP r1,r2
JMP[EQ] @nbi_log1p
MOVI r2,#B_EXPM1
CMP r1,r2
JMP[EQ] @nbi_expm1
MOVI r2,#B_HYPOT
CMP r1,r2
JMP[EQ] @nbi_hypot
MOVI r2,#B_CBRT
CMP r1,r2
JMP[EQ] @nbi_cbrt
MOVI r2,#B_SINH
CMP r1,r2
JMP[EQ] @nbi_sinh
MOVI r2,#B_COSH
CMP r1,r2
JMP[EQ] @nbi_cosh
MOVI r2,#B_ASINH
CMP r1,r2
JMP[EQ] @nbi_asinh
MOVI r2,#B_ACOSH
CMP r1,r2
JMP[EQ] @nbi_acosh
MOVI r2,#B_ATANH
CMP r1,r2
JMP[EQ] @nbi_atanh
MOVI r2,#B_TRUNC
CMP r1,r2
JMP[EQ] @nbi_trunc
MOVI r2,#B_ROUND
CMP r1,r2
JMP[EQ] @nbi_round
MOVI r2,#B_RINT
CMP r1,r2
JMP[EQ] @nbi_rint
MOVI r2,#B_NEARBYINT
CMP r1,r2
JMP[EQ] @nbi_nearbyint
MOVI r2,#B_COPYSIGN
CMP r1,r2
JMP[EQ] @nbi_copysign
MOVI r2,#B_NAN
CMP r1,r2
JMP[EQ] @nbi_nan
MOVI r2,#B_FDIM
CMP r1,r2
JMP[EQ] @nbi_fdim
MOVI r2,#B_FMA
CMP r1,r2
JMP[EQ] @nbi_fma
MOVI r2,#B_DP4B
CMP r1,r2
JMP[EQ] @nbi_dp4b
MOVI r2,#B_ALIGNED_ALLOC
CMP r1,r2
JMP[EQ] @nbi_aligned_alloc
MOVI r2,#B_MODF
CMP r1,r2
JMP[EQ] @nbi_modf
MOVI r2,#B_LDEXP
CMP r1,r2
JMP[EQ] @nbi_ldexp
MOVI r2,#B_SCALBN
CMP r1,r2
JMP[EQ] @nbi_scalbn
MOVI r2,#B_REMAINDER
CMP r1,r2
JMP[EQ] @nbi_remainder
MOVI r2,#B_ATAN
CMP r1,r2
JMP[EQ] @nbi_atan
MOVI r2,#B_ATAN2
CMP r1,r2
JMP[EQ] @nbi_atan2
MOVI r2,#B_ASIN
CMP r1,r2
JMP[EQ] @nbi_asin
MOVI r2,#B_ACOS
CMP r1,r2
JMP[EQ] @nbi_acos
MOVI r2,#B_ATEXIT
CMP r1,r2
JMP[EQ] @nbi_atexit
MOVI r2,#B__EXIT
CMP r1,r2
JMP[EQ] @nbi__exit
MOVI r2,#B_VSCANF
CMP r1,r2
JMP[EQ] @nbi_vscanf
MOVI r2,#B_VFSCANF
CMP r1,r2
JMP[EQ] @nbi_vfscanf
MOVI r2,#B_VSSCANF
CMP r1,r2
JMP[EQ] @nbi_vsscanf
MOVI r2,#B_FGETPOS
CMP r1,r2
JMP[EQ] @nbi_fgetpos
MOVI r2,#B_FSETPOS
CMP r1,r2
JMP[EQ] @nbi_fsetpos
MOVI r2,#B_FREOPEN
CMP r1,r2
JMP[EQ] @nbi_freopen
MOVI r2,#B_FREXP
CMP r1,r2
JMP[EQ] @nbi_frexp
MOVI r2,#B_NEXTAFTER
CMP r1,r2
JMP[EQ] @nbi_nextafter
MOVI r2,#B_WCSTOL
CMP r1,r2
JMP[EQ] @nbi_wcstol
MOVI r2,#B_WCSTOUL
CMP r1,r2
JMP[EQ] @nbi_wcstoul
MOVI r2,#B_WCSTOLL
CMP r1,r2
JMP[EQ] @nbi_wcstoll
MOVI r2,#B_WCSTOULL
CMP r1,r2
JMP[EQ] @nbi_wcstoull
MOVI r2,#B_WCSTOD
CMP r1,r2
JMP[EQ] @nbi_wcstod
MOVI r2,#B_WCSTOF
CMP r1,r2
JMP[EQ] @nbi_wcstof
MOVI r2,#B_WCSTOLD
CMP r1,r2
JMP[EQ] @nbi_wcstold
MOVI r2,#B_WCSCOLL
CMP r1,r2
JMP[EQ] @nbi_wcscoll
MOVI r2,#B_WCSXFRM
CMP r1,r2
JMP[EQ] @nbi_wcsxfrm
MOVI r2,#B_ERF
CMP r1,r2
JMP[EQ] @nbi_erf
MOVI r2,#B_ERFC
CMP r1,r2
JMP[EQ] @nbi_erfc
MOVI r2,#B_TGAMMA
CMP r1,r2
JMP[EQ] @nbi_tgamma
MOVI r2,#B_LGAMMA
CMP r1,r2
JMP[EQ] @nbi_lgamma
MOVI r2,#B_IFVER
CMP r1,r2
JMP[EQ] @nbi_iface_version
MOVI r2,#B_DIV
CMP r1,r2
JMP[EQ] @nbi_div
MOVI r2,#B_LDIV
CMP r1,r2
JMP[EQ] @nbi_div
MOVI r2,#B_LLDIV
CMP r1,r2
JMP[EQ] @nbi_lldiv
MOVI r2,#B_SETITIMER
CMP r1,r2
JMP[EQ] @nbi_setitimer
MOVI r2,#B_GETITIMER
CMP r1,r2
JMP[EQ] @nbi_getitimer
MOVI r2,#B_STRTOF
CMP r1,r2
JMP[EQ] @nbi_strtof
MOVI r2,#B_STRTOLD
CMP r1,r2
JMP[EQ] @nbi_strtod
MOVI r2,#B_LLABS
CMP r1,r2
JMP[EQ] @nbi_llabs
MOVI r2,#B_STRNCAT
CMP r1,r2
JMP[EQ] @nbi_strncat
MOVI r2,#B_REMQUO
CMP r1,r2
JMP[EQ] @nbi_remquo
MOVI r2,#B_MBSINIT
CMP r1,r2
JMP[EQ] @nbi_mbsinit
MOVI r2,#B_MBRLEN
CMP r1,r2
JMP[EQ] @nbi_mbrlen
MOVI r2,#B_MBRTOWC
CMP r1,r2
JMP[EQ] @nbi_mbrtowc
MOVI r2,#B_WCRTOMB
CMP r1,r2
JMP[EQ] @nbi_wcrtomb
MOVI r2,#B_MBSRTOWCS
CMP r1,r2
JMP[EQ] @nbi_mbsrtowcs
MOVI r2,#B_WCSRTOMBS
CMP r1,r2
JMP[EQ] @nbi_wcsrtombs
MOVI r2,#B_WCTYPE
CMP r1,r2
JMP[EQ] @nbi_wctype
MOVI r2,#B_ISWCTYPE
CMP r1,r2
JMP[EQ] @nbi_iswctype
MOVI r2,#B_WCTRANS
CMP r1,r2
JMP[EQ] @nbi_wctrans
MOVI r2,#B_TOWCTRANS
CMP r1,r2
JMP[EQ] @nbi_towctrans
MOVI r2,#B_ASSERT
CMP r1,r2
JMP[EQ] @nbi_assert
MOVI r2,#B_FWIDE
CMP r1,r2
JMP[EQ] @nbi_fwide


MOVI r2,#B_FPUTS
CMP r1,r2
JMP[EQ] @nbi_fputs
MOVI r2,#B_FREAD
CMP r1,r2
JMP[EQ] @nbi_fread
MOVI r2,#B_FWRITE
CMP r1,r2
JMP[EQ] @nbi_fwrite
MOVI r2,#B_FPRINTF
CMP r1,r2
JMP[EQ] @nbi_fprintf
MOVI r2,#B_FSEEK
CMP r1,r2
JMP[EQ] @nbi_fseek
MOVI r2,#B_FTELL
CMP r1,r2
JMP[EQ] @nbi_ftell
MOVI r2,#B_REWIND
CMP r1,r2
JMP[EQ] @nbi_rewind
MOVI r2,#B_FEOF
CMP r1,r2
JMP[EQ] @nbi_feof
MOVI r2,#B_FERROR
CMP r1,r2
JMP[EQ] @nbi_ferror
MOVI r2,#B_FFLUSH
CMP r1,r2
JMP[EQ] @nbi_fflush
MOVI r2,#B_REMOVE
CMP r1,r2
JMP[EQ] @nbi_remove
MOVI r2,#B_RENAME
CMP r1,r2
JMP[EQ] @nbi_rename
MOVI r2,#B_SCANF
CMP r1,r2
JMP[EQ] @nbi_scanf
MOVI r2,#B_FSCANF
CMP r1,r2
JMP[EQ] @nbi_fscanf
MOVI r2,#B_SSCANF
CMP r1,r2
JMP[EQ] @nbi_sscanf
MOVI r2,#B_EXIT
CMP r1,r2
JMP[EQ] @nbi_exit
MOVI r2,#B_QSORT
CMP r1,r2
JMP[EQ] @nbi_qsort
MOVI r2,#B_BSEARCH
CMP r1,r2
JMP[EQ] @nbi_bsearch
MOVI r2,#B_SETJMP
CMP r1,r2
JMP[EQ] @nbi_setjmp
MOVI r2,#B_LONGJMP
CMP r1,r2
JMP[EQ] @nbi_longjmp
MOVI r2,#B_STRFTIME
CMP r1,r2
JMP[EQ] @nbi_strftime
MOVI r2,#B_TMPNAM
CMP r1,r2
JMP[EQ] @nbi_tmpnam
MOVI r2,#B_TMPFILE
CMP r1,r2
JMP[EQ] @nbi_tmpfile
MOVI r2,#B_WCSLEN
CMP r1,r2
JMP[EQ] @nbi_wcslen
MOVI r2,#B_WCSCMP
CMP r1,r2
JMP[EQ] @nbi_wcscmp
MOVI r2,#B_WCSCPY
CMP r1,r2
JMP[EQ] @nbi_wcscpy
MOVI r2,#B_WCSCAT
CMP r1,r2
JMP[EQ] @nbi_wcscat
MOVI r2,#B_ALARM
CMP r1,r2
JMP[EQ] @nbi_alarm
MOVI r2,#B_STRSPN
CMP r1,r2
JMP[EQ] @nbi_strspn
MOVI r2,#B_STRCSPN
CMP r1,r2
JMP[EQ] @nbi_strcspn
MOVI r2,#B_STRPBRK
CMP r1,r2
JMP[EQ] @nbi_strpbrk
MOVI r2,#B_STRTOK
CMP r1,r2
JMP[EQ] @nbi_strtok
MOVI r2,#B_GETENV
CMP r1,r2
JMP[EQ] @nbi_getenv
MOVI r2,#B_SYSTEM
CMP r1,r2
JMP[EQ] @nbi_system
MOVI r2,#B_MEMCHR
CMP r1,r2
JMP[EQ] @nbi_memchr
MOVI r2,#B_STRCOLL
CMP r1,r2
JMP[EQ] @nbi_strcoll
MOVI r2,#B_STRXFRM
CMP r1,r2
JMP[EQ] @nbi_strxfrm
MOVI r2,#B_STRERROR
CMP r1,r2
JMP[EQ] @nbi_strerror
MOVI r2,#B_PERROR
CMP r1,r2
JMP[EQ] @nbi_perror
MOVI r2,#B_WPRINTF
CMP r1,r2
JMP[EQ] @nbi_wprintf
MOVI r2,#B_WSCANF
CMP r1,r2
JMP[EQ] @nbi_wscanf
MOVI r2,#B_MBRTOC16
CMP r1,r2
JMP[EQ] @nbi_mbrtoc16
MOVI r2,#B_C16RTOMB
CMP r1,r2
JMP[EQ] @nbi_c16rtomb
MOVI r2,#B_MBRTOC32
CMP r1,r2
JMP[EQ] @nbi_mbrtoc32
MOVI r2,#B_C32RTOMB
CMP r1,r2
JMP[EQ] @nbi_c32rtomb
MOVI r2,#B_FWPRINTF
CMP r1,r2
JMP[EQ] @nbi_fwprintf
MOVI r2,#B_FWSCANF
CMP r1,r2
JMP[EQ] @nbi_fwscanf
MOVI r2,#B_SWPRINTF
CMP r1,r2
JMP[EQ] @nbi_swprintf
MOVI r2,#B_SWSCANF
CMP r1,r2
JMP[EQ] @nbi_swscanf
MOVI r2,#B_ATOMIC_INIT
CMP r1,r2
JMP[EQ] @nbi_atomic_init
MOVI r2,#B_ATOMIC_LOAD
CMP r1,r2
JMP[EQ] @nbi_atomic_load
MOVI r2,#B_ATOMIC_STORE
CMP r1,r2
JMP[EQ] @nbi_atomic_store
MOVI r2,#B_ATOMIC_EXCH
CMP r1,r2
JMP[EQ] @nbi_atomic_exch
MOVI r2,#B_ATOMIC_CAS
CMP r1,r2
JMP[EQ] @nbi_atomic_cas
MOVI r2,#B_ATOMIC_FADD
CMP r1,r2
JMP[EQ] @nbi_atomic_fadd
MOVI r2,#B_ATOMIC_FSUB
CMP r1,r2
JMP[EQ] @nbi_atomic_fsub
MOVI r2,#B_ATOMIC_FOR
CMP r1,r2
JMP[EQ] @nbi_atomic_for
MOVI r2,#B_ATOMIC_FXOR
CMP r1,r2
JMP[EQ] @nbi_atomic_fxor
MOVI r2,#B_ATOMIC_FAND
CMP r1,r2
JMP[EQ] @nbi_atomic_fand
MOVI r2,#B_ATOMIC_FLAG_TAS
CMP r1,r2
JMP[EQ] @nbi_atomic_flag_tas
MOVI r2,#B_ATOMIC_FLAG_CLR
CMP r1,r2
JMP[EQ] @nbi_atomic_flag_clr
MOVI r2,#B_ATOMIC_FENCE
CMP r1,r2
JMP[EQ] @nbi_atomic_fence
MOVI r2,#B_ATOMIC_ISLF
CMP r1,r2
JMP[EQ] @nbi_atomic_islf
MOVI r2,#B_ATOMIC_LOAD_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_load_ex
MOVI r2,#B_ATOMIC_STORE_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_store_ex
MOVI r2,#B_ATOMIC_EXCH_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_exch_ex
MOVI r2,#B_ATOMIC_CAS_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_cas_ex
MOVI r2,#B_ATOMIC_FADD_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_fadd_ex
MOVI r2,#B_ATOMIC_FSUB_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_fsub_ex
MOVI r2,#B_ATOMIC_FOR_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_for_ex
MOVI r2,#B_ATOMIC_FXOR_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_fxor_ex
MOVI r2,#B_ATOMIC_FAND_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_fand_ex
MOVI r2,#B_ATOMIC_FLAG_TAS_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_flag_tas_ex
MOVI r2,#B_ATOMIC_FLAG_CLR_EX
CMP r1,r2
JMP[EQ] @nbi_atomic_flag_clr_ex
MOVI r2,#B_FEGETROUND
CMP r1,r2
JMP[EQ] @nbi_fegetround
MOVI r2,#B_FESETROUND
CMP r1,r2
JMP[EQ] @nbi_fesetround
MOVI r2,#B_FECLEAREXCEPT
CMP r1,r2
JMP[EQ] @nbi_feclearexcept
MOVI r2,#B_FERAISEEXCEPT
CMP r1,r2
JMP[EQ] @nbi_feraiseexcept
MOVI r2,#B_FETESTEXCEPT
CMP r1,r2
JMP[EQ] @nbi_fetestexcept
MOVI r2,#B_FEGETENV
CMP r1,r2
JMP[EQ] @nbi_fegetenv
MOVI r2,#B_FESETENV
CMP r1,r2
JMP[EQ] @nbi_fesetenv
MOVI r2,#B_FEHOLDEXCEPT
CMP r1,r2
JMP[EQ] @nbi_feholdexcept
MOVI r2,#B_FEUPDATEENV
CMP r1,r2
JMP[EQ] @nbi_feupdateenv
MOVI r2,#B_FEGETEXCEPTFLAG
CMP r1,r2
JMP[EQ] @nbi_fegetexceptflag
MOVI r2,#B_FESETEXCEPTFLAG
CMP r1,r2
JMP[EQ] @nbi_fesetexceptflag
MOVI r2,#B_THRD_CREATE
CMP r1,r2
JMP[EQ] @nbi_thrd_create
MOVI r2,#B_THRD_JOIN
CMP r1,r2
JMP[EQ] @nbi_thrd_join
MOVI r2,#B_THRD_CURRENT
CMP r1,r2
JMP[EQ] @nbi_thrd_current
MOVI r2,#B_THRD_EQUAL
CMP r1,r2
JMP[EQ] @nbi_thrd_equal
MOVI r2,#B_THRD_SLEEP
CMP r1,r2
JMP[EQ] @nbi_thrd_sleep
MOVI r2,#B_THRD_YIELD
CMP r1,r2
JMP[EQ] @nbi_thrd_yield
MOVI r2,#B_THRD_EXIT
CMP r1,r2
JMP[EQ] @nbi_thrd_exit
MOVI r2,#B_THRD_DETACH
CMP r1,r2
JMP[EQ] @nbi_thrd_detach
MOVI r2,#B_MTX_INIT
CMP r1,r2
JMP[EQ] @nbi_mtx_init
MOVI r2,#B_MTX_LOCK
CMP r1,r2
JMP[EQ] @nbi_mtx_lock
MOVI r2,#B_MTX_TRYLOCK
CMP r1,r2
JMP[EQ] @nbi_mtx_trylock
MOVI r2,#B_MTX_TIMEDLOCK
CMP r1,r2
JMP[EQ] @nbi_mtx_timedlock
MOVI r2,#B_MTX_UNLOCK
CMP r1,r2
JMP[EQ] @nbi_mtx_unlock
MOVI r2,#B_MTX_DESTROY
CMP r1,r2
JMP[EQ] @nbi_mtx_destroy
MOVI r2,#B_CND_INIT
CMP r1,r2
JMP[EQ] @nbi_cnd_init
MOVI r2,#B_CND_SIGNAL
CMP r1,r2
JMP[EQ] @nbi_cnd_signal
MOVI r2,#B_CND_BROADCAST
CMP r1,r2
JMP[EQ] @nbi_cnd_broadcast
MOVI r2,#B_CND_WAIT
CMP r1,r2
JMP[EQ] @nbi_cnd_wait
MOVI r2,#B_CND_TIMEDWAIT
CMP r1,r2
JMP[EQ] @nbi_cnd_timedwait
MOVI r2,#B_CND_DESTROY
CMP r1,r2
JMP[EQ] @nbi_cnd_destroy
MOVI r2,#B_TSS_CREATE
CMP r1,r2
JMP[EQ] @nbi_tss_create
MOVI r2,#B_TSS_GET
CMP r1,r2
JMP[EQ] @nbi_tss_get
MOVI r2,#B_TSS_SET
CMP r1,r2
JMP[EQ] @nbi_tss_set
MOVI r2,#B_TSS_DELETE
CMP r1,r2
JMP[EQ] @nbi_tss_delete
MOVI r2,#B_CALL_ONCE
CMP r1,r2
JMP[EQ] @nbi_call_once
MOVI r2,#B_VFWPRINTF
CMP r1,r2
JMP[EQ] @nbi_vfwprintf
MOVI r2,#B_VSWPRINTF
CMP r1,r2
JMP[EQ] @nbi_vswprintf
MOVI r2,#B_VFWSCANF
CMP r1,r2
JMP[EQ] @nbi_vfwscanf
MOVI r2,#B_VSWSCANF
CMP r1,r2
JMP[EQ] @nbi_vswscanf
MOVI r2,#B_STRTOL
CMP r1,r2
JMP[EQ] @nbi_strtol
MOVI r2,#B_STRTOUL
CMP r1,r2
JMP[EQ] @nbi_strtoul
MOVI r2,#B_STRTOLL
CMP r1,r2
JMP[EQ] @nbi_strtoll
MOVI r2,#B_STRTOULL
CMP r1,r2
JMP[EQ] @nbi_strtoull
MOVI r2,#B_STRRCHR
CMP r1,r2
JMP[EQ] @nbi_strrchr
MOVI r2,#B_STRNDUP
CMP r1,r2
JMP[EQ] @nbi_strndup
MOVI r2,#B_STPCPY
CMP r1,r2
JMP[EQ] @nbi_stpcpy
MOVI r2,#B_MEMCCPY
CMP r1,r2
JMP[EQ] @nbi_memccpy
JMP @nbi_zero
nbi_putc:
CALL @ni_pop
ST r1,r0,#R_T2
MOVI r2,255
BOOL.8 r1,r1,r2
CALL @ncc_putc
LD r1,r0,#R_T2
CALL @ni_push
JMP @nbi_d
nbi_pint:
CALL @ni_pop
ADD r5,r1,r0
CALL @putdec
JMP @nbi_zero
nbi_puts:
CALL @ni_pop
CALL @ni_puts
MOVI r1,10
CALL @ncc_putc
JMP @nbi_zero
nbi_hex:
CALL @ni_pop
ADD r5,r1,r0
CALL @puthex8
JMP @nbi_zero
nbi_pstr:
CALL @ni_pop
CALL @ni_puts
JMP @nbi_zero
nbi_printf:
ST r0,r0,#W_PF_OFF
LD r1,r0,#R_T1
CALL @ni_printf
JMP @nbi_d
nbi_malloc:
CALL @ni_pop_size
CALL @ni_malloc
CALL @ni_push
JMP @nbi_d
nbi_free:
CALL @ni_pop
CALL @ni_free
JMP @nbi_zero
nbi_calloc:
CALL @ni_pop_size
ST r1,r0,#R_T2
CALL @ni_pop_size
LD r2,r0,#R_T2
CALL @ni_calloc
CALL @ni_push
JMP @nbi_d
nbi_realloc:
CALL @ni_pop_size
ST r1,r0,#R_T2
CALL @ni_pop
LD r2,r0,#R_T2
CALL @ni_realloc
CALL @ni_push
JMP @nbi_d
nbi_strlen:
CALL @ni_pop
CALL @ni_strlen
CALL @ni_push
JMP @nbi_d
nbi_strcmp:
CALL @ni_pop
ST r1,r0,#R_T2
CALL @ni_pop
LD r2,r0,#R_T2
CALL @ni_strcmp
CALL @ni_push
JMP @nbi_d
nbi_strncmp:
CALL @ni_pop_size
ST r1,r0,#R_T2
CALL @ni_pop
ST r1,r0,#R_T0
CALL @ni_pop
LD r2,r0,#R_T0
LD r3,r0,#R_T2
CALL @ni_strncmp
CALL @ni_push
JMP @nbi_d
nbi_strcpy:
CALL @ni_pop
ST r1,r0,#R_T2
CALL @ni_pop
LD r2,r0,#R_T2
CALL @ni_strcpy
CALL @ni_push
JMP @nbi_d
nbi_strncpy:
CALL @ni_pop_size
ST r1,r0,#R_T2
CALL @ni_pop
ST r1,r0,#R_T0
CALL @ni_pop
LD r2,r0,#R_T0
LD r3,r0,#R_T2
CALL @ni_strncpy
CALL @ni_push
JMP @nbi_d
nbi_strcat:
CALL @ni_pop
ST r1,r0,#R_T2
CALL @ni_pop
LD r2,r0,#R_T2
CALL @ni_strcat
CALL @ni_push
JMP @nbi_d
nbi_memcpy:
CALL @ni_pop_size
ST r1,r0,#R_T2
CALL @ni_pop
ST r1,r0,#R_T0
CALL @ni_pop
ST r1,r0,#R_T1
LD r1,r0,#R_T1
LD r2,r0,#R_T0
LD r3,r0,#R_T2
CALL @ni_memcpy_raw
LD r1,r0,#R_T1
CALL @ni_push
JMP @nbi_d
nbi_memset:
CALL @ni_pop_size
ST r1,r0,#R_T2
CALL @ni_pop
ST r1,r0,#R_T0
CALL @ni_pop
ST r1,r0,#R_T1
LD r1,r0,#R_T1
LD r2,r0,#R_T0
LD r3,r0,#R_T2
CALL @ni_memset_raw
LD r1,r0,#R_T1
CALL @ni_push
JMP @nbi_d
nbi_memcmp:
CALL @ni_pop_size
ST r1,r0,#R_T2
CALL @ni_pop
ST r1,r0,#R_T0
CALL @ni_pop
LD r2,r0,#R_T0
LD r3,r0,#R_T2
CALL @ni_memcmp
CALL @ni_push
JMP @nbi_d
nbi_atoi:
CALL @ni_pop
CALL @ni_atoi
CALL @ni_push
JMP @nbi_d
nbi_atol:
CALL @ni_pop
ST r1,r0,#W_SX_S
ST r1,r0,#W_SX_ORIG
ST r0,r0,#W_SX_ENDP
MOVI r2,10
ST r2,r0,#W_SX_BASE
ST r0,r0,#W_SX_SIGN
CALL @sx_parse
LD r1,r0,#W_LLD0
CALL @ni_push
JMP @nbi_d
nbi_atoll:
CALL @ni_pop
ST r1,r0,#W_SX_S
ST r1,r0,#W_SX_ORIG
ST r0,r0,#W_SX_ENDP
MOVI r2,10
ST r2,r0,#W_SX_BASE
ST r0,r0,#W_SX_SIGN
CALL @sx_parse
LD r1,r0,#W_LLD0
CALL @ni_push
LD r1,r0,#W_LLD1
CALL @ni_push
JMP @nbi_d
nbi_abort:
ST r0,r0,#W_SNOUT
ST r0,r0,#W_SNPOS
MOVI r1,134
ST r1,r0,#W_EXITCODE
LD r1,r0,#W_TAILHALT
ST r1,r0,#R_IP
JMP @nbi_d

; nbi_call0: r1=function symbol -> call it with no arguments
nbi_call0:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#W_ATEXIT_SYM
MOVI r7,0
BOOL.14 r1,r1,r7
ST r1,r0,#R_T0
CALL @sym_entry
LD r2,r1,#SY_KIND
MOVI r3,#SK_BUILTIN
CMP r2,r3
JMP[NE] @ac0_user
LD r1,r1,#SY_AUX
MOVI r2,0
CALL @ni_builtin
CALL @ni_pop
JMP @ac0_d
ac0_user:
LD r4,r0,#R_FP
ST r4,r0,#W_ATEXIT_OLD
CALL @ni_call
LD r4,r0,#W_ATEXIT_OLD
ST r4,r0,#W_IRYSTOP
CALL @ncc_ir_loop
ST r0,r0,#W_IRYSTOP
CALL @ni_pop
ac0_d:
SUB r14,r14,r13
LD r15,r14,0
RET

run_atexit:
ST r15,r14,0
ADD r14,r14,r13
LD r1,r0,#W_ATEXIT_N
MOVI r2,32
CMP r1,r2
JMP[LE] @rae_l
MOVI r1,32
rae_l:
CMP r1,r0
JMP[EQ] @rae_d
SUB r1,r1,r13
ST r1,r0,#W_ATEXIT_I
LA r2,@atexit_tab
SHL r3,r1,2
ADD r2,r2,r3
LD r1,r2,0
CALL @nbi_call0
LD r1,r0,#W_ATEXIT_I
JMP @rae_l
rae_d:
SUB r14,r14,r13
LD r15,r14,0
RET

nbi_atexit:
CALL @ni_pop
ST r1,r0,#W_ATEXIT_SYM
LD r2,r0,#W_ATEXIT_N
MOVI r3,32
CMP r2,r3
JMP[GE] @ate_f
LA r3,@atexit_tab
SHL r4,r2,2
ADD r3,r3,r4
LD r4,r0,#W_ATEXIT_SYM
ST r4,r3,0
ADD r2,r2,r13
ST r2,r0,#W_ATEXIT_N
MOVI r1,0
CALL @ni_push
JMP @nbi_d
ate_f:
LA r1,0xFFFFFFFF
CALL @ni_push
JMP @nbi_d

nbi__exit:
CALL @ni_pop
ST r1,r0,#W_EXITCODE
LD r1,r0,#W_TAILHALT
ST r1,r0,#R_IP
JMP @nbi_d

nbi_isnan:
CALL @ni_pop
CALL @ni_push
JMP @nbi_d
nbi_abs:
CALL @ni_pop
CMPS r1,r0
JMP[GE] @nbi_abs_p
SUB r1,r0,r1
nbi_abs_p:
CALL @ni_push
JMP @nbi_d
nbi_sin:
CALL @ni_pop
CALL @ni_sin
CALL @ni_push
JMP @nbi_d
nbi_cos:
CALL @ni_pop
CALL @ni_cos
CALL @ni_push
JMP @nbi_d

nbi_sqrt:
CALL @ni_pop
FSQRT r1,r1
CALL @ni_push
JMP @nbi_d
nbi_fabs:
CALL @ni_pop
LA r2,0x7FFFFFFF
BOOL.8 r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_exp:
CALL @ni_pop
FEXP r1,r1
CALL @ni_push
JMP @nbi_d
nbi_log:
CALL @ni_pop
FLOG r1,r1
CALL @ni_push
JMP @nbi_d
nbi_log10:
CALL @ni_pop
FLOG r1,r1
LA r2,0x40135D8E
FDIV r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_tanh:
CALL @ni_pop
FTANH r1,r1
CALL @ni_push
JMP @nbi_d
nbi_floor:
CALL @ni_pop
LA r2,0x7FFFFFFF
BOOL.8 r3,r1,r2
CMP r3,r0
JMP[EQ] @nbi_floor_x
LA r2,0x4B000000
CMP r3,r2
JMP[GE] @nbi_floor_x
CVTFI r2,r1
CVTIF r3,r2
FCMP r1,r3
JMP[GE] @nbi_floor_d
SUB r2,r2,r13
nbi_floor_d:
CVTIF r1,r2
nbi_floor_x:
CALL @ni_push
JMP @nbi_d
nbi_ceil:
CALL @ni_pop
LA r2,0x80000000
BOOL.8 r3,r1,r2
ST r3,r0,#W_LM_SG
LA r2,0x7FFFFFFF
BOOL.8 r3,r1,r2
CMP r3,r0
JMP[EQ] @nbi_ceil_x
LA r2,0x4B000000
CMP r3,r2
JMP[GE] @nbi_ceil_x
CVTFI r2,r1
CVTIF r3,r2
FCMP r1,r3
JMP[LE] @nbi_ceil_d
ADD r2,r2,r13
nbi_ceil_d:
CVTIF r1,r2
nbi_ceil_x:
CMP r1,r0
JMP[NE] @nbi_ceil_p
LD r3,r0,#W_LM_SG
BOOL.14 r1,r1,r3
nbi_ceil_p:
CALL @ni_push
JMP @nbi_d
nbi_fmod:
; fmod(x,y) = x - trunc(x/y)*y. The quotient/product/subtract are carried
; in double-float, then one exact float correction fixes the possible
; off-by-one in trunc(x/y). Exact for |x/y| < 2^23 with |x|,|y| < 2^116
; (the Dekker split's range; see libm.md scope).
ST r15,r14,0
ADD r14,r14,r13
CALL @ni_pop
ST r1,r0,#W_LM_AX
CALL @ni_pop
ST r1,r0,#W_LM_X
; y == 0 or y is NaN -> qNaN
LD r2,r0,#W_LM_AX
LA r3,0x7FFFFFFF
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @nfm_nan
LA r3,0x7F800000
CMP r4,r3
JMP[GT] @nfm_nan
JMP[EQ] @nfm_yinf
; x == +-0 -> x
LD r2,r0,#W_LM_X
LA r3,0x7FFFFFFF
BOOL.8 r5,r2,r3
CMP r5,r0
JMP[EQ] @nfm_xret
LA r3,0x7F800000
CMP r5,r3
JMP[GE] @nfm_nan
; the Dekker split overflows above 2^116; use the coarse path there
LA r3,0x79800000
CMP r4,r3
JMP[GE] @nfm_coarse
CMP r5,r3
JMP[GE] @nfm_coarse
; n = trunc(x/y)
LD r7,r0,#W_LM_AX
FDIV r6,r2,r7
CVTFI r8,r6
CMP r8,r0
JMP[EQ] @nfm_xret
CVTIF r9,r8
ST r9,r0,#W_LM_ND
; p = n*y in double-float
ADD r1,r9,r0
MOVI r2,0
LD r3,r0,#W_LM_AX
MOVI r4,0
CALL @nix_dmul
ST r1,r0,#W_LM_PH
ST r2,r0,#W_LM_PL
; r = x - p
LD r1,r0,#W_LM_X
MOVI r2,0
LD r3,r0,#W_LM_PH
LD r4,r0,#W_LM_PL
CALL @nix_dsub
FADD r1,r1,r2
ST r1,r0,#W_LM_RH
CMP r1,r0
JMP[EQ] @nfm_zerores
; if sign(r) != sign(x), r += copysign(|y|,x)
LD r2,r0,#W_LM_X
LA r3,0x80000000
BOOL.8 r4,r1,r3
BOOL.8 r5,r2,r3
CMP r4,r5
JMP[EQ] @nfm_mag
LD r6,r0,#W_LM_AX
LA r3,0x7FFFFFFF
BOOL.8 r6,r6,r3
BOOL.14 r6,r6,r5
FADD r1,r1,r6
ST r1,r0,#W_LM_RH
nfm_mag:
; if |r| >= |y|, r -= copysign(|y|,x)
LD r6,r0,#W_LM_AX
LA r3,0x7FFFFFFF
BOOL.8 r6,r6,r3
LA r3,0x7FFFFFFF
BOOL.8 r7,r1,r3
FCMP r7,r6
JMP[LT] @nfm_done
LD r5,r0,#W_LM_X
LA r3,0x80000000
BOOL.8 r5,r5,r3
BOOL.14 r6,r6,r5
FSUB r1,r1,r6
ST r1,r0,#W_LM_RH
JMP @nfm_done
nfm_zerores:
LD r2,r0,#W_LM_X
LA r3,0x80000000
BOOL.8 r1,r2,r3
JMP @nfm_done
nfm_yinf:
LD r2,r0,#W_LM_X
LA r3,0x7FFFFFFF
BOOL.8 r5,r2,r3
LA r3,0x7F800000
CMP r5,r3
JMP[GE] @nfm_nan
LD r1,r0,#W_LM_X
JMP @nfm_done
nfm_xret:
LD r1,r0,#W_LM_X
JMP @nfm_done
nfm_coarse:
LD r2,r0,#W_LM_X
LD r7,r0,#W_LM_AX
FDIV r3,r2,r7
CVTFI r3,r3
CVTIF r3,r3
FMUL r3,r3,r7
FSUB r1,r2,r3
JMP @nfm_done
nfm_nan:
LA r1,0x7FC00000
nfm_done:
CALL @ni_push
SUB r14,r14,r13
LD r15,r14,0
JMP @nbi_d
nbi_fmin:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
LD r2,r0,#W_F2P
FCMP r1,r2
JMP[LT] @nbi_fmin_d
ADD r1,r2,r0
nbi_fmin_d:
CALL @ni_push
JMP @nbi_d
nbi_fmax:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
LD r2,r0,#W_F2P
FCMP r1,r2
JMP[GT] @nbi_fmax_d
ADD r1,r2,r0
nbi_fmax_d:
CALL @ni_push
JMP @nbi_d
nbi_pow:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
FLOG r1,r1
LD r2,r0,#W_F2P
FMUL r1,r1,r2
FEXP r1,r1
CALL @ni_push
JMP @nbi_d

; ---- additional math wrappers -------------------------------------
ni_round_bits:
LA r5,0x80000000
BOOL.8 r5,r1,r5
ST r5,r0,#W_LM_SG
LA r5,0x7FFFFFFF
BOOL.8 r4,r1,r5
CMP r4,r0
JMP[EQ] @nrb_ret
LA r5,0x4B000000
CMP r4,r5
JMP[GE] @nrb_ret
CVTFI r2,r1
CVTIF r3,r2
FSUB r4,r1,r3
LA r5,0x3F000000
FCMP r4,r5
JMP[GE] @nrb_up
LA r5,0xBF000000
FCMP r4,r5
JMP[LE] @nrb_dn
ADD r1,r3,r0
JMP @nrb_ret
nrb_up:
ADD r2,r2,r13
CVTIF r1,r2
JMP @nrb_ret
nrb_dn:
SUB r2,r2,r13
CVTIF r1,r2
nrb_ret:
CMP r1,r0
JMP[NE] @nrb_realret
LD r5,r0,#W_LM_SG
BOOL.14 r1,r1,r5
nrb_realret:
RET

; ni_round_even_bits: round to nearest, ties to even (the default IEEE mode).
ni_round_even_bits:
LA r5,0x80000000
BOOL.8 r5,r1,r5
ST r5,r0,#W_LM_SG
LA r5,0x7FFFFFFF
BOOL.8 r4,r1,r5
CMP r4,r0
JMP[EQ] @nre_ret
LA r5,0x4B000000
CMP r4,r5
JMP[GE] @nre_ret
CVTFI r2,r1
CVTIF r3,r2
FSUB r4,r1,r3
LA r5,0x3F000000
FCMP r4,r5
JMP[GT] @nre_up
LA r5,0xBF000000
FCMP r4,r5
JMP[LT] @nre_dn
LA r7,0x7FFFFFFF
BOOL.8 r6,r4,r7
LA r5,0x3F000000
FCMP r6,r5
JMP[LT] @nre_trunc
MOVI r7,1
BOOL.8 r6,r2,r7
CMP r6,r0
JMP[EQ] @nre_trunc
LA r7,0x80000000
BOOL.8 r6,r4,r7
CMP r6,r0
JMP[EQ] @nre_up
JMP @nre_dn
nre_up:
ADD r2,r2,r13
JMP @nre_trunc
nre_dn:
SUB r2,r2,r13
nre_trunc:
CVTIF r1,r2
nre_ret:
CMP r1,r0
JMP[NE] @nre_realret
LD r5,r0,#W_LM_SG
BOOL.14 r1,r1,r5
nre_realret:
RET

nbi_exp2:
CALL @ni_pop
LA r2,0x3F317218
FMUL r1,r1,r2
FEXP r1,r1
CALL @ni_push
JMP @nbi_d
nbi_log2:
CALL @ni_pop
FLOG r1,r1
LA r2,0x3F317218
FDIV r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_log1p:
CALL @ni_pop
LA r2,0x3F800000
FADD r1,r1,r2
FLOG r1,r1
CALL @ni_push
JMP @nbi_d
nbi_expm1:
CALL @ni_pop
FEXP r1,r1
LA r2,0x3F800000
FSUB r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_hypot:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
ST r1,r0,#W_F2V
FMUL r1,r1,r1
LD r2,r0,#W_F2P
FMUL r2,r2,r2
FADD r1,r1,r2
FSQRT r1,r1
CALL @ni_push
JMP @nbi_d
nbi_cbrt:
CALL @ni_pop
ST r1,r0,#W_F2S
LA r2,0x7FFFFFFF
BOOL.8 r1,r1,r2
FLOG r1,r1
LA r2,0x40400000
FDIV r1,r1,r2
FEXP r1,r1
LD r3,r0,#W_F2S
LA r4,0x80000000
BOOL.8 r3,r3,r4
BOOL.14 r1,r1,r3
CALL @ni_push
JMP @nbi_d
nbi_sinh:
CALL @ni_pop
ST r1,r0,#W_F2V
FEXP r1,r1
ST r1,r0,#W_F2S
LD r1,r0,#W_F2V
LA r2,0x80000000
BOOL.6 r1,r1,r2
FEXP r1,r1
ST r1,r0,#W_F2P
LD r1,r0,#W_F2S
LD r2,r0,#W_F2P
FSUB r1,r1,r2
LA r2,0x40000000
FDIV r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_cosh:
CALL @ni_pop
ST r1,r0,#W_F2V
FEXP r1,r1
ST r1,r0,#W_F2S
LD r1,r0,#W_F2V
LA r2,0x80000000
BOOL.6 r1,r1,r2
FEXP r1,r1
LD r2,r0,#W_F2S
FADD r1,r1,r2
LA r2,0x40000000
FDIV r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_asinh:
CALL @ni_pop
ST r1,r0,#W_F2V
FMUL r1,r1,r1
LA r2,0x3F800000
FADD r1,r1,r2
FSQRT r1,r1
LD r2,r0,#W_F2V
FADD r1,r1,r2
FLOG r1,r1
CALL @ni_push
JMP @nbi_d
nbi_acosh:
CALL @ni_pop
ST r1,r0,#W_F2V
FMUL r1,r1,r1
LA r2,0x3F800000
FSUB r1,r1,r2
FSQRT r1,r1
LD r2,r0,#W_F2V
FADD r1,r1,r2
FLOG r1,r1
CALL @ni_push
JMP @nbi_d
nbi_atanh:
CALL @ni_pop
ST r1,r0,#W_F2V
LA r2,0x3F800000
LD r3,r0,#W_F2V
FADD r3,r3,r2
FSUB r2,r2,r1
FDIV r1,r3,r2
FLOG r1,r1
LA r2,0x3F000000
FMUL r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_trunc:
CALL @ni_pop
LA r2,0x80000000
BOOL.8 r3,r1,r2
ST r3,r0,#W_LM_SG
LA r2,0x7FFFFFFF
BOOL.8 r3,r1,r2
CMP r3,r0
JMP[EQ] @nbi_trunc_x
LA r2,0x4B000000
CMP r3,r2
JMP[GE] @nbi_trunc_x
CVTFI r2,r1
CVTIF r1,r2
nbi_trunc_x:
CMP r1,r0
JMP[NE] @nbi_trunc_p
LD r3,r0,#W_LM_SG
BOOL.14 r1,r1,r3
nbi_trunc_p:
CALL @ni_push
JMP @nbi_d
nbi_round:
CALL @ni_pop
CALL @ni_round_bits
CALL @ni_push
JMP @nbi_d
nbi_rint:
CALL @ni_pop
CALL @ni_round_even_bits
CALL @ni_push
JMP @nbi_d
nbi_nearbyint:
CALL @ni_pop
CALL @ni_round_even_bits
CALL @ni_push
JMP @nbi_d
nbi_copysign:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
LA r2,0x7FFFFFFF
BOOL.8 r1,r1,r2
LD r2,r0,#W_F2P
LA r3,0x80000000
BOOL.8 r2,r2,r3
BOOL.14 r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_nan:
LA r1,0x7FC00000
CALL @ni_push
JMP @nbi_d
nbi_fdim:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
LD r2,r0,#W_F2P
FCMP r1,r2
JMP[LE] @nbi_fdim_z
FSUB r1,r1,r2
JMP @nbi_fdim_p
nbi_fdim_z:
MOVI r1,0
nbi_fdim_p:
CALL @ni_push
JMP @nbi_d
nbi_aligned_alloc:
CALL @ni_pop_size
ST r1,r0,#W_ALLOC_A
CALL @ni_pop_size
ST r1,r0,#W_ALLOC_B
LD r1,r0,#W_ALLOC_A
LD r2,r0,#W_ALLOC_B
CALL @ni_malloc_aligned
CALL @ni_push
JMP @nbi_d
nbi_dp4b:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
LD r2,r0,#W_F2P
DP4B r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_fma:
CALL @ni_pop
ST r1,r0,#W_F2S
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
LD r2,r0,#W_F2P
FMUL r1,r1,r2
LD r2,r0,#W_F2S
FADD r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_modf:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
ST r1,r0,#W_F2V
CVTFI r2,r1
CVTIF r3,r2
FSUB r4,r1,r3
ST r4,r0,#W_F2S
LD r1,r0,#W_F2P
CVTIF r2,r2
MOVI r3,#SZ_32
CALL @ni_storev
LD r1,r0,#W_F2S
CALL @ni_push
JMP @nbi_d
nbi_ldexp:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
ST r1,r0,#W_F2V
LD r1,r0,#W_F2P
CVTIF r1,r1
LA r2,0x3F317218
FMUL r1,r1,r2
FEXP r1,r1
LD r2,r0,#W_F2V
FMUL r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_scalbn:
JMP @nbi_ldexp
nbi_remainder:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
ST r1,r0,#W_F2V
LD r2,r0,#W_F2P
FDIV r3,r1,r2
ADD r1,r3,r0
CALL @ni_round_even_bits
LD r2,r0,#W_F2P
FMUL r1,r1,r2
LD r2,r0,#W_F2V
FSUB r1,r2,r1
CALL @ni_push
JMP @nbi_d
nbi_tan:
CALL @ni_pop
ST r1,r0,#W_F2V
CALL @ni_sin
ST r1,r0,#W_F2S
LD r1,r0,#W_F2V
CALL @ni_cos
LD r2,r0,#W_F2S
FDIV r1,r2,r1
CALL @ni_push
JMP @nbi_d

nbi_strchr:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
LD r2,r0,#W_F2P
nbi_sc_l:
LDB r3,r1,0
CMP r3,r2
JMP[EQ] @nbi_sc_y
CMP r3,r0
JMP[EQ] @nbi_sc_n
ADD r1,r1,r13
JMP @nbi_sc_l
nbi_sc_y:
CALL @ni_push
JMP @nbi_d
nbi_sc_n:
MOVI r1,0
CALL @ni_push
JMP @nbi_d

nbi_strstr:
CALL @ni_pop
ST r1,r0,#W_F2P
CALL @ni_pop
ST r1,r0,#W_F2V
LD r2,r0,#W_F2P
LDB r3,r2,0
CMP r3,r0
JMP[NE] @nbi_ss_go
LD r1,r0,#W_F2V
CALL @ni_push
JMP @nbi_d
nbi_ss_go:
LD r1,r0,#W_F2V
nbi_ss_o:
LDB r3,r1,0
CMP r3,r0
JMP[EQ] @nbi_ss_n
ADD r2,r1,r0
LD r5,r0,#W_F2P
nbi_ss_i:
LDB r3,r5,0
CMP r3,r0
JMP[EQ] @nbi_ss_y
LDB r4,r2,0
CMP r3,r4
JMP[NE] @nbi_ss_nx
ADD r2,r2,r13
ADD r5,r5,r13
JMP @nbi_ss_i
nbi_ss_nx:
ADD r1,r1,r13
JMP @nbi_ss_o
nbi_ss_y:
CALL @ni_push
JMP @nbi_d
nbi_ss_n:
MOVI r1,0
CALL @ni_push
JMP @nbi_d

nbi_strdup:
CALL @ni_pop
ST r1,r0,#W_F2V
CALL @ni_strlen
ADD r1,r1,r13
ST r1,r0,#W_F2P
CALL @ni_malloc
ST r1,r0,#W_F2S
LD r2,r0,#W_F2V
LD r3,r0,#W_F2P
nbi_sd_l:
CMP r3,r0
JMP[EQ] @nbi_sd_d
LDB r4,r2,0
STB r4,r1,0
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @nbi_sd_l
nbi_sd_d:
LD r1,r0,#W_F2S
CALL @ni_push
JMP @nbi_d

nbi_isdigit:
CALL @ni_pop
MOVI r2,60
SUB r2,r1,r2
JMP @nbi_isdigit_go
nbi_isdigit_go:
JMP @nbi_ctype_digit
nbi_isalpha:
CALL @ni_pop
JMP @nbi_ctype_alpha
nbi_isspace:
CALL @ni_pop
MOVI r2,32
CMP r1,r2
JMP[EQ] @nbi_ctype_y
MOVI r2,9
CMP r1,r2
JMP[LT] @nbi_ctype_n
MOVI r2,13
CMP r1,r2
JMP[LE] @nbi_ctype_y
JMP @nbi_ctype_n
nbi_isupper:
CALL @ni_pop
MOVI r2,65
CMP r1,r2
JMP[LT] @nbi_ctype_n
MOVI r2,90
CMP r1,r2
JMP[LE] @nbi_ctype_y
JMP @nbi_ctype_n
nbi_islower:
CALL @ni_pop
MOVI r2,97
CMP r1,r2
JMP[LT] @nbi_ctype_n
MOVI r2,122
CMP r1,r2
JMP[LE] @nbi_ctype_y
JMP @nbi_ctype_n
nbi_ctype_digit:
MOVI r2,48
CMP r1,r2
JMP[LT] @nbi_ctype_n
MOVI r2,57
CMP r1,r2
JMP[LE] @nbi_ctype_y
JMP @nbi_ctype_n
nbi_ctype_alpha:
MOVI r2,65
CMP r1,r2
JMP[LT] @nbi_ctype_lo
MOVI r2,90
CMP r1,r2
JMP[LE] @nbi_ctype_y
nbi_ctype_lo:
MOVI r2,97
CMP r1,r2
JMP[LT] @nbi_ctype_n
MOVI r2,122
CMP r1,r2
JMP[LE] @nbi_ctype_y
JMP @nbi_ctype_n
nbi_ctype_y:
MOVI r1,1
CALL @ni_push
JMP @nbi_d
nbi_ctype_n:
MOVI r1,0
CALL @ni_push
JMP @nbi_d

nbi_isalnum:
CALL @ni_pop
ST r1,r0,#W_TA
CALL @nbi_ct_alpha_ck
CMP r1,r0
JMP[NE] @nbi_ct_y2
LD r1,r0,#W_TA
CALL @nbi_ct_digit_ck
JMP @nbi_ct_res
nbi_iscntrl:
CALL @ni_pop
MOVI r2,32
CMP r1,r2
JMP[LT] @nbi_ct_y2
MOVI r2,127
CMP r1,r2
JMP[EQ] @nbi_ct_y2
MOVI r1,0
JMP @nbi_ct_res
nbi_isgraph:
CALL @ni_pop
MOVI r2,33
CMP r1,r2
JMP[LT] @nbi_ct_n2
MOVI r2,127
CMP r1,r2
JMP[GE] @nbi_ct_n2
MOVI r1,1
JMP @nbi_ct_res
nbi_isprint:
CALL @ni_pop
MOVI r2,32
CMP r1,r2
JMP[LT] @nbi_ct_n2
MOVI r2,127
CMP r1,r2
JMP[GE] @nbi_ct_n2
MOVI r1,1
JMP @nbi_ct_res
nbi_ispunct:
CALL @ni_pop
ST r1,r0,#W_TA
MOVI r2,33
CMP r1,r2
JMP[LT] @nbi_ct_n2
MOVI r2,127
CMP r1,r2
JMP[GE] @nbi_ct_n2
LD r1,r0,#W_TA
CALL @nbi_ct_alpha_ck
CMP r1,r0
JMP[NE] @nbi_ct_n2
LD r1,r0,#W_TA
CALL @nbi_ct_digit_ck
CMP r1,r0
JMP[NE] @nbi_ct_n2
MOVI r1,1
JMP @nbi_ct_res
nbi_isxdigit:
CALL @ni_pop
ST r1,r0,#W_TA
CALL @nbi_ct_digit_ck
CMP r1,r0
JMP[NE] @nbi_ct_y2
LD r1,r0,#W_TA
MOVI r2,65
CMP r1,r2
JMP[LT] @nbi_ct_xlo
MOVI r2,70
CMP r1,r2
JMP[LE] @nbi_ct_y2
nbi_ct_xlo:
LD r1,r0,#W_TA
MOVI r2,97
CMP r1,r2
JMP[LT] @nbi_ct_n2
MOVI r2,102
CMP r1,r2
JMP[LE] @nbi_ct_y2
JMP @nbi_ct_n2
nbi_ct_alpha_ck:
MOVI r2,65
CMP r1,r2
JMP[LT] @nbi_ct_alo
MOVI r2,90
CMP r1,r2
JMP[LE] @nbi_ct_cy
nbi_ct_alo:
MOVI r2,97
CMP r1,r2
JMP[LT] @nbi_ct_cn
MOVI r2,122
CMP r1,r2
JMP[LE] @nbi_ct_cy
JMP @nbi_ct_cn
nbi_ct_digit_ck:
MOVI r2,48
CMP r1,r2
JMP[LT] @nbi_ct_cn
MOVI r2,57
CMP r1,r2
JMP[LE] @nbi_ct_cy
JMP @nbi_ct_cn
nbi_ct_cy:
MOVI r1,1
RET
nbi_ct_cn:
MOVI r1,0
RET
nbi_ct_y2:
MOVI r1,1
JMP @nbi_ct_res
nbi_ct_n2:
MOVI r1,0
nbi_ct_res:
CALL @ni_push
JMP @nbi_d

nbi_toupper:
CALL @ni_pop
MOVI r2,97
CMP r1,r2
JMP[LT] @nbi_ct_done
MOVI r2,122
CMP r1,r2
JMP[GT] @nbi_ct_done
MOVI r2,32
SUB r1,r1,r2
nbi_ct_done:
CALL @ni_push
JMP @nbi_d
nbi_tolower:
CALL @ni_pop
MOVI r2,65
CMP r1,r2
JMP[LT] @nbi_cl_done
MOVI r2,90
CMP r1,r2
JMP[GT] @nbi_cl_done
MOVI r2,32
ADD r1,r1,r2
nbi_cl_done:
CALL @ni_push
JMP @nbi_d

nbi_rand:
LD r2,r0,#W_RAND_INIT
CMP r2,r0
JMP[NE] @nbr_go
ST r15,r14,0
ADD r14,r14,r13
LA r4,@bare_table
LD r4,r4,15
CALLR r4
SUB r14,r14,r13
LD r15,r14,0
ST r1,r0,#W_RAND
MOVI r2,1
ST r2,r0,#W_RAND_INIT
nbr_go:
LD r1,r0,#W_RAND
LA r2,1103515245
MUL r1,r1,r2
ADDI r1,r1,12345
ST r1,r0,#W_RAND
SHR r1,r1,16
MOVI r2,0x7FFF
BOOL.8 r1,r1,r2
CALL @ni_push
JMP @nbi_d
nbi_srand:
CALL @ni_pop
ST r1,r0,#W_RAND
MOVI r2,1
ST r2,r0,#W_RAND_INIT
MOVI r1,0
CALL @ni_push
JMP @nbi_d
nbi_labs:
CALL @ni_pop
CMPS r1,r0
JMP[GE] @nbi_labs_p
SUB r1,r0,r1
nbi_labs_p:
CALL @ni_push
JMP @nbi_d

nbi_memmove:
CALL @ni_pop_size
ST r1,r0,#W_F2P
CALL @ni_pop
ST r1,r0,#W_F2V
CALL @ni_pop
ST r1,r0,#W_F2S
LD r3,r0,#W_F2P
CMP r3,r0
JMP[EQ] @nbi_mm_d
LD r2,r0,#W_F2V
LD r1,r0,#W_F2S
CMP r1,r2
JMP[LT] @nbi_mm_fwd
ADD r4,r2,r3
CMP r1,r4
JMP[GE] @nbi_mm_fwd
; backward copy
ADD r5,r1,r0
ADD r1,r1,r3
ADD r2,r2,r3
nbi_mm_b_l:
CMP r1,r5
JMP[EQ] @nbi_mm_d
SUB r1,r1,r13
SUB r2,r2,r13
LDB r4,r2,0
STB r4,r1,0
JMP @nbi_mm_b_l
nbi_mm_fwd:
ADD r4,r1,r3
nbi_mm_f_l:
CMP r1,r4
JMP[EQ] @nbi_mm_d
LDB r5,r2,0
STB r5,r1,0
ADD r1,r1,r13
ADD r2,r2,r13
JMP @nbi_mm_f_l
nbi_mm_d:
LD r1,r0,#W_F2S
CALL @ni_push
JMP @nbi_d

; sprintf/snprintf: redirect ncc_putc into a caller buffer.
nbi_sprintf:
ST r0,r0,#W_PF_OFF
JMP @nbi_sn_common
nbi_snprintf:
MOVI r1,3
ST r1,r0,#W_PF_OFF
nbi_sn_common:
; save output state
LD r1,r0,#W_SNOUT
ST r1,r0,#W_SNTMP1
LD r1,r0,#W_SNLIM
ST r1,r0,#W_SNTMP2
LD r1,r0,#W_SNPOS
ST r1,r0,#W_SNTMP3
; destination (arg 0), count (arg 1), format offset
LD r1,r0,#R_T1
ST r1,r0,#W_PF_ARGC
ST r0,r0,#W_PF_IDX
ST r0,r0,#W_PF_OFF
MOVI r1,0
CALL @ni_arg
ST r1,r0,#W_SNOUT
ST r0,r0,#W_SNPOS
LD r2,r0,#R_T0
MOVI r3,#B_SNPRINTF
CMP r2,r3
JMP[NE] @nbi_sn_plain
MOVI r1,1
CALL @ni_arg
ST r1,r0,#W_SNLIM
MOVI r1,3
ST r1,r0,#W_PF_OFF
JMP @nbi_sn_fmt
nbi_sn_plain:
LA r1,0xFFFFFFFF
ST r1,r0,#W_SNLIM
MOVI r1,1
ST r1,r0,#W_PF_OFF
nbi_sn_fmt:
MOVI r1,0
ST r1,r0,#W_PF_IDX
LD r1,r0,#R_T1
CALL @ni_printf
; drop ni_printf's 0 return
CALL @ni_pop
; terminate and return the character count
LD r1,r0,#W_SNOUT
LD r2,r0,#W_SNPOS
LD r3,r0,#W_SNLIM
CMP r3,r0
JMP[EQ] @nbi_sn_nul_done
SUB r3,r3,r13
CMP r2,r3
JMP[LE] @nbi_sn_nul_at
ADD r2,r3,r0
nbi_sn_nul_at:
ADD r1,r1,r2
STB r0,r1,0
nbi_sn_nul_done:
LD r1,r0,#W_SNPOS
CALL @ni_push
; restore output state
LD r1,r0,#W_SNTMP1
ST r1,r0,#W_SNOUT
LD r1,r0,#W_SNTMP2
ST r1,r0,#W_SNLIM
LD r1,r0,#W_SNTMP3
ST r1,r0,#W_SNPOS
JMP @nbi_d
nbi_exit:
CALL @ni_pop
ST r1,r0,#W_EXITCODE
LD r1,r0,#W_ATEXIT_RUN
CMP r1,r0
JMP[NE] @nex_go
MOVI r1,1
ST r1,r0,#W_ATEXIT_RUN
CALL @run_atexit
nex_go:
LD r2,r0,#W_TAILDTOR
CMP r2,r0
JMP[NE] @nex_dt
LD r2,r0,#W_TAILHALT
nex_dt:
ST r2,r0,#R_IP
JMP @nbi_d
nbi_zero:
MOVI r1,0
CALL @ni_push
nbi_d:
LD r2,r0,#W_BUILTIN_RETKIND
MOVI r3,#TY_PTR
CMP r2,r3
JMP[NE] @nbi_no_ptrret
MOVI r1,0
CALL @ni_push
nbi_no_ptrret:
LD r1,r0,#W_BID_SAVE
CALL @ni_size_ret
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_size_ret: r1=builtin id.  If the declared return kind is 64-bit and this
; builtin is one of the size_t-returning C entry points, append a
; sign-extended high word so the parser sees a two-word size_t result.
; Sign extension maps -1/-2/-3 to the C size_t sentinels; real counts stay
; below 2^31 and therefore widen with a zero high word.
ni_size_ret:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#W_BUILTIN_RETKIND
MOVI r3,#TY_LL
CMP r2,r3
JMP[NE] @nsr_d
MOVI r2,#B_STRLEN
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_STRSPN
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_STRCSPN
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_WCSLEN
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_WCSSPN
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_WCSCSPN
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_MBRLEN
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_MBRTOWC
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_MBRTOC16
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_MBRTOC32
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_WCRTOMB
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_C16RTOMB
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_C32RTOMB
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_MBSRTOWCS
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_WCSRTOMBS
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_MBSTOWCS
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_WCSTOMBS
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_FREAD
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_FWRITE
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_STRFTIME
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_WCSXFRM
CMP r1,r2
JMP[EQ] @nsr_widen
MOVI r2,#B_STRXFRM
CMP r1,r2
JMP[EQ] @nsr_widen
JMP @nsr_d
nsr_widen:
LD r2,r0,#R_SP
SUB r2,r2,r13
LD r1,r2,0
MOVI r2,0
CMPS r1,r0
JMP[GE] @nsr_push
LA r2,0xFFFFFFFF
nsr_push:
ADD r1,r2,r0
CALL @ni_push
nsr_d:
SUB r14,r14,r13
LD r15,r14,0
RET

; ni_call: operand in R_T0
ni_call:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#R_T0
MOVI r3,0xFFFF
BOOL.8 r1,r2,r3
SHR r2,r2,16
ST r2,r0,#R_T1
ST r2,r0,#W_CALLWORDS
CALL @sym_entry
LD r3,r1,#SY_OFF
ST r3,r0,#W_VARFLAG
LD r3,r1,#SY_NP
ST r3,r0,#W_VARNP
LD r3,r1,#SY_KIND
MOVI r4,#SK_BUILTIN
CMP r3,r4
JMP[NE] @ncl_func
LD r5,r1,#SY_NP
MOVI r4,0xFFFF
CMP r5,r4
JMP[EQ] @ncl_bok
LD r6,r0,#R_T1
CMP r6,r5
JMP[GE] @ncl_bok
MOVI r1,40
CALL @ncc_err
ncl_bok:
LD r3,r1,#SY_TYPE
ST r3,r0,#W_BUILTIN_RETTYPE
LD r1,r1,#SY_AUX
LD r2,r0,#R_T1
CALL @ni_builtin
JMP @ncl_d
ncl_func:
MOVI r4,#SK_FUNC
CMP r3,r4
JMP[NE] @ncl_bad
LD r4,r1,#SY_ENTRY
CMP r4,r0
JMP[NE] @ncl_def
MOVI r1,41
CALL @ncc_err
ncl_def:
LD r5,r1,#SY_NP
LD r6,r0,#R_T1
CMP r6,r5
JMP[GE] @ncl_argc_ok
MOVI r1,40
CALL @ncc_err
ncl_argc_ok:
LD r5,r1,#SY_NL
LD r6,r1,#SY_ARG
ST r4,r0,#W_CALLENTRY
ST r6,r0,#W_TY_BASE
ST r5,r0,#W_TY_RET
; header setup
LD r7,r0,#R_FP
SHR r8,r7,2
ADDI r9,r8,3
LD r10,r9,0
; old frame size = word at old fp + 12
ADD r10,r7,r10
; new fp = old fp + old frame size
ST r10,r0,#W_TY_ID
LD r9,r0,#W_C_STACK_END
ADD r11,r10,r5
CMP r11,r9
JMP[LE] @ncl_room
MOVI r1,42
CALL @ncc_err
ncl_room:
SHR r12,r10,2
ST r7,r12,0
ADDI r12,r12,1
LD r1,r0,#R_IP
ST r1,r12,0
ADDI r12,r12,1
LD r1,r0,#R_SP
LD r2,r0,#R_T1
SUB r1,r1,r2
ST r1,r12,0
ST r1,r14,0
ADD r14,r14,r13
ADDI r12,r12,1
ST r5,r12,0
; copy args
ST r0,r0,#W_TY_KIND
ST r0,r0,#W_SRCOFF
ncl_copy:
LD r1,r0,#W_TY_KIND
LD r2,r0,#W_VARNP
CMP r1,r2
JMP[GE] @ncl_varstore
LD r3,r0,#W_TY_BASE
SHL r4,r1,1
ADD r4,r3,r4
LD r5,r4,0
ADDI r4,r4,1
LD r6,r4,0
ST r5,r0,#W_TY_ALIGN
ST r6,r0,#W_TY_RET
ADD r1,r6,r0
CALL @ty_kind
MOVI r3,#TY_STRUCT
CMP r1,r3
JMP[EQ] @ncl_copy_agg
MOVI r3,#TY_UNION
CMP r1,r3
JMP[EQ] @ncl_copy_agg
LD r1,r0,#W_TY_RET
CALL @ty_kind
MOVI r3,#TY_LL
CMP r1,r3
JMP[EQ] @ncl_copy_ll
MOVI r3,#TY_PTR
CMP r1,r3
JMP[EQ] @ncl_copy_ll
MOVI r3,#TY_REF
CMP r1,r3
JMP[EQ] @ncl_copy_ll
MOVI r3,#TY_DOUBLE
CMP r1,r3
JMP[EQ] @ncl_copy_dbl
LD r1,r0,#W_TY_RET
CALL @ty_store_code
ST r1,r0,#W_TY_SIGN
LD r1,r0,#W_TY_ID
LD r2,r0,#W_TY_ALIGN
ADD r1,r1,r2
LD r2,r0,#R_SP
LD r3,r0,#R_T1
SUB r2,r2,r3
LD r3,r0,#W_SRCOFF
ADD r2,r2,r3
LD r2,r2,0
LD r3,r0,#W_TY_SIGN
CALL @ni_storev
LD r1,r0,#W_TY_KIND
ADD r1,r1,r13
ST r1,r0,#W_TY_KIND
LD r1,r0,#W_SRCOFF
ADD r1,r1,r13
ST r1,r0,#W_SRCOFF
JMP @ncl_copy
ncl_copy_ll:
LD r1,r0,#R_SP
LD r2,r0,#R_T1
SUB r1,r1,r2
LD r2,r0,#W_SRCOFF
ADD r1,r1,r2
LD r2,r1,0
LD r3,r1,1
LD r1,r0,#W_TY_ID
LD r4,r0,#W_TY_ALIGN
ADD r1,r1,r4
CALL @ni_store64
LD r1,r0,#W_TY_KIND
ADD r1,r1,r13
ST r1,r0,#W_TY_KIND
LD r1,r0,#W_SRCOFF
ADDI r1,r1,2
ST r1,r0,#W_SRCOFF
JMP @ncl_copy
ncl_copy_dbl:
; source pair is (hi,lo); ni_store64 writes lo then hi at the new object.
LD r1,r0,#R_SP
LD r2,r0,#R_T1
SUB r1,r1,r2
LD r2,r0,#W_SRCOFF
ADD r1,r1,r2
LD r2,r1,0
LD r3,r1,1
ST r3,r0,#W_DB0
ST r2,r0,#W_DB1
LD r1,r0,#W_TY_ID
LD r4,r0,#W_TY_ALIGN
ADD r1,r1,r4
LD r2,r0,#W_DB0
LD r3,r0,#W_DB1
CALL @ni_store64
LD r1,r0,#W_TY_KIND
ADD r1,r1,r13
ST r1,r0,#W_TY_KIND
LD r1,r0,#W_SRCOFF
ADDI r1,r1,2
ST r1,r0,#W_SRCOFF
JMP @ncl_copy

ncl_copy_agg:
LD r1,r0,#W_TY_RET
CALL @ty_size
ST r1,r0,#W_TY_TMP
LD r2,r0,#R_SP
LD r3,r0,#R_T1
SUB r2,r2,r3
LD r3,r0,#W_SRCOFF
ADD r2,r2,r3
LD r2,r2,0
LD r1,r0,#W_TY_ID
LD r3,r0,#W_TY_ALIGN
ADD r1,r1,r3
LD r3,r0,#W_TY_TMP
CALL @ni_memcpy_raw
LD r1,r0,#W_TY_KIND
ADD r1,r1,r13
ST r1,r0,#W_TY_KIND
LD r1,r0,#W_SRCOFF
ADD r1,r1,r13
ST r1,r0,#W_SRCOFF
JMP @ncl_copy
ncl_varstore:
; copy variadic arguments into the callee's 64-byte varargs area at fp+16
LD r1,r0,#W_VARFLAG
CMP r1,r0
JMP[EQ] @ncl_copy_d
LD r2,r0,#R_T1
LD r3,r0,#W_SRCOFF
SUB r2,r2,r3
ST r2,r0,#W_VARCNT
MOVI r6,0
ncl_vcopy:
LD r2,r0,#W_VARCNT
CMP r6,r2
JMP[GE] @ncl_copy_d
MOVI r1,16
CMP r6,r1
JMP[GE] @ncl_copy_d
LD r1,r0,#R_SP
LD r2,r0,#R_T1
SUB r1,r1,r2
LD r2,r0,#W_SRCOFF
ADD r1,r1,r2
ADD r1,r1,r6
LD r1,r1,0
LD r2,r0,#W_TY_ID
ADDI r2,r2,16
SHL r3,r6,2
ADD r2,r2,r3
ADD r5,r1,r0
ADD r1,r2,r0
ADD r2,r5,r0
MOVI r3,#SZ_32
CALL @ni_storev
ADD r6,r6,r13
JMP @ncl_vcopy
ncl_copy_d:
SUB r14,r14,r13
LD r1,r14,0
ST r1,r0,#R_SP
LD r1,r0,#W_TY_ID
ST r1,r0,#R_FP
LD r1,r0,#W_CALLENTRY
ST r1,r0,#R_IP
JMP @ncl_d
ncl_bad:
MOVI r1,44
CALL @ncc_err
ncl_d:
SUB r14,r14,r13
LD r15,r14,0
RET

ni_ret:
ST r15,r14,0
ADD r14,r14,r13
LD r2,r0,#R_FP
SHR r2,r2,2
LD r3,r2,2
LD r4,r0,#R_SP
LD r6,r0,#R_T0
MOVI r7,2
CMP r6,r7
JMP[EQ] @nrt_ll
CMP r4,r3
JMP[LE] @nrt_none
SUB r4,r4,r13
LD r5,r4,0
JMP @nrt_have
nrt_none:
MOVI r5,0
nrt_have:
ST r3,r0,#R_SP
ADD r1,r5,r0
CALL @ni_push
JMP @nrt_restore
nrt_ll:
CMP r4,r3
JMP[LE] @nrt_ll_zero
ADDI r7,r4,-1
LD r6,r7,0
ADDI r7,r4,-2
LD r5,r7,0
ST r3,r0,#R_SP
ADD r1,r5,r0
ST r6,r0,#W_LLD1
CALL @ni_push
LD r1,r0,#W_LLD1
CALL @ni_push
JMP @nrt_restore
nrt_ll_zero:
ST r3,r0,#R_SP
MOVI r1,0
CALL @ni_push
MOVI r1,0
CALL @ni_push
nrt_restore:
ST r3,r14,0
ADD r14,r14,r13
ST r4,r14,0
ADD r14,r14,r13
LD r2,r0,#R_FP
SHR r2,r2,2
LD r3,r2,0
LD r4,r0,#W_C_STACK
CMP r3,r4
JMP[NE] @nrt_noexit
LD r1,r0,#W_ATEXIT_RUN
CMP r1,r0
JMP[NE] @nrt_noexit
LD r1,r0,#W_ATEXIT_N
CMP r1,r0
JMP[EQ] @nrt_noexit
MOVI r2,32
CMP r1,r2
JMP[GT] @nrt_noexit
MOVI r1,1
ST r1,r0,#W_ATEXIT_RUN
CALL @run_atexit
nrt_noexit:
SUB r14,r14,r13
LD r4,r14,0
SUB r14,r14,r13
LD r3,r14,0
LD r2,r0,#R_FP
SHR r2,r2,2
LD r1,r2,1
ST r1,r0,#R_IP
LD r1,r2,0
ST r1,r0,#R_FP
SUB r14,r14,r13
LD r15,r14,0
RET

ncc_ir_loop:
ST r15,r14,0
ADD r14,r14,r13
nil_again:
LD r1,r0,#W_ALARM
CMP r1,r0
JMP[EQ] @nil_noalarm
SUB r1,r1,r13
ST r1,r0,#W_ALARM
CMP r1,r0
JMP[NE] @nil_noalarm
LD r1,r0,#W_IT_INTERVAL
ST r1,r0,#W_ALARM
MOVI r1,14
ST r1,r0,#W_LLQ0
SHL r2,r1,2
LA r3,11020300
ADD r3,r3,r2
LD r4,r3,0
CMP r4,r0
JMP[EQ] @nil_noalarm
CMP r4,r13
JMP[EQ] @nil_noalarm
ADD r1,r4,r0
LD r2,r0,#W_LLQ0
CALL @nbi_call1
nil_noalarm:
LD r2,r0,#R_IP
LD r1,r2,0
LD r3,r2,1
ADDI r2,r2,2
ST r2,r0,#R_IP
ST r3,r0,#R_T0
CMP r1,r0
JMP[EQ] @nil_halt
MOVI r2,#I_PUSH
CMP r1,r2
JMP[EQ] @nil_push
MOVI r2,#I_POP
CMP r1,r2
JMP[EQ] @nil_pop
MOVI r2,#I_DUP
CMP r1,r2
JMP[EQ] @nil_dup
MOVI r2,#I_SWAP
CMP r1,r2
JMP[EQ] @nil_swap
MOVI r2,#I_GADDR
CMP r1,r2
JMP[EQ] @nil_gaddr
MOVI r2,#I_STORE_K
CMP r1,r2
JMP[EQ] @nil_storek
MOVI r2,#I_LADDR
CMP r1,r2
JMP[EQ] @nil_laddr
MOVI r2,#I_LOAD
CMP r1,r2
JMP[EQ] @nil_load
MOVI r2,#I_STORE
CMP r1,r2
JMP[EQ] @nil_store
MOVI r2,#I_BITSTORE
CMP r1,r2
JMP[EQ] @nil_bitstore
MOVI r2,#I_ADD
CMP r1,r2
JMP[EQ] @nil_add
MOVI r2,#I_SUB
CMP r1,r2
JMP[EQ] @nil_sub
MOVI r2,#I_MUL
CMP r1,r2
JMP[EQ] @nil_mul
MOVI r2,#I_DIV
CMP r1,r2
JMP[EQ] @nil_div
MOVI r2,#I_MOD
CMP r1,r2
JMP[EQ] @nil_mod
MOVI r2,#I_NEG
CMP r1,r2
JMP[EQ] @nil_neg
MOVI r2,#I_AND
CMP r1,r2
JMP[EQ] @nil_and
MOVI r2,#I_OR
CMP r1,r2
JMP[EQ] @nil_or
MOVI r2,#I_XOR
CMP r1,r2
JMP[EQ] @nil_xor
MOVI r2,#I_NOT
CMP r1,r2
JMP[EQ] @nil_not
MOVI r2,#I_SHL
CMP r1,r2
JMP[EQ] @nil_shl
MOVI r2,#I_SHR
CMP r1,r2
JMP[EQ] @nil_shr
MOVI r2,#I_EQ
CMP r1,r2
JMP[EQ] @nil_eq
MOVI r2,#I_NE
CMP r1,r2
JMP[EQ] @nil_ne
MOVI r2,#I_LT
CMP r1,r2
JMP[EQ] @nil_lt
MOVI r2,#I_GT
CMP r1,r2
JMP[EQ] @nil_gt
MOVI r2,#I_LE
CMP r1,r2
JMP[EQ] @nil_le
MOVI r2,#I_GE
CMP r1,r2
JMP[EQ] @nil_ge
MOVI r2,#I_LNOT
CMP r1,r2
JMP[EQ] @nil_lnot
MOVI r2,#I_JMP
CMP r1,r2
JMP[EQ] @nil_jmp
MOVI r2,#I_JZ
CMP r1,r2
JMP[EQ] @nil_jz
MOVI r2,#I_JNZ
CMP r1,r2
JMP[EQ] @nil_jnz
MOVI r2,#I_CALL
CMP r1,r2
JMP[EQ] @nil_call
MOVI r2,#I_RET
CMP r1,r2
JMP[EQ] @nil_ret
MOVI r2,#I_MEMSET
CMP r1,r2
JMP[EQ] @nil_memset
MOVI r2,#I_MEMCPY
CMP r1,r2
JMP[EQ] @nil_memcpy
MOVI r2,#I_CAST
CMP r1,r2
JMP[EQ] @nil_cast
MOVI r2,#I_DIVU
CMP r1,r2
JMP[EQ] @nil_divu
MOVI r2,#I_MODU
CMP r1,r2
JMP[EQ] @nil_modu
MOVI r2,#I_SHRU
CMP r1,r2
JMP[EQ] @nil_shru
MOVI r2,#I_LTU
CMP r1,r2
JMP[EQ] @nil_ltu
MOVI r2,#I_GTU
CMP r1,r2
JMP[EQ] @nil_gtu
MOVI r2,#I_LEU
CMP r1,r2
JMP[EQ] @nil_leu
MOVI r2,#I_GEU
CMP r1,r2
JMP[EQ] @nil_geu
MOVI r2,#I_FADD
CMP r1,r2
JMP[EQ] @nil_fadd
MOVI r2,#I_FSUB
CMP r1,r2
JMP[EQ] @nil_fsub
MOVI r2,#I_FMUL
CMP r1,r2
JMP[EQ] @nil_fmul
MOVI r2,#I_FDIV
CMP r1,r2
JMP[EQ] @nil_fdiv
MOVI r2,#I_FNEG
CMP r1,r2
JMP[EQ] @nil_fneg
MOVI r2,#I_FLT
CMP r1,r2
JMP[EQ] @nil_flt
MOVI r2,#I_FGT
CMP r1,r2
JMP[EQ] @nil_fgt
MOVI r2,#I_FLE
CMP r1,r2
JMP[EQ] @nil_fle
MOVI r2,#I_FGE
CMP r1,r2
JMP[EQ] @nil_fge
MOVI r2,#I_FEQ
CMP r1,r2
JMP[EQ] @nil_feq
MOVI r2,#I_FNE
CMP r1,r2
JMP[EQ] @nil_fne
MOVI r2,#I_EXIT
CMP r1,r2
JMP[EQ] @nil_halt
MOVI r2,#I_CALLI
CMP r1,r2
JMP[EQ] @nil_calli
MOVI r2,#I_CALLB
CMP r1,r2
JMP[EQ] @nil_callb
MOVI r2,#I_VCALL
CMP r1,r2
JMP[EQ] @nil_vcall
MOVI r2,#I_MCALL
CMP r1,r2
JMP[EQ] @nil_mcall
MOVI r2,#I_DYNCAST
CMP r1,r2
JMP[EQ] @nil_dyncast
MOVI r2,#I_TYPEID
CMP r1,r2
JMP[EQ] @nil_typeid
MOVI r2,#I_RETSTRUCT
CMP r1,r2
JMP[EQ] @nil_retstruct
MOVI r2,#I_VAARG
CMP r1,r2
JMP[EQ] @nil_vaarg
MOVI r2,#I_LLEXT
CMP r1,r2
JMP[EQ] @nil_llext
MOVI r2,#I_LLTRUNC
CMP r1,r2
JMP[EQ] @nil_lltrunc
MOVI r2,#I_LLOP
CMP r1,r2
JMP[EQ] @nil_llop
MOVI r2,#I_LLOAD
CMP r1,r2
JMP[EQ] @nil_llload
MOVI r2,#I_LLSTORE
CMP r1,r2
JMP[EQ] @nil_llstore
MOVI r2,#I_WORDS
CMP r1,r2
JMP[EQ] @nil_words
MOVI r2,#I_LLF2I
CMP r1,r2
JMP[EQ] @nil_llf2i
MOVI r2,#I_LLI2F
CMP r1,r2
JMP[EQ] @nil_lli2f
MOVI r2,#I_LLBOOL
CMP r1,r2
JMP[EQ] @nil_llbool
MOVI r2,#I_LLNEG
CMP r1,r2
JMP[EQ] @nil_llneg
MOVI r2,#I_DLOAD
CMP r1,r2
JMP[EQ] @nil_dload
MOVI r2,#I_DSTORE
CMP r1,r2
JMP[EQ] @nil_dstore
MOVI r2,#I_DNEG
CMP r1,r2
JMP[EQ] @nil_dneg
MOVI r2,#I_DBOOL
CMP r1,r2
JMP[EQ] @nil_dbool
MOVI r2,#I_DADD
CMP r1,r2
JMP[EQ] @nil_dadd
MOVI r2,#I_DSUB
CMP r1,r2
JMP[EQ] @nil_dsub
MOVI r2,#I_DMUL
CMP r1,r2
JMP[EQ] @nil_dmul
MOVI r2,#I_DDIV
CMP r1,r2
JMP[EQ] @nil_ddiv
MOVI r2,#I_DLT
CMP r1,r2
JMP[EQ] @nil_dlt
MOVI r2,#I_DGT
CMP r1,r2
JMP[EQ] @nil_dgt
MOVI r2,#I_DLE
CMP r1,r2
JMP[EQ] @nil_dle
MOVI r2,#I_DGE
CMP r1,r2
JMP[EQ] @nil_dge
MOVI r2,#I_DEQ
CMP r1,r2
JMP[EQ] @nil_deq
MOVI r2,#I_DNE
CMP r1,r2
JMP[EQ] @nil_dne
MOVI r2,#I_F2D
CMP r1,r2
JMP[EQ] @nil_f2d
MOVI r2,#I_I2D
CMP r1,r2
JMP[EQ] @nil_i2d
MOVI r2,#I_LL2D
CMP r1,r2
JMP[EQ] @nil_ll2d
MOVI r2,#I_D2F
CMP r1,r2
JMP[EQ] @nil_d2f
MOVI r2,#I_D2I
CMP r1,r2
JMP[EQ] @nil_d2i
MOVI r2,#I_D2LL
CMP r1,r2
JMP[EQ] @nil_d2ll
MOVI r2,#I_SWAP2
CMP r1,r2
JMP[EQ] @nil_swap2
MOVI r2,#I_FARLOAD
CMP r1,r2
JMP[EQ] @nil_farload
MOVI r2,#I_FARSTORE
CMP r1,r2
JMP[EQ] @nil_farstore
MOVI r2,#I_DUP2
CMP r1,r2
JMP[EQ] @nil_dup2
JMP @nil_bad

nil_swap2:
; swap the top two low-first 64-bit pairs: [a,b] -> [b,a]
LD r2,r0,#R_SP
ADDI r2,r2,-4
LD r3,r2,0
LD r4,r2,1
LD r5,r2,2
LD r6,r2,3
ST r5,r2,0
ST r6,r2,1
ST r3,r2,2
ST r4,r2,3
JMP @nil_again

nil_dup2:
; duplicate the top low-first pair: [a,b] -> [a,b,a,b]
LD r2,r0,#R_SP
ADDI r2,r2,-2
LD r3,r2,0
LD r4,r2,1
ST r3,r2,2
ST r4,r2,3
LD r2,r0,#R_SP
ADDI r2,r2,2
ST r2,r0,#R_SP
JMP @nil_again

; ni_far_enter/leave: switch ADDRH without touching memory.  The caller must
; keep all state in registers while the bank is selected: the ncc interpreter
; itself is guest code, so every LD/ST in this window would target the bank.
ni_far_enter:
CMP r1,r0
JMP[EQ] @nfe_d
MOVI r2,0x4E15
OUTL r1,r2
nfe_d:
RET
ni_far_leave:
MOVI r1,0
MOVI r2,0x4E15
OUTL r1,r2
RET

nil_farload:
; operand: 0..4 scalar load code, 8 = low-first 64-bit pair.
; Read the address/code into registers before selecting the bank: the ncc
; interpreter's own globals live in bank 0.
LD r9,r0,#R_T0
CALL @ni_pop
ADD r8,r1,r0
CALL @ni_pop
ADD r7,r1,r0
ADD r1,r8,r0
CALL @ni_far_enter
MOVI r2,8
CMP r9,r2
JMP[EQ] @nfl8
ADD r1,r7,r0
ADD r2,r9,r0
CALL @ni_loadv
ADD r10,r1,r0
CALL @ni_far_leave
ADD r1,r10,r0
CALL @ni_push
JMP @nil_again
nfl8:
ADD r1,r7,r0
MOVI r2,#SZ_32
CALL @ni_loadv
ADD r10,r1,r0
ADDI r1,r7,4
MOVI r2,#SZ_32
CALL @ni_loadv
ADD r11,r1,r0
CALL @ni_far_leave
ADD r1,r10,r0
CALL @ni_push
ADD r1,r11,r0
CALL @ni_push
JMP @nil_again


nil_farstore:
; operand: low byte = store code (8 = low-first pair), bit 0x100 = keep.
; Stack [addr_low, addr_high, value_low(, value_high)].
LD r1,r0,#R_T0
ADD r9,r1,r0
MOVI r2,8
BOOL.8 r3,r1,r2
CMP r3,r0
JMP[EQ] @nfs_scalar
; pair value
CALL @ni_pop
ADD r11,r1,r0
CALL @ni_pop
ADD r10,r1,r0
CALL @ni_pop
ADD r8,r1,r0
CALL @ni_pop
ADD r7,r1,r0
ADD r1,r8,r0
CALL @ni_far_enter
ADD r1,r7,r0
ADD r2,r10,r0
MOVI r3,#SZ_32
CALL @ni_storev
ADDI r1,r7,4
ADD r2,r11,r0
MOVI r3,#SZ_32
CALL @ni_storev
CALL @ni_far_leave
LA r2,0x100
BOOL.8 r1,r9,r2
CMP r1,r0
JMP[EQ] @nil_again
ADD r1,r10,r0
CALL @ni_push
ADD r1,r11,r0
CALL @ni_push
JMP @nil_again
nfs_scalar:
CALL @ni_pop
ADD r10,r1,r0
CALL @ni_pop
ADD r8,r1,r0
CALL @ni_pop
ADD r7,r1,r0
ADD r1,r8,r0
CALL @ni_far_enter
ADD r1,r7,r0
ADD r2,r10,r0
MOVI r4,0xFF
BOOL.8 r3,r9,r4
CALL @ni_storev
CALL @ni_far_leave
LA r2,0x100
BOOL.8 r1,r9,r2
CMP r1,r0
JMP[EQ] @nil_again
ADD r1,r10,r0
CALL @ni_push
JMP @nil_again


nil_words:
LD r1,r0,#R_T0
ST r1,r0,#W_CALLWORDS
JMP @nil_again
nil_llf2i:
LD r1,r0,#R_T0
ST r1,r0,#W_LLS
CALL @ll_from_f
JMP @nil_again
nil_lli2f:
CALL @ll_to_f
JMP @nil_again
nil_llbool:
CALL @ll_bool
JMP @nil_again
nil_llneg:
CALL @ll_neg
JMP @nil_again

nil_llext:
LD r1,r0,#R_T0
CALL @ll_ext
JMP @nil_again
nil_lltrunc:
LD r1,r0,#R_T0
CALL @ll_trunc
JMP @nil_again
nil_llop:
LD r1,r0,#R_T0
CALL @ll_op
JMP @nil_again
nil_llload:
CALL @ll_load
JMP @nil_again
nil_llstore:
LD r1,r0,#R_T0
CALL @ll_store
JMP @nil_again

nil_calli:
LD r1,r0,#R_T0
SHL r1,r1,16
ST r1,r0,#R_T2
CALL @ni_pop
LD r2,r0,#R_T2
BOOL.14 r1,r1,r2
ST r1,r0,#R_T0
CALL @ni_call
JMP @nil_again

; I_CALLB: fp value is below the arguments on the eval stack
nil_callb:
LD r1,r0,#R_T0
ST r1,r0,#R_T2
MOVI r5,0
nilcb_pop:
LD r1,r0,#R_T2
CMP r5,r1
JMP[GE] @nilcb_fp
CALL @ni_pop
LA r2,#CALB_SCRATCH
SHL r3,r5,2
ADD r2,r2,r3
ST r1,r2,0
ADD r5,r5,r13
JMP @nilcb_pop
nilcb_fp:
CALL @ni_pop
ST r1,r0,#R_T0
LD r5,r0,#R_T2
nilcb_push:
CMP r5,r0
JMP[EQ] @nilcb_call
SUB r5,r5,r13
LA r2,#CALB_SCRATCH
SHL r3,r5,2
ADD r2,r2,r3
LD r1,r2,0
CALL @ni_push
JMP @nilcb_push
nilcb_call:
LD r1,r0,#R_T2
SHL r1,r1,16
LD r2,r0,#R_T0
BOOL.14 r1,r1,r2
ST r1,r0,#R_T0
CALL @ni_call
JMP @nil_again

; I_VCALL: virtual method call.  Operand packs
;   (vptr_off << 16) | (argwords << 8) | slot.
; Stack layout is the normal method-call frame [this_lo,this_hi,args...].
; Loads the object's vtable id from [this+0], reads the method symbol from
; NCC_VDISP[id*128+slot], then dispatches with ni_call.
nil_vcall:
LD r1,r0,#R_T0
MOVI r2,255
BOOL.8 r3,r1,r2
ST r3,r0,#W_VC_SLOT
SHR r3,r1,8
BOOL.8 r3,r3,r2
ST r3,r0,#W_VC_WORDS
SHR r3,r1,16
ST r3,r0,#W_VC_VOFF
ST r0,r0,#W_VC_I
nvc_pop_l:
LD r1,r0,#W_VC_I
LD r2,r0,#W_VC_WORDS
CMP r1,r2
JMP[GE] @nvc_lookup
CALL @ni_pop
LA r2,#CALB_SCRATCH
LD r3,r0,#W_VC_I
SHL r3,r3,2
ADD r2,r2,r3
ST r1,r2,0
LD r1,r0,#W_VC_I
ADD r1,r1,r13
ST r1,r0,#W_VC_I
JMP @nvc_pop_l
nvc_lookup:
; hidden this pointer low word is the last popped word
LD r1,r0,#W_VC_WORDS
ADDI r1,r1,-1
SHL r1,r1,2
LA r2,#CALB_SCRATCH
ADD r2,r2,r1
LD r3,r2,0
LD r2,r0,#W_VC_VOFF
ADD r1,r3,r2
MOVI r2,#SZ_32
CALL @ni_loadv
; r1 = vtable id stored in object
SHL r2,r1,7
LD r3,r0,#W_VC_SLOT
ADD r2,r2,r3
LA r3,#NCC_VDISP
ADD r2,r2,r3
LD r1,r2,0
ST r1,r0,#W_VC_SYM
; restore argument words in original order for ni_call
LD r1,r0,#W_VC_WORDS
SUB r1,r1,r13
ST r1,r0,#W_VC_I
nvc_push_l:
LD r1,r0,#W_VC_I
CMPS r1,r0
JMP[LT] @nvc_call
LA r2,#CALB_SCRATCH
SHL r3,r1,2
ADD r2,r2,r3
LD r1,r2,0
CALL @ni_push
LD r1,r0,#W_VC_I
SUB r1,r1,r13
ST r1,r0,#W_VC_I
JMP @nvc_push_l
nvc_call:
LD r1,r0,#W_VC_WORDS
SHL r1,r1,16
LD r2,r0,#W_VC_SYM
BOOL.14 r1,r1,r2
ST r1,r0,#R_T0
CALL @ni_call
JMP @nil_again

; I_MCALL: member-function-pointer call with virtual dispatch.
; Operand packs (vptr_off << 16) | (argwords << 8); argwords includes the
; hidden this pair.  Stack layout is [method_sym, this_lo, this_hi, args...].
; If the method symbol is virtual, look up SY_AUX slot in the receiver's
; vtable row; otherwise call the method symbol directly.
nil_mcall:
LD r1,r0,#R_T0
MOVI r2,255
SHR r3,r1,8
BOOL.8 r3,r3,r2
ST r3,r0,#W_VC_WORDS
SHR r3,r1,16
ST r3,r0,#W_VC_VOFF
ST r0,r0,#W_VC_I
nmc_pop_l:
LD r1,r0,#W_VC_I
LD r2,r0,#W_VC_WORDS
CMP r1,r2
JMP[GE] @nmc_fp
CALL @ni_pop
LA r2,#CALB_SCRATCH
LD r3,r0,#W_VC_I
SHL r3,r3,2
ADD r2,r2,r3
ST r1,r2,0
LD r1,r0,#W_VC_I
ADD r1,r1,r13
ST r1,r0,#W_VC_I
JMP @nmc_pop_l
nmc_fp:
CALL @ni_pop
ST r1,r0,#W_VC_SYM
CALL @sym_entry
LD r2,r1,#SY_USED
LA r3,0x20000000
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @nmc_restore
; virtual method: resolve slot from the method symbol
LD r1,r0,#W_VC_SYM
CALL @sym_entry
LD r1,r1,#SY_AUX
ST r1,r0,#W_VC_SLOT
; hidden this pointer low word is the last popped word
LD r1,r0,#W_VC_WORDS
ADDI r1,r1,-1
SHL r1,r1,2
LA r2,#CALB_SCRATCH
ADD r2,r2,r1
LD r3,r2,0
LD r2,r0,#W_VC_VOFF
ADD r1,r3,r2
MOVI r2,#SZ_32
CALL @ni_loadv
; r1 = vtable id stored in object
SHL r2,r1,7
LD r3,r0,#W_VC_SLOT
ADD r2,r2,r3
LA r3,#NCC_VDISP
ADD r2,r2,r3
LD r1,r2,0
ST r1,r0,#W_VC_SYM
nmc_restore:
LD r1,r0,#W_VC_WORDS
SUB r1,r1,r13
ST r1,r0,#W_VC_I
nmc_push_l:
LD r1,r0,#W_VC_I
CMPS r1,r0
JMP[LT] @nmc_call
LA r2,#CALB_SCRATCH
SHL r3,r1,2
ADD r2,r2,r3
LD r1,r2,0
CALL @ni_push
LD r1,r0,#W_VC_I
SUB r1,r1,r13
ST r1,r0,#W_VC_I
JMP @nmc_push_l
nmc_call:
LD r1,r0,#W_VC_WORDS
SHL r1,r1,16
LD r2,r0,#W_VC_SYM
BOOL.14 r1,r1,r2
ST r1,r0,#R_T0
CALL @ni_call
JMP @nil_again

; I_DYNCAST: dynamic_cast pointer runtime hierarchy check.
; Operand packs (source_vptr_off << 16) | target_vtable_id.
; Stack has one pointer pair; result is the same pair on success or null.
nil_dyncast:
LD r1,r0,#R_T0
; high operand bit selects reference mode (fatal on failure)
LA r2,0x80000000
BOOL.8 r3,r1,r2
ST r3,r0,#W_DC_REF
MOVI r2,0xFFFF
BOOL.8 r3,r1,r2
ST r3,r0,#W_DC_TGT
SHR r3,r1,16
LA r4,0x7FFF
BOOL.8 r3,r3,r4
ST r3,r0,#W_DC_VOFF
CALL @ni_pop
ST r1,r0,#W_DC_HI
CALL @ni_pop
ST r1,r0,#W_DC_LO
CMP r1,r0
JMP[EQ] @ndc_fail
; load dynamic vtable id from the source object
LD r3,r0,#W_DC_LO
LD r2,r0,#W_DC_VOFF
ADD r1,r3,r2
MOVI r2,#SZ_32
CALL @ni_loadv
ST r1,r0,#W_DC_CUR
ndc_loop:
LD r1,r0,#W_DC_CUR
LD r2,r0,#W_DC_TGT
CMP r1,r2
JMP[EQ] @ndc_ok
CMPS r1,r0
JMP[LT] @ndc_fail
MOVI r2,128
CMP r1,r2
JMP[GE] @ndc_fail
; follow parent polymorphic base vtable id in NCC_VCLS entry field 5
LD r1,r0,#W_DC_CUR
SHL r2,r1,3
LA r3,#NCC_VCLS
ADD r2,r2,r3
LD r2,r2,5
CMPS r2,r0
JMP[LT] @ndc_fail
ST r2,r0,#W_DC_CUR
JMP @ndc_loop
ndc_ok:
LD r1,r0,#W_DC_LO
CALL @ni_push
LD r1,r0,#W_DC_HI
CALL @ni_push
JMP @nil_again
ndc_fail:
LD r1,r0,#W_DC_REF
CMP r1,r0
JMP[NE] @ndc_badref
MOVI r1,0
CALL @ni_push
MOVI r1,0
CALL @ni_push
JMP @nil_again
ndc_badref:
MOVI r1,96
CALL @ncc_err

; I_TYPEID: dynamic typeid for polymorphic class lvalues.  Operand is the
; source class vptr offset; stack holds the object address pair.  Replaces it
; with the dynamic class type id from NCC_VCLS[vtbl_id].field0.
nil_typeid:
LD r1,r0,#R_T0
ST r1,r0,#W_TI_VOFF
CALL @ni_pop
CALL @ni_pop
LD r2,r0,#W_TI_VOFF
ADD r1,r1,r2
MOVI r2,#SZ_32
CALL @ni_loadv
SHL r2,r1,3
LA r3,#NCC_VCLS
ADD r2,r2,r3
LD r1,r2,0
CALL @ni_push
JMP @nil_again
nil_vaarg:
LD r1,r0,#R_T0
ST r1,r0,#W_TY_TMP
CALL @ni_pop
ST r1,r0,#R_T2
MOVI r2,#SZ_32
CALL @ni_loadv
ST r1,r0,#R_T0
LD r2,r0,#W_TY_TMP
MOVI r3,8
CMP r2,r3
JMP[NE] @nva_one
LD r1,r0,#R_T0
MOVI r2,#SZ_32
CALL @ni_loadv
ST r1,r0,#W_LLD0
LD r1,r0,#R_T0
ADDI r1,r1,4
MOVI r2,#SZ_32
CALL @ni_loadv
ST r1,r0,#W_LLD1
LD r1,r0,#W_LLD0
CALL @ni_push
LD r1,r0,#W_LLD1
CALL @ni_push
LD r1,r0,#R_T0
ADDI r2,r1,8
JMP @nva_adv
nva_one:
LD r1,r0,#R_T0
MOVI r2,#SZ_32
CALL @ni_loadv
CALL @ni_push
LD r1,r0,#R_T0
ADDI r2,r1,4
nva_adv:
LD r1,r0,#R_T2
MOVI r3,#SZ_32
CALL @ni_storev
JMP @nil_again
nil_retstruct:
CALL @ni_pop
ST r1,r0,#R_T2
LD r1,r0,#R_T0
ST r1,r0,#R_T0
CALL @ni_malloc
ST r1,r0,#R_T1
LD r2,r0,#R_T2
LD r3,r0,#R_T0
CALL @ni_memcpy_raw
LD r1,r0,#R_T1
CALL @ni_push
CALL @ni_ret
JMP @nil_again
nil_halt:
SUB r14,r14,r13
LD r15,r14,0
RET
nil_push:
LD r1,r0,#R_T0
CALL @ni_push
JMP @nil_again
nil_pop:
CALL @ni_pop
JMP @nil_again
nil_dup:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_push
LD r1,r0,#R_T1
CALL @ni_push
JMP @nil_again
nil_swap:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
ST r1,r0,#R_T2
LD r1,r0,#R_T1
CALL @ni_push
LD r1,r0,#R_T2
CALL @ni_push
JMP @nil_again
nil_gaddr:
LD r1,r0,#R_T0
CALL @ni_push
JMP @nil_again
nil_laddr:
LD r1,r0,#R_FP
LD r2,r0,#R_T0
ADD r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_load:
CALL @ni_pop
LD r2,r0,#R_T0
CALL @ni_loadv
CALL @ni_push
JMP @nil_again
nil_store:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
LD r3,r0,#R_T0
CALL @ni_storev
JMP @nil_again
nil_storek:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
LD r3,r0,#R_T0
CALL @ni_storev
LD r1,r0,#R_T1
CALL @ni_push
JMP @nil_again
nil_bitstore:
CALL @ni_pop
ST r1,r0,#W_BF_VAL
CALL @ni_pop
ST r1,r0,#W_BF_ADDR
LD r2,r0,#R_T0
MOVI r3,255
BOOL.8 r2,r2,r3
ST r2,r0,#W_BF_OFF
LD r2,r0,#R_T0
SHR r2,r2,8
MOVI r3,255
BOOL.8 r2,r2,r3
ST r2,r0,#W_BF_BITS
MOVI r1,1
LD r2,r0,#W_BF_BITS
CALL @ni_shl
ADDI r1,r1,-1
ST r1,r0,#W_BF_MASK
LD r1,r0,#W_BF_VAL
LD r2,r0,#W_BF_MASK
BOOL.8 r1,r1,r2
LD r2,r0,#W_BF_OFF
CALL @ni_shl
ST r1,r0,#W_BF_FIELD
LD r1,r0,#W_BF_MASK
LD r2,r0,#W_BF_OFF
CALL @ni_shl
ST r1,r0,#W_BF_MASK
SUB r2,r0,r1
ADDI r2,r2,-1
LD r1,r0,#W_BF_ADDR
MOVI r3,#SZ_32
CALL @ni_loadv
BOOL.8 r1,r1,r2
LD r2,r0,#W_BF_FIELD
BOOL.14 r1,r1,r2
ST r1,r0,#W_BF_UNIT
LD r1,r0,#W_BF_ADDR
LD r2,r0,#W_BF_UNIT
MOVI r3,#SZ_32
CALL @ni_storev
JMP @nil_again
nil_add:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
ADD r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_sub:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
SUB r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_mul:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
MUL r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_div:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
DIV r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_mod:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
MOD r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_divu:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
DIVU r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_modu:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
MODU r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_neg:
CALL @ni_pop
SUB r1,r0,r1
CALL @ni_push
JMP @nil_again
nil_and:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
BOOL.8 r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_or:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
BOOL.14 r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_xor:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
BOOL.6 r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_not:
CALL @ni_pop
MOVI r2,0
BOOL.3 r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_shl:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CALL @ni_shl
CALL @ni_push
JMP @nil_again
nil_shr:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CALL @ni_sar
CALL @ni_push
JMP @nil_again
nil_shru:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CALL @ni_shru
CALL @ni_push
JMP @nil_again
nil_eq:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMP r1,r2
MOVI r3,0
MOVI[EQ] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_ne:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMP r1,r2
MOVI r3,0
MOVI[NE] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_lt:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMPS r1,r2
MOVI r3,0
MOVI[LT] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_gt:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMPS r1,r2
MOVI r3,0
MOVI[GT] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_le:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMPS r1,r2
MOVI r3,0
MOVI[LE] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_ge:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMPS r1,r2
MOVI r3,0
MOVI[GE] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_ltu:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMP r1,r2
MOVI r3,0
MOVI[LT] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_gtu:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMP r1,r2
MOVI r3,0
MOVI[GT] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_leu:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMP r1,r2
MOVI r3,0
MOVI[LE] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_geu:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
CMP r1,r2
MOVI r3,0
MOVI[GE] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_lnot:
CALL @ni_pop
CMP r1,r0
MOVI r2,0
MOVI[EQ] r2,1
ADD r1,r2,r0
CALL @ni_push
JMP @nil_again
nil_jmp:
LD r1,r0,#R_T0
ST r1,r0,#R_IP
JMP @nil_again
nil_jz:
CALL @ni_pop
CMP r1,r0
JMP[NE] @nil_again
LD r1,r0,#R_T0
ST r1,r0,#R_IP
JMP @nil_again
nil_jnz:
CALL @ni_pop
CMP r1,r0
JMP[EQ] @nil_again
LD r1,r0,#R_T0
ST r1,r0,#R_IP
JMP @nil_again
nil_call:
CALL @ni_call
JMP @nil_again
nil_ret:
CALL @ni_ret
LD r2,r0,#W_IRYSTOP
CMP r2,r0
JMP[EQ] @nil_again
LD r3,r0,#R_FP
CMP r3,r2
JMP[NE] @nil_again
ST r0,r0,#W_IRYSTOP
JMP @nil_halt
nil_cast:
CALL @ni_pop
LD r2,r0,#R_T0
MOVI r3,#SZ_8S
CMP r2,r3
JMP[EQ] @nilc_8s
MOVI r3,#SZ_8U
CMP r2,r3
JMP[EQ] @nilc_8u
MOVI r3,#SZ_16S
CMP r2,r3
JMP[EQ] @nilc_16s
MOVI r3,#SZ_16U
CMP r2,r3
JMP[EQ] @nilc_16u
MOVI r3,5
CMP r2,r3
JMP[EQ] @nilc_itof
MOVI r3,6
CMP r2,r3
JMP[EQ] @nilc_ftoi
JMP @nilc_push
nilc_8s:
SHL r1,r1,24
SAR r1,r1,24
JMP @nilc_push
nilc_8u:
MOVI r2,255
BOOL.8 r1,r1,r2
JMP @nilc_push
nilc_16s:
SHL r1,r1,16
SAR r1,r1,16
JMP @nilc_push
nilc_16u:
MOVI r2,0xFFFF
BOOL.8 r1,r1,r2
JMP @nilc_push
nilc_itof:
CVTIF r1,r1
JMP @nilc_push
nilc_ftoi:
CVTFI r1,r1
nilc_push:
CALL @ni_push
JMP @nil_again
nil_memset:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
ST r1,r0,#R_T2
CALL @ni_pop
LD r2,r0,#R_T2
LD r3,r0,#R_T1
nilms_l:
CMP r3,r0
JMP[EQ] @nil_again
STB r2,r1,0
ADD r1,r1,r13
SUB r3,r3,r13
JMP @nilms_l
nil_memcpy:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
ST r1,r0,#R_T2
CALL @ni_pop
LD r2,r0,#R_T2
LD r3,r0,#R_T1
nilmc_l:
CMP r3,r0
JMP[EQ] @nil_again
LDB r4,r2,0
STB r4,r1,0
ADD r1,r1,r13
ADD r2,r2,r13
SUB r3,r3,r13
JMP @nilmc_l
nil_fadd:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FADD r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_fsub:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FSUB r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_fmul:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FMUL r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_fdiv:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FDIV r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_fneg:
CALL @ni_pop
LA r2,0x80000000
BOOL.6 r1,r1,r2
CALL @ni_push
JMP @nil_again
nil_flt:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FCMP r1,r2
MOVI r3,0
MOVI[LT] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_fgt:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FCMP r1,r2
MOVI r3,0
MOVI[GT] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_fle:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FCMP r1,r2
MOVI r3,0
MOVI[LE] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_fge:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FCMP r1,r2
MOVI r3,0
MOVI[GE] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_feq:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FCMP r1,r2
MOVI r3,0
MOVI[EQ] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again
nil_fne:
CALL @ni_pop
ST r1,r0,#R_T1
CALL @ni_pop
LD r2,r0,#R_T1
FCMP r1,r2
MOVI r3,0
MOVI[NE] r3,1
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again

; ---- ABI64 phase 6: binary64 double runtime -------------------------
; Memory order is low at offset 0, high at offset 4.  Eval-stack order
; remains hi below lo.  Conversion ops take a depth operand; depth 0 is
; the top word of the source value (lo for a double, hi for an LL pair).
nil_dload:
CALL @ni_pop
ST r1,r0,#W_DB0
LD r1,r0,#W_DB0
ADDI r1,r1,4
MOVI r2,#SZ_32
CALL @ni_loadv
ST r1,r0,#W_DB1
LD r1,r0,#W_DB0
MOVI r2,#SZ_32
CALL @ni_loadv
ST r1,r0,#W_DB2
LD r1,r0,#W_DB1
CALL @ni_push
LD r1,r0,#W_DB2
CALL @ni_push
JMP @nil_again

nil_dstore:
LD r1,r0,#R_SP
ADDI r1,r1,-3
LD r2,r1,0
LD r3,r1,1
LD r4,r1,2
ST r2,r0,#W_DB0
ST r3,r0,#W_DB1
ST r4,r0,#W_DB2
LD r1,r0,#W_DB0
LD r2,r0,#W_DB2
MOVI r3,#SZ_32
CALL @ni_storev
LD r1,r0,#W_DB0
ADDI r1,r1,4
LD r2,r0,#W_DB1
MOVI r3,#SZ_32
CALL @ni_storev
LD r5,r0,#R_SP
ADDI r5,r5,-3
ST r5,r0,#R_SP
LD r6,r0,#R_T0
CMP r6,r0
JMP[EQ] @nids_d
LD r1,r0,#W_DB1
CALL @ni_push
LD r1,r0,#W_DB2
CALL @ni_push
nids_d:
JMP @nil_again

nil_dneg:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
LA r2,0x80000000
BOOL.6 r1,r1,r2
ST r1,r0,#W_DB1
LD r1,r0,#W_DB1
CALL @ni_push
LD r1,r0,#W_DB0
CALL @ni_push
JMP @nil_again

; collapse a double pair at depth R_T0 to one i32 word
nil_dbool:
LD r1,r0,#R_SP
LD r2,r0,#R_T0
SUB r1,r1,r2
ADDI r1,r1,-1
ST r1,r0,#W_DB0
LD r2,r1,0
ADDI r1,r1,-1
LD r3,r1,0
LA r4,0x7FFFFFFF
BOOL.8 r3,r3,r4
BOOL.14 r2,r2,r3
MOVI r3,0
MOVI[NE] r3,1
JMP @nil_dcollapse_v
nil_d2f:
LD r1,r0,#R_SP
LD r2,r0,#R_T0
SUB r1,r1,r2
ADDI r1,r1,-1
ST r1,r0,#W_DB0
LD r1,r1,0
LD r2,r0,#W_DB0
ADDI r2,r2,-1
LD r2,r2,0
CALL @f64_d2f
ADD r2,r1,r0
JMP @nil_dcollapse_v
nil_d2i:
LD r1,r0,#R_SP
LD r2,r0,#R_T0
SUB r1,r1,r2
ADDI r1,r1,-1
ST r1,r0,#W_DB0
LD r1,r1,0
LD r2,r0,#W_DB0
ADDI r2,r2,-1
LD r2,r2,0
CALL @f64_d2i
ADD r2,r1,r0
JMP @nil_dcollapse_v

nil_dcollapse_v:
; r2=result, W_DB0=low word p
LD r1,r0,#W_DB0
ADDI r1,r1,-1
ST r2,r1,0
LD r4,r0,#R_SP
LD r5,r0,#W_DB0
ADDI r5,r5,1
nid_dc_l:
CMP r5,r4
JMP[GE] @nid_dc_d
LD r6,r5,0
ADDI r7,r5,-1
ST r6,r7,0
ADD r5,r5,r13
JMP @nid_dc_l
nid_dc_d:
LD r1,r0,#R_SP
SUB r1,r1,r13
ST r1,r0,#R_SP
JMP @nil_again

nil_d2ll:
LD r1,r0,#R_SP
LD r2,r0,#R_T0
SUB r1,r1,r2
ADDI r1,r1,-1
ST r1,r0,#W_DB0
LD r1,r1,0
LD r2,r0,#W_DB0
ADDI r2,r2,-1
LD r2,r2,0
CALL @f64_d2ll
LD r3,r0,#W_DB0
ADDI r3,r3,-1
ST r1,r3,0
ADDI r3,r3,1
ST r2,r3,0
JMP @nil_again

nil_f2d:
LD r2,r0,#R_SP
LD r3,r0,#R_T0
SUB r2,r2,r3
ADDI r2,r2,-1
ST r2,r0,#W_DB0
LD r1,r2,0
CALL @f64_f2d
JMP @nil_b64_expand
nil_i2d:
LD r2,r0,#R_SP
LD r3,r0,#R_T0
SUB r2,r2,r3
ADDI r2,r2,-1
ST r2,r0,#W_DB0
LD r1,r2,0
CALL @f64_i2d
nil_b64_expand:
ST r1,r0,#W_DB2
ST r2,r0,#W_DB1
LD r3,r0,#R_SP
SUB r3,r3,r13
nid_i2d_l:
LD r4,r0,#W_DB0
ADDI r4,r4,1
CMP r3,r4
JMP[LT] @nid_i2d_d
LD r5,r3,0
ADDI r6,r3,1
ST r5,r6,0
SUB r3,r3,r13
JMP @nid_i2d_l
nid_i2d_d:
LD r4,r0,#W_DB0
LD r5,r0,#W_DB1
ST r5,r4,0
ADDI r4,r4,1
LD r5,r0,#W_DB2
ST r5,r4,0
LD r1,r0,#R_SP
ADD r1,r1,r13
ST r1,r0,#R_SP
JMP @nil_again

nil_ll2d:
LD r1,r0,#R_SP
LD r2,r0,#R_T0
SUB r1,r1,r2
ADDI r1,r1,-1
ST r1,r0,#W_DB0
ADDI r1,r1,-1
LD r2,r1,0
ST r2,r0,#W_LLD0
LD r1,r0,#W_DB0
LD r2,r1,0
ST r2,r0,#W_LLD1
LD r1,r0,#W_LLD0
LD r2,r0,#W_LLD1
CALL @f64_ll2d
LD r3,r0,#W_DB0
ADDI r3,r3,-1
ST r2,r3,0
ADDI r3,r3,1
ST r1,r3,0
JMP @nil_again

nil_dadd:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_add
JMP @nil_dbin_push
nil_dsub:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_sub
JMP @nil_dbin_push
nil_dmul:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_mul
JMP @nil_dbin_push
nil_ddiv:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_div
nil_dbin_push:
ST r2,r0,#W_DB0
CALL @ni_push
LD r1,r0,#W_DB0
CALL @ni_push
JMP @nil_again

nil_dlt:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_lt
ADD r3,r1,r0
JMP @nil_dcmp_push
nil_dgt:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_gt
ADD r3,r1,r0
JMP @nil_dcmp_push
nil_dle:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_le
ADD r3,r1,r0
JMP @nil_dcmp_push
nil_dge:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_ge
ADD r3,r1,r0
JMP @nil_dcmp_push
nil_deq:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_eq
ADD r3,r1,r0
JMP @nil_dcmp_push
nil_dne:
CALL @ni_pop
ST r1,r0,#W_DB0
CALL @ni_pop
ST r1,r0,#W_DB1
CALL @ni_pop
ST r1,r0,#W_DB2
CALL @ni_pop
LD r2,r0,#W_DB2
LD r3,r0,#W_DB1
LD r4,r0,#W_DB0
CALL @nix_b64_ne
ADD r3,r1,r0
nil_dcmp_push:
ADD r1,r3,r0
CALL @ni_push
JMP @nil_again

nil_bad:
MOVI r1,46
JMP @ncc_err
