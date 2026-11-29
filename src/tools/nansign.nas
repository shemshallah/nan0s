; nansign.nas - raw-NaN manifest signer (stage 1: hash all three regions).
.org 0
JMP @main
.equ P_DATA 0x1F0
.equ P_COUNT 0x1F2
.equ P_LBA0 0x1F3
.equ P_LBA1 0x1F4
.equ P_LBA2 0x1F5
.equ P_DRIVE 0x1F6
.equ P_CMD 0x1F7
.equ P_STAT 0x1F7
.equ S_DATA 0x170
.equ S_COUNT 0x172
.equ S_LBA0 0x173
.equ S_LBA1 0x174
.equ S_LBA2 0x175
.equ S_DRIVE 0x176
.equ S_CMD 0x177
.equ S_STAT 0x177

.equ BBUF 0x3F000
.equ KBUF 0x40000
.equ GBUF 0x80000
.equ HB   0x184000
.equ HK   0x184008
.equ HG   0x184010
.equ HBB  0x610000
.equ HKB  0x610020
.equ HGB  0x610040
.equ MBUF 0x200000
.equ MBUFB 0x800000
.equ BIDTB 0x1840400
.equ HBB 0x610000
.equ HKB 0x610020
.equ HGB 0x610040
.equ BIDT 0x610100
.equ BIDD 0x610080
.equ ROOT 0x6100A0
.equ KEYBUF 0x620000
.equ SEED 0x620100
.equ DIGW 0x620200
.equ MSG 0x620300
.equ SKB 0x620340
.equ V 0x620360
.equ PKB 0x621000
.equ SIGB 0x622000
.equ PUB 0x623000
.equ KID 0x623008
.equ HMB 0x623010
.equ TAG 0x623080
.equ ANCHB 0x624000
.equ FWN   0x626100
.equ FWNB  0x1898400
.equ FWH   0x626200
.equ FWHB  0x1898800
.equ SEEDB 0x1880400
.equ DOM 0x625000
.equ STACK 0xE000

.equ V_LBA  0x2000
.equ V_BUF  0x2001
.equ V_CNT  0x2002
.equ V_LMAX 0x2003
.equ V_GSZ  0x2004
.equ V_NSEC 0x2005
.equ V_I    0x2006
.equ E_BASE 0x2007
.equ E_ID   0x2008
.equ E_OFF  0x2009
.equ E_SZ   0x200A
.equ E_DG   0x200B
.equ V_FW0  0x200C
.equ V_FW1  0x200D
.equ V_FW2  0x200E
.equ V_FW3  0x200F
.equ V_FW4  0x2010

main:
MOVI r13,1
MOVI r14,#STACK

; boot sector
MOVI r1,0
LA r2,#BBUF
CALL @rslave
LA r1,#BBUF
MOVI r2,512
LA r3,#HB
CALL @hs
LA r2,#BBUF
LD r1,r2,126
ST r1,r0,#V_LMAX
SHL r1,r1,3
ST r1,r0,#V_GSZ

; kernel sectors 1..119
MOVI r1,1
ST r1,r0,#V_LBA
LA r1,#KBUF
ST r1,r0,#V_BUF
MOVI r1,119
ST r1,r0,#V_CNT
kl:
LD r1,r0,#V_LBA
LD r2,r0,#V_BUF
CALL @rslave
LD r1,r0,#V_LBA
ADDI r1,r1,1
ST r1,r0,#V_LBA
LD r1,r0,#V_BUF
ADDI r1,r1,128
ST r1,r0,#V_BUF
LD r1,r0,#V_CNT
SUB r1,r1,r13
ST r1,r0,#V_CNT
JMP[NE] @kl
LA r1,#KBUF
MOVI r2,60928
LA r3,#HK
CALL @hs

