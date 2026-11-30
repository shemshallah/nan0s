/* builder.c - single-boot native tool-cache runner with a SHA-256 service.
 *
 * The tool guest is preloaded at 0x400000, its cache at 0x8000000 and masks
 * at MASK_BASE.  G is 0x200000; the architectural state lives at 0x8000.
 * OUTL/INL helper cells at 0x18000/0x18100 marshal EDX=port, EAX=value into
 * the SHA service; other ports pass through to real PIO.
 *
 * The translated blocks clobber rbx/rbp/r12-r15, so each block is called
 * through call_block (assembly at 0x50000), which preserves the C
 * dispatcher's callee-saved state.
 */
#include <stdint.h>

#define G          0x200000ULL
#define R          0x8000
#define FLAGM      0x8040
#define MASKM      0x80C0
#define XPC        0x80D4
#define HALTF      0x80D8
#define TRAPF      0x80DC
#ifndef GUEST_SRC
#define GUEST_SRC  0x400000ULL
#endif
#ifndef CACHE_BASE
#define CACHE_BASE 0x8000000ULL
#endif
#define SHA_FLAT   0x2000000ULL
#ifndef MASKM_VALUE
#define MASKM_VALUE 0x1FFFFFFu
#endif

#ifndef N_TOOL
#define N_TOOL 1006
#endif
#ifndef MASK_BASE
#define MASK_BASE 0x807DC00ULL
#endif

static inline void outb(uint16_t p, uint8_t v) { __asm__ volatile("outb %0,%1"::"a"(v),"Nd"(p)); }
static inline uint8_t inb(uint16_t p) { uint8_t v; __asm__ volatile("inb %1,%0":"=a"(v):"Nd"(p)); return v; }
static inline void outl(uint16_t p, uint32_t v) { __asm__ volatile("outl %0,%1"::"a"(v),"Nd"(p)); }
static inline uint32_t inl(uint16_t p) { uint32_t v; __asm__ volatile("inl %1,%0":"=a"(v):"Nd"(p)); return v; }

static void sputc(uint8_t c) {
    while ((inb(0x3FD) & 0x20) == 0) { }
    outb(0x3F8, c);
}
static void sputs(const char *s) { while (*s) sputc((uint8_t)*s++); }
static void sputhex(uint32_t v) {
    int i;
    for (i = 28; i >= 0; i -= 4) {
        uint32_t d = (v >> i) & 15;
        sputc((uint8_t)(d < 10 ? '0' + d : 'A' + d - 10));
    }
}
static void die(uint8_t code) {
    outb(0xF4, code);
    for (;;) __asm__ volatile("hlt");
}

static void *memset_(void *d, int c, uint32_t n) {
    uint8_t *p = (uint8_t *)d;
    while (n--) *p++ = (uint8_t)c;
    return d;
}
static void *memcpy_(void *d, const void *s, uint32_t n) {
    uint8_t *p = (uint8_t *)d; const uint8_t *q = (const uint8_t *)s;
    while (n--) *p++ = *q++;
    return d;
}

/* ---- SHA-256 ---------------------------------------------------------- */
static const uint32_t K[64] = {
 0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
 0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
 0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
 0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
 0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
 0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
 0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
 0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
};
static uint32_t ror(uint32_t x, uint32_t n) { return (x >> n) | (x << (32 - n)); }
static void sha_compress(uint32_t h[8], const uint8_t b[64]) {
    uint32_t w[64], a, bb, c, d, e, f, g, hh, i, t1, t2;
    for (i = 0; i < 16; i++)
        w[i] = ((uint32_t)b[4*i] << 24) | ((uint32_t)b[4*i+1] << 16) |
               ((uint32_t)b[4*i+2] << 8) | b[4*i+3];
    for (i = 16; i < 64; i++) {
        uint32_t s0 = ror(w[i-15],7) ^ ror(w[i-15],18) ^ (w[i-15] >> 3);
        uint32_t s1 = ror(w[i-2],17) ^ ror(w[i-2],19) ^ (w[i-2] >> 10);
        w[i] = w[i-16] + s0 + w[i-7] + s1;
    }
    a=h[0]; bb=h[1]; c=h[2]; d=h[3]; e=h[4]; f=h[5]; g=h[6]; hh=h[7];
    for (i = 0; i < 64; i++) {
        uint32_t S1 = ror(e,6) ^ ror(e,11) ^ ror(e,25);
        uint32_t ch = (e & f) ^ (~e & g);
        t1 = hh + S1 + ch + K[i] + w[i];
        uint32_t S0 = ror(a,2) ^ ror(a,13) ^ ror(a,22);
        uint32_t maj = (a & bb) ^ (a & c) ^ (bb & c);
        t2 = S0 + maj;
        hh=g; g=f; f=e; e=d+t1; d=c; c=bb; bb=a; a=t1+t2;
    }
    h[0]+=a; h[1]+=bb; h[2]+=c; h[3]+=d; h[4]+=e; h[5]+=f; h[6]+=g; h[7]+=hh;
}
static void sha256(const uint8_t *p, uint32_t len, uint8_t out[32]) {
    uint32_t h[8] = {0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,
                     0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19};
    uint64_t bits = (uint64_t)len * 8;
    uint8_t b[64];
    uint32_t i;
    while (len >= 64) { sha_compress(h, p); p += 64; len -= 64; }
    for (i = 0; i < 64; i++) b[i] = 0;
    for (i = 0; i < len; i++) b[i] = p[i];
    b[len] = 0x80;
    if (len >= 56) { sha_compress(h, b); for (i = 0; i < 64; i++) b[i] = 0; }
    for (i = 0; i < 8; i++) b[63-i] = (uint8_t)(bits >> (8*i));
    sha_compress(h, b);
    for (i = 0; i < 8; i++) {
        out[4*i] = (uint8_t)(h[i] >> 24); out[4*i+1] = (uint8_t)(h[i] >> 16);
        out[4*i+2] = (uint8_t)(h[i] >> 8); out[4*i+3] = (uint8_t)h[i];
    }
}

