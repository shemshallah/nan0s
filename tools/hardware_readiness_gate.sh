#!/bin/sh
# hardware_readiness_gate.sh - validate the CPU/memory capability manifest.
#
# The probe must report every required field, a PASS/FAIL status per row, and
# an OVERALL verdict.  On a prototype host --require must fail closed; on a
# frontier host it must pass.  This gate checks the probe itself, not the
# hardware.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/hwread.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() { echo "hardware_readiness: FAIL ($*)" >&2; exit 1; }
[ -f tools/hardware_readiness.sh ] || fail "missing probe"
sh -n tools/hardware_readiness.sh || fail "shell syntax"

sh tools/hardware_readiness.sh > "$T/report" 2> "$T/err" || fail "report run"
for key in 'NAN0S HARDWARE READINESS' 'arch=' 'CPU cores' 'RAM' \
           '5-level paging' 'AVX2' 'AVX-512F' 'AMX tile' 'NUMA nodes' \
           'IOMMU' '1 GiB hugepages' 'OVERALL:'; do
  grep -q "$key" "$T/report" || fail "missing report field: $key"
done
grep -q 'PASS\|FAIL' "$T/report" || fail "no status column"

# --require must agree with the OVERALL verdict.
set +e
sh tools/hardware_readiness.sh --require >/dev/null 2>&1
rc=$?
set -e
if grep -q 'OVERALL: FRONTIER-READY' "$T/report"; then
  [ "$rc" -eq 0 ] || fail "--require rejected a frontier-ready host"
else
  [ "$rc" -ne 0 ] || fail "--require accepted a NOT READY host"
fi

printf 'O\n'
echo "hardware_readiness: PASS (manifest fields, PASS/FAIL rows, fail-closed --require)"
