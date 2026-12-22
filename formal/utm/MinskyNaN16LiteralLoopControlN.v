(** * Tape-size-parameterized run100 control steps

    The [lp_execN] mirrors of the pc 32..33 counter decrement and branch
    lemmas in [MinskyNaN16LiteralLoopControl], together with the N
    call-state projections used by the loop frame. *)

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
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralExecN
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralActionPreludeN.

Definition AtCounterN (tn : nat) (L : LPState) (n : nat) : Prop :=
  lp_pc L = 32 /\
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  CodeOKmN tn (lp_mem L) /\
  lget_regN (lp_reg L) 11 = N.of_nat n /\
  lget_regN (lp_reg L) 13 = 1%N.

Lemma AtCounterN_pc :
  forall tn L n, AtCounterN tn L n -> lp_pc L = 32.
Proof. intros tn L n H. exact (proj1 H). Qed.

Lemma AtCounterN_halted :
  forall tn L n, AtCounterN tn L n -> lp_halted L = false.
Proof. intros tn L n H. exact (proj1 (proj2 H)). Qed.

Lemma AtCounterN_length :
  forall tn L n, AtCounterN tn L n -> List.length (lp_reg L) = 16.
Proof. intros tn L n H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma AtCounterN_code :
  forall tn L n, AtCounterN tn L n ->
    forall pc, pc < 99 ->
      decode_word_p (mem_getN tn (lp_mem L) pc) =
      nth_error fixture_prog_full pc.
Proof.
  intros tn L n H. exact (proj1 (proj2 (proj2 (proj2 H)))).
Qed.

Lemma AtCounterN_regN11 :
  forall tn L n, AtCounterN tn L n ->
    lget_regN (lp_reg L) 11 = N.of_nat n.
Proof.
  intros tn L n H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))).
Qed.

Lemma AtCounterN_regN13 :
  forall tn L n, AtCounterN tn L n ->
    lget_regN (lp_reg L) 13 = 1%N.
Proof.
  intros tn L n H.
  exact (proj2 (proj2 (proj2 (proj2 (proj2 H))))).
Qed.

Definition SubStateN (tn : nat) (L : LPState) : LPState :=
  lp_execN tn L (pSUB 11 11 13).

