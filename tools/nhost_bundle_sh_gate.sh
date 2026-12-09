#!/bin/sh
# nhost_bundle_sh_gate.sh - POSIX-sh bundle writer vs the gawk oracle.
#
# nhost_emit_guest.sh now builds its source bundle with nhost_bundle_sh.sh.
# The old gawk bundle writer is kept only as a differential oracle here.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nhost_bundle_sh.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nhost_bundle_sh: FAIL ($*)" >&2; exit 1; }

for m in src/prog/nhost.nas src/gui/gui_sched_boot.nas; do
  b=$(basename "$m" .nas)
  gawk -f tools/nhost_bundle.awk -v MAIN="$m" > "$T/$b.oracle" ||
    fail "$b gawk oracle"
  sh tools/nhost_bundle_sh.sh "$m" > "$T/$b.native" ||
    fail "$b native"
  cmp -s "$T/$b.native" "$T/$b.oracle" ||
    fail "$b bundle differs from gawk oracle"
  echo "nhost_bundle_sh: $b identical ($(wc -c < "$T/$b.native") bytes)"
done
echo "nhost_bundle_sh: PASS (source bundles byte-equal to gawk)"
