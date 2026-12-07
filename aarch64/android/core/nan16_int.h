/* nan16_int.h - private state of the NaN16 core (not part of the public API). */
#ifndef NAN16_INT_H
#define NAN16_INT_H
#include "nan16.h"
#include <stdlib.h>
#include <string.h>
#include <stdio.h>

/* Default guest memory: 32M words = 256 MiB of raw 8-byte words, i.e. a
   128 MiB byte address space for guest C programs.  A VM may be created with
   any power-of-two word count from NAN_MIN_WORDS up to 2^28 words
   (spec/NANVM_SPEC.md §3-§4); the mask is kept in nan_vm, not baked in. */
#ifndef NAN_WORDS
#define NAN_WORDS 0x2000000u
#endif
#define NAN_MIN_WORDS 0x10000u
#define NAN_VRAM  (16u << 20)
#define NAN_SER_CAP 262144u

static const uint16_t NAN_HEADS[4] = {0x7FF1, 0xFFF1, 0x7FF8, 0xFFF8};
static inline int nan_hvalid(uint32_t h) { return (h & 0x7FF0) == 0x7FF0 && ((h & 15) == 1 || (h & 15) == 8); }
static inline uint32_t nan_hcls(uint32_t h) { return ((h >> 2) & 2) | (h >> 15); }
/* raw word: b0-1 FAR head (BE), b2-5 payload (LE), b6-7 NEAR head (LE); stored as the LE u64 of those bytes */
static inline uint64_t nan_mkword(uint32_t payload, int n) {
  uint32_t far = NAN_HEADS[n & 3], near = NAN_HEADS[(n >> 2) & 3];
  return (uint64_t)(far >> 8) | ((uint64_t)(far & 0xFF) << 8) | ((uint64_t)payload << 16) | ((uint64_t)near << 48);
}
static inline uint32_t nan_far(uint64_t w) { return (uint32_t)(((w & 0xFF) << 8) | ((w >> 8) & 0xFF)); }
static inline uint32_t nan_near(uint64_t w) { return (uint32_t)(w >> 48); }

typedef struct {
  uint8_t *mem; size_t size; int fd;      /* one of mem / fd */
  uint8_t err, count, lba[3], drive, status, cmd;
  uint16_t buf[256]; int pos, mode;       /* mode 0 idle, 1 reading, 2 writing */
  uint32_t lba_cur; int remain;
} nan_ata;

struct nan_vm {
  uint32_t r[16], pc; uint32_t code_len; int k, halted; uint64_t steps; uint32_t ms;
  uint8_t vreg[16][64];        /* 512-bit abstract vectors, lane views below */
  uint64_t *mem; uint32_t mem_words, mem_mask; uint8_t mem_mmap; uint8_t *vram;
  uint64_t *addr_bank; uint32_t addr_h; uint8_t addr_bank_mmap;
  uint16_t cells[2000];
  int vmode; uint32_t fbw, fbh, fbtot;
  uint8_t dac[256][3]; int dac_loaded, dac_wi, dac_wp, dac_ri, dac_rp;
  uint8_t ring[16]; int rhead, rtail, rawkb, shift, caps, e0;
  char trap[24];
  char *ser; size_t ser_h, ser_t;
  uint32_t pit_div; int pit_phase; uint8_t p61, pit_ctl; uint32_t pci_addr; uint8_t retrace;
  nan_ata ata;
  uint32_t dirty, frame, tick_last, tick_same;
  /* Kernel ABI v0.1 state (spec/KERNEL_ABI.md). */
  uint32_t kentry, kframe, ktimer, ktimer_left;
  uint32_t kstack, kregions, ktcb, kdata;
  uint32_t kin, ktimer_pending, ktrap_pending;
  nan_trace_fn trace; void *trace_ctx;
  nan_port_fn portlog; void *portlog_ctx;
  int load_err;
};

void nan_dev_reset(nan_vm *v);
/* ADDRH bank selector: 0 = main memory, 1..4 = 64 MiB banks, >=5 traps. */
int  nan_addr_set(nan_vm *v, uint32_t bank);
uint32_t nan_addr_get(const nan_vm *v);
void nan_ser_putc(nan_vm *v, uint8_t c);
uint32_t nan_port_in(nan_vm *v, uint32_t port, int size);
void nan_port_out(nan_vm *v, uint32_t port, uint32_t val, int size);
int  nan_ring_pop(nan_vm *v);               /* -1 when empty */
void nan_ring_push(nan_vm *v, uint8_t c);
void nan_vga_default(uint8_t t[256][3]);
#endif
