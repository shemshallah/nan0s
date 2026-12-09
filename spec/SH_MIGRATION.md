# Host shell migration

Status: the OS shell is already NaN (`src/nix/nixsh.nas`).  The remaining
`.sh` files are host harnesses or thin launchers.

## Rule

Inside NANIX there is no POSIX sh: PID 2 runs `nixsh`, a raw-NaN shell with
builtins, variables, redirection and pipelines.  Host sh may only exist
outside the machine, to start QEMU and move files.

## Inventory (2026-12-09)

| Class | Count |
| --- | ---: |
| `tools/*.sh` total | 546 |
| depend on a host tool (QEMU, clang/gcc, python3, gawk) | 276 |
| sh + coreutils only | 270 |

The 276 host-tool scripts cannot run inside NANIX: they start emulators or
compile host-side fixtures and oracles.  They stay development harnesses.
The 270 pure scripts operate on the host repository tree; they can move into
the system only after the tree itself is served to NANIX and `nixsh` grows
the control-flow features they use.

## Already NaN on the product path

- guest emit: `nasm0` (`nasm0_nan.sh` is only the file/launch glue);
- pack: `nanpack.nas`; sign: `nansign.nas`;
- manifest: `manifest_nan.sh`; OTS: `ots_cli_run.nan`;
- hex: `hexbin_nan.sh`; copy/pad: `dd_nan.sh` / `nanbin/dd`;
- flatten: `nflat.nas`; NaNFS seed: `nmkfs.nas`;
- rootfs escape: `nstr_escape_run.nan`; hexdump: `nhexdump_run.nan`;
- verify: `ots_verify_run.nan` + `dd_nan` + `hexbin_nan`;
- source bundle: `nhost_bundle_sh.sh` (POSIX sh, byte-equal to gawk).

`host_tool_absence_gate` runs `mkall` and `mkbase` with `gawk`, `awk`, `dd`
and `xxd` forced to fail; both still succeed.

## Boundary

Without a host binary (the project rule is no C outside tests), something on
the host must open the image files and start QEMU.  The minimum is one sh
launcher:

    sh tools/build.sh        # or: qemu-system-i386 -drive ... 

Everything it invokes can be NaN or native tools.  "Totally no sh on the
host" would require a host launcher binary, which the no-C rule forbids.

## Decisions (2026-12-09)

- Prefer moving the 270 pure scripts into the system; recode the 276
  host-tool scripts in NaN where feasible, then keep only what is absolutely
  necessary (e.g. C/C++ parity fixtures) on the host.
- One sh launcher stays on the host: it opens the image files and starts the
  machine.  A "host launcher binary" means a compiled replacement for that
  script (C/Rust/Go).  The no-C rule forbids it, so the launcher stays sh.
- A64 becomes the primary development target once it reaches parity.  Tests
  then run on the phone's own AArch64 CPU through Termux, and QEMU is used
  only for the x86_64 build.
- i386, RISC-V and other architectures are parity-coded as we go.

## A64-native testing on Termux

Termux on this phone is AArch64, so the A64 core can in principle run
directly on the CPU instead of under QEMU TCG.  The blocker is the bare-metal
shim: the core expects RAM at 0x44000000, a PL011 at 0x09000000 and a
semihosting exit.  A native run needs a small user-space loader that maps
those regions, routes UART output to stdout, and enters the core.  That
loader is host code; written in A64 assembly (not C) it keeps the no-C rule.
Until it exists, A64 tests use `qemu-system-aarch64 -M virt`.

## Stages

1. Product build: one NaN driver inside the VM performs assemble, pack,
   sign and verify; the host launcher only stages disks and starts QEMU.
   The pieces exist (`nbuild`, `bootbuild`, the single-boot supervisor);
   the remaining work is replacing the C supervisor with NaN dispatch.
2. `nixsh` script mode: run a `.nsh` file with `if/while/for/case` and
   functions, so OS-side scripts can be NANIX scripts.
3. Convert the 270 pure host scripts that make sense inside the system.
4. Keep the 276 host-tool harnesses as differential oracles only.

No claim is made that stages 1-3 are complete.