/* ---- SHA service ports ------------------------------------------------ */
static uint32_t sh_src, sh_len, sh_dst, sh_stat;
uint32_t sha_in(uint32_t port) {
    if (port == 0x4E1A) return sh_stat;
    return inl((uint16_t)port);
}
void sha_out(uint32_t port, uint32_t val) {
    if (port == 0x4E16) { sh_src = val; return; }
    if (port == 0x4E17) { sh_len = val; return; }
    if (port == 0x4E18) { sh_dst = val; return; }
    if (port == 0x4E19) {
        sh_stat = 0;
        if (val == 1 && sh_len > 0 && sh_len <= 0x800000) {
            const uint8_t *src = (const uint8_t *)(G + (uint64_t)sh_src * 8 + 2);
            uint8_t *flat = (uint8_t *)SHA_FLAT;
            uint8_t dg[32];
            uint32_t i;
            /* Gather four payload bytes per 8-byte NaN word. */
            for (i = 0; i < sh_len; i += 4) {
                flat[i + 0] = src[0];
                flat[i + 1] = src[1];
                flat[i + 2] = src[2];
                flat[i + 3] = src[3];
                src += 8;
            }
            sha256(flat, sh_len, dg);
            /* Digest words: four payload bytes per NaN word. */
            for (i = 0; i < 8; i++) {
                uint8_t *w = (uint8_t *)(G + (uint64_t)(sh_dst + i) * 8 + 2);
                w[0] = dg[4 * i + 0];
                w[1] = dg[4 * i + 1];
                w[2] = dg[4 * i + 2];
                w[3] = dg[4 * i + 3];
            }
            sh_stat = 1;
        }
        return;
    }
    outl((uint16_t)port, val);
}

/* Helper ABI is EDX=port, EAX=value (spec/CORE64.md). */
static void install_stubs(void) {
    uint8_t *p = (uint8_t *)0x18000;
    uint64_t fn = (uint64_t)&sha_in;
    p[0]=0x89; p[1]=0xD7;              /* mov edi,edx */
    p[2]=0x48; p[3]=0xB8;              /* movabs fn,rax */
    for (int i=0;i<8;i++) p[4+i]=(uint8_t)(fn>>(8*i));
    p[12]=0xFF; p[13]=0xE0;            /* jmp rax */
    p = (uint8_t *)0x18100;
    fn = (uint64_t)&sha_out;
    p[0]=0x89; p[1]=0xD7;              /* mov edi,edx */
    p[2]=0x89; p[3]=0xC6;              /* mov esi,eax */
    p[4]=0x48; p[5]=0xB8;
    for (int i=0;i<8;i++) p[6+i]=(uint8_t)(fn>>(8*i));
    p[14]=0xFF; p[15]=0xE0;            /* jmp rax */
}

typedef void (*call_block_fn)(uint64_t fn);
#define CALL_BLOCK ((call_block_fn)0x50000)

