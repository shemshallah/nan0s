(** * Tape-size-parameterized step prelude

    [SP1N tn]..[SP11N tn] replay the pc 36..47 prelude over
    [lp_execN tn], with [StepInvN tn] as the invariant.  This mirrors
    [MinskyNaN16LiteralStepPrelude] one stage at a time. *)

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
  MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralExecN MinskyNaN16LiteralStepPrelude.

Definition SP1N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn L (pLD 1 0 102).
Definition SP2N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP1N tn L) (pCMP 1 0).
Definition SP3N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP2N tn L) (pJMP pNE 78).
Definition SP4N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP3N tn L) (pLD 1 0 100).
Definition SP5N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP4N tn L) (pLD 2 0 101).

(** ** Stage 1 *)

Lemma SP1_pcN :
  forall tn L state head, StepInvN tn L state head -> lp_pc (SP1N tn L) = 37.
Proof.
  intros. unfold SP1N. rewrite lp_execN_ld_pc, (SIN_pc tn L state head H).
  reflexivity.
Qed.

Lemma SP1_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP1N tn L) = false.
Proof.
  intros. unfold SP1N. rewrite lp_execN_ld_halted.
  exact (SIN_halted tn L state head H).
Qed.

Lemma SP1_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP1N tn L)) = 16.
Proof.
  intros. unfold SP1N. rewrite lp_execN_reg_length.
  exact (SIN_len tn L state head H).
Qed.

Lemma SP1_memN : forall tn L, lp_mem (SP1N tn L) = lp_mem L.
Proof. intros. unfold SP1N. apply literal_lp_memN_pLD. Qed.

Lemma SP1_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP1N tn L)).
Proof. intros. rewrite SP1_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP1_regN1N :
  forall tn L state head, StepInvN tn L state head ->
    lget_regN (lp_reg (SP1N tn L)) 1 =
    word_payload (mem_getN tn (lp_mem L) 102).
Proof.
  intros. unfold SP1N.
  rewrite (lp_execN_ld_regN_eq tn L 1 0 102)
    by (rewrite (SIN_len tn L state head H); lia).
  assert (Hzero : lget_reg (lp_reg L) 0 = 0)
    by (unfold lget_reg; rewrite (SIN_reg0 tn L state head H); reflexivity).
  rewrite Hzero. replace (0 + 102) with 102 by lia. reflexivity.
Qed.

Lemma SP1_regN0N :
  forall tn L state head, StepInvN tn L state head ->
    lget_regN (lp_reg (SP1N tn L)) 0 = 0%N.
Proof.
  intros. unfold SP1N.
  rewrite (lp_execN_ld_regN_neq tn L 1 0 102 0) by lia.
  exact (SIN_reg0 tn L state head H).
Qed.

Lemma SP1_reg15N :
  forall tn L state head, StepInvN tn L state head ->
    lget_regN (lp_reg (SP1N tn L)) 15 = N.of_nat 32.
Proof.
  intros. unfold SP1N.
  rewrite (lp_execN_ld_regN_neq tn L 1 0 102 15) by lia.
  exact (SIN_reg15 tn L state head H).
Qed.

(** ** Stage 2 *)

Lemma SP2_pcN :
  forall tn L state head, StepInvN tn L state head -> lp_pc (SP2N tn L) = 38.
Proof.
  intros. unfold SP2N. rewrite lp_execN_cmp_pc, (SP1_pcN tn L state head H).
  reflexivity.
Qed.

Lemma SP2_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP2N tn L) = false.
Proof.
  intros. unfold SP2N. rewrite lp_execN_cmp_halted.
  exact (SP1_haltedN tn L state head H).
Qed.

Lemma SP2_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP2N tn L)) = 16.
Proof.
  intros. unfold SP2N. rewrite lp_execN_reg_length.
  exact (SP1_lenN tn L state head H).
Qed.

Lemma SP2_memN : forall tn L, lp_mem (SP2N tn L) = lp_mem L.
Proof.
  intros. unfold SP2N. rewrite literal_lp_memN_pCMP, SP1_memN.
  reflexivity.
Qed.

Lemma SP2_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP2N tn L)).
Proof. intros. rewrite SP2_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP2_kN :
  forall tn L state head, StepInvN tn L state head ->
    lp_k (SP2N tn L) =
    pack_k
      (N.eqb (word_payload (mem_getN tn (lp_mem L) 102)) 0%N)
      (N.ltb (word_payload (mem_getN tn (lp_mem L) 102)) 0%N).
Proof.
  intros. unfold SP2N. rewrite lp_execN_cmp_k.
  rewrite (SP1_regN1N tn L state head H).
  rewrite (SP1_regN0N tn L state head H).
  reflexivity.
Qed.

(** ** Stage 3 *)

