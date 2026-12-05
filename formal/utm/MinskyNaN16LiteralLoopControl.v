(** * Literal run100 control steps

    The 100-iteration driver is

      pc 31: CALL 36
      pc 32: SUB 11 11 13
      pc 33: JMP pNE 31
      pc 34: LD 15 0 103
      pc 35: RET

    This module proves the counter decrement and branch at pc 32..33
    for an arbitrary state that satisfies the code/length/register
    invariant.  The step body itself is still supplied by the caller. *)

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
  MinskyChartEncoding MinskyNaN16Universality MinskyNaN16LiteralScan.

Definition CodeOK (L : LPState) : Prop :=
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem L) pc) = nth_error fixture_prog_full pc.

Definition AtCounter (L : LPState) (n : nat) : Prop :=
  lp_pc L = 32 /\
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  CodeOK L /\
  lget_regN (lp_reg L) 11 = N.of_nat n /\
  lget_regN (lp_reg L) 13 = 1%N.

Lemma AtCounter_pc :
  forall L n, AtCounter L n -> lp_pc L = 32.
Proof. intros L n H. exact (proj1 H). Qed.

Lemma AtCounter_halted :
  forall L n, AtCounter L n -> lp_halted L = false.
Proof. intros L n H. exact (proj1 (proj2 H)). Qed.

Lemma AtCounter_length :
  forall L n, AtCounter L n -> List.length (lp_reg L) = 16.
Proof. intros L n H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma AtCounter_code :
  forall L n, AtCounter L n ->
    forall pc, pc < 99 ->
      decode_word_p (mem_get (lp_mem L) pc) = nth_error fixture_prog_full pc.
Proof. intros L n H. exact (proj1 (proj2 (proj2 (proj2 H)))). Qed.

Lemma AtCounter_regN11 :
  forall L n, AtCounter L n ->
    lget_regN (lp_reg L) 11 = N.of_nat n.
Proof.
  intros L n H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))).
Qed.

Lemma AtCounter_regN13 :
  forall L n, AtCounter L n ->
    lget_regN (lp_reg L) 13 = 1%N.
Proof.
  intros L n H.
  exact (proj2 (proj2 (proj2 (proj2 (proj2 H))))).
Qed.

Definition SubState (L : LPState) : LPState :=
  lp_exec L (pSUB 11 11 13).

Definition TestState (L : LPState) : LPState :=
  lp_exec (SubState L) (pJMP pNE 31).

Definition CallState (L : LPState) : LPState :=
  lp_exec L (pCALL 36).

