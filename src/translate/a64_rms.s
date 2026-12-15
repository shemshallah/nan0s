// a64_rms.s - RMSNorm over guest-word f32 arrays (dev source).
// ABI: r1=x r2=weight r3=n r4=eps bits r5=out.
// Generic: n multiple of 4.  Four-lane sum of squares, scalar rsqrt,
// four-lane scale.  Matches the native element kernels' f32 grouping.
    .text
    .global rms_kernel
rms_kernel:
    ldr w1, [x21, #4]
    ldr w2, [x21, #8]
    ldr w3, [x21, #12]
    ldr w4, [x21, #16]
    ldr w5, [x21, #20]
    mov x12, x3
    add x14, x19, x1, lsl #3
    add x15, x19, x2, lsl #3
    add x16, x19, x5, lsl #3
    mov x17, x14
    fmov s0, w4
    movi v1.4s, #0
    mov x10, #0
ss_l:
    cmp x10, x12
    b.hs ss_d
    ldr x0, [x14], #8
    ldr x1, [x14], #8
    ldr x2, [x14], #8
    ldr x3, [x14], #8
    ubfx x0, x0, #16, #32
    ubfx x1, x1, #16, #32
    ubfx x2, x2, #16, #32
    ubfx x3, x3, #16, #32
    ins v2.s[0], w0
    ins v2.s[1], w1
    ins v2.s[2], w2
    ins v2.s[3], w3
    fmla v1.4s, v2.4s, v2.4s
    add x10, x10, #4
    b ss_l
ss_d:
    faddp v3.4s, v1.4s, v1.4s
    faddp s3, v3.2s
    scvtf s4, x12
    fdiv s3, s3, s4
    fadd s3, s3, s0
    fsqrt s3, s3
    fmov s4, #1.0
    fdiv s3, s4, s3
    mov x14, x17
    mov x10, #0
    movz x8, #0x7FF8, lsl #48
    movk x8, #0xF87F
out_l:
    cmp x10, x12
    b.hs out_d
    ldr x0, [x14], #8
    ldr x1, [x14], #8
    ldr x2, [x14], #8
    ldr x3, [x14], #8
    ubfx x0, x0, #16, #32
    ubfx x1, x1, #16, #32
    ubfx x2, x2, #16, #32
    ubfx x3, x3, #16, #32
    ins v2.s[0], w0
    ins v2.s[1], w1
    ins v2.s[2], w2
    ins v2.s[3], w3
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
    fmul v2.4s, v2.4s, v3.s[0]
    fmul v2.4s, v2.4s, v4.4s
    umov w0, v2.s[0]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    umov w0, v2.s[1]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    umov w0, v2.s[2]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    umov w0, v2.s[3]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    add x10, x10, #4
    b out_l
out_d:
    ret
