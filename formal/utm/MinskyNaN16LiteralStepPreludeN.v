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
Definition SP6N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP5N tn L) (pLD 3 0 99).
Definition SP7N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP6N tn L) (pADD 3 3 2).
Definition SP8N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP7N tn L) (pLD 4 3 0).
Definition SP9N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP8N tn L) (pMOVI 5 104).
Definition SP10N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP9N tn L) (pMOVI 6 184).
Definition SP11N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SP10N tn L) (pMOVI 8 0).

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


(** ** Stage 6 *)

Lemma SP6_pcN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N -> lp_pc (SP6N tn L) = 42.
Proof.
  intros. unfold SP6N.
  rewrite lp_execN_ld_pc, (SP5_pcN tn L state head H H0).
  reflexivity.
Qed.

Lemma SP6_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP6N tn L) = false.
Proof.
  intros. unfold SP6N. rewrite lp_execN_ld_halted.
  exact (SP5_haltedN tn L state head H).
Qed.

Lemma SP6_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP6N tn L)) = 16.
Proof.
  intros. unfold SP6N. rewrite lp_execN_reg_length.
  exact (SP5_lenN tn L state head H).
Qed.

Lemma SP6_memN : forall tn L, lp_mem (SP6N tn L) = lp_mem L.
Proof.
  intros. unfold SP6N. rewrite literal_lp_memN_pLD, SP5_memN.
  reflexivity.
Qed.

Lemma SP6_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP6N tn L)).
Proof. intros. rewrite SP6_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP6_regN3N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP6N tn L)) 3 = N.of_nat tape_lo.
Proof.
  intros. unfold SP6N.
  rewrite (lp_execN_ld_regN_eq tn (SP5N tn L) 3 0 99)
    by (rewrite (SP5_lenN tn L state head H); lia).
  change (word_payload (mem_getN tn (lp_mem (SP5N tn L))
    (lget_reg (lp_reg (SP5N tn L)) 0 + 99)) = N.of_nat tape_lo).
  assert (Hzero : lget_reg (lp_reg (SP5N tn L)) 0 = 0)
    by (unfold lget_reg; rewrite (SP5_reg0N tn L state head H); reflexivity).
  rewrite Hzero. replace (0 + 99) with 99 by lia.
  rewrite SP5_memN. exact (SIN_base tn L state head H).
Qed.

Lemma SP6_regN2N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP6N tn L)) 2 = N.of_nat head.
Proof.
  intros. unfold SP6N.
  rewrite (lp_execN_ld_regN_neq tn (SP5N tn L) 3 0 99 2) by lia.
  exact (SP5_regN2N tn L state head H H0).
Qed.

(** ** Stage 7 *)

Lemma SP7_pcN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N -> lp_pc (SP7N tn L) = 43.
Proof.
  intros. unfold SP7N.
  rewrite lp_execN_add_pc, (SP6_pcN tn L state head H H0).
  reflexivity.
Qed.

Lemma SP7_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP7N tn L) = false.
Proof.
  intros. unfold SP7N. rewrite lp_execN_add_halted.
  exact (SP6_haltedN tn L state head H).
Qed.

Lemma SP7_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP7N tn L)) = 16.
Proof.
  intros. unfold SP7N. rewrite lp_execN_reg_length.
  exact (SP6_lenN tn L state head H).
Qed.

Lemma SP7_memN : forall tn L, lp_mem (SP7N tn L) = lp_mem L.
Proof.
  intros. unfold SP7N. rewrite literal_lp_memN_pADD, SP6_memN.
  reflexivity.
Qed.

Lemma SP7_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP7N tn L)).
Proof. intros. rewrite SP7_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP7_regN3N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP7N tn L)) 3 =
    mod32N (N.add (N.of_nat tape_lo) (N.of_nat head)).
Proof.
  intros. unfold SP7N.
  rewrite (lp_execN_add_regN_eq tn (SP6N tn L) 3 3 2)
    by (rewrite (SP6_lenN tn L state head H); lia).
  rewrite (SP6_regN3N tn L state head H H0).
  rewrite (SP6_regN2N tn L state head H H0).
  reflexivity.
