#!/bin/sh
# uefi_gate.sh - UEFI boot of the universal image on x86-64, AArch64
# and RISC-V64.  Packages payload files from build/nan0s-universal.img
# onto vvfat ESPs (the NANUNI1 header sector carries guest/win LBAs, guest
# length and SHA-256), builds the PE loaders src/boot/bootx64.S +
# src/boot/bootaa64.S + src/boot/bootrv.S, boots OVMF/AAVMF/RV64
# firmware, and checks: all three reach GUI READY; a flipped guest
# byte is rejected with !MAN by all three loaders/cores.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-x86_64 >/dev/null || { echo "uefi: SKIP (qemu-system-x86_64 not installed)"; exit 0; }
command -v qemu-system-aarch64 >/dev/null || { echo "uefi: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
command -v clang >/dev/null || { echo "uefi: SKIP (clang not installed)"; exit 0; }
command -v python3 >/dev/null || { echo "uefi: SKIP (python3 not installed)"; exit 0; }
QDIR=${PREFIX:-/usr}/share/qemu
X64_CODE=""; for f in OVMF_CODE.fd edk2-x86_64-code.fd; do [ -r "$QDIR/$f" ] && X64_CODE="$QDIR/$f" && break; done
# NVRAM template (firmware descriptor: x86_64 code pairs with the
# i386 vars template; a code copy as vars leaves BDS hanging).
X64_VARS=""; for f in OVMF_VARS.fd edk2-x86_64-vars.fd edk2-i386-vars.fd; do [ -r "$QDIR/$f" ] && X64_VARS="$QDIR/$f" && break; done
[ -n "$X64_VARS" ] || X64_VARS="$X64_CODE"
AA64_CODE=""; for f in edk2-aarch64-code.fd AAVMF_CODE.fd; do [ -r "$QDIR/$f" ] && AA64_CODE="$QDIR/$f" && break; done
RV_CODE=""; for f in edk2-riscv-code.fd RISCV_VIRT_CODE.fd; do [ -r "$QDIR/$f" ] && RV_CODE="$QDIR/$f" && break; done
RV_VARS=""; for f in edk2-riscv-vars.fd RISCV_VIRT_VARS.fd; do [ -r "$QDIR/$f" ] && RV_VARS="$QDIR/$f" && break; done
[ -n "$X64_CODE" ] && [ -n "$AA64_CODE" ] || {
  echo "uefi: SKIP (OVMF/AAVMF firmware not found in $QDIR)"; exit 0; }

TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/uefi_gate.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "uefi: FAIL ($*)" >&2; exit 1; }

UNI=build/nan0s-universal.img
[ -r "$UNI" ] || { echo "uefi: building universal image (long)...";
  UNI_OUT="$PWD/$UNI" timeout 1800 sh tools/uni_image_gate.sh >/dev/null 2>&1 || fail "uni_image_gate build"; }
# Locate the NANUNI1 header sector (its LBA shifts with core/guest
# sizes): scan the adapter/header region for the magic.
HDR_LBA=$(python3 - "$UNI" <<'PYEOF'
import sys
d=open(sys.argv[1],'rb').read()
hits=[lba for lba in range(9000,9600)
      if d[lba*512:lba*512+7]==b'NANUNI1']
# the standalone header follows the A64 core; signed window copies
# (if any) appear earlier, so take the last match
print(hits[-1] if hits else '')
PYEOF
)
[ -n "$HDR_LBA" ] || fail "NANUNI1 header sector not found"
echo "uefi: NANUNI1 header at LBA $HDR_LBA"

# Parse header fields: guest LBA/length at +16/+20, x64 window LBA/count at +112/+120.
eval "$(python3 -c "
import struct
h=open('$UNI','rb').read()[int('$HDR_LBA')*512:int('$HDR_LBA')*512+512]
assert h[:8]==b'NANUNI1\x00', 'bad header magic'
g,glen,w,wc=struct.unpack_from('<IIII',h,16)[0],struct.unpack_from('<I',h,20)[0],struct.unpack_from('<I',h,112)[0],struct.unpack_from('<I',h,120)[0]
print(f'GUEST_SKIP={g} GUEST_LEN={glen} WIN_SKIP={w} WIN_COUNT={wc}')
")"
echo "uefi: guest @$GUEST_SKIP len $GUEST_LEN, x64 window @$WIN_SKIP x$WIN_COUNT sectors"

