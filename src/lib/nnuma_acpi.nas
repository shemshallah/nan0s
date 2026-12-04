; nnuma_acpi.nas - raw ACPI front end for the nnuma topology table.
;
; Finds and validates an RSDP, walks the XSDT (preferred) or RSDT, locates
; the SRAT and MADT, decodes their entry structures into the same decoded
; dump consumed by nnuma_import, then builds the nnuma word table.
;
; ACPI is byte-oriented and little-endian.  Our guest memory packs 4 payload
; bytes per NaN word: byte address B lives in word B>>2, byte B&3.  LDB/STB
; implement exactly that, so all ACPI pointers below are true byte addresses
; (the same value stored in XSDT entries).  The E820 array and the output
; table stay in NaN word addresses, as elsewhere in nnuma.
;
; Supported tables:
;   RSDP rev 0 (RSDT only) and rev 2 (XSDT, RSDT fallback)
;   SRAT type 0 memory affinity (40 bytes), type 1 local APIC (16 bytes),
;        type 2 x2APIC (24 bytes)
;   MADT type 0 local APIC (8 bytes), type 9 x2APIC (16 bytes)
;   SLIT locality count + N*N distance bytes
;   HMAT type 0 memory attributes (40 bytes), type 1 SLLBI memory
;        hierarchy (latency/bandwidth matrix); type 2 cache entries skipped
; SLIT/HMAT are optional; HMAT requires SLIT.  Their sections are appended
; after the base table and header +5/+6/+7 are filled.
;
; Limits and policy:
;   XSDT/RSDT entry high words must be zero (tables below 4 GiB).
;   Table lengths must be 36..65536 bytes; SRAT/MADT entries must fit.
;   All SRAT CPU entries are kept in table order, including disabled ones;
;        nnuma_import requires strictly ascending APIC ids and checks that
;        every MADT id appears in SRAT.
;   SRAT memory ranges must contain their E820 entries; nnuma_import assigns
;        the node and rejects out-of-range nodes.  A system without SRAT or
;        MADT is rejected rather than guessed.
;
; API (r0=0, r13=1, r14 soft stack grows up, r15 link):
;   nnuma_acpi_find  r1=start byte address r2=end byte address (exclusive)
;                    -> r1=RSDP byte address or -1
;                    Scans 16-byte aligned candidates and validates the
;                    signature + checksums (20 bytes, plus the full length
;                    for revision >= 2).  The caller must leave 36 readable
;                    bytes at the end of the range.
;   nnuma_acpi_build r1=E820 word array (count + 6-word entries)
;                    r2=RSDP byte address
;                    r3=output nnuma table word address
;                    r4=scratch word address
;                    r5=scratch capacity in words
;                    r6=output table capacity in words
;                    -> r1=0/-1
;                    Scratch layout: 32 words of parser variables followed
;                    by the decoded dump (4 header words + 6*E820 + 6*SRAT
;                    mem + 3*SRAT CPU + MADT ids).  The full requirement is
;                    checked before the dump entries are written.
;                    If SLIT/HMAT tables are present, the output table gets
;                    optional sections after the base table and header
;                    +5/+6/+7 are filled.
;
; The fixed nnuma_import scratch (0x8A00..0x8BFF) is independent of the
; caller-supplied scratch; keep the two windows disjoint.

.include "nnuma_import.nas"

; Signatures as the little-endian 32-bit word a byte reader sees.
.equ NA_SIG_RSD0     0x20445352   ; "RSD "
.equ NA_SIG_PTR0     0x20525450   ; "PTR "
.equ NA_SIG_RSDT     0x54445352   ; "RSDT"
.equ NA_SIG_XSDT     0x54445358   ; "XSDT"
.equ NA_SIG_SRAT     0x54415253   ; "SRAT"
.equ NA_SIG_MADT     0x5444414D   ; "MADT"
.equ NA_SIG_SLIT     0x54494C53   ; "SLIT"
.equ NA_SIG_HMAT     0x54414D48   ; "HMAT"

; Parser variable slots (relative to the scratch base in r12).
.equ NA_V_E820       0
.equ NA_V_RSDP       1
.equ NA_V_OUT        2
.equ NA_V_CAP        3
.equ NA_V_DUMP       4
.equ NA_V_XSDT       5
.equ NA_V_RSDT       6
.equ NA_V_SRAT       7
.equ NA_V_MADT       8
.equ NA_V_MEM        9
.equ NA_V_CPU        10
.equ NA_V_APIC       11
.equ NA_V_E820N      12
.equ NA_V_PARENT     13
.equ NA_V_ESZ        14
.equ NA_V_TABLE      15
.equ NA_V_SLIT       16
.equ NA_V_HMAT       17
.equ NA_V_SLITN      18
.equ NA_V_CAPOUT     19
.equ NA_V_OUTTAB     20
.equ NA_V_BASEEND    21
.equ NA_V_SLITOFF    22
.equ NA_V_HMATOFF    23
.equ NA_V_FLAGS      24
.equ NA_V_HLEN       25
.equ NA_V_ENTRY      26
.equ NA_V_DT         27
.equ NA_V_BASELO     28
.equ NA_V_S          29
.equ NA_V_T          30
.equ NA_V_IPTR       31

; After nnuma_import the decoded dump is dead; its first words become HMAT
; matrix-fill scratch (word offsets from the dump base).
.equ NA_D_I          0
.equ NA_D_J          1
.equ NA_D_INIT       2
.equ NA_D_TGT        3
.equ NA_D_SLOT       4
.equ NA_D_VAL        5
.equ NA_D_SEEN       6
.equ NA_D_HB         7
.equ NA_D_VP         8
.equ NA_D_SHIFT      9
.equ NA_D_NQ         10
.equ NA_D_ENT        11
.equ NA_D_ELEN       12
.equ NA_D_TMP        13
.equ NA_D_TPTR       14
.equ NA_D_N          15

