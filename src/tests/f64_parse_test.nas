; f64_parse_test.nas - binary64 decimal parsing gate (ABI64 phase 6g).
.org 0
JMP @main
.include "../lib/f64.nas"
.include "../lib/f64_parse.nas"
.equ F64P 0xF0800
.equ F64N 0xF0801
.equ F64BUF 0xF0802
main:
MOVI r13,1
LA r1,@parse_tab
ST r1,r0,#F64P
MOVI r1,36
ST r1,r0,#F64N
parse_l:
LD r1,r0,#F64P
LD r1,r1,0
LA r2,0x100000
ST r2,r0,#F64BUF
CALL @mkstr
LD r1,r0,#F64BUF
CALL @f64_strtod
LD r3,r0,#F64P
LD r4,r3,1
LD r5,r3,2
CMP r1,r4
JMP[NE] @fail
CMP r2,r5
JMP[NE] @fail
LD r3,r0,#F64P
ADDI r3,r3,3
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
MOVI r2,36
SUB r1,r2,r1
ADDI r1,r1,48
PUTC r1
MOVI r1,10
PUTC r1
HALT

; mkstr: r1=word address of a packed .str, r2=byte destination
; stops after copying a NUL; returns r1=destination start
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
.str "0"
str1:
.str "-0"
str2:
.str "1"
str3:
.str "-1"
str4:
.str "0.1"
str5:
.str "1.5"
str6:
.str "-2.5"
str7:
.str "3.141592653589793"
str8:
.str "1e308"
str9:
.str "1e-308"
str10:
.str "2.2250738585072014e-308"
str11:
.str "5e-324"
str12:
.str "1.7976931348623157e308"
str13:
.str "0.30000000000000004"
str14:
.str "123456789012345678901234567890"
str15:
.str "1.0000000000000002"
str16:
.str "9007199254740993"
str17:
.str "4.9406564584124654e-324"
str18:
.str "1e-400"
str19:
.str "1e400"
str20:
.str "1.2345678901234567e-100"
str21:
.str "6.02214076e23"
str22:
.str "2.718281828459045"
str23:
.str "   -12.5xyz"
str24:
.str "+7.25e-2tail"
str25:
.str "000.000123"
str26:
.str "1."
str27:
.str "0.5e1"
str28:
.str "2.2250738585072011e-308"
str29:
.str "1.00000000000000011102230246251565404236316680908203125"
str30:
.str "18446744073709551615"
str31:
.str "18446744073709551616"
str32:
.str "0.000000000000000000000000000000000000000000001"
str33:
.str "1.9156918820264798e-56"
str34:
.str "4.4501477170144023e-308"
str35:
.str "9.999999999999999e22"

parse_tab:
.word @str0,0x00000000,0x00000000
.word @str1,0x00000000,0x80000000
.word @str2,0x00000000,0x3FF00000
.word @str3,0x00000000,0xBFF00000
.word @str4,0x9999999A,0x3FB99999
.word @str5,0x00000000,0x3FF80000
.word @str6,0x00000000,0xC0040000
.word @str7,0x54442D18,0x400921FB
.word @str8,0x85EBC8A0,0x7FE1CCF3
.word @str9,0x7819E8D2,0x000730D6
.word @str10,0x00000000,0x00100000
.word @str11,0x00000001,0x00000000
.word @str12,0xFFFFFFFF,0x7FEFFFFF
.word @str13,0x33333334,0x3FD33333
.word @str14,0xFF6C373E,0x45F8EE90
.word @str15,0x00000001,0x3FF00000
.word @str16,0x00000000,0x43400000
.word @str17,0x00000001,0x00000000
.word @str18,0x00000000,0x00000000
.word @str19,0x00000000,0x7FF00000
.word @str20,0xE620C5D2,0x2B31482F
.word @str21,0xCA57C517,0x44DFE185
.word @str22,0x8B145769,0x4005BF0A
.word @str23,0x00000000,0xC0290000
.word @str24,0x28F5C28F,0x3FB28F5C
.word @str25,0xF46ED246,0x3F201F31
.word @str26,0x00000000,0x3FF00000
.word @str27,0x00000000,0x40140000
.word @str28,0xFFFFFFFF,0x000FFFFF
.word @str29,0x00000000,0x3FF00000
.word @str30,0x00000000,0x43F00000
.word @str31,0x00000000,0x43F00000
.word @str32,0xAD376AB9,0x3696D601
.word @str33,0xD391517E,0x345E0FFE
.word @str34,0xFFFFFFFF,0x001FFFFF
.word @str35,0xC7E14AF6,0x44B52D02
