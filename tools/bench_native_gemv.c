/* bench_native_gemv.c - dev benchmark: run the emitted A64 Q4/Q8 GEMV
 * kernels natively on the host CPU over the packed SmolLM2 arena.
 * Not part of the product path. */
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include <pthread.h>
#include <sys/mman.h>
#include <time.h>
#include "kernels.h"

extern void bench_call(const void *code, uint64_t base, uint32_t *regs);

static double now(void) {
  struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec + ts.tv_nsec / 1e9;
}
static void *fixmap(uintptr_t addr, size_t len, int prot) {
  void *p = mmap((void *)addr, len, prot,
                 MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE, -1, 0);
  if (p == MAP_FAILED) { perror("mmap"); exit(1); }
  return p;
}
struct job { const uint32_t *q4, *q8, *q41; unsigned limit; int trace; };

static void *run(void *arg) {
  struct job *j = arg;
  const uint64_t ARENA = 0x50000000ULL, OUT = 0x30000000ULL;
  uint32_t regs[16] = {0};
  double best = 1e9;
  for (int it = 0; it < 5; it++) {
    double t0 = now();
    for (unsigned i = 0; i < j->limit; i++) {
      if (j->trace) fprintf(stderr, "entry %u off=%x rows=%u chunks=%u kind=%u\n",
                            i, ents[i].off, ents[i].rows, ents[i].chunks, ents[i].kind);
      regs[1] = (uint32_t)(ARENA + ents[i].off);
      regs[3] = ents[i].rows;
      regs[4] = ents[i].chunks;
      regs[5] = 0;
      const uint32_t *code = ents[i].kind == 1 ? j->q8 : ents[i].kind == 2 ? j->q41 : j->q4;
      bench_call(code, OUT, regs);
      if (j->trace) fprintf(stderr, "ok %u\n", i);
    }
    double dt = now() - t0;
    if (dt < best) best = dt;
    fprintf(stderr, "iter %d: %.3f ms\n", it, dt * 1e3);
  }
  printf("native matmul: %.3f ms  (%.1f tok/s matmul-only, %u entries)\n",
         best * 1e3, 1.0 / best, j->limit);
  return NULL;
}
int main(int argc, char **argv) {
  if (argc < 2) { fprintf(stderr, "usage: %s full_arena.bin [max_entries] [trace]\n", argv[0]); return 2; }
  unsigned limit = argc > 2 ? (unsigned)strtoul(argv[2], NULL, 0) : NENTS;
  int trace = argc > 3;
  if (limit > NENTS) limit = NENTS;
  const uint64_t ARENA = 0x50000000ULL, ACTS = 0x43B00000ULL;
  const size_t ALEN = 107606016;
  fixmap(ARENA, ALEN, PROT_READ | PROT_WRITE);
  fixmap(ACTS, 0x10000, PROT_READ | PROT_WRITE);
  fixmap(0x30000000ULL, 0x100000, PROT_READ | PROT_WRITE);
  int fd = open(argv[1], O_RDONLY);
  if (fd < 0) { perror(argv[1]); return 1; }
  size_t got = 0;
  while (got < ALEN) {
    ssize_t n = read(fd, (void *)(ARENA + got), ALEN - got);
    if (n <= 0) { perror("read"); return 1; }
    got += (size_t)n;
  }
  close(fd);
  uint32_t *code = mmap(NULL, 0x10000, PROT_READ | PROT_WRITE | PROT_EXEC,
                        MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (code == MAP_FAILED) { perror("code mmap"); return 1; }
  memcpy(code, q4_code, sizeof q4_code);
  uint32_t *q8 = code + (sizeof q4_code + 3) / 4;
  memcpy(q8, q8_code, sizeof q8_code);
  uint32_t *q41 = q8 + (sizeof q8_code + 3) / 4;
  memcpy(q41, q41_code, sizeof q41_code);
  __builtin___clear_cache((char *)code, (char *)code + 0x10000);
  struct job j = { code, q8, q41, limit, trace };
  pthread_t th;
  pthread_attr_t at;
  pthread_attr_init(&at);
  pthread_attr_setstacksize(&at, 1 << 20);
  if (pthread_create(&th, &at, run, &j)) { perror("pthread"); return 1; }
  pthread_join(th, NULL);
  return 0;
}