; ---------------------------------------------------------------------------
; na_ld32: r1=byte address -> r1=little-endian 32-bit value.  Clobbers r1-r3.
na_ld32:
  LDB r2,r1,0
  ADDI r1,r1,1
  LDB r3,r1,0
  SHL r3,r3,8
  BOOL.14 r2,r2,r3
  ADDI r1,r1,1
  LDB r3,r1,0
  SHL r3,r3,16
  BOOL.14 r2,r2,r3
  ADDI r1,r1,1
  LDB r1,r1,0
  SHL r1,r1,24
  BOOL.14 r1,r2,r1
  RET

; na_ld16: r1=byte address -> r1=little-endian 16-bit value.  Clobbers r1-r3.
na_ld16:
  LDB r2,r1,0
  ADDI r1,r1,1
  LDB r3,r1,0
  SHL r3,r3,8
  BOOL.14 r1,r2,r3
  RET

; na_ld64: r1=byte address -> r1=lo32 r2=hi32.  Clobbers r1-r3,r10,r11.
na_ld64:
  ST r15,r14,0
  ADD r14,r14,r13
  ADD r11,r1,r0
  CALL @na_ld32
  ADD r10,r1,r0
  ADDI r11,r11,4
  ADD r1,r11,r0
  CALL @na_ld32
  ADD r2,r1,r0
  ADD r1,r10,r0
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; na_sum: r1=byte address r2=length -> r1=sum of bytes modulo 256.
; Clobbers r1-r4.
na_sum:
  MOVI r3,0
na_sum_l:
  CMP r2,r0
  JMP[EQ] @na_sum_d
  LDB r4,r1,0
  ADD r3,r3,r4
  ADDI r1,r1,1
  SUB r2,r2,r13
  JMP @na_sum_l
na_sum_d:
  MOVI r4,0xFF
  BOOL.8 r1,r3,r4
  RET

; na_rsdp_ok: r1=RSDP byte address -> r1=1/0.
; Clobbers r1-r4,r10,r11.
na_rsdp_ok:
  ST r15,r14,0
  ADD r14,r14,r13
  ADD r10,r1,r0
  CALL @na_ld32
  LA r2,#NA_SIG_RSD0
  CMP r1,r2
  JMP[NE] @na_ro_fail
  ADD r1,r10,r0
  ADDI r1,r1,4
  CALL @na_ld32
  LA r2,#NA_SIG_PTR0
  CMP r1,r2
  JMP[NE] @na_ro_fail
  ; basic checksum: first 20 bytes sum to zero
  ADD r1,r10,r0
  MOVI r2,20
  CALL @na_sum
  CMP r1,r0
  JMP[NE] @na_ro_fail
  ; revision at +15
  ADD r1,r10,r0
  ADDI r1,r1,15
  LDB r1,r1,0
  MOVI r2,2
  CMP r1,r2
  JMP[LT] @na_ro_ok
  ; revision 2+: length at +20, extended checksum over the whole table
  ADD r1,r10,r0
  ADDI r1,r1,20
  CALL @na_ld32
  MOVI r2,36
  CMP r1,r2
  JMP[LT] @na_ro_fail
  MOVI r2,4096
  CMP r1,r2
  JMP[GT] @na_ro_fail
  ADD r2,r1,r0
  ADD r1,r10,r0
  CALL @na_sum
  CMP r1,r0
  JMP[NE] @na_ro_fail
na_ro_ok:
  MOVI r1,1
  JMP @na_ro_ret
na_ro_fail:
  MOVI r1,0
na_ro_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; na_table_ok: r1=table byte address r2=expected signature -> r1=1/0.
; Requires a 36-byte header, length in 36..65536 and a zero checksum.
; Clobbers r1-r4,r10,r11.
na_table_ok:
  ST r15,r14,0
  ADD r14,r14,r13
  ADD r10,r1,r0
  ADD r11,r2,r0
  CALL @na_ld32
  CMP r1,r11
  JMP[NE] @na_to_fail
  ADD r1,r10,r0
  ADDI r1,r1,4
  CALL @na_ld32
  MOVI r2,36
  CMP r1,r2
  JMP[LT] @na_to_fail
  LA r2,65536
  CMP r1,r2
  JMP[GT] @na_to_fail
  ADD r2,r1,r0
  ADD r1,r10,r0
  CALL @na_sum
  CMP r1,r0
  JMP[NE] @na_to_fail
  MOVI r1,1
  JMP @na_to_ret
na_to_fail:
  MOVI r1,0
na_to_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; na_find_table: r1=parent table (XSDT/RSDT) r2=signature
;                r3=entry size in bytes (4 or 8) -> r1=child or -1.
; Does not validate the child checksum; the caller does that.
; Clobbers r1-r11.
na_find_table:
  ST r15,r14,0
  ADD r14,r14,r13
  ADD r10,r1,r0
  ADD r11,r2,r0
  ADD r9,r3,r0
  ADD r1,r10,r0
  ADDI r1,r1,4
  CALL @na_ld32
  MOVI r2,36
  CMP r1,r2
  JMP[LT] @na_ft_fail
  SUB r1,r1,r2
  DIVU r8,r1,r9
  MOVI r4,0
  MOVI r5,36
na_ft_l:
  CMP r4,r8
  JMP[GE] @na_ft_fail
  MOVI r2,8
  CMP r9,r2
  JMP[NE] @na_ft_lo
  ; 64-bit entry: reject tables above 4 GiB
  ADD r1,r10,r5
  ADDI r1,r1,4
  CALL @na_ld32
  CMP r1,r0
  JMP[NE] @na_ft_fail
