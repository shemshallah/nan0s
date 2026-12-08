#!/bin/sh
# M41 gate: nested/mixed brace elision and aggregate initializer expressions.
set -e; cd "$(dirname "$0")/.."
T="${TMPDIR:-/tmp}/nccm41.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_m41_test.nas > "$T/a.nan"
./aarch64/android/nan_cli --img "$T/a.nan" --steps 400000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if diff -u src/tests/ncc_m41.expected "$T/got"; then echo "ncc_m41: PASS (nested/mixed brace elision)"; else echo "ncc_m41: FAIL"; tail -2 "$T/err"; exit 1; fi