; guest sectors 129..
LD r1,r0,#V_GSZ
MOVI r2,511
ADD r1,r1,r2
SHR r1,r1,9
ST r1,r0,#V_NSEC
MOVI r1,129
ST r1,r0,#V_LBA
LA r1,#GBUF
ST r1,r0,#V_BUF
LD r1,r0,#V_NSEC
ST r1,r0,#V_CNT
gl:
LD r1,r0,#V_LBA
LD r2,r0,#V_BUF
CALL @rslave
LD r1,r0,#V_LBA
ADDI r1,r1,1
ST r1,r0,#V_LBA
LD r1,r0,#V_BUF
ADDI r1,r1,128
ST r1,r0,#V_BUF
LD r1,r0,#V_CNT
SUB r1,r1,r13
ST r1,r0,#V_CNT
JMP[NE] @gl
LA r1,#GBUF
LD r2,r0,#V_GSZ
LA r3,#HG
CALL @hs

; ---- build id = first 4 bytes of SHA256 of the three hex digest lines ----
LA r11,#BIDTB
LA r12,#HBB
MOVI r10,32
CALL @hex32
MOVI r1,10
STB r1,r11,0
ADDI r11,r11,1
LA r12,#HKB
MOVI r10,32
CALL @hex32
MOVI r1,10
STB r1,r11,0
ADDI r11,r11,1
LA r12,#HGB
MOVI r10,32
CALL @hex32
MOVI r1,10
STB r1,r11,0
LA r1,#BIDT
MOVI r2,195
LA r3,#BIDD
CALL @hs

; ---- manifest header ----
LA r2,#MBUF
MOVI r3,1024
mz_l:
ST r0,r2,0
ADDI r2,r2,1
SUB r3,r3,r13
JMP[NE] @mz_l
LA r1,0x4E414D4E
MOVI r2,0
CALL @mww
MOVI r1,2
MOVI r2,1
CALL @mww
LA r2,#BIDD
LD r1,r2,0
CALL @bswap32
MOVI r2,2
CALL @mww
MOVI r1,3
MOVI r2,3
CALL @mww
MOVI r1,3
MOVI r2,4
CALL @mww
MOVI r1,0x40
MOVI r2,5
CALL @mww
LA r1,0x128
MOVI r2,6
CALL @mww
LA r1,0x148
MOVI r2,7
CALL @mww
MOVI r1,1
MOVI r2,8
CALL @mww
MOVI r1,4
MOVI r2,9
CALL @mww
MOVI r1,67
MOVI r2,10
CALL @mww
LA r1,0x200
MOVI r2,11
CALL @mww
LA r1,0x860
MOVI r2,12
CALL @mww

; ---- region entries ----
MOVI r1,16
MOVI r2,1
MOVI r3,0
MOVI r4,512
LA r5,#HB
CALL @mentry
MOVI r1,30
MOVI r2,2
MOVI r3,512
MOVI r4,60928
LA r5,#HK
CALL @mentry
MOVI r1,44
MOVI r2,3
LA r3,66048
LD r4,r0,#V_GSZ
LA r5,#HG
CALL @mentry

; ---- root over manifest[0..0xE7] ----
LA r1,#MBUF
MOVI r2,232
LA r3,#ROOT
CALL @hs
LA r1,#ROOT
MOVI r2,74
MOVI r3,8
CALL @mcopy

; ---- seed: fw_cfg first, key disk fallback ----
CALL @fwseed
CMP r1,r0
JMP[NE] @have_seed
CALL @rdkey
LA r2,#KEYBUF
LD r1,r2,0
LA r3,0x314B534E
CMP r1,r3
JMP[NE] @nokey
LA r1,#SEED
LA r2,#KEYBUF+1
MOVI r3,8
CALL @cw
have_seed:

; ---- digits: 64 root nibbles + 3 checksum nibbles ----
LA r12,#ROOT
SHL r12,r12,2
MOVI r9,0
MOVI r10,0
ST r0,r0,#V_I
dg_l:
LDB r4,r12,0
ADD r6,r4,r0
SHR r4,r4,4
LA r5,#DIGW
ADD r5,r5,r9
ST r4,r5,0
MOVI r6,15
SUB r7,r6,r4
LD r3,r0,#V_I
ADD r3,r3,r7
ST r3,r0,#V_I
ADDI r9,r9,1
LDB r4,r12,0
BOOL.8 r4,r4,r6
LA r5,#DIGW
ADD r5,r5,r9
ST r4,r5,0
SUB r7,r6,r4
LD r3,r0,#V_I
ADD r3,r3,r7
ST r3,r0,#V_I
ADDI r9,r9,1
ADDI r12,r12,1
ADDI r10,r10,1
MOVI r5,32
CMP r10,r5
JMP[LT] @dg_l
LD r11,r0,#V_I
SHR r4,r11,8
BOOL.8 r4,r4,r6
LA r5,#DIGW
ST r4,r5,64
SHR r4,r11,4
BOOL.8 r4,r4,r6
ST r4,r5,65
BOOL.8 r4,r11,r6
ST r4,r5,66

; ---- WOTS sign 67 units ----
MOVI r10,0
sign_i:
LA r1,#MSG
LA r2,#SEED
MOVI r3,8
CALL @cw
LA r1,#MSG+8
LA r2,#ROOT
MOVI r3,8
CALL @cw
LA r1,#MSG
ST r10,r1,16
LA r1,#MSG+17
MOVI r2,@DOM
MOVI r3,5
CALL @cw
LA r1,#MSG
MOVI r2,88
LA r3,#SKB
CALL @hs
LA r1,#V
LA r2,#SKB
MOVI r3,8
CALL @cw
LA r1,#SIGB
SHL r5,r10,3
ADD r1,r1,r5
LA r2,#SKB
MOVI r3,8
CALL @cw
MOVI r11,1
sign_j:
LA r1,#V
MOVI r2,32
LA r3,#V
CALL @hs
LA r4,#DIGW
ADD r4,r4,r10
LD r5,r4,0
CMP r5,r11
JMP[NE] @sign_jn
LA r1,#SIGB
SHL r6,r10,3
ADD r1,r1,r6
LA r2,#V
MOVI r3,8
CALL @cw
sign_jn:
ADDI r11,r11,1
MOVI r6,16
CMP r11,r6
JMP[LT] @sign_j
LA r1,#PKB
SHL r6,r10,3
ADD r1,r1,r6
LA r2,#V
MOVI r3,8
CALL @cw
ADDI r10,r10,1
MOVI r6,67
CMP r10,r6
JMP[LT] @sign_i

; ---- public key and key id ----
LA r1,#PKB
MOVI r2,2144
LA r3,#PUB
CALL @hs
LA r1,#KID
LA r2,#PUB
MOVI r3,4
CALL @cw
LA r1,#KID
MOVI r2,58
MOVI r3,4
CALL @mcopy
LA r1,#PUB
MOVI r2,62
MOVI r3,8
CALL @mcopy

; ---- HMAC-SHA-256(build key, root) ----
LA r1,#HMB
MOVI r2,@KIPAD
MOVI r3,16
CALL @cw
LA r1,#HMB+16
LA r2,#ROOT
MOVI r3,8
CALL @cw
LA r1,#HMB
MOVI r2,96
LA r3,#TAG
CALL @hs
LA r1,#HMB
MOVI r2,@KOPAD
MOVI r3,16
CALL @cw
LA r1,#HMB+16
LA r2,#TAG
MOVI r3,8
CALL @cw
LA r1,#HMB
MOVI r2,96
LA r3,#TAG
CALL @hs
LA r1,#TAG
MOVI r2,82
MOVI r3,8
CALL @mcopy

; ---- signature into the manifest ----
LA r1,#SIGB
MOVI r2,128
MOVI r3,536
CALL @mcopy

; ---- anchor block ----
LA r2,#ANCHB
MOVI r3,128
az_l:
ST r0,r2,0
ADDI r2,r2,1
SUB r3,r3,r13
JMP[NE] @az_l
LA r2,#ANCHB
LA r1,0x4153544F
ST r1,r2,0
LA r1,0x31303030
ST r1,r2,1
LA r1,#ANCHB+2
LA r2,#KID
MOVI r3,4
CALL @cw
LA r1,#ANCHB+6
LA r2,#PUB
MOVI r3,8
CALL @cw