na_ft_lo:
  ADD r1,r10,r5
  CALL @na_ld32
  ADD r6,r1,r0
  ADD r1,r6,r0
  CALL @na_ld32
  CMP r1,r11
  JMP[EQ] @na_ft_found
  ADD r5,r5,r9
  ADD r4,r4,r13
  JMP @na_ft_l
na_ft_found:
  ADD r1,r6,r0
  JMP @na_ft_ret
na_ft_fail:
  LA r1,0xFFFFFFFF
na_ft_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nnuma_acpi_find: scan 16-byte aligned candidates in [r1,r2).
nnuma_acpi_find:
  ST r15,r14,0
  ADD r14,r14,r13
  ADDI r1,r1,15
  SHR r1,r1,4
  SHL r1,r1,4
  ADD r8,r1,r0
  ADD r9,r2,r0
naf_l:
  CMP r8,r9
  JMP[GE] @naf_fail
  ADD r1,r8,r0
  CALL @na_rsdp_ok
  CMP r1,r0
  JMP[NE] @naf_found
  ADDI r8,r8,16
  JMP @naf_l
naf_found:
  ADD r1,r8,r0
  JMP @naf_ret
naf_fail:
  LA r1,0xFFFFFFFF
naf_ret:
  SUB r14,r14,r13
  LD r15,r14,0
  RET

; ---------------------------------------------------------------------------
; nnuma_acpi_build: see the API comment at the top of the file.
nnuma_acpi_build:
  ST r15,r14,0
  ADD r14,r14,r13
  ST r12,r14,0
  ADD r14,r14,r13
  ADD r12,r4,r0              ; r12 = caller-provided scratch base
  ST r1,r12,#NA_V_E820
  ST r2,r12,#NA_V_RSDP
  ST r3,r12,#NA_V_OUT
  ST r5,r12,#NA_V_CAP
  ST r6,r12,#NA_V_CAPOUT
  ADD r6,r12,r0
  MOVI r7,32
  ADD r6,r6,r7
  ST r6,r12,#NA_V_DUMP

  ; ---- E820 count and basic capacity -------------------------------------
  LD r1,r12,#NA_V_E820
  LD r3,r1,0
  CMP r3,r0
  JMP[EQ] @na_b_fail
  MOVI r4,256
  CMP r3,r4
  JMP[GT] @na_b_fail
  ST r3,r12,#NA_V_E820N
  MOVI r4,6
  MUL r4,r3,r4
  ADDI r4,r4,36
  LD r5,r12,#NA_V_CAP
  CMP r4,r5
  JMP[GT] @na_b_fail
  ; decoded dump header: e820 count, SRAT/MADT counts filled below
  LD r2,r12,#NA_V_DUMP
  ST r3,r2,0
  ST r0,r2,1
  ST r0,r2,2
  ST r0,r2,3
  ; conservative output precheck: header + ranges + cpus + max nodes
  MOVI r4,8
  LD r5,r12,#NA_V_E820N
  SHL r5,r5,3
  ADD r4,r4,r5
  LD r5,r12,#NA_V_CPU
  SHL r5,r5,2
  ADD r4,r4,r5
  ADDI r4,r4,256
  LD r5,r12,#NA_V_CAPOUT
  CMP r4,r5
  JMP[GT] @na_b_fail
  ; copy E820 entries (6 words each) after the 4-word header
  ADDI r4,r1,1
  ADDI r5,r2,4
  MOVI r6,6
  MUL r6,r3,r6
na_b_ec:
  CMP r6,r0
  JMP[EQ] @na_b_ecd
  LD r7,r4,0
  ST r7,r5,0
  ADDI r4,r4,1
  ADDI r5,r5,1
  SUB r6,r6,r13
  JMP @na_b_ec
na_b_ecd:

  ; ---- RSDP --------------------------------------------------------------
  LD r1,r12,#NA_V_RSDP
  CMP r1,r0
  JMP[EQ] @na_b_fail
  CALL @na_rsdp_ok
  CMP r1,r0
  JMP[EQ] @na_b_fail
  LD r1,r12,#NA_V_RSDP
  ADDI r1,r1,15
  LDB r1,r1,0
  MOVI r2,2
  CMP r1,r2
  JMP[LT] @na_b_v0
  ; revision 2+: XSDT at +24, RSDT at +16
  LD r1,r12,#NA_V_RSDP
  ADDI r1,r1,24
  CALL @na_ld64
  CMP r2,r0
  JMP[NE] @na_b_fail
  ST r1,r12,#NA_V_XSDT
  LD r1,r12,#NA_V_RSDP
  ADDI r1,r1,16
  CALL @na_ld32
  ST r1,r12,#NA_V_RSDT
  JMP @na_b_pick
na_b_v0:
  ST r0,r12,#NA_V_XSDT
  LD r1,r12,#NA_V_RSDP
  ADDI r1,r1,16
  CALL @na_ld32
  ST r1,r12,#NA_V_RSDT

na_b_pick:
  LD r1,r12,#NA_V_XSDT
  CMP r1,r0
  JMP[EQ] @na_b_rsdt
  LA r2,#NA_SIG_XSDT
  CALL @na_table_ok
  CMP r1,r0
  JMP[EQ] @na_b_fail
  LD r1,r12,#NA_V_XSDT
  ST r1,r12,#NA_V_PARENT
  MOVI r2,8
  ST r2,r12,#NA_V_ESZ
  JMP @na_b_scan