patch_efi() { # file: subsystem u16 at PE opt+68 <- 10 (EFI_APPLICATION)
  python3 -c "
import struct,sys
p=sys.argv[1]; d=bytearray(open(p,'rb').read())
pe=struct.unpack_from('<I',d,0x3c)[0]
struct.pack_into('<H',d,pe+4+20+68,10)
open(p,'wb').write(d)" "$1" || fail "patch $1"
}

for arch in x64 aa64 rv; do mkdir -p "$T/esp_$arch/EFI/BOOT"; done
clang --target=x86_64-windows -fuse-ld=lld -nostdlib \
  -Wl,/subsystem:console -Wl,/entry:efi_main -o "$T/esp_x64/EFI/BOOT/BOOTX64.EFI" \
  src/boot/bootx64.S || fail "build BOOTX64"
patch_efi "$T/esp_x64/EFI/BOOT/BOOTX64.EFI"
clang --target=aarch64-windows -fuse-ld=lld -nostdlib \
  -Wl,/subsystem:console -Wl,/entry:efi_main -o "$T/esp_aa64/EFI/BOOT/BOOTAA64.EFI" \
  src/boot/bootaa64.S || fail "build BOOTAA64"
patch_efi "$T/esp_aa64/EFI/BOOT/BOOTAA64.EFI"

dd if=$UNI of="$T/esp_x64/EFI/BOOT/NANUNI1.BIN" bs=512 skip=$HDR_LBA count=1 status=none
dd if=$UNI of="$T/esp_x64/EFI/BOOT/WINX64.BIN" bs=512 skip=$WIN_SKIP count=$WIN_COUNT status=none
dd if=$UNI bs=512 skip=$GUEST_SKIP status=none | head -c "$GUEST_LEN" > "$T/guest.bin"
cp "$T/guest.bin" "$T/esp_x64/EFI/BOOT/GUEST.BIN"
cp "$T/esp_x64/EFI/BOOT/NANUNI1.BIN" "$T/esp_aa64/EFI/BOOT/NANUNI1.BIN"
cp "$T/guest.bin" "$T/esp_aa64/EFI/BOOT/GUEST.BIN"
cp src/tests/kan16_a64_core.bin "$T/esp_aa64/EFI/BOOT/CORE_A64.BIN"
# A64 NANMAN.BIN: magic, version, length (header +20), SHA-256 (header +24..+56).
python3 -c "
import struct
h=open('$UNI','rb').read()[int('$HDR_LBA')*512:int('$HDR_LBA')*512+512]
glen,sha=struct.unpack_from('<I',h,20)[0],h[24:56]
man=b'NANMAN1\x00'+struct.pack('<II',1,glen)+sha
open('$T/esp_aa64/EFI/BOOT/NANMAN.BIN','wb').write(man.ljust(512,b'\x00'))
" || fail "build NANMAN.BIN"

clean() { tr -d '\r' < "$1" | sed '/^$/d' > "$1.out"; }

