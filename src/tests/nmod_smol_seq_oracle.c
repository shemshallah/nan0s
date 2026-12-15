/* nmod_smol_oracle.c - CPU reference for the native SmolLM2-135M Q4_0
 * single-token position-0 forward.  Test/oracle only: the product path is
 * src/lib/nmod_smol.nas (pure NaN).
 *
 * Mirrors the native arithmetic order: Q4_0/Q4_1 Q8 mode uses four sdot
 * lanes and a horizontal (0+1)+(2+3) reduction; RMSNorm sum/div/sqrt in
 * float; RoPE identity at position 0; one-key attention context is V;
 * tied Q8 logits.
 *
 * Build: cc -O2 -ffp-contract=off -o tmp/smol/oracle src/tests/nmod_smol_oracle.c -lm
 * Run:   tmp/smol/oracle <model.gguf> [token_id]
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>

static int Q8ACTS;   /* SMOL_Q8=1: emulate native Q4/Q8 GEMV activation quantization */

typedef struct {
  char *name;
  uint32_t type;
  uint32_t nd;
  uint64_t dims[4];
  uint64_t off;
} Tensor;

static uint8_t *F;
static size_t FN;
static Tensor *T;
static uint32_t NT;
static uint64_t DATA;
static float EPS = 1e-5f;

static uint32_t rd32(size_t o) { uint32_t v; memcpy(&v, F + o, 4); return v; }
static uint64_t rd64(size_t o) { uint64_t v; memcpy(&v, F + o, 8); return v; }

static float half_to_float(uint16_t h) {
  uint32_t sign = (h >> 15) & 1, exp = (h >> 10) & 31, man = h & 1023;
  uint32_t f;
  if (exp == 0) {
    if (man == 0) f = sign << 31;
    else {
      int e = -1; do { man <<= 1; e++; } while (!(man & 1024));
      man &= 1023;
      f = (sign << 31) | ((uint32_t)(127 - 15 - e) << 23) | (man << 13);
    }
  } else if (exp == 31) {
    f = (sign << 31) | (255u << 23) | (man << 13);
  } else {
    f = (sign << 31) | ((exp + 112) << 23) | (man << 13);
  }
  float r; memcpy(&r, &f, 4); return r;
}

static size_t type_size(uint32_t t) {
  switch (t) {
    case 0: case 1: case 7: return 1;
    case 2: case 3: return 2;
    case 4: case 5: case 6: return 4;
    case 10: case 11: case 12: return 8;
  }
  return 0;
}

static size_t skip_value(size_t o, uint32_t t) {
  if (t == 8) { uint64_t n = rd64(o); return o + 8 + (size_t)n; }
  if (t == 9) {
    uint32_t et = rd32(o); uint64_t n = rd64(o + 4); o += 12;
    if (et == 8) {
      for (uint64_t i = 0; i < n; i++) { uint64_t l = rd64(o); o += 8 + (size_t)l; }
    } else o += type_size(et) * (size_t)n;
    return o;
  }
  return o + type_size(t);
}

static void parse(void) {
  if (memcmp(F, "GGUF", 4) || rd32(4) != 3) { fprintf(stderr, "bad gguf\n"); exit(1); }
  NT = (uint32_t)rd64(8);
  uint64_t nkv = rd64(16);
  size_t o = 24;
  uint64_t align = 32;
  for (uint64_t i = 0; i < nkv; i++) {
    uint64_t kl = rd64(o); char *k = (char *)(F + o + 8); o += 8 + kl;
    uint32_t vt = rd32(o); o += 4;
    if (kl == 17 && !memcmp(k, "general.alignment", 17)) align = rd32(o);
    o = skip_value(o, vt);
  }
  T = calloc(NT, sizeof(Tensor));
  for (uint32_t i = 0; i < NT; i++) {
    uint64_t nl = rd64(o);
    T[i].name = malloc((size_t)nl + 1);
    memcpy(T[i].name, F + o + 8, (size_t)nl); T[i].name[nl] = 0;
    o += 8 + nl;
    T[i].nd = rd32(o); o += 4;
    for (uint32_t j = 0; j < T[i].nd; j++) { T[i].dims[j] = rd64(o); o += 8; }
    T[i].type = rd32(o); o += 4;
    T[i].off = rd64(o); o += 8;
  }
  DATA = (o + align - 1) / align * align;
}

static Tensor *find(const char *name) {
  for (uint32_t i = 0; i < NT; i++) if (!strcmp(T[i].name, name)) return &T[i];
  fprintf(stderr, "missing %s\n", name); exit(1);
}

static const uint8_t *tdata(Tensor *t) { return F + DATA + t->off; }

