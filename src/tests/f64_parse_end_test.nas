; f64_parse_end_test.nas - strtod end-pointer vectors.
.org 0
JMP @main
.include "../lib/f64.nas"
.include "../lib/f64_parse.nas"
.equ F64P 0xF0800
.equ F64N 0xF0801
.equ F64BUF 0xF0802
.equ F64E 0xF0803
main:
MOVI r13,1
LA r1,@parse_tab
ST r1,r0,#F64P
MOVI r1,21
ST r1,r0,#F64N
parse_l:
LD r1,r0,#F64P
LD r1,r1,0
LA r2,0x100000
ST r2,r0,#F64BUF
CALL @mkstr
LD r1,r0,#F64BUF
CALL @f64_strtod
ST r3,r0,#F64E
LD r3,r0,#F64P
LD r4,r3,1
LD r5,r3,2
CMP r1,r4
JMP[NE] @fail
CMP r2,r5
JMP[NE] @fail
LD r3,r0,#F64P
LD r3,r3,3
LD r4,r0,#F64E
LA r5,0x100000
SUB r4,r4,r5
CMP r4,r3
JMP[NE] @fail
LD r3,r0,#F64P
ADDI r3,r3,4
ST r3,r0,#F64P
LD r1,r0,#F64N
SUB r1,r1,r13
ST r1,r0,#F64N
CMP r1,r0
JMP[NE] @parse_l
MOVI r1,80
PUTC r1
MOVI r1,65
PUTC r1
MOVI r1,83
PUTC r1
MOVI r1,83
PUTC r1
MOVI r1,10
PUTC r1
HALT
fail:
MOVI r1,70
PUTC r1
MOVI r1,58
PUTC r1
LD r1,r0,#F64N
ADDI r1,r1,48
PUTC r1
MOVI r1,10
PUTC r1
HALT

mkstr:
LD r3,r1,0
MOVI r4,4
mks_b:
STB r3,r2,0
MOVI r6,255
BOOL.8 r5,r3,r6
CMP r5,r0
JMP[EQ] @mks_done
SHR r3,r3,8
ADD r2,r2,r13
SUB r4,r4,r13
CMP r4,r0
JMP[NE] @mks_b
ADD r1,r1,r13
JMP @mkstr
mks_done:
RET

str0:
.str " -12.5xyz"
str1:
.str "1e"
str2:
.str "1e+"
str3:
.str "1e+x"
str4:
.str "abc"
str5:
.str "1.2e+3x"
str6:
.str ".5"
str7:
.str "1."
str8:
.str "1..2"
str9:
.str "+0.0"
str10:
.str "-0"
str11:
.str "7.25e-2tail"
str12:
.str "inf"
str13:
.str "-inf"
str14:
.str "infinity"
str15:
.str "INF"
str16:
.str "infinite"
str17:
.str "nan"
str18:
.str "-nan"
str19:
.str "nan(123)"
str20:
.str "nanx"

parse_tab:
.word @str0,0x00000000,0xC0290000,6
.word @str1,0x00000000,0x3FF00000,1
.word @str2,0x00000000,0x3FF00000,1
.word @str3,0x00000000,0x3FF00000,1
.word @str4,0x00000000,0x00000000,0
.word @str5,0x00000000,0x4092C000,6
.word @str6,0x00000000,0x3FE00000,2
.word @str7,0x00000000,0x3FF00000,2
.word @str8,0x00000000,0x3FF00000,2
.word @str9,0x00000000,0x00000000,4
.word @str10,0x00000000,0x80000000,2
.word @str11,0x28F5C28F,0x3FB28F5C,7
.word @str12,0x00000000,0x7FF00000,3
.word @str13,0x00000000,0xFFF00000,4
.word @str14,0x00000000,0x7FF00000,8
.word @str15,0x00000000,0x7FF00000,3
.word @str16,0x00000000,0x7FF00000,3
.word @str17,0x00000000,0x7FF80000,3
.word @str18,0x00000000,0xFFF80000,4
.word @str19,0x00000000,0x7FF80000,8
.word @str20,0x00000000,0x7FF80000,3
