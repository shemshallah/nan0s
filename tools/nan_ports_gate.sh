#!/bin/sh
# nan_ports_gate.sh - run every checked-in NaN tool port gate.
# Each gate runs a committed .nan artifact with nan_cli and needs no host
# data transformation; this wrapper only sequences them.
set -eu
cd "$(dirname "$0")/.."
for g in \
  nawk_gate nawk_manifest_gate nawk_selfhost_gate \
  nawk_manifest_selfhost_gate nawk_execself_gate nasm0_selfhost_gate nasm0_cli_nan_gate nasm0_nan_gate nasm0_check_gate npg1_img_gate nfd_dup_gate dd_nan_gate nanbin_dd_gate rootfs_seed_nan_gate ata_high_lba_gate \
  nflat_gate nmkfs_gate nbundle_gate mkimg_gate mkimg_cli_nan_gate \
  mkprog_nan_gate nanrun_nan_gate nanrun_file_nan_gate acpi_nan_gate nnuma_nan_import_gate \
  sha256_nan_gate ots_nan_gate ots_cli_nan_gate hex_nan_gate manifest_nan_gate manifest_cli_nan_gate a64asm_gate
do
  sh "tools/$g.sh"
done
echo "nan_ports: PASS (all NaN tool gates)"
