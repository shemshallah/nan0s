#!/bin/sh
# a64_smp_gate.sh - A64 multi-AP startup: the core PSCI-releases
# secondary CPUs into a park trampoline at boot and publishes the real
# CPU count (port 0x4E0F) and AP bitmap (0x4E0E); CPU id (0x4E08) is 0
# on the BSP.  Runs the port probe at -smp 1/2/4.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_smp: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_smp.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_smp: FAIL ($*)" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_smp_test.nas > "$T/t.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
for spec in "1 11" "2 23" "4 4F"; do
  set -- $spec
  A64_CPU=${A64_CPU:-max} A64_MEM=512M A64_SMP=$1 TMPDIR="$T" \
    timeout 90 sh tools/a64_run.sh "$T/t.nan" 45 > "$T/out.$1" 2> "$T/err.$1" || true
  got=$(head -1 "$T/out.$1" | tr -d '\r')
  [ "$got" = "$2" ] || { echo "smp $1 got: $got want: $2" >&2; cat -v "$T/out.$1" >&2; fail "ports at -smp $1"; }
  echo "a64_smp: -smp $1 ports OK ($got)"
done
echo "a64_smp: PASS (PSCI release, count/bitmap ports at -smp 1/2/4)"
