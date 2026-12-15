# NaN-Awk compiled fixtures

These are checked-in NaN16 artifacts, not generated at gate time:

- `nawk_test.nan` — the fourteen-fixture engine test
  (sum, literal, map, NFA, captures, text, emit, args, endian, math, block,
  memory, lines).
- `nawk_manifest.nan` — the 4096-byte `manifest_mk` port with the expected
  manifest embedded and a NaN comparator (prints P/O).
- `nawk_selfhost.nan` — `nasm0` self-host proof: the flattened NaN-Awk
  source and the expected words/classes are embedded; the NaN assembler
  emits 131,341 words and compares every payload and class (prints P/O).
- `nawk_manifest_selfhost.nan` — the same proof for the flattened manifest
  source: 132,795 words/classes (prints P/O).
- `nawk_execself.nan` — assemble-and-run: nasm0 assembles the flattened
  engine at base 0, the guest jumps to word 0, and the engine prints the
  full fixture output.  No reference comparison (7,508,572 steps).
- `nasm0_cli_run.nan` — native assembler front end: source at byte
  `0x400000`, expected `.nan` words at `0x2000000`; `nasm0_cli_nan_gate`
  compares every payload/class on the boot-smoke source.
- `nasm0_text_run.nan` — nmk-compatible text emitter: assembles source bytes
  in-guest, writes canonical `.nan` text plus a `name value` label table, and
  matches the full product guest (583,581 words/classes) and nmk labels.
  Driven by `tools/nasm0_nan.sh`; covered by `nasm0_nan_gate`.
- `npg1_img_test.nas` + `tools/npg1_pack.sh` — NPG1 store in the `mkimg`
  guest layout (`.org` base, header, 16-word entries, payload words); the
  test finds `hello` with `mkprog_find/get` and runs it under n16i.
- `nasm0_check_run.nan` — native `nmk CMD=check`: rebuilds each canonical
  word from its near/payload/far fields, disassembles it with the shared
  disassembler, and compares the comment text (spaces ignored).  Reports
  `MISMATCH` / `check: N mismatches`; `nasm0_check_gate` covers the committed
  reference, `src/tools/nanpack.nan`, and a deliberately corrupted line.
- `nasm0_selfhost.nan` — the assembler assembles its own flattened source
  and matches 3,920 reference words/classes, validating the `0xF0000`
  `LDS`/`STS` state encoding (11,448,612 steps).
- `nflat_test.nan` / `nflat_nested.nan` — the NaN-native `.include`
  flattener (`src/lib/nflat.nas`) matches the host output on the nawk graph
  (23,874 characters) and on nested/duplicate/CRLF/quote edges.
- `nmkfs_test.nan` / `nflat_nmkfs.nan` — the NaNFS image builder
  (`src/lib/nmkfs.nas`) matches the host 25,088-byte image, and the full
  `nflat -> nmkfs` pipeline runs in one guest.
- `nbundle_test.nan` / `nbundle_norm.nan` — the nhost bundle writer
  (`src/lib/nbundle.nas`) matches the host bundle and normalizes/dedups
  `./`, `..` and repeated includes.
- `mkimg_test.nan` — the `mkimg.awk` NOTOC path (`src/lib/mkimg.nas`)
  matches the host 66,048-byte boot and 32,768-byte guest image.
- `acpi_fixture_run.nan` — the native ACPI/E820 fixture generator
  (`src/lib/acpi_fixture.nas`): decoded dump -> E820/RSDP/RSDT/XSDT/SRAT/
  MADT plus optional SLIT/HMAT `.nas` text.  `acpi_nan_gate` matches the
  committed base fixture and generates the extended dump.
- `tools/mkimg_nan_compat.sh` — transition shim for old `-v NOTOC=1`
  callers; `mkall.sh`, `xgold.sh` and the NOTOC test scripts use the native
  packer through it.
- `mkimg_cli_run.nan` — the byte-addressed packer front end
  (`src/lib/mkimg_bytes.nas`): `--load-bytes` guest/gold text is parsed in
  place, with no staging buffer and no overlap with the `0xF0900` packer
  state.  `mkimg_cli_nan_gate` checks zero-gold and nonzero-gold outputs.
- `mkprog_test.nan` — the named program-file store (`src/lib/mkprog.nas`):
  16-word header/directory entries, four-byte-per-word names, up to 4,096
  entries, payload bounds, duplicate/full/limit errors and `find`/`get`.
- `nanrun_run.nan` — `--load-bytes` front end for `src/lib/nanrun.nas`;
  `nanrun_file_nan_gate` loads the checked-in `nanfs_test.nan` and runs it
  under n16i, printing `NANFS PASS`.
- `nanrun_test.nan` — `.nan` text -> canonical raw words
  (`src/lib/nanrun.nas`), then executes the loaded program under `n16i`.
  `nanfs/hi.nan` seeds a three-word artifact for the `nixsh` `nanrun` path;
  `nanrun_file_nan_gate` runs the real checked-in `nanfs_test.nan` through
  the same file-loaded parser.
- `sha256_test.nan` / `ots_test.nan` — NIST SHA-256 vectors and the full
  Winternitz-4 sign/verify fixed vector (`src/lib/ots.nas`).
- `hex_test.nan` — hex text <-> byte codec (`src/lib/hex.nas`).
- `ots_cli_test.nan` — hex master/root -> hex signature/pubkey/keyid.
- `manifest_test.nan` / `manifest_bytes_test.nan` — runtime field block ->
  4096-byte manifest, char and byte-addressed forms.
- `manifest_cli_test.nan` — hex field text loaded with `--load-bytes` ->
  packed 4096-byte manifest.
- `a64asm.nan` — NaN A64 assembler, byte-identical to `a64.awk` on the
  kan16 core and wired into `tools/a64_run.sh`.

`tools/nawk_gate.sh` and `tools/nawk_manifest_gate.sh` run these artifacts
directly, so the gates need no gawk, nmk.awk, dd, or cmp.

Regenerate from `src/tests/nawk_test.nas` /
`src/tests/nawk_manifest_test.nas` with the bootstrap assembler until the
native `nasm0` path replaces `nmk.awk`.  The remaining host boundary is the
`sh` + `nan_cli` launcher; moving the artifacts into nanix and running them
from `nixsh` is the next purity step.
