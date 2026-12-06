/* nmod_smol_oracle.c - CPU reference for the native SmolLM2-135M Q4_0
 * single-token position-0 forward.  Test/oracle only: the product path is
 * src/lib/nmod_smol.nas (pure NaN).
 *
 * Mirrors the native arithmetic order: per-32-weight block float dot first,
 * then block sums accumulated; RMSNorm sum/div/sqrt in float; RoPE identity
 * at position 0; one-key attention context is V; tied Q8 logits.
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
        } else {
          for (int i = 0; i < 32; i++) {
            int w;
            if (t->type == 2) {
              const uint8_t *q = blk + 2;
              w = (i < 16) ? (q[i] & 0xF) - 8 : (q[i-16] >> 4) - 8;
            } else w = (int)(int8_t)blk[2+i];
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

int main(int argc, char **argv) {
  if (argc < 2) { fprintf(stderr, "usage: %s model [token]\n", argv[0]); return 2; }
  FILE *f = fopen(argv[1], "rb");
  if (!f) { perror(argv[1]); return 2; }
  fseek(f, 0, SEEK_END); FN = ftell(f); fseek(f, 0, SEEK_SET);
  F = malloc(FN); if (fread(F, 1, FN, f) != FN) return 2; fclose(f);
  parse();
  Q8ACTS = getenv("SMOL_Q8") != NULL;
  int token = argc > 2 ? atoi(argv[2]) : 1;
  int stop = argc > 3 ? atoi(argv[3]) : 30;
  const char *xout = argc > 4 ? argv[4] : NULL;
  const char *lout = argc > 5 ? argv[5] : NULL;

  const int D = 576, FF = 1536, HQ = 9, HK = 3, HD = 64, V = 49152;
  Tensor *emb = find("token_embd.weight");
  Tensor *outnorm = find("output_norm.weight");
  float *x = calloc(D, sizeof(float)), *xn = calloc(D, sizeof(float));
  float *ctx = calloc(D, sizeof(float)), *tmp = calloc(FF, sizeof(float));
  float *gate = calloc(FF, sizeof(float)), *up = calloc(FF, sizeof(float));
  float *logits = calloc(V, sizeof(float));
  float *allx = calloc((size_t)30 * D, sizeof(float));

  embed_row(emb, token, x);
  if (stop == 0) { dump_floats(xout, x, D); return 0; }
  for (int l = 0; l < 30; l++) {
    char nm[64];
    snprintf(nm, sizeof nm, "blk.%d.attn_norm.weight", l); Tensor *n1 = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.ffn_norm.weight", l);  Tensor *n2 = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.attn_v.weight", l);    Tensor *wv = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.attn_output.weight", l); Tensor *wo = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.ffn_gate.weight", l);  Tensor *wg = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.ffn_up.weight", l);    Tensor *wu = find(nm);
    snprintf(nm, sizeof nm, "blk.%d.ffn_down.weight", l);  Tensor *wd = find(nm);
    rmsnorm(x, (float *)tdata(n1), D, xn);
    if (stop == -10 && l == 0) { dump_floats(xout, xn, D); return 0; }
    /* position 0: one key, softmax=1, so each query head's context is its KV V */
    float *v = calloc(192, sizeof(float));
    matvec(wv, xn, v);
    if (stop == -2 && l == 0) { dump_floats(xout, v, 192); return 0; }
    for (int h = 0; h < HQ; h++) {
      int kv = h * HK / HQ;
      for (int d = 0; d < HD; d++) ctx[h * HD + d] = v[kv * HD + d];
    }
    free(v);
    if (stop == -3 && l == 0) { dump_floats(xout, ctx, D); return 0; }
    matvec(wo, ctx, tmp);
    if (stop == -4 && l == 0) { dump_floats(xout, tmp, D); return 0; }
    for (int i = 0; i < D; i++) x[i] += tmp[i];
    if (stop == -1 && l == 0) { dump_floats(xout, x, D); return 0; }
    rmsnorm(x, (float *)tdata(n2), D, xn);
    matvec(wg, xn, gate);
    if (stop == -5 && l == 0) { dump_floats(xout, gate, FF); return 0; }
    matvec(wu, xn, up);
    if (stop == -6 && l == 0) { dump_floats(xout, up, FF); return 0; }
    for (int i = 0; i < FF; i++) {
      float g = gate[i];
      float s = g / (1.0f + expf(-g));
      gate[i] = s * up[i];
    }
    if (stop == -7 && l == 0) { dump_floats(xout, gate, FF); return 0; }
    matvec(wd, gate, tmp);
    if (stop == -8 && l == 0) { dump_floats(xout, tmp, D); return 0; }
    for (int i = 0; i < D; i++) x[i] += tmp[i];
    memcpy(allx + (size_t)l * D, x, (size_t)D * sizeof(float));
    if (stop < 30 && l + 1 == stop) { dump_floats(xout, x, D); return 0; }
  }
  rmsnorm(x, (float *)tdata(outnorm), D, xn);
  if (stop == -9) { dump_floats(xout, xn, D); return 0; }
  matvec(emb, xn, logits);
  if (stop == 30) dump_floats(xout, allx, 30 * D);
  dump_floats(lout, logits, V);
  int best = 0;
  for (int i = 1; i < V; i++) if (logits[i] > logits[best]) best = i;
  printf("T%08X %d\n", best, best);
  for (int k = 0; k < 5; k++) {
    int bi = 0;
    for (int i = 1; i < V; i++) if (logits[i] > logits[bi]) bi = i;
    printf("top%d id=%d logit=%.9g\n", k, bi, logits[bi]);
    logits[bi] = -INFINITY;
  }
  return 0;
}
