#!/bin/sh
# nnuma_slit_gate.sh - SLIT/HMAT import, distance API and remote fallback.
#
# Rebuilds the extended ACPI fixture from the decoded base dump plus the
# SLIT/HMAT dump, assembles the guest test, and requires exact `O`.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nnuma_slit.$$"; mkdir -p "$T"
EXT="src/tests/acpi_fixture_ext.nas"
trap 'rm -f "$EXT"; rm -rf "$T"' EXIT INT TERM

cat src/tests/nnuma_qemu_dump.txt src/tests/nnuma_slit_dump.txt > "$T/ext_dump.txt"
awk -f tools/acpi_fixture.awk "$T/ext_dump.txt" > "$EXT" 2> "$T/e" || {
  echo "nnuma_slit: FAIL (fixture)"; cat "$T/e"; exit 1; }

awk -f tools/nmk.awk -v CMD=emit src/tests/nnuma_slit_test.nas > "$T/t.nan" 2> "$T/e" || {
  echo "nnuma_slit: FAIL (assemble)"; cat "$T/e"; exit 1; }

timeout 60 aarch64/android/nan_cli --img "$T/t.nan" --mem 16 --steps 8000000 \
  --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "nnuma_slit: FAIL (guest '$got')"; tail -3 "$T/err"; exit 1; }

echo "nnuma_slit: PASS (SLIT distances + HMAT latency/bandwidth, nearest-node hints, nheap remote fallback)"
