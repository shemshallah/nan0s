# nnuma_import.awk - build the nnuma word table from an E820/SRAT/MADT dump.
# Input sections: E820, SRATMEM, SRATCPU, MADTAPIC (see nnuma_qemu_dump.txt).
# Output: a "map:" label and the 8-word header, 8-word ranges, 4-word CPUs
# and 4-word nodes, matching src/tests/nnuma_test.nas.
BEGIN { mode = ""; nr = 0; nmem = 0; ncu = 0; nmad = 0 }

$1 == "E820" { mode = "e"; next }
$1 == "SRATMEM" { mode = "m"; next }
$1 == "SRATCPU" { mode = "c"; next }
$1 == "MADTAPIC" { mode = "a"; next }
$1 ~ /^#/ || NF == 0 { next }

function hex(x,   i, c, v) {
  x = tolower(x); v = 0
  if (substr(x, 1, 2) == "0x") x = substr(x, 3)
  for (i = 1; i <= length(x); i++) {
    c = index("0123456789abcdef", substr(x, i, 1)) - 1
    v = v * 16 + c
  }
  return v
}
function kind(t) {
  if (t == 1) return 0
  if (t == 2) return 1
  if (t == 3) return 2
  if (t == 4) return 3
  if (t == 5) return 5
  return 4
}
function add64(lo, hi, alo, ahi,   t) {
  t = lo + alo
  hi = hi + ahi + int(t / 4294967296)
  lo = t % 4294967296
  return lo SUBSEP hi
}

mode == "e" {
  eblo[nr] = hex($2); ebhi[nr] = hex($1)
  ello[nr] = hex($4); elhi[nr] = hex($3)
  etype[nr] = hex($5); nr++
  next
}
mode == "m" {
  mblo[nmem] = hex($2); mbhi[nmem] = hex($1)
  mllo[nmem] = hex($4); mlhi[nmem] = hex($3)
  mnode[nmem] = hex($5); nmem++
  next
}
mode == "c" {
  capic[ncu] = hex($1); cnode[ncu] = hex($2); cflags[ncu] = hex($3); ncu++
  next
}
mode == "a" {
  mad[nmad++] = hex($1); next
}

END {
  # Node assignment: the fixture keeps each E820 entry inside one SRAT range.
  maxn = 0
  for (i = 0; i < nr; i++) {
    node = 0
    for (j = 0; j < nmem; j++) {
      if (ebhi[i] > mbhi[j] || (ebhi[i] == mbhi[j] && eblo[i] >= mblo[j])) {
        # candidate starts at or before this entry
      } else continue
      # end = base + len, 64-bit compare
      elo = eblo[i] + ello[i]; ehi = ebhi[i] + elhi[i] + int(elo / 4294967296)
      elo = elo % 4294967296
      mlo = mblo[j] + mllo[j]; mhi = mbhi[j] + mlhi[j] + int(mlo / 4294967296)
      mlo = mlo % 4294967296
      if (ehi < mhi || (ehi == mhi && elo <= mlo)) { node = mnode[j]; break }
    }
    enode[i] = node
    if (node > maxn) maxn = node
  }

  # CPU table: already ascending in the fixture; keep a stable insertion sort.
  for (i = 1; i < ncu; i++) {
    a = capic[i]; n = cnode[i]; f = cflags[i]; j = i - 1
    while (j >= 0 && capic[j] > a) {
      capic[j+1] = capic[j]; cnode[j+1] = cnode[j]; cflags[j+1] = cflags[j]; j--
    }
    capic[j+1] = a; cnode[j+1] = n; cflags[j+1] = f
  }

  # Derived node RAM totals and CPU counts; emit nodes in ascending id order.
  for (i = 0; i < nr; i++) if (etype[i] == 1) {
    n = enode[i]
    if (!(n in ram_lo)) { ram_lo[n] = 0; ram_hi[n] = 0 }
    split(add64(ram_lo[n], ram_hi[n], ello[i], elhi[i]), t, SUBSEP)
    ram_lo[n] = t[1]; ram_hi[n] = t[2]
  }
  for (i = 0; i < ncu; i++) ccnt[cnode[i]]++

  printf "map:\n"
  printf ".word 0x4E554D41, 1, %d, %d, %d, 0, 0, 0\n", nr, ncu, length(ram_lo)
  for (i = 0; i < nr; i++)
    printf ".word 0x%X,0x%X, 0x%X,0x%X, %d,%d, 0,0\n", eblo[i], ebhi[i], ello[i], elhi[i], kind(etype[i]), enode[i]
  for (i = 0; i < ncu; i++)
    printf ".word 0x%X,%d,%d,%d\n", capic[i], i, cnode[i], cflags[i]
  for (n = 0; n <= maxn; n++) if ((n in ram_lo) || (n in ccnt)) {
    if (!(n in ram_lo)) { ram_lo[n] = 0; ram_hi[n] = 0 }
    if (!(n in ccnt)) ccnt[n] = 0
    printf ".word %d,0x%X,0x%X,%d\n", n, ram_lo[n], ram_hi[n], ccnt[n]
  }
}
