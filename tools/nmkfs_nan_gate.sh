#!/bin/sh
# nmkfs_nan_gate.sh - native nflat+nmkfs CLI vs the host-awk oracle.
#
# The product path calls tools/nmkfs.sh, which now runs nmkfs_nan.sh.  This
# gate keeps the old gawk implementation as a differential oracle only.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nmkfs_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nmkfs_nan: FAIL ($*)" >&2; exit 1; }

[ -x tools/nmkfs_gawk.sh ] || fail "missing gawk oracle"
for src in src/tests/nawk_test.nas src/tests/nfix_test.nas; do
  base=$(basename "$src" .nas)
  sh tools/nmkfs_gawk.sh "$src" "$T/$base.oracle" || fail "$base oracle"
  sh tools/nmkfs_nan.sh "$src" "$T/$base.native" > "$T/$base.log" ||
    { cat "$T/$base.log" >&2; fail "$base native"; }
  cmp -s "$T/$base.native" "$T/$base.oracle" ||
    fail "$base image differs from gawk oracle"
  echo "nmkfs_nan: $base identical ($(wc -c < "$T/$base.native") bytes)"
done
echo "nmkfs_nan: PASS (nflat+nmkfs in-guest, byte-equal to gawk oracle)"
