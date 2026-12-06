(** * Reads from the body's updated memory

    [body_mem0] writes the tape cell, the new head and the next state.
    These lemmas expose the written words and show that every other
    address reads exactly as before.  The intermediate well-formedness
    facts are named explicitly to keep elaboration cheap. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralStaticSafety MinskyNaN16RunConcrete
  MinskyAddressRefinement MinskyNaN16LiteralValue
  MinskyTableData MinskyTable MinskyNaN16Lookup MinskyNaN16Words
  MinskyChartEncoding MinskyChartScan MinskyNaN16Universality
  MinskyNaN16LiteralScan MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralBody
  MinskyNaN16LiteralTableLink.

Lemma body_mem0_read100 :
  forall L head j nh,
    MemP_wf (lp_mem L) -> head < 256 ->
    mem_get (body_mem0 L head j nh) 100 =
      nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10.
Proof.
  intros L head j nh H Hhead.
  unfold body_mem0.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (mem_get
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs) 100 = vs).
  assert (H1 : MemP_wf (mem_set (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wf_mem_set; exact H).
  assert (H2 : MemP_wf
    (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wf_mem_set; exact H1).
  assert (H3 : MemP_wf
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs))
    by (apply MemP_wf_mem_set; exact H2).
  exact (mem_get_mem_set_eq _ 100 vs H3 ltac:(lia)).
Qed.

Lemma body_mem0_read101 :
  forall L head j nh,
    MemP_wf (lp_mem L) -> head < 256 ->
    mem_get (body_mem0 L head j nh) 101 =
      nan_mkwordN (N.of_nat nh) 10.
Proof.
  intros L head j nh H Hhead.
  unfold body_mem0.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (mem_get
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs) 101 = vh).
  assert (H1 : MemP_wf (mem_set (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wf_mem_set; exact H).
  assert (H2 : MemP_wf
    (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wf_mem_set; exact H1).
  assert (H3 : MemP_wf
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs))
    by (apply MemP_wf_mem_set; exact H2).
  rewrite (mem_get_mem_set_neq_all _ 100 _ _ H3 ltac:(lia) ltac:(lia)).
  exact (mem_get_mem_set_eq _ 101 vh H2 ltac:(lia)).
Qed.

Lemma body_mem0_read_tape :
  forall L head j nh,
    MemP_wf (lp_mem L) -> head < 256 ->
    mem_get (body_mem0 L head j nh) (tape_lo + head) =
      nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10.
Proof.
  intros L head j nh H Hhead.
  unfold body_mem0.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (mem_get
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs) (tape_lo + head) = vw).
  assert (H1 : MemP_wf (mem_set (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wf_mem_set; exact H).
  assert (H2 : MemP_wf
    (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wf_mem_set; exact H1).
  assert (H3 : MemP_wf
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs))
    by (apply MemP_wf_mem_set; exact H2).
  rewrite (mem_get_mem_set_neq_all _ 100 _ _ H3 ltac:(lia) ltac:(lia)).
  rewrite (mem_get_mem_set_neq_all _ 101 _ _ H2 ltac:(lia) ltac:(lia)).
  exact (mem_get_mem_set_eq _ (tape_lo + head) vw H1 ltac:(unfold tape_lo; lia)).
Qed.

Lemma body_mem0_read_other :
  forall L head j nh x,
    MemP_wf (lp_mem L) -> head < 256 -> x < 4366 ->
    x <> 100 -> x <> 101 -> x <> tape_lo + head ->
    mem_get (body_mem0 L head j nh) x = mem_get (lp_mem L) x.
Proof.
  intros L head j nh x H Hhead Hx H100 H101 Hheadx.
  unfold body_mem0.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (mem_get
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs) x = mem_get (lp_mem L) x).
  assert (H1 : MemP_wf (mem_set (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wf_mem_set; exact H).
  assert (H2 : MemP_wf
    (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wf_mem_set; exact H1).
  assert (H3 : MemP_wf
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs))
    by (apply MemP_wf_mem_set; exact H2).
  rewrite (mem_get_mem_set_neq_all _ 100 _ _ H3 ltac:(lia) ltac:(lia)).
  rewrite (mem_get_mem_set_neq_all _ 101 _ _ H2 ltac:(lia) ltac:(lia)).
  exact (mem_get_mem_set_neq_all _ (tape_lo + head) _ H1
    ltac:(unfold tape_lo; lia) ltac:(lia)).
Qed.

Lemma halt_mem_read102 :
  forall M h, MemP_wf M -> mem_get (mem_set M 102 h) 102 = h.
Proof. intros. apply mem_get_mem_set_eq; [exact H|lia]. Qed.

Lemma halt_mem_read_other :
  forall M h x, MemP_wf M -> x < 4366 -> x <> 102 ->
    mem_get (mem_set M 102 h) x = mem_get M x.
Proof.
  intros. apply mem_get_mem_set_neq_all; [exact H|lia|exact H1].
Qed.
