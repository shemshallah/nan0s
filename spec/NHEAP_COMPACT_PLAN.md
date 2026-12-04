# nheap counters and compaction plan

Status: implemented and gated.  Master item: "Add per-node 64-bit
free/high-water counters and 4K->2M->1G compaction/coalescing over nheap,
gated by fragmentation and no-cross-node allocation checks."

## Counters

The nheap context's reserved word `+7` now points at an optional counters
block (`nheap_counters`).  The block is `6 * nodes` words:

```
per node: +0 free_lo +1 free_hi
          +2 used_lo +3 used_hi
          +4 high_lo +5 high_hi     (high-water = peak used bytes)
```

`nheap_init` leaves `+7 = 0`; the allocator is unchanged when counters are
disabled.  `nheap_add` adds the extent bytes to free, `nheap_alloc` moves the
allocated bytes from free to used, and `nheap_free` moves them back.  All
three raise high-water to `max(high, used)`.  `nheap_counter_get(ctx,node,out)`
returns the six words; it fails when counters are disabled.

Updates use `n64_add/sub/cmp` on 64-bit byte counts.  Extent page counts remain
32-bit, matching the existing allocator's split path.

## Compaction

`nheap_compact(ctx, node)` is a new layer in `src/lib/nheap_compact.nas`:

1. Drain the node's 4K/2M/1G free lists into a 128-entry table
   `{base_lo, base_hi, pages}`; normalize every extent to 4K pages.
2. Insertion-sort by 64-bit base.
3. Merge adjacent runs (`base + pages*4096 == next.base`), staying inside the
   requested node.
4. Re-partition each run into aligned chunks:
   - one 1G chunk when `pages >= 262144` and the base is 1G-aligned;
   - otherwise/afterwards, one 2M chunk when `pages >= 512` and the 2M-aligned
     portion is available, emitting a 4K prefix when the run starts inside a
     2M boundary;
   - the remainder as a 4K extent.
   One 1G and one 2M chunk per merged run bounds the output table; repeated
   calls promote more.
5. Check descriptor capacity, reset the node's three list heads, and relink
   the output chunks.  Descriptors are reused from the drained lists (the
   first `out_n` available indices), with new descriptors allocated from
   `desc_used` only when promotion produced more chunks than the node had
   extents.
6. Leave free/used/high-water counters unchanged: the total free bytes per
   node are identical.

Temporary storage is `0x7A00..0x7FFF` (128 avail indices, 128 input entries,
128 output entries, scalar slots), below nnuma's `0x8000` scratch.  The
maximum is 128 extents per node per call; a larger node fails cleanly before
mutating the lists.

## Gates

`tools/nheap_counter_gate.sh`:

- node 0 gets 4096 4K pages (16 MiB), node 1 gets 1024 2M pages (2 GiB);
- free/used/high-water are exact after the adds, after 4-page and 8-page
  allocations, and after freeing 4 pages (used 32 KiB, high-water 48 KiB);
- disabling counters makes `nheap_counter_get` fail while allocation works.

`tools/nheap_compact_gate.sh`:

- node 0 gets 8 adjacent 64-page 4K extents (2 MiB); compaction produces one
  2M page and a 2M allocation succeeds;
- node 1's 4K extents stay at 8 extents / 512 pages while only node 0 is
  compacted (no cross-node merge);
- node 1 then gets 8 adjacent 64-page 2M extents (1 GiB); compacting node 1
  promotes its 4K run to one 2M page and the 2M run to one 1G page; the 1G
  allocation succeeds;
- node 0 free is 0 and node 1 free is 2 MiB (the promoted 2M page) at the end.

Both gates expect exactly `O`.  `nheap_gate` and `nnuma_gate` remain green.
