# Host awk migration

Status: NaN-Awk engine covers records, payload-keyed maps, literal match,
Thompson NFA, captures, text ingest, and binary emit.  Host awk is no longer
used by the product build: the remaining `nmk.awk` call sites are `.raw`
fixtures, generated block-cache/xgold stages, and deliberate differential
oracles.  The table below records the deletion order.

## Inventory

| Tool | Lines | References | Role | Stage |
| --- | --- | --- | --- | --- |

| `nmkfs.awk` | 15 | 2 | text -> NaNFS image escapes | 3 (done: `src/lib/nmkfs.nas`) |
| `nflat.awk` | 16 | 6 | flatten `.include`, strip comments | 1 (done: `src/lib/nflat.nas`) |
| `nhost_bundle.awk` | 48 | 7 | reachable include bundle | 1/3 (done: `src/lib/nbundle.nas`) |
| `manifest_mk.awk` | 84 | 7 | 4096-byte signed manifest emit | 2 (runtime fields: `src/lib/manifest.nas`) |
| `mkproof_flat.awk` | 89 | 1 | harness + source proof image | 3 (superseded by in-guest nasm0 proofs) |
| `nnuma_import.awk` | 106 | 5 | firmware table import | 2 (decoded builder done: `src/lib/nnuma_import.nas`) |
| `a64.awk` | 159 | 7 | A64 assembler | 5 (done: `src/prog/a64asm.nas`) |

| `ots.awk` | 220 | 5 | OTS/Winternitz packaging | 2 (hex CLI proof: `src/lib/ots.nas` + `src/lib/hex.nas`) |
| `acpi_fixture.awk` | 299 | 4 | ACPI fixture generator | 2 (done: `src/lib/acpi_fixture.nas`) |
| `mkimg.awk` | 225 | 63 | image packer / core seed | 4 (NOTOC + byte CLI done; museum cart path dropped; `mkprog.nas` store) |
| `nmk.awk` | 366 | 397 | NaN16 assembler front end | 5 (native emit + `CMD=check`; remaining call sites) |

## Purity requirement (2026-12-07)

No POSIX/gawk/dd in the product path.  The bootstrap target is `nasm0` +
`nanfs` + `nixsh` from committed `.nan` images; host shell and `nmk.awk` are
dev-only launchers until that chain replaces them.

The NaN-Awk gates already run checked-in `.nan` artifacts
(`src/nan/nawk_test.nan`, `src/nan/nawk_manifest.nan`) with no gawk/dd/cmp.
`src/nan/nawk_selfhost.nan` goes further: the NaN-native `nasm0` assembles
the flattened source in-guest and matches 131,341 words/classes; the
manifest source is also self-hosted (`nawk_manifest_selfhost.nan`, 132,795
words/classes).  `src/nan/nawk_execself.nan` assembles the engine at base 0
and then jumps into it, producing the fixture output with no reference
comparison at all (7,508,572 steps).  The remaining host boundary is the
`sh` + `nan_cli` launcher and moving the artifacts into nanix/`nixsh`.

## Build-path constraint

The manifest/OTS path now uses only POSIX sh plus native helpers:
`manifest_nan.sh`, `hexbin_nan.sh`, `dd_nan.sh` and `ots_sign_nan.sh`.
`tools/noc_product_gate.sh` still runs gawk as a hermetic audit oracle, and
the `.raw` fixture gates keep `nmk.awk`; neither is part of the product
build.  `manifest_build.sh` no longer invokes gawk, and `tools/build.sh`
runs `mkbase.sh`, `rootfs_seed.sh`, `nmkfs.sh` and `nhost_emit_guest.sh`
without gawk, host dd or xxd.

## 2026-12-08 host-tool transfer

- `dd`: `dd_nan_run.nan` + `dd_nan.sh`; `tools/nanbin/dd` supplies block
  units for PATH use (`nanbin_dd_gate`).  Product padding, manifest slicing
  and signer floppy staging use it.
