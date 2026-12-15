#!/bin/sh
# SCAFFOLD build: base image (nasm0 proofs), generated Baby data, then the unified image. See tools/mkall.sh for the image rule (max 2 images in build/).
set -e
cd "$(dirname "$0")/.."
# Product guest sources are raw NaN16: .nas/.nan (and the native x86 boot
# trampoline .xa).  C, .s/.S assembly or objects in these trees would mean a
# host artifact leaked into the system; refuse to build.
for d in src/nan src/nix src/lib src/gui src/trust src/boot; do
  bad=$(find "$d" -type f \( -name '*.c' -o -name '*.s' -o -name '*.S' -o -name '*.o' \) -print -quit)
  if [ -n "$bad" ]; then
    echo "build: non-NaN source in $d: $bad" >&2
    exit 1
  fi
done
sh tools/mkbase.sh
sh tools/rootfs_seed.sh
# The product guest is the flat scheduler image: GUI desktop at 0x2000,
# kernel/scheduler at 0x10000 and the NANIX shell at 0x80000.  It is packed
# without a cart TOC so the desktop code at word 22000 is not overwritten.
#
# Default producer: the native nasm0 text emitter with its source-keyed cache
# (~3.3 s warm, ~60 s cold on this host).  NHOST_BUILD=1 selects the self-hosted
# nhost proof path (cold ~30 min raw; the source-keyed guest cache skips it
# after one successful emit).  It must produce the same guest, and
# nhost_product_gate pins that equality.
# NAN0S_IMG redirects the output image for hermetic speed/build gates.
NHOST_BUILD=${NHOST_BUILD:-0}
IMG=${NAN0S_IMG:-build/nan0s.img}
NHOST_EMIT=${NHOST_EMIT:-native}
KEY=$(sh tools/nhost_guest_key.sh)
GCACHE=build/nhost/nixsched.nan
if [ -s "$GCACHE" ] && [ "$(cat "$GCACHE.key" 2>/dev/null)" = "$KEY" ]; then
  cp "$GCACHE" src/nan/nixsched.nan
else
  mkdir -p build/nhost
  if [ "$NHOST_BUILD" = 1 ]; then
    case $NHOST_EMIT in
      native) NHOST_NATIVE=1 sh tools/nhost_emit_guest.sh src/gui/gui_sched_boot.nas "$GCACHE.tmp" ;;
      oracle) sh tools/nhost_emit_guest.sh src/gui/gui_sched_boot.nas "$GCACHE.tmp" ;;
      *) echo "build: unknown NHOST_EMIT=$NHOST_EMIT (native|oracle)" >&2; exit 2 ;;
    esac
  else
    sh tools/nasm0_nan.sh -v CMD=emit src/gui/gui_sched_boot.nas > "$GCACHE.tmp"
  fi
  mv "$GCACHE.tmp" "$GCACHE"
  printf '%s
' "$KEY" > "$GCACHE.key"
  cp "$GCACHE" src/nan/nixsched.nan
fi
# Keep the Trusting Trust cart as a source artifact for the later conversion.
sh tools/nasm0_nan.sh -v CMD=emit src/trust/trust_cart.nas > src/nan/trust_cart.nan
# Product body: the raw-NaN packer (G2/H4).  NANPACK_BUILD=0 selects the
# host packer for development only; the shipped image uses the native core.
if [ "${NANPACK_BUILD:-1}" = 1 ]; then
  sh tools/nanpack_build.sh "$IMG" src/nan/nixsched.nan
  SEEDFILE=${OTS_MASTER:-build/ots/master.hex}
  [ -f "$SEEDFILE" ] || SEEDFILE=tools/ots_dev_seed.hex
  SKEY=$( { sha256sum "$IMG" "$SEEDFILE" src/tools/nansign.img src/tools/nansign.nan 2>/dev/null |
             sed 's/ .*//'; } | sha256sum | { read h _; printf '%s\n' "$h"; } )
  SCACHE=build/nhost/nan0s.signed
  if [ -f "$SCACHE" ] && [ "$(cat "$SCACHE.key" 2>/dev/null)" = "$SKEY" ]; then
    cp "$SCACHE" "$IMG"
  else
    sh tools/nansign_build.sh "$IMG"
    cp "$IMG" "$SCACHE"
    printf '%s\n' "$SKEY" > "$SCACHE.key"
  fi
  ls build/*.img | wc -l | sed 's/^/images in build\/: /'
else
  NAN0S_IMG="$IMG" sh tools/mkall.sh
fi
# default NaNFS volume (raw ATA volume; guest reads it over ATA PIO LBA28 with nanfs_read):
# third kind of disk, NOT one of the two bootable images in the image rule
sh tools/nmkfs.sh src/tests/nfix_test.nas build/disk.nanfs
[ -d aarch64/android/app/src/main/assets ] && cp build/disk.nanfs aarch64/android/app/src/main/assets/disk.nanfs
# One storage geometry for every architecture image: the NPAF snapshot lives
# at LBA 16384 and needs a 16 MiB backing file.  Grow the image after signing;
# padding is outside the signed boot/kernel/guest body.
ISZ=${NAN0S_IMAGE_SIZE:-16777216}
if [ "$ISZ" -gt 0 ] && [ "$(wc -c < "$IMG")" -lt "$ISZ" ]; then
  truncate -s "$ISZ" "$IMG"
fi
# published live demo (docs/ is the GitHub Pages site): keep nan0s.img beside index.html
# the APK ships the same image (assets/ held a stale copy until r29m)
if [ "$IMG" = build/nan0s.img ] && [ -d aarch64/android/app/src/main/assets ]; then
  cp build/nan0s.img aarch64/android/app/src/main/assets/nan0s.img
fi