Qed.

(** ** Stage 8 *)

Lemma SP8_pcN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N -> lp_pc (SP8N tn L) = 44.
Proof.
  intros. unfold SP8N.
  rewrite lp_execN_ld_pc, (SP7_pcN tn L state head H H0).
  reflexivity.
Qed.

Lemma SP8_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP8N tn L) = false.
Proof.
  intros. unfold SP8N. rewrite lp_execN_ld_halted.
  exact (SP7_haltedN tn L state head H).
Qed.

Lemma SP8_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP8N tn L)) = 16.
Proof.
  intros. unfold SP8N. rewrite lp_execN_reg_length.
  exact (SP7_lenN tn L state head H).
Qed.

Lemma SP8_memN : forall tn L, lp_mem (SP8N tn L) = lp_mem L.
Proof.
  intros. unfold SP8N. rewrite literal_lp_memN_pLD, SP7_memN.
  reflexivity.
Qed.

Lemma SP8_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP8N tn L)).
Proof. intros. rewrite SP8_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP8_regN4N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP8N tn L)) 4 =
    word_payload (mem_getN tn (lp_mem L)
      (N.to_nat (mod32N (N.add (N.of_nat tape_lo) (N.of_nat head))))).
Proof.
  intros. unfold SP8N.
  rewrite (lp_execN_ld_regN_eq tn (SP7N tn L) 4 3 0)
    by (rewrite (SP7_lenN tn L state head H); lia).
  change (word_payload
    (mem_getN tn (lp_mem (SP7N tn L)) (lget_reg (lp_reg (SP7N tn L)) 3 + 0)) =
    word_payload (mem_getN tn (lp_mem L)
      (N.to_nat (mod32N (N.add (N.of_nat tape_lo) (N.of_nat head)))))).
  replace (lget_reg (lp_reg (SP7N tn L)) 3 + 0)
    with (lget_reg (lp_reg (SP7N tn L)) 3) by lia.
  unfold lget_reg. rewrite (SP7_regN3N tn L state head H H0).
  rewrite SP7_memN. reflexivity.
Qed.

(** ** Stages 9-11 *)

Lemma SP9_pcN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N -> lp_pc (SP9N tn L) = 45.
Proof.
  intros. unfold SP9N.
  rewrite lp_execN_movi_pc, (SP8_pcN tn L state head H H0).
  reflexivity.
Qed.

Lemma SP9_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP9N tn L) = false.
Proof.
  intros. unfold SP9N. rewrite lp_execN_movi_halted.
  exact (SP8_haltedN tn L state head H).
Qed.

Lemma SP9_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP9N tn L)) = 16.
Proof.
  intros. unfold SP9N. rewrite lp_execN_reg_length.
  exact (SP8_lenN tn L state head H).
Qed.

Lemma SP10_pcN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N -> lp_pc (SP10N tn L) = 46.
Proof.
  intros. unfold SP10N.
  rewrite lp_execN_movi_pc, (SP9_pcN tn L state head H H0).
  reflexivity.
Qed.

Lemma SP10_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP10N tn L) = false.
Proof.
  intros. unfold SP10N. rewrite lp_execN_movi_halted.
  exact (SP9_haltedN tn L state head H).
Qed.

Lemma SP10_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP10N tn L)) = 16.
Proof.
  intros. unfold SP10N. rewrite lp_execN_reg_length.
  exact (SP9_lenN tn L state head H).
Qed.

Lemma SP11_pcN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N -> lp_pc (SP11N tn L) = 47.
Proof.
  intros. unfold SP11N.
  rewrite lp_execN_movi_pc, (SP10_pcN tn L state head H H0).
  reflexivity.
Qed.

Lemma SP11_haltedN :
  forall tn L state head, StepInvN tn L state head ->
    lp_halted (SP11N tn L) = false.