Definition TestStateN (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (SubStateN tn L) (pJMP pNE 31).

Definition CallStateN (tn : nat) (L : LPState) : LPState :=
  lp_execN tn L (pCALL 36).

Lemma lp_execN_call_pc :
  forall tn L t, lp_pc (lp_execN tn L (pCALL t)) = t.
Proof. reflexivity. Qed.

Lemma lp_execN_call_halted :
  forall tn L t,
    lp_halted (lp_execN tn L (pCALL t)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_call_mem :
  forall tn L t, lp_mem (lp_execN tn L (pCALL t)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_execN_call_regN_eq :
  forall tn L t i, i = 15 -> List.length (lp_reg L) = 16 ->
    lget_regN (lp_reg (lp_execN tn L (pCALL t))) i =
    N.of_nat (S (lp_pc L)).
Proof.
  intros tn L t i Hi Hlen. subst i.
  change (lget_regN (lset_word (lp_reg L) 15
    (N.of_nat (S (lp_pc L)))) 15 = N.of_nat (S (lp_pc L))).
  apply lget_regN_lset_word_eq. lia.
Qed.

Lemma lp_execN_call_regN_neq :
  forall tn L t i, i <> 15 ->
    lget_regN (lp_reg (lp_execN tn L (pCALL t))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros tn L t i Hi.
  change (lget_regN (lset_word (lp_reg L) 15
    (N.of_nat (S (lp_pc L)))) i = lget_regN (lp_reg L) i).
  apply lget_regN_lset_word_neq. exact Hi.
Qed.

Lemma SubStateN_pc :
  forall tn L n, AtCounterN tn L n -> lp_pc (SubStateN tn L) = 33.
Proof.
  intros. unfold SubStateN. rewrite lp_execN_sub_pc.
  rewrite (AtCounterN_pc tn L n H). reflexivity.
Qed.

Lemma SubStateN_halted :
  forall tn L n, AtCounterN tn L n -> lp_halted (SubStateN tn L) = false.
Proof.
  intros. unfold SubStateN. rewrite lp_execN_sub_halted.
  exact (AtCounterN_halted tn L n H).
Qed.

Lemma SubStateN_regN11 :
  forall tn L n, AtCounterN tn L n ->
    lget_regN (lp_reg (SubStateN tn L)) 11 =
    sub32N (N.of_nat n) 1%N.
Proof.
  intros. unfold SubStateN.
  rewrite (lp_execN_sub_regN_eq tn L 11 11 13)
    by (rewrite (AtCounterN_length tn L n H); lia).
  rewrite (AtCounterN_regN11 tn L n H).
  rewrite (AtCounterN_regN13 tn L n H).
  reflexivity.
Qed.

Lemma SubStateN_regN13 :
  forall tn L n, AtCounterN tn L n ->
    lget_regN (lp_reg (SubStateN tn L)) 13 = 1%N.
Proof.
  intros. unfold SubStateN.
  rewrite (lp_execN_sub_regN_neq tn L 11 11 13 13) by lia.
  exact (AtCounterN_regN13 tn L n H).
Qed.

Lemma SubStateN_mem :
  forall tn L, lp_mem (SubStateN tn L) = lp_mem L.
Proof. intros. unfold SubStateN. apply lp_execN_sub_mem. Qed.

Lemma SubStateN_out :
  forall tn L, lp_out (SubStateN tn L) = lp_out L.
Proof. intros. unfold SubStateN. reflexivity. Qed.

Lemma SubStateN_length :
  forall tn L n, AtCounterN tn L n ->
    List.length (lp_reg (SubStateN tn L)) = 16.
Proof.
  intros. unfold SubStateN. rewrite lp_execN_reg_length.
  exact (AtCounterN_length tn L n H).
Qed.

Lemma TestStateN_pc :
  forall tn L n, AtCounterN tn L n -> lp_pc (TestStateN tn L) =
    (if pred_passes (pred_nat pNE)
       (pack_k
          (N.eqb (sub32N (N.of_nat n) 1%N) 0%N)
          (N.ltb (N.of_nat n) 1%N))
     then 31 else 34).
Proof.
  intros. unfold TestStateN. rewrite lp_execN_jmp_pc.
  rewrite (SubStateN_pc tn L n H).
  unfold SubStateN. rewrite lp_execN_sub_k.
  rewrite (AtCounterN_regN11 tn L n H).
  rewrite (AtCounterN_regN13 tn L n H).
  reflexivity.
Qed.

Lemma TestStateN_halted :
  forall tn L n, AtCounterN tn L n -> lp_halted (TestStateN tn L) = false.
Proof.
  intros. unfold TestStateN. rewrite lp_execN_jmp_halted.
  exact (SubStateN_halted tn L n H).
Qed.

Lemma TestStateN_mem :
  forall tn L, lp_mem (TestStateN tn L) = lp_mem L.
Proof.
  intros. unfold TestStateN. rewrite literal_lp_memN_pJMP, SubStateN_mem.
  reflexivity.
Qed.

Lemma TestStateN_out :
  forall tn L, lp_out (TestStateN tn L) = lp_out L.
Proof.
  intros. unfold TestStateN. rewrite lp_execN_jmp_out, SubStateN_out.
  reflexivity.
Qed.

Lemma TestStateN_regN13 :
  forall tn L n, AtCounterN tn L n ->
    lget_regN (lp_reg (TestStateN tn L)) 13 = 1%N.
Proof.
  intros. unfold TestStateN. rewrite lp_execN_jmp_regN.
  apply (SubStateN_regN13 tn L n H).
Qed.

Lemma TestStateN_regN15 :
  forall tn L n, AtCounterN tn L n ->
    lget_regN (lp_reg (TestStateN tn L)) 15 =
    lget_regN (lp_reg L) 15.
Proof.
  intros. unfold TestStateN. rewrite lp_execN_jmp_regN.
  unfold SubStateN.
  rewrite (lp_execN_sub_regN_neq tn L 11 11 13 15) by lia.
  reflexivity.
Qed.

Lemma SubStateN_step :
  forall tn L n, AtCounterN tn L n -> lp_stepN tn L = SubStateN tn L.
Proof.
  intros tn L n H. unfold lp_stepN, SubStateN.
  rewrite (AtCounterN_pc tn L n H).
  rewrite (AtCounterN_code tn L n H 32 ltac:(lia)).
  reflexivity.
Qed.

Lemma TestStateN_step :
  forall tn L n, AtCounterN tn L n ->
    lp_stepN tn (SubStateN tn L) = TestStateN tn L.
Proof.
  intros tn L n H. unfold lp_stepN, TestStateN.
  rewrite (SubStateN_pc tn L n H).
  rewrite (SubStateN_mem tn L).
  rewrite (AtCounterN_code tn L n H 33 ltac:(lia)).
  reflexivity.
Qed.

Lemma loop_sub_jmp_zeroN :
  forall tn L, AtCounterN tn L 1 ->
    lp_runN tn 2 L = TestStateN tn L /\
    lp_pc (TestStateN tn L) = 34 /\
    lp_halted (TestStateN tn L) = false /\
    lget_regN (lp_reg (TestStateN tn L)) 11 = 0%N /\
    lp_mem (TestStateN tn L) = lp_mem L.
Proof.
  intros tn L H.
  assert (Hrun : lp_runN tn 2 L = TestStateN tn L).
  { rewrite (lp_run_succN tn 1 L (AtCounterN_halted tn L 1 H)).
    rewrite (SubStateN_step tn L 1 H).
    rewrite (lp_run_succN tn 0 (SubStateN tn L)
      (SubStateN_halted tn L 1 H)).
    apply (TestStateN_step tn L 1 H). }
  split; [exact Hrun|].
  split.
  - rewrite (TestStateN_pc tn L 1 H).
    replace (N.of_nat 1) with 1%N by reflexivity.
    rewrite sub32N_one_one.
    reflexivity.
  - split.
    + apply (TestStateN_halted tn L 1 H).
    + split.
      * unfold TestStateN. rewrite lp_execN_jmp_regN.
        rewrite (SubStateN_regN11 tn L 1 H).
        replace (N.of_nat 1) with 1%N by reflexivity.
        rewrite sub32N_one_one.
        reflexivity.
      * apply (TestStateN_mem tn L).
Qed.

Lemma loop_sub_jmp_succN :
  forall tn L n, 0 < n -> S n < 2 ^ 32 -> AtCounterN tn L (S n) ->
    lp_runN tn 2 L = TestStateN tn L /\
    lp_pc (TestStateN tn L) = 31 /\
    lp_halted (TestStateN tn L) = false /\
    lget_regN (lp_reg (TestStateN tn L)) 11 = N.of_nat n /\
    lp_mem (TestStateN tn L) = lp_mem L.
Proof.
  intros tn L n Hpos Hlt H.
  assert (Hrun : lp_runN tn 2 L = TestStateN tn L).
  { rewrite (lp_run_succN tn 1 L (AtCounterN_halted tn L (S n) H)).
    rewrite (SubStateN_step tn L (S n) H).
    rewrite (lp_run_succN tn 0 (SubStateN tn L)
      (SubStateN_halted tn L (S n) H)).
    apply (TestStateN_step tn L (S n) H). }
  assert (Hsub : sub32N (N.of_nat (S n)) 1%N = N.of_nat (S n - 1)).
  { apply (sub32N_pred (S n)); lia. }
  split; [exact Hrun|].
  split.
  - rewrite (TestStateN_pc tn L (S n) H).
    rewrite Hsub.
    replace (S n - 1) with n by lia.
    assert (Heqb : N.eqb (N.of_nat n) 0%N = false).
    { apply N.eqb_neq. intro E.
      apply (f_equal N.to_nat) in E.
      rewrite Nat2N.id in E. cbn in E. lia. }
    rewrite Heqb.
    destruct (N.ltb (N.of_nat (S n)) 1%N) eqn:E.
    + apply N.ltb_lt in E.
      apply N_lt_to_nat_lt in E.
      rewrite Nat2N.id in E. cbn in E. lia.
    + reflexivity.
  - split.
    + apply (TestStateN_halted tn L (S n) H).
    + split.
      * unfold TestStateN. rewrite lp_execN_jmp_regN.
        rewrite (SubStateN_regN11 tn L (S n) H).
        rewrite Hsub.
        replace (S n - 1) with n by lia. reflexivity.
      * apply (TestStateN_mem tn L).
Qed.

Definition AtCallTN (tn : nat) (L : LPState) : Prop :=
  lp_pc L = 31 /\
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  CodeOKmN tn (lp_mem L).

Lemma AtCallTN_pc : forall tn L, AtCallTN tn L -> lp_pc L = 31.
Proof. intros tn L H. exact (proj1 H). Qed.

Lemma AtCallTN_halted : forall tn L, AtCallTN tn L -> lp_halted L = false.
Proof. intros tn L H. exact (proj1 (proj2 H)). Qed.

Lemma AtCallTN_length :
  forall tn L, AtCallTN tn L -> List.length (lp_reg L) = 16.
Proof. intros tn L H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma AtCallTN_code :
  forall tn L, AtCallTN tn L ->
    forall pc, pc < 99 ->
      decode_word_p (mem_getN tn (lp_mem L) pc) =
      nth_error fixture_prog_full pc.
Proof. intros tn L H. exact (proj2 (proj2 (proj2 H))). Qed.

Lemma CallStateN_pc :
  forall tn L, lp_pc (CallStateN tn L) = 36.
Proof. intros. unfold CallStateN. apply lp_execN_call_pc. Qed.

Lemma CallStateN_halted :
  forall tn L, AtCallTN tn L -> lp_halted (CallStateN tn L) = false.
Proof.
  intros tn L H. unfold CallStateN. rewrite lp_execN_call_halted.
  exact (AtCallTN_halted tn L H).
Qed.

Lemma CallStateN_regN15 :
  forall tn L, AtCallTN tn L ->
    lget_regN (lp_reg (CallStateN tn L)) 15 = N.of_nat 32.
Proof.
  intros tn L H. unfold CallStateN.
  rewrite (lp_execN_call_regN_eq tn L 36 15 eq_refl
    (AtCallTN_length tn L H)).
  rewrite (AtCallTN_pc tn L H). reflexivity.
Qed.

Lemma CallStateN_regN11 :
  forall tn L,
    lget_regN (lp_reg (CallStateN tn L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros tn L. unfold CallStateN.
  apply (lp_execN_call_regN_neq tn L 36 11). lia.
Qed.

Lemma CallStateN_mem :
  forall tn L, lp_mem (CallStateN tn L) = lp_mem L.
Proof. intros. unfold CallStateN. apply lp_execN_call_mem. Qed.

Lemma CallStateN_step :
  forall tn L, AtCallTN tn L -> lp_stepN tn L = CallStateN tn L.
Proof.
  intros tn L H. unfold lp_stepN, CallStateN.
  rewrite (AtCallTN_pc tn L H).
  rewrite (AtCallTN_code tn L H 31 ltac:(lia)).
  reflexivity.
Qed.

Lemma loop_call_runN :
  forall tn L, AtCallTN tn L -> lp_runN tn 1 L = CallStateN tn L.
Proof.
  intros tn L H.
  rewrite (lp_run_succN tn 0 L (AtCallTN_halted tn L H)).
  apply (CallStateN_step tn L H).
Qed.

Lemma TestStateN_codeN :
  forall tn L n, AtCounterN tn L n ->
    CodeOKmN tn (lp_mem (TestStateN tn L)).
Proof.
  intros tn L n H pc Hpc.
  rewrite (TestStateN_mem tn L).
  apply (AtCounterN_code tn L n H). exact Hpc.
Qed.

Lemma TestStateN_AtCallTN :
  forall tn L n, 0 < n -> AtCounterN tn L (S n) ->
    lp_pc (TestStateN tn L) = 31 -> AtCallTN tn (TestStateN tn L).
Proof.
  intros tn L n Hpos H Hpc.
  split; [exact Hpc|].
  split.
  - apply (TestStateN_halted tn L (S n) H).
  - split.
    + unfold TestStateN. rewrite lp_execN_reg_length.
      unfold SubStateN. rewrite lp_execN_reg_length.
      exact (AtCounterN_length tn L (S n) H).
    + apply (TestStateN_codeN tn L (S n) H).
Qed.

Print Assumptions loop_sub_jmp_zeroN.
Print Assumptions loop_sub_jmp_succN.
Print Assumptions loop_call_runN.
