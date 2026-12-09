#!/bin/sh
# mkbase_nan_gate.sh - native mkbase vs the gawk/xxd oracle.
#
# The product path calls tools/mkbase.sh (dd_nan + nhexdump).  The old gawk
# implementation is retained only as a differential oracle in this gate.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/mkbase_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "mkbase_nan: FAIL ($*)" >&2; exit 1; }

[ -x tools/mkbase_gawk.sh ] || fail "missing gawk oracle"
MKBASE_FORCE=1 sh tools/mkbase.sh > "$T/native.log" 2>&1 || { cat "$T/native.log" >&2; fail "native"; }
cp x86/build/base.img "$T/base.native"
cp src/vm/nanvm0.nan "$T/nanvm0.native"

sh tools/mkbase_gawk.sh > "$T/oracle.log" 2>&1 || {
  cat "$T/oracle.log" >&2; fail "oracle"; }
cmp -s "$T/base.native" x86/build/base.img || fail "base.img differs from oracle"
cmp -s "$T/nanvm0.native" src/vm/nanvm0.nan || fail "nanvm0.nan differs from oracle"

# Leave the tree on the native outputs even if the oracle rewrote them.
cp "$T/base.native" x86/build/base.img
cp "$T/nanvm0.native" src/vm/nanvm0.nan
echo "mkbase_nan: PASS (base.img + nanvm0.nan byte-identical to gawk/xxd oracle)"