static void run_cache(uint64_t cache, uint64_t mask_base, uint32_t n,
                      uint64_t guest_src) {
    volatile uint32_t *xpc = (uint32_t *)XPC;
    volatile uint32_t *halt = (uint32_t *)HALTF;
    volatile uint32_t *trap = (uint32_t *)TRAPF;
    volatile uint32_t *flagm = (uint32_t *)FLAGM;
    const uint8_t *masks = (const uint8_t *)mask_base;
    uint32_t pc, m;
    memcpy_((void *)G, (const void *)guest_src, n * 8);
    memset_((void *)R, 0, 0x100);
    *(volatile uint32_t *)MASKM = MASKM_VALUE;
    *flagm = 1;
    *xpc = 0; *halt = 0; *trap = 0;
    for (;;) {
        if (*halt) break;
        pc = *xpc;
        if (pc >= n) {
            sputs("!PC "); sputhex(pc); sputc('\n'); die(0x12);
        }
        m = masks[pc];
        if (m != 0xFF && (m & *flagm) == 0) {
            *xpc = pc + 1;
            continue;
        }
        CALL_BLOCK(cache + (uint64_t)pc * 512);
        if (*trap) {
            sputs("!TRAP "); sputhex(*trap); sputc('\n'); die(0x13);
        }
    }
}

#ifdef SUPERVISOR

#ifndef NHOST_CACHE
#define NHOST_CACHE   0x2000000ULL
#endif
#ifndef NHOST_MASKS
#define NHOST_MASKS   0x2236800ULL
#endif
#ifndef NHOST_N
#define NHOST_N       4532
#endif
#ifndef NHOST_GUEST
#define NHOST_GUEST   0x10000000ULL
#endif
#ifndef NANPACK_CACHE
#define NANPACK_CACHE 0x8000000ULL
#endif
#ifndef NANPACK_MASKS
#define NANPACK_MASKS 0x804C200ULL
#endif
#ifndef NANPACK_N
#define NANPACK_N     609
#endif
#ifndef NANPACK_GUEST
#define NANPACK_GUEST 0x10010000ULL
#endif
#ifndef NANSIGN_CACHE
#define NANSIGN_CACHE 0x9000000ULL
#endif
#ifndef NANSIGN_MASKS
#define NANSIGN_MASKS 0x907DC00ULL
#endif
#ifndef NANSIGN_N
#define NANSIGN_N     1006
#endif
#ifndef NANSIGN_GUEST
#define NANSIGN_GUEST 0x10020000ULL
#endif
#ifndef GOLD_LEN
#define GOLD_LEN      60736u
#endif

#define NPK_HDR_LBA    1000u
#define NPK_GOLD_LBA   1001u
#ifndef NPK_GUEST_LBA
#define NPK_GUEST_LBA  4096u
#endif

static inline void outw(uint16_t p, uint16_t v) { __asm__ volatile("outw %0,%1"::"a"(v),"Nd"(p)); }
static inline uint16_t inw(uint16_t p) { uint16_t v; __asm__ volatile("inw %1,%0":"=a"(v):"Nd"(p)); return v; }

static int ata_wait(void) {
    uint32_t i;
    for (i = 0; i < 2000000; i++) {
        uint8_t st = inb(0x1F7);
        if (st & 0x80) continue;
        if (st & 0x01) return -1;
        if (st & 0x08) return 0;
    }
    return -1;
}

static void ata_write(uint32_t lba, const uint8_t *buf) {
    uint32_t i;
    while (inb(0x1F7) & 0x80) { }
    outb(0x1F6, (uint8_t)(0xE0 | ((lba >> 24) & 0x0F)));
    outb(0x1F2, 1);
    outb(0x1F3, (uint8_t)(lba & 0xFF));
    outb(0x1F4, (uint8_t)((lba >> 8) & 0xFF));
    outb(0x1F5, (uint8_t)((lba >> 16) & 0xFF));
    outb(0x1F7, 0x30);
    if (ata_wait() != 0) { sputs("!AW\n"); die(0x30); }
    for (i = 0; i < 256; i++)
        outw(0x1F0, (uint16_t)(buf[2*i] | ((uint16_t)buf[2*i+1] << 8)));
    while (inb(0x1F7) & 0x80) { }
}

static void ata_read(uint8_t drive, uint32_t lba, uint8_t *buf) {
    uint32_t i;
    while (inb(0x1F7) & 0x80) { }
    outb(0x1F6, (uint8_t)(drive | ((lba >> 24) & 0x0F)));
    outb(0x1F2, 1);
    outb(0x1F3, (uint8_t)(lba & 0xFF));
    outb(0x1F4, (uint8_t)((lba >> 8) & 0xFF));
    outb(0x1F5, (uint8_t)((lba >> 16) & 0xFF));
    outb(0x1F7, 0x20);
    if (ata_wait() != 0) { sputs("!AR\n"); die(0x31); }
    for (i = 0; i < 256; i++) {
        uint16_t w = inw(0x1F0);
        buf[2*i] = (uint8_t)w;
        buf[2*i+1] = (uint8_t)(w >> 8);
    }
}

