(** * Reads from the body's updated memory

    [body_mem0] writes the tape cell, the new head and the next state.
    These lemmas expose the written words and show that every other
    address reads exactly as before.  The intermediate well-formedness
    facts are named explicitly, and the [mem_set] chains are written out
    so elaboration never has to infer them. *)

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
  exact (mem_get_mem_set_eq
    (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
    100 vs H2 ltac:(lia)).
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
  rewrite (mem_get_mem_set_neq_all
    (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
    100 vs 101 H2 ltac:(lia) ltac:(lia)).
  exact (mem_get_mem_set_eq
    (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh H1 ltac:(lia)).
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
  rewrite (mem_get_mem_set_neq_all
    (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
    100 vs (tape_lo + head) H2 ltac:(lia) ltac:(unfold tape_lo; lia)).
  rewrite (mem_get_mem_set_neq_all
    (mem_set (lp_mem L) (tape_lo + head) vw)
    101 vh (tape_lo + head) H1 ltac:(lia) ltac:(unfold tape_lo; lia)).
  exact (mem_get_mem_set_eq (lp_mem L) (tape_lo + head) vw H
    ltac:(unfold tape_lo; lia)).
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
  rewrite (mem_get_mem_set_neq_all
    (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
    100 vs x H2 ltac:(lia) H100).
  rewrite (mem_get_mem_set_neq_all
    (mem_set (lp_mem L) (tape_lo + head) vw)
    101 vh x H1 ltac:(lia) H101).
  exact (mem_get_mem_set_neq_all (lp_mem L) (tape_lo + head) vw x H
    ltac:(unfold tape_lo; lia) Hheadx).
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

Lemma nan_mkwordN_payload_small :
  forall v n, (v < 2 ^ 32)%N -> word_payload (nan_mkwordN v n) = v.
Proof.
  intros. rewrite nan_mkwordN_payload. apply N.mod_small. exact H.
Qed.

Lemma body_mem0_payload100 :
  forall L head j nh,
    MemP_wf (lp_mem L) -> head < 256 ->
    (N.of_nat (nth 4 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    word_payload (mem_get (body_mem0 L head j nh) 100) =
      N.of_nat (nth 4 (nth j fixture_table []) 0).
Proof.
  intros. rewrite body_mem0_read100 by auto.
  apply nan_mkwordN_payload_small. exact H1.
Qed.

Lemma body_mem0_payload101 :
  forall L head j nh,
    MemP_wf (lp_mem L) -> head < 256 ->
    (N.of_nat nh < 2 ^ 32)%N ->
    word_payload (mem_get (body_mem0 L head j nh) 101) = N.of_nat nh.
Proof.
  intros. rewrite body_mem0_read101 by auto.
  apply nan_mkwordN_payload_small. exact H1.
Qed.

Lemma body_mem0_payload_tape :
  forall L head j nh,
    MemP_wf (lp_mem L) -> head < 256 ->
    (N.of_nat (nth 2 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    word_payload (mem_get (body_mem0 L head j nh) (tape_lo + head)) =
      N.of_nat (nth 2 (nth j fixture_table []) 0).
Proof.
  intros. rewrite body_mem0_read_tape by auto.
  apply nan_mkwordN_payload_small. exact H1.
Qed.

Lemma body_mem0_payload_other :
  forall L head j nh x,
    MemP_wf (lp_mem L) -> head < 256 -> x < 4366 ->
    x <> 100 -> x <> 101 -> x <> tape_lo + head ->
    word_payload (mem_get (body_mem0 L head j nh) x) =
    word_payload (mem_get (lp_mem L) x).
Proof.
  intros. rewrite body_mem0_read_other by auto. reflexivity.
Qed.

Lemma halt_mem_payload102 :
  forall M, MemP_wf M ->
    word_payload (mem_get (mem_set M 102 (nan_mkwordN 1%N 10)) 102) = 1%N.
Proof.
  intros. rewrite halt_mem_read102 by exact H.
  rewrite nan_mkwordN_payload_small.
  - reflexivity.
  - vm_compute. reflexivity.
Qed.

Definition minsky_fields_small : bool :=
  forallb (fun e => (e_write e <? 8) && (e_to e <? 23)) minsky_entries.

Lemma minsky_fields_small_checked : minsky_fields_small = true.
Proof. vm_compute. reflexivity. Qed.

Lemma minsky_entry_write_lt8 :
  forall e, In e minsky_entries -> e_write e < 8.
Proof.
  intros e Hin.
  pose proof (MinskyTable.forallb_forall _ _ _
    minsky_fields_small_checked e Hin) as H.
  apply andb_true_iff in H. destruct H as [Hw _].
  now apply Nat.ltb_lt in Hw.
Qed.

Lemma minsky_entry_to_lt23 :
  forall e, In e minsky_entries -> e_to e < 23.
Proof.
  intros e Hin.
  pose proof (MinskyTable.forallb_forall _ _ _
    minsky_fields_small_checked e Hin) as H.
  apply andb_true_iff in H. destruct H as [_ Ht].
  now apply Nat.ltb_lt in Ht.
Qed.

Lemma fixture_entry_in :
  forall state sym e, state < 23 -> sym < 8 ->
    find_entry state sym = Some e -> In e minsky_entries.
Proof.
  intros state sym e Hst Hsym Hfind.
  unfold find_entry in Hfind.
  assert (Hb1 : (state <? 23) = true) by (apply Nat.ltb_lt; exact Hst).
  assert (Hb2 : (sym <? 8) = true) by (apply Nat.ltb_lt; exact Hsym).
  rewrite Hb1, Hb2 in Hfind. cbn in Hfind.
  eapply nth_error_In. exact Hfind.
Qed.

Lemma fixture_write_lt8 :
  forall state sym, state < 23 -> sym < 8 ->
    nth 2 (nth (8 * state + sym) fixture_table []) 0 < 8.
Proof.
  intros state sym Hst Hsym.
  destruct (fixture_row_fields state sym Hst Hsym)
    as [e [Hfind [Hf0 [Hf1 [Hf2 [Hf3 [Hf4 Hf5]]]]]]].
  rewrite Hf2.
  apply minsky_entry_write_lt8.
  apply (fixture_entry_in state sym e Hst Hsym Hfind).
Qed.

Lemma fixture_to_lt23 :
  forall state sym, state < 23 -> sym < 8 ->
    nth 4 (nth (8 * state + sym) fixture_table []) 0 < 23.
Proof.
  intros state sym Hst Hsym.
  destruct (fixture_row_fields state sym Hst Hsym)
    as [e [Hfind [Hf0 [Hf1 [Hf2 [Hf3 [Hf4 Hf5]]]]]]].
  rewrite Hf4.
  apply minsky_entry_to_lt23.
  apply (fixture_entry_in state sym e Hst Hsym Hfind).
Qed.

Lemma nat_lt_two32_N :
  forall n, n < 2 ^ 32 -> (N.of_nat n < 2 ^ 32)%N.
Proof.
  intros. apply N_lt_two32_of_nat. rewrite Nat2N.id. exact H.
Qed.

Lemma body_mem0_payload_tape_auto :
  forall L head state sym nh,
    MemP_wf (lp_mem L) -> head < 256 -> state < 23 -> sym < 8 ->
    word_payload
      (mem_get (body_mem0 L head (8 * state + sym) nh) (tape_lo + head)) =
    N.of_nat (nth 2 (nth (8 * state + sym) fixture_table []) 0).
Proof.
  intros. apply body_mem0_payload_tape; auto.
  apply nat_lt_two32_N.
  apply Nat.lt_trans with 8; [apply fixture_write_lt8; auto|].
  apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma body_mem0_payload100_auto :
  forall L head state sym nh,
    MemP_wf (lp_mem L) -> head < 256 -> state < 23 -> sym < 8 ->
    word_payload
      (mem_get (body_mem0 L head (8 * state + sym) nh) 100) =
    N.of_nat (nth 4 (nth (8 * state + sym) fixture_table []) 0).
Proof.
  intros. apply body_mem0_payload100; auto.
  apply nat_lt_two32_N.
  apply Nat.lt_trans with 23; [apply fixture_to_lt23; auto|].
  apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma body_mem0_payload101_head :
  forall L head j,
    MemP_wf (lp_mem L) -> head < 256 ->
    word_payload (mem_get (body_mem0 L head j head) 101) = N.of_nat head.
Proof.
  intros. apply body_mem0_payload101; auto.
  apply nat_lt_two32_N.
  apply Nat.lt_trans with 256; [exact H0|exact two32_gt_256].
Qed.

Lemma body_mem0_payload101_pred :
  forall L head j,
    MemP_wf (lp_mem L) -> 0 < head -> head < 256 ->
    word_payload (mem_get (body_mem0 L head j (head - 1)) 101) =
      N.of_nat (head - 1).
Proof.
  intros. apply body_mem0_payload101; auto.
  apply nat_lt_two32_N.
  apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma body_mem0_payload101_succ :
  forall L head j,
    MemP_wf (lp_mem L) -> head < 256 ->
    word_payload (mem_get (body_mem0 L head j (head + 1)) 101) =
      N.of_nat (head + 1).
Proof.
  intros. apply body_mem0_payload101; auto.
  apply nat_lt_two32_N. apply head_succ_lt_two32. exact H0.
Qed.

(** ** N-parameterized reads from the body's updated memory

    The same lemmas over a tape of size [tn]; the block offsets that do
    not involve the tape are unchanged, the tape and string blocks use
    [tape_hi_of tn]/[str_lo_of tn], and the image bound is
    [image_len_of tn]. *)

Lemma body_mem0_read100N :
  forall tn L head j nh,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    mem_getN tn (body_mem0N tn L head j nh) 100 =
      nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10.
Proof.
  intros tn L head j nh H Hhead.
  unfold body_mem0N.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (mem_getN tn
    (mem_setN tn (mem_setN tn (mem_setN tn (lp_mem L)
      (tape_lo + head) vw) 101 vh) 100 vs) 100 = vs).
  assert (H1 : MemP_wfN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wfN_mem_setN; exact H).
  assert (H2 : MemP_wfN tn
    (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wfN_mem_setN; exact H1).
  exact (mem_getN_mem_setN_eq tn
    (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh)
    100 vs H2
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)).
Qed.

Lemma body_mem0_read101N :
  forall tn L head j nh,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    mem_getN tn (body_mem0N tn L head j nh) 101 =
      nan_mkwordN (N.of_nat nh) 10.
Proof.
  intros tn L head j nh H Hhead.
  unfold body_mem0N.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (mem_getN tn
    (mem_setN tn (mem_setN tn (mem_setN tn (lp_mem L)
      (tape_lo + head) vw) 101 vh) 100 vs) 101 = vh).
  assert (H1 : MemP_wfN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wfN_mem_setN; exact H).
  assert (H2 : MemP_wfN tn
    (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wfN_mem_setN; exact H1).
  rewrite (mem_getN_mem_setN_neq_all tn
    (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh)
    100 vs 101 H2
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)
    ltac:(lia)).
  exact (mem_getN_mem_setN_eq tn
    (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh H1
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)).
Qed.

Lemma body_mem0_read_tapeN :
  forall tn L head j nh,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    mem_getN tn (body_mem0N tn L head j nh) (tape_lo + head) =
      nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10.
Proof.
  intros tn L head j nh H Hhead.
  unfold body_mem0N.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (mem_getN tn
    (mem_setN tn (mem_setN tn (mem_setN tn (lp_mem L)
      (tape_lo + head) vw) 101 vh) 100 vs) (tape_lo + head) = vw).
  assert (H1 : MemP_wfN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wfN_mem_setN; exact H).
  assert (H2 : MemP_wfN tn
    (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wfN_mem_setN; exact H1).
  rewrite (mem_getN_mem_setN_neq_all tn
    (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh)
    100 vs (tape_lo + head) H2
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)
    ltac:(unfold tape_lo; lia)).
  rewrite (mem_getN_mem_setN_neq_all tn
    (mem_setN tn (lp_mem L) (tape_lo + head) vw)
    101 vh (tape_lo + head) H1
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)
    ltac:(unfold tape_lo; lia)).
  apply mem_getN_mem_setN_tape; [exact H|lia|].
  unfold tape_hi_of. lia.
Qed.

Lemma body_mem0_read_otherN :
  forall tn L head j nh x,
    MemP_wfN tn (lp_mem L) -> head < tn -> x < image_len_of tn ->
    x <> 100 -> x <> 101 -> x <> tape_lo + head ->
    mem_getN tn (body_mem0N tn L head j nh) x = mem_getN tn (lp_mem L) x.
Proof.
  intros tn L head j nh x H Hhead Hx H100 H101 Hheadx.
  unfold body_mem0N.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (mem_getN tn
    (mem_setN tn (mem_setN tn (mem_setN tn (lp_mem L)
      (tape_lo + head) vw) 101 vh) 100 vs) x =
    mem_getN tn (lp_mem L) x).
  assert (H1 : MemP_wfN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wfN_mem_setN; exact H).
  assert (H2 : MemP_wfN tn
    (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wfN_mem_setN; exact H1).
  rewrite (mem_getN_mem_setN_neq_all tn
    (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh)
    100 vs x H2
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia) H100).
  rewrite (mem_getN_mem_setN_neq_all tn
    (mem_setN tn (lp_mem L) (tape_lo + head) vw)
    101 vh x H1
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia) H101).
  apply mem_getN_mem_setN_neq_all; [exact H| |exact Hheadx].
  unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma halt_mem_read102N :
  forall tn M h, MemP_wfN tn M -> mem_getN tn (mem_setN tn M 102 h) 102 = h.
Proof.
  intros tn M h H.
  apply mem_getN_mem_setN_eq; [exact H|].
  unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma halt_mem_read_otherN :
  forall tn M h x, MemP_wfN tn M -> x < image_len_of tn -> x <> 102 ->
    mem_getN tn (mem_setN tn M 102 h) x = mem_getN tn M x.
Proof.
  intros tn M h x H Hx H102.
  apply mem_getN_mem_setN_neq_all; [exact H| |exact H102].
  unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma body_mem0_payload100N :
  forall L tn head j nh,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    (N.of_nat (nth 4 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    word_payload (mem_getN tn (body_mem0N tn L head j nh) 100) =
      N.of_nat (nth 4 (nth j fixture_table []) 0).
Proof.
  intros. rewrite body_mem0_read100N by auto.
  apply nan_mkwordN_payload_small. exact H1.
Qed.

Lemma body_mem0_payload101N :
  forall L tn head j nh,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    (N.of_nat nh < 2 ^ 32)%N ->
    word_payload (mem_getN tn (body_mem0N tn L head j nh) 101) = N.of_nat nh.
Proof.
  intros. rewrite body_mem0_read101N by auto.
  apply nan_mkwordN_payload_small. exact H1.
Qed.

Lemma body_mem0_payload_tapeN :
  forall L tn head j nh,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    (N.of_nat (nth 2 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    word_payload
      (mem_getN tn (body_mem0N tn L head j nh) (tape_lo + head)) =
      N.of_nat (nth 2 (nth j fixture_table []) 0).
Proof.
  intros. rewrite body_mem0_read_tapeN by auto.
  apply nan_mkwordN_payload_small. exact H1.
Qed.

Lemma body_mem0_payload_otherN :
  forall L tn head j nh x,
    MemP_wfN tn (lp_mem L) -> head < tn -> x < image_len_of tn ->
    x <> 100 -> x <> 101 -> x <> tape_lo + head ->
    word_payload (mem_getN tn (body_mem0N tn L head j nh) x) =
    word_payload (mem_getN tn (lp_mem L) x).
Proof.
  intros. rewrite body_mem0_read_otherN by auto. reflexivity.
Qed.

Lemma halt_mem_payload102N :
  forall tn M, MemP_wfN tn M ->
    word_payload (mem_getN tn (mem_setN tn M 102 (nan_mkwordN 1%N 10)) 102) =
      1%N.
Proof.
  intros. rewrite halt_mem_read102N by exact H.
  rewrite nan_mkwordN_payload_small.
  - reflexivity.
  - vm_compute. reflexivity.
Qed.

Lemma body_mem0_payload_tape_autoN :
  forall L tn head state sym nh,
    MemP_wfN tn (lp_mem L) -> head < tn -> state < 23 -> sym < 8 ->
    word_payload
      (mem_getN tn (body_mem0N tn L head (8 * state + sym) nh)
        (tape_lo + head)) =
    N.of_nat (nth 2 (nth (8 * state + sym) fixture_table []) 0).
Proof.
  intros. apply body_mem0_payload_tapeN; auto.
  apply nat_lt_two32_N.
  apply Nat.lt_trans with 8; [apply fixture_write_lt8; auto|].
  apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma body_mem0_payload100_autoN :
  forall L tn head state sym nh,
    MemP_wfN tn (lp_mem L) -> head < tn -> state < 23 -> sym < 8 ->
    word_payload
      (mem_getN tn (body_mem0N tn L head (8 * state + sym) nh) 100) =
    N.of_nat (nth 4 (nth (8 * state + sym) fixture_table []) 0).
Proof.
  intros. apply body_mem0_payload100N; auto.
  apply nat_lt_two32_N.
  apply Nat.lt_trans with 23; [apply fixture_to_lt23; auto|].
  apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma body_mem0_payload101_headN :
  forall L tn head j,
    MemP_wfN tn (lp_mem L) -> head < tn -> tn < 2 ^ 32 ->
    word_payload (mem_getN tn (body_mem0N tn L head j head) 101) =
      N.of_nat head.
Proof.
  intros. apply body_mem0_payload101N; auto.
  apply nat_lt_two32_N. lia.
Qed.

Lemma body_mem0_payload101_predN :
  forall L tn head j,
    MemP_wfN tn (lp_mem L) -> 0 < head -> head < tn -> tn < 2 ^ 32 ->
    word_payload (mem_getN tn (body_mem0N tn L head j (head - 1)) 101) =
      N.of_nat (head - 1).
Proof.
  intros. apply body_mem0_payload101N; auto.
  apply nat_lt_two32_N. lia.
Qed.

Lemma body_mem0_payload101_succN :
  forall L tn head j,
    MemP_wfN tn (lp_mem L) -> head < tn -> tn < 2 ^ 32 ->
    word_payload (mem_getN tn (body_mem0N tn L head j (head + 1)) 101) =
      N.of_nat (head + 1).
Proof.
  intros. apply body_mem0_payload101N; auto.
  apply nat_lt_two32_N. lia.
Qed.

Print Assumptions body_mem0_read100N.
Print Assumptions body_mem0_read_tapeN.
Print Assumptions body_mem0_read_otherN.
Print Assumptions body_mem0_payload_tape_autoN.
Print Assumptions body_mem0_payload101_predN.
