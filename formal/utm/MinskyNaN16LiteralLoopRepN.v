(** * Tape-size-parameterized bounded native representation bridge

    [loopframe_nstate_rep_boundedNN] projects a [LoopFrameN] to the
    [nstate_window_rep_boundedN] representation, and
    [lp_loop_initN] builds the initial pc-32 frame for an arbitrary
    loaded tape window of size [tn]. *)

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
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralActionPreludeN
  MinskyNaN16LiteralStepPrelude MinskyNaN16LiteralStepPreludeN
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralScanGenericN
  MinskyNaN16LiteralBody MinskyNaN16LiteralBodyN
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralBodyStepN MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralBodySafeN
  MinskyNaN16LiteralLoopControlN MinskyNaN16LiteralLoopFrameN
  MinskyNaN16LiteralLoopStepN MinskyNaN16LiteralLoopHaltN
  MinskyNaN16LiteralLoopIterN MinskyNaN16LiteralLoopSafeN
  MinskyNaN16LiteralLoopRep MinskyNaN16LiteralSetup MinskyNaN16Action
  MinskyNaN16AddressStep MinskyNaN16Window.

Open Scope nat_scope.

Theorem loopframe_nstate_rep_boundedNN :
  forall (tn : nat) (L : LPState) (c : AddressConfig)
         (K m head W : nat),
    (W <= tn)%nat ->
    head < W ->
    LoopFrameN tn L c K m head ->
    nstate_window_rep_boundedN tn fixture_table_base fixture_tape_base K W
      c (lp_nstateN tn L head).
Proof.
  intros tn L c K m head W HW HheadW Hfr.
  assert (HheadZ : (a_head c + Z.of_nat K)%Z = Z.of_nat head).
  { rewrite (lfn_head_eq Hfr). lia. }
  assert (Hnstate :
      payload_word (mem_getN tn (lp_mem L) action_state_addr) = a_state c).
  { unfold payload_word.
    change (N.to_nat (word_payload (mem_getN tn (lp_mem L) 100)) =
      a_state c).
    rewrite (lfn_p100 Hfr). rewrite Nat2N.id. reflexivity. }
  assert (Hnhead : head = Z.to_nat (a_head c + Z.of_nat K)).
  { rewrite HheadZ. symmetry. apply Nat2Z.id. }
  assert (Hpos : (0 <= a_head c + Z.of_nat K)%Z).
  { rewrite HheadZ. apply Zle_0_nat. }
  assert (Hnhalt :
      payload_word (mem_getN tn (lp_mem L) action_halt_addr) =
      (if a_halted c then 1 else 0)).
  { unfold payload_word.
    change (N.to_nat (word_payload (mem_getN tn (lp_mem L) 102)) =
      (if a_halted c then 1 else 0)).
    rewrite (lfn_p102 Hfr), (lfn_ahalted Hfr). reflexivity. }
  assert (Hwin : forall z : Z, (0 <= z + Z.of_nat K)%Z ->
      Z.to_nat (z + Z.of_nat K) < W ->
      (fun a => payload_word (mem_getN tn (lp_mem L) a))
        (win_addr fixture_tape_base K z) = a_tape c z).
  { intros z Hz Hlt.
    unfold payload_word.
    change (N.to_nat (word_payload
      (mem_getN tn (lp_mem L) (win_addr fixture_tape_base K z))) =
      a_tape c z).
    assert (Hi : Z.to_nat (z + Z.of_nat K) < tn)
      by (apply Nat.lt_le_trans with W; lia).
    assert (Haddr : win_addr fixture_tape_base K z =
        tape_lo + Z.to_nat (z + Z.of_nat K)).
    { unfold win_addr, fixture_tape_base, tape_lo. reflexivity. }
    rewrite Haddr.
    rewrite (lfn_window Hfr (Z.to_nat (z + Z.of_nat K)) Hi).
    rewrite Nat2N.id.
    assert (HzK : (Z.of_nat (Z.to_nat (z + Z.of_nat K)) =
        z + Z.of_nat K)%Z) by (apply Z2Nat.id; exact Hz).
    rewrite HzK.
    replace (z + Z.of_nat K - Z.of_nat K)%Z with z by lia.
    reflexivity. }
  assert (Htable : table_mem_at fixture_table_base nan16_rows
      (fun a => payload_word (mem_getN tn (lp_mem L) a))).
  { intros i f Hi Hf.
    assert (Hi184 : i < 184).
    { rewrite <- nan16_rows_length. exact Hi. }
    assert (Hf8 : f < 8).
    { rewrite <- (nan16_rows_nth_len i Hi). exact Hf. }
    unfold payload_word.
    change (N.to_nat (word_payload
      (mem_getN tn (lp_mem L) (fixture_table_base + 8 * i + f))) =
      nth f (nth i nan16_rows []) 0).
    rewrite (lfn_table Hfr i Hi184 f Hf8).
    rewrite Nat2N.id.
    rewrite (fixture_table_eq_nan16_rows).
    reflexivity. }
  unfold nstate_window_rep_boundedN, lp_nstateN. cbn.
  repeat split; assumption.
Qed.

Print Assumptions loopframe_nstate_rep_boundedNN.

Theorem body_iters_run_bounded_repN :
  forall (tn : nat) (L : LPState) (c : AddressConfig)
         (K n head : nat),
    S n < 2 ^ 32 ->
    LoopFrameN tn L c K (S n) head ->
    ok_runN tn n c K = true ->
    exists k X c' head',
      lp_runN tn k L = X /\
      LoopFrameN tn X c' K 1 head' /\
      c' = address_run n address_step_indexed c /\
      nstate_window_rep_boundedN tn fixture_table_base fixture_tape_base K tn
        c' (lp_nstateN tn X head') /\
      lp_run_safeN tn k L fixture_prog_full.
Proof.
  intros tn L c K n head Hlt Hfr Hok.
  destruct (body_iters_run_safeN tn n L c K head Hlt Hfr Hok)
    as [k [X [c' [head' [Hrun [Hfr' [Hc' Hsafe]]]]]]].
  exists k, X, c', head'. split; [exact Hrun|].
  split; [exact Hfr'|].
  split; [exact Hc'|].
  split.
  - apply (loopframe_nstate_rep_boundedNN tn X c' K 1 head' tn
      ltac:(lia) (lfn_head_bound Hfr') Hfr').
  - exact Hsafe.
Qed.

Print Assumptions body_iters_run_bounded_repN.
