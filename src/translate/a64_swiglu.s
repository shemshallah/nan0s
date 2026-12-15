// a64_swiglu.s - SwiGLU over guest-word f32 (dev source).
// ABI: r1=gate r2=up r3=n; gate[i] = silu(gate[i]) * up[i].
// Four-lane exp(-g) with the same degree-5 2^f polynomial as attention.
    .text
    .global swiglu_kernel
swiglu_kernel:
    ldr w1, [x21, #4]
    ldr w2, [x21, #8]
    ldr w3, [x21, #12]
    mov x12, x3
    add x14, x19, x1, lsl #3
    add x15, x19, x2, lsl #3
    mov x16, x14

    movz w0, #0x3FB8, lsl #16
    movk w0, #0xAA3B
    fmov s16, w0
    movz w0, #0x3F31, lsl #16
    movk w0, #0x7218
    fmov s17, w0
    movz w0, #0x3C08, lsl #16
    movk w0, #0x8889
    fmov s18, w0
    movz w0, #0x3D2A, lsl #16
    movk w0, #0xAAAB
    fmov s19, w0
    movz w0, #0x3E2A, lsl #16
    movk w0, #0xAAAB
    fmov s20, w0
    movz w0, #0x3F00, lsl #16
    fmov s21, w0
    movz w0, #0x3F80, lsl #16
    fmov s22, w0
    dup v16.4s, v16.s[0]
    dup v17.4s, v17.s[0]
    dup v18.4s, v18.s[0]
    dup v19.4s, v19.s[0]
    dup v20.4s, v20.s[0]
    dup v21.4s, v21.s[0]
    dup v22.4s, v22.s[0]
    movn w0, #125
    dup v23.4s, w0
    movz w0, #127
    dup v24.4s, w0

    movz x8, #0x7FF8, lsl #48
    movk x8, #0xF87F
    mov x10, #0
sw_l:
    cmp x10, x12
    b.hs sw_d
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
    ins v1.s[0], w4
    ins v1.s[1], w5
    ins v1.s[2], w0
    ins v1.s[3], w1

    fneg v2.4s, v0.4s
    fmul v2.4s, v2.4s, v16.4s
    frintn v3.4s, v2.4s
    fsub v2.4s, v2.4s, v3.4s
    fmul v2.4s, v2.4s, v17.4s
    fmul v4.4s, v18.4s, v2.4s
    fadd v4.4s, v4.4s, v19.4s
    fmul v4.4s, v4.4s, v2.4s
    fadd v4.4s, v4.4s, v20.4s
    fmul v4.4s, v4.4s, v2.4s
    fadd v4.4s, v4.4s, v21.4s
    fmul v4.4s, v4.4s, v2.4s
    fadd v4.4s, v4.4s, v22.4s
    fmul v4.4s, v4.4s, v2.4s
    fadd v4.4s, v4.4s, v22.4s
    fcvtzs v5.4s, v3.4s
    smax v5.4s, v5.4s, v23.4s
    add v5.4s, v5.4s, v24.4s
    shl v5.4s, v5.4s, #23
    mov v6.16b, v5.16b
    fmul v4.4s, v4.4s, v6.4s
    fadd v4.4s, v4.4s, v22.4s
    fdiv v4.4s, v22.4s, v4.4s
    fmul v4.4s, v4.4s, v0.4s
    fmul v4.4s, v4.4s, v1.4s

    umov w0, v4.s[0]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    umov w0, v4.s[1]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    umov w0, v4.s[2]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    umov w0, v4.s[3]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    add x10, x10, #4
    b sw_l
sw_d:
    ret
