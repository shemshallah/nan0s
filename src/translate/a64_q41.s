    .text
    .global q41_kernel
q41_kernel:
    ldr w18, [x21, #4]
    ldr w13, [x21, #12]
    ldr w10, [x21, #16]
    ldr w16, [x21, #20]
    add x16, x19, x16, lsl #3
    movz x17, #0x43B0, lsl #16
    mov x15, x18
    mov x11, x17
outer:
    mov x14, x11
    mov x12, x10
    movi v30.4s, #0
    movi v27.4s, #0
    movi v24.4s, #0
chunk:
    ldr q28, [x15]
    ldr q7, [x14, #128]
    fmul v28.4s, v28.4s, v7.4s
    ldr q29, [x15, #16]
    fmul v29.4s, v29.4s, v7.4s
    ldr q0, [x15, #32]
    movi v6.16b, #0x0f
    and v1.16b, v0.16b, v6.16b
    ushr v2.16b, v0.16b, #4
    ldr q8, [x14, #0]
    ldr q9, [x14, #16]
    sdot v24.4s, v1.16b, v8.16b
    sdot v24.4s, v2.16b, v9.16b
    movi v25.4s, #0
    movi v7.16b, #1
    sdot v25.4s, v8.16b, v7.16b
    sdot v25.4s, v9.16b, v7.16b
    addv s5, v25.4s
    scvtf s5, s5
    fmul s5, s5, v29.s[0]
    fadd s27, s27, s5
    scvtf v24.4s, v24.4s
    fmul v24.4s, v24.4s, v28.s[0]
    fadd v30.4s, v30.4s, v24.4s
    movi v24.4s, #0
    ldr q0, [x15, #48]
    movi v6.16b, #0x0f
    and v1.16b, v0.16b, v6.16b
    ushr v2.16b, v0.16b, #4
    ldr q8, [x14, #32]
    ldr q9, [x14, #48]
    sdot v24.4s, v1.16b, v8.16b
    sdot v24.4s, v2.16b, v9.16b
    movi v25.4s, #0
    movi v7.16b, #1
    sdot v25.4s, v8.16b, v7.16b
    sdot v25.4s, v9.16b, v7.16b
    addv s5, v25.4s
    scvtf s5, s5
    fmul s5, s5, v29.s[1]
    fadd s27, s27, s5
    scvtf v24.4s, v24.4s
    fmul v24.4s, v24.4s, v28.s[1]
    fadd v30.4s, v30.4s, v24.4s
    movi v24.4s, #0
    ldr q0, [x15, #64]
    movi v6.16b, #0x0f
    and v1.16b, v0.16b, v6.16b
    ushr v2.16b, v0.16b, #4
    ldr q8, [x14, #64]
    ldr q9, [x14, #80]
    sdot v24.4s, v1.16b, v8.16b
    sdot v24.4s, v2.16b, v9.16b
    movi v25.4s, #0
    movi v7.16b, #1
    sdot v25.4s, v8.16b, v7.16b
    sdot v25.4s, v9.16b, v7.16b
    addv s5, v25.4s
    scvtf s5, s5
    fmul s5, s5, v29.s[2]
    fadd s27, s27, s5
    scvtf v24.4s, v24.4s
    fmul v24.4s, v24.4s, v28.s[2]
    fadd v30.4s, v30.4s, v24.4s
    movi v24.4s, #0
    ldr q0, [x15, #80]
    movi v6.16b, #0x0f
    and v1.16b, v0.16b, v6.16b
    ushr v2.16b, v0.16b, #4
    ldr q8, [x14, #96]
    ldr q9, [x14, #112]
    sdot v24.4s, v1.16b, v8.16b
    sdot v24.4s, v2.16b, v9.16b
    movi v25.4s, #0
    movi v7.16b, #1
    sdot v25.4s, v8.16b, v7.16b
    sdot v25.4s, v9.16b, v7.16b
    addv s5, v25.4s
    scvtf s5, s5
    fmul s5, s5, v29.s[3]
    fadd s27, s27, s5
    scvtf v24.4s, v24.4s
    fmul v24.4s, v24.4s, v28.s[3]
    fadd v30.4s, v30.4s, v24.4s
    movi v24.4s, #0
    add x15, x15, #96
    add x14, x14, #144
    subs x12, x12, #1
    b.ne chunk
    faddp v31.4s, v30.4s, v30.4s
    faddp s31, v31.2s
    fadd s31, s31, s27
    fmov w0, s31
    movz x2, #0x7ff8, lsl #48
    movk x2, #0xf87f
    orr x2, x2, x0, lsl #16
    str x2, [x16]
    add x16, x16, #8
    subs x13, x13, #1
    b.ne outer
    ret
