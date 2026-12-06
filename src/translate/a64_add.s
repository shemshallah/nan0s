// a64_add.s - dst[i] += src[i] over guest-word f32 (dev source).
// ABI: r1=dst r2=src r3=n.  Generic n multiple of 4.
    .text
    .global add_kernel
add_kernel:
    ldr w1, [x21, #4]
    ldr w2, [x21, #8]
    ldr w3, [x21, #12]
    mov x12, x3
    add x14, x19, x1, lsl #3
    add x15, x19, x2, lsl #3
    mov x16, x14
    movz x8, #0x7FF8, lsl #48
    movk x8, #0xF87F
    mov x10, #0
ad_l:
    cmp x10, x12
    b.hs ad_d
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
    fadd v0.4s, v0.4s, v1.4s
    umov w0, v0.s[0]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    umov w0, v0.s[1]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    umov w0, v0.s[2]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    umov w0, v0.s[3]
    orr x0, x8, x0, lsl #16
    str x0, [x16], #8
    add x10, x10, #4
    b ad_l
ad_d:
    ret
