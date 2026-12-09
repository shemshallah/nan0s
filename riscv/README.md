# riscv

Not implemented yet. This directory holds the placeholder and the plan.

```
draft/rv64_smoke.hex     first smoke-test bytes
```

Plan and boot contract (qemu `-M virt -bios none`, M-mode, load at 0x80000000): `spec/ARCH_ADAPTERS.md`.
The product image contract is in `spec/MULTIARCH.md`: same guest, policy word,
manifest/anchor offsets and 16 MiB NPAF storage as i386/x64; only the native
core and boot shim may differ.

Status: **blocked on the native core**.  `tools/build_arch.sh rv64` refuses
to emit an image until `kan16_rv` exists and passes the portable core test
`src/tests/a64_test.nas`, then the i386/x64 guest gates.  The smoke blob here
is not a system image.
The portable NaN16 self-test any new native core must pass: `src/tests/a64_test.nas`.
