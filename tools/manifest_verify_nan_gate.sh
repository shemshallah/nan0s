#!/bin/sh
# manifest_verify_nan_gate.sh - native verifier vs the gawk/xxd oracle.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/manifest_verify_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "manifest_verify_nan: FAIL ($*)" >&2; exit 1; }

NAN0S_IMG="$T/ok.img" NAN0S_GUEST=src/nan/nasm0_cli_ref.nan \
  sh tools/mkall.sh > "$T/mkall.log" 2>&1 ||
  { cat "$T/mkall.log" >&2; fail "signed image build"; }
[ -f "$T/ok.img" ] || fail "no signed image"
sh tools/manifest_verify_gawk.sh "$T/ok.img" > "$T/old.log" 2>&1 ||
  { cat "$T/old.log" >&2; fail "gawk oracle rejected the image"; }
sh tools/manifest_verify.sh "$T/ok.img" > "$T/new.log" 2>&1 ||
  { cat "$T/new.log" >&2; fail "native verifier rejected the image"; }
cmp -s "$T/old.log" "$T/new.log" || fail "verifier output differs"
python3 - "$T/ok.img" "$T/bad.img" <<'PY'
import sys
d = bytearray(open(sys.argv[1], 'rb').read())
d[61440] ^= 1
open(sys.argv[2], 'wb').write(d)
PY
if sh tools/manifest_verify.sh "$T/bad.img" > "$T/bad.log" 2>&1; then
  fail "native verifier accepted a corrupted manifest"
fi
echo "manifest_verify_nan: PASS (manifest/root/OTS/HMAC/anchor; corruption rejected)"