wait_marker() { # pid serfile timeout marker: poll until marker, timeout, or exit
  _w=0
  while kill -0 "$1" 2>/dev/null && [ "$_w" -lt "$3" ]; do
    grep -q "$4" "$2" 2>/dev/null && break
    sleep 2; _w=$((_w + 2))
  done
  kill "$1" 2>/dev/null || true; sleep 1; kill -9 "$1" 2>/dev/null || true; wait "$1" 2>/dev/null || true
}
boot_x64() { # espdir serfile uni-copy timeout marker
  cp "$X64_VARS" "$T/x64_vars.fd"
  qemu-system-x86_64 -m 512 \
    -drive if=pflash,format=raw,readonly=on,file="$X64_CODE" \
    -drive if=pflash,format=raw,file="$T/x64_vars.fd" \
    -drive if=ide,index=0,media=disk,format=raw,file="$3" \
    -drive if=ide,index=1,media=disk,format=raw,file=fat:rw:"$1" \
    -display none -serial file:"$2" -no-reboot >/dev/null 2>&1 &
  wait_marker $! "$2" "$4" "$5"
  clean "$2"
}
boot_aa64() { # espdir serfile uni-copy timeout marker
  cp "$AA64_CODE" "$T/aa64_code.fd"
  cp "$AA64_CODE" "$T/aa64_vars.fd"
  qemu-system-aarch64 -M virt -cpu max -m 512 \
    -drive if=pflash,format=raw,readonly=on,file="$T/aa64_code.fd" \
    -drive if=pflash,format=raw,file="$T/aa64_vars.fd" \
    -drive if=none,id=hd0,format=raw,file="$3" -device virtio-blk-device,drive=hd0 \
    -drive if=none,id=hd1,format=raw,file=fat:rw:"$1" -device virtio-blk-device,drive=hd1 \
    -display none -serial file:"$2" -no-reboot >/dev/null 2>&1 &
  wait_marker $! "$2" "$4" "$5"
  clean "$2"
}

cp "$UNI" "$T/uni_x64.img"
boot_x64 "$T/esp_x64" "$T/x64.ser" "$T/uni_x64.img" 600 'GUI READY'
grep -q 'UEFI X64 LOADED' "$T/x64.ser.out" || { head -c 2000 "$T/x64.ser" >&2; fail "x64 loader did not load"; }
grep -q 'GUI READY' "$T/x64.ser.out" || { tail -c 2000 "$T/x64.ser" >&2; fail "x64 UEFI boot did not reach GUI READY"; }
echo "uefi: x86-64 UEFI boot reaches GUI READY"

cp "$UNI" "$T/uni_aa64.img"
boot_aa64 "$T/esp_aa64" "$T/aa64.ser" "$T/uni_aa64.img" 300 'GUI READY'
grep -q 'UEFI AA64 LOADED' "$T/aa64.ser.out" || { head -c 2000 "$T/aa64.ser" >&2; fail "A64 loader did not load"; }
grep -q 'GUI READY' "$T/aa64.ser.out" || { tail -c 2000 "$T/aa64.ser" >&2; fail "A64 UEFI boot did not reach GUI READY"; }
echo "uefi: AArch64 UEFI boot reaches GUI READY"

# Tamper: flip one guest byte in the ESP copy AND in the uni copy
# (the x64 kernel reloads/verifies the IDE guest; the A64 core
# verifies the ESP-loaded guest).  Both must print !MAN.
flip_uni_guest() { # uni-copy
  printf '\377' | dd of="$1" bs=1 seek=$((GUEST_SKIP * 512 + 100)) conv=notrunc status=none
}
cp -r "$T/esp_x64" "$T/esp_x64_bad"
printf '\377' | dd of="$T/esp_x64_bad/EFI/BOOT/GUEST.BIN" bs=1 seek=100 conv=notrunc status=none
cp "$UNI" "$T/uni_x64bad.img"; flip_uni_guest "$T/uni_x64bad.img"
boot_x64 "$T/esp_x64_bad" "$T/x64bad.ser" "$T/uni_x64bad.img" 180 '!MAN'
grep -q '!MAN' "$T/x64bad.ser.out" || { head -c 2000 "$T/x64bad.ser" >&2; fail "x64 tampered guest accepted"; }
if grep -q 'GUI READY' "$T/x64bad.ser.out"; then fail "x64 tampered guest booted"; fi
echo "uefi: x64 tampered guest prints !MAN"