; ---- write manifest LBA 120..127 and anchor LBA 128 to the target ----
MOVI r10,0
wm_l:
MOVI r1,120
ADD r1,r1,r10
LA r2,#MBUF
SHL r5,r10,7
ADD r2,r2,r5
CALL @wrsec
ADDI r10,r10,1
MOVI r5,8
CMP r10,r5
JMP[LT] @wm_l
MOVI r1,128
LA r2,#ANCHB
CALL @wrsec
LA r1,@s_signed
CALL @puts
HALT
nokey:
LA r1,@s_nokey
CALL @puts
HALT

; hex32: r12=source bytes, r11=dest bytes, r10=count
hex32:
ST r15,r14,0
ADD r14,r14,r13
h32_l:
LDB r4,r12,0
ADD r6,r4,r0
SHR r4,r4,4
CALL @hexc
STB r1,r11,0
ADDI r11,r11,1
MOVI r5,15
BOOL.8 r4,r6,r5
CALL @hexc
STB r1,r11,0
ADDI r11,r11,1
ADDI r12,r12,1
SUB r10,r10,r13
JMP[NE] @h32_l
SUB r14,r14,r13
LD r15,r14,0
RET
hexc:
MOVI r1,48
MOVI r2,10
CMP r4,r2
JMP[LT] @hc_d
MOVI r1,87
ADD r1,r1,r4
RET
hc_d:
ADD r1,r1,r4
RET

; bswap32: r1 = byte-reversed r1
bswap32:
MOVI r2,255
BOOL.8 r3,r1,r2
SHL r3,r3,24
MOVI r2,0xFF00
BOOL.8 r4,r1,r2
SHL r4,r4,8
BOOL.14 r3,r3,r4
SHR r4,r1,8
MOVI r2,0xFF00
BOOL.8 r4,r4,r2
BOOL.14 r3,r3,r4
SHR r4,r1,24
BOOL.14 r3,r3,r4
ADD r1,r3,r0
RET

; cw: r1=dst, r2=src, r3=count
cw:
LD r4,r2,0
ST r4,r1,0
ADDI r1,r1,1
ADDI r2,r2,1
SUB r3,r3,r13
JMP[NE] @cw
RET

; mww: r1=value, r2=word offset in MBUF
mww:
LA r3,#MBUF
ADD r3,r3,r2
ST r1,r3,0
RET

; mcopy: r1=src, r2=dest word offset, r3=count
mcopy:
LA r4,#MBUF
ADD r4,r4,r2
mcl:
LD r5,r1,0
ST r5,r4,0
ADDI r1,r1,1
ADDI r4,r4,1
SUB r3,r3,r13
JMP[NE] @mcl
RET

; mentry: r1=base word offset, r2=id, r3=offset, r4=size, r5=digest src
mentry:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#E_BASE
ST r2,r0,#E_ID
ST r3,r0,#E_OFF
ST r4,r0,#E_SZ
ST r5,r0,#E_DG
LD r1,r0,#E_ID
LD r2,r0,#E_BASE
CALL @mww
MOVI r1,1
LD r2,r0,#E_BASE
ADDI r2,r2,1
CALL @mww
LD r1,r0,#E_OFF
LD r2,r0,#E_BASE
ADDI r2,r2,2
CALL @mww
MOVI r1,0
LD r2,r0,#E_BASE
ADDI r2,r2,3
CALL @mww
LD r1,r0,#E_SZ
LD r2,r0,#E_BASE
ADDI r2,r2,4
CALL @mww
MOVI r1,0
LD r2,r0,#E_BASE
ADDI r2,r2,5
CALL @mww
LD r1,r0,#E_DG
LD r2,r0,#E_BASE
ADDI r2,r2,6
MOVI r3,8
CALL @mcopy
SUB r14,r14,r13
LD r15,r14,0
RET