Proof.
  intros. unfold SP11N. rewrite lp_execN_movi_halted.
  exact (SP10_haltedN tn L state head H).
Qed.

Lemma SP11_lenN :
  forall tn L state head, StepInvN tn L state head ->
    List.length (lp_reg (SP11N tn L)) = 16.
Proof.
  intros. unfold SP11N. rewrite lp_execN_reg_length.
  exact (SP10_lenN tn L state head H).
Qed.

Lemma SP11_regN1N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 1 = N.of_nat state.
Proof.
  intros. unfold SP11N, SP10N, SP9N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 1) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 6 184 1) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 5 104 1) by lia.
  unfold SP8N. rewrite (lp_execN_ld_regN_neq tn _ 4 3 0 1) by lia.
  unfold SP7N, SP6N. rewrite (lp_execN_add_regN_neq tn _ 3 3 2 1) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 3 0 99 1) by lia.
  unfold SP5N. rewrite (lp_execN_ld_regN_neq tn _ 2 0 101 1) by lia.
  exact (SP4_regN1N tn L state head H H0).
Qed.

Lemma SP11_regN2N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 2 = N.of_nat head.
Proof.
  intros. unfold SP11N, SP10N, SP9N, SP8N, SP7N, SP6N, SP5N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 2) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 6 184 2) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 5 104 2) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 4 3 0 2) by lia.
  rewrite (lp_execN_add_regN_neq tn _ 3 3 2 2) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 3 0 99 2) by lia.
  exact (SP5_regN2N tn L state head H H0).
Qed.

Lemma SP11_regN3N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 3 =
    mod32N (N.add (N.of_nat tape_lo) (N.of_nat head)).
Proof.
  intros. unfold SP11N, SP10N, SP9N, SP8N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 3) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 6 184 3) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 5 104 3) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 4 3 0 3) by lia.
  exact (SP7_regN3N tn L state head H H0).
Qed.

Lemma SP11_regN4N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 4 =
    word_payload (mem_getN tn (lp_mem L)
      (N.to_nat (mod32N (N.add (N.of_nat tape_lo) (N.of_nat head))))).
Proof.
  intros. unfold SP11N, SP10N, SP9N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 4) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 6 184 4) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 5 104 4) by lia.
  exact (SP8_regN4N tn L state head H H0).
Qed.

Lemma SP11_regN5N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 5 = 104%N.
Proof.
  intros. unfold SP11N, SP10N, SP9N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 5) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 6 184 5) by lia.
  rewrite (lp_execN_movi_regN_eq tn _ 5 104)
    by (rewrite (SP8_lenN tn L state head H); lia).
  reflexivity.
Qed.

Lemma SP11_regN6N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 6 = 184%N.
Proof.
  intros. unfold SP11N, SP10N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 6) by lia.
  rewrite (lp_execN_movi_regN_eq tn _ 6 184)
    by (rewrite (SP9_lenN tn L state head H); lia).
  reflexivity.
Qed.

Lemma SP11_regN8N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 8 = 0%N.
Proof.
  intros. unfold SP11N.
  rewrite (lp_execN_movi_regN_eq tn _ 8 0)
    by (rewrite (SP10_lenN tn L state head H); lia).
  reflexivity.
Qed.

Lemma SP9_memN : forall tn L, lp_mem (SP9N tn L) = lp_mem L.
Proof.
  intros. unfold SP9N. rewrite literal_lp_memN_pMOVI, SP8_memN.
  reflexivity.
Qed.

Lemma SP10_memN : forall tn L, lp_mem (SP10N tn L) = lp_mem L.
Proof.
  intros. unfold SP10N. rewrite literal_lp_memN_pMOVI, SP9_memN.
  reflexivity.
Qed.

Lemma SP11_memN : forall tn L, lp_mem (SP11N tn L) = lp_mem L.
Proof.
  intros. unfold SP11N. rewrite literal_lp_memN_pMOVI, SP10_memN.
  reflexivity.
Qed.

