; acpi_fixture.nas - native ACPI/E820 fixture generator.
;
; Input is the decoded QEMU/SeaBIOS dump text (E820, SRATMEM, SRATCPU,
; MADTAPIC, optional SLIT/HMAT/HMATMEM).  Output is the checked-in .nas
; fixture text: E820 words followed by byte-exact RSDP v2/v0/bad, RSDT, XSDT,
; SRAT, MADT and optional SLIT/HMAT at word 0x4000.
;
; acpi_fixture_run r1=input byte addr r2=length r3=output byte addr
;                  r4=output capacity -> r1=0 ok / 1 bad dump / 2 overflow
; Stores the emitted byte length at AF_OLEN.
.equ AF_BASEB  0x300000             ; B[off], one byte per word
.equ AF_LINE   0x110000             ; line buffer (256 words)
.equ AF_VALS   0x111000             ; 16 decoded token values
.equ AF_EHI    0x120000
.equ AF_ELO    0x120020
.equ AF_ELHI   0x120040
.equ AF_ELLO   0x120060
.equ AF_ETYPE  0x120080
.equ AF_MHI    0x120100
.equ AF_MLO    0x120120
.equ AF_MLHI   0x120140
.equ AF_MLLO   0x120160
.equ AF_MNODE  0x120180
.equ AF_MFLAGS 0x1201A0
.equ AF_CAPIC  0x120200
.equ AF_CNODE  0x120220
.equ AF_CFLAGS 0x120240
.equ AF_APIC   0x120280
.equ AF_SV     0x121000             ; SLIT matrix, 512 words
.equ AF_HDT    0x122000             ; HMAT headers, 8 each
.equ AF_HBASE  0x122010
.equ AF_HNN    0x122020
.equ AF_HVS    0x122030
.equ AF_HV     0x123000             ; HMAT matrices, 4096 words
.equ AF_QI     0x124000
.equ AF_QM     0x124010
.equ AF_MAXE   32
.equ AF_MAXM   32
.equ AF_MAXC   32
.equ AF_MAXA   32
.equ AF_MAXH   8

.equ AF_MODE   0x4000
.equ AF_NE     0x4001
.equ AF_NM     0x4002
.equ AF_NC     0x4003
.equ AF_NA     0x4004
.equ AF_NSLIT  0x4005
.equ AF_SI     0x4006
.equ AF_SN     0x4007
.equ AF_NH     0x4008
.equ AF_HQ     0x4009
.equ AF_HREAD  0x400A
.equ AF_HNEED  0x400B
.equ AF_HVSTART 0x400C
.equ AF_HVCOUNT 0x400D
.equ AF_OPTR   0x400E
.equ AF_OLEN   0x400F
.equ AF_LEN    0x4010
.equ AF_POS    0x4011
.equ AF_NTOK   0x4012
.equ AF_KW     0x4013
.equ AF_T0     0x4014
.equ AF_T1     0x4015
.equ AF_T2     0x4016
.equ AF_T3     0x4017
.equ AF_T4     0x4018
.equ AF_T5     0x4019
.equ AF_RSDP2  0x401A
.equ AF_RSDP0  0x401B
.equ AF_RSDPB  0x401C
.equ AF_RSDT   0x401D
.equ AF_XSDT   0x401E
.equ AF_SRAT   0x401F
.equ AF_MADT   0x4020
.equ AF_SLIT   0x4021
.equ AF_HMAT   0x4022
.equ AF_TOTAL  0x4023
.equ AF_LSTART 0x4033
.equ AF_NENT   0x4024
.equ AF_N1     0x4025
.equ AF_N2     0x4026
.equ AF_A0     0x4027
.equ AF_A9     0x4028
.equ AF_P      0x4029
.equ AF_ELEN   0x402A
.equ AF_I      0x402B
.equ AF_K      0x402C
.equ AF_N      0x402D
.equ AF_RLEN   0x402E
.equ AF_XLEN   0x402F
.equ AF_MLEN   0x4030
.equ AF_SLEN   0x4031
.equ AF_HLEN   0x4032

.equ AF_KW_NONE 0
.equ AF_KW_E820 1
.equ AF_KW_MEM 2
.equ AF_KW_CPU 3
.equ AF_KW_APIC 4
.equ AF_KW_SLIT 5
.equ AF_KW_HMAT 6
.equ AF_KW_HMATMEM 7

acpi_fixture_run:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r3,r0,#AF_OPTR
  ADD r10,r1,r0
  ADD r11,r1,r2
  MOVI r1,0
  ST r1,r0,#AF_MODE
  ST r1,r0,#AF_NE
  ST r1,r0,#AF_NM
  ST r1,r0,#AF_NC
  ST r1,r0,#AF_NA
  ST r1,r0,#AF_NSLIT
  ST r1,r0,#AF_SI
  ST r1,r0,#AF_NH
  ST r1,r0,#AF_HQ
  ST r1,r0,#AF_HVCOUNT
afr_line:
  CMP r10,r11
  JMP[GE] @afr_parse_done
  ADD r1,r10,r0
  ADD r2,r11,r0
  LA r3,#AF_LINE
  MOVI r4,256
  CALL @af_getline
  ADD r10,r1,r0
  CMP r2,r0
  JMP[EQ] @afr_line
  ; strip CR, trim leading/trailing, cut comment
  LA r3,#AF_LINE
  SUB r5,r2,r13
  ADD r5,r3,r5
  LD r6,r5,0
  MOVI r7,13
  CMP r6,r7
  JMP[NE] @afr_nocr
  SUB r2,r2,r13
afr_nocr:
  MOVI r4,0
afr_lt:
  CMP r4,r2
  JMP[GE] @afr_line
  ADD r5,r3,r4
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @afr_ltn
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @afr_lt_done
afr_ltn:
  ADD r4,r4,r13
  JMP @afr_lt
afr_lt_done:
  ADD r8,r4,r0
afr_cs:
  CMP r8,r2
  JMP[GE] @afr_cut
  ADD r5,r3,r8
  LD r6,r5,0
  MOVI r7,59
  CMP r6,r7
  JMP[EQ] @afr_cut
  MOVI r7,35
  CMP r6,r7
  JMP[EQ] @afr_cut
  ADD r8,r8,r13
  JMP @afr_cs
afr_cut:
afr_rt:
  CMP r8,r4
  JMP[LE] @afr_line
  SUB r5,r8,r13
  ADD r6,r3,r5
  LD r6,r6,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @afr_rtn
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @afr_trimmed
afr_rtn:
  ADD r8,r5,r0
  JMP @afr_rt
afr_trimmed:
  SUB r2,r8,r4
  ST r2,r0,#AF_LEN
  ST r4,r0,#AF_LSTART
  ADD r1,r3,r4
  ; first token
  MOVI r3,0
  CALL @af_next_token
  CMP r2,r0
  JMP[EQ] @afr_line
  ADD r1,r1,r0
  ST r2,r0,#AF_T0
  ST r4,r0,#AF_T1
  MOVI r5,0
  ST r5,r0,#AF_KW
  LA r5,0x7C83DA84
  CMP r4,r5
  JMP[EQ] @afr_kw_e820
  LA r5,0xBCEFECDE
  CMP r4,r5
  JMP[EQ] @afr_kw_mem
  LA r5,0xBCEFC3C7
  CMP r4,r5
  JMP[EQ] @afr_kw_cpu
  LA r5,0xBBBD9668
  CMP r4,r5
  JMP[EQ] @afr_kw_apic
  LA r5,0x7C8BE001
  CMP r4,r5
  JMP[EQ] @afr_kw_slit
  LA r5,0x7C85DB0F
  CMP r4,r5
  JMP[EQ] @afr_kw_hmat
  LA r5,0x6285856E
  CMP r4,r5
  JMP[EQ] @afr_kw_hmatmem
  JMP @afr_collect_first
afr_kw_e820:
  MOVI r5,#AF_KW_E820
  JMP @afr_kw_set
afr_kw_mem:
  MOVI r5,#AF_KW_MEM
  JMP @afr_kw_set