; hs: r1=word source, r2=byte count, r3=word digest destination
hs:
ST r15,r14,0
ADD r14,r14,r13
ST r1,r0,#V_BUF
ST r2,r0,#V_CNT
ST r3,r0,#V_LBA
LD r1,r0,#V_BUF
MOVI r4,0x4E16
OUTL r1,r4
LD r2,r0,#V_CNT
MOVI r4,0x4E17
OUTL r2,r4
LD r3,r0,#V_LBA
MOVI r4,0x4E18
OUTL r3,r4
MOVI r4,0x4E19
MOVI r1,1
OUTL r1,r4
MOVI r4,0x4E1A
INL r1,r4
SUB r14,r14,r13
LD r15,r14,0
RET

; rslave: r1=LBA, r2=buffer word address
rslave:
ST r15,r0,@rs_ret
ADD r10,r1,r0
ADD r11,r2,r0
MOVI r1,#P_DRIVE
MOVI r2,0xF0
SHR r3,r10,24
MOVI r4,15
BOOL.8 r3,r3,r4
BOOL.14 r2,r2,r3
OUTB r2,r1
MOVI r1,#P_STAT
INB r2,r1
INB r2,r1
INB r2,r1
INB r2,r1
MOVI r1,#P_COUNT
MOVI r2,1
OUTB r2,r1
MOVI r1,#P_LBA0
MOVI r2,255
BOOL.8 r2,r10,r2
OUTB r2,r1
MOVI r1,#P_LBA1
SHR r3,r10,8
MOVI r2,255
BOOL.8 r2,r3,r2
OUTB r2,r1
MOVI r1,#P_LBA2
SHR r3,r10,16
MOVI r2,255
BOOL.8 r2,r3,r2
OUTB r2,r1
MOVI r1,#P_CMD
MOVI r2,0x20
OUTB r2,r1
wb:
MOVI r1,#P_STAT
INB r2,r1
MOVI r3,0x80
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @wb
wd:
MOVI r1,#P_STAT
INB r2,r1
MOVI r3,0x08
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @wd
MOVI r1,#P_DATA
MOVI r12,128
rl:
INW r3,r1
INW r4,r1
SHL r4,r4,16
BOOL.14 r3,r3,r4
ST r3,r11,0
ADD r11,r11,r13
SUB r12,r12,r13
JMP[NE] @rl
LD r15,r0,@rs_ret
RET
rs_ret:
.word 0

