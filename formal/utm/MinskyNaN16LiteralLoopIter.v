(** * Composing the literal loop iterations

    [ok_run] is a computable certificate for the running branch of the
    run100 driver.  At each step it requires a matching non-halting
    entry and a 256-cell head bound for the *next* configuration.
    [body_iters_run] folds [body_iter_run] over that certificate. *)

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
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopStep
  MinskyNaN16LiteralLoopHalt.

Definition head_of (c : AddressConfig) (K : nat) : nat :=
  Z.to_nat (a_head c + Z.of_nat K)%Z.

Definition head_ok (c : AddressConfig) (K : nat) : bool :=
  (0 <? head_of c K) && (head_of c K + 1 <? 256).

Fixpoint ok_run (n : nat) (c : AddressConfig) (K : nat) : bool :=
  match n with
  | 0 => true
  | S k =>
      match find_entry (a_state c) (a_tape c (a_head c)) with
      | Some e =>
          negb (e_halt e) &&
          head_ok (address_step_with find_entry c) K &&
          ok_run k (address_step_with find_entry c) K
      | None => false
      end
  end.

Lemma head_ok_true :
  forall c K,
    head_ok c K = true ->
    0 < head_of c K /\ head_of c K + 1 < 256.
Proof.
  intros c K H. unfold head_ok in H.
  rewrite Bool.andb_true_iff in H. destruct H as [H1 H2].
  apply Nat.ltb_lt in H1. apply Nat.ltb_lt in H2. lia.
Qed.

Lemma ok_run_succ :
  forall n c K,
    ok_run (S n) c K = true ->
    exists e,
      find_entry (a_state c) (a_tape c (a_head c)) = Some e /\
      e_halt e = false /\
      head_ok (address_step_with find_entry c) K = true /\
      ok_run n (address_step_with find_entry c) K = true.
Proof.
  intros n c K H. unfold ok_run in H.
  destruct (find_entry (a_state c) (a_tape c (a_head c))) as [e|]
    eqn:Hfind; try discriminate.
  rewrite Bool.andb_true_iff in H. destruct H as [H1 H2].
  rewrite Bool.andb_true_iff in H1. destruct H1 as [Hhalt Hhead].
  apply negb_true_iff in Hhalt.
  exists e. split; [reflexivity|].
  split; [exact Hhalt|].
  split; [exact Hhead|exact H2].
Qed.

Lemma head_of_eq :
  forall c K head,
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    head_of c K = head.
Proof.
  intros c K head H. unfold head_of.
  rewrite H.
  replace (Z.of_nat head - Z.of_nat K + Z.of_nat K)%Z
    with (Z.of_nat head) by lia.
  apply Nat2Z.id.
Qed.

Lemma head_of_step :
  forall c K head e,
    a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    In e minsky_entries ->
    0 < head ->
    head_of (address_step_with find_entry c) K =
      BodyNewHead (e_move e) head.
Proof.
  intros c K head e Hhalt Hfind Hhead Hin Hpos.
  unfold head_of.
  assert (HZ : (a_head (address_step_with find_entry c) + Z.of_nat K)%Z =
      Z.of_nat (BodyNewHead (e_move e) head)).
  { rewrite (address_step_head c e Hhalt Hfind), Hhead.
    pose proof (BodyNewHead_Z e head K Hin Hpos). lia. }
  rewrite HZ. apply Nat2Z.id.
Qed.

Lemma address_run_succ :
  forall n c,
    a_halted c = false ->
    address_run (S n) address_step_indexed c =
    address_run n address_step_indexed (address_step_indexed c).
Proof.
  intros n c H. cbn [address_run]. rewrite H. reflexivity.
Qed.

Theorem body_iters_run :
  forall n L c K head,
    S n < 2 ^ 32 ->
    LoopFrame L c K (S n) head ->
    ok_run n c K = true ->
    exists k X c' head',
      lp_run k L = X /\
      LoopFrame X c' K 1 head' /\
      c' = address_run n address_step_indexed c.