na_b_rsdt:
  LD r1,r12,#NA_V_RSDT
  CMP r1,r0
  JMP[EQ] @na_b_fail
  LA r2,#NA_SIG_RSDT
  CALL @na_table_ok
  CMP r1,r0
  JMP[EQ] @na_b_fail
  LD r1,r12,#NA_V_RSDT
  ST r1,r12,#NA_V_PARENT
  MOVI r2,4
  ST r2,r12,#NA_V_ESZ

na_b_scan:
  LD r1,r12,#NA_V_PARENT
  LA r2,#NA_SIG_SRAT
  LD r3,r12,#NA_V_ESZ
  CALL @na_find_table
  ST r1,r12,#NA_V_SRAT
  LD r1,r12,#NA_V_PARENT
  LA r2,#NA_SIG_MADT
  LD r3,r12,#NA_V_ESZ
  CALL @na_find_table
  ST r1,r12,#NA_V_MADT
  LD r1,r12,#NA_V_SRAT
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @na_b_fail
  LD r1,r12,#NA_V_MADT
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @na_b_fail
  LD r1,r12,#NA_V_SRAT
  LA r2,#NA_SIG_SRAT
  CALL @na_table_ok
  CMP r1,r0
  JMP[EQ] @na_b_fail
  LD r1,r12,#NA_V_MADT
  LA r2,#NA_SIG_MADT
  CALL @na_table_ok
  CMP r1,r0
  JMP[EQ] @na_b_fail

  ; ---- optional SLIT and HMAT -------------------------------------------
  ST r0,r12,#NA_V_SLIT
  ST r0,r12,#NA_V_HMAT
  ST r0,r12,#NA_V_SLITN
  LD r1,r12,#NA_V_PARENT
  LA r2,#NA_SIG_SLIT
  LD r3,r12,#NA_V_ESZ
  CALL @na_find_table
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @na_b_no_slit
  ST r1,r12,#NA_V_SLIT
  LA r2,#NA_SIG_SLIT
  CALL @na_table_ok
  CMP r1,r0
  JMP[EQ] @na_b_fail
  LD r1,r12,#NA_V_SLIT
  ADDI r1,r1,36
  CALL @na_ld64
  CMP r2,r0
  JMP[NE] @na_b_fail
  CMP r1,r0
  JMP[EQ] @na_b_fail
  MOVI r2,64
  CMP r1,r2
  JMP[GT] @na_b_fail
  ST r1,r12,#NA_V_SLITN
  LD r1,r12,#NA_V_SLIT
  ADDI r1,r1,4
  CALL @na_ld32
  ADD r9,r1,r0
  LD r1,r12,#NA_V_SLITN
  MUL r1,r1,r1
  ADDI r1,r1,44
  CMP r9,r1
  JMP[LT] @na_b_fail
na_b_no_slit:
  LD r1,r12,#NA_V_PARENT
  LA r2,#NA_SIG_HMAT
  LD r3,r12,#NA_V_ESZ
  CALL @na_find_table
  LA r2,0xFFFFFFFF
  CMP r1,r2
  JMP[EQ] @na_b_no_hmat
  ST r1,r12,#NA_V_HMAT
  LA r2,#NA_SIG_HMAT
  CALL @na_table_ok
  CMP r1,r0
  JMP[EQ] @na_b_fail
  LD r1,r12,#NA_V_SLIT
  CMP r1,r0
  JMP[EQ] @na_b_fail
  LD r1,r12,#NA_V_HMAT
  ADDI r1,r1,4
  CALL @na_ld32
  MOVI r2,40
  CMP r1,r2
  JMP[LT] @na_b_fail
na_b_no_hmat:

  ; ---- count SRAT entries ------------------------------------------------
  LD r1,r12,#NA_V_SRAT
  ADDI r1,r1,4
  CALL @na_ld32
  ADD r9,r1,r0              ; SRAT length
  MOVI r8,36                ; entry offset
  ST r0,r12,#NA_V_MEM
  ST r0,r12,#NA_V_CPU
na_b_sc:
  CMP r8,r9
  JMP[GE] @na_b_scd
  LD r1,r12,#NA_V_SRAT
  ADD r1,r1,r8
  LDB r6,r1,0              ; type
  ADDI r1,r1,1
  LDB r7,r1,0              ; entry length
  MOVI r2,2
  CMP r7,r2
  JMP[LT] @na_b_fail
  CMP r6,r0
  JMP[NE] @na_b_sc_cpu
  MOVI r2,40
  CMP r7,r2
  JMP[LT] @na_b_fail
  LD r1,r12,#NA_V_MEM
  ADD r1,r1,r13
  ST r1,r12,#NA_V_MEM
  JMP @na_b_sc_n
na_b_sc_cpu:
  MOVI r2,1
  CMP r6,r2
  JMP[EQ] @na_b_sc_c1
  MOVI r2,2
  CMP r6,r2
  JMP[EQ] @na_b_sc_c2
  JMP @na_b_sc_n
na_b_sc_c1:
  MOVI r2,16
  CMP r7,r2
  JMP[LT] @na_b_fail
  LD r1,r12,#NA_V_CPU
  ADD r1,r1,r13
  ST r1,r12,#NA_V_CPU
  JMP @na_b_sc_n
na_b_sc_c2:
  MOVI r2,24
  CMP r7,r2
  JMP[LT] @na_b_fail
  LD r1,r12,#NA_V_CPU
  ADD r1,r1,r13
  ST r1,r12,#NA_V_CPU
na_b_sc_n:
  ADD r8,r8,r7
  JMP @na_b_sc