Lemma SP9_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP9N tn L)).
Proof. intros. rewrite SP9_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP10_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP10N tn L)).
Proof. intros. rewrite SP10_memN. exact (SIN_code tn L state head H). Qed.

Lemma SP11_codeN :
  forall tn L state head, StepInvN tn L state head ->
    CodeOKmN tn (lp_mem (SP11N tn L)).
Proof. intros. rewrite SP11_memN. exact (SIN_code tn L state head H). Qed.

(** ** Step identities *)

Lemma SP6_stepN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_stepN tn (SP5N tn L) = SP6N tn L.
Proof.
  intros. unfold lp_stepN, SP6N.
  rewrite (SP5_pcN tn L state head H H0),
    (SP5_codeN tn L state head H 41 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP7_stepN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_stepN tn (SP6N tn L) = SP7N tn L.
Proof.
  intros. unfold lp_stepN, SP7N.
  rewrite (SP6_pcN tn L state head H H0),
    (SP6_codeN tn L state head H 42 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP8_stepN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_stepN tn (SP7N tn L) = SP8N tn L.
Proof.
  intros. unfold lp_stepN, SP8N.
  rewrite (SP7_pcN tn L state head H H0),
    (SP7_codeN tn L state head H 43 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP9_stepN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_stepN tn (SP8N tn L) = SP9N tn L.
Proof.
  intros. unfold lp_stepN, SP9N.
  rewrite (SP8_pcN tn L state head H H0),
    (SP8_codeN tn L state head H 44 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP10_stepN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_stepN tn (SP9N tn L) = SP10N tn L.
Proof.
  intros. unfold lp_stepN, SP10N.
  rewrite (SP9_pcN tn L state head H H0),
    (SP9_codeN tn L state head H 45 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP11_stepN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_stepN tn (SP10N tn L) = SP11N tn L.
Proof.
  intros. unfold lp_stepN, SP11N.
  rewrite (SP10_pcN tn L state head H H0),
    (SP10_codeN tn L state head H 46 ltac:(lia)).
  reflexivity.
Qed.

Print Assumptions SP11_regN4N.
Print Assumptions SP11_stepN.

(** ** The eleven-step run *)

Lemma step_prelude_runN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_runN tn 11 L = SP11N tn L /\
    lp_pc (SP11N tn L) = 47 /\
    lget_regN (lp_reg (SP11N tn L)) 1 = N.of_nat state /\
    lget_regN (lp_reg (SP11N tn L)) 2 = N.of_nat head /\
    lget_regN (lp_reg (SP11N tn L)) 5 = 104%N /\
    lget_regN (lp_reg (SP11N tn L)) 6 = 184%N /\
    lget_regN (lp_reg (SP11N tn L)) 8 = 0%N.
Proof.
  intros tn L state head H Hhalt.
  assert (Hrun : lp_runN tn 11 L = SP11N tn L).
  { rewrite (lp_run_succN tn 10 L (SIN_halted tn L state head H)).
    rewrite (SP1_stepN tn L state head H).
    rewrite (lp_run_succN tn 9 (SP1N tn L) (SP1_haltedN tn L state head H)).
    rewrite (SP2_stepN tn L state head H).
    rewrite (lp_run_succN tn 8 (SP2N tn L) (SP2_haltedN tn L state head H)).
    rewrite (SP3_stepN tn L state head H).
    rewrite (lp_run_succN tn 7 (SP3N tn L) (SP3_haltedN tn L state head H)).
    rewrite (SP4_stepN tn L state head H Hhalt).
    rewrite (lp_run_succN tn 6 (SP4N tn L) (SP4_haltedN tn L state head H)).
    rewrite (SP5_stepN tn L state head H Hhalt).
    rewrite (lp_run_succN tn 5 (SP5N tn L) (SP5_haltedN tn L state head H)).
    rewrite (SP6_stepN tn L state head H Hhalt).
    rewrite (lp_run_succN tn 4 (SP6N tn L) (SP6_haltedN tn L state head H)).
    rewrite (SP7_stepN tn L state head H Hhalt).
    rewrite (lp_run_succN tn 3 (SP7N tn L) (SP7_haltedN tn L state head H)).
    rewrite (SP8_stepN tn L state head H Hhalt).
    rewrite (lp_run_succN tn 2 (SP8N tn L) (SP8_haltedN tn L state head H)).
    rewrite (SP9_stepN tn L state head H Hhalt).
    rewrite (lp_run_succN tn 1 (SP9N tn L) (SP9_haltedN tn L state head H)).
    rewrite (SP10_stepN tn L state head H Hhalt).
    rewrite (lp_run_succN tn 0 (SP10N tn L) (SP10_haltedN tn L state head H)).
    apply (SP11_stepN tn L state head H Hhalt). }
  split; [exact Hrun|].
  split; [apply (SP11_pcN tn L state head H Hhalt)|].
  split; [apply (SP11_regN1N tn L state head H Hhalt)|].
  split; [apply (SP11_regN2N tn L state head H Hhalt)|].
  split; [apply (SP11_regN5N tn L state head H Hhalt)|].
  split; [apply (SP11_regN6N tn L state head H Hhalt)|].
  apply (SP11_regN8N tn L state head H Hhalt).
Qed.

Print Assumptions step_prelude_runN.

Lemma SP11_regN11_genN :
  forall tn L, lget_regN (lp_reg (SP11N tn L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros. unfold SP11N, SP10N, SP9N, SP8N, SP7N, SP6N, SP5N, SP4N, SP3N, SP2N, SP1N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 11) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 6 184 11) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 5 104 11) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 4 3 0 11) by lia.
  rewrite (lp_execN_add_regN_neq tn _ 3 3 2 11) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 3 0 99 11) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 2 0 101 11) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 1 0 100 11) by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 1 0 102 11) by lia.
  reflexivity.
