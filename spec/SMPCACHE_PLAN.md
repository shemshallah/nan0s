# smpblock per-core block cache plan

Status: implemented and gated.  Master item: "Extend the real-AP block runtime
to a per-core immutable block cache and shared (guest pc -> code) table; gate
CPU1 dispatching a second block without copying code."

## Shared code and table

Two NaN-emitted blocks are translated by the existing `x64_block` backend:

```
PC 0: ADDI r1,r1,1; ST r1,r2,0; ST r1,r3,0; HALT   159 bytes
PC 1: ADDI r1,r1,2; ST r1,r2,0; ST r1,r3,0; HALT   159 bytes
```

The native kernel copies each block once to a shared identity-mapped code
arena:

```
0x51000 block 0
0x51100 block 1
0x52000 shared table: entry[pc] = {code, size}
```

## Per-core cache

Each CPU's private 0x50000 page holds only cache metadata and NaN state:

```
+0x004 r1  +0x008 r2  +0x00C r3
+0x400 FLAGM  +0x404 guest mask
+0x408 shared table pointer
+0x40C cached PC  +0x410 cached code
+0x414 hit count  +0x418 miss count
```

`block_dispatch(pc)`:

1. if the private cached PC equals `pc`, increment hits and call the cached
   code address;
2. otherwise read the shared table, fill the private PC/code, increment
   misses, and call the table's code address.

The code bytes are never copied into the private page; only the address is
cached.

## Gate

`tools/qgate64smpcache.sh`:

- translates the two blocks and checks the `ADDI` prefixes, the r2/r3/r1
  loads, the HALT tail, one RET per block, and a 256-byte size cap;
- embeds both blocks once, builds the shared table in `init_guest`;
- boots QEMU with two real CPUs and per-core CR3 roots;
- CPU0 dispatches PC0 twice, CPU1 dispatches PC1 twice;
- the BSP switches to each root and reads r1, hits, misses, and the shared
  guest words; it also checks 64 bytes at 0x50800 in each private page are
  zero, proving no code copy.

Expected transcript:

```
NAN0S BLOCK SMP CACHE x86_64
BLOCK SMP CACHE cpus=2
BLOCK CACHE core0 pc=0 r1=0x12 slot=0x12 done=0x12 hit=1 miss=1 priv=0
BLOCK CACHE core1 pc=1 r1=0x24 slot=0x24 done=0x24 hit=1 miss=1 priv=0
BLOCK SMP CACHE PASS
```

`qgate64smpblock` remains the single-block F1 gate and stays green.
