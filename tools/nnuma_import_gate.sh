#!/bin/sh
# nnuma_import_gate.sh - build the nnuma table from a decoded QEMU/SeaBIOS
# E820 + SRAT/MADT dump and prove it is the synthetic map.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nnuma_import.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

IMP="nnuma_imported.$$.nas"
TEST="nnuma_import_test.$$.nas"
trap 'rm -f "src/tests/$IMP" "src/tests/$TEST"; rm -rf "$T"' EXIT INT TERM

awk -f tools/nnuma_import.awk src/tests/nnuma_qemu_dump.txt > "src/tests/$IMP"

# Normalize both tables to decimal words and require exact equality.
gawk '
  /^\.word/ {
    gsub(/,/, " "); $0 = $0
    line = ""
    for (i = 2; i <= NF; i++) line = line sprintf("%d ", strtonum($i))
    print line
  }' "src/tests/$IMP" > "$T/imported.words"
sed -n '/^map:/,/^badmap:/p' src/tests/nnuma_test.nas | grep '^\.word' | gawk '
  /^\.word/ {
    gsub(/,/, " "); $0 = $0
    line = ""
    for (i = 2; i <= NF; i++) line = line sprintf("%d ", strtonum($i))
    print line
  }' > "$T/synthetic.words"
if ! cmp -s "$T/synthetic.words" "$T/imported.words"; then
  echo "nnuma_import: FAIL (imported table differs from synthetic map)"
  diff -u "$T/synthetic.words" "$T/imported.words" | head -20
  exit 1
fi

# Run the full nnuma proof points against the imported map.
gawk -v imp="$IMP" '
  /^map:/ { print ".include \"" imp "\""; skip = 1; next }
  /^badmap:/ { skip = 0 }
  !skip { print }
' src/tests/nnuma_test.nas > "src/tests/$TEST"

awk -f tools/nmk.awk -v CMD=emit "src/tests/$TEST" > "$T/t.nan" 2> "$T/e" || {
  echo "nnuma_import: FAIL (assemble)"; cat "$T/e"; exit 1; }

CLI=aarch64/android/nan_cli
[ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
timeout 60 "$CLI" --img "$T/t.nan" --mem 16 --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "nnuma_import: FAIL (guest '$got')"; tail -3 "$T/err"; exit 1; }

echo "nnuma_import: PASS (E820+SRAT/MADT dump reproduces the synthetic map; all nnuma proof points)"