static float deq_q4_0(const uint8_t *b, int i, float *out) {
  float d = half_to_float((uint16_t)(b[0] | (b[1] << 8)));
  const uint8_t *q = b + 2;
  int v = (i < 16) ? (q[i] & 0xF) : (q[i - 16] >> 4);
  return d * (float)(v - 8);
}
static float deq_q4_1(const uint8_t *b, int i) {
  float d = half_to_float((uint16_t)(b[0] | (b[1] << 8)));
  float m = half_to_float((uint16_t)(b[2] | (b[3] << 8)));
  const uint8_t *q = b + 4;
  int v = (i < 16) ? (q[i] & 0xF) : (q[i - 16] >> 4);
  return d * (float)v + m;
}
static float deq_q8_0(const uint8_t *b, int i) {
  float d = half_to_float((uint16_t)(b[0] | (b[1] << 8)));
  return d * (float)(int8_t)b[2 + i];
}

static size_t block_bytes(uint32_t type) {
  switch (type) { case 2: return 18; case 3: return 20; case 8: return 34; }
  return 0;
}

/* rows=dim1, cols=dim0, block dot then accumulate block sums. */
static void matvec(Tensor *t, const float *x, float *y) {
  uint64_t cols = t->dims[0], rows = t->dims[1];
  int blocks = (int)(cols / 32);
  size_t bs = block_bytes(t->type);
  const uint8_t *base = tdata(t);
  float xd[512]; int xq[512 * 32];
  if (Q8ACTS) {
    for (int b = 0; b < blocks; b++) {
      float amax = 0.0f;
      for (int i = 0; i < 32; i++) {
        float a = fabsf(x[b*32+i]); if (a > amax) amax = a;
      }
      float r = amax != 0.0f ? 127.0f / amax : 0.0f;
      xd[b] = amax / 127.0f;
      for (int i = 0; i < 32; i++) {
        float q = nearbyintf(x[b*32+i] * r);
        if (q > 127.0f) q = 127.0f;
        if (q < -128.0f) q = -128.0f;
        xq[b*32+i] = (int)q;
      }
    }
  }
  for (uint64_t r = 0; r < rows; r++) {
    const uint8_t *row = base + (size_t)r * blocks * bs;
    float acc = 0.0f;
    float dacc[4] = {0.0f, 0.0f, 0.0f, 0.0f}, macc = 0.0f;
    for (int b = 0; b < blocks; b++) {
      const uint8_t *blk = row + (size_t)b * bs;
      if (Q8ACTS) {
        float dw = half_to_float((uint16_t)(blk[0] | (blk[1] << 8)));
        int idot = 0, sa = 0;
        if (t->type == 3) {
          float m = half_to_float((uint16_t)(blk[2] | (blk[3] << 8)));
          int part[4] = {0, 0, 0, 0};
          for (int i = 0; i < 32; i++) {
            int q = (i < 16) ? (blk[4+i] & 0xF) : (blk[4+i-16] >> 4);
            int a = xq[b*32+i];
            int lane = (i < 16) ? (i / 4) : ((i - 16) / 4);
            part[lane] += q * a;
            sa += a;
          }
          for (int l = 0; l < 4; l++) dacc[l] += dw * xd[b] * (float)part[l];
          macc += m * xd[b] * (float)sa;
        } else if (t->type == 2) {
          int part[4] = {0, 0, 0, 0};
          for (int i = 0; i < 32; i++) {
            const uint8_t *q = blk + 2;
            int w = (i < 16) ? (q[i] & 0xF) - 8 : (q[i-16] >> 4) - 8;
            part[(i % 16) / 4] += w * xq[b*32+i];
          }
          for (int l = 0; l < 4; l++) dacc[l] += dw * xd[b] * (float)part[l];
        } else {
          for (int i = 0; i < 32; i++) {
            int w = (int)(int8_t)blk[2+i];
            idot += w * xq[b*32+i];
          }
          acc += dw * xd[b] * (float)idot;
        }
      } else {
        float s = 0.0f;
        for (int i = 0; i < 32; i++) {
          float w;
          if (t->type == 2) w = deq_q4_0(blk, i, 0);
          else if (t->type == 3) w = deq_q4_1(blk, i);
          else w = deq_q8_0(blk, i);
          s += w * x[b * 32 + i];
        }
        acc += s;
      }
    }
    if (Q8ACTS && t->type == 3)
      acc = ((dacc[0] + dacc[1]) + (dacc[2] + dacc[3])) + macc;
    else if (Q8ACTS && t->type == 2)
      acc = (dacc[0] + dacc[1]) + (dacc[2] + dacc[3]);
    y[r] = acc;
  }
}

