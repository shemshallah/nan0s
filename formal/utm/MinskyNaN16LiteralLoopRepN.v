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

Definition lp_loop_init_memN
    (tn : nat) (c : AddressConfig) (K head : nat) : MemP :=
  mem_setN tn
    (mem_setN tn
      (mem_setN tn
        (mem_setN tn (lp_mem (lp_load_windowN tn c K)) 100
          (nan_mkwordN (N.of_nat (a_state c)) 10))
        101 (nan_mkwordN (N.of_nat head) 10))
      102 (nan_mkwordN 0%N 10))
    103 (nan_mkwordN 7%N 10).

Definition lp_loop_init_regsN (n : nat) : list N :=
  lset_word
    (lset_word
      (lset_word regs0 11 (N.of_nat n))
      13 1%N)
    15 (N.of_nat 32).

Definition lp_loop_initN
    (tn : nat) (c : AddressConfig) (K n head : nat) : LPState :=
  {| lp_pc := 32;
     lp_reg := lp_loop_init_regsN n;
     lp_mem := lp_loop_init_memN tn c K head;
     lp_k := 0;
     lp_halted := false;
     lp_out := EmptyString |}.

Lemma lp_loop_init_mem_wfN :
  forall tn c K head, MemP_wfN tn (lp_loop_init_memN tn c K head).
Proof.
  intros tn c K head. unfold lp_loop_init_memN.
  apply MemP_wfN_mem_setN. apply MemP_wfN_mem_setN.
  apply MemP_wfN_mem_setN. apply MemP_wfN_mem_setN.
  apply MemP_wfN_lp_load_tapeN.
Qed.

Lemma mem_get_lp_load_windowN_lt :
  forall tn c K a,
    a < fixture_tape_base ->
    mem_get (lp_mem (lp_load_windowN tn c K)) a =
    mem_get reset_mem a.
Proof.
  intros tn c K a Ha.
  unfold lp_load_windowN, lp_load_tapeN.
  unfold mem_get, tape_lo, data_hi, code_hi, pad_lo, tape_hi, str_lo,
    fixture_tape_base in *.
  assert (E1 : (a <? 4096) = true) by (apply Nat.ltb_lt; exact Ha).
  rewrite E1.
  destruct (a <? 1576) eqn:E2;
    destruct (a <? 99) eqn:E3;
    reflexivity.
Qed.

Lemma load_window_codeN :
  forall tn c K, CodeOKmN tn (lp_mem (lp_load_windowN tn c K)).
Proof.
  intros tn c K pc Hpc.
  rewrite mem_getN_below by (unfold tape_lo; lia).
  rewrite (mem_get_lp_load_windowN_lt tn c K pc)
    by (unfold fixture_tape_base, fixture_table_base; lia).
  exact (CodeOKm_reset pc Hpc).
Qed.

Lemma load_window_tableN :
  forall tn c K i, i < 184 ->
    TableRowInvN tn (lp_mem (lp_load_windowN tn c K)) i.
Proof.
  intros tn c K i Hi f Hf.
  rewrite mem_getN_below by (unfold fixture_table_base, tape_lo; lia).
  rewrite (mem_get_lp_load_windowN_lt tn c K
    (fixture_table_base + 8 * i + f))
    by (unfold fixture_tape_base, fixture_table_base; lia).
  exact (reset_table_all i Hi f Hf).
Qed.

Lemma load_window_windowtapeN :
  forall tn c K,
    (forall z, a_tape c z < 8) ->
    WindowTapeWN tn (lp_mem (lp_load_windowN tn c K)) c K tn.
Proof.
  intros tn c K Hlt8 i Hi.
  assert (Hb : win_mem c fixture_tape_base K (fixture_tape_base + i) < 2 ^ 32).
  { unfold win_mem.
    replace (fixture_tape_base + i - fixture_tape_base)%nat with i by lia.
    apply Nat.lt_trans with 8.
    - apply Hlt8.
    - apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  pose proof (lp_load_windowN_tape tn c K i Hi Hb) as Hcell.
  unfold payload_word in Hcell.
  unfold win_mem in Hcell.
  replace (fixture_tape_base + i - fixture_tape_base)%nat with i in Hcell by lia.
  change (word_payload
    (mem_getN tn (lp_mem (lp_load_windowN tn c K)) (fixture_tape_base + i)) =
    N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z)).
  rewrite <- (N2Nat.id (word_payload
    (mem_getN tn (lp_mem (lp_load_windowN tn c K))
      (fixture_tape_base + i)))).
  rewrite Hcell.
  reflexivity.
