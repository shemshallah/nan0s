#!/bin/sh
# tools/nmkfs.sh SRC.nas OUT.img  - one-time host seed: flatten SRC and write it into a NaNFS disk image for the host adapter --disk.
# The flatten/comment-strip/pack loop is NaN-native (nflat.nas + nmkfs.nas).
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
sh tools/nmkfs_nan.sh "$1" "$2"