static void rmsnorm(const float *x, const float *w, int n, float *out) {
  float sum = 0.0f;
  for (int i = 0; i < n; i++) sum += x[i] * x[i];
  float mean = sum / (float)n;
  float rms = sqrtf(mean + EPS);
  for (int i = 0; i < n; i++) out[i] = (x[i] / rms) * w[i];
}

static void embed_row(Tensor *t, int id, float *x) {
  int blocks = (int)(t->dims[0] / 32);
  const uint8_t *row = tdata(t) + (size_t)id * blocks * 34;
  for (int b = 0; b < blocks; b++)
    for (int i = 0; i < 32; i++) x[b * 32 + i] = deq_q8_0(row + (size_t)b * 34, i);
}

static void dump_floats(const char *path, const float *v, int n) {
  if (!path) return;
  FILE *g = fopen(path, "wb");
  if (!g) { perror(path); exit(2); }
  fwrite(v, sizeof(float), (size_t)n, g);
  fclose(g);
}

/* stage 4: concatenated [q 576][k after RoPE 192][v 192][ctx 576]. */
static void dump_qkvctx(const char *path, const float *q, const float *kt,
                        const float *vt, const float *ctx) {
  if (!path) return;
  FILE *g = fopen(path, "wb");
  if (!g) { perror(path); exit(2); }
  fwrite(q, sizeof(float), 576, g);
  fwrite(kt, sizeof(float), 192, g);
  fwrite(vt, sizeof(float), 192, g);
  fwrite(ctx, sizeof(float), 576, g);
  fclose(g);
}


static void rope_head(float *v, int pos, int heads, int hd) {
  for (int h = 0; h < heads; h++) {
    for (int i = 0; i < hd / 2; i++) {
      float theta = powf(100000.0f, -2.0f * (float)i / (float)hd);
      float a = (float)pos * theta;
      float c = cosf(a), s = sinf(a);
      float x0 = v[h*hd + 2*i], x1 = v[h*hd + 2*i + 1];
      v[h*hd + 2*i]     = x0 * c - x1 * s;
      v[h*hd + 2*i + 1] = x0 * s + x1 * c;
    }
  }
}

static int cmp_desc(const void *a, const void *b) {
  float x = *(const float *)a, y = *(const float *)b;
  return (x < y) - (x > y);
}

