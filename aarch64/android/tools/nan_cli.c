/* nan_cli - run a NaN16 image headless. See docs/DESIGN.md. */
#include "../core/nan16.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <signal.h>
#include <time.h>
#include <sys/mman.h>
#ifndef MAP_FIXED_NOREPLACE
#define MAP_FIXED_NOREPLACE 0x100000
#endif

static volatile sig_atomic_t stop_requested;
static volatile sig_atomic_t dump_requested;
static void request_stop(int sig) { (void)sig; stop_requested = 1; }
static void request_dump(int sig) { (void)sig; dump_requested = 1; }
static double monotonic_seconds(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec + (double)ts.tv_nsec / 1e9;
}
static int write_state_file(const nan_vm *v, const char *path) {
  size_t len = nan_state_size(v);
  uint8_t *buf;
  char *tmp;
  FILE *f;
  int ok = 0;
  if (!len) return -1;
  buf = (uint8_t *)malloc(len);
  tmp = (char *)malloc(strlen(path) + 5);
  if (!buf || !tmp) { free(buf); free(tmp); return -1; }
  if (nan_save_state(v, buf, len) != len) goto done;
  sprintf(tmp, "%s.tmp", path);
  f = fopen(tmp, "wb");
  if (!f) goto done;
  if (fwrite(buf, 1, len, f) == len) { fflush(f); ok = 1; }
  if (fclose(f) != 0) ok = 0;
  if (ok && rename(tmp, path) != 0) ok = 0;
  if (!ok) remove(tmp);
done:
  free(buf); free(tmp);
  return ok ? 0 : -1;
}
static uint8_t *slurp(const char *p, size_t *n) {
  FILE *f = fopen(p, "rb"); if (!f) return NULL;
  fseek(f, 0, SEEK_END); long l = ftell(f); fseek(f, 0, SEEK_SET);
  uint8_t *b = (uint8_t *)malloc((size_t)l + 1); if (!b || fread(b, 1, (size_t)l, f) != (size_t)l) { fclose(f); return NULL; }
  fclose(f); b[l] = 0; *n = (size_t)l; return b;
}
static int keycode(const char *t) {
  static const struct { const char *n; int c; } k[] = {{"ESC",27},{"ENTER",13},{"TAB",9},{"BS",8},{"SPACE",32},{"COMMA",','},
    {"F1",0x101},{"F2",0x102},{"F3",0x103},{"F4",0x104},{"F5",0x105},{"F6",0x106},{"F7",0x107},{"F8",0x108},
    {"UP",NANK_UP},{"DOWN",NANK_DOWN},{"LEFT",NANK_LEFT},{"RIGHT",NANK_RIGHT},{"HOME",NANK_HOME},{"END",NANK_END},
    {"PGUP",NANK_PGUP},{"PGDN",NANK_PGDN},{"INS",NANK_INS},{"DEL",NANK_DEL}};
  for (size_t i = 0; i < sizeof k / sizeof k[0]; i++) if (!strcmp(t, k[i].n)) return k[i].c;
  if (t[0] == '#' && t[1] && t[2] && !t[3]) {
    char *e = NULL; unsigned long v = strtoul(t + 1, &e, 16);
    if (e && !*e && v < 256) return (int)v;
  }
  return t[1] ? -1 : (unsigned char)t[0];
}
static void drain(nan_vm *v, int echo) {
  char b[512]; size_t n; while ((n = nan_serial_read(v, b, sizeof b))) if (echo) fwrite(b, 1, n, stdout);
}
static uint8_t *build_training_guest(size_t *len) {
  const char *cmd = access("tools/nmk.awk", R_OK) == 0
      ? "awk -f tools/nmk.awk -v CMD=emit src/training/n16_train.nas"
      : "awk -f ../../tools/nmk.awk -v CMD=emit ../../src/training/n16_train.nas";
  FILE *p = popen(cmd, "r");
  if (!p) return NULL;
  size_t cap = 65536, n = 0;
  uint8_t *b = (uint8_t *)malloc(cap);
  if (!b) { pclose(p); return NULL; }
  for (;;) {
    if (n == cap) {
      if (cap >= 4u * 1024u * 1024u) { free(b); pclose(p); return NULL; }
      cap *= 2;
      uint8_t *next = (uint8_t *)realloc(b, cap);
      if (!next) { free(b); pclose(p); return NULL; }
      b = next;
    }
    size_t got = fread(b + n, 1, cap - n, p);
    n += got;
    if (got == 0) break;
  }
  int status = pclose(p);
  if (status != 0 || n == 0) { free(b); return NULL; }
  *len = n;
  return b;
}
static uint32_t words_for_mb(unsigned long mb) {
  unsigned long long bytes = (unsigned long long)mb * 1024ull * 1024ull;
  unsigned long long want = (bytes + 3ull) / 4ull;
  uint32_t p = 0x10000u;
  while ((unsigned long long)p < want && p < 0x10000000u) p <<= 1;
  return p;
}
/* Guest console control block written by the NaN16 libc:
   0x03EFF000 stdout ptr, +4 len, +8 stderr ptr, +12 len. */