/* Text writer: NPK1 guest word lines, four payload bytes per NaN word. */
static uint8_t tw_buf[512];
static uint32_t tw_lba, tw_off, tw_len;
static const char hexd[] = "0123456789ABCDEF";

static void tw_flush(void) {
    if (tw_off) {
        while (tw_off < 512) tw_buf[tw_off++] = 0;
        ata_write(tw_lba++, tw_buf);
        tw_off = 0;
    }
}
static void tw_char(char c) {
    if (tw_off == 512) { ata_write(tw_lba++, tw_buf); tw_off = 0; }
    tw_buf[tw_off++] = (uint8_t)c;
    tw_len++;
}
static void tw_hex(uint32_t v, int digits) {
    int i;
    for (i = digits - 1; i >= 0; i--) tw_char(hexd[(v >> (4*i)) & 15]);
}
static void tw_word(const uint8_t *w) {
    tw_hex(*(const uint16_t *)(w + 6), 4);
    tw_char('_');
    tw_hex(*(const uint32_t *)(w + 2), 8);
    tw_char('_');
    tw_hex(*(const uint16_t *)(w + 0), 4);
    tw_char('\n');
}

static uint32_t hdr_append_u32(uint8_t *h, uint32_t off, uint32_t v) {
    char tmp[12];
    int n = 0;
    if (v == 0) tmp[n++] = '0';
    while (v) { tmp[n++] = (char)('0' + (v % 10)); v /= 10; }
    while (n) h[off++] = (uint8_t)tmp[--n];
    return off;
}

static void supervisor_main(void) {
    uint32_t i, n, err, mir, glen, off;
    uint8_t hdr[512];
    uint8_t mb[512];

    install_stubs();
    sputs("SUPERVISOR\n");

    run_cache(NHOST_CACHE, NHOST_MASKS, NHOST_N, NHOST_GUEST);
    n   = *(volatile uint32_t *)(G + 6273ULL * 8 + 2);   /* V_IDX */
    err = *(volatile uint32_t *)(G + 6279ULL * 8 + 2);   /* V_ERR */
    mir = *(volatile uint32_t *)(G + 6280ULL * 8 + 2);   /* V_MIRR */
    sputs("NHOST "); sputhex(n);
    sputs(" err "); sputhex(err);
    sputs(" mir "); sputhex(mir); sputc('\n');
    if (n == 0 || n > 600000 || err || mir) die(0x20);

    tw_lba = NPK_GUEST_LBA;
    tw_off = 0;
    tw_len = 0;
    for (i = 0; i < n; i++)
        tw_word((const uint8_t *)(G + (0x17C000ULL + i) * 8));
    glen = tw_len;
    tw_flush();
    sputs("TEXT "); sputhex(glen); sputc('\n');

    for (i = 0; i < 512; i++) hdr[i] = 0;
    off = 0;
    hdr[off++] = 'N'; hdr[off++] = 'P'; hdr[off++] = 'K'; hdr[off++] = '1';
    hdr[off++] = ' ';
    off = hdr_append_u32(hdr, off, NPK_GOLD_LBA);
    hdr[off++] = ' ';
    off = hdr_append_u32(hdr, off, GOLD_LEN);
    hdr[off++] = ' ';
    off = hdr_append_u32(hdr, off, NPK_GUEST_LBA);
    hdr[off++] = ' ';
    off = hdr_append_u32(hdr, off, glen);
    hdr[off++] = '\n';
    ata_write(NPK_HDR_LBA, hdr);

    sputs("PACK\n");
    run_cache(NANPACK_CACHE, NANPACK_MASKS, NANPACK_N, NANPACK_GUEST);
    sputs("SIGN\n");
    run_cache(NANSIGN_CACHE, NANSIGN_MASKS, NANSIGN_N, NANSIGN_GUEST);

    ata_read(0xF0, 120, mb);
    if (mb[0] != 'N' || mb[1] != 'M' || mb[2] != 'A' || mb[3] != 'N') {
        sputs("!MAN\n");
        die(0x21);
    }
    sputs("SUP DONE\n");
    outb(0xF4, 0x10);
    for (;;) __asm__ volatile("hlt");
}

#endif /* SUPERVISOR */

__attribute__((section(".text.builder_main")))
void builder_main(void) {
    install_stubs();
#ifdef SUPERVISOR
    supervisor_main();
#else
    sputs("BUILDER\n");
    run_cache(CACHE_BASE, MASK_BASE, (uint32_t)N_TOOL, GUEST_SRC);
    outb(0xF4, 0x10);
    for (;;) __asm__ volatile("hlt");
#endif
}