int main(int argc, char **argv) {
  if (argc < 3) {
    fprintf(stderr, "usage: %s model tok1,tok2,... [logits.bin] [stop] [x.bin] [stage 1|2|3|4]\n", argv[0]);
    return 2;
  }
  FILE *f = fopen(argv[1], "rb");
  if (!f) { perror(argv[1]); return 2; }
  fseek(f, 0, SEEK_END); FN = (size_t)ftell(f); fseek(f, 0, SEEK_SET);
  F = malloc(FN); if (fread(F, 1, FN, f) != FN) return 2; fclose(f);
  parse();
  Q8ACTS = getenv("SMOL_Q8") != NULL;
  int norope = getenv("SMOL_NOROPE") != NULL;

  int tok[64], N = 0;
  for (char *p = argv[2]; *p && N < 64; ) {
    tok[N++] = atoi(p);
    while (*p && *p != ',') p++;
    if (*p == ',') p++;
  }
  if (N < 1) return 2;
  const char *lout = argc > 3 ? argv[3] : NULL;
  int stop = argc > 4 ? atoi(argv[4]) : 30;
  const char *xdump = argc > 5 ? argv[5] : NULL;
  int stage = argc > 6 ? atoi(argv[6]) : 0;

  const int D = 576, FF = 1536, HQ = 9, HK = 3, HD = 64, V = 49152, NL = 30;
  Tensor *emb = find("token_embd.weight");
  Tensor *outnorm = find("output_norm.weight");
  float *x     = calloc((size_t)N * D, sizeof(float));
  float *xn    = calloc((size_t)N * D, sizeof(float));
  float *q     = calloc((size_t)N * D, sizeof(float));
  float *kt    = calloc((size_t)N * HK * HD, sizeof(float));
  float *vt    = calloc((size_t)N * HK * HD, sizeof(float));
  float *ctx   = calloc((size_t)N * D, sizeof(float));
  float *tmp   = calloc((size_t)N * D, sizeof(float));
  float *gate  = calloc(FF, sizeof(float));
  float *up    = calloc(FF, sizeof(float));
  float *kc    = calloc((size_t)NL * HK * N * HD, sizeof(float));
  float *vc    = calloc((size_t)NL * HK * N * HD, sizeof(float));
  float *logits = calloc(V, sizeof(float));
  float *xbuf = calloc((size_t)N * D, sizeof(float));

  for (int t = 0; t < N; t++) embed_row(emb, tok[t], x + (size_t)t * D);

  for (int l = 0; l < NL; l++) {
    char nm[64];
    snprintf(nm, sizeof nm, "blk.%d.attn_norm.weight", l); Tensor *n1 = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.ffn_norm.weight", l);  Tensor *n2 = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.attn_q.weight", l);    Tensor *wq = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.attn_k.weight", l);    Tensor *wk = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.attn_v.weight", l);    Tensor *wv = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.attn_output.weight", l); Tensor *wo = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.ffn_gate.weight", l);  Tensor *wg = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.ffn_up.weight", l);    Tensor *wu = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.ffn_down.weight", l);  Tensor *wd = find(nm);

    for (int t = 0; t < N; t++) {
      rmsnorm(x + (size_t)t * D, (float *)tdata(n1), D, xn + (size_t)t * D);
      matvec(wq, xn + (size_t)t * D, q + (size_t)t * D);
      matvec(wk, xn + (size_t)t * D, kt + (size_t)t * HK * HD);
      matvec(wv, xn + (size_t)t * D, vt + (size_t)t * HK * HD);
      if (!norope) {
        rope_head(q + (size_t)t * D, t, HQ, HD);
        rope_head(kt + (size_t)t * HK * HD, t, HK, HD);
      }
      for (int kv = 0; kv < HK; kv++) {
        memcpy(kc + (((size_t)l * HK + kv) * N + t) * HD,
               kt + ((size_t)t * HK + kv) * HD, HD * sizeof(float));
        memcpy(vc + (((size_t)l * HK + kv) * N + t) * HD,
               vt + ((size_t)t * HK + kv) * HD, HD * sizeof(float));
      }
    }
    for (int t = 0; t < N; t++) {
      for (int h = 0; h < HQ; h++) {
        int kv = h * HK / HQ;
        float sc[64];
        float mx = -INFINITY;
        for (int s = 0; s <= t; s++) {
          const float *k = kc + (((size_t)l * HK + kv) * N + s) * HD;
          float d = 0.0f;
          for (int i = 0; i < HD; i++) d += q[(size_t)t * D + h * HD + i] * k[i];
          d *= 0.125f;
          sc[s] = d;
          if (d > mx) mx = d;
        }
        float sum = 0.0f;
        for (int s = 0; s <= t; s++) { sc[s] = expf(sc[s] - mx); sum += sc[s]; }
        for (int i = 0; i < HD; i++) {
          float a = 0.0f;
          for (int s = 0; s <= t; s++) {
            const float *v = vc + (((size_t)l * HK + kv) * N + s) * HD;
            a += (sc[s] / sum) * v[i];
          }
          ctx[(size_t)t * D + h * HD + i] = a;
        }
      }
      if (l + 1 == stop && stage == 4 && xdump && t == 0) {
        dump_qkvctx(xdump, q, kt, vt, ctx);
        return 0;
      }
      matvec(wo, ctx + (size_t)t * D, tmp + (size_t)t * D);
      for (int i = 0; i < D; i++) x[(size_t)t * D + i] += tmp[(size_t)t * D + i];
      if (l + 1 == stop && stage == 1 && xdump)
        memcpy(xbuf + (size_t)t * D, x + (size_t)t * D, D * sizeof(float));
      rmsnorm(x + (size_t)t * D, (float *)tdata(n2), D, xn + (size_t)t * D);
      matvec(wg, xn + (size_t)t * D, gate);
      matvec(wu, xn + (size_t)t * D, up);
      for (int i = 0; i < FF; i++) {
        float g = gate[i];
        gate[i] = (g / (1.0f + expf(-g))) * up[i];
      }
      if (l + 1 == stop && stage == 3 && xdump) {
        dump_floats(xdump, gate, FF);
        return 0;
      }
      matvec(wd, gate, tmp + (size_t)t * D);
      for (int i = 0; i < D; i++) x[(size_t)t * D + i] += tmp[(size_t)t * D + i];
      if (l + 1 == stop && stage == 2 && xdump)
        memcpy(xbuf + (size_t)t * D, x + (size_t)t * D, D * sizeof(float));
    }
    if (l + 1 == stop && (stage == 1 || stage == 2)) {
      dump_floats(xdump, xbuf, N * D);
      return 0;
    }
  }
  rmsnorm(x + (size_t)(N - 1) * D, (float *)tdata(outnorm), D, xn);
  matvec(emb, xn, logits);
  int best = 0;
  for (int i = 1; i < V; i++) if (logits[i] > logits[best]) best = i;
  printf("S");
  for (int i = 0; i < N; i++) printf("%d%s", tok[i], i + 1 < N ? "," : "");
  printf(" T%08X %d\n", best, best);
  if (lout) dump_floats(lout, logits, V);
  return 0;
}
