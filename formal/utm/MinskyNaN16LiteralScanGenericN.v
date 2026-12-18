(** * Tape-size-parameterized scan-generic invariant

    [ScanGInvN tn] is the [N] analogue of [ScanGInv]: the memory facts
    are the [N] ones ([MemP_wfN], [CodeOKmN], [TableRowInvN]) and the
    register facts are unchanged.  The [ScanG] register file is
    memory-independent, so its projections only need the length
    component of the invariant replayed at [N]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralScanGeneric.

Definition ScanGInvN (tn : nat) (L : LPState) (j : nat) : Prop :=
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  MemP_wfN tn (lp_mem L) /\
  CodeOKmN tn (lp_mem L) /\
  TableRowInvN tn (lp_mem L) j /\
  lget_regN (lp_reg L) 5 = N.of_nat 104 /\
  lget_regN (lp_reg L) 6 = N.of_nat 184 /\
  lget_regN (lp_reg L) 13 = N.of_nat 1 /\
  j < 184.

Lemma SGIN_halted : forall tn L j, ScanGInvN tn L j -> lp_halted L = false.
Proof. intros tn L j H. exact (proj1 H). Qed.

Lemma SGIN_len : forall tn L j, ScanGInvN tn L j -> List.length (lp_reg L) = 16.
Proof. intros tn L j H. exact (proj1 (proj2 H)). Qed.

Lemma SGIN_wf : forall tn L j, ScanGInvN tn L j -> MemP_wfN tn (lp_mem L).
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma SGIN_code : forall tn L j, ScanGInvN tn L j -> CodeOKmN tn (lp_mem L).
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 H)))). Qed.

Lemma SGIN_table : forall tn L j, ScanGInvN tn L j -> TableRowInvN tn (lp_mem L) j.
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))). Qed.

Lemma SGIN_reg5 : forall tn L j, ScanGInvN tn L j -> lget_regN (lp_reg L) 5 = N.of_nat 104.
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))). Qed.

Lemma SGIN_reg6 : forall tn L j, ScanGInvN tn L j -> lget_regN (lp_reg L) 6 = N.of_nat 184.
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))). Qed.

Lemma SGIN_reg13 : forall tn L j, ScanGInvN tn L j -> lget_regN (lp_reg L) 13 = N.of_nat 1.
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))). Qed.

Lemma SGIN_j : forall tn L j, ScanGInvN tn L j -> j < 184.
Proof. intros tn L j H. exact (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))). Qed.

Lemma ScanGInvN_256 :
  forall L j, ScanGInvN 256 L j <-> ScanGInv L j.
Proof.
  intros L j. split.
  - intros (Hh & Hl & Hw & Hc & Ht & H5 & H6 & H13 & Hj).
    split; [exact Hh|].
    split; [exact Hl|].
    split; [exact (proj1 (MemP_wfN_256 (lp_mem L)) Hw)|].
    split; [exact (proj1 (CodeOKmN_iff 256 (lp_mem L)) Hc)|].
    split; [exact (proj1 (TableRowInvN_iff 256 (lp_mem L) j Hj) Ht)|].
    split; [exact H5|].
    split; [exact H6|].
    split; [exact H13|].
    exact Hj.
  - intros (Hh & Hl & Hw & Hc & Ht & H5 & H6 & H13 & Hj).
    split; [exact Hh|].
    split; [exact Hl|].
    split; [exact (proj2 (MemP_wfN_256 (lp_mem L)) Hw)|].
    split; [exact (proj2 (CodeOKmN_iff 256 (lp_mem L)) Hc)|].
    split; [exact (proj2 (TableRowInvN_iff 256 (lp_mem L) j Hj) Ht)|].
    split; [exact H5|].
    split; [exact H6|].
    split; [exact H13|].
    exact Hj.
Qed.

Lemma ScanG_regN1N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 8 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 4 _ 1) by lia.
  rewrite (lget_regN_lset_word_eq _ 1 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 4) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 4) by lia.
  rewrite (lget_regN_lset_word_neq _ 8 _ 4) by lia.
  rewrite (lget_regN_lset_word_eq _ 4 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 8) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 8) by lia.
  rewrite (lget_regN_lset_word_eq _ 8 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 7 = r7.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 7) by lia.
  rewrite (lget_regN_lset_word_eq _ 7 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 9 = r9.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_eq _ 9 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN_of_LN :
  forall tn L st s j r7 r9 i,
    i <> 1 -> i <> 4 -> i <> 8 -> i <> 7 -> i <> 9 ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) i = lget_regN (lp_reg L) i.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  repeat rewrite (lget_regN_lset_word_neq _ _ _ i) by lia.
  reflexivity.
Qed.

Print Assumptions ScanGInvN_256.
Print Assumptions ScanG_regN1N.
