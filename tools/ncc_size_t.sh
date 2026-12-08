#!/bin/sh
# tools/ncc_size_t.sh - 64-bit size_t / ptrdiff_t / intptr_t and the libc
# entry points that take a size_t argument (malloc family, mem/str n-forms,
# printf %zu, snprintf, qsort/bsearch).
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccsizet.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_size_t_test.nas > "$T/a.nan"
"$CLI" --img "$T/a.nan" --mem 128 --steps 200000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if diff -u src/tests/ncc_size_t.expected "$T/got"; then
  echo "ncc_size_t: PASS (64-bit size_t and size-argument libc)"
else
  echo "ncc_size_t: FAIL"; tail -2 "$T/err"; exit 1
fi
