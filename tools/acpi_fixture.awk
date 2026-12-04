# acpi_fixture.awk - emit a raw ACPI/E820 fixture as NaN words.
#
# Reads the decoded QEMU/SeaBIOS dump (src/tests/nnuma_qemu_dump.txt) and
# writes src/tests/acpi_fixture.nas: E820 words followed by a byte-exact
# RSDP v2 + RSDP v0 + bad-RSDP, RSDT, XSDT, SRAT and MADT.  Checksums and
# table lengths are computed here, so the fixture is real ACPI byte layout,
# not a second copy of the decoded words.
#
# Tables live at word 0x4000, i.e. byte 0x10000.  XSDT/RSDT entries store
# true byte addresses (word << 2) because LDB addresses guest bytes directly.

BEGIN { mode = ""; ne = 0; nm = 0; nc = 0; na = 0; BASE_WORD = 16384; BASE_BYTE = 65536 }
$1 == "E820" { mode = "e"; next }
$1 == "SRATMEM" { mode = "m"; next }
$1 == "SRATCPU" { mode = "c"; next }
$1 == "MADTAPIC" { mode = "a"; next }
$1 ~ /^#/ || NF == 0 { next }

function hexv(s,   i, c, v) {
  v = 0
  s = tolower(s)
  if (substr(s, 1, 2) == "0x") s = substr(s, 3)
  for (i = 1; i <= length(s); i++) {
    c = index("0123456789abcdef", substr(s, i, 1)) - 1
    if (c < 0) { print "bad hex: " s > "/dev/stderr"; exit 1 }
    v = v * 16 + c
  }
  return v
}
function align16(x) { return int((x + 15) / 16) * 16 }
function put8(off, b) { B[off] = b % 256 }
function put32(off, v,   i) {
  for (i = 0; i < 4; i++) { B[off + i] = v % 256; v = int(v / 256) }
}
function put64(off, lo, hi) { put32(off, lo); put32(off + 4, hi) }
function sum(off, len,   i, s) {
  s = 0
  for (i = 0; i < len; i++) s += B[off + i]
  return s % 256
}
function hex8(v,   i, d, s) {
  s = ""
  for (i = 0; i < 8; i++) { d = v % 16; s = substr("0123456789ABCDEF", d + 1, 1) s; v = int(v / 16) }
  return s
}
function setcs(off, len,   v) {
  B[off + 9] = 0
  v = sum(off, len)
  B[off + 9] = (256 - v % 256) % 256
}
function hdr(off, len, s0, s1, s2, s3, rev,   k) {
  put8(off, s0); put8(off + 1, s1); put8(off + 2, s2); put8(off + 3, s3)
  put32(off + 4, len)
  put8(off + 8, rev)
  put8(off + 9, 0)
  for (k = 0; k < 6; k++) put8(off + 10 + k, 32)
  for (k = 0; k < 8; k++) put8(off + 16 + k, 48 + k)
  put32(off + 24, 1)
  put8(off + 28, 78); put8(off + 29, 65); put8(off + 30, 78); put8(off + 31, 48)
  put32(off + 32, 1)
  put8(off + 9, (256 - sum(off, len) % 256) % 256)
}
function mk_rsdp(off, rev, rsdtp, xsdtp) {
  put8(off + 0, 82); put8(off + 1, 83); put8(off + 2, 68); put8(off + 3, 32)
  put8(off + 4, 80); put8(off + 5, 84); put8(off + 6, 82); put8(off + 7, 32)
  put8(off + 8, 0)
  put8(off + 9, 78); put8(off + 10, 65); put8(off + 11, 78)
  put8(off + 12, 48); put8(off + 13, 83); put8(off + 14, 32)
  put8(off + 15, rev)
  put32(off + 16, rsdtp)
  if (rev >= 2) {
    put32(off + 20, 36)
    put64(off + 24, xsdtp, 0)
    put8(off + 32, 0); put8(off + 33, 0); put8(off + 34, 0); put8(off + 35, 0)
    put8(off + 8, (256 - sum(off, 20) % 256) % 256)
    put8(off + 32, (256 - sum(off, 36) % 256) % 256)
  } else {
    put8(off + 8, (256 - sum(off, 20) % 256) % 256)
  }
}

mode == "e" {
  ehi[ne] = hexv($1); elo[ne] = hexv($2)
  lhi[ne] = hexv($3); llo[ne] = hexv($4)
  etype[ne] = hexv($5); ne++
  next
}
mode == "m" {
  mhi[nm] = hexv($1); mlo[nm] = hexv($2)
  mlhi[nm] = hexv($3); mllo[nm] = hexv($4)
  mnode[nm] = hexv($5); mflags[nm] = hexv($6); nm++
  next
}
mode == "c" {
  capic[nc] = hexv($1); cnode[nc] = hexv($2); cflags[nc] = hexv($3); nc++
  next
}
mode == "a" { apic[na++] = hexv($1); next }