Lemma lp_exec_call_halted :
  forall L t, lp_halted (lp_exec L (pCALL t)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_exec_call_pc :
  forall L t, lp_pc (lp_exec L (pCALL t)) = t.
Proof. reflexivity. Qed.

Lemma lp_exec_call_mem :
  forall L t, lp_mem (lp_exec L (pCALL t)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_exec_call_regN_eq :
  forall L t i, i = 15 -> List.length (lp_reg L) = 16 ->
    lget_regN (lp_reg (lp_exec L (pCALL t))) i =
    N.of_nat (S (lp_pc L)).
Proof.
  intros L t i Hi Hlen. subst i.
  change (lget_regN (lset_word (lp_reg L) 15
    (N.of_nat (S (lp_pc L)))) 15 = N.of_nat (S (lp_pc L))).
  apply lget_regN_lset_word_eq. lia.
Qed.

Lemma lp_exec_call_regN_neq :
  forall L t i, i <> 15 ->
    lget_regN (lp_reg (lp_exec L (pCALL t))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros L t i Hi.
  change (lget_regN (lset_word (lp_reg L) 15
    (N.of_nat (S (lp_pc L)))) i = lget_regN (lp_reg L) i).
  apply lget_regN_lset_word_neq. exact Hi.
Qed.

Lemma sub32N_pred :
  forall n, 0 < n -> n < 2 ^ 32 ->
    sub32N (N.of_nat n) 1%N = N.of_nat (n - 1).
Proof.
  intros n Hpos Hlt. apply N2Nat.inj.
  rewrite (to_nat_sub32N (N.of_nat n) 1%N).
  - rewrite Nat2N.id. change (N.to_nat 1%N) with 1. lia.
  - apply N_lt_two32_of_nat. rewrite Nat2N.id. exact Hlt.
  - change (N.to_nat 1%N) with 1. rewrite Nat2N.id. lia.
Qed.

Lemma sub32N_one_one : sub32N 1%N 1%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma SubState_pc :
  forall L n, AtCounter L n -> lp_pc (SubState L) = 33.
Proof.
  intros. unfold SubState. rewrite lp_exec_sub_pc.
  rewrite (AtCounter_pc L n H). reflexivity.
Qed.

Lemma SubState_halted :
  forall L n, AtCounter L n -> lp_halted (SubState L) = false.
Proof.
  intros. unfold SubState. rewrite lp_exec_sub_halted.
  exact (AtCounter_halted L n H).
Qed.

Lemma SubState_regN11 :
  forall L n, AtCounter L n ->
    lget_regN (lp_reg (SubState L)) 11 = sub32N (N.of_nat n) 1%N.
Proof.
  intros. unfold SubState.
  rewrite (lp_exec_sub_regN_eq L 11 11 13)
    by (rewrite (AtCounter_length L n H); lia).
  rewrite (AtCounter_regN11 L n H).
  rewrite (AtCounter_regN13 L n H).
  reflexivity.
Qed.

Lemma SubState_regN13 :
  forall L n, AtCounter L n ->
    lget_regN (lp_reg (SubState L)) 13 = 1%N.
Proof.
  intros. unfold SubState.
  rewrite (lp_exec_sub_regN_neq L 11 11 13 13) by lia.
  exact (AtCounter_regN13 L n H).
Qed.

Lemma SubState_mem :
  forall L, lp_mem (SubState L) = lp_mem L.
Proof. intros. unfold SubState. apply lp_exec_sub_mem. Qed.

Lemma SubState_out :
  forall L, lp_out (SubState L) = lp_out L.
Proof. intros. unfold SubState. reflexivity. Qed.

Lemma SubState_length :
  forall L n, AtCounter L n -> List.length (lp_reg (SubState L)) = 16.
Proof.
  intros. unfold SubState. rewrite lp_exec_reg_length.
  exact (AtCounter_length L n H).
Qed.

Lemma TestState_pc :
  forall L n, AtCounter L n -> lp_pc (TestState L) =
    (if pred_passes (pred_nat pNE)
       (pack_k
          (N.eqb (sub32N (N.of_nat n) 1%N) 0%N)
          (N.ltb (N.of_nat n) 1%N))
     then 31 else 34).
Proof.
  intros. unfold TestState. rewrite lp_exec_jmp_pc.
  rewrite (SubState_pc L n H).
  unfold SubState. rewrite lp_exec_sub_k.
  rewrite (AtCounter_regN11 L n H).
  rewrite (AtCounter_regN13 L n H).
  reflexivity.
Qed.

Lemma TestState_halted :
  forall L n, AtCounter L n -> lp_halted (TestState L) = false.
Proof.
  intros. unfold TestState. rewrite lp_exec_jmp_halted.
  exact (SubState_halted L n H).
Qed.

Lemma TestState_mem :
  forall L, lp_mem (TestState L) = lp_mem L.
Proof.
  intros. unfold TestState. rewrite literal_lp_mem_pJMP, SubState_mem.
  reflexivity.
Qed.

Lemma TestState_out :
  forall L, lp_out (TestState L) = lp_out L.
Proof.
  intros. unfold TestState. rewrite lp_exec_jmp_out, SubState_out. reflexivity.
Qed.

Lemma TestState_regN13 :
  forall L n, AtCounter L n ->
    lget_regN (lp_reg (TestState L)) 13 = 1%N.
Proof.
  intros. unfold TestState. rewrite lp_exec_jmp_regN.
  apply (SubState_regN13 L n H).
Qed.

Lemma TestState_regN15 :
  forall L n, AtCounter L n ->
    lget_regN (lp_reg (TestState L)) 15 =
    lget_regN (lp_reg L) 15.
Proof.
  intros. unfold TestState. rewrite lp_exec_jmp_regN.
  unfold SubState. rewrite (lp_exec_sub_regN_neq L 11 11 13 15) by lia.
  reflexivity.
Qed.

Lemma SubState_step :
  forall L n, AtCounter L n -> lp_step L = SubState L.
Proof.
  intros L n H. unfold lp_step, SubState.
  rewrite (AtCounter_pc L n H).
  rewrite (AtCounter_code L n H 32 ltac:(lia)).
  reflexivity.
Qed.

Lemma TestState_step :
  forall L n, AtCounter L n -> lp_step (SubState L) = TestState L.
Proof.
  intros L n H. unfold lp_step, TestState.
  rewrite (SubState_pc L n H).
  rewrite (SubState_mem L).
  rewrite (AtCounter_code L n H 33 ltac:(lia)).
  reflexivity.
Qed.

Lemma loop_sub_jmp_zero :
  forall L, AtCounter L 1 ->
    lp_run 2 L = TestState L /\
    lp_pc (TestState L) = 34 /\
    lp_halted (TestState L) = false /\
    lget_regN (lp_reg (TestState L)) 11 = 0%N /\
    lp_mem (TestState L) = lp_mem L.
Proof.
  intros L H.
  assert (Hrun : lp_run 2 L = TestState L).
  { rewrite (lp_run_succ 1 L (AtCounter_halted L 1 H)).
    rewrite (SubState_step L 1 H).
    rewrite (lp_run_succ 0 (SubState L) (SubState_halted L 1 H)).
    apply (TestState_step L 1 H). }
  split; [exact Hrun|].
  split.
  - rewrite (TestState_pc L 1 H).
    replace (N.of_nat 1) with 1%N by reflexivity.
    rewrite sub32N_one_one.
    reflexivity.
  - split.
    + apply (TestState_halted L 1 H).
    + split.
      * unfold TestState. rewrite lp_exec_jmp_regN.
        rewrite (SubState_regN11 L 1 H).
        replace (N.of_nat 1) with 1%N by reflexivity.
        rewrite sub32N_one_one.
        reflexivity.
      * apply (TestState_mem L).
Qed.

Lemma loop_sub_jmp_succ :
  forall L n, 0 < n -> S n < 2 ^ 32 -> AtCounter L (S n) ->
    lp_run 2 L = TestState L /\
    lp_pc (TestState L) = 31 /\
    lp_halted (TestState L) = false /\
    lget_regN (lp_reg (TestState L)) 11 = N.of_nat n /\
    lp_mem (TestState L) = lp_mem L.
Proof.
  intros L n Hpos Hlt H.
  assert (Hrun : lp_run 2 L = TestState L).
  { rewrite (lp_run_succ 1 L (AtCounter_halted L (S n) H)).
    rewrite (SubState_step L (S n) H).
    rewrite (lp_run_succ 0 (SubState L) (SubState_halted L (S n) H)).
    apply (TestState_step L (S n) H). }
  assert (Hsub : sub32N (N.of_nat (S n)) 1%N = N.of_nat (S n - 1)).
  { apply (sub32N_pred (S n)); lia. }
  split; [exact Hrun|].
  split.
  - rewrite (TestState_pc L (S n) H).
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
    + apply (TestState_halted L (S n) H).
    + split.
      * unfold TestState. rewrite lp_exec_jmp_regN.
        rewrite (SubState_regN11 L (S n) H).
        rewrite Hsub.
        replace (S n - 1) with n by lia. reflexivity.
      * apply (TestState_mem L).
Qed.

Definition AtCall (L : LPState) : Prop :=
  lp_pc L = 31 /\
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  CodeOK L.

Lemma AtCall_pc : forall L, AtCall L -> lp_pc L = 31.
Proof. intros L H. exact (proj1 H). Qed.

Lemma AtCall_halted : forall L, AtCall L -> lp_halted L = false.
Proof. intros L H. exact (proj1 (proj2 H)). Qed.

Lemma AtCall_length : forall L, AtCall L -> List.length (lp_reg L) = 16.
Proof. intros L H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma AtCall_code : forall L, AtCall L ->
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem L) pc) = nth_error fixture_prog_full pc.
Proof. intros L H. exact (proj2 (proj2 (proj2 H))). Qed.

Lemma CallState_pc :
  forall L, lp_pc (CallState L) = 36.
Proof. intros. unfold CallState. reflexivity. Qed.

Lemma CallState_halted :
  forall L, AtCall L -> lp_halted (CallState L) = false.
Proof.
  intros L H. unfold CallState. rewrite lp_exec_call_halted.
  exact (AtCall_halted L H).
Qed.

Lemma CallState_regN15 :
  forall L, AtCall L ->
    lget_regN (lp_reg (CallState L)) 15 = N.of_nat 32.
Proof.
  intros L H. unfold CallState.
  rewrite (lp_exec_call_regN_eq L 36 15 eq_refl
    (AtCall_length L H)).
  rewrite (AtCall_pc L H). reflexivity.
Qed.

Lemma CallState_regN11 :
  forall L,
    lget_regN (lp_reg (CallState L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros L. unfold CallState.
  apply (lp_exec_call_regN_neq _ 36 11). lia.
Qed.

Lemma CallState_mem :
  forall L, lp_mem (CallState L) = lp_mem L.
Proof. intros. unfold CallState. apply literal_lp_mem_pCALL. Qed.

Lemma CallState_step :
  forall L, AtCall L -> lp_step L = CallState L.
Proof.
  intros L H. unfold lp_step, CallState.
  rewrite (AtCall_pc L H).
  rewrite (AtCall_code L H 31 ltac:(lia)).
  reflexivity.
Qed.

Lemma loop_call_run :
  forall L, AtCall L -> lp_run 1 L = CallState L.
Proof.
  intros L H.
  rewrite (lp_run_succ 0 L (AtCall_halted L H)).
  apply (CallState_step L H).
Qed.

Lemma TestState_code :
  forall L n, AtCounter L n -> CodeOK (TestState L).
Proof.
  intros L n H pc Hpc.
  rewrite (TestState_mem L).
  apply (AtCounter_code L n H). exact Hpc.
Qed.

Lemma TestState_AtCall :
  forall L n, 0 < n -> AtCounter L (S n) ->
    lp_pc (TestState L) = 31 -> AtCall (TestState L).
Proof.
  intros L n Hpos H Hpc.
  split; [exact Hpc|].
  split.
  - apply (TestState_halted L (S n) H).
  - split.
    + unfold TestState. rewrite lp_exec_reg_length.
      unfold SubState. rewrite lp_exec_reg_length.
      exact (AtCounter_length L (S n) H).
    + apply (TestState_code L (S n) H).
Qed.

Definition AtCallN (L : LPState) (n : nat) : Prop :=
  AtCall L /\ lget_regN (lp_reg L) 11 = N.of_nat n.

Lemma TestState_AtCallN :
  forall L n, 0 < n -> S n < 2 ^ 32 -> AtCounter L (S n) ->
    AtCallN (TestState L) n.
Proof.
  intros L n Hpos Hlt H.
  destruct (loop_sub_jmp_succ L n Hpos Hlt H)
    as [Hrun [Hpc [Hhalt [Hr11 Hmem]]]].
  split.
  - apply (TestState_AtCall L n Hpos H Hpc).
  - exact Hr11.
Qed.

Lemma loop_iter_run :
  forall L n,
    0 < n -> S n < 2 ^ 32 -> AtCounter L (S n) ->
    (forall L, AtCallN L n ->
      exists k L', lp_run k (CallState L) = L' /\ AtCounter L' n) ->
    exists k L', lp_run k L = L' /\ AtCounter L' n.
Proof.
  intros L n Hpos Hlt H Hbody.
  destruct (loop_sub_jmp_succ L n Hpos Hlt H)
    as [Hrun2 [Hpc [Hhalt [Hr11 Hmem]]]].
  assert (Hcall : AtCall (TestState L)).
  { apply (TestState_AtCall L n Hpos H Hpc). }
  assert (HcallN : AtCallN (TestState L) n).
  { split; [exact Hcall|exact Hr11]. }
  destruct (Hbody (TestState L) HcallN) as [k [L' [Hbodyrun Hinv]]].
  exists (2 + (1 + k)), L'. split; [|exact Hinv].
  rewrite (lp_run_add 2 (1 + k) L).
  2: { rewrite Hrun2. exact Hhalt. }
  rewrite Hrun2.
  rewrite (lp_run_add 1 k (TestState L)).
  2: { rewrite (loop_call_run (TestState L) Hcall).
       apply (AtCall_halted (TestState L) Hcall). }
  rewrite (loop_call_run (TestState L) Hcall).
  rewrite Hbodyrun. reflexivity.
Qed.

Definition BodyOK : Prop :=
  forall m L, 0 < m -> m < 2 ^ 32 -> AtCallN L m ->
    exists k L', lp_run k (CallState L) = L' /\ AtCounter L' m.

Lemma loop_iters_run :
  forall n L, S n < 2 ^ 32 -> AtCounter L (S n) -> BodyOK ->
    exists k L',
      lp_run k L = L' /\
      lp_pc L' = 34 /\
      lp_halted L' = false /\
      lget_regN (lp_reg L') 11 = 0%N.
Proof.
  induction n as [|n IH]; intros L Hlt H Hbody.
  - destruct (loop_sub_jmp_zero L H)
      as [Hrun [Hpc [Hhalt [Hr11 Hmem]]]].
    exists 2, (TestState L). split; [exact Hrun|].
    split; [exact Hpc|split; [exact Hhalt|exact Hr11]].
  - assert (Hpos : 0 < S n) by lia.
    destruct (loop_iter_run L (S n) Hpos Hlt H
      (fun L0 Hcall => Hbody (S n) L0 ltac:(lia) ltac:(lia) Hcall))
      as [k [L' [Hrun Hinv]]].
    destruct (IH L' ltac:(lia) Hinv Hbody)
      as [k' [L'' [Hrun' [Hpc [Hhalt Hr11]]]]].
    exists (k + k'), L''. split.
    + rewrite (lp_run_add k k' L).
      2: { rewrite Hrun. exact (AtCounter_halted L' (S n) Hinv). }
      rewrite Hrun. exact Hrun'.
    + split; [exact Hpc|split; [exact Hhalt|exact Hr11]].
Qed.

Print Assumptions loop_call_run.
Print Assumptions loop_sub_jmp_zero.
Print Assumptions loop_sub_jmp_succ.
Print Assumptions loop_iter_run.
Print Assumptions loop_iters_run.
