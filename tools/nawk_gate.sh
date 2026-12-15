#!/bin/sh
# nawk_gate.sh - run the checked-in NaN-Awk test artifact.
# No gawk, nmk.awk, dd, or cmp: the compiled .nan is the fixture.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nawk.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nawk: FAIL ($*)" >&2; exit 1; }
IMG=${NAWK_NAN:-src/nan/nawk_test.nan}
[ -f "$IMG" ] || fail "missing $IMG"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
timeout 60 ./aarch64/android/nan_cli --img "$IMG" --mem 256 \
  --steps 2000000 --serial > "$T/out" 2> "$T/err" || true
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
  tail -2 "$T/err" >&2; fail "artifact output mismatch"; }
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "nawk: PASS (checked-in NaN artifact; ${steps:-})"