Proof.
  induction n as [|n IH]; intros L c K head Hlt Hfr Hok.
  - exists 0, L, c, head. split; [reflexivity|split; [exact Hfr|]].
    reflexivity.
  - destruct (ok_run_succ n c K Hok) as [e [Hfind [Hhalt [Hheadok Hok']]]].
    assert (Hin : In e minsky_entries).
    { eapply fixture_entry_in.
      - exact (lf_state Hfr).
      - apply (lf_sym Hfr (a_head c)).
      - exact Hfind. }
    assert (Hnew : head_of (address_step_with find_entry c) K =
        BodyNewHead (e_move e) head).
    { apply (head_of_step c K head e (lf_ahalted Hfr) Hfind
        (lf_head_eq Hfr) Hin (lf_head_pos Hfr)). }
    assert (Hbounds : 0 < BodyNewHead (e_move e) head /\
        BodyNewHead (e_move e) head + 1 < 256).
    { pose proof (head_ok_true _ _ Hheadok) as [Hp Hs].
      rewrite Hnew in Hp, Hs. split; assumption. }
    destruct Hbounds as [Hnhpos Hnhsucc].
    destruct (body_iter_run L c K (S n) head e
      ltac:(lia) Hlt Hfr Hfind Hhalt Hnhpos Hnhsucc)
      as [k1 [X1 [Hrun1 Hfr1]]].
    assert (Hlt' : S n < 2 ^ 32) by lia.
    destruct (IH X1 (address_step_with find_entry c) K
      (BodyNewHead (e_move e) head) Hlt' Hfr1 Hok')
      as [k2 [X2 [c2 [head2 [Hrun2 [Hfr2 Hc2]]]]]].
    exists (k1 + k2), X2, c2, head2. split.
    + rewrite (lp_run_add k1 k2 L).
      2: { rewrite Hrun1. exact (lf_halted Hfr1). }
      rewrite Hrun1. exact Hrun2.
    + split; [exact Hfr2|].
      rewrite Hc2.
      rewrite (address_run_succ n c (lf_ahalted Hfr)).
      reflexivity.
Qed.

(** ** The concrete 100-step fixture certificate *)

Lemma ok_run_100_initial :
  ok_run 100 initial_address_config 128 = true.
Proof. vm_compute. reflexivity. Qed.

Lemma initial_final_state :
  a_state (address_run 100 address_step_indexed initial_address_config) = 2.
Proof. vm_compute. reflexivity. Qed.

Lemma initial_final_head :
  a_head (address_run 100 address_step_indexed initial_address_config) = 38%Z.
Proof. vm_compute. reflexivity. Qed.

Lemma initial_final_halted :
  a_halted (address_run 100 address_step_indexed initial_address_config) = false.
Proof. vm_compute. reflexivity. Qed.

Theorem body_run100_initial :
  forall L,
    LoopFrame L initial_address_config 128 101 166 ->
    exists k X c' head',
      lp_run k L = X /\
      LoopFrame X c' 128 1 head' /\
      c' = address_run 100 address_step_indexed initial_address_config /\
      a_state c' = 2 /\
      a_head c' = 38%Z /\
      a_halted c' = false.
Proof.
  intros L Hfr.
  destruct (body_iters_run 100 L initial_address_config 128 166
    ltac:(apply Nat.lt_trans with 256; [lia|exact two32_gt_256])
    Hfr ok_run_100_initial) as [k [X [c' [head' [Hrun [Hfr' Hc']]]]]].
  exists k, X, c', head'. split; [exact Hrun|].
  split; [exact Hfr'|].
  split; [exact Hc'|].
  split.
  - rewrite Hc'. exact initial_final_state.
  - split.
    + rewrite Hc'. exact initial_final_head.
    + rewrite Hc'. exact initial_final_halted.
Qed.


Theorem body_run100_exit :
  forall L,
    LoopFrame L initial_address_config 128 101 166 ->
    exists k X c' head',
      lp_run k L = X /\
      lp_pc X = 34 /\
      lp_halted X = false /\
      lget_regN (lp_reg X) 11 = 0%N /\
      c' = address_run 100 address_step_indexed initial_address_config /\
      a_state c' = 2 /\
      a_head c' = 38%Z /\
      a_halted c' = false.
Proof.
  intros L Hfr.
  destruct (body_run100_initial L Hfr)
    as [k0 [X0 [c' [head' [Hrun0 [Hfr0 [Hc' [Hstate [Hhead Hhalt]]]]]]]]].
  assert (Hcounter : AtCounter X0 1).
  { unfold AtCounter. split; [exact (lf_pc Hfr0)|].
    split; [exact (lf_halted Hfr0)|].
    split; [exact (lf_len Hfr0)|].
    split; [exact (lf_code Hfr0)|].
    split.
    - rewrite (lf_r11 Hfr0). reflexivity.
    - exact (lf_r13 Hfr0). }
  destruct (loop_sub_jmp_zero X0 Hcounter)
    as [Hrun2 [Hpc [Hhalt2 [Hr11 Hmem]]]].
  exists (k0 + 2), (TestState X0), c', head'. split.
  - rewrite (lp_run_add k0 2 L).
    2: { rewrite Hrun0. exact (lf_halted Hfr0). }
    rewrite Hrun0. exact Hrun2.
  - split; [exact Hpc|].
    split; [exact Hhalt2|].
    split; [exact Hr11|].
    split; [exact Hc'|].
    split; [exact Hstate|].
    split; [exact Hhead|exact Hhalt].
Qed.

Print Assumptions body_iters_run.
Print Assumptions body_run100_initial.
Print Assumptions body_run100_exit.