; ---- QEMU fw_cfg seed (opt/nan0s/seed) -------------------------------
; fwsel: r1 = 16-bit selector, written big-endian to port 0x510
fwsel:
MOVI r2,0x510
OUTW r1,r2
RET
fwread:
MOVI r1,0x511
INB r1,r1
RET
fwbe32:
ST r15,r14,0
ADD r14,r14,r13
MOVI r5,0
CALL @fwread
SHL r1,r1,24
BOOL.14 r5,r5,r1
CALL @fwread
SHL r1,r1,16
BOOL.14 r5,r5,r1
CALL @fwread
SHL r1,r1,8
BOOL.14 r5,r5,r1
CALL @fwread
BOOL.14 r5,r5,r1
ADD r1,r5,r0
SUB r14,r14,r13
LD r15,r14,0
RET
fwbe16:
ST r15,r14,0
ADD r14,r14,r13
MOVI r5,0
CALL @fwread
SHL r1,r1,8
BOOL.14 r5,r5,r1
CALL @fwread
BOOL.14 r5,r5,r1
ADD r1,r5,r0
SUB r14,r14,r13
LD r15,r14,0
RET
; fwfind -> r1=1 if the name exists, V_FW2=selector, V_FW3=size
fwfind:
ST r15,r14,0
ADD r14,r14,r13
MOVI r1,0
CALL @fwsel
MOVI r10,8
ff_sig:
CALL @fwread
SUB r10,r10,r13
JMP[NE] @ff_sig
MOVI r1,0x19
CALL @fwsel
CALL @fwbe32
ST r1,r0,#V_FW0
MOVI r11,0
ff_l:
LD r10,r0,#V_FW0
CMP r11,r10
JMP[GE] @ff_no
CALL @fwbe32
ST r1,r0,#V_FW1
CALL @fwbe16
ST r1,r0,#V_FW2
CALL @fwbe16
LA r8,#FWNB
MOVI r10,56
ff_n:
CALL @fwread
STB r1,r8,0
ADDI r8,r8,1
SUB r10,r10,r13
JMP[NE] @ff_n
MOVI r2,@s_fwname
SHL r2,r2,2
LA r8,#FWNB
MOVI r10,15
ff_cmp:
LDB r3,r8,0
LDB r4,r2,0
CMP r3,r4
JMP[NE] @ff_next
CMP r3,r0
JMP[EQ] @ff_found
ADDI r8,r8,1
ADDI r2,r2,1
SUB r10,r10,r13
JMP[NE] @ff_cmp
ff_found:
LD r1,r0,#V_FW2
ST r1,r0,#V_FW3
LD r1,r0,#V_FW1
ST r1,r0,#V_FW4
MOVI r1,1
JMP @ff_done
ff_next:
ADDI r11,r11,1
JMP @ff_l
ff_no:
MOVI r1,0
ff_done:
SUB r14,r14,r13
LD r15,r14,0
RET
; fwseed -> r1=1 and SEED filled, or 0
fwseed:
ST r15,r14,0
ADD r14,r14,r13
CALL @fwfind
CMP r1,r0
JMP[EQ] @fs_no
LD r1,r0,#V_FW3
MOVI r5,64
CMP r1,r5
JMP[LE] @fs_size
ADD r1,r5,r0
fs_size:
LD r2,r0,#V_FW2
CALL @fwsel
MOVI r10,64
LA r8,#FWHB
fs_rd:
CALL @fwread
STB r1,r8,0
ADDI r8,r8,1
SUB r10,r10,r13
JMP[NE] @fs_rd
LA r9,#FWHB
LA r10,#SEEDB
MOVI r11,32
fs_parse:
LDB r4,r9,0
CALL @hexv
MOVI r5,16
CMP r1,r5
JMP[GE] @fs_no
SHL r1,r1,4
ADD r6,r1,r0
ADDI r9,r9,1
LDB r4,r9,0
CALL @hexv
CMP r1,r5
JMP[GE] @fs_no
BOOL.14 r6,r6,r1
STB r6,r10,0
ADDI r9,r9,1
ADDI r10,r10,1
SUB r11,r11,r13
JMP[NE] @fs_parse
MOVI r1,1
JMP @fs_done
fs_no:
MOVI r1,0
fs_done:
SUB r14,r14,r13
LD r15,r14,0
RET
hexv:
MOVI r1,16
MOVI r2,48
CMP r4,r2
JMP[LT] @hv_alpha
MOVI r2,57
CMP r4,r2
JMP[GT] @hv_alpha
MOVI r1,48
SUB r4,r4,r1
ADD r1,r4,r0
RET
hv_alpha:
MOVI r2,65
CMP r4,r2
JMP[LT] @hv_lower
MOVI r2,70
CMP r4,r2
JMP[GT] @hv_lower
MOVI r1,55
SUB r4,r4,r1
ADD r1,r4,r0
RET
hv_lower:
MOVI r2,97
CMP r4,r2
JMP[LT] @hv_bad
MOVI r2,102
CMP r4,r2
JMP[GT] @hv_bad
MOVI r1,87
SUB r4,r4,r1
ADD r1,r4,r0
RET
hv_bad:
MOVI r1,16
RET

; rdkey: read key disk LBA 0 (secondary master) into KEYBUF
rdkey:
ST r15,r0,@rk_ret
MOVI r1,#S_DRIVE
MOVI r2,0xE0
OUTB r2,r1
MOVI r1,#S_STAT
INB r2,r1
INB r2,r1
INB r2,r1
INB r2,r1
MOVI r1,#S_COUNT
MOVI r2,1
OUTB r2,r1
MOVI r1,#S_LBA0
MOVI r2,0
OUTB r2,r1
MOVI r1,#S_LBA1
MOVI r2,0
OUTB r2,r1
MOVI r1,#S_LBA2
MOVI r2,0
OUTB r2,r1
MOVI r1,#S_CMD
MOVI r2,0x20
OUTB r2,r1
wkb:
MOVI r1,#S_STAT
INB r2,r1
MOVI r3,0x80
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @wkb
wkd:
MOVI r1,#S_STAT
INB r2,r1
MOVI r3,0x08
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @wkd
MOVI r1,#S_DATA
LA r8,#KEYBUF
MOVI r9,128
rk_l:
INW r3,r1
INW r4,r1
SHL r4,r4,16
BOOL.14 r3,r3,r4
ST r3,r8,0
ADD r8,r8,r13
SUB r9,r9,r13
JMP[NE] @rk_l
LD r15,r0,@rk_ret
RET
rk_ret:
.word 0