- `gawk`: `nmkfs_nan.sh` runs `nflat.nas` + `nmkfs.nas` on loaded source
  (`nmkfs_nan_gate`); `nstr_escape_run.nan` replaces the `rootfs_seed`
  awk filter (`rootfs_seed_nan_gate`); `nhexdump_run.nan` replaces
  gawk/xxd in `mkbase` (`mkbase_nan_gate`); `ots_cli_run.nan` signs the
  manifest (`ots_sign_nan_gate`); `nhost_bundle_sh.sh` reproduces the
  gawk bundle byte-for-byte (`nhost_bundle_sh_gate`).
- `manifest_verify.sh` now slices with `dd_nan`, reads fields with `od`,
  packs HMAC inputs with `hexbin_nan` and verifies OTS in
  `ots_verify_run.nan`; `manifest_verify_gawk.sh` is retained only as the
  differential oracle.
- `host_tool_absence_gate` runs `mkall` and `mkbase` with `gawk`, `awk`,
  `dd` and `xxd` shims that exit 99; both succeed, so the dev product path
  no longer reaches those host tools.
- `sh`: the in-system shell is `src/nix/nixsh.nas`; `nixsh_asm_gate` runs
  an in-shell `nasm0` assembly and n16i execution, and the source
  single-boot supervisor runs S1-S4 natively.  Host sh remains only the
  outer launcher for S0 staging and the QEMU launch.

## Gate runner

`tools/nan_ports_gate.sh` runs every committed NaN-tool gate
(`nawk*`, `nasm0_selfhost`, `nflat`, `nmkfs`, `nbundle`, `mkimg`,
`nnuma_nan_import`).

- `manifest_mk.awk` runtime fields: `src/lib/manifest.nas` emits the full
  4096-byte header/table/key/root/tag/signature layout from a 2360-byte
  field block; `manifest_nan_gate` matches the existing 4096-byte reference
  (109,725 steps).  `src/lib/manifest_bytes.nas` is the byte-addressed
  variant whose output is directly `--dump-bytes`-compatible; it matches the
  same reference.  `nan_cli --load-bytes` now stages raw text into guest
  memory, and `manifest_cli_nan_gate` proves loaded hex fields -> 4096-byte
  manifest in one run (423,933 steps).  `tools/manifest_build.sh` now calls
  `tools/manifest_nan.sh` for both manifest passes; the manifest region and
  the full image are byte-identical to the old gawk path.  The remaining
  gawk in that script is `hexbin` and small text filters.
- `hex.nas`: NaN-native hex text <-> byte codec (whitespace-tolerant parse,
  lowercase emit); `hex_nan_gate` round-trips a 32-byte key.  This is the
  input adapter for runtime OTS and manifest fields.
- `ots.awk` math: `src/lib/ots.nas` derives the 67 chains from
  `SHA-256(master||root||LE32(i)||domain)`, computes the 15-step public
  chains, the 2144-byte signature, key id/public key, and verifies by
  re-hashing from the signature digits.  `ots_nan_gate` matches the host
  fixed vector byte-for-byte and verifies it (20,183,163 steps).
  `ots_cli_nan_gate` parses hex master/root, signs, and emits the 4288-char
  signature plus pubkey/keyid hex in one guest (13,909,779 steps).
- `sha256.nas`: NaN-native SHA-256 with immediate rotate/shift helpers,
  multi-block padding and big-endian digest output; `sha256_nan_gate` passes
  the NIST empty, `abc` and 56-byte two-block vectors (46,788 steps).  This
  is the primitive for the `ots.awk` port.

## Proven ports

- `nflat.awk`: `src/lib/nflat.nas` is a NaN-native file-table flattener with
  recursive `.include`, comment stripping, quote/backslash handling and CRLF.
  `nflat_gate` matches the host output on the `nawk_test` graph (23,874
  characters, 2,089,687 steps) and on a nested/edge fixture (164 characters,
  19,298 steps); both fixtures embed the expected text, so the gate needs no
  gawk/dd/cmp.
