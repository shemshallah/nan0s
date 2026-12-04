#!/bin/sh
# nnuma_acpi_gate.sh - raw ACPI RSDP/XSDT/RSDT/SRAT/MADT import gate.
#
# Regenerates the byte-exact ACPI fixture from the decoded QEMU dump, requires
# the committed fixture to match (no stale bytes), assembles the guest test,
# and requires both the XSDT and RSDT paths to reproduce the synthetic nnuma
# map and pass nnuma_init/nnuma_verify.  The test also rejects a bad RSDP
# checksum, a corrupted SRAT checksum, and a build through the bad RSDP.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nnuma_acpi.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

awk -f tools/acpi_fixture.awk src/tests/nnuma_qemu_dump.txt > "$T/acpi_fixture.nas"
if ! cmp -s "$T/acpi_fixture.nas" src/tests/acpi_fixture.nas; then
  echo "nnuma_acpi: FAIL (src/tests/acpi_fixture.nas is stale; regenerate it)"
  diff -u src/tests/acpi_fixture.nas "$T/acpi_fixture.nas" | head -20
  exit 1
fi

awk -f tools/nmk.awk -v CMD=emit src/tests/nnuma_acpi_test.nas > "$T/t.nan" 2> "$T/e" || {
  echo "nnuma_acpi: FAIL (assemble)"; cat "$T/e"; exit 1; }

timeout 60 aarch64/android/nan_cli --img "$T/t.nan" --mem 16 --steps 8000000 \
  --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "nnuma_acpi: FAIL (guest '$got')"; tail -3 "$T/err"; exit 1; }

echo "nnuma_acpi: PASS (RSDP/XSDT/RSDT/SRAT/MADT bytes -> word-identical nnuma table)"