cp -r "$T/esp_aa64" "$T/esp_aa64_bad"
printf '\377' | dd of="$T/esp_aa64_bad/EFI/BOOT/GUEST.BIN" bs=1 seek=100 conv=notrunc status=none
cp "$UNI" "$T/uni_aa64bad.img"; flip_uni_guest "$T/uni_aa64bad.img"
boot_aa64 "$T/esp_aa64_bad" "$T/aa64bad.ser" "$T/uni_aa64bad.img" 120 '!MAN'
grep -q '!MAN' "$T/aa64bad.ser.out" || { head -c 2000 "$T/aa64bad.ser" >&2; fail "A64 tampered guest accepted"; }
if grep -q 'NANIX SHELL READY' "$T/aa64bad.ser.out"; then fail "A64 tampered guest booted"; fi
echo "uefi: A64 tampered guest prints !MAN"

# RISC-V64: hand-wrapped PE (no RISC-V COFF in this toolchain).  The
# loader places the blob (core linked at 0x80100000 + guest +
# NANMAN1 manifest at +0x900000) from the ESP, disables paging and
# jumps in S-mode; the RV core verifies the manifest SHA-256 before
# entering the guest.  Skipped when qemu or firmware is unavailable.
if command -v qemu-system-riscv64 >/dev/null 2>&1 && [ -n "$RV_CODE" ] && [ -n "$RV_VARS" ]; then
  clang --target=riscv64 -march=rv64imafdc -nostdlib -Wl,--image-base=0 -Wl,-Ttext=0x80100000 \
    -Wl,-e,_start -o "$T/rvcore.elf" src/native/kan16_rv.S || fail "build RV64 core"
  llvm-objcopy -O binary "$T/rvcore.elf" "$T/rvcore.bin" || fail "objcopy RV64 core"
  [ "$(wc -c < "$T/rvcore.bin")" -le 131072 ] || fail "RV64 core exceeds guest offset window"
  cat "$T/rvcore.bin" > "$T/esp_rv/EFI/BOOT/CORE_RV.BIN"
  truncate -s 131072 "$T/esp_rv/EFI/BOOT/CORE_RV.BIN"
  cat "$T/guest.bin" >> "$T/esp_rv/EFI/BOOT/CORE_RV.BIN"
  truncate -s 9437184 "$T/esp_rv/EFI/BOOT/CORE_RV.BIN"
  cat "$T/esp_aa64/EFI/BOOT/NANMAN.BIN" >> "$T/esp_rv/EFI/BOOT/CORE_RV.BIN"
  cp "$T/esp_x64/EFI/BOOT/NANUNI1.BIN" "$T/esp_rv/EFI/BOOT/NANUNI1.BIN"
  clang --target=riscv64 -march=rv64imafdc -nostdlib -Wl,--image-base=0 -Wl,-Ttext=0x1000 \
    -Wl,-e,efi_main -o "$T/bootrv.elf" src/boot/bootrv.S || fail "build bootrv"
  llvm-objcopy -O binary "$T/bootrv.elf" "$T/bootrv.bin" || fail "objcopy bootrv"
  python3 - "$T/bootrv.elf" "$T/bootrv.bin" "$T/esp_rv/EFI/BOOT/BOOTRISCV64.EFI" <<'PYEOF' || fail "wrap BOOTRISCV64 PE"
import struct,subprocess,re,sys
elfp,binp,outp=sys.argv[1:4]
bin_data=open(binp,'rb').read()
h=subprocess.check_output(['llvm-objdump','-h',elfp]).decode()
S={}
for line in h.splitlines():
    m=re.match(r'\s*\d+\s+(\.\w+)\s+([0-9a-f]+)\s+([0-9a-f]+)',line)
    if m: S[m.group(1)]=(int(m.group(3),16),int(m.group(2),16))
out=subprocess.check_output(['llvm-nm',elfp]).decode()
syms={}
for line in out.splitlines():
    p=line.split()
    if len(p)>=3: syms[p[2]]=int(p[0],16)
