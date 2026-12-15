#!/bin/sh
# host_tool_absence_gate.sh - product scripts must not invoke gawk/dd/xxd.
#
# A PATH shim makes those names fail loudly, then the unified image build
# (mkall -> mkimg_nan_compat -> manifest_build -> ots_sign_nan) and mkbase
# must still succeed.  This is the executable form of the host-tool transfer.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/host_tool_absence.$$"; mkdir -p "$T/bin"
trap 'rm -rf "$T"' EXIT
fail() { echo "host_tool_absence: FAIL ($*)" >&2; exit 1; }

for t in gawk awk dd xxd; do
  cat > "$T/bin/$t" <<EOF
#!/bin/sh
echo "host_tool_absence: forbidden host tool $t" >&2
exit 99
EOF
  chmod +x "$T/bin/$t"
done

PATH="$T/bin:$PATH" NAN0S_IMG="$T/image.img" \
  NAN0S_GUEST=src/nan/nasm0_cli_ref.nan \
  sh tools/mkall.sh > "$T/mkall.log" 2>&1 ||
  { cat "$T/mkall.log" >&2; fail "mkall used gawk/dd/xxd"; }
[ -s "$T/image.img" ] || fail "mkall produced no image"

PATH="$T/bin:$PATH" sh tools/mkbase.sh > "$T/mkbase.log" 2>&1 ||
  { cat "$T/mkbase.log" >&2; fail "mkbase used gawk/dd/xxd"; }

echo "host_tool_absence: PASS (mkall + mkbase with gawk/awk/dd/xxd forced to fail)"