afr_kw_cpu:
  MOVI r5,#AF_KW_CPU
  JMP @afr_kw_set
afr_kw_apic:
  MOVI r5,#AF_KW_APIC
  JMP @afr_kw_set
afr_kw_slit:
  MOVI r5,#AF_KW_SLIT
  JMP @afr_kw_set
afr_kw_hmat:
  MOVI r5,#AF_KW_HMAT
  JMP @afr_kw_set
afr_kw_hmatmem:
  MOVI r5,#AF_KW_HMATMEM
afr_kw_set:
  ST r5,r0,#AF_KW
  ; collect tokens after the keyword
  ST r3,r0,#AF_POS
  JMP @afr_collect
afr_collect_first:
  MOVI r5,0
  ST r5,r0,#AF_POS
afr_collect:
  MOVI r5,0
  ST r5,r0,#AF_NTOK
afr_col_loop:
  LD r3,r0,#AF_POS
  LA r1,#AF_LINE
  LD r5,r0,#AF_LSTART
  ADD r1,r1,r5
  LD r2,r0,#AF_LEN
  CALL @af_next_token
  CMP r2,r0
  JMP[EQ] @afr_col_done
  ST r3,r0,#AF_POS
  CALL @af_hex_tok
  CMP r2,r0
  JMP[NE] @afr_bad
  LD r5,r0,#AF_NTOK
  MOVI r6,16
  CMP r5,r6
  JMP[GE] @afr_col_done
  LA r6,#AF_VALS
  ADD r6,r6,r5
  ST r1,r6,0
  ADDI r5,r5,1
  ST r5,r0,#AF_NTOK
  JMP @afr_col_loop
afr_col_done:
  LD r1,r0,#AF_KW
  CMP r1,r0
  JMP[EQ] @afr_data
  MOVI r2,#AF_KW_E820
  CMP r1,r2
  JMP[EQ] @afr_h_e820
  MOVI r2,#AF_KW_MEM
  CMP r1,r2
  JMP[EQ] @afr_h_mem
  MOVI r2,#AF_KW_CPU
  CMP r1,r2
  JMP[EQ] @afr_h_cpu
  MOVI r2,#AF_KW_APIC
  CMP r1,r2
  JMP[EQ] @afr_h_apic
  MOVI r2,#AF_KW_SLIT
  CMP r1,r2
  JMP[EQ] @afr_h_slit
  MOVI r2,#AF_KW_HMAT
  CMP r1,r2
  JMP[EQ] @afr_h_hmat
  MOVI r2,#AF_KW_HMATMEM
  CMP r1,r2
  JMP[EQ] @afr_h_hmatmem
  JMP @afr_line
afr_h_e820:
  MOVI r1,1
  ST r1,r0,#AF_MODE
  ST r0,r0,#AF_NE
  JMP @afr_line
afr_h_mem:
  MOVI r1,2
  ST r1,r0,#AF_MODE
  ST r0,r0,#AF_NM
  JMP @afr_line
afr_h_cpu:
  MOVI r1,3
  ST r1,r0,#AF_MODE
  ST r0,r0,#AF_NC
  JMP @afr_line
afr_h_apic:
  MOVI r1,4
  ST r1,r0,#AF_MODE
  ST r0,r0,#AF_NA
  JMP @afr_line
afr_h_slit:
  LA r5,#AF_VALS
  LD r1,r5,0
  ST r1,r0,#AF_NSLIT
  MUL r2,r1,r1
  ST r2,r0,#AF_SN
  ST r0,r0,#AF_SI
  MOVI r1,5
  ST r1,r0,#AF_MODE
  JMP @afr_line
afr_h_hmat:
  LD r3,r0,#AF_NH
  MOVI r4,#AF_MAXH
  CMP r3,r4
  JMP[GE] @afr_line
  LA r5,#AF_VALS
  LD r1,r5,0
  LD r2,r5,1
  LD r6,r5,2
  LA r7,#AF_HDT
  ADD r7,r7,r3
  ST r1,r7,0
  LA r7,#AF_HBASE
  ADD r7,r7,r3
  ST r2,r7,0
  LA r7,#AF_HNN
  ADD r7,r7,r3
  ST r6,r7,0
  LD r8,r0,#AF_HVCOUNT
  ST r8,r0,#AF_HVSTART
  LA r7,#AF_HVS
  ADD r7,r7,r3
  ST r8,r7,0
  MOVI r7,1
  ADD r3,r3,r7
  ST r3,r0,#AF_NH
  MUL r9,r6,r6
  ST r9,r0,#AF_HNEED
  ST r0,r0,#AF_HREAD
  ADD r8,r8,r9
  ST r8,r0,#AF_HVCOUNT
  MOVI r1,6
  ST r1,r0,#AF_MODE
  JMP @afr_line
afr_h_hmatmem:
  LD r3,r0,#AF_HQ
  MOVI r4,#AF_MAXH
  CMP r3,r4
  JMP[GE] @afr_line
  LA r5,#AF_VALS
  LD r1,r5,0
  LD r2,r5,1
  LA r6,#AF_QI
  ADD r6,r6,r3
  ST r1,r6,0
  LA r6,#AF_QM
  ADD r6,r6,r3
  ST r2,r6,0
  ADDI r3,r3,1
  ST r3,r0,#AF_HQ
  JMP @afr_line

afr_data:
  LD r1,r0,#AF_MODE
  CMP r1,r0
  JMP[EQ] @afr_line
  MOVI r2,1
  CMP r1,r2
  JMP[EQ] @afr_d_e
  MOVI r2,2
  CMP r1,r2
  JMP[EQ] @afr_d_m
  MOVI r2,3
  CMP r1,r2
  JMP[EQ] @afr_d_c
  MOVI r2,4
  CMP r1,r2
  JMP[EQ] @afr_d_a
  MOVI r2,5
  CMP r1,r2
  JMP[EQ] @afr_d_l
  MOVI r2,6
  CMP r1,r2
  JMP[EQ] @afr_d_h
  JMP @afr_line
afr_d_e:
  LD r3,r0,#AF_NE
  MOVI r4,#AF_MAXE
  CMP r3,r4
  JMP[GE] @afr_line
  LA r5,#AF_VALS
  LD r6,r5,0
  LA r7,#AF_EHI
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,1
  LA r7,#AF_ELO
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,2
  LA r7,#AF_ELHI
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,3
  LA r7,#AF_ELLO
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,4
  LA r7,#AF_ETYPE
  ADD r7,r7,r3
  ST r6,r7,0
  ADDI r3,r3,1
  ST r3,r0,#AF_NE
  JMP @afr_line
afr_d_m:
  LD r3,r0,#AF_NM
  MOVI r4,#AF_MAXM
  CMP r3,r4
  JMP[GE] @afr_line
  LA r5,#AF_VALS
  LD r6,r5,0
  LA r7,#AF_MHI
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,1
  LA r7,#AF_MLO
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,2
  LA r7,#AF_MLHI
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,3
  LA r7,#AF_MLLO
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,4
  LA r7,#AF_MNODE
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,5
  LA r7,#AF_MFLAGS
  ADD r7,r7,r3
  ST r6,r7,0
  ADDI r3,r3,1
  ST r3,r0,#AF_NM
  JMP @afr_line
afr_d_c:
  LD r3,r0,#AF_NC
  MOVI r4,#AF_MAXC
  CMP r3,r4
  JMP[GE] @afr_line
  LA r5,#AF_VALS
  LD r6,r5,0
  LA r7,#AF_CAPIC
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,1
  LA r7,#AF_CNODE
  ADD r7,r7,r3
  ST r6,r7,0
  LD r6,r5,2
  LA r7,#AF_CFLAGS
  ADD r7,r7,r3
  ST r6,r7,0
  ADDI r3,r3,1
  ST r3,r0,#AF_NC
  JMP @afr_line