Qed.

Theorem lp_loop_init_loopframeN :
  forall (tn : nat) (c : AddressConfig) (K n head : nat),
    tape_lo + tn <= 2 ^ 32 ->
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < tn ->
    LoopFrameN tn (lp_loop_initN tn c K n head) c K n head.
Proof.
  intros tn c K n head Htn Hst Hhalt Hhead Hlt8 Hpos Hsucc.
  set (m0 := lp_mem (lp_load_windowN tn c K)).
  assert (Hwf0 : MemP_wfN tn m0)
    by (unfold m0; apply (MemP_wfN_lp_load_tapeN tn (window_tapeN tn c K))).
  assert (Hwf1 : MemP_wfN tn
    (mem_setN tn m0 100 (nan_mkwordN (N.of_nat (a_state c)) 10)))
    by (apply MemP_wfN_mem_setN; exact Hwf0).
  assert (Hwf2 : MemP_wfN tn
    (mem_setN tn (mem_setN tn m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
      (nan_mkwordN (N.of_nat head) 10)))
    by (apply MemP_wfN_mem_setN; exact Hwf1).
  assert (Hwf3 : MemP_wfN tn
    (mem_setN tn (mem_setN tn (mem_setN tn m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
      (nan_mkwordN (N.of_nat head) 10)) 102 (nan_mkwordN 0%N 10)))
    by (apply MemP_wfN_mem_setN; exact Hwf2).
  assert (Hwf4 : MemP_wfN tn (lp_loop_init_memN tn c K head))
    by (unfold lp_loop_init_memN, m0; apply MemP_wfN_mem_setN; exact Hwf3).
  assert (Htable1 : forall i, i < 184 ->
      TableRowInvN tn
        (mem_setN tn m0 100 (nan_mkwordN (N.of_nat (a_state c)) 10)) i).
  { intros i Hi. apply (TableRowInvN_mem_setN_low tn m0 i 100
      (nan_mkwordN (N.of_nat (a_state c)) 10)).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - exact Hwf0.
    - unfold m0. apply load_window_tableN. exact Hi. }
  assert (Htable2 : forall i, i < 184 ->
      TableRowInvN tn
        (mem_setN tn (mem_setN tn m0 100
          (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
          (nan_mkwordN (N.of_nat head) 10)) i).
  { intros i Hi. apply (TableRowInvN_mem_setN_low tn _ i 101
      (nan_mkwordN (N.of_nat head) 10)).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - exact Hwf1.
    - exact (Htable1 i Hi). }
  assert (Htable3 : forall i, i < 184 ->
      TableRowInvN tn
        (mem_setN tn (mem_setN tn (mem_setN tn m0 100
          (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
          (nan_mkwordN (N.of_nat head) 10)) 102 (nan_mkwordN 0%N 10)) i).
  { intros i Hi. apply (TableRowInvN_mem_setN_low tn _ i 102
      (nan_mkwordN 0%N 10)).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - exact Hwf2.
    - exact (Htable2 i Hi). }
  assert (Htable4 : forall i, i < 184 ->
      TableRowInvN tn (lp_loop_init_memN tn c K head) i).
  { intros i Hi. unfold lp_loop_init_memN, m0.
    apply (TableRowInvN_mem_setN_low tn _ i 103 (nan_mkwordN 7%N 10)).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - exact Hwf3.
    - exact (Htable3 i Hi). }
  assert (Himg : forall a, a < tape_lo -> a < image_len_of tn).
  { intros a Ha. unfold image_len_of, str_lo_of, tape_hi_of, tape_lo in *. lia. }
  assert (Hr100 : word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 100) =
      N.of_nat (a_state c)).
  { unfold lp_loop_init_memN. fold m0.
    rewrite (mem_getN_mem_setN_neq_all tn _ 103 (nan_mkwordN 7%N 10) 100 Hwf3)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_neq_all tn _ 102 (nan_mkwordN 0%N 10) 100 Hwf2)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_neq_all tn _ 101
      (nan_mkwordN (N.of_nat head) 10) 100 Hwf1)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_eq tn m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10) Hwf0)
      by (apply Himg; unfold tape_lo; lia).
    apply nan_mkwordN_payload_small. apply nat_lt_two32_N.
    apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (Hr101 : word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 101) =
      N.of_nat head).
  { unfold lp_loop_init_memN. fold m0.
    rewrite (mem_getN_mem_setN_neq_all tn _ 103 (nan_mkwordN 7%N 10) 101 Hwf3)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_neq_all tn _ 102 (nan_mkwordN 0%N 10) 101 Hwf2)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_eq tn _ 101
      (nan_mkwordN (N.of_nat head) 10) Hwf1)
      by (apply Himg; unfold tape_lo; lia).
    apply nan_mkwordN_payload_small. apply nat_lt_two32_N. lia. }
  assert (Hr102 : word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 102) = 0%N).
  { unfold lp_loop_init_memN. fold m0.
    rewrite (mem_getN_mem_setN_neq_all tn _ 103 (nan_mkwordN 7%N 10) 102 Hwf3)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_eq tn _ 102 (nan_mkwordN 0%N 10) Hwf2)
      by (apply Himg; unfold tape_lo; lia).
    rewrite nan_mkwordN_payload. reflexivity. }
  assert (Hr103 : word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 103) = N.of_nat 7).
  { unfold lp_loop_init_memN. fold m0.
    rewrite (mem_getN_mem_setN_eq tn _ 103 (nan_mkwordN 7%N 10) Hwf3)
      by (apply Himg; unfold tape_lo; lia).
    apply nan_mkwordN_payload_small. vm_compute. reflexivity. }
  assert (Hr99 : word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 99) =
      N.of_nat tape_lo).
  { unfold lp_loop_init_memN. fold m0.
    rewrite (mem_getN_mem_setN_neq_all tn _ 103 (nan_mkwordN 7%N 10) 99 Hwf3)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_neq_all tn _ 102 (nan_mkwordN 0%N 10) 99 Hwf2)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_neq_all tn _ 101
      (nan_mkwordN (N.of_nat head) 10) 99 Hwf1)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_neq_all tn m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10) 99 Hwf0)
      by (try lia; apply Himg; unfold tape_lo; lia).
    unfold m0.
    rewrite mem_getN_below by (unfold tape_lo; lia).
    rewrite (mem_get_lp_load_windowN_lt tn c K 99)
      by (unfold fixture_tape_base, fixture_table_base; lia).
    rewrite mem_get_reset by lia.
    change (word_payload (literal_word_at 99) = N.of_nat tape_lo).
    vm_compute. reflexivity. }
  assert (Hpad : forall i, i < 73 ->
      mem_getN tn (lp_loop_init_memN tn c K head) (1576 + i) =
      mem_getN tn reset_mem (1576 + i)).
  { intros i Hi. unfold lp_loop_init_memN. fold m0.
    rewrite (mem_getN_mem_setN_neq_all tn _ 103 (nan_mkwordN 7%N 10)
      (1576 + i) Hwf3)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_neq_all tn _ 102 (nan_mkwordN 0%N 10)
      (1576 + i) Hwf2)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_neq_all tn _ 101
      (nan_mkwordN (N.of_nat head) 10) (1576 + i) Hwf1)
      by (try lia; apply Himg; unfold tape_lo; lia).
    rewrite (mem_getN_mem_setN_neq_all tn m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10) (1576 + i) Hwf0)
      by (try lia; apply Himg; unfold tape_lo; lia).
    unfold m0.
    rewrite mem_getN_below by (unfold tape_lo; lia).
    rewrite (mem_get_lp_load_windowN_lt tn c K (1576 + i))
      by (unfold fixture_tape_base, fixture_table_base; lia).
    rewrite <- (mem_getN_below tn reset_mem (1576 + i))
      by (unfold tape_lo; lia).
    reflexivity. }
  assert (Hwin0 : WindowTapeWN tn m0 c K tn)
    by (unfold m0; apply load_window_windowtapeN; exact Hlt8).
  assert (Hwin1 : WindowTapeWN tn
      (mem_setN tn m0 100 (nan_mkwordN (N.of_nat (a_state c)) 10))
      c K tn).
  { apply (WindowTapeWN_mem_set_below tn m0 c K tn 100
      (nan_mkwordN (N.of_nat (a_state c)) 10) ltac:(lia)
      ltac:(unfold tape_lo; lia) Hwin0). }
  assert (Hwin2 : WindowTapeWN tn
      (mem_setN tn (mem_setN tn m0 100
        (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
        (nan_mkwordN (N.of_nat head) 10)) c K tn).
  { apply (WindowTapeWN_mem_set_below tn _ c K tn 101
      (nan_mkwordN (N.of_nat head) 10) ltac:(lia)
      ltac:(unfold tape_lo; lia) Hwin1). }
  assert (Hwin3 : WindowTapeWN tn
      (mem_setN tn (mem_setN tn (mem_setN tn m0 100
        (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
        (nan_mkwordN (N.of_nat head) 10)) 102 (nan_mkwordN 0%N 10))
      c K tn).
  { apply (WindowTapeWN_mem_set_below tn _ c K tn 102
      (nan_mkwordN 0%N 10) ltac:(lia)
      ltac:(unfold tape_lo; lia) Hwin2). }
  assert (Hwin4 : WindowTapeWN tn (lp_loop_init_memN tn c K head) c K tn).
  { unfold lp_loop_init_memN, m0.
    apply (WindowTapeWN_mem_set_below tn _ c K tn 103
      (nan_mkwordN 7%N 10) ltac:(lia)
      ltac:(unfold tape_lo; lia) Hwin3). }
  assert (Hcode0 : CodeOKmN tn m0) by (unfold m0; apply load_window_codeN).
  assert (Hcode1 : CodeOKmN tn
      (mem_setN tn m0 100 (nan_mkwordN (N.of_nat (a_state c)) 10))).
  { apply (CodeOKmN_mem_setN_data tn m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10)).
    - lia.
    - apply Himg; unfold tape_lo; lia.
    - exact Hwf0.
    - exact Hcode0. }
  assert (Hcode2 : CodeOKmN tn
      (mem_setN tn (mem_setN tn m0 100
        (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
        (nan_mkwordN (N.of_nat head) 10))).
  { apply (CodeOKmN_mem_setN_data tn _ 101 (nan_mkwordN (N.of_nat head) 10)).
    - lia.
    - apply Himg; unfold tape_lo; lia.
    - exact Hwf1.
    - exact Hcode1. }
  assert (Hcode3 : CodeOKmN tn
      (mem_setN tn (mem_setN tn (mem_setN tn m0 100
        (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
        (nan_mkwordN (N.of_nat head) 10)) 102 (nan_mkwordN 0%N 10))).
  { apply (CodeOKmN_mem_setN_data tn _ 102 (nan_mkwordN 0%N 10)).
    - lia.
    - apply Himg; unfold tape_lo; lia.
    - exact Hwf2.
    - exact Hcode2. }
  assert (Hcode4 : CodeOKmN tn (lp_loop_init_memN tn c K head)).
  { unfold lp_loop_init_memN, m0.
    apply (CodeOKmN_mem_setN_data tn _ 103 (nan_mkwordN 7%N 10)).
    - lia.
    - apply Himg; unfold tape_lo; lia.
    - exact Hwf3.
    - exact Hcode3. }
  assert (Hlen0 : List.length regs0 = 16) by reflexivity.
  refine {| lfn_pc := _;
            lfn_halted := _;
            lfn_len := _;
            lfn_code := Hcode4;
            lfn_wf := Hwf4;
            lfn_r11 := _;
            lfn_r13 := _;
            lfn_r0 := _;
            lfn_r15 := _;
            lfn_state := Hst;
            lfn_ahalted := Hhalt;
            lfn_head_eq := Hhead;
            lfn_p100 := _;
            lfn_p101 := _;
            lfn_p99 := _;
            lfn_p103 := _;
            lfn_pad := _;
            lfn_p102 := _;
            lfn_window := Hwin4;
            lfn_table := Htable4;
            lfn_sym := Hlt8;
            lfn_head_bound := _;
            lfn_head_pos := Hpos;
            lfn_head_succ := Hsucc;
            lfn_tape_bound := Htn |}.
  - reflexivity.
  - reflexivity.
  - unfold lp_loop_initN, lp_loop_init_regsN.
    repeat rewrite lset_word_length. exact Hlen0.
  - unfold lp_loop_initN, lp_loop_init_regsN. cbn [lp_reg].
    rewrite (lget_regN_lset_word_neq _ 15 (N.of_nat 32) 11 ltac:(lia)).
    rewrite (lget_regN_lset_word_neq _ 13 1%N 11 ltac:(lia)).
    rewrite (lget_regN_lset_word_eq regs0 11 (N.of_nat n)).
    + reflexivity.
    + rewrite Hlen0. lia.
  - unfold lp_loop_initN, lp_loop_init_regsN. cbn [lp_reg].
    rewrite (lget_regN_lset_word_neq _ 15 (N.of_nat 32) 13 ltac:(lia)).
    rewrite (lget_regN_lset_word_eq _ 13 1%N).
    + reflexivity.
    + unfold lp_loop_initN, lp_loop_init_regsN in *.
      rewrite lset_word_length. exact (ltac:(rewrite Hlen0; lia)).
  - unfold lp_loop_initN, lp_loop_init_regsN. cbn [lp_reg].
    rewrite (lget_regN_lset_word_neq _ 15 (N.of_nat 32) 0 ltac:(lia)).
    rewrite (lget_regN_lset_word_neq _ 13 1%N 0 ltac:(lia)).
    rewrite (lget_regN_lset_word_neq _ 11 (N.of_nat n) 0 ltac:(lia)).
    unfold lget_regN, regs0. cbn. reflexivity.
  - unfold lp_loop_initN, lp_loop_init_regsN. cbn [lp_reg].
    rewrite (lget_regN_lset_word_eq _ 15 (N.of_nat 32)).
    + reflexivity.
    + repeat rewrite lset_word_length. rewrite Hlen0. lia.
  - change (word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 100) =
      N.of_nat (a_state c)). exact Hr100.
  - change (word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 101) = N.of_nat head).
    exact Hr101.
  - change (word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 99) = N.of_nat tape_lo).
    exact Hr99.
  - change (word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 103) = N.of_nat 7).
    exact Hr103.
  - exact Hpad.
  - change (word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 102) = 0%N).
    exact Hr102.
  - lia.
Qed.

Print Assumptions lp_loop_init_loopframeN.

Theorem lp_loop_init_run_bounded_repN :
  forall (tn : nat) (c : AddressConfig) (K n head : nat),
    tape_lo + tn <= 2 ^ 32 ->
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < tn ->
    S n < 2 ^ 32 ->
    ok_runN tn n c K = true ->
    exists k X c' head',
      lp_runN tn k (lp_loop_initN tn c K (S n) head) = X /\
      LoopFrameN tn X c' K 1 head' /\
      c' = address_run n address_step_indexed c /\
      nstate_window_rep_boundedN tn fixture_table_base fixture_tape_base K tn
        c' (lp_nstateN tn X head') /\
      lp_run_safeN tn k (lp_loop_initN tn c K (S n) head)
        fixture_prog_full.
Proof.
  intros tn c K n head Htn Hst Hhalt Hhead Hlt8 Hpos Hsucc Hlt Hok.
  apply (body_iters_run_bounded_repN tn (lp_loop_initN tn c K (S n) head)
    c K n head Hlt).
  - apply lp_loop_init_loopframeN; assumption.
  - exact Hok.
Qed.

Print Assumptions lp_loop_init_run_bounded_repN.

Lemma lp_loop_initN_256 :
  forall (c : AddressConfig) (K n head : nat),
    lp_loop_initN 256 c K n head = lp_loop_init c K n head.
Proof.
  intros. unfold lp_loop_initN, lp_loop_init, lp_loop_init_memN,
    lp_loop_init_mem, lp_loop_init_regsN, lp_loop_init_regs.
  rewrite lp_load_windowN_256.
  rewrite !mem_setN_256.
  reflexivity.
Qed.

Print Assumptions lp_loop_initN_256.