; wrsec: r1=LBA, r2=buffer, target primary slave
wrsec:
ST r15,r0,@ws_ret
ADD r7,r1,r0
ADD r8,r2,r0
MOVI r1,#P_DRIVE
MOVI r2,0xF0
SHR r3,r7,24
MOVI r4,15
BOOL.8 r3,r3,r4
BOOL.14 r2,r2,r3
OUTB r2,r1
MOVI r1,#P_STAT
INB r2,r1
INB r2,r1
INB r2,r1
INB r2,r1
MOVI r1,#P_COUNT
MOVI r2,1
OUTB r2,r1
MOVI r1,#P_LBA0
MOVI r2,255
BOOL.8 r2,r7,r2
OUTB r2,r1
MOVI r1,#P_LBA1
SHR r3,r7,8
MOVI r2,255
BOOL.8 r2,r3,r2
OUTB r2,r1
MOVI r1,#P_LBA2
SHR r3,r7,16
MOVI r2,255
BOOL.8 r2,r3,r2
OUTB r2,r1
MOVI r1,#P_CMD
MOVI r2,0x30
OUTB r2,r1
wwb:
MOVI r1,#P_STAT
INB r2,r1
MOVI r3,0x80
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @wwb
wwd:
MOVI r1,#P_STAT
INB r2,r1
MOVI r3,0x08
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[EQ] @wwd
MOVI r1,#P_DATA
MOVI r9,128
ws_l:
MOVI r4,0xFFFF
LD r3,r8,0
BOOL.8 r5,r3,r4
OUTW r5,r1
SHR r3,r3,16
BOOL.8 r3,r3,r4
OUTW r3,r1
ADD r8,r8,r13
SUB r9,r9,r13
JMP[NE] @ws_l
MOVI r1,#P_CMD
MOVI r2,0xE7
OUTB r2,r1
wflush:
MOVI r1,#P_STAT
INB r2,r1
MOVI r3,0x80
BOOL.8 r2,r2,r3
CMP r2,r0
JMP[NE] @wflush
LD r15,r0,@ws_ret
RET
ws_ret:
.word 0

puts:
ST r15,r14,0
ADD r14,r14,r13
pu_l:
LD r2,r1,0
MOVI r3,255
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @pu_done
PUTC r4
SHR r2,r2,8
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @pu_done
PUTC r4
SHR r2,r2,8
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @pu_done
PUTC r4
SHR r2,r2,8
BOOL.8 r4,r2,r3
CMP r4,r0
JMP[EQ] @pu_done
PUTC r4
ADDI r1,r1,1
JMP @pu_l
pu_done:
SUB r14,r14,r13
LD r15,r14,0
RET

ROOTB:
.word 0
KIPAD:
.word 0x06785778,0x07701B65,0x5B581B00,0x505F5857,0x1B424553,0x5A5F4354,0x535D1B52,0x07061B4F,0x36363636,0x36363636,0x36363636,0x36363636,0x36363636,0x36363636,0x36363636,0x36363636
KOPAD:
.word 0x6C123D12,0x6D1A710F,0x3132716A,0x3A35323D,0x71282F39,0x3035293E,0x39377138,0x6D6C7125,0x5C5C5C5C,0x5C5C5C5C,0x5C5C5C5C,0x5C5C5C5C,0x5C5C5C5C,0x5C5C5C5C,0x5C5C5C5C,0x5C5C5C5C
DOM:
.str "NaN0S-F16b-OTS-sk-v1"
s_signed:
.str ";SIGNED\n"
s_nokey:
.str ";NOKEY\n"
s_fwname:
.str "opt/nan0s/seed"

