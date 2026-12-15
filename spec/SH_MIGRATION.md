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

## nixsh script mode: first slice design

Entry points already present in `src/nix/nixsh.nas`:

- `nx_run`: executes the line in `FNB` (byte buffer) with redirections and
  sequential pipelines.
- `nx_exec_line` / `nx_exec_cmd` / `nx_dispatch`: the command path.
- `nfd_open`/`nfd_read`/`nfd_close`: file descriptors used by `cat`.

First slice (`source FILE`, no control flow yet):

1. Add `nx_script_depth`, `nx_script_buf` (byte buffer), and
   `nx_script_len/pos` globals next to the other `NX_G_*` state.
2. Add a `source` builtin to the dispatch table (`nx_c_source`), with
   `source FILE` resolving FILE against `NX_CWD` the same way `cat` does.
3. Open the file, read it into `nx_script_buf`, then loop:
   - take one line up to LF;
   - strip a leading `#` comment and trailing CR;
   - skip empty lines;
   - copy the line into `FNB`, call `nx_run`;
   - stop on `exit` status or EOF.
4. Guard recursion with a small depth limit.

Second slice (control flow) needs a keyword stack, not a full parser:

- `if LIST; then LIST; [elif ...; else ...;] fi`
- `while LIST; do LIST; done`
- `for NAME in WORDS; do LIST; done`
- `case WORD in PAT) LIST;; esac`
- functions: `NAME() { LIST; }` stored as line ranges in the script buffer.

Each is a frame `{kind, state, line_start}`; `nx_run` checks the first token
and either evaluates the condition (running it as a command) or skips to the
matching `fi/done/esac` when the condition is false.

Gate: seed `nanfs/test.nsh` with a script that runs NaN shell builtins, run
`source /test.nsh` in the GUI Terminal, and require the exact transcript.
This keeps the test inside the system, with no host script.

Implemented as `src/lib/nixsh_script.nas` (range executor) +
`tools/nixsh_script_gate.sh` (native x64 boot, Terminal keystrokes, terminal
buffer transcript).  Execution model: a script range `[start,end)` of byte
offsets is walked segment by segment; compound statements find their matching
terminator with a depth-counting scan and execute the chosen sub-range
recursively; simple statements run through `nx_run`.  All cross-call state
lives in the `SG` globals or the per-range table (`NX_SRNG`, 8 words per
range: start, end, scan, buffer, aux 4-7), because shell callees reuse
registers r1-r9 and their frame words.

The script library is included at the end of the shell region (after
`nixfd_last`), not between `nixsh` and `ncc`: it has no fixed-address
dependencies there, and the product layout stays stable.

Limits (v1): segments <= 255 bytes, scripts <= 32 KiB per source slot,
source nesting <= 4, range nesting <= 8, functions <= 8.

## Stages

1. Product build: one NaN driver inside the VM performs assemble, pack,
   sign and verify; the host launcher only stages disks and starts QEMU.
   The pieces exist (`nbuild`, `bootbuild`, the single-boot supervisor);
   the remaining work is replacing the C supervisor with NaN dispatch.
2. `nixsh` script mode: run a `.nsh` file with `if/while/for/case` and
   functions, so OS-side scripts can be NANIX scripts.
3. Convert the 270 pure host scripts that make sense inside the system.
4. Keep the 276 host-tool harnesses as differential oracles only.

### Production boundary (current)

- **One host shell**: `tools/nanix.sh` is the single production launcher
  (`x64` boots the signed product image on qemu-system-x86_64, `a64` boots
  the A64 blob with the same disk as virtio-blk).  It only opens image files
  and starts QEMU.
- **No gawk, no dd** in the product path.  `tools/guest_cfg.sh` patches the
  core-policy word with `sed`/`printf`; the boot floppy is the first 1.44 MiB
  of the image produced with `head`, and the A64 blob is built with
  `cat`/`head`/`tail` (`tools/a64_blob.sh`).
- **All transforms are NaN**: the assembler (nasm0 text emitter), the image
  packer (`mkimg_cli_run.nan`), the NPAF store builder and the OTS signer
  (`nansign`) run on the native core; the sh wrappers are dev-side drivers.
- The A64 boot shim copies the guest from `+0x80000` (Linux arm64
  `TEXT_OFFSET`), so the native core has an OS-scale window and never
  truncates.
- Remaining for full consolidation: fold the dev build wrappers
  (`build_wasm64.sh`, `nasm0_nan.sh`, `mkimg_nan.sh`, `manifest_build.sh`)
  into a single in-guest build driver, so even the build is one boot.

No claim is made that stages 1-3 are complete.