Qed.

Lemma SP11_regN0_genN :
  forall tn L, lget_regN (lp_reg (SP11N tn L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros. unfold SP11N, SP10N, SP9N, SP8N, SP7N, SP6N, SP5N, SP4N, SP3N, SP2N, SP1N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 0) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 6 184 0) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 5 104 0) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 4 3 0 0) by lia.
  rewrite (lp_execN_add_regN_neq tn _ 3 3 2 0) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 3 0 99 0) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 2 0 101 0) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 1 0 100 0) by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 1 0 102 0) by lia.
  reflexivity.
Qed.

Lemma SP11_regN15_genN :
  forall tn L, lget_regN (lp_reg (SP11N tn L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros. unfold SP11N, SP10N, SP9N, SP8N, SP7N, SP6N, SP5N, SP4N, SP3N, SP2N, SP1N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 15) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 6 184 15) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 5 104 15) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 4 3 0 15) by lia.
  rewrite (lp_execN_add_regN_neq tn _ 3 3 2 15) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 3 0 99 15) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 2 0 101 15) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 1 0 100 15) by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 1 0 102 15) by lia.
  reflexivity.
Qed.

Lemma SP11_outN : forall tn L, lp_out (SP11N tn L) = lp_out L.
Proof.
  intros. unfold SP11N, SP10N, SP9N, SP8N, SP7N, SP6N, SP5N, SP4N, SP3N, SP2N, SP1N.
  cbn. reflexivity.
Qed.

Lemma SP11_regN13_genN :
  forall tn L, lget_regN (lp_reg (SP11N tn L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros. unfold SP11N, SP10N, SP9N, SP8N, SP7N, SP6N, SP5N, SP4N, SP3N, SP2N, SP1N.
  rewrite (lp_execN_movi_regN_neq tn _ 8 0 13) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 6 184 13) by lia.
  rewrite (lp_execN_movi_regN_neq tn _ 5 104 13) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 4 3 0 13) by lia.
  rewrite (lp_execN_add_regN_neq tn _ 3 3 2 13) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 3 0 99 13) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 2 0 101 13) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 1 0 100 13) by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 1 0 102 13) by lia.
  reflexivity.
Qed.
