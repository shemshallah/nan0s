// a64_attn.s - fused single-token attention + softmax (dev source).
//
// ABI: r1=q guest word, r2=kbase guest word, r3=vbase guest word,
//      r4=n_keys, r5=dim, r6=out guest word.
// Q/K/V are guest-word f32 arrays (payload bits 16..47).  The context is
// written back in the same format.  Scores/e-weights and the context
// accumulator use packed f32 scratch at SMOL_ATTSC (0x037B0000).
//
// Generic: any dim multiple of 4 and n_keys <= 256.
    .text
    .global attn_kernel
attn_kernel:
    ldr w1, [x21, #4]
    ldr w2, [x21, #8]
    ldr w3, [x21, #12]
    ldr w4, [x21, #16]
    ldr w5, [x21, #20]
    ldr w6, [x21, #24]
    mov x12, x4
    mov x13, x5
    add x16, x19, x1, lsl #3
    add x17, x19, x6, lsl #3
    mov x6, x2
    mov x7, x3
    movz x9, #0x037B, lsl #16
    add x9, x19, x9, lsl #3
    add x18, x9, #1024
    movz x8, #0x7FF8, lsl #48
    movk x8, #0xF87F

    // constants
    movz w0, #0x3FB8, lsl #16
    movk w0, #0xAA3B
    fmov s16, w0            // log2(e)
    movz w0, #0x3F31, lsl #16
    movk w0, #0x7218
    fmov s17, w0            // ln(2)
    movz w0, #0x3C08, lsl #16
    movk w0, #0x8889
    fmov s18, w0            // 1/120
    movz w0, #0x3D2A, lsl #16
    movk w0, #0xAAAB
    fmov s19, w0            // 1/24
    movz w0, #0x3E2A, lsl #16
    movk w0, #0xAAAB
    fmov s20, w0            // 1/6
    movz w0, #0x3F00, lsl #16
    fmov s21, w0            // 0.5
    movz w0, #0x3F80, lsl #16
    fmov s22, w0            // 1.0
    fmov s24, #1.0
    scvtf s25, w5
    fsqrt s25, s25
    fdiv s25, s24, s25      // 1/sqrt(dim)

    // scores[k] = dot(q, k_k) / sqrt(dim)
    mov x10, #0
score_k:
    cmp x10, x12
    b.hs score_d
    madd x0, x10, x13, x6
    add x15, x19, x0, lsl #3
    mov x14, x16
    movi v8.4s, #0
    mov x11, #0
dot_l:
    cmp x11, x13
    b.hs dot_d
    ldr x0, [x14], #8
    ldr x1, [x14], #8
    ldr x2, [x14], #8
    ldr x3, [x14], #8
    ubfx x0, x0, #16, #32
    ubfx x1, x1, #16, #32
    ubfx x2, x2, #16, #32
    ubfx x3, x3, #16, #32
    ins v0.s[0], w0
    ins v0.s[1], w1
    ins v0.s[2], w2
    ins v0.s[3], w3
    ldr x4, [x15], #8
    ldr x5, [x15], #8
    ldr x0, [x15], #8
    ldr x1, [x15], #8
    ubfx x4, x4, #16, #32
    ubfx x5, x5, #16, #32
    ubfx x0, x0, #16, #32
    ubfx x1, x1, #16, #32
    ins v4.s[0], w4
    ins v4.s[1], w5
    ins v4.s[2], w0
    ins v4.s[3], w1
    fmla v8.4s, v0.4s, v4.4s
    add x11, x11, #4
    b dot_l
dot_d:
    faddp v1.4s, v8.4s, v8.4s
    faddp s8, v1.2s
    fmul s8, s8, s25
    str s8, [x9, x10, lsl #2]
    add x10, x10, #1
    b score_k
score_d:

    // max
    ldr s27, [x9]
    mov x10, #1
max_l:
    cmp x10, x12
    b.hs max_d
    ldr s0, [x9, x10, lsl #2]
    fmax s27, s27, s0
    add x10, x10, #1
    b max_l
max_d:

    // e_k = exp(score_k - max), sum
    movi v26.4s, #0
    mov x10, #0
exp_l:
    cmp x10, x12
    b.hs exp_d
    ldr s0, [x9, x10, lsl #2]
    fsub s0, s0, s27
    fmul s1, s0, s16        // y = x*log2e
    frintn s2, s1           // n
    fsub s1, s1, s2         // f
    fmul s1, s1, s17        // z = f*ln2
    fmov s3, s18
    fmul s3, s3, s1
    fadd s3, s3, s19
    fmul s3, s3, s1
    fadd s3, s3, s20
    fmul s3, s3, s1
    fadd s3, s3, s21
    fmul s3, s3, s1
    fadd s3, s3, s22
    fmul s3, s3, s1
    fadd s3, s3, s22
    fcvtzs w0, s2
    movn w1, #125
    cmp w0, w1
    csel w0, w0, w1, ge
    add w0, w0, #127
    lsl w0, w0, #23
    fmov s4, w0
    fmul s0, s3, s4
    str s0, [x9, x10, lsl #2]
    fadd s26, s26, s0
    add x10, x10, #1
    b exp_l
exp_d:
    fmov s24, #1.0
    fdiv s26, s24, s26      // 1/sum

    // zero context scratch
    mov x11, #0
cz_l:
    cmp x11, x13
    b.hs cz_d
    str wzr, [x18, x11, lsl #2]
    add x11, x11, #1
    b cz_l
cz_d:

    // context[d] += (e_k/sum) * v_k[d]
    mov x10, #0
ctx_k:
    cmp x10, x12
    b.hs ctx_done
    ldr s0, [x9, x10, lsl #2]
    fmul s0, s0, s26
    dup v1.4s, v0.s[0]
    madd x0, x10, x13, x7
    add x15, x19, x0, lsl #3
    mov x11, #0
ctx_i:
    cmp x11, x13
    b.hs ctx_i_d
    ldr x0, [x15], #8
    ldr x1, [x15], #8
    ldr x2, [x15], #8
    ldr x3, [x15], #8
    ubfx x0, x0, #16, #32
    ubfx x1, x1, #16, #32
    ubfx x2, x2, #16, #32
    ubfx x3, x3, #16, #32
    ins v2.s[0], w0
    ins v2.s[1], w1
    ins v2.s[2], w2
    ins v2.s[3], w3
    add x0, x18, x11, lsl #2
    ldr q6, [x0]
    fmla v6.4s, v2.4s, v1.4s
    str q6, [x0]
    add x11, x11, #4
    b ctx_i
ctx_i_d:
    add x10, x10, #1
    b ctx_k
ctx_done:

    // write context as guest-word f32
    mov x11, #0
cw_l:
    cmp x11, x13
    b.hs cw_d
    ldr s0, [x18, x11, lsl #2]
    fmov w0, s0
    orr x0, x8, x0, lsl #16
    str x0, [x17, x11, lsl #3]
    add x11, x11, #1
    b cw_l
cw_d:
    ret