na_b_scd:
  LD r1,r12,#NA_V_MEM
  MOVI r2,256
  CMP r1,r2
  JMP[GT] @na_b_fail
  LD r1,r12,#NA_V_CPU
  MOVI r2,4096
  CMP r1,r2
  JMP[GT] @na_b_fail

  ; ---- count MADT APIC entries ------------------------------------------
  LD r1,r12,#NA_V_MADT
  ADDI r1,r1,4
  CALL @na_ld32
  ADD r9,r1,r0              ; MADT length
  MOVI r8,44                ; entry offset
  ST r0,r12,#NA_V_APIC
na_b_mc:
  CMP r8,r9
  JMP[GE] @na_b_mcd
  LD r1,r12,#NA_V_MADT
  ADD r1,r1,r8
  LDB r6,r1,0
  ADDI r1,r1,1
  LDB r7,r1,0
  MOVI r2,2
  CMP r7,r2
  JMP[LT] @na_b_fail
  CMP r6,r0
  JMP[EQ] @na_b_mc_0
  MOVI r2,9
  CMP r6,r2
  JMP[EQ] @na_b_mc_9
  JMP @na_b_mc_n
na_b_mc_0:
  MOVI r2,8
  CMP r7,r2
  JMP[LT] @na_b_fail
  LD r1,r12,#NA_V_APIC
  ADD r1,r1,r13
  ST r1,r12,#NA_V_APIC
  JMP @na_b_mc_n
na_b_mc_9:
  MOVI r2,16
  CMP r7,r2
  JMP[LT] @na_b_fail
  LD r1,r12,#NA_V_APIC
  ADD r1,r1,r13
  ST r1,r12,#NA_V_APIC
na_b_mc_n:
  ADD r8,r8,r7
  JMP @na_b_mc
na_b_mcd:

  ; ---- full dump capacity -----------------------------------------------
  LD r1,r12,#NA_V_E820N
  MOVI r2,6
  MUL r1,r1,r2
  ADDI r1,r1,4
  LD r2,r12,#NA_V_MEM
  MOVI r3,6
  MUL r2,r2,r3
  ADD r1,r1,r2
  LD r2,r12,#NA_V_CPU
  MOVI r3,3
  MUL r2,r2,r3
  ADD r1,r1,r2
  LD r2,r12,#NA_V_APIC
  ADD r1,r1,r2
  MOVI r2,32
  ADD r2,r2,r1
  LD r3,r12,#NA_V_CAP
  CMP r2,r3
  JMP[GT] @na_b_fail

  ; record SRAT/MADT counts in the decoded dump header
  LD r2,r12,#NA_V_DUMP
  LD r3,r12,#NA_V_MEM
  ST r3,r2,1
  LD r3,r12,#NA_V_CPU
  ST r3,r2,2
  LD r3,r12,#NA_V_APIC
  ST r3,r2,3

  ; ---- decode SRAT memory affinity entries ------------------------------
  LD r9,r12,#NA_V_DUMP
  ADDI r9,r9,4
  LD r1,r12,#NA_V_E820N
  MOVI r2,6
  MUL r1,r1,r2
  ADD r9,r9,r1              ; mem destination
  LD r1,r12,#NA_V_SRAT
  ADDI r1,r1,4
  CALL @na_ld32
  ADD r7,r1,r0              ; SRAT length
  MOVI r8,36
na_b_ml:
  CMP r8,r7
  JMP[GE] @na_b_mld
  LD r1,r12,#NA_V_SRAT
  ADD r1,r1,r8
  LDB r6,r1,0              ; type
  ADDI r1,r1,1
  LDB r5,r1,0              ; entry length
  MOVI r2,2
  CMP r5,r2
  JMP[LT] @na_b_fail
  CMP r6,r0
  JMP[NE] @na_b_ml_n
  MOVI r2,40
  CMP r5,r2
  JMP[LT] @na_b_fail
  ; base lo/hi
  LD r1,r12,#NA_V_SRAT
  ADD r1,r1,r8
  ADDI r1,r1,8
  CALL @na_ld32
  ST r1,r9,0
  LD r1,r12,#NA_V_SRAT
  ADD r1,r1,r8
  ADDI r1,r1,12
  CALL @na_ld32
  ST r1,r9,1
  ; length lo/hi
  LD r1,r12,#NA_V_SRAT
  ADD r1,r1,r8
  ADDI r1,r1,16
  CALL @na_ld32
  ST r1,r9,2
  LD r1,r12,#NA_V_SRAT
  ADD r1,r1,r8
  ADDI r1,r1,20
  CALL @na_ld32
  ST r1,r9,3
  ; node and flags
  LD r1,r12,#NA_V_SRAT
  ADD r1,r1,r8
  ADDI r1,r1,4
  CALL @na_ld32
  ST r1,r9,4
  LD r1,r12,#NA_V_SRAT
  ADD r1,r1,r8
  ADDI r1,r1,28
  CALL @na_ld32
  ST r1,r9,5
  ADDI r9,r9,6
na_b_ml_n:
  ADD r8,r8,r5
  JMP @na_b_ml
na_b_mld:
  ST r9,r12,#NA_V_TABLE     ; CPU destination starts here

  ; ---- decode SRAT CPU affinity entries ---------------------------------
  LD r1,r12,#NA_V_SRAT
  ADDI r1,r1,4
  CALL @na_ld32
  ADD r7,r1,r0
  MOVI r8,36
  LD r9,r12,#NA_V_TABLE
na_b_cl:
  CMP r8,r7
  JMP[GE] @na_b_cld
  LD r1,r12,#NA_V_SRAT
  ADD r10,r1,r8
  LDB r6,r10,0
  ADDI r1,r10,1
  LDB r5,r1,0
  MOVI r2,2
  CMP r5,r2
  JMP[LT] @na_b_fail
  MOVI r2,1
  CMP r6,r2
  JMP[EQ] @na_b_c1
  MOVI r2,2
  CMP r6,r2
  JMP[EQ] @na_b_c2
  JMP @na_b_cl_n
