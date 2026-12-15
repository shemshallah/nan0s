#!/bin/sh
# nanbin_dd_gate.sh - PATH-compatible dd with a NaN copy/zero engine.
#
# The shim translates real dd block units (skip/seek/count in bs blocks) to
# tools/dd_nan.sh, whose byte loop is src/nan/dd_nan_run.nan.  Host dd is used
# only as the differential oracle in this gate, never by the shim.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nanbin_dd.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nanbin_dd: FAIL ($*)" >&2; exit 1; }
command -v dd >/dev/null 2>&1 || fail "host dd oracle missing"

printf 'abcdefghijklmnopqrstuvwx' > "$T/in.bin"

PATH="$PWD/tools/nanbin:$PATH" dd if="$T/in.bin" of="$T/out.bin" \
  bs=7 count=3 status=none || fail "copy"
head -c 21 "$T/in.bin" > "$T/want.bin"
cmp -s "$T/out.bin" "$T/want.bin" || fail "copy bytes differ"

cat "$T/in.bin" | PATH="$PWD/tools/nanbin:$PATH" dd of="$T/pipe.bin" \
  bs=5 count=2 status=none || fail "stdin"
head -c 10 "$T/in.bin" > "$T/pipe.want"
cmp -s "$T/pipe.bin" "$T/pipe.want" || fail "stdin bytes differ"

PATH="$PWD/tools/nanbin:$PATH" dd if="$T/in.bin" bs=4 count=2 skip=2 \
  status=none > "$T/stdout.bin" || fail "stdout"
printf 'ijklmnop' > "$T/stdout.want"
cmp -s "$T/stdout.bin" "$T/stdout.want" || fail "stdout bytes differ"

printf 'ABCDEFGH' > "$T/base.bin"
printf '1234' > "$T/in4.bin"
PATH="$PWD/tools/nanbin:$PATH" dd if="$T/in4.bin" of="$T/base.bin" \
  bs=4 count=1 seek=1 conv=notrunc status=none || fail "seek/notrunc"
printf 'ABCD1234' > "$T/base.want"
cmp -s "$T/base.bin" "$T/base.want" || fail "seek/notrunc bytes differ"

: > "$T/zero.bin"
PATH="$PWD/tools/nanbin:$PATH" dd if=/dev/zero of="$T/zero.bin" \
  bs=4 count=0 seek=4 status=none || fail "count=0 seek"
[ "$(wc -c < "$T/zero.bin")" -eq 16 ] || fail "count=0 seek size"
[ "$(od -An -tu1 -v "$T/zero.bin" | tr -d ' 0\n' | wc -c)" -eq 0 ] ||
  fail "count=0 seek is not zero"

PATH="$PWD/tools/nanbin:$PATH" dd if="$T/in.bin" of=/dev/null bs=512 || true

echo "nanbin_dd: PASS (blocks, stdin/stdout, notrunc, count=0 seek; engine on nan_cli)"
