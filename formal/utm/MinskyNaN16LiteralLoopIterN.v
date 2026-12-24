(** * Tape-size-parameterized loop iteration composition

    [ok_runN tn] is the [N] head-bound certificate for the running branch
    of the run100 driver.  [body_iters_runN] folds [body_iter_runN] over
    it; the concrete 100-step certificate is the [tn = 256] instance. *)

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
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralExecN MinskyNaN16LiteralStepPreludeN
  MinskyNaN16LiteralScanGenericN MinskyNaN16LiteralBodyN
  MinskyNaN16LiteralBodyStepN MinskyNaN16LiteralLoopControlN
  MinskyNaN16LiteralLoopFrameN MinskyNaN16LiteralLoopStepN
  MinskyNaN16LiteralLoopHaltN MinskyNaN16LiteralLoopFrame
  MinskyNaN16LiteralLoopStep MinskyNaN16LiteralLoopHalt
  MinskyNaN16LiteralLoopIter.

Definition head_okN (tn : nat) (c : AddressConfig) (K : nat) : bool :=
  (0 <? head_of c K) && (head_of c K + 1 <? tn).

Fixpoint ok_runN (tn : nat) (n : nat) (c : AddressConfig) (K : nat) : bool :=
  match n with
  | 0 => true
  | S k =>
      match find_entry (a_state c) (a_tape c (a_head c)) with
      | Some e =>
          negb (e_halt e) &&
          head_okN tn (address_step_with find_entry c) K &&
          ok_runN tn k (address_step_with find_entry c) K
      | None => false
      end
  end.

Lemma head_okN_true :
  forall tn c K,
    head_okN tn c K = true ->
    0 < head_of c K /\ head_of c K + 1 < tn.
Proof.
  intros tn c K H. unfold head_okN in H.
  rewrite Bool.andb_true_iff in H. destruct H as [H1 H2].
  apply Nat.ltb_lt in H1. apply Nat.ltb_lt in H2. lia.
Qed.

Lemma ok_runN_succ :
  forall tn n c K,
    ok_runN tn (S n) c K = true ->
    exists e,
      find_entry (a_state c) (a_tape c (a_head c)) = Some e /\
      e_halt e = false /\
      head_okN tn (address_step_with find_entry c) K = true /\
      ok_runN tn n (address_step_with find_entry c) K = true.
Proof.
  intros tn n c K H. unfold ok_runN in H.
  destruct (find_entry (a_state c) (a_tape c (a_head c))) as [e|]
    eqn:Hfind; try discriminate.
  rewrite Bool.andb_true_iff in H. destruct H as [H1 H2].
  rewrite Bool.andb_true_iff in H1. destruct H1 as [Hhalt Hhead].
  apply negb_true_iff in Hhalt.
  exists e. split; [reflexivity|].
  split; [exact Hhalt|].
  split; [exact Hhead|exact H2].
Qed.

Theorem body_iters_runN :
  forall tn n L c K head,
    S n < 2 ^ 32 ->
    LoopFrameN tn L c K (S n) head ->
    ok_runN tn n c K = true ->
    exists k X c' head',
      lp_runN tn k L = X /\
      LoopFrameN tn X c' K 1 head' /\
      c' = address_run n address_step_indexed c.