na_b_c1:
  ; local APIC: apic id byte, node low byte + high 24 bits
  LDB r1,r10,3
  ST r1,r9,0
  LDB r2,r10,2
  LDB r3,r10,9
  SHL r3,r3,8
  BOOL.14 r2,r2,r3
  LDB r3,r10,10
  SHL r3,r3,16
  BOOL.14 r2,r2,r3
  LDB r3,r10,11
  SHL r3,r3,24
  BOOL.14 r2,r2,r3
  ST r2,r9,1
  ADD r1,r10,r0
  ADDI r1,r1,4
  CALL @na_ld32
  ST r1,r9,2
  JMP @na_b_c_emit
na_b_c2:
  ; x2APIC: 4-byte node, 4-byte apic id, 4-byte flags
  ADD r1,r10,r0
  ADDI r1,r1,4
  CALL @na_ld32
  ST r1,r9,1
  ADD r1,r10,r0
  ADDI r1,r1,8
  CALL @na_ld32
  ST r1,r9,0
  ADD r1,r10,r0
  ADDI r1,r1,12
  CALL @na_ld32
  ST r1,r9,2
na_b_c_emit:
  ADDI r9,r9,3
na_b_cl_n:
  ADD r8,r8,r5
  JMP @na_b_cl
na_b_cld:
  ST r9,r12,#NA_V_TABLE     ; MADT destination starts here

  ; ---- decode MADT local/x2APIC ids -------------------------------------
  LD r1,r12,#NA_V_MADT
  ADDI r1,r1,4
  CALL @na_ld32
  ADD r7,r1,r0
  MOVI r8,44
  LD r9,r12,#NA_V_TABLE
na_b_al:
  CMP r8,r7
  JMP[GE] @na_b_ald
  LD r1,r12,#NA_V_MADT
  ADD r10,r1,r8
  LDB r6,r10,0
  ADDI r1,r10,1
  LDB r5,r1,0
  MOVI r2,2
  CMP r5,r2
  JMP[LT] @na_b_fail
  CMP r6,r0
  JMP[EQ] @na_b_a0
  MOVI r2,9
  CMP r6,r2
  JMP[EQ] @na_b_a9
  JMP @na_b_al_n
na_b_a0:
  LDB r1,r10,3
  ST r1,r9,0
  ADDI r9,r9,1
  JMP @na_b_al_n
na_b_a9:
  ADD r1,r10,r0
  ADDI r1,r1,4
  CALL @na_ld32
  ST r1,r9,0
  ADDI r9,r9,1
na_b_al_n:
  ADD r8,r8,r5
  JMP @na_b_al
na_b_ald:

  ; ---- build the final table -------------------------------------------
  LD r1,r12,#NA_V_DUMP
  LD r2,r12,#NA_V_OUT
  CALL @nnuma_import
  CMP r1,r0
  JMP[NE] @na_b_fail

  ; ---- optional SLIT/HMAT sections --------------------------------------
  LD r1,r12,#NA_V_SLIT
  CMP r1,r0
  JMP[NE] @na_b_has_slit
  MOVI r1,0
  JMP @na_b_out
na_b_has_slit:
  ; base_end = 8 + 8*E + 4*C + 4*nodes
  LD r2,r12,#NA_V_OUT
  ST r2,r12,#NA_V_OUTTAB
  LD r3,r2,4
  SHL r3,r3,2
  LD r4,r12,#NA_V_E820N
  SHL r4,r4,3
  ADD r3,r3,r4
  LD r4,r12,#NA_V_CPU
  SHL r4,r4,2
  ADD r3,r3,r4
  ADDI r3,r3,8
  ST r3,r12,#NA_V_BASEEND
  ST r3,r12,#NA_V_SLITOFF
  MOVI r4,1
  ST r4,r12,#NA_V_FLAGS
  ST r0,r12,#NA_V_HMATOFF
  LD r5,r12,#NA_V_SLITN
  MUL r5,r5,r5
  ADDI r5,r5,1
  ADD r6,r3,r5
  LD r1,r12,#NA_V_HMAT
  CMP r1,r0
  JMP[EQ] @na_b_cap_ext
  MOVI r4,3
  ST r4,r12,#NA_V_FLAGS
  ADD r4,r3,r5
  ST r4,r12,#NA_V_HMATOFF
  LD r5,r12,#NA_V_SLITN
  MUL r5,r5,r5
  MOVI r4,5
  MUL r5,r5,r4
  ADDI r5,r5,1
  ADD r6,r6,r5
na_b_cap_ext:
  LD r7,r12,#NA_V_CAPOUT
  CMP r6,r7
  JMP[GT] @na_b_fail
  ; patch the header flags/offsets
  LD r1,r12,#NA_V_OUTTAB
  LD r2,r12,#NA_V_FLAGS
  ST r2,r1,5
  LD r2,r12,#NA_V_SLITOFF
  ST r2,r1,6
  LD r2,r12,#NA_V_HMATOFF
  ST r2,r1,7
  ; SLIT: N then N*N one-byte distances
  LD r1,r12,#NA_V_SLIT
  ADDI r1,r1,44
  LD r2,r12,#NA_V_OUTTAB
  LD r3,r12,#NA_V_SLITOFF
  ADD r2,r2,r3
  LD r3,r12,#NA_V_SLITN
  ST r3,r2,0
  ADDI r2,r2,1
  MUL r3,r3,r3