afr_d_a:
  LD r3,r0,#AF_NA
  MOVI r4,#AF_MAXA
  CMP r3,r4
  JMP[GE] @afr_line
  LA r5,#AF_VALS
  LD r6,r5,0
  LA r7,#AF_APIC
  ADD r7,r7,r3
  ST r6,r7,0
  ADDI r3,r3,1
  ST r3,r0,#AF_NA
  JMP @afr_line
afr_d_l:
  LD r3,r0,#AF_SI
  LD r4,r0,#AF_SN
  LA r5,#AF_VALS
  MOVI r6,0
afr_dl_l:
  LD r7,r0,#AF_NTOK
  CMP r6,r7
  JMP[GE] @afr_line
  CMP r3,r4
  JMP[GE] @afr_line
  ADD r7,r5,r6
  LD r7,r7,0
  LA r8,#AF_SV
  ADD r8,r8,r3
  ST r7,r8,0
  ADDI r3,r3,1
  ST r3,r0,#AF_SI
  ADDI r6,r6,1
  JMP @afr_dl_l
afr_d_h:
  LD r3,r0,#AF_HREAD
  LD r4,r0,#AF_HNEED
  LD r5,r0,#AF_HVSTART
  LA r6,#AF_VALS
  MOVI r7,0
afr_dh_l:
  LD r8,r0,#AF_NTOK
  CMP r7,r8
  JMP[GE] @afr_line
  CMP r3,r4
  JMP[GE] @afr_line
  ADD r8,r6,r7
  LD r8,r8,0
  ADD r9,r5,r3
  LA r2,#AF_HV
  ADD r9,r2,r9
  ST r8,r9,0
  ADDI r3,r3,1
  ST r3,r0,#AF_HREAD
  ADDI r7,r7,1
  JMP @afr_dh_l

afr_bad:
  MOVI r1,1
  JMP @afr_ret
afr_parse_done:
  LD r1,r0,#AF_NE
  CMP r1,r0
  JMP[EQ] @afr_bad
  LD r1,r0,#AF_NM
  CMP r1,r0
  JMP[EQ] @afr_bad
  LD r1,r0,#AF_NC
  CMP r1,r0
  JMP[EQ] @afr_bad
  LD r1,r0,#AF_NA
  CMP r1,r0
  JMP[EQ] @afr_bad
  CALL @afr_layout
  CALL @afr_build_tables
  CALL @afr_emit
  MOVI r1,0
afr_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; getline r1=cur byte r2=end r3=buf word r4=cap -> r1=newcur r2=len
af_getline:
  ADD r9,r3,r0
  MOVI r5,0
afg_l:
  CMP r1,r2
  JMP[GE] @afg_d
  LDB r6,r1,0
  ADDI r1,r1,1
  MOVI r7,10
  CMP r6,r7
  JMP[EQ] @afg_d
  CMP r5,r4
  JMP[GE] @afg_l
  ADD r7,r9,r5
  ST r6,r7,0
  ADD r5,r5,r13
  JMP @afg_l
afg_d:
  ADD r2,r5,r0
  ST r2,r0,#AF_LEN
  RET

; next_token r1=buf r2=len r3=pos -> r1=start ptr r2=len r3=newpos r4=hash
af_next_token:
  ADD r9,r1,r0
afn_skip:
  CMP r3,r2
  JMP[GE] @afn_none
  ADD r5,r9,r3
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @afn_sp
  MOVI r7,9
  CMP r6,r7
  JMP[NE] @afn_start
afn_sp:
  ADDI r3,r3,1
  JMP @afn_skip
afn_none:
  MOVI r2,0
  RET
afn_start:
  ADD r8,r3,r0
  MOVI r4,5381
afn_l:
  CMP r3,r2
  JMP[GE] @afn_done
  ADD r5,r9,r3
  LD r6,r5,0
  MOVI r7,32
  CMP r6,r7
  JMP[EQ] @afn_done
  MOVI r7,9
  CMP r6,r7
  JMP[EQ] @afn_done
  MOVI r7,33
  MUL r4,r4,r7
  ADD r4,r4,r6
  ADDI r3,r3,1
  JMP @afn_l
afn_done:
  ADD r1,r9,r8
  SUB r2,r3,r8
  RET

; hex_tok r1=start word ptr r2=len -> r1=value r2=0 ok / r2=1 bad
af_hex_tok:
  ST r15,r14,0
  ADD r14,r14,r13
  ADD r3,r1,r0
  ADD r9,r2,r0
  MOVI r4,2
  CMP r2,r4
  JMP[LT] @afh_loop_init
  LD r5,r3,0
  MOVI r6,48
  CMP r5,r6
  JMP[NE] @afh_loop_init
  ADDI r6,r3,1
  LD r6,r6,0
  MOVI r7,120
  CMP r6,r7
  JMP[EQ] @afh_prefix
  MOVI r7,88
  CMP r6,r7
  JMP[NE] @afh_loop_init
afh_prefix:
  ADDI r3,r3,2
  ADDI r9,r9,-2
afh_loop_init:
  MOVI r4,0
  MOVI r5,0
afh_l:
  CMP r5,r9
  JMP[GE] @afh_done
  ADD r6,r3,r5
  LD r1,r6,0
  CALL @af_hexval
  CMP r1,r0
  JMP[LT] @afh_bad
  MOVI r6,16
  MUL r4,r4,r6
  ADD r4,r4,r1
  ADDI r5,r5,1
  JMP @afh_l
afh_done:
  ADD r1,r4,r0
  MOVI r2,0
  JMP @afh_ret
afh_bad:
  MOVI r2,1
afh_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; hexval r1=char -> r1=nibble or -1
af_hexval:
  MOVI r2,48
  CMP r1,r2
  JMP[LT] @afv_a
  MOVI r2,57
  CMP r1,r2
  JMP[GT] @afv_a
  MOVI r2,48
  SUB r1,r1,r2
  RET
afv_a:
  MOVI r2,65
  CMP r1,r2
  JMP[LT] @afv_l
  MOVI r2,70
  CMP r1,r2
  JMP[GT] @afv_l
  MOVI r2,55
  SUB r1,r1,r2
  RET
afv_l:
  MOVI r2,97
  CMP r1,r2
  JMP[LT] @afv_bad
  MOVI r2,102
  CMP r1,r2
  JMP[GT] @afv_bad
  MOVI r2,87
  SUB r1,r1,r2
  RET
afv_bad:
  LA r1,0xFFFFFFFF
  RET

; put8 r1=off r2=byte
af_put8:
  LA r3,#AF_BASEB
  ADD r3,r3,r1
  ST r2,r3,0
  RET
; get8 r1=off -> r1=byte
af_get8:
  LA r3,#AF_BASEB
  ADD r3,r3,r1
  LD r1,r3,0
  RET

af_put16:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
  ST r2,r14,1
  ADD r2,r2,r0
  CALL @af_put8
  LD r1,r14,0
  LD r2,r14,1
  SHR r2,r2,8
  ADDI r1,r1,1
  CALL @af_put8
  SUB r14,r14,r13
  LD r15,r14,0
  RET

af_put32:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
  ST r2,r14,1
  ST r3,r14,2
  MOVI r3,4
  ST r3,r14,3
afp32_l:
  LD r2,r14,1
  MOVI r3,255
  BOOL.8 r2,r2,r3
  LD r1,r14,0
  CALL @af_put8
  LD r2,r14,1
  SHR r2,r2,8
  ST r2,r14,1
  LD r1,r14,0
  ADDI r1,r1,1
  ST r1,r14,0
  LD r3,r14,3
  SUB r3,r3,r13
  ST r3,r14,3
  CMP r3,r0
  JMP[NE] @afp32_l
  SUB r14,r14,r13
  LD r15,r14,0
  RET

af_put64:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r12,r14,r13
  ST r1,r12,0
  ST r3,r12,1
  ADDI r14,r12,2
  ADD r2,r2,r0
  CALL @af_put32
  LD r1,r12,0
  ADDI r1,r1,4
  LD r2,r12,1
  CALL @af_put32
  ADD r14,r12,r0
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET
af_sum:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
  ST r2,r14,1
  MOVI r3,0
  ST r3,r14,2