Lemma SP3_pc_haltN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) <> 0%N -> lp_pc (SP3N tn L) = 78.
Proof.
  intros. unfold SP3N.
  rewrite lp_execN_jmp_pc, (SP2_pcN tn L state head H), (SP2_kN tn L state head H).
  assert (Heqb : N.eqb (word_payload (mem_getN tn (lp_mem L) 102)) 0%N = false).
  { apply N.eqb_neq. exact H0. }
  rewrite Heqb.
  destruct (N.ltb (word_payload (mem_getN tn (lp_mem L) 102)) 0%N);
    reflexivity.
Qed.

Lemma SP3_pc_runN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N -> lp_pc (SP3N tn L) = 39.
Proof.
  intros. unfold SP3N.
  rewrite lp_execN_jmp_pc, (SP2_pcN tn L state head H), (SP2_kN tn L state head H).
  rewrite H0. rewrite N_eqb_self.
  destruct (N.ltb 0%N 0%N); reflexivity.
Qed.

Lemma SP3_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP3N tn L) = false.
Proof.
  intros. unfold SP3N. rewrite lp_execN_jmp_halted.
  exact (SP2_haltedN tn L state head H).
Qed.

Lemma SP3_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP3N tn L)) = 16.
Proof.
  intros. unfold SP3N. rewrite lp_execN_reg_length.
  exact (SP2_lenN tn L state head H).
Qed.

Lemma SP3_memN : forall tn L, lp_mem (SP3N tn L) = lp_mem L.
Proof.
  intros. unfold SP3N. rewrite literal_lp_memN_pJMP, SP2_memN.
  reflexivity.
Qed.

Lemma SP3_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP3N tn L)).
Proof. intros. rewrite SP3_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP3_reg0N :
  forall tn L state head, StepInvN tn L state head ->
    lget_regN (lp_reg (SP3N tn L)) 0 = 0%N.
Proof.
  intros. unfold SP3N. rewrite lp_execN_jmp_regN.
  unfold SP2N. rewrite lp_execN_cmp_regN.
  exact (SP1_regN0N tn L state head H).
Qed.

Lemma SP3_reg15N :
  forall tn L state head, StepInvN tn L state head ->
    lget_regN (lp_reg (SP3N tn L)) 15 = N.of_nat 32.
Proof.
  intros. unfold SP3N. rewrite lp_execN_jmp_regN.
  unfold SP2N. rewrite lp_execN_cmp_regN.
  exact (SP1_reg15N tn L state head H).
Qed.

(** ** Stage 4 *)

Lemma SP4_pcN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N -> lp_pc (SP4N tn L) = 40.
Proof.
  intros. unfold SP4N.
  rewrite lp_execN_ld_pc, (SP3_pc_runN tn L state head H H0).
  reflexivity.
Qed.

Lemma SP4_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP4N tn L) = false.
Proof.
  intros. unfold SP4N. rewrite lp_execN_ld_halted.
  exact (SP3_haltedN tn L state head H).
Qed.

Lemma SP4_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP4N tn L)) = 16.
Proof.
  intros. unfold SP4N. rewrite lp_execN_reg_length.
  exact (SP3_lenN tn L state head H).
Qed.

Lemma SP4_memN : forall tn L, lp_mem (SP4N tn L) = lp_mem L.
Proof.
  intros. unfold SP4N. rewrite literal_lp_memN_pLD, SP3_memN.
  reflexivity.
Qed.

Lemma SP4_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP4N tn L)).
Proof. intros. rewrite SP4_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP4_regN1N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP4N tn L)) 1 = N.of_nat state.
Proof.
  intros. unfold SP4N.
  rewrite (lp_execN_ld_regN_eq tn (SP3N tn L) 1 0 100)
    by (rewrite (SP3_lenN tn L state head H); lia).
  change (word_payload (mem_getN tn (lp_mem (SP3N tn L))
    (lget_reg (lp_reg (SP3N tn L)) 0 + 100)) = N.of_nat state).
  assert (Hzero : lget_reg (lp_reg (SP3N tn L)) 0 = 0)
    by (unfold lget_reg; rewrite (SP3_reg0N tn L state head H); reflexivity).
  rewrite Hzero. replace (0 + 100) with 100 by lia.
  rewrite SP3_memN. exact (SIN_state tn L state head H).
Qed.

Lemma SP4_reg0N :
  forall tn L state head, StepInvN tn L state head ->
    lget_regN (lp_reg (SP4N tn L)) 0 = 0%N.
Proof.
  intros. unfold SP4N.
  rewrite (lp_execN_ld_regN_neq tn (SP3N tn L) 1 0 100 0) by lia.
  exact (SP3_reg0N tn L state head H).
Qed.

Lemma SP4_reg15N :
  forall tn L state head, StepInvN tn L state head ->
    lget_regN (lp_reg (SP4N tn L)) 15 = N.of_nat 32.