na_b_slit_copy:
  CMP r3,r0
  JMP[EQ] @na_b_slit_done
  LDB r4,r1,0
  ST r4,r2,0
  ADDI r1,r1,1
  ADDI r2,r2,1
  SUB r3,r3,r13
  JMP @na_b_slit_copy
na_b_slit_done:
  LD r1,r12,#NA_V_HMAT
  CMP r1,r0
  JMP[EQ] @na_b_ext_ok

  ; HMAT: N then N*N records {lat_lo,lat_hi,bw_lo,bw_hi,quality}
  LD r2,r12,#NA_V_OUTTAB
  LD r3,r12,#NA_V_HMATOFF
  ADD r7,r2,r3
  LD r6,r12,#NA_V_DUMP
  ST r7,r6,#NA_D_HB
  LD r3,r12,#NA_V_SLITN
  ST r3,r6,#NA_D_N
  ST r3,r7,0
  MOVI r4,5
  MUL r4,r3,r4
  MUL r4,r4,r3
  ADDI r7,r7,1
na_b_hzero:
  CMP r4,r0
  JMP[EQ] @na_b_hzero_done
  ST r0,r7,0
  ADDI r7,r7,1
  SUB r4,r4,r13
  JMP @na_b_hzero
na_b_hzero_done:
  ST r0,r6,#NA_D_SEEN
  LD r1,r12,#NA_V_HMAT
  ADDI r1,r1,4
  CALL @na_ld32
  ADD r9,r1,r0
  ST r9,r12,#NA_V_HLEN
  MOVI r3,40
  ST r3,r12,#NA_V_ENTRY
na_b_hentry:
  LD r3,r12,#NA_V_ENTRY
  LD r2,r12,#NA_V_HLEN
  CMP r3,r2
  JMP[GE] @na_b_hend
  SUB r4,r2,r3
  MOVI r5,8
  CMP r4,r5
  JMP[LT] @na_b_fail
  LD r1,r12,#NA_V_HMAT
  ADD r10,r1,r3
  LD r6,r12,#NA_V_DUMP
  ST r10,r6,#NA_D_ENT
  ADD r1,r10,r0
  ADDI r1,r1,4
  CALL @na_ld32
  ST r1,r6,#NA_D_ELEN
  MOVI r2,8
  CMP r1,r2
  JMP[LT] @na_b_fail
  LD r2,r12,#NA_V_HLEN
  LD r3,r12,#NA_V_ENTRY
  SUB r2,r2,r3
  CMP r1,r2
  JMP[GT] @na_b_fail
  LD r10,r6,#NA_D_ENT
  ADD r1,r10,r0
  CALL @na_ld16
  CMP r1,r0
  JMP[EQ] @na_b_hnext
  MOVI r2,1
  CMP r1,r2
  JMP[EQ] @na_b_htype1
  JMP @na_b_hnext

na_b_htype1:
  LD r6,r12,#NA_V_DUMP
  LD r10,r6,#NA_D_ENT
  ADD r1,r10,r0
  ADDI r1,r1,8
  LDB r1,r1,0
  MOVI r2,0xF
  BOOL.8 r1,r1,r2
  CMP r1,r0
  JMP[NE] @na_b_hnext
  ADD r1,r10,r0
  ADDI r1,r1,9
  LDB r1,r1,0
  MOVI r2,5
  CMP r1,r2
  JMP[GT] @na_b_fail
  ST r1,r12,#NA_V_DT
  ADD r1,r10,r0
  ADDI r1,r1,12
  CALL @na_ld32
  ST r1,r12,#NA_V_S
  LD r6,r12,#NA_V_DUMP
  LD r10,r6,#NA_D_ENT
  ADD r1,r10,r0
  ADDI r1,r1,16
  CALL @na_ld32
  ST r1,r12,#NA_V_T
  LD r6,r12,#NA_V_DUMP
  LD r10,r6,#NA_D_ENT
  ADD r1,r10,r0
  ADDI r1,r1,24
  CALL @na_ld64
  CMP r2,r0
  JMP[NE] @na_b_fail
  CMP r1,r0
  JMP[EQ] @na_b_fail
  ST r1,r12,#NA_V_BASELO
  ; length >= 32 + 4*s + 4*t + 2*s*t
  LD r1,r12,#NA_V_S
  LD r2,r12,#NA_V_T
  SHL r3,r1,2
  SHL r4,r2,2
  ADD r3,r3,r4
  MUL r1,r1,r2
  SHL r1,r1,1
  ADD r3,r3,r1
  ADDI r3,r3,32
  LD r6,r12,#NA_V_DUMP
  LD r4,r6,#NA_D_ELEN
  CMP r4,r3
  JMP[LT] @na_b_fail
  LD r10,r6,#NA_D_ENT
  LD r1,r12,#NA_V_S
  SHL r2,r1,2
  ADD r3,r10,r0
  ADDI r3,r3,32
  ST r3,r12,#NA_V_IPTR
  ADD r4,r3,r2
  ST r4,r6,#NA_D_TPTR
  LD r5,r12,#NA_V_T
  SHL r5,r5,2
  ADD r4,r4,r5
  ST r4,r6,#NA_D_VP
  ST r0,r6,#NA_D_I
na_b_hi:
  LD r6,r12,#NA_V_DUMP
  LD r1,r6,#NA_D_I
  LD r2,r12,#NA_V_S
  CMP r1,r2
  JMP[GE] @na_b_hidone
  LD r3,r12,#NA_V_IPTR
  SHL r4,r1,2
  ADD r1,r3,r4
  CALL @na_ld32
  ST r1,r6,#NA_D_INIT
  LD r2,r12,#NA_V_SLITN
  CMP r1,r2
  JMP[GE] @na_b_fail
  ST r0,r6,#NA_D_J