afs_l:
  LD r2,r14,1
  CMP r2,r0
  JMP[LE] @afs_d
  LD r1,r14,0
  CALL @af_get8
  LD r3,r14,2
  ADD r3,r3,r1
  ST r3,r14,2
  LD r1,r14,0
  ADDI r1,r1,1
  ST r1,r14,0
  LD r2,r14,1
  SUB r2,r2,r13
  ST r2,r14,1
  JMP @afs_l
afs_d:
  LD r1,r14,2
  MOVI r2,255
  BOOL.8 r1,r1,r2
  SUB r14,r14,r13
  LD r15,r14,0
  RET

af_setcs:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r12,r14,r13
  ST r1,r12,0
  ST r2,r12,1
  ADDI r14,r12,2
  LD r1,r12,0
  ADDI r1,r1,9
  MOVI r2,0
  CALL @af_put8
  LD r1,r12,0
  LD r2,r12,1
  CALL @af_sum
  MOVI r2,256
  SUB r1,r2,r1
  MOVI r2,255
  BOOL.8 r1,r1,r2
  ADD r2,r1,r0
  LD r1,r12,0
  ADDI r1,r1,9
  CALL @af_put8
  ADD r14,r12,r0
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET
af_hdr:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r12,r14,r13
  ST r1,r12,0
  ST r2,r12,1
  ST r7,r12,2
  ADDI r14,r12,3
  ADD r2,r3,r0
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,1
  ADD r2,r4,r0
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,2
  ADD r2,r5,r0
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,3
  ADD r2,r6,r0
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,4
  LD r2,r12,1
  CALL @af_put32
  LD r1,r12,0
  ADDI r1,r1,8
  LD r2,r12,2
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,9
  MOVI r2,0
  CALL @af_put8
  MOVI r8,0
afh_c:
  MOVI r9,6
  CMP r8,r9
  JMP[GE] @afh_creator
  LD r1,r12,0
  ADDI r1,r1,10
  ADD r1,r1,r8
  MOVI r2,32
  CALL @af_put8
  ADDI r8,r8,1
  JMP @afh_c
afh_creator:
  MOVI r8,0
afh_cr:
  MOVI r9,8
  CMP r8,r9
  JMP[GE] @afh_rest
  LD r1,r12,0
  ADDI r1,r1,16
  ADD r1,r1,r8
  MOVI r2,48
  ADD r2,r2,r8
  CALL @af_put8
  ADDI r8,r8,1
  JMP @afh_cr
afh_rest:
  LD r1,r12,0
  ADDI r1,r1,24
  MOVI r2,1
  CALL @af_put32
  LD r1,r12,0
  ADDI r1,r1,28
  MOVI r2,78
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,29
  MOVI r2,65
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,30
  MOVI r2,78
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,31
  MOVI r2,48
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,32
  MOVI r2,1
  CALL @af_put32
  LD r1,r12,0
  LD r2,r12,1
  CALL @af_setcs
  ADD r14,r12,r0
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

af_mk_rsdp:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r12,r14,r13
  ST r1,r12,0
  ST r2,r12,1
  ST r3,r12,2
  ST r4,r12,3
  ADDI r14,r12,4
  LD r1,r12,0
  MOVI r2,82
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,1
  MOVI r2,83
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,2
  MOVI r2,68
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,3
  MOVI r2,32
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,4
  MOVI r2,80
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,5
  MOVI r2,84
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,6
  MOVI r2,82
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,7
  MOVI r2,32
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,8
  MOVI r2,0
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,9
  MOVI r2,78
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,10
  MOVI r2,65
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,11
  MOVI r2,78
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,12
  MOVI r2,48
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,13
  MOVI r2,83
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,14
  MOVI r2,32
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,15
  LD r2,r12,1
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,16
  LD r2,r12,2
  CALL @af_put32
  LD r2,r12,1
  MOVI r3,2
  CMP r2,r3
  JMP[LT] @afr_rsdp_v0
  LD r1,r12,0
  ADDI r1,r1,20
  MOVI r2,36
  CALL @af_put32
  LD r1,r12,0
  ADDI r1,r1,24
  LD r2,r12,3
  MOVI r3,0
  CALL @af_put64
  LD r1,r12,0
  ADDI r1,r1,32
  MOVI r2,0
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,33
  MOVI r2,0
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,34
  MOVI r2,0
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,35
  MOVI r2,0
  CALL @af_put8
  LD r1,r12,0
  MOVI r2,20
  CALL @af_sum
  MOVI r2,256
  SUB r1,r2,r1
  MOVI r2,255
  BOOL.8 r1,r1,r2
  ADD r2,r1,r0
  LD r1,r12,0
  ADDI r1,r1,8
  CALL @af_put8
  LD r1,r12,0
  ADDI r1,r1,32
  MOVI r2,0
  CALL @af_put8
  LD r1,r12,0
  MOVI r2,36
  CALL @af_sum
  MOVI r2,256
  SUB r1,r2,r1
  MOVI r2,255
  BOOL.8 r1,r1,r2
  ADD r2,r1,r0
  LD r1,r12,0
  ADDI r1,r1,32
  CALL @af_put8
  JMP @afr_rsdp_done
afr_rsdp_v0:
  LD r1,r12,0
  MOVI r2,20
  CALL @af_sum
  MOVI r2,256
  SUB r1,r2,r1
  MOVI r2,255
  BOOL.8 r1,r1,r2
  ADD r2,r1,r0
  LD r1,r12,0
  ADDI r1,r1,8
  CALL @af_put8
afr_rsdp_done:
  ADD r14,r12,r0
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

af_align16:
  MOVI r2,15
  ADD r1,r1,r2
  MOVI r2,16
  DIVU r1,r1,r2
  MUL r1,r1,r2
  RET
af_align8:
  MOVI r2,7
  ADD r1,r1,r2
  MOVI r2,8
  DIVU r1,r1,r2
  MUL r1,r1,r2
  RET

afr_layout:
  ST r15,r14,0
  ADD r14,r14,r13
  ; rsdp2 = align16(4 + 24*ne)
  LD r1,r0,#AF_NE
  MOVI r2,24
  MUL r1,r1,r2
  ADDI r1,r1,4
  CALL @af_align16
  ST r1,r0,#AF_RSDP2
  ADDI r1,r1,36
  CALL @af_align16
  ST r1,r0,#AF_RSDP0
  ADDI r1,r1,20
  CALL @af_align16
  ST r1,r0,#AF_RSDPB
  ADDI r1,r1,20
  CALL @af_align16
  ST r1,r0,#AF_RSDT
  ; n1/n2 cpu counts, a0/a9 apic counts
  MOVI r3,0
  ST r3,r0,#AF_N1
  ST r3,r0,#AF_N2
  ST r3,r0,#AF_A0
  ST r3,r0,#AF_A9
  MOVI r4,0
afr_l_cpu:
  LD r5,r0,#AF_NC
  CMP r4,r5
  JMP[GE] @afr_l_apic
  LA r6,#AF_CAPIC
  ADD r6,r6,r4
  LD r6,r6,0
  MOVI r7,255
  CMP r6,r7
  JMP[GT] @afr_l_c2
  LD r5,r0,#AF_N1
  ADDI r5,r5,1
  ST r5,r0,#AF_N1
  JMP @afr_l_cn
afr_l_c2:
  LD r5,r0,#AF_N2
  ADDI r5,r5,1
  ST r5,r0,#AF_N2
afr_l_cn:
  ADDI r4,r4,1
  JMP @afr_l_cpu
afr_l_apic:
  MOVI r4,0
afr_l_ap:
  LD r5,r0,#AF_NA
  CMP r4,r5
  JMP[GE] @afr_l_nent
  LA r6,#AF_APIC
  ADD r6,r6,r4
  LD r6,r6,0
  MOVI r7,255
  CMP r6,r7
  JMP[GT] @afr_l_a2
  LD r5,r0,#AF_A0
  ADDI r5,r5,1
  ST r5,r0,#AF_A0
  JMP @afr_l_an
afr_l_a2:
  LD r5,r0,#AF_A9
  ADDI r5,r5,1
  ST r5,r0,#AF_A9
