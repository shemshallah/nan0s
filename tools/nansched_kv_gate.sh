#!/bin/sh
# tools/nansched_kv_gate.sh - KV/NUMA- and SLIT-distance-aware steal gate.
#
# Builds src/tests/nansched_kv_test.nas with the NaN-native assembler and runs it on the
# aarch64/android/nan_cli NaN machine.  The image proves:
#   - per-task KV slab/bytes/node fields (+13/+14/+15) and the KV get/set API;
#   - a per-CPU node map and node-aware victim selection;
#   - same-node preference with positive deadline slack, expired-task pass 2,
#     affinity skipping, and the exact legacy FIFO fallback when no map exists;
#   - SLIT order: nearest node before farther nodes, ties by node id, then
#     next-nearest, with deadline slack still outranking distance;
#   - KV migration drains the source, fences the new epoch, and commit starts
#     the task on the destination with retargeted slab/node metadata;
#   - tier-aware KV placement through real nheap HBM/CXL/PMEM heaps, and a
#     steal that keeps cold remote PMEM slabs on their home node;
#   - steal hysteresis: hot victims reject non-urgent tasks, near deadlines
#     override, and the window expires after NSD_HOT_TICKS ticks;
#   - live-generation handoff: the trace head survives KV migration, the task
#     and KV epochs advance, and the destination fence gates the new start.
#
# On success the gate emits exactly O.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${TMPDIR:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/nansched_kv.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

fail() {
  echo "nansched_kv: FAIL ($*)" >&2
  exit 1
}

[ -f src/lib/nansched_mp.nas ] || fail "missing src/lib/nansched_mp.nas"
[ -f src/lib/nansched_kv.nas ] || fail "missing src/lib/nansched_kv.nas"
[ -f src/lib/nheap.nas ] || fail "missing src/lib/nheap.nas"
[ -f src/tests/nansched_kv_test.nas ] || fail "missing test image"

for sym in NSD_T_KVSLAB NSD_T_KVBYTES NSD_T_KVNODE NSD_T_KVEPOCH \
           NSD_T_KVOWNER NSD_T_KVFENCE NSD_T_KVFLAGS NSD_C_NODEMAP \
           NSD_C_KVSTEALS NSD_C_DISTMAP NSD_C_NODES NSD_C_KVMIGS NSD_T_TRACE \
           nsched_trace nsched_trace_get nsched_kv \
           nsched_kv_get nsched_kv_read nsched_kv_commit nsched_kv_tier \
           nsched_node_map nsched_cpu_node nsched_node_dist nsd_steal_node; do
  grep -q "^\.equ $sym \|^$sym:" src/lib/nansched_mp.nas || \
    fail "missing $sym"
done
# The node-aware scan must stay behind the node-map guard so contexts without
# a map keep the exact FIFO head steal.
grep -q '@nsd_st_legacy' src/lib/nansched_mp.nas || \
  fail "missing legacy FIFO fallback"
grep -q '^nkv_place:' src/lib/nansched_kv.nas || fail "missing nkv_place"

if ! make -s -C aarch64/android nan_cli 2> "$T/make.err"; then
  if [ -x ./aarch64/android/nan_cli ]; then
    echo "nansched_kv: note: oracle build unavailable; using existing nan_cli" >&2
  else
    cat "$T/make.err" >&2
    fail "cannot build nan_cli"
  fi
fi

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nansched_kv_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
    cat "$T/emit.err" >&2
    fail "nmk emit"
  }
WORDS=$(sed -n 's/^words //p' "$T/emit.err" | tail -1)
[ -n "$WORDS" ] || fail "no word count"
[ "$WORDS" -lt 28672 ] || fail "image $WORDS words reaches the stack"
sh tools/nasm0_check.sh "$T/t.nan" 2> "$T/check.err" || {
  cat "$T/check.err" >&2
  fail "nmk check"
}
grep -q '^check: 0 mismatches$' "$T/check.err" || {
  cat "$T/check.err" >&2
  fail "assembler round-trip"
}
for sym in nsched_trace nsched_trace_get nsched_kv nsched_kv_get \
           nsched_kv_read nsched_kv_commit \
           nsched_kv_tier nsched_node_map nsched_cpu_node nsched_node_dist \
           nsched_steal nsd_steal_node; do
  grep -q "^$sym " "$T/labels" || fail "missing image symbol $sym"
done
timeout 60 ./aarch64/android/nan_cli --img "$T/t.nan" --mem 64 \
  --steps 5000000 --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "--- nan_cli ---" >&2
  cat -v "$T/out" >&2
  tail -5 "$T/err" >&2
  fail "image did not prove O"
}
[ "$(wc -c < "$T/out")" -eq 1 ] || fail "output is not exactly one byte"
printf 'O'
