#!/bin/sh
# mkimg_cli_nan_gate.sh - byte-loaded mkimg packer front end.
#
# Checks the zero-gold and nonzero-gold paths against fixed SHA-256 values
# produced by the host mkimg reference before it is removed.  The gate uses
# no gawk, xxd, dd or cmp at run time.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/mkimg_cli.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail(){ echo "mkimg_cli: FAIL ($*)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
[ -f src/tests/mkimg_cli_guest.nan ] || fail "missing guest fixture"
[ -f src/tests/mkimg_cli_gold.hex ] || fail "missing gold fixture"
hashf(){ sha256sum "$1" | cut -d' ' -f1; }

# Zero-gold path (what tools/a64_run.sh uses).
sh tools/mkimg_nan.sh --boot "$T/boot0.bin" \
  src/tests/mkimg_cli_guest.nan "$T/guest0.bin" || fail "zero-gold pack"
[ "$(hashf "$T/boot0.bin")" = "ba94f4fc23bbfd7aad74c63182762c968873af9fd0bf87d2de32f366a43f8e8b" ] \
  || fail "zero-gold boot mismatch"
[ "$(hashf "$T/guest0.bin")" = "fda575a63cdd6c4fa01d9be5414d01086909adfec0a98f5c70beb6598760f6f8" ] \
  || fail "zero-gold guest mismatch"

# Nonzero gold hex path.
sh tools/mkimg_nan.sh --gold src/tests/mkimg_cli_gold.hex --boot "$T/boot1.bin" \
  src/tests/mkimg_cli_guest.nan "$T/guest1.bin" || fail "gold pack"
[ "$(hashf "$T/boot1.bin")" = "ddfefa7a69ce8f743aa8d5b6033da44edc5b89defc3ba9d0f4c5a9582de84a93" ] \
  || fail "gold boot mismatch"
[ "$(hashf "$T/guest1.bin")" = "fda575a63cdd6c4fa01d9be5414d01086909adfec0a98f5c70beb6598760f6f8" ] \
  || fail "gold guest mismatch"

echo "mkimg_cli: PASS (byte-loaded gold+guest; 66048 boot + 8*LMAX guest)"