- `nhost_bundle.awk`: `src/lib/nbundle.nas` walks the file table in DFS
  pre-order, emits `;@MAIN`/`;@FILE` sections verbatim, and normalizes
  `./`/`..` paths before dedup.  `nbundle_gate` matches the host bundle on
  the nawk graph (29,453 characters, 2,093,415 steps) and a
  normalize/dedup edge fixture (268 characters, 23,998 steps).
- `acpi_fixture.awk`: `src/lib/acpi_fixture.nas` parses the decoded dump
  bytes, builds E820/RSDP v2/v0/bad/RSDT/XSDT/SRAT/MADT and optional
  SLIT/HMAT bytes, and emits the exact `.nas` text (`tools/acpi_nan.sh`,
  `acpi_nan_gate`).  Both the base and extended NUMA gates now use it.
- `mkimg.awk` (NOTOC path): `src/lib/mkimg.nas` parses the gold hex stream
  and guest `.nan`, emits the 66,048-byte boot/kernel window (LMAX patched at
  504..507) and the 8*LMAX-byte guest region with the far/payload/near word
  layout.  `mkimg_gate` matches the host image byte-for-byte (5,139,510
  steps).  `src/lib/mkimg_bytes.nas` adds byte-addressed entries, so the
  `--load-bytes` front end (`src/nan/mkimg_cli_run.nan` + `tools/mkimg_nan.sh`)
  parses files in place instead of staging a char-per-word copy over packer
  state.  `mkimg_cli_nan_gate` covers zero-gold and nonzero-gold images, and
  `tools/a64_run.sh` no longer invokes `mkimg.awk`.  The CLI layout is
  scaled to a 512 MiB VM window: a 64 MiB source window, 8,000,000 guest
  words and a 32 MiB output region.  The line parser is 4,096 words and
  the NPG1 store accepts up to 4,096 entries.  `tools/mkimg_nan_compat.sh`
  is the transition shim for the old `-v NOTOC=1` callers; `mkall.sh`,
  `xgold.sh` and the NOTOC test scripts now go through it, so the product
  image build uses the native packer instead of gawk.  The museum
  cartridge/TOC/title/seal path is dropped; the remaining empty-cart legacy
  callers (`xgold64`, `pae16_asm`, `pae16_gate`, the `source_gold` slices and
  the AArch64 fuzz loop) now pass `NOTOC=1` through the native packer, so they
  no longer invoke `mkimg.awk`.  `src/lib/mkimg_bytes.nas` accepts
  `.org 0xHEX`, which lets the NPG1 store be placed at a fixed word base;
  `tools/npg1_pack.sh` emits the store text and `npg1_img_gate` packs it with
  the guest, finds the entry through `mkprog_find/get`, and runs the stored
  payload under n16i.  `src/lib/mkprog.nas` defines the
  replacement named program-file store: a 16-word header, fixed 16-word
  directory entries, four-byte-per-word names (16 bytes max), payload word
  address/count, entry pc and a caller-supplied limit.  `mkprog_nan_gate`
  covers format/find/get/add plus duplicate, full, long-name and limit paths.
- `nmkfs.awk`: `src/lib/nmkfs.nas` builds the NaNFS image (superblock,
  bitmap, 4-chars/word text, NUL padding) as little-endian 32-bit words.
  `nmkfs_gate` matches the host image byte-for-byte on a 25,088-byte image
  (1,066,389 steps) and on the full `nflat -> nmkfs` pipeline in one guest
  (2,821,820 steps).
- `manifest_mk.awk`: `src/tests/nawk_manifest_test.nas` +
  `tools/nawk_manifest_gate.sh` emit 4096 bytes and self-check against an
  embedded reference in NaN code (58,309 guest steps); the gate uses no
  gawk/dd/cmp.  `manifest_build.sh` still calls gawk until dynamic argument
  injection and a pure-NaN packer land.

## Stages

1. **Small line/include filters.** `nflat.awk` and `nhost_bundle.awk` are
   ported.  `src/lib/nflat.nas` reproduces the host flattener exactly
   (nested/duplicate includes, CRLF, comments outside quotes, escaped
   quotes/backslashes).  `src/lib/nbundle.nas` emits the `;@FILE` bundle with
   path normalization and dedup.
