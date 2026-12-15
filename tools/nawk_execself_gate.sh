#!/bin/sh
# nawk_execself_gate.sh - assemble NaN-Awk in-guest, then run the result.
#
# The checked-in artifact embeds the flattened NaN-Awk source and the
# NaN-native nasm0.  nasm0 assembles the source into low memory (base 0),
# then the program jumps to word 0 and executes it.  The expected fixture
# output is produced with no host assembler and no reference comparison.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nawk_execself.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nawk_execself: FAIL ($*)" >&2; exit 1; }
IMG=${NAWK_EXECSELF_NAN:-src/nan/nawk_execself.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 120 ./aarch64/android/nan_cli --img "$IMG" --mem 256 \
  --steps 2000000000 --serial > "$T/out" 2> "$T/err" || true
cat > "$T/expected" <<'EOF'
120
2
4
2
error
123
60
3
12
287454020
1144201745
9
10
1
2
3
4660
0
2
O
EOF
got=$(cat "$T/out"); want=$(cat "$T/expected")
[ "$got" = "$want" ] || {
  echo '--- serial ---' >&2; printf '%s\n' "$got" >&2
  tail -2 "$T/err" >&2; fail "assembled program output mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nawk_execself: PASS (nasm0 assembles and runs the engine; ${steps:-})"
