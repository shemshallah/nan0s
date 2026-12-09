#!/bin/sh
# nhost_bundle_sh.sh - source bundle for nhost without gawk.
#
#   sh tools/nhost_bundle_sh.sh MAIN.nas > bundle
#
# Emits ;@MAIN plus ;@FILE markers and file text for every reachable .include,
# in parent-before-include DFS order.  Include scanning is line-oriented and
# quote/comment aware; paths are normalized like nhost_bundle.awk.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
[ $# -eq 1 ] || { echo "usage: nhost_bundle_sh.sh MAIN.nas" >&2; exit 2; }
MAIN=$1

TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nhost_bundle.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
SEEN=" "
N=0

norm() { # path -> normalized
  _out=
  _oldIFS=$IFS
  IFS=/
  for _c in $1; do
    case $_c in
      ''|.) ;;
      ..) _out=${_out%/*} ;;
      *) _out=${_out:+$_out/}$_c ;;
    esac
  done
  IFS=$_oldIFS
  printf '%s' "$_out"
}

flat() {
  _path=$(norm "$1")
  [ -n "$_path" ] || return 0
  case $SEEN in *" $_path "*) return 0 ;; esac
  SEEN="$SEEN$_path "
  [ -f "$_path" ] || return 0
  printf ';@FILE %s\n' "$_path"
  cat "$_path"
  _d=$(dirname "$_path")
  N=$((N + 1))
  _list="$T/incs.$N"
  : > "$_list"
  while IFS= read -r _line || [ -n "$_line" ]; do
    _t=${_line#"${_line%%[! 	]*}"}
    case $_t in
      .include[!A-Za-z0-9_]*|.include)
        _p=${_t#.include}
        _p=${_p#*\"}
        _p=${_p%%\"*}
        [ -n "$_p" ] || continue
        case $_p in
          /*) printf '%s\n' "$(norm "$_p")" >> "$_list" ;;
          *) printf '%s\n' "$(norm "$_d/$_p")" >> "$_list" ;;
        esac ;;
    esac
  done < "$_path"
  while IFS= read -r _p; do
    [ -n "$_p" ] || continue
    flat "$_p"
  done < "$_list"
}

printf ';@MAIN %s\n' "$(norm "$MAIN")"
flat "$MAIN"