2. **Pure data transforms.** `manifest_mk.awk`, `nnuma_import.awk`,
   `acpi_fixture.awk` is ported to `src/lib/acpi_fixture.nas`; `ots.awk` reads
   structured records and emits bytes.
   `AWK_EMIT32` already covers the output side; add hex/byte input helpers
   and argument injection.
3. **Image packers.** `mkimg.awk`, `mkproof_flat.awk` combine text
   flattening, word emission, and layout placement.  `nmkfs.awk` is ported:
   `src/lib/nmkfs.nas` reproduces the host image and composes with `nflat` in
   one guest.
4. **`mkimg` program-file path.**  The NOTOC gold+guest path and the
   byte-addressed `--load-bytes` front end are ported; `a64_run.sh` uses the
   native packer.  The museum cartridge/TOC/title/seal path is removed.  The
   named store is `src/lib/mkprog.nas` (NPG1 header, 16-word entries,
   4-chars/word names, payload words + entry pc).  Remaining: wire that store
   into the image layout, plus the A64 kernel window and class table.
   `src/lib/nanrun.nas` + the `nixsh` `nanrun FILE` command now load `.nan`
   text from nanfs, convert it to canonical class-bearing words, and execute
   it under the in-guest `n16i` (`nixsh_nanrun_gate`); `nanfs/hi.nan` is the
   first seeded artifact.  The same path still needs the full checked-in
   `.nan` tool set moved into the nanfs image.
5. **Assemblers.** `src/prog/a64asm.nas` is byte-identical to `a64.awk` on
   `src/native/kan16_a64.xa64` (`a64asm_gate`, 4,640 bytes) and
   `a64_run.sh` now assembles through `src/nan/a64asm.nan`; the qemu AArch64
   run passes the hex fixture; `aarch64/tools/a64_run.sh` now assembles
   through the same NaN artifact.  The unused duplicate `tools/a64.awk` is
   deleted, and the native runner now uses the NaN assembler too; the A64
   reference core is committed (`src/tests/kan16_a64_core.bin`).  The native
   `nasm0_cli_run.nan` front end now assembles a real `.nas` source and
   compares every word/class against committed nmk output
   (`nasm0_cli_nan_gate`).  The text emitter (`src/tests/nasm0_text_run.nas`
   + `tools/nasm0_nan.sh`) assembles the full product guest to the same
   583,581 words and nmk-compatible labels (`nasm0_nan_gate`); the
   `NHOST_BUILD=0` build path and the trust cart now use it.  `CMD=check`
   is native too: `src/tests/nasm0_check_run.nas` + `tools/nasm0_check.sh`
   rebuild each word, disassemble it, and compare the comment
   (`nasm0_check_gate`).  A source-keyed cache under `build/nasm0_cache`
   makes repeat emits fast.  323 tool scripts now call the native
   emit/check wrappers, and the nhost stage-0 bootstrap uses the native
   emitter too.  The remaining `nmk.awk` users are the `.raw` fixture gates
   (the native grammar has no `.raw`), the hermetic `noc_product` audit, and
   the byte-anchored packer/signer provenance checks, which now compare
   canonical word columns and validate committed comments natively.

## Engine gaps to close before stage 1

- File open/read/include recursion through nanix (not host shell).
- Byte input -> payload records without host preprocessing.
- A byte-oriented `AWK_MATCH` mode for text lines; the current NFA scans
  payload records, which is the right internal form.

Already covered: program arguments (`AWK_ARG`), LE/BE/byte/block emit
(`AWK_EMIT32`, `AWK_EMIT8`, `AWK_EMIT32BE`, `AWK_EMITBLK`, `AWK_BSWAP`),
zero fill (`AWK_EMITZ`), memory access (`AWK_PEEK`/`AWK_POKE`),
arithmetic (`AWK_MUL/DIV/MOD`), conditional jumps (`AWK_JLT/JGT/JEQ`),
numeric text ingest and raw line ingest (`nawk_encode_text/lines`).

Gate: `tools/nawk_gate.sh` covers the engine semantics; host tools stay as
the differential oracle until each stage's byte comparison is green.
