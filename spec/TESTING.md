# Testing workflow

The full gate battery is for cross-cutting changes and release commits. Day-to-day
work uses the targeted runner: it maps changed files to affected gates, runs
them in parallel, and caches successful results by input family.

## Commands

```sh
# changed files from git (staged, unstaged and untracked)
sh tools/gate_targeted.sh

# explicit files
sh tools/gate_targeted.sh src/lib/ncc.nas src/tests/foo.c

# the NaN-native debug core (typed diagnostic words + step core)
sh tools/ndbg.sh
sh tools/ndbg_diff.sh
sh tools/ndbg_mon.sh
sh tools/ndbg_img.sh   # bare-metal qemu boot of the monitor
sh tools/ndbg_gui.sh   # desktop terminal `debug` -> second CLI

# complete battery
sh tools/gate_targeted.sh --full

# selected aggregate gates (patterns are shell cases)
sh tools/presqlite_gate.sh --only 'qgate64* ncc_abi_sizes'
sh tools/presqlite_gate.sh --list

# bypass/clear the cache
NO_CACHE=1 sh tools/gate_targeted.sh src/lib/ncc.nas
rm -rf .gate-cache
```

`JOBS` controls parallelism (default 4). `TIMEOUT`/`LONG_TIMEOUT` control the
per-gate limits.  `PRESQLITE_TIMEOUT` (default 900 s) and `PRESQLITE_MTIMEOUT`
(default 300 s) bound aggregate gates.  The full aggregate can take many
minutes; it prints `RUN`/`PASS`/`FAIL` with timestamps and a heartbeat, and
appends the same lines to `build/gate-progress.log`, so watch it from another
terminal with `tail -f build/gate-progress.log`.  A single gate that exceeds
its timeout is reported as `FAIL`, not left hanging.

## Gate families

| changed input | gates |
| --- | --- |
| `src/lib/ncc.nas`, preprocessor/ISO libs, `src/tests/ctests`, `src/tests/ncc_*`, nmk tables | all compiler gates: M1-M62, alloc/heap/aligned, headers/ppexpr/torture/donut, macro/include/libm/ISO, ctests, dp4b |
| `aarch64/android/core`, C tests, Makefile | `make test`, compiler smoke, C-reference vector/Q4/bench gates |
| native kernel/gold, boot, `x86/native` | vector/Q4/translator gates, arena/tensor/matmul, `mkall`, `qgate`, `qgate_gui`, `xmemgate` |
| `src/native64`, qgate64 | `mkall`, `qgate64` (long-mode boot + 64-bit COM1 banner) |
| translator sources | `xlate_x86` |
| arena/tensor/matmul libs | `narena`, `narena64`, `nten`, `nmatmul`, `nmat64`, `nmat64x64` |
| vector/Q4/bench sources | `nan_simd`, `nan_vec*`, `nan_q4*`, `nan_bench`, `xlate_x86` |
| build tools (`nmk.awk`, `mkimg.awk`, `xgold.sh`, `mkall.sh`) | full battery |
| `spec/`, docs | no gates |
| unknown source path | full battery (safe default) |

## Cache

`.gate-cache/<gate>.sha` stores the content hash of the gate's input family
(compiler family or native/image family). A gate is skipped with `CACHED` only
when the family hash matches. A failed gate deletes its cache entry. `--full`
and `NO_CACHE=1` bypass the cache.

Measured on the compiler family (75 gates):

- cold, parallel: **239 s**
- cached: **9 s**

## Shared ncc driver fast path

Standard C/C++ tests in `src/tests` all have the same outer `.nas` template
(include `ncc.nas`, call `ncc_compile` and optionally `ncc_run`, then embed
the C source in a `.str`).  `tools/nasm0_nan.sh` now detects that layout and
avoids reassembling the entire raw-NaN16 compiler for every test:

- `src/tests/ncc_shared_driver.nas` is assembled once and cached under
  `.gate-cache/ncc_driver/<sha256>.nan`; the key covers the driver source, its
  recursive `.include` closure, `src/nan/nasm0_text_run.nan` and
  `tools/nasm0_nan.sh`.  One driver serves both run and compile-only tests.
- `tools/ncc_gate_tool.py` extracts the embedded source, checks the cache and
  injects a mode word at word 95999 (`0` compile+run, `1` compile-only) and the
  source bytes/NUL as NaN data words at word 96000 (C byte address 384000)
  after the cached driver word stream.  The driver branches past `ncc_run` on
  mode 1, so compile-only carts (`ncc_compile` + `HALT`, no `ncc_run`) never
  execute `main`.  The resulting combined `.nan` is a complete self-contained
  guest, so both host `nan_cli --img ...` runs and native
  `mkimg_nan_compat.sh`/QEMU runs work unchanged; every negative test in a
  gate reuses the same cached compiler instead of rebuilding it.
- Nonstandard tests (include/far/custom multi-cart tests), explicit
  `-v LABELS=...`, and `NAN0S_NASM_CACHE_OFF=1` fall back to the full
  flatten/assemble path.
- `tools/ncc_gate_driver.sh` builds/returns the cached driver;
  `NCC_GATE_DRIVER_FORCE=1` forces a rebuild and `NCC_GATE_DRIVER_CACHE`
  overrides the cache directory.  Clearing `.gate-cache/ncc_driver` clears
  just this cache.
- All C++ gates use `tools/ncc_gate_qemu.sh` for the native x86-64 stage: it
  boots QEMU, polls the serial file for an exact match with the expected
  transcript (with a short stability grace), then terminates QEMU instead of
  always waiting for the 120 s timeout.

On this device a single full compiler assembly is ~2 minutes; after the
cache driver exists, assembling a standard test cart takes ~0.3 s and host
execution is ~0.2 s.  Example: `ncc_cpp_mfpfield_gate.sh` dropped from
14m17s to about 19 s (including native x86-64), and eight C++ gates run in
parallel in ~40 s.  The cold driver build still costs one full assembly per
compiler input change, but that cost is shared by every gate and every
positive/negative test until `ncc.nas` (or an included library/assembler
input) changes.  If future compiler growth exceeds word 96000, the fast path
reports an address conflict instead of silently falling back; move the
source/mode word constants in `ncc_shared_driver.nas` and
`tools/ncc_gate_tool.py` together.

## When the full battery is mandatory

- ABI changes (pointers, `double`, varargs, struct layout)
- ISA/opcode changes or translator changes
- `nmk.awk`/image/toolchain changes
- before a release or a push that touches multiple subsystems
- whenever a targeted run hits an unmapped file (it escalates automatically)

## Rules

- A gate that hangs must fail within its timeout; never leave an unbounded gate.
- New gates are added to `presqlite_gate.sh` and mapped in `gate_targeted.sh`.
- Targeted mode is an optimization, not a substitute for the full run at
  integration boundaries.