END {
  if (ne == 0 || nm == 0 || nc == 0 || na == 0) {
    print "acpi_fixture: missing dump section" > "/dev/stderr"; exit 1
  }
  n1 = 0; n2 = 0; a0 = 0; a9 = 0
  for (i = 0; i < nc; i++) { if (capic[i] <= 255) n1++; else n2++ }
  for (i = 0; i < na; i++) { if (apic[i] <= 255) a0++; else a9++ }

  # layout, byte offsets relative to BASE_BYTE
  rsdp2 = align16(4 + 24 * ne)
  rsdp0 = align16(rsdp2 + 36)
  rsdpbad = align16(rsdp0 + 20)
  rsdt = align16(rsdpbad + 20)
  xsdt = align16(rsdt + 36 + 8)
  srat = align16(xsdt + 36 + 16)
  madt = align16(srat + 36 + 40 * nm + 16 * n1 + 24 * n2)
  total = madt + 44 + 8 * a0 + 16 * a9

  # E820 words
  put32(0, ne)
  for (i = 0; i < ne; i++) {
    put32(4 + 24 * i, elo[i]); put32(8 + 24 * i, ehi[i])
    put32(12 + 24 * i, llo[i]); put32(16 + 24 * i, lhi[i])
    put32(20 + 24 * i, etype[i]); put32(24 + 24 * i, 0)
  }

  # RSDT (32-bit entries) and XSDT (64-bit entries)
  hdr(rsdt, 36 + 8, 82, 83, 68, 84, 1)
  put32(rsdt + 36, BASE_BYTE + srat)
  put32(rsdt + 40, BASE_BYTE + madt)
  setcs(rsdt, 44)
  hdr(xsdt, 36 + 16, 88, 83, 68, 84, 1)
  put64(xsdt + 36, BASE_BYTE + srat, 0)
  put64(xsdt + 44, BASE_BYTE + madt, 0)
  setcs(xsdt, 52)

  # SRAT
  slen = 36 + 40 * nm + 16 * n1 + 24 * n2
  hdr(srat, slen, 83, 82, 65, 84, 1)
  p = srat + 36
  for (i = 0; i < nm; i++) {
    put8(p, 0); put8(p + 1, 40); put32(p + 2, 0)
    put32(p + 4, mnode[i])
    put32(p + 8, mlo[i]); put32(p + 12, mhi[i])
    put32(p + 16, mllo[i]); put32(p + 20, mlhi[i])
    put32(p + 24, 0); put32(p + 28, mflags[i])
    put32(p + 32, 0); put32(p + 36, 0)
    p += 40
  }
  for (i = 0; i < nc; i++) {
    if (capic[i] <= 255) {
      put8(p, 1); put8(p + 1, 16)
      put8(p + 2, cnode[i] % 256); put8(p + 3, capic[i] % 256)
      put32(p + 4, cflags[i])
      put8(p + 8, 0)
      put8(p + 9, int(cnode[i] / 256) % 256)
      put8(p + 10, int(cnode[i] / 65536) % 256)
      put8(p + 11, int(cnode[i] / 16777216) % 256)
      put32(p + 12, 0)
      p += 16
    } else {
      put8(p, 2); put8(p + 1, 24); put8(p + 2, 0); put8(p + 3, 0)
      put32(p + 4, cnode[i]); put32(p + 8, capic[i]); put32(p + 12, cflags[i])
      put32(p + 16, 0); put32(p + 20, 0)
      p += 24
    }
  }
  setcs(srat, slen)

  # MADT
  mlen = 44 + 8 * a0 + 16 * a9
  hdr(madt, mlen, 77, 65, 68, 84, 3)
  put32(madt + 36, 0xFEE00000)
  put32(madt + 40, 1)
  p = madt + 44
  for (i = 0; i < na; i++) {
    if (apic[i] <= 255) {
      put8(p, 0); put8(p + 1, 8); put8(p + 2, i % 256); put8(p + 3, apic[i] % 256)
      put32(p + 4, 1)
      p += 8
    } else {
      put8(p, 9); put8(p + 1, 16); put8(p + 2, 0); put8(p + 3, 0)
      put32(p + 4, apic[i]); put32(p + 8, 1); put32(p + 12, i)
      p += 16
    }
  }
  setcs(madt, mlen)

  # RSDPs: v2 with both roots, v0 with RSDT only, and a bad-checksum v0
  mk_rsdp(rsdp2, 2, BASE_BYTE + rsdt, BASE_BYTE + xsdt)
  mk_rsdp(rsdp0, 0, BASE_BYTE + rsdt, 0)
  for (i = 0; i < 20; i++) B[rsdpbad + i] = B[rsdp0 + i]
  B[rsdpbad + 8] = (B[rsdpbad + 8] + 1) % 256

  lbl[0] = "acpi_e820"
  lbl[rsdp2] = "acpi_rsdp"
  lbl[rsdp0] = "acpi_rsdp_v0"
  lbl[rsdpbad] = "acpi_rsdp_bad"
  lbl[rsdt] = "acpi_rsdt"
  lbl[xsdt] = "acpi_xsdt"
  lbl[srat] = "acpi_srat"
  lbl[madt] = "acpi_madt"

  print "; acpi_fixture.nas - generated by tools/acpi_fixture.awk from"
  print "; src/tests/nnuma_qemu_dump.txt.  Do not edit by hand."
  printf ".org %d\n", BASE_WORD
  for (i = 0; i * 4 < total; i++) {
    off = i * 4
    if (off in lbl) printf "%s:\n", lbl[off]
    printf ".word 0x%s\n", hex8(B[off] + 256 * B[off + 1] + 65536 * B[off + 2] + 16777216 * B[off + 3])
  }
}
