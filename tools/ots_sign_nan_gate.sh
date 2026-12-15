#!/bin/sh
# ots_sign_nan_gate.sh - native Winternitz-4 signer vs the gawk oracle.
#
# The product manifest path now calls ots_sign_nan.sh; tools/ots_sign.sh is
# retained only as the differential oracle in this gate.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/ots_sign_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "ots_sign_nan: FAIL ($*)" >&2; exit 1; }

MASTER=tools/ots_dev_seed.hex
[ -f "$MASTER" ] || fail "missing $MASTER"
ROOT=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef

OTS_MASTER=$MASTER sh tools/ots_sign.sh "$ROOT" "$T/oracle" > "$T/oracle.log" 2>&1 ||
  { cat "$T/oracle.log" >&2; fail "gawk oracle"; }
OTS_MASTER=$MASTER sh tools/ots_sign_nan.sh "$ROOT" "$T/native" ||
  fail "native signer"
for f in sig pub kid anchor; do
  cmp -s "$T/oracle/$f.hex" "$T/native/$f.hex" ||
    fail "$f.hex differs from gawk oracle"
done
# Reproduce the shipped product image's signature when it is present.
if [ -f build/nan0s.img ]; then
  ROOT=$(od -An -tx1 -v -j $((61440 + 296)) -N32 build/nan0s.img | tr -d ' \n')
  OTS_MASTER=tools/ots_dev_seed.hex sh tools/ots_sign_nan.sh "$ROOT" "$T/product" ||
    fail "native product signer"
  imghex() { od -An -tx1 -v -j "$1" -N"$2" build/nan0s.img | tr -d ' \n'; }
  imghex $((61440 + 232)) 16 > "$T/p.kid"
  imghex $((61440 + 248)) 32 > "$T/p.pub"
  imghex $((61440 + 512)) 2144 > "$T/p.sig"
  imghex 65536 512 > "$T/p.anchor"
  head -c 32 "$T/product/kid.hex" > "$T/n.kid"
  head -c 64 "$T/product/pub.hex" > "$T/n.pub"
  head -c 4288 "$T/product/sig.hex" > "$T/n.sig"
  head -c 1024 "$T/product/anchor.hex" > "$T/n.anchor"
  for f in kid pub sig anchor; do
    cmp -s "$T/p.$f" "$T/n.$f" || fail "shipped product $f differs"
  done
  echo "ots_sign_nan: shipped product signature reproduced"
fi
echo "ots_sign_nan: PASS (sig/pub/kid/anchor byte-identical to gawk oracle)"