Proof.
  intros. unfold SP4N.
  rewrite (lp_execN_ld_regN_neq tn (SP3N tn L) 1 0 100 15) by lia.
  exact (SP3_reg15N tn L state head H).
Qed.

(** ** Stage 5 *)

Lemma SP5_pcN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N -> lp_pc (SP5N tn L) = 41.
Proof.
  intros. unfold SP5N.
  rewrite lp_execN_ld_pc, (SP4_pcN tn L state head H H0).
  reflexivity.
Qed.

Lemma SP5_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP5N tn L) = false.
Proof.
  intros. unfold SP5N. rewrite lp_execN_ld_halted.
  exact (SP4_haltedN tn L state head H).
Qed.

Lemma SP5_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP5N tn L)) = 16.
Proof.
  intros. unfold SP5N. rewrite lp_execN_reg_length.
  exact (SP4_lenN tn L state head H).
Qed.

Lemma SP5_memN : forall tn L, lp_mem (SP5N tn L) = lp_mem L.
Proof.
  intros. unfold SP5N. rewrite literal_lp_memN_pLD, SP4_memN.
  reflexivity.
Qed.

Lemma SP5_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP5N tn L)).
Proof. intros. rewrite SP5_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP5_regN1N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP5N tn L)) 1 = N.of_nat state.
Proof.
  intros. unfold SP5N.
  rewrite (lp_execN_ld_regN_neq tn (SP4N tn L) 2 0 101 1) by lia.
  exact (SP4_regN1N tn L state head H H0).
Qed.

Lemma SP5_regN2N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP5N tn L)) 2 = N.of_nat head.
Proof.
  intros. unfold SP5N.
  rewrite (lp_execN_ld_regN_eq tn (SP4N tn L) 2 0 101)
    by (rewrite (SP4_lenN tn L state head H); lia).
  change (word_payload (mem_getN tn (lp_mem (SP4N tn L))
    (lget_reg (lp_reg (SP4N tn L)) 0 + 101)) = N.of_nat head).
  assert (Hzero : lget_reg (lp_reg (SP4N tn L)) 0 = 0)
    by (unfold lget_reg; rewrite (SP4_reg0N tn L state head H); reflexivity).
  rewrite Hzero. replace (0 + 101) with 101 by lia.
  rewrite SP4_memN. exact (SIN_head tn L state head H).
Qed.

Lemma SP5_reg0N :
  forall tn L state head, StepInvN tn L state head ->
    lget_regN (lp_reg (SP5N tn L)) 0 = 0%N.
Proof.
  intros. unfold SP5N.
  rewrite (lp_execN_ld_regN_neq tn (SP4N tn L) 2 0 101 0) by lia.
  exact (SP4_reg0N tn L state head H).
Qed.

Lemma SP5_reg15N :
  forall tn L state head, StepInvN tn L state head ->
    lget_regN (lp_reg (SP5N tn L)) 15 = N.of_nat 32.
Proof.
  intros. unfold SP5N.
  rewrite (lp_execN_ld_regN_neq tn (SP4N tn L) 2 0 101 15) by lia.
  exact (SP4_reg15N tn L state head H).
Qed.

(** ** Step identities *)

Lemma SP1_stepN :
  forall tn L state head, StepInvN tn L state head -> lp_stepN tn L = SP1N tn L.
Proof.
  intros. unfold lp_stepN, SP1N.
  rewrite (SIN_pc tn L state head H), (SIN_code tn L state head H 36 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP2_stepN :
  forall tn L state head, StepInvN tn L state head -> lp_stepN tn (SP1N tn L) = SP2N tn L.
Proof.
  intros. unfold lp_stepN, SP2N.
  rewrite (SP1_pcN tn L state head H), (SP1_codeN tn L state head H 37 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP3_stepN :
  forall tn L state head, StepInvN tn L state head -> lp_stepN tn (SP2N tn L) = SP3N tn L.
Proof.
  intros. unfold lp_stepN, SP3N.
  rewrite (SP2_pcN tn L state head H), (SP2_codeN tn L state head H 38 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP4_stepN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_stepN tn (SP3N tn L) = SP4N tn L.
Proof.
  intros. unfold lp_stepN, SP4N.
  rewrite (SP3_pc_runN tn L state head H H0),
    (SP3_codeN tn L state head H 39 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP5_stepN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_stepN tn (SP4N tn L) = SP5N tn L.
Proof.
  intros. unfold lp_stepN, SP5N.
  rewrite (SP4_pcN tn L state head H H0),
    (SP4_codeN tn L state head H 40 ltac:(lia)).
  reflexivity.
Qed.

Print Assumptions SP5_regN2N.
Print Assumptions SP5_stepN.