na_b_hj:
  LD r6,r12,#NA_V_DUMP
  LD r1,r6,#NA_D_J
  LD r2,r12,#NA_V_T
  CMP r1,r2
  JMP[GE] @na_b_hjdone
  LD r3,r6,#NA_D_TPTR
  SHL r4,r1,2
  ADD r1,r3,r4
  CALL @na_ld32
  ST r1,r6,#NA_D_TGT
  LD r2,r12,#NA_V_SLITN
  CMP r1,r2
  JMP[GE] @na_b_fail
  LD r1,r6,#NA_D_I
  LD r2,r12,#NA_V_T
  MUL r1,r1,r2
  LD r2,r6,#NA_D_J
  ADD r1,r1,r2
  SHL r1,r1,1
  LD r2,r6,#NA_D_VP
  ADD r1,r2,r1
  CALL @na_ld16
  ST r1,r6,#NA_D_VAL
  LD r1,r6,#NA_D_HB
  ADDI r1,r1,1
  LD r2,r6,#NA_D_INIT
  LD r3,r12,#NA_V_SLITN
  MUL r2,r2,r3
  LD r3,r6,#NA_D_TGT
  ADD r2,r2,r3
  MOVI r3,5
  MUL r2,r2,r3
  ADD r1,r1,r2
  ST r1,r6,#NA_D_SLOT
  ; field shift and quality
  LD r2,r12,#NA_V_DT
  MOVI r3,3
  CMP r2,r3
  JMP[LT] @na_b_hlat
  MOVI r3,2
  ST r3,r6,#NA_D_SHIFT
  MOVI r3,1
  LD r4,r12,#NA_V_DT
  MOVI r5,3
  CMP r4,r5
  JMP[EQ] @na_b_hq2
  MOVI r3,3
  JMP @na_b_hqset
na_b_hq2:
  MOVI r3,2
  JMP @na_b_hqset
na_b_hlat:
  ST r0,r6,#NA_D_SHIFT
  MOVI r3,1
  LD r4,r12,#NA_V_DT
  CMP r4,r0
  JMP[EQ] @na_b_hq2
  MOVI r5,1
  CMP r4,r5
  JMP[EQ] @na_b_hq3
  JMP @na_b_hqset
na_b_hq3:
  MOVI r3,3
na_b_hqset:
  ST r3,r6,#NA_D_NQ
  LD r4,r6,#NA_D_VAL
  MOVI r5,0xFFFF
  CMP r4,r5
  JMP[NE] @na_b_hprod
  LA r7,0xFFFFFFFF
  LA r8,0xFFFFFFFF
  MOVI r3,3
  ST r3,r6,#NA_D_NQ
  JMP @na_b_hstore
na_b_hprod:
  LD r5,r12,#NA_V_BASELO
  MUL r7,r4,r5
  MULHU r8,r4,r5
na_b_hstore:
  LD r1,r6,#NA_D_SLOT
  LD r2,r1,4
  LD r3,r6,#NA_D_SHIFT
  CMP r3,r0
  JMP[EQ] @na_b_heshift
  SHR r2,r2,2
na_b_heshift:
  MOVI r3,3
  BOOL.8 r2,r2,r3
  LD r3,r6,#NA_D_NQ
  CMP r3,r2
  JMP[LT] @na_b_hpair_next
  LD r3,r6,#NA_D_SHIFT
  CMP r3,r0
  JMP[NE] @na_b_hbw
  ST r7,r1,0
  ST r8,r1,1
  JMP @na_b_hq
na_b_hbw:
  ST r7,r1,2
  ST r8,r1,3
na_b_hq:
  LD r2,r1,4
  LD r3,r6,#NA_D_SHIFT
  CMP r3,r0
  JMP[NE] @na_b_hqb
  LA r3,0xFFFFFFFC
  BOOL.8 r2,r2,r3
  LD r3,r6,#NA_D_NQ
  BOOL.14 r2,r2,r3
  JMP @na_b_hqstore
na_b_hqb:
  LA r3,0xFFFFFFF3
  BOOL.8 r2,r2,r3
  LD r3,r6,#NA_D_NQ
  SHL r3,r3,2
  BOOL.14 r2,r2,r3
na_b_hqstore:
  ST r2,r1,4
na_b_hpair_next:
  LD r1,r6,#NA_D_J
  ADD r1,r1,r13
  ST r1,r6,#NA_D_J
  JMP @na_b_hj
na_b_hjdone:
  LD r1,r6,#NA_D_I
  ADD r1,r1,r13
  ST r1,r6,#NA_D_I
  JMP @na_b_hi
na_b_hidone:
  MOVI r1,1
  ST r1,r6,#NA_D_SEEN
  JMP @na_b_hnext
na_b_hnext:
  LD r3,r12,#NA_V_ENTRY
  LD r1,r12,#NA_V_HMAT
  ADD r1,r1,r3
  ADDI r1,r1,4
  CALL @na_ld32
  LD r3,r12,#NA_V_ENTRY
  ADD r3,r3,r1
  ST r3,r12,#NA_V_ENTRY
  JMP @na_b_hentry
na_b_hend:
  LD r6,r12,#NA_V_DUMP
  LD r1,r6,#NA_D_SEEN
  CMP r1,r0
  JMP[EQ] @na_b_fail
na_b_ext_ok:
  MOVI r1,0
  JMP @na_b_out
na_b_out:
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET
na_b_fail:
  LA r1,0xFFFFFFFF
  SUB r14,r14,r13
  LD r12,r14,0
  SUB r14,r14,r13
  LD r15,r14,0
  RET