static void dump_guest_console(nan_vm *v, uint32_t ctl, const char *path)
{
  uint32_t ptr, len;
  uint8_t *buf;
  FILE *f;
  if (!path) return;
  ptr = (uint32_t)(nan_word(v, ctl >> 2) >> 16);
  len = (uint32_t)(nan_word(v, (ctl + 4) >> 2) >> 16);
  if (!ptr || !len || len > (64u << 20)) return;
  buf = (uint8_t *)malloc(len);
  if (!buf) return;
  if (nan_read_bytes(v, ptr, buf, len) == 0) {
    f = fopen(path, "wb");
    if (f) { fwrite(buf, 1, len, f); fclose(f); }
    else perror(path);
  }
  free(buf);
}

int main(int argc, char **argv) {
  const char *vga = NULL, *img = NULL, *keys = NULL, *ppm = NULL, *disk = NULL, *peek = NULL, *state_out = NULL, *corpus = NULL, *candidate_out = NULL, *guest_stdout = NULL, *guest_stderr = NULL, *guest_script = NULL, *checkpoint = NULL; uint64_t steps = 50000000ull, per_ms = 1000; int endless = 0, checkpoint_every = 60;
  struct { unsigned long addr, len, off; int keep, words; const char *file; } maps[8], zeros[8], loads[8], loadb[8], dumps[8]; int nloadb = 0, ndumps = 0;
  int nmaps = 0, nzeros = 0, nloads = 0;
  unsigned long mem_mb = 0;
  int train_mode = 0;
  int dump_text = 0, serial = 0, trim = 1;
  for (int i = 1; i < argc; i++) {
    if (!strcmp(argv[i], "--img") && i + 1 < argc) img = argv[++i];
    else if (!strcmp(argv[i], "--nannet-train")) { train_mode = 1; if (i + 1 < argc && argv[i + 1][0] != '-') corpus = argv[++i]; }
    else if (!strcmp(argv[i], "--corpus") && i + 1 < argc) { train_mode = 1; corpus = argv[++i]; }
    else if (!strcmp(argv[i], "--candidate-out") && i + 1 < argc) candidate_out = argv[++i];
    else if (!strcmp(argv[i], "--mem") && i + 1 < argc) mem_mb = strtoul(argv[++i], NULL, 0);
    else if (!strcmp(argv[i], "--steps") && i + 1 < argc) {
      const char *a = argv[++i];
      if (!strcmp(a, "unlimited") || !strcmp(a, "none") || !strcmp(a, "0")) endless = 1;
      else steps = strtoull(a, 0, 0);
    }
    else if (!strcmp(argv[i], "--checkpoint") && i + 1 < argc) checkpoint = argv[++i];
    else if (!strcmp(argv[i], "--checkpoint-every") && i + 1 < argc) checkpoint_every = atoi(argv[++i]);
    else if (!strcmp(argv[i], "--keys") && i + 1 < argc) keys = argv[++i];
    else if (!strcmp(argv[i], "--dump-ppm") && i + 1 < argc) ppm = argv[++i];
    else if (!strcmp(argv[i], "--dump-vga") && i + 1 < argc) vga = argv[++i];
    else if (!strcmp(argv[i], "--disk") && i + 1 < argc) disk = argv[++i];
    else if (!strcmp(argv[i], "--peek") && i + 1 < argc) peek = argv[++i];
    else if (!strcmp(argv[i], "--dump-words") && i + 1 < argc) {
      const char *s = argv[++i]; char *e; unsigned long a = strtoul(s, &e, 0);
      if (e == s || *e != ':' || ndumps >= 8) { fprintf(stderr, "dump-words: expected ADDR:COUNT:FILE\n"); return 2; }
      { char *e2; unsigned long n = strtoul(e + 1, &e2, 0); if (e2 == e + 1 || *e2 != ':') { fprintf(stderr, "dump-words: expected ADDR:COUNT:FILE\n"); return 2; }
        dumps[ndumps].addr = a; dumps[ndumps].len = n; dumps[ndumps].off = 0;
        dumps[ndumps].keep = 0; dumps[ndumps].words = 1; dumps[ndumps].file = e2 + 1; ndumps++; }
    }
    else if (!strcmp(argv[i], "--dump-bytes") && i + 1 < argc) {
      const char *s = argv[++i]; char *e; unsigned long a = strtoul(s, &e, 0);
      if (e == s || *e != ':' || ndumps >= 8) { fprintf(stderr, "dump-bytes: expected ADDR:LEN:FILE\n"); return 2; }
      { char *e2; unsigned long n = strtoul(e + 1, &e2, 0); if (e2 == e + 1 || *e2 != ':') { fprintf(stderr, "dump-bytes: expected ADDR:LEN:FILE\n"); return 2; }
        dumps[ndumps].addr = a; dumps[ndumps].len = n; dumps[ndumps].off = 0; dumps[ndumps].keep = 0; dumps[ndumps].words = 0;
        dumps[ndumps].file = e2 + 1;
        { char *e3 = strchr(e2 + 1, ':');
          if (e3) { *e3 = 0; dumps[ndumps].off = strtoul(e3 + 1, NULL, 0);
            { char *e4 = strchr(e3 + 1, ':');
              if (e4) { *e4 = 0; dumps[ndumps].keep = 1; } } } }
        ndumps++; }
    }
    else if (!strcmp(argv[i], "--guest-stdout") && i + 1 < argc) guest_stdout = argv[++i];
    else if (!strcmp(argv[i], "--guest-stderr") && i + 1 < argc) guest_stderr = argv[++i];
    else if (!strcmp(argv[i], "--guest-script") && i + 1 < argc) guest_script = argv[++i];
    else if (!strcmp(argv[i], "--state-out") && i + 1 < argc) state_out = argv[++i];
    else if (!strcmp(argv[i], "--clock") && i + 1 < argc) { const char *c = argv[++i]; if (!strncmp(c, "steps:", 6)) per_ms = strtoull(c + 6, 0, 0); }
    else if (!strcmp(argv[i], "--map-file") && i + 1 < argc) {
      const char *s = argv[++i]; char *e; unsigned long a = strtoul(s, &e, 0);
      if (e == s || *e != ':' || nmaps >= 8) { fprintf(stderr, "map-file: expected ADDR:FILE\n"); return 2; }
      maps[nmaps].addr = a; maps[nmaps].file = e + 1; maps[nmaps].len = 0; nmaps++;
    }
    else if (!strcmp(argv[i], "--map-zero") && i + 1 < argc) {
      const char *s = argv[++i]; char *e; unsigned long a = strtoul(s, &e, 0);
      if (e == s || *e != ':' || nzeros >= 8) { fprintf(stderr, "map-zero: expected ADDR:LEN\n"); return 2; }
      { char *e2; unsigned long n = strtoul(e + 1, &e2, 0); if (e2 == e + 1) { fprintf(stderr, "map-zero: bad length\n"); return 2; }
        zeros[nzeros].addr = a; zeros[nzeros].len = n; zeros[nzeros].file = NULL; nzeros++; }
    }
    else if (!strcmp(argv[i], "--load-bytes") && i + 1 < argc) {
      const char *s = argv[++i]; char *e; unsigned long a = strtoul(s, &e, 0);
      if (e == s || *e != ':' || nloadb >= 8) { fprintf(stderr, "load-bytes: expected ADDR:FILE\n"); return 2; }
      loadb[nloadb].addr = a; loadb[nloadb].file = e + 1; loadb[nloadb].len = 0; nloadb++;
    }
    else if (!strcmp(argv[i], "--load-words") && i + 1 < argc) {
      const char *s = argv[++i]; char *e; unsigned long a = strtoul(s, &e, 0);
      if (e == s || *e != ':' || nloads >= 8) { fprintf(stderr, "load-words: expected ADDR:FILE\n"); return 2; }
      loads[nloads].addr = a; loads[nloads].file = e + 1; loads[nloads].len = 0; nloads++;
    }
    else if (!strcmp(argv[i], "--dump-text")) dump_text = 1;
    else if (!strcmp(argv[i], "--no-trim")) trim = 0;
    else if (!strcmp(argv[i], "--serial")) serial = 1;
    else { fprintf(stderr, "usage: nan_cli [--img f] [--mem MB] [--nannet-train [corpus.txt]] [--candidate-out state.nan1] [--state-out state.nan1] [--steps N] [--keys \"1,ESC,~,@5000000\"] [--serial] [--dump-text] [--dump-ppm f] [--peek ADDR[:LEN]] [--dump-bytes ADDR:LEN:FILE[:OFFSET]] [--dump-words ADDR:COUNT:FILE] [--guest-stdout FILE] [--guest-stderr FILE] [--guest-script PATH] [--checkpoint FILE] [--checkpoint-every S] [--disk f] [--clock steps:N] [--map-file ADDR:FILE] [--map-zero ADDR:LEN] [--load-words ADDR:FILE] [--load-bytes ADDR:FILE]\n"); return 2; }
  }
  if (!img && !train_mode) { fprintf(stderr, "need --img or --nannet-train\n"); return 2; }
  size_t len = 0;
  uint8_t *data = (!img && train_mode) ? build_training_guest(&len) : slurp(img, &len);
  if (!data) { perror(img ? img : "NaN16 training guest"); return 1; }
  if (mem_mb == 0) mem_mb = 128;          /* default: 128 MiB C payload (32M words) */
  nan_vm *v = nan_create_words(words_for_mb(mem_mb));
  if (!v) { fprintf(stderr, "out of memory (mem=%lu MB)\n", mem_mb); return 1; }
  const char *kind; if (nan_load_auto(v, data, len, &kind)) { fprintf(stderr, "cannot load %s (text error line %d)\n", img ? img : "<built trainer>", nan_load_error(v)); return 1; }

  for (int i = 0; i < nmaps; i++) {
    int fd = open(maps[i].file, O_RDONLY);
    struct stat st;
    if (fd < 0 || fstat(fd, &st) || st.st_size <= 0) {
      if (fd >= 0) close(fd);
      perror(maps[i].file); return 1;
    }
    void *p = mmap((void *)maps[i].addr, (size_t)st.st_size,
                   PROT_READ | PROT_WRITE,
                   MAP_PRIVATE | MAP_FIXED_NOREPLACE, fd, 0);
    close(fd);
    if (p == MAP_FAILED) { perror("map-file"); return 1; }
  }
  for (int i = 0; i < nzeros; i++) {
    void *p = mmap((void *)zeros[i].addr, (size_t)zeros[i].len,
                   PROT_READ | PROT_WRITE,
                   MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED_NOREPLACE, -1, 0);
    if (p == MAP_FAILED) { perror("map-zero"); return 1; }
  }
  for (int i = 0; i < nloads; i++) {
    size_t n = 0; uint8_t *b = slurp(loads[i].file, &n);
    if (!b) { perror(loads[i].file); return 1; }
    if ((n & 7u) != 0 || nan_write_words_raw(v, (uint32_t)loads[i].addr, b, n / 8) != 0) {
      fprintf(stderr, "load-words: %s must be 8-byte words and fit guest memory\n", loads[i].file);
      free(b); return 1;
    }
    free(b);
  }

  for (int i = 0; i < nloadb; i++) {
    size_t n = 0; uint8_t *b = slurp(loadb[i].file, &n);
    if (!b || nan_write_bytes(v, (uint32_t)loadb[i].addr, b, n) != 0) {
      fprintf(stderr, "load-bytes: %s failed\n", loadb[i].file);
      free(b); return 1;
    }
    free(b);
  }
  if (train_mode && corpus) {
    size_t corpus_len = 0;
    uint8_t *raw = slurp(corpus, &corpus_len);
    if (!raw) { perror(corpus); return 1; }
    if (corpus_len > 1048576u || memchr(raw, 0, corpus_len)) {
      fprintf(stderr, "corpus must be at most 1 MiB and contain no NUL bytes\n");
      free(raw); return 2;
    }
    static const uint8_t header_lf[] = "N16TXT/1\n";
    static const uint8_t header_crlf[] = "N16TXT/1\r\n";
    int has_header_lf = corpus_len >= sizeof(header_lf) - 1 &&
                        memcmp(raw, header_lf, sizeof(header_lf) - 1) == 0;
    int has_header_crlf = corpus_len >= sizeof(header_crlf) - 1 &&
                          memcmp(raw, header_crlf, sizeof(header_crlf) - 1) == 0;
    size_t header_len = sizeof(header_lf) - 1;
    size_t crlf_len = sizeof(header_crlf) - 1;
    size_t body_offset = has_header_crlf ? crlf_len : (has_header_lf ? header_len : 0);
    size_t body_len = corpus_len - body_offset;
    size_t framed_len = header_len + body_len;
    uint8_t *framed = (uint8_t *)malloc(framed_len + 1);
    if (!framed) { free(raw); return 1; }
    memcpy(framed, header_lf, header_len);
    memcpy(framed + header_len, raw + body_offset, body_len);
    framed[framed_len] = 0;
    int wrc = nan_write_bytes(v, 327680u, framed, framed_len + 1);
    free(framed); free(raw);
    if (wrc) { fprintf(stderr, "corpus does not fit the NaN16 guest buffer\n"); return 1; }
  } else if (train_mode) {
    static const uint8_t sample[] =
      "N16TXT/1\n"
      "NaN16 owns the corpus codec.\n"
      "Runner and Android share one trainer.\n"
      "The intake stages updates before merge.\n";
    if (nan_write_bytes(v, 327680u, sample, sizeof(sample))) {
      fprintf(stderr, "built-in sample does not fit the NaN16 guest buffer\n");
      return 1;
    }
  }
  if (train_mode) serial = 1;
  if (disk) { int fd = open(disk, O_RDWR); struct stat st; if (fd < 0 || fstat(fd, &st)) { perror(disk); return 1; } nan_attach_disk_fd(v, fd, (size_t)st.st_size); }
  if (guest_script) {
    uint32_t n = (uint32_t)strlen(guest_script);
    if (n > 255u) { fprintf(stderr, "guest script path too long\n"); return 2; }
    nan_write_bytes(v, 0x03EFF020u, (const uint8_t *)&n, 4);
    nan_write_bytes(v, 0x03EFF024u, (const uint8_t *)guest_script, n);
  }
  char *kcopy = keys ? strdup(keys) : NULL; char *save = NULL; char *tok = kcopy ? strtok_r(kcopy, ",", &save) : NULL;
  uint64_t pause_until = 0; int rc = NAN_BUDGET, interrupted = 0;
  double next_checkpoint = monotonic_seconds() + (checkpoint_every > 0 ? checkpoint_every : 0);
  signal(SIGINT, request_stop);
  signal(SIGTERM, request_stop);
  signal(SIGUSR1, request_dump);
#define PUBLISH_TIME() do { \
    uint32_t ms_ = (uint32_t)(nan_steps(v) / per_ms); \
    uint64_t st_ = nan_steps(v); \
    uint32_t lo_ = (uint32_t)st_, hi_ = (uint32_t)(st_ >> 32); \
    nan_write_bytes(v, 0x03EFF010u, (const uint8_t *)&ms_, 4); \
    nan_write_bytes(v, 0x03EFF014u, (const uint8_t *)&lo_, 4); \
    nan_write_bytes(v, 0x03EFF018u, (const uint8_t *)&hi_, 4); \
  } while (0)
  while (endless || nan_steps(v) < steps) {
    nan_set_time_ms(v, (uint32_t)(nan_steps(v) / per_ms));
    PUBLISH_TIME();
    uint64_t left = endless ? 100000ull : steps - nan_steps(v);
    uint32_t slice = left > 100000 ? 100000 : (uint32_t)left;
    rc = nan_run(v, slice); drain(v, serial);
    if (rc == NAN_HALTED) break;
    if (dump_requested) {
      dump_guest_console(v, 0x03EFF000u, guest_stdout);
      dump_guest_console(v, 0x03EFF008u, guest_stderr);
      dump_requested = 0;
    }
    if (stop_requested) { interrupted = 1; break; }
    if (checkpoint && checkpoint_every > 0 && monotonic_seconds() >= next_checkpoint) {
      if (write_state_file(v, checkpoint) == 0)
        fprintf(stderr, "[nan_cli] checkpoint %s at %llu steps\n", checkpoint,
                (unsigned long long)nan_steps(v));
      else
        fprintf(stderr, "[nan_cli] checkpoint %s failed\n", checkpoint);
      next_checkpoint = monotonic_seconds() + checkpoint_every;
    }
    int can_key = nan_steps(v) >= pause_until || rc == NAN_WAIT_KEY;
    if (can_key && tok) {
      if (tok[0] == '@') { pause_until = nan_steps(v) + strtoull(tok + 1, 0, 0); tok = strtok_r(NULL, ",", &save); continue; }
      int c = keycode(tok); if (c < 0) { fprintf(stderr, "bad key '%s'\n", tok); return 2; }
      nan_key_char(v, c); tok = strtok_r(NULL, ",", &save); continue;
    }
    if (rc == NAN_WAIT_KEY && !tok) break;
  }
  drain(v, serial);
  if (interrupted && checkpoint) {
    if (write_state_file(v, checkpoint) == 0)
      fprintf(stderr, "[nan_cli] interrupt checkpoint %s at %llu steps\n",
              checkpoint, (unsigned long long)nan_steps(v));
    else
      fprintf(stderr, "[nan_cli] interrupt checkpoint failed\n");
    dump_guest_console(v, 0x03EFF000u, guest_stdout);
    dump_guest_console(v, 0x03EFF008u, guest_stderr);
    fprintf(stderr, "[nan_cli] stopped by signal at %llu steps\n",
            (unsigned long long)nan_steps(v));
    return 75;
  }
  if (serial && isatty(1)) fputc('\n', stdout);
  if (dump_text) { static char b[16384]; nan_text_utf8(v, b, sizeof b, trim); fputs(b, stdout); }
  if (peek) { /* --peek ADDR[:LEN][,ADDR[:LEN]...]: hex-dump guest words (gate/debug) */
    char *spec = strdup(peek), *sv = NULL;
    for (char *tok = strtok_r(spec, ",", &sv); tok; tok = strtok_r(NULL, ",", &sv)) {
      unsigned long a0 = strtoul(tok, NULL, 0), nw = 1; const char *c = strchr(tok, ':');
      if (c) nw = strtoul(c + 1, NULL, 0);
      for (unsigned long i = 0; i < nw; i++) printf("%08X\n", (uint32_t)(nan_word(v, (uint32_t)(a0 + i)) >> 16));
    }
    free(spec);
  }
  dump_guest_console(v, 0x03EFF000u, guest_stdout);
  dump_guest_console(v, 0x03EFF008u, guest_stderr);
  for (int i = 0; i < ndumps; i++) { /* --dump-bytes / --dump-words, repeatable */
    size_t bytes = dumps[i].words ? dumps[i].len * 8u : dumps[i].len;
    uint8_t *buf = malloc(bytes ? bytes : 1);
    int ok = buf && (dumps[i].words
        ? nan_read_words_raw(v, (uint32_t)dumps[i].addr, buf, dumps[i].len)
        : nan_read_bytes(v, (uint32_t)dumps[i].addr, buf, dumps[i].len)) == 0;
    if (ok) {
      FILE *f = fopen(dumps[i].file, (dumps[i].off || dumps[i].keep) ? "r+b" : "wb");
      if (f) {
        if (dumps[i].off) fseek(f, (long)dumps[i].off, SEEK_SET);
        fwrite(buf, 1, bytes, f); fclose(f);
      } else perror(dumps[i].file);
    } else fprintf(stderr, "dump: read failed\n");
    free(buf);
  }
  if (vga) { FILE *f = fopen(vga, "wb"); if (f) { for (int i = 0; i < 2000; i++) { uint16_t c = nan_text_cell(v, i); fputc(c & 255, f); fputc(c >> 8, f); } fclose(f); } }
  if (ppm) {
    int w, h; nan_display_size(v, &w, &h);
    if (nan_display_mode(v) == 1) {
      uint32_t *px = (uint32_t *)malloc((size_t)w * h * 4); FILE *f = fopen(ppm, "wb");
      if (px && f && nan_render_gfx(v, px, (size_t)w * h) == 0) {
        fprintf(f, "P6\n%d %d\n255\n", w, h);
        for (int i = 0; i < w * h; i++) { uint8_t c[3] = {(uint8_t)(px[i] >> 16), (uint8_t)(px[i] >> 8), (uint8_t)px[i]}; fwrite(c, 1, 3, f); }
      }
      if (f) fclose(f); free(px);
    } else fprintf(stderr, "(text mode: no PPM written)\n");
  }
  if (state_out && write_state_file(v, state_out) != 0)
    fprintf(stderr, "could not serialize VM state to %s\n", state_out);
  fprintf(stderr, "[nan_cli] %s: %llu steps, rc=%d, pc=%u, trap='%s'\n", kind, (unsigned long long)nan_steps(v), rc, nan_pc(v), nan_trap_text(v));
  int train_ok = !train_mode || (rc == NAN_HALTED && (uint32_t)(nan_word(v, 8449u) >> 16) != 0);
  if (candidate_out) {
    if (!train_mode || !train_ok) {
      fprintf(stderr, "candidate export requires a successful training run\n");
      train_ok = 0;
    } else {
      size_t state_len = nan_state_size(v);
      uint8_t *state = (uint8_t *)malloc(state_len ? state_len : 1);
      if (!state || !state_len || nan_save_state(v, state, state_len) != state_len) {
        fprintf(stderr, "could not serialize candidate VM state\n");
        train_ok = 0;
      } else {
        FILE *out = fopen(candidate_out, "wb");
        int write_ok = 0;
        if (out) {
          write_ok = fwrite(state, 1, state_len, out) == state_len;
          if (fclose(out) != 0) write_ok = 0;
        }
        if (!write_ok) {
          fprintf(stderr, "could not write candidate checkpoint\n");
          train_ok = 0;
        }
      }
      free(state);
    }
  }
  nan_destroy(v); return train_ok ? 0 : 1;
}