afr_l_an:
  ADDI r4,r4,1
  JMP @afr_l_ap
afr_l_nent:
  MOVI r1,2
  LD r2,r0,#AF_NSLIT
  CMP r2,r0
  JMP[EQ] @afr_l_ne2
  ADDI r1,r1,1
afr_l_ne2:
  LD r2,r0,#AF_NH
  LD r3,r0,#AF_HQ
  ADD r2,r2,r3
  CMP r2,r0
  JMP[EQ] @afr_l_ne3
  ADDI r1,r1,1
afr_l_ne3:
  ST r1,r0,#AF_NENT
  LD r1,r0,#AF_RSDT
  ADDI r1,r1,36
  LD r2,r0,#AF_NENT
  MOVI r3,4
  MUL r2,r2,r3
  ADD r1,r1,r2
  CALL @af_align16
  ST r1,r0,#AF_XSDT
  ADDI r1,r1,36
  LD r2,r0,#AF_NENT
  MOVI r3,8
  MUL r2,r2,r3
  ADD r1,r1,r2
  CALL @af_align16
  ST r1,r0,#AF_SRAT
  ; srat + 36 + 40*nm + 16*n1 + 24*n2
  ADDI r1,r1,36
  LD r2,r0,#AF_NM
  MOVI r3,40
  MUL r2,r2,r3
  ADD r1,r1,r2
  LD r2,r0,#AF_N1
  MOVI r3,16
  MUL r2,r2,r3
  ADD r1,r1,r2
  LD r2,r0,#AF_N2
  MOVI r3,24
  MUL r2,r2,r3
  ADD r1,r1,r2
  CALL @af_align16
  ST r1,r0,#AF_MADT
  ; madt_len = 44 + 8*a0 + 16*a9
  LD r1,r0,#AF_A0
  MOVI r3,8
  MUL r1,r1,r3
  ADDI r1,r1,44
  LD r2,r0,#AF_A9
  MOVI r3,16
  MUL r2,r2,r3
  ADD r1,r1,r2
  ST r1,r0,#AF_MLEN
  ; optional SLIT/HMAT
  MOVI r2,0
  ST r2,r0,#AF_SLIT
  ST r2,r0,#AF_HMAT
  ST r2,r0,#AF_SLEN
  ST r2,r0,#AF_HLEN
  LD r2,r0,#AF_NSLIT
  LD r3,r0,#AF_NH
  LD r4,r0,#AF_HQ
  ADD r3,r3,r4
  ADD r2,r2,r3
  CMP r2,r0
  JMP[EQ] @afr_l_nosl
  LD r1,r0,#AF_MADT
  LD r2,r0,#AF_MLEN
  ADD r1,r1,r2
  CALL @af_align16
  ST r1,r0,#AF_SLIT
  LD r2,r0,#AF_NSLIT
  CMP r2,r0
  JMP[EQ] @afr_l_slit0
  MUL r2,r2,r2
  ADDI r2,r2,44
  ST r2,r0,#AF_SLEN
afr_l_slit0:
  LD r1,r0,#AF_SLIT
  LD r2,r0,#AF_SLEN
  ADD r1,r1,r2
  CALL @af_align16
  ST r1,r0,#AF_HMAT
  ; if any HMAT data
  LD r3,r0,#AF_NH
  LD r4,r0,#AF_HQ
  ADD r3,r3,r4
  CMP r3,r0
  JMP[EQ] @afr_l_total
  LD r1,r0,#AF_HQ
  MOVI r2,40
  MUL r1,r1,r2
  ADDI r1,r1,40
  ST r1,r0,#AF_HLEN
  MOVI r5,0
afr_l_hloop:
  LD r3,r0,#AF_NH
  CMP r5,r3
  JMP[GE] @afr_l_hdone
  LA r6,#AF_HNN
  ADD r6,r6,r5
  LD r6,r6,0
  MOVI r7,8
  MUL r7,r6,r7
  ADDI r7,r7,32
  MUL r8,r6,r6
  MOVI r9,2
  MUL r8,r8,r9
  ADD r7,r7,r8
  ADD r1,r7,r0
  CALL @af_align8
  LD r2,r0,#AF_HLEN
  ADD r2,r2,r1
  ST r2,r0,#AF_HLEN
  ADDI r5,r5,1
  JMP @afr_l_hloop
afr_l_hdone:
  LD r1,r0,#AF_HMAT
  LD r2,r0,#AF_HLEN
  ADD r1,r1,r2
  ST r1,r0,#AF_TOTAL
  JMP @afr_l_ret
afr_l_total:
  LD r1,r0,#AF_HMAT
  ST r1,r0,#AF_TOTAL
  JMP @afr_l_ret
afr_l_nosl:
  LD r1,r0,#AF_MADT
  LD r2,r0,#AF_MLEN
  ADD r1,r1,r2
  ST r1,r0,#AF_TOTAL
afr_l_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; Build the byte image B[] at fixed offsets.
afr_build_tables:
  ST r15,r14,0
  ADD r14,r14,r13
  ; ---- E820 words ----
  MOVI r1,0
  LD r2,r0,#AF_NE
  CALL @af_put32
  MOVI r4,0
afb_e_l:
  LD r5,r0,#AF_NE
  CMP r4,r5
  JMP[GE] @afb_e_done
  MOVI r1,24
  MUL r1,r4,r1
  ADDI r1,r1,4
  ST r1,r0,#AF_P
  LA r6,#AF_ELO
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  CALL @af_put32
  LA r6,#AF_EHI
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,4
  CALL @af_put32
  LA r6,#AF_ELLO
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,8
  CALL @af_put32
  LA r6,#AF_ELHI
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,12
  CALL @af_put32
  LA r6,#AF_ETYPE
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,16
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,20
  MOVI r2,0
  CALL @af_put32
  ADDI r4,r4,1
  JMP @afb_e_l
afb_e_done:
  ; ---- RSDT / XSDT ----
  LD r1,r0,#AF_NENT
  MOVI r2,4
  MUL r2,r1,r2
  ADDI r2,r2,36
  ST r2,r0,#AF_RLEN
  MOVI r2,8
  MUL r2,r1,r2
  ADDI r2,r2,36
  ST r2,r0,#AF_XLEN
  LD r1,r0,#AF_RSDT
  LD r2,r0,#AF_RLEN
  MOVI r3,82
  MOVI r4,83
  MOVI r5,68
  MOVI r6,84
  MOVI r7,1
  CALL @af_hdr
  LA r8,65536
  LD r9,r0,#AF_SRAT
  ADD r9,r9,r8
  LD r1,r0,#AF_RSDT
  ADDI r1,r1,36
  ADD r2,r9,r0
  CALL @af_put32
  LD r9,r0,#AF_MADT
  ADD r9,r9,r8
  LD r1,r0,#AF_RSDT
  ADDI r1,r1,40
  ADD r2,r9,r0
  CALL @af_put32
  MOVI r7,44
  LD r1,r0,#AF_NSLIT
  CMP r1,r0
  JMP[EQ] @afb_r_no_slit
  LD r9,r0,#AF_SLIT
  ADD r9,r9,r8
  LD r1,r0,#AF_RSDT
  ADD r1,r1,r7
  ADD r2,r9,r0
  CALL @af_put32
  ADDI r7,r7,4
afb_r_no_slit:
  LD r1,r0,#AF_HLEN
  CMP r1,r0
  JMP[EQ] @afb_r_done
  LD r9,r0,#AF_HMAT
  ADD r9,r9,r8
  LD r1,r0,#AF_RSDT
  ADD r1,r1,r7
  ADD r2,r9,r0
  CALL @af_put32
