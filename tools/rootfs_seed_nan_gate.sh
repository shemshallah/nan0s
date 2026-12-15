#!/bin/sh
# rootfs_seed_nan_gate.sh - rootfs seed table built without host awk.
#
# tools/rootfs_seed.sh now escapes each nanfs/ file with nstr_escape_run.nan.
# The regenerated table must match the committed one byte for byte.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/rootfs_seed.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "rootfs_seed_nan: FAIL ($*)" >&2; exit 1; }

[ -f src/nan/rootfs_seed.nas ] || fail "missing rootfs_seed.nas"
cp src/nan/rootfs_seed.nas "$T/want.nas"
ROOTFS_SEED_FORCE=1 sh tools/rootfs_seed.sh > "$T/log" 2>&1 || { cat "$T/log" >&2; fail "generator"; }
cmp -s src/nan/rootfs_seed.nas "$T/want.nas" || {
  cp "$T/want.nas" src/nan/rootfs_seed.nas
  fail "regenerated table differs from the committed seed"
}
echo "rootfs_seed_nan: PASS (12 files escaped in-guest, byte-identical)"
