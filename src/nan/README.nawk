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
- `sha256_test.nan` / `ots_test.nan` — NIST SHA-256 vectors and the full
  Winternitz-4 sign/verify fixed vector (`src/lib/ots.nas`).
- `hex_test.nan` — hex text <-> byte codec (`src/lib/hex.nas`).
- `ots_cli_test.nan` — hex master/root -> hex signature/pubkey/keyid.
- `manifest_test.nan` / `manifest_bytes_test.nan` — runtime field block ->
  4096-byte manifest, char and byte-addressed forms.
- `manifest_cli_test.nan` — hex field text loaded with `--load-bytes` ->
  packed 4096-byte manifest.
- `mkseal_test.nan` — mkimg cartridge FNV/class-chain seals.
- `mkcart_test.nan` — simplified cartridge store, title packing and TOC.

`tools/nawk_gate.sh` and `tools/nawk_manifest_gate.sh` run these artifacts
directly, so the gates need no gawk, nmk.awk, dd, or cmp.

Regenerate from `src/tests/nawk_test.nas` /
`src/tests/nawk_manifest_test.nas` with the bootstrap assembler until the
native `nasm0` path replaces `nmk.awk`.  The remaining host boundary is the
`sh` + `nan_cli` launcher; moving the artifacts into nanix and running them
from `nixsh` is the next purity step.
