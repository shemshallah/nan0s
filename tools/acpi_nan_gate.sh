#!/bin/sh
# acpi_nan_gate.sh - native ACPI fixture generator parity.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/acpi_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail(){ echo "acpi_nan: FAIL ($*)" >&2; exit 1; }
[ -f src/tests/nnuma_qemu_dump.txt ] || fail "missing dump"
[ -f src/tests/acpi_fixture.nas ] || fail "missing committed fixture"
[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"

sh tools/acpi_nan.sh src/tests/nnuma_qemu_dump.txt "$T/base.nas" || fail "base generate"
[ "$(sha256sum "$T/base.nas" | cut -d' ' -f1)" = \
  "$(sha256sum src/tests/acpi_fixture.nas | cut -d' ' -f1)" ] \
  || fail "committed base fixture is stale"

cat src/tests/nnuma_qemu_dump.txt src/tests/nnuma_slit_dump.txt > "$T/ext_dump.txt"
sh tools/acpi_nan.sh "$T/ext_dump.txt" "$T/ext.nas" || fail "extended generate"
grep -q 'acpi_slit:' "$T/ext.nas" || fail "missing SLIT"
grep -q 'acpi_hmat:' "$T/ext.nas" || fail "missing HMAT"
grep -q 'acpi_hmat:' src/tests/acpi_fixture.nas && fail "base fixture has HMAT"
echo "acpi_nan: PASS (base fixture exact; SLIT/HMAT extended dump generates)"