afb_r_done:
  LD r1,r0,#AF_RSDT
  LD r2,r0,#AF_RLEN
  CALL @af_setcs
  ; XSDT
  LD r1,r0,#AF_XSDT
  LD r2,r0,#AF_XLEN
  MOVI r3,88
  MOVI r4,83
  MOVI r5,68
  MOVI r6,84
  MOVI r7,1
  CALL @af_hdr
  LA r8,65536
  MOVI r7,36
  LD r9,r0,#AF_SRAT
  ADD r9,r9,r8
  LD r1,r0,#AF_XSDT
  ADD r1,r1,r7
  ADD r2,r9,r0
  MOVI r3,0
  CALL @af_put64
  LD r9,r0,#AF_MADT
  ADD r9,r9,r8
  LD r1,r0,#AF_XSDT
  ADDI r1,r1,44
  ADD r2,r9,r0
  MOVI r3,0
  CALL @af_put64
  MOVI r7,52
  LD r1,r0,#AF_NSLIT
  CMP r1,r0
  JMP[EQ] @afb_x_no_slit
  LD r9,r0,#AF_SLIT
  ADD r9,r9,r8
  LD r1,r0,#AF_XSDT
  ADD r1,r1,r7
  ADD r2,r9,r0
  MOVI r3,0
  CALL @af_put64
  ADDI r7,r7,8
afb_x_no_slit:
  LD r1,r0,#AF_HLEN
  CMP r1,r0
  JMP[EQ] @afb_x_done
  LD r9,r0,#AF_HMAT
  ADD r9,r9,r8
  LD r1,r0,#AF_XSDT
  ADD r1,r1,r7
  ADD r2,r9,r0
  MOVI r3,0
  CALL @af_put64
afb_x_done:
  LD r1,r0,#AF_XSDT
  LD r2,r0,#AF_XLEN
  CALL @af_setcs

  ; ---- SRAT ----
  LD r1,r0,#AF_NM
  MOVI r2,40
  MUL r2,r1,r2
  ADDI r2,r2,36
  LD r1,r0,#AF_N1
  MOVI r3,16
  MUL r1,r1,r3
  ADD r2,r2,r1
  LD r1,r0,#AF_N2
  MOVI r3,24
  MUL r1,r1,r3
  ADD r2,r2,r1
  ST r2,r0,#AF_T0
  LD r1,r0,#AF_SRAT
  MOVI r3,83
  MOVI r4,82
  MOVI r5,65
  MOVI r6,84
  MOVI r7,1
  CALL @af_hdr
  LD r1,r0,#AF_SRAT
  ADDI r1,r1,36
  ST r1,r0,#AF_P
  MOVI r4,0
afb_m_l:
  LD r5,r0,#AF_NM
  CMP r4,r5
  JMP[GE] @afb_m_done
  LD r1,r0,#AF_P
  MOVI r2,0
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,1
  MOVI r2,40
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,2
  MOVI r2,0
  CALL @af_put32
  LA r6,#AF_MNODE
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,4
  CALL @af_put32
  LA r6,#AF_MLO
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,8
  CALL @af_put32
  LA r6,#AF_MHI
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,12
  CALL @af_put32
  LA r6,#AF_MLLO
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,16
  CALL @af_put32
  LA r6,#AF_MLHI
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,20
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,24
  MOVI r2,0
  CALL @af_put32
  LA r6,#AF_MFLAGS
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,28
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,32
  MOVI r2,0
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,36
  MOVI r2,0
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,40
  ST r1,r0,#AF_P
  ADDI r4,r4,1
  JMP @afb_m_l
afb_m_done:
  MOVI r4,0
afb_c_l:
  LD r5,r0,#AF_NC
  CMP r4,r5
  JMP[GE] @afb_c_done
  LA r6,#AF_CAPIC
  ADD r6,r6,r4
  LD r6,r6,0
  MOVI r7,255
  CMP r6,r7
  JMP[GT] @afb_c_x2
  LD r1,r0,#AF_P
  MOVI r2,1
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,1
  MOVI r2,16
  CALL @af_put8
  LA r6,#AF_CNODE
  ADD r6,r6,r4
  LD r6,r6,0
  MOVI r7,255
  BOOL.8 r2,r6,r7
  LD r1,r0,#AF_P
  ADDI r1,r1,2
  CALL @af_put8
  LA r6,#AF_CAPIC
  ADD r6,r6,r4
  LD r6,r6,0
  MOVI r7,255
  BOOL.8 r2,r6,r7
  LD r1,r0,#AF_P
  ADDI r1,r1,3
  CALL @af_put8
  LA r6,#AF_CFLAGS
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,4
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,8
  MOVI r2,0
  CALL @af_put8
  LA r6,#AF_CNODE
  ADD r6,r6,r4
  LD r6,r6,0
  SHR r2,r6,8
  MOVI r7,255
  BOOL.8 r2,r2,r7
  LD r1,r0,#AF_P
  ADDI r1,r1,9
  CALL @af_put8
  LA r6,#AF_CNODE
  ADD r6,r6,r4
  LD r6,r6,0
  SHR r2,r6,16
  MOVI r7,255
  BOOL.8 r2,r2,r7
  LD r1,r0,#AF_P
  ADDI r1,r1,10
  CALL @af_put8
  LA r6,#AF_CNODE
  ADD r6,r6,r4
  LD r6,r6,0
  SHR r2,r6,24
  MOVI r7,255
  BOOL.8 r2,r2,r7
  LD r1,r0,#AF_P
  ADDI r1,r1,11
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,12
  MOVI r2,0
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,16
  ST r1,r0,#AF_P
  JMP @afb_c_next
afb_c_x2:
  LD r1,r0,#AF_P
  MOVI r2,2
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,1
  MOVI r2,24
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,4
  LA r6,#AF_CNODE
  ADD r6,r6,r4
  LD r2,r6,0
  CALL @af_put32
  LA r6,#AF_CAPIC
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,8
  CALL @af_put32
  LA r6,#AF_CFLAGS
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,12
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,16
  MOVI r2,0
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,20
  MOVI r2,0
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,24
  ST r1,r0,#AF_P
afb_c_next:
  ADDI r4,r4,1
  JMP @afb_c_l
afb_c_done:
  LD r1,r0,#AF_SRAT
  LD r2,r0,#AF_T0
  CALL @af_setcs

  ; ---- MADT ----
  LD r1,r0,#AF_MADT
  LD r2,r0,#AF_MLEN
  MOVI r3,77
  MOVI r4,65
  MOVI r5,68
  MOVI r6,84
  MOVI r7,3
  CALL @af_hdr
  LD r1,r0,#AF_MADT
  ADDI r1,r1,36
  LA r2,0xFEE00000
  CALL @af_put32
  LD r1,r0,#AF_MADT
  ADDI r1,r1,40
  MOVI r2,1
  CALL @af_put32
  LD r1,r0,#AF_MADT
  ADDI r1,r1,44
  ST r1,r0,#AF_P
  MOVI r4,0
afb_a_l:
  LD r5,r0,#AF_NA
  CMP r4,r5
  JMP[GE] @afb_a_done
  LA r6,#AF_APIC
  ADD r6,r6,r4
  LD r6,r6,0
  MOVI r7,255
  CMP r6,r7
  JMP[GT] @afb_a_x2
  MOVI r7,255
  BOOL.8 r2,r4,r7
  LD r1,r0,#AF_P
  ADDI r1,r1,2
  CALL @af_put8
  LA r6,#AF_APIC
  ADD r6,r6,r4
  LD r6,r6,0
  MOVI r7,255
  BOOL.8 r2,r6,r7
  LD r1,r0,#AF_P
  ADDI r1,r1,3
  CALL @af_put8
  LD r1,r0,#AF_P
  MOVI r2,0
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,1
  MOVI r2,8
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,4
  MOVI r2,1
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,8
  ST r1,r0,#AF_P
  JMP @afb_a_next
afb_a_x2:
  LD r1,r0,#AF_P
  MOVI r2,9
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,1
  MOVI r2,16
  CALL @af_put8
  LA r6,#AF_APIC
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,4
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,8
  MOVI r2,1
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,12
  ADD r2,r4,r0
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,16
  ST r1,r0,#AF_P
afb_a_next:
  ADDI r4,r4,1
  JMP @afb_a_l
