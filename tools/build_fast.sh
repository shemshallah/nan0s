#!/bin/sh
# build_fast.sh - fast native product build (nasm0 text emitter).
#
# Same native nanpack/nansign and manifest path as build.sh; the guest uses
# the native nasm0 text emitter and its source-keyed cache instead of the
# self-hosted nhost proof.  build.sh now defaults to this path; the wrapper is
# kept for scripts that want it explicitly.
set -eu
cd "$(dirname "$0")/.."
NHOST_BUILD=0
export NHOST_BUILD
exec sh tools/build.sh