Proof.
  induction n as [|n IH]; intros L c K head Hlt Hfr Hok.
  - exists 0, L, c, head. split; [reflexivity|split; [exact Hfr|]].
    reflexivity.
  - destruct (ok_runN_succ tn n c K Hok) as
      [e [Hfind [Hhalt [Hheadok Hok']]]].
    assert (Hin : In e minsky_entries).
    { eapply fixture_entry_in.
      - exact (lfn_state Hfr).
      - apply (lfn_sym Hfr (a_head c)).
      - exact Hfind. }
    assert (Hnew : head_of (address_step_with find_entry c) K =
        BodyNewHead (e_move e) head).
    { apply (head_of_step c K head e (lfn_ahalted Hfr) Hfind
        (lfn_head_eq Hfr) Hin (lfn_head_pos Hfr)). }
    assert (Hbounds : 0 < BodyNewHead (e_move e) head /\
        BodyNewHead (e_move e) head + 1 < tn).
    { pose proof (head_okN_true tn _ _ Hheadok) as [Hp Hs].
      rewrite Hnew in Hp, Hs. split; assumption. }
    destruct Hbounds as [Hnhpos Hnhsucc].
    destruct (body_iter_runN tn L c K (S n) head e
      ltac:(lia) Hlt Hfr Hfind Hhalt Hnhpos Hnhsucc)
      as [k1 [X1 [Hrun1 Hfr1]]].
    assert (Hlt' : S n < 2 ^ 32) by lia.
    destruct (IH X1 (address_step_with find_entry c) K
      (BodyNewHead (e_move e) head) Hlt' Hfr1 Hok')
      as [k2 [X2 [c2 [head2 [Hrun2 [Hfr2 Hc2]]]]]].
    exists (k1 + k2), X2, c2, head2. split.
    + rewrite (lp_run_addN tn k1 k2 L).
      2: { rewrite Hrun1. exact (lfn_halted Hfr1). }
      rewrite Hrun1. exact Hrun2.
    + split; [exact Hfr2|].
      rewrite Hc2.
      rewrite (address_run_succ n c (lfn_ahalted Hfr)).
      reflexivity.
Qed.

Lemma ok_run_100_initialN :
  ok_runN 256 100 initial_address_config 128 = true.
Proof. vm_compute. reflexivity. Qed.

Lemma ok_runN_256 :
  forall n c K, ok_runN 256 n c K = ok_run n c K.
Proof.
  induction n as [|n IH]; intros c K.
  - reflexivity.
  - cbn [ok_runN ok_run].
    destruct (find_entry (a_state c) (a_tape c (a_head c))) as [e|].
    + unfold head_okN, head_ok. rewrite IH. reflexivity.
    + reflexivity.
Qed.

Theorem body_run100_initialN :
  forall L,
    LoopFrameN 256 L initial_address_config 128 101 166 ->
    exists k X c' head',
      lp_runN 256 k L = X /\
      LoopFrameN 256 X c' 128 1 head' /\
      c' = address_run 100 address_step_indexed initial_address_config /\
      a_state c' = 2 /\
      a_head c' = 38%Z /\
      a_halted c' = false.
Proof.
  intros L Hfr.
  destruct (body_iters_runN 256 100 L initial_address_config 128 166
    ltac:(apply Nat.lt_trans with 256; [lia|exact two32_gt_256])
    Hfr ok_run_100_initialN)
    as [k [X [c' [head' [Hrun [Hfr' Hc']]]]]].
  exists k, X, c', head'. split; [exact Hrun|].
  split; [exact Hfr'|].
  split; [exact Hc'|].
  split.
  - rewrite Hc'. exact initial_final_state.
  - split.
    + rewrite Hc'. exact initial_final_head.
    + rewrite Hc'. exact initial_final_halted.
Qed.

Theorem body_run100_exitN :
  forall L,
    LoopFrameN 256 L initial_address_config 128 101 166 ->
    exists k X c',
      lp_runN 256 k L = X /\
      lp_pc X = 34 /\
      lp_halted X = false /\
      lget_regN (lp_reg X) 11 = 0%N /\
      c' = address_run 100 address_step_indexed initial_address_config /\
      a_state c' = 2 /\
      a_head c' = 38%Z /\
      a_halted c' = false.
Proof.
  intros L Hfr.
  destruct (body_run100_initialN L Hfr)
    as [k0 [X0 [c' [head' [Hrun0 [Hfr0 [Hc' [Hstate [Hhead Hhalt]]]]]]]]].
  assert (Hcounter : AtCounterN 256 X0 1).
  { unfold AtCounterN. split; [exact (lfn_pc Hfr0)|].
    split; [exact (lfn_halted Hfr0)|].
    split; [exact (lfn_len Hfr0)|].
    split; [exact (lfn_code Hfr0)|].
    split.
    - rewrite (lfn_r11 Hfr0). reflexivity.
    - exact (lfn_r13 Hfr0). }
  destruct (loop_sub_jmp_zeroN 256 X0 Hcounter)
    as [Hrun2 [Hpc [Hhalt2 [Hr11 Hmem]]]].
  exists (k0 + 2), (TestStateN 256 X0), c'. split.
  - rewrite (lp_run_addN 256 k0 2 L).
    2: { rewrite Hrun0. exact (lfn_halted Hfr0). }
    rewrite Hrun0. exact Hrun2.
  - split; [exact Hpc|].
    split; [exact Hhalt2|].
    split; [exact Hr11|].
    split; [exact Hc'|].
    split; [exact Hstate|].
    split; [exact Hhead|exact Hhalt].
Qed.

Print Assumptions body_iters_runN.
Print Assumptions body_run100_initialN.
Print Assumptions body_run100_exitN.