afb_a_done:
  LD r1,r0,#AF_MADT
  LD r2,r0,#AF_MLEN
  CALL @af_setcs

  ; ---- SLIT ----
  LD r1,r0,#AF_NSLIT
  CMP r1,r0
  JMP[EQ] @afb_s_done
  LD r1,r0,#AF_SLIT
  LD r2,r0,#AF_SLEN
  MOVI r3,83
  MOVI r4,76
  MOVI r5,73
  MOVI r6,84
  MOVI r7,1
  CALL @af_hdr
  LD r1,r0,#AF_SLIT
  ADDI r1,r1,36
  LD r2,r0,#AF_NSLIT
  MOVI r3,0
  CALL @af_put64
  MOVI r4,0
afb_s_l:
  LD r5,r0,#AF_SN
  CMP r4,r5
  JMP[GE] @afb_s_cs
  LA r6,#AF_SV
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_SLIT
  ADDI r1,r1,44
  ADD r1,r1,r4
  CALL @af_put8
  ADDI r4,r4,1
  JMP @afb_s_l
afb_s_cs:
  LD r1,r0,#AF_SLIT
  LD r2,r0,#AF_SLEN
  CALL @af_setcs
afb_s_done:

  ; ---- HMAT ----
  LD r1,r0,#AF_HLEN
  CMP r1,r0
  JMP[EQ] @afb_h_done
  LD r1,r0,#AF_HMAT
  LD r2,r0,#AF_HLEN
  MOVI r3,72
  MOVI r4,77
  MOVI r5,65
  MOVI r6,84
  MOVI r7,2
  CALL @af_hdr
  LD r1,r0,#AF_HMAT
  ADDI r1,r1,36
  MOVI r2,0
  CALL @af_put32
  LD r1,r0,#AF_HMAT
  ADDI r1,r1,40
  ST r1,r0,#AF_P
  MOVI r4,0
afb_hq_l:
  LD r5,r0,#AF_HQ
  CMP r4,r5
  JMP[GE] @afb_hq_done
  LD r1,r0,#AF_P
  MOVI r2,0
  CALL @af_put16
  LD r1,r0,#AF_P
  ADDI r1,r1,2
  MOVI r2,0
  CALL @af_put16
  LD r1,r0,#AF_P
  ADDI r1,r1,4
  MOVI r2,40
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,8
  MOVI r2,1
  CALL @af_put16
  LD r1,r0,#AF_P
  ADDI r1,r1,10
  MOVI r2,0
  CALL @af_put16
  LA r6,#AF_QI
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,12
  CALL @af_put32
  LA r6,#AF_QM
  ADD r6,r6,r4
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,16
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,20
  MOVI r2,0
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,24
  MOVI r2,0
  MOVI r3,0
  CALL @af_put64
  LD r1,r0,#AF_P
  ADDI r1,r1,32
  MOVI r2,0
  MOVI r3,0
  CALL @af_put64
  LD r1,r0,#AF_P
  ADDI r1,r1,40
  ST r1,r0,#AF_P
  ADDI r4,r4,1
  JMP @afb_hq_l
afb_hq_done:
  MOVI r5,0
afb_h_l:
  LD r6,r0,#AF_NH
  CMP r5,r6
  JMP[GE] @afb_h_cs
  LA r6,#AF_HNN
  ADD r6,r6,r5
  LD r6,r6,0
  ST r6,r0,#AF_N
  MOVI r7,8
  MUL r7,r6,r7
  ADDI r7,r7,32
  MUL r8,r6,r6
  MOVI r9,2
  MUL r8,r8,r9
  ADD r7,r7,r8
  ADD r1,r7,r0
  CALL @af_align8
  ST r1,r0,#AF_ELEN
  LD r1,r0,#AF_P
  MOVI r2,1
  CALL @af_put16
  LD r1,r0,#AF_P
  ADDI r1,r1,2
  MOVI r2,0
  CALL @af_put16
  LD r1,r0,#AF_P
  ADDI r1,r1,4
  LD r2,r0,#AF_ELEN
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,8
  MOVI r2,0
  CALL @af_put8
  LA r6,#AF_HDT
  ADD r6,r6,r5
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,9
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,10
  MOVI r2,0
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,11
  MOVI r2,0
  CALL @af_put8
  LD r1,r0,#AF_P
  ADDI r1,r1,12
  LD r2,r0,#AF_N
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,16
  LD r2,r0,#AF_N
  CALL @af_put32
  LD r1,r0,#AF_P
  ADDI r1,r1,20
  MOVI r2,0
  CALL @af_put32
  LA r6,#AF_HBASE
  ADD r6,r6,r5
  LD r2,r6,0
  LD r1,r0,#AF_P
  ADDI r1,r1,24
  MOVI r3,0
  CALL @af_put64
  ; two n-word index rows starting at p+32
  LD r1,r0,#AF_P
  ADDI r1,r1,32
  ST r1,r0,#AF_T1
  MOVI r7,0
afb_h_i1:
  LD r6,r0,#AF_N
  CMP r7,r6
  JMP[GE] @afb_h_i2
  LD r1,r0,#AF_T1
  MOVI r2,4
  MUL r2,r7,r2
  ADD r1,r1,r2
  ADD r2,r7,r0
  CALL @af_put32
  ADDI r7,r7,1
  JMP @afb_h_i1
afb_h_i2:
  LD r6,r0,#AF_N
  LD r1,r0,#AF_T1
  MOVI r2,4
  MUL r2,r6,r2
  ADD r1,r1,r2
  ST r1,r0,#AF_T2
  MOVI r7,0
afb_h_i2l:
  LD r6,r0,#AF_N
  CMP r7,r6
  JMP[GE] @afb_h_mat
  LD r1,r0,#AF_T2
  MOVI r2,4
  MUL r2,r7,r2
  ADD r1,r1,r2
  ADD r2,r7,r0
  CALL @af_put32
  ADDI r7,r7,1
  JMP @afb_h_i2l
afb_h_mat:
  LD r1,r0,#AF_T2
  LD r6,r0,#AF_N
  MOVI r2,4
  MUL r2,r6,r2
  ADD r1,r1,r2
  ST r1,r0,#AF_T3
  LA r6,#AF_HVS
  ADD r6,r6,r5
  LD r6,r6,0
  ST r6,r0,#AF_K
  MOVI r7,0
afb_h_ml:
  LD r6,r0,#AF_N
  MUL r6,r6,r6
  CMP r7,r6
  JMP[GE] @afb_h_md
  LD r1,r0,#AF_T3
  MOVI r2,2
  MUL r2,r7,r2
  ADD r1,r1,r2
  LD r6,r0,#AF_K
  ADD r6,r6,r7
  LA r8,#AF_HV
  ADD r6,r8,r6
  LD r2,r6,0
  CALL @af_put16
  ADDI r7,r7,1
  JMP @afb_h_ml
afb_h_md:
  LD r1,r0,#AF_P
  LD r2,r0,#AF_ELEN
  ADD r1,r1,r2
  ST r1,r0,#AF_P
  ADDI r5,r5,1
  JMP @afb_h_l
afb_h_cs:
  LD r1,r0,#AF_HMAT
  LD r2,r0,#AF_HLEN
  CALL @af_setcs
afb_h_done:

  ; ---- RSDPs ----
  LA r8,65536
  LD r1,r0,#AF_RSDP2
  MOVI r2,2
  LD r3,r0,#AF_RSDT
  ADD r3,r3,r8
  LD r4,r0,#AF_XSDT
  ADD r4,r4,r8
  CALL @af_mk_rsdp
  LD r1,r0,#AF_RSDP0
  MOVI r2,0
  LD r3,r0,#AF_RSDT
  ADD r3,r3,r8
  MOVI r4,0
  CALL @af_mk_rsdp
  ; bad copy = v0 with checksum+1
  MOVI r7,0
afb_bad_l:
  MOVI r6,20
  CMP r7,r6
  JMP[GE] @afb_bad_done
  LD r1,r0,#AF_RSDP0
  ADD r1,r1,r7
  CALL @af_get8
  LD r3,r0,#AF_RSDPB
  ADD r3,r3,r7
  ADD r2,r1,r0
  ADD r1,r3,r0
  CALL @af_put8
  ADDI r7,r7,1
  JMP @afb_bad_l
