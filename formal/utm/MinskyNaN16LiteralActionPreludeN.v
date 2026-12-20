(** * Tape-size-parameterized action invariant

    [ActionInvN tn] is the [N] analogue of [ActionInv]: the memory facts
    are the [N] ones, the head bound is [head < tn], and the register
    facts are unchanged.  At [tn = 256] it is the same predicate. *)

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
  MinskyChartEncoding MinskyNaN16Universality MinskyNaN16LiteralScan
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralActionPrelude.

Definition ActionInvN (tn : nat) (L : LPState) (j head : nat) : Prop :=
  lp_pc L = 57 /\
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  MemP_wfN tn (lp_mem L) /\
  CodeOKmN tn (lp_mem L) /\
  TableRowInvN tn (lp_mem L) j /\
  lget_regN (lp_reg L) 7 = N.of_nat (j * 8 + 104) /\
  lget_regN (lp_reg L) 2 = N.of_nat head /\
  lget_regN (lp_reg L) 3 = N.of_nat (tape_lo + head) /\
  lget_regN (lp_reg L) 0 = 0%N /\
  lget_regN (lp_reg L) 13 = 1%N /\
  j < 184 /\
  head < tn.

Lemma AIN_pc :
  forall tn L j head, ActionInvN tn L j head -> lp_pc L = 57.
Proof. intros tn L j head H. exact (proj1 H). Qed.

Lemma AIN_halted :
  forall tn L j head, ActionInvN tn L j head -> lp_halted L = false.
Proof. intros tn L j head H. exact (proj1 (proj2 H)). Qed.

Lemma AIN_len :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg L) = 16.
Proof. intros tn L j head H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma AIN_wf :
  forall tn L j head, ActionInvN tn L j head -> MemP_wfN tn (lp_mem L).
Proof. intros tn L j head H. exact (proj1 (proj2 (proj2 (proj2 H)))). Qed.

Lemma AIN_code :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem L).
Proof. intros tn L j head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))). Qed.

Lemma AIN_table :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem L) j.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))).
Qed.

Lemma AIN_reg7 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))).
Qed.

Lemma AIN_reg2 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 2 = N.of_nat head.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))).
Qed.

Lemma AIN_reg3 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 3 = N.of_nat (tape_lo + head).
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))))).
Qed.

Lemma AIN_reg0 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 0 = 0%N.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))).
Qed.

Lemma AIN_reg13 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 13 = 1%N.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))))))).
Qed.

Lemma AIN_j :
  forall tn L j head, ActionInvN tn L j head -> j < 184.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))))).
Qed.

Lemma AIN_head :
  forall tn L j head, ActionInvN tn L j head -> head < tn.
Proof.
  intros tn L j head H.
  exact (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))))).
Qed.

Lemma ActionInvN_256 :
  forall L j head, ActionInvN 256 L j head <-> ActionInv L j head.
Proof.
  intros L j head. split.
  - intros (Hp & Hh & Hl & Hw & Hc & Ht & H7 & H2 & H3 & H0 & H13 & Hj & Hhd).
    split; [exact Hp|].
    split; [exact Hh|].
    split; [exact Hl|].
    split; [exact (proj1 (MemP_wfN_256 (lp_mem L)) Hw)|].
    split; [exact (proj1 (CodeOKmN_iff 256 (lp_mem L)) Hc)|].
    split; [exact (proj1 (TableRowInvN_iff 256 (lp_mem L) j Hj) Ht)|].
    split; [exact H7|].
    split; [exact H2|].
    split; [exact H3|].
    split; [exact H0|].
    split; [exact H13|].
    split; [exact Hj|].
    exact Hhd.
  - intros (Hp & Hh & Hl & Hw & Hc & Ht & H7 & H2 & H3 & H0 & H13 & Hj & Hhd).
    split; [exact Hp|].
    split; [exact Hh|].
    split; [exact Hl|].
    split; [exact (proj2 (MemP_wfN_256 (lp_mem L)) Hw)|].
    split; [exact (proj2 (CodeOKmN_iff 256 (lp_mem L)) Hc)|].
    split; [exact (proj2 (TableRowInvN_iff 256 (lp_mem L) j Hj) Ht)|].
    split; [exact H7|].
    split; [exact H2|].
    split; [exact H3|].
    split; [exact H0|].
    split; [exact H13|].
    split; [exact Hj|].
    exact Hhd.
Qed.

Print Assumptions ActionInvN_256.
Print Assumptions AIN_head.
