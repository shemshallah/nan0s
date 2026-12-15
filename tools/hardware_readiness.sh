#!/bin/sh
# hardware_readiness.sh - CPU/memory production-readiness probe.
#
# Prints a capability manifest for the current machine and compares it with
# the frontier appliance requirements in spec/READINESS_GAPS.md.  This is a
# truthfulness gate: a prototype host is expected to report NOT READY.
#
#   sh tools/hardware_readiness.sh           # report, exit 0
#   sh tools/hardware_readiness.sh --require # exit 1 unless all checks pass
#
# No host capability is inferred from QEMU; the values are the real host's.
set -u
cd "$(dirname "$0")/.."
export LC_ALL=C

REQUIRE=0
[ "${1:-}" = "--require" ] && REQUIRE=1

arch=$(uname -m 2>/dev/null || echo unknown)
cores=$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 0)
cores=${cores:-0}
mem_kb=$(awk '/^MemTotal:/ {print $2; exit}' /proc/meminfo 2>/dev/null || echo 0)
mem_mib=$((mem_kb / 1024))
mem_gib=$(awk -v k="$mem_kb" 'BEGIN {printf "%.1f", k/1048576}')

flags=""
[ -r /proc/cpuinfo ] && flags=$(awk -F: '/^flags|^Features/ {print $2; exit}' /proc/cpuinfo)
has() { printf '%s\n' "$flags" | tr ' ' '\n' | grep -qx "$1"; }
la57=0; avx2=0; avx512=0; amx=0
has la57 && la57=1
has avx2 && avx2=1
has avx512f && avx512=1
has amx_tile && amx=1

numa=1
if [ -r /sys/devices/system/node/online ]; then
  numa=$(awk -F- '{print $NF+1}' /sys/devices/system/node/online 2>/dev/null || echo 1)
fi
iommu=no
[ -d /sys/class/iommu ] && [ "$(ls -A /sys/class/iommu 2>/dev/null)" ] && iommu=yes
huge1g=$(awk '/^HugePages_Total:/ {print $2; exit}' /proc/meminfo 2>/dev/null || echo 0)
huge1g=${huge1g:-0}
qemu=no
command -v qemu-system-x86_64 >/dev/null 2>&1 && qemu=yes

pass=0; fail=0
row() {
  name=$1; want=$2; got=$3; ok=$4
  if [ "$ok" = 1 ]; then
    printf '%-22s %-24s %-26s PASS\n' "$name" "$want" "$got"; pass=$((pass+1))
  else
    printf '%-22s %-24s %-26s FAIL\n' "$name" "$want" "$got"; fail=$((fail+1))
  fi
}

echo "NAN0S HARDWARE READINESS"
echo "arch=$arch cores=$cores ram=${mem_gib}GiB numa=$numa iommu=$iommu qemu=$qemu"
echo
printf '%-22s %-24s %-26s %s\n' "check" "required" "actual" "status"
row "x86-64 host" "x86_64" "$arch" "$([ "$arch" = x86_64 ] && echo 1 || echo 0)"
row "CPU cores" ">= 64 (production)" "$cores" "$([ "$cores" -ge 64 ] && echo 1 || echo 0)"
row "RAM" ">= 1024 GiB (7B-405B)" "$mem_mib MiB" "$([ "$mem_mib" -ge 1048576 ] && echo 1 || echo 0)"
row "5-level paging (LA57)" "yes" "$([ "$la57" = 1 ] && echo yes || echo no/unknown)" "$la57"
row "AVX2" "yes" "$([ "$avx2" = 1 ] && echo yes || echo no/unknown)" "$avx2"
row "AVX-512F" "yes" "$([ "$avx512" = 1 ] && echo yes || echo no/unknown)" "$avx512"
row "AMX tile" "yes" "$([ "$amx" = 1 ] && echo yes || echo no/unknown)" "$amx"
row "NUMA nodes" ">= 2" "$numa" "$([ "$numa" -ge 2 ] && echo 1 || echo 0)"
row "IOMMU" "yes" "$iommu" "$([ "$iommu" = yes ] && echo 1 || echo 0)"
row "1 GiB hugepages" "> 0" "$huge1g" "$([ "$huge1g" -gt 0 ] && echo 1 || echo 0)"

echo
if [ "$fail" -eq 0 ]; then
  echo "OVERALL: FRONTIER-READY (all hardware checks pass)"
  exit 0
fi
echo "OVERALL: NOT READY ($fail checks fail; prototype/QEMU evidence only)"
[ "$REQUIRE" = 1 ] && exit 1
exit 0
