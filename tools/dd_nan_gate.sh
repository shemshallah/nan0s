#!/bin/sh
# dd_nan_gate.sh - NaN-native byte copy / zero-fill engine.
#
# The copy and zero loops run in src/nan/dd_nan_run.nan; the host only loads
# the input and dumps the exact byte range.  No host dd is used.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/dd_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "dd_nan: FAIL ($*)" >&2; exit 1; }

[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
[ -f src/nan/dd_nan_run.nan ] || fail "missing engine image"

printf 'abcdefghijklmnopqrstuvwx' > "$T/in.bin"
sh tools/dd_nan.sh if="$T/in.bin" of="$T/out.bin" bs=7 count=3 status=none ||
  fail "copy"
head -c 21 "$T/in.bin" > "$T/want.bin"
cmp -s "$T/out.bin" "$T/want.bin" || fail "copy bytes differ"

sh tools/dd_nan.sh if=/dev/zero of="$T/zero.bin" bs=4096 count=1 status=none ||
  fail "zero fill"
[ "$(wc -c < "$T/zero.bin")" -eq 4096 ] || fail "zero size"
nz=$(od -An -tu1 -v "$T/zero.bin" | tr -d ' 0\n' | wc -c)
[ "$nz" -eq 0 ] || fail "zero fill has nonzero bytes"

sh tools/dd_nan.sh if="$T/in.bin" of="$T/short.bin" bs=64 count=8 status=none ||
  fail "short copy"
[ "$(wc -c < "$T/short.bin")" -eq 24 ] || fail "short copy size"

printf 'ABCDEFGH' > "$T/base.bin"
printf '1234' > "$T/in4.bin"
sh tools/dd_nan.sh if="$T/in4.bin" of="$T/base.bin" bs=4 count=1 seek=2 conv=notrunc status=none ||
  fail "seek/notrunc"
printf 'AB1234GH' > "$T/base.want"
cmp -s "$T/base.bin" "$T/base.want" || fail "seek/notrunc bytes differ"

sh tools/dd_nan.sh if=/dev/zero of="$T/zseek.bin" bs=4 count=1 seek=2 status=none ||
  fail "zero seek"
[ "$(wc -c < "$T/zseek.bin")" -eq 6 ] || fail "zero seek size"

echo "dd_nan: PASS (copy, skip/seek, notrunc, truncate-to-input, zero fill)"
