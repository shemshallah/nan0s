#!/bin/sh
# mkimg_nan_compat.sh - run the NaN packer through old mkimg.awk -v arguments.
#
# This is a transition shim for dev scripts that used:
#   sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=... -v GUEST=... \
#        -v CARTS=... -v OUTB=... -v OUTG=...
# Only the NOTOC path is accepted; CARTS is ignored.
set -eu
cd "$(dirname "$0")/.."
NOTOC=0
GOLD=
GUEST=
OUTB=
OUTG=
while [ $# -gt 0 ]; do
  if [ "$1" = "-f" ]; then
    shift 2 2>/dev/null || shift
    continue
  fi
  if [ "$1" != "-v" ] || [ $# -lt 2 ]; then
    shift
    continue
  fi
  kv=$2; shift 2
  case "$kv" in
    NOTOC=*) NOTOC=${kv#*=} ;;
    GOLD=*) GOLD=${kv#*=} ;;
    GUEST=*) GUEST=${kv#*=} ;;
    OUTB=*) OUTB=${kv#*=} ;;
    OUTG=*) OUTG=${kv#*=} ;;
    CARTS=*) : ;;
  esac
done
[ "$NOTOC" = 1 ] || {
  echo "mkimg_nan_compat: only NOTOC=1 is supported" >&2
  exit 2
}
[ -n "$GUEST" ] || { echo "mkimg_nan_compat: missing GUEST" >&2; exit 2; }
[ -n "$OUTG" ] || { echo "mkimg_nan_compat: missing OUTG" >&2; exit 2; }
set -- "$GUEST" "$OUTG"
[ -z "$OUTB" ] || set -- --boot "$OUTB" "$@"
[ -z "$GOLD" ] || set -- --gold "$GOLD" "$@"
exec sh tools/mkimg_nan.sh "$@"
