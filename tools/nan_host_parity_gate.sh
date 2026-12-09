#!/bin/sh
# nan_host_parity_gate.sh - host-tool replacements vs their old host oracles.
#
# Every product-path loop runs in NaN or POSIX sh; the retired gawk/dd/xxd
# implementations are used here only to prove byte equality.
set -eu
cd "$(dirname "$0")/.."
for g in \
  nmkfs_nan_gate rootfs_seed_nan_gate mkbase_nan_gate ots_sign_nan_gate \
  nhost_bundle_sh_gate manifest_verify_nan_gate nanbin_dd_gate host_tool_absence_gate
do
  sh "tools/$g.sh"
done
echo "nan_host_parity: PASS (native outputs match the retired host oracles)"