afb_bad_done:
  LD r1,r0,#AF_RSDPB
  ADDI r1,r1,8
  CALL @af_get8
  ADDI r1,r1,1
  MOVI r2,255
  BOOL.8 r2,r1,r2
  LD r1,r0,#AF_RSDPB
  ADDI r1,r1,8
  CALL @af_put8
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; Emit .nas text.
afr_emit:
  ST r15,r14,0
  ADD r14,r14,r13
  LD r3,r0,#AF_OPTR
  ST r3,r0,#AF_T0
  LA r1,@af_s_head1
  CALL @af_emit_str
  LA r1,@af_s_head2
  CALL @af_emit_str
  LA r1,@af_s_org
  CALL @af_emit_str
  MOVI r4,0
afo_l:
  MOVI r1,4
  MUL r1,r4,r1
  LD r2,r0,#AF_TOTAL
  CMP r1,r2
  JMP[GE] @afo_done
  ST r4,r0,#AF_I
  ST r1,r0,#AF_K
  ; labels
  CMP r1,r0
  JMP[EQ] @afo_lab_e
  LD r2,r0,#AF_RSDP2
  CMP r1,r2
  JMP[EQ] @afo_lab_rsdp
  LD r2,r0,#AF_RSDP0
  CMP r1,r2
  JMP[EQ] @afo_lab_rsdp0
  LD r2,r0,#AF_RSDPB
  CMP r1,r2
  JMP[EQ] @afo_lab_rsdpb
  LD r2,r0,#AF_RSDT
  CMP r1,r2
  JMP[EQ] @afo_lab_rsdt
  LD r2,r0,#AF_XSDT
  CMP r1,r2
  JMP[EQ] @afo_lab_xsdt
  LD r2,r0,#AF_SRAT
  CMP r1,r2
  JMP[EQ] @afo_lab_srat
  LD r2,r0,#AF_MADT
  CMP r1,r2
  JMP[EQ] @afo_lab_madt
  LD r2,r0,#AF_NSLIT
  CMP r2,r0
  JMP[EQ] @afo_no_slit_lab
  LD r2,r0,#AF_SLIT
  CMP r1,r2
  JMP[EQ] @afo_lab_slit
afo_no_slit_lab:
  LD r2,r0,#AF_HLEN
  CMP r2,r0
  JMP[EQ] @afo_no_hmat_lab
  LD r2,r0,#AF_HMAT
  CMP r1,r2
  JMP[EQ] @afo_lab_hmat
afo_no_hmat_lab:
  JMP @afo_val
afo_lab_e:
  LA r1,@af_s_lab_e
  CALL @af_emit_str
  JMP @afo_val
afo_lab_rsdp:
  LA r1,@af_s_lab_rsdp
  CALL @af_emit_str
  JMP @afo_val
afo_lab_rsdp0:
  LA r1,@af_s_lab_rsdp0
  CALL @af_emit_str
  JMP @afo_val
afo_lab_rsdpb:
  LA r1,@af_s_lab_rsdpb
  CALL @af_emit_str
  JMP @afo_val
afo_lab_rsdt:
  LA r1,@af_s_lab_rsdt
  CALL @af_emit_str
  JMP @afo_val
afo_lab_xsdt:
  LA r1,@af_s_lab_xsdt
  CALL @af_emit_str
  JMP @afo_val
afo_lab_srat:
  LA r1,@af_s_lab_srat
  CALL @af_emit_str
  JMP @afo_val
afo_lab_madt:
  LA r1,@af_s_lab_madt
  CALL @af_emit_str
  JMP @afo_val
afo_lab_slit:
  LA r1,@af_s_lab_slit
  CALL @af_emit_str
  JMP @afo_val
afo_lab_hmat:
  LA r1,@af_s_lab_hmat
  CALL @af_emit_str
afo_val:
  LA r1,@af_s_word
  CALL @af_emit_str
  LD r1,r0,#AF_K
  CALL @af_get8
  MOVI r2,255
  BOOL.8 r1,r1,r2
  ST r1,r0,#AF_T1
  LD r1,r0,#AF_K
  ADDI r1,r1,1
  CALL @af_get8
  LD r2,r0,#AF_T1
  SHL r1,r1,8
  BOOL.14 r1,r1,r2
  ST r1,r0,#AF_T1
  LD r1,r0,#AF_K
  ADDI r1,r1,2
  CALL @af_get8
  SHL r1,r1,16
  LD r2,r0,#AF_T1
  BOOL.14 r1,r1,r2
  ST r1,r0,#AF_T1
  LD r1,r0,#AF_K
  ADDI r1,r1,3
  CALL @af_get8
  SHL r1,r1,24
  LD r2,r0,#AF_T1
  BOOL.14 r1,r1,r2
  CALL @af_emit_hex8
  LA r1,@af_s_nl
  CALL @af_emit_str
  LD r4,r0,#AF_I
  ADDI r4,r4,1
  JMP @afo_l
afo_done:
  LD r1,r0,#AF_OPTR
  LD r2,r0,#AF_T0
  SUB r1,r1,r2
  ST r1,r0,#AF_OLEN
  SUB r14,r14,r13
  LD r15,r14,0
  RET

af_putc:
  LD r2,r0,#AF_OPTR
  STB r1,r2,0
  ADDI r2,r2,1
  ST r2,r0,#AF_OPTR
  RET

af_emit_str:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
  ST r0,r14,1
aes_l:
  LD r1,r14,0
  LD r2,r14,1
  ADD r3,r1,r2
  LD r4,r3,0
  MOVI r5,4
  ST r5,r14,2
aes_c:
  MOVI r5,255
  BOOL.8 r6,r4,r5
  CMP r6,r0
  JMP[EQ] @aes_d
  ADD r1,r6,r0
  CALL @af_putc
  SHR r4,r4,8
  LD r5,r14,2
  SUB r5,r5,r13
  ST r5,r14,2
  CMP r5,r0
  JMP[NE] @aes_c
  LD r1,r14,0
  ADDI r1,r1,1
  ST r1,r14,0
  JMP @aes_l
aes_d:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

af_emit_hex8:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r1,r14,0
  MOVI r2,8
  ST r2,r14,1
aeh_l:
  LD r1,r14,0
  SHR r3,r1,28
  MOVI r4,48
  ADD r4,r4,r3
  MOVI r5,10
  MOVI r7,7
  CMP r3,r5
  JMP[LT] @aeh_n
  ADD r4,r4,r7
aeh_n:
  ADD r1,r4,r0
  CALL @af_putc
  LD r1,r14,0
  SHL r1,r1,4
  ST r1,r14,0
  LD r2,r14,1
  SUB r2,r2,r13
  ST r2,r14,1
  CMP r2,r0
  JMP[NE] @aeh_l
  SUB r14,r14,r13
  LD r15,r14,0
  RET

af_s_head1:
 .str "; acpi_fixture.nas - generated by src/lib/acpi_fixture.nas from\n"
af_s_head2:
 .str "; src/tests/nnuma_qemu_dump.txt.  Do not edit by hand.\n"
af_s_org:
 .str ".org 16384\n"
af_s_word:
 .str ".word 0x"
af_s_nl:
 .str "\n"
af_s_lab_e:
 .str "acpi_e820:\n"
af_s_lab_rsdp:
 .str "acpi_rsdp:\n"
af_s_lab_rsdp0:
 .str "acpi_rsdp_v0:\n"
af_s_lab_rsdpb:
 .str "acpi_rsdp_bad:\n"
af_s_lab_rsdt:
 .str "acpi_rsdt:\n"
af_s_lab_xsdt:
 .str "acpi_xsdt:\n"
af_s_lab_srat:
 .str "acpi_srat:\n"
af_s_lab_madt:
 .str "acpi_madt:\n"
af_s_lab_slit:
 .str "acpi_slit:\n"
af_s_lab_hmat:
 .str "acpi_hmat:\n"
