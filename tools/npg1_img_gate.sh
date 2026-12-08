#!/bin/sh
# npg1_img_gate.sh - NPG1 program store built into the mkimg guest layout.
#
# npg1_pack.sh turns a .nan program into canonical store text at a fixed word
# base; mkimg packs it with the guest; the guest finds the entry with
# mkprog_find/get and executes the stored payload under n16i.  Serial "KOK"
# proves store build, lookup and run all happened in the packed image.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/npg1_img.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "npg1_img: FAIL ($*)" >&2; exit 1; }

[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
B=0x400000

sh tools/nasm0_nan.sh -v CMD=emit src/tests/npg1_hello.nas > "$T/hello.nan" 2>"$T/hello.err" ||
  { cat "$T/hello.err" >&2; fail "hello assembly"; }
sh tools/npg1_pack.sh --base "$B" --out "$T/store.nan" hello "$T/hello.nan" 2>"$T/store.err" ||
  { cat "$T/store.err" >&2; fail "store build"; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/npg1_img_test.nas > "$T/guest.nan" 2>"$T/guest.err" ||
  { cat "$T/guest.err" >&2; fail "guest assembly"; }
cat "$T/guest.nan" "$T/store.nan" > "$T/all.nan"
sh tools/mkimg_nan.sh "$T/all.nan" "$T/guest.bin" 2>"$T/pack.err" ||
  { cat "$T/pack.err" >&2; fail "image pack"; }
[ -s "$T/guest.bin" ] || fail "empty guest image"

timeout 120 ./aarch64/android/nan_cli --img src/nan/mkprog_test.nan \
  --load-words "0:$T/guest.bin" --mem 64 --steps 20000000 --serial \
  > "$T/run.out" 2> "$T/run.err" || true
grep -qx 'KOK' "$T/run.out" || {
  echo '--- serial ---' >&2; cat -v "$T/run.out" >&2
  tail -2 "$T/run.err" >&2; fail "stored program did not run"
}
steps=$(grep -o '[0-9]* steps' "$T/run.err" | head -1 || true)
echo "npg1_img: PASS (store at $B, find/get/run under n16i; ${steps:-})"
