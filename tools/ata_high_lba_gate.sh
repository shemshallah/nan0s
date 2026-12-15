#!/bin/sh
# ata_high_lba_gate.sh - frontier-scale storage addressability (>4 GiB).
#
# Creates a sparse 5 GiB ATA image, writes one sector at LBA 8,500,000
# (byte offset 4.35 GiB), and has the NaN guest read it through ata_read28
# into the normal one-sector window.  Only the touched sector is allocated.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/ata_high.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "ata_high: FAIL ($*)" >&2; exit 1; }

[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ata_high_lba_test.nas > "$T/t.nan" 2>"$T/emit.err" ||
  { cat "$T/emit.err" >&2; fail "assembly"; }

python3 - "$T/disk.img" <<'PY'
import struct, sys
lba = 0x81B320
path = sys.argv[1]
with open(path, 'wb') as f:
    f.truncate(5 * 1024 * 1024 * 1024)
    f.seek(lba * 512)
    f.write(struct.pack('<I', 0xA5C3E1F0) * 128)
PY
[ -f "$T/disk.img" ] || fail "sparse image"

timeout 120 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --disk "$T/disk.img" --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'PASS' "$T/out" || {
  echo '--- serial ---' >&2; cat -v "$T/out" >&2
  tail -2 "$T/err" >&2; fail "high-LBA read"
}
echo "ata_high: PASS (sector at byte offset 4,352,000,000 read through ata_read28)"