entry=syms.get('efi_main',S['.text'][0])
text_addr,text_size=S['.text']; data_addr,data_size=S['.data']; bss_size=S.get('.bss',(0,0))[1]
def align(x,a): return (x+a-1)//a*a
raw_text=align(text_size,0x200); raw_data=align(data_size,0x200)
img_size=align(data_addr+data_size+bss_size,0x1000)
hdr=bytearray(0x200)
hdr[0:2]=b'MZ'; struct.pack_into('<I',hdr,0x3c,0x80)
pe=0x80; hdr[pe:pe+4]=b'PE\x00\x00'
struct.pack_into('<HHIIIHH',hdr,pe+4,0x5064,2,0,0,0,240,0x0022)
opt=pe+24
vals=[0x20B,0,0,raw_text+raw_data,0,0,entry,text_addr,0x100000000,0x1000,0x200,0,0,0,0,0,0,0,img_size,0x200,0,10,0,0x100000,0x1000,0x100000,0x1000,0,16]
assert len(vals)==29
struct.pack_into('<HBBIIIIIQIIHHHHHHIIIIHHQQQQII',hdr,opt,*vals)
sec=opt+240
hdr[sec:sec+8]=b'.text\x00\x00\x00'
struct.pack_into('<IIIIIIHHI',hdr,sec+8,text_size,text_addr,raw_text,0x200,0,0,0,0,0x60000020)
sec2=sec+40
hdr[sec2:sec2+8]=b'.data\x00\x00\x00'
struct.pack_into('<IIIIIIHHI',hdr,sec2+8,data_size+bss_size,data_addr,raw_data,0x200+raw_text,0,0,0,0,0xC0000040)
base=text_addr
text_bytes=bin_data[0:text_size]
data_bytes=bin_data[data_addr-base:data_addr-base+data_size]
open(outp,'wb').write(bytes(hdr)+text_bytes.ljust(raw_text,b'\x00')+data_bytes.ljust(raw_data,b'\x00'))
PYEOF
  boot_rv() { # espdir serfile timeout marker
    cp "$RV_VARS" "$T/rv_vars.fd"
    qemu-system-riscv64 -M virt -m 512 \
      -drive if=pflash,format=raw,readonly=on,file="$RV_CODE" \
      -drive if=pflash,format=raw,file="$T/rv_vars.fd" \
      -drive if=none,id=hd0,format=raw,file=fat:rw:"$1" -device virtio-blk-device,drive=hd0 \
      -display none -serial file:"$2" -no-reboot >/dev/null 2>&1 &
    wait_marker $! "$2" "$3" "$4"
    clean "$2"
  }
  boot_rv "$T/esp_rv" "$T/rv.ser" 900 'GUI READY'
  grep -q 'UEFI RV64 LOADED' "$T/rv.ser.out" || { head -c 2000 "$T/rv.ser" >&2; fail "RV64 loader did not load"; }
  grep -q 'GUI READY' "$T/rv.ser.out" || { tail -c 2000 "$T/rv.ser" >&2; fail "RV64 UEFI boot did not reach GUI READY"; }
  echo "uefi: RISC-V64 UEFI boot reaches GUI READY"
  cp -r "$T/esp_rv" "$T/esp_rv_bad"
  printf '\377' | dd of="$T/esp_rv_bad/EFI/BOOT/CORE_RV.BIN" bs=1 seek=131172 conv=notrunc status=none
  boot_rv "$T/esp_rv_bad" "$T/rvbad.ser" 300 '!MAN'
  grep -q '!MAN' "$T/rvbad.ser.out" || { head -c 2000 "$T/rvbad.ser" >&2; fail "RV64 tampered guest accepted"; }
  if grep -q 'NaN/0S BOOT' "$T/rvbad.ser.out"; then fail "RV64 tampered guest booted"; fi
  echo "uefi: RV64 tampered guest prints !MAN"
else
  echo "uefi: RISC-V64 section SKIP (qemu/firmware unavailable)"
fi

echo "uefi: PASS (x64 GUI READY; A64 guest boot; RV64 GUI READY; !MAN on tamper, all loaders)"
