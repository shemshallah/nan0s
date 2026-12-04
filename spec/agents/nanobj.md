# nanobj — shared references and COW objects

Status: implemented and gated (2026-12-04).  Agent slot: main loop.

Files (raw NaN product code, zero C):

- `src/lib/nanobj.nas` — added `nobj_ref`, `nobj_refs` and `nobj_cow` on the
  existing typed object/capability table.  No existing entry point changed.
- `src/tests/nanobj_cow_test.nas` — one scenario, exact values, prints `O`.
- `tools/nanobj_cow_gate.sh` — assembler round-trip, symbol checks, two cold
  runs on `aarch64/android/nan_cli`, exact one-byte output.

Existing `tools/nanobj_gate.sh` (typed object, rights, revoke, forged
generation, free) and `tools/nkvgen_gate.sh` (generation-tagged KV COW) were
rerun unchanged and PASS.

## Semantics

```
nobj_ref   r1=cap -> cap / 0
nobj_refs  r1=cap -> refcount / -1
nobj_cow   r1=cap -> child cap / 0
```

- `nobj_ref` validates the capability and increments the object refcount.  It
  returns the *same* id/generation/rights word, so a read-only weight-root
  capability can be shared with a child without copying payload.
- `nobj_refs` is a metadata read: any live generation is accepted.
- `nobj_cow` requires a live read capability, allocates a fresh object,
  copies class, size and payload, and returns a capability with a new object
  id, generation 1 and refcount 1.  The parent is not modified.  Each side has
  its own generation counter, so revoking the child cannot invalidate the
  parent and vice versa.

No payload pointer crosses the API: callers still hold capability words, and
`nobj_release` remains the only free path.

## Proof

`tools/nanobj_cow_gate.sh` proves, in one deterministic image:

| Check | Expected |
| --- | --- |
| initial refcount | `1` |
| `nobj_ref(parent)` | same cap word, refs `2` |
| write through shared cap, read through parent | `0x202` visible |
| release shared cap | refs back to `1`, parent live |
| `nobj_cow(parent)` | distinct cap, child refs `1`, generation `1` |
| child payload at fork | `0x101,0x202,0x103,0x104` |
| child write offset 0 | child `0x909`, parent still `0x101` |
| parent write offset 3 | parent `0x707`, child still `0x104` |
| child revoke | child generation `2`, old child cap stale, parent live |
| forged caps | `nobj_ref` 0, `nobj_refs` -1, `nobj_cow` 0 |
| final releases | both table slots free |

Exact output:

```
O
nanobj_cow: PASS (shared refs 1->2->1, COW payload copy, bidirectional divergence, independent generation 1->2, forged caps rejected, slots freed)
```

## Why this matters for the frontier ladder

This is the object-level primitive behind the L4 rung in
`spec/FRONTIER_LADDER.md`: a live request/agent can share an immutable weight
root with a forked child, while the KV payload starts independent and
diverges.  `nkvgen`/`nkvtree`/`nkvmerkle` already implement the page-level
version; `nanobj` now gives the same contract to any typed object, including
the small KV object used by agent records.

## Frontier ideas

1. **Refcount-aware revoke/close.**  `nobj_revoke` currently resets refs to 1
   and invalidates every old holder.  A future generation-fenced revoke could
   wait for outstanding references (or return `EBUSY`) so a shared weight root
   is never freed under a live child.
2. **Capability salt per agent.**  Add an agent id to the capability word or
   a per-agent table base so an identical id/generation/rights word minted for
   agent A is rejected on agent B.  This is the `nsecure` cross-agent forgery
   item and the natural companion to shared weight roots.
3. **Variable-size objects.**  Payload is capped at 24 words.  A class-20
   storage capability plus an object header would let `nobj_cow` copy a KV
   page or model tensor without expanding it into the word space.
4. **Copy-on-write by page, not by object.**  Keep a shared page list and
   copy only the first written page; this is the `nkvgen` optimisation lifted
   to `nanobj` so large typed objects do not need an eager payload copy.
