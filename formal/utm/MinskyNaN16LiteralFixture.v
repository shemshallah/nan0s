(** * Closing the fixture setup

    [first_body_run] executes the first body call from the concrete
    pc-36 prologue state [P10], producing the pc-32 loop frame with
    counter 100.  [fixture_run100] then prepends the 10-instruction
    prologue, runs the remaining 99 body calls, exits the counter loop,
    and lands at pc 34 on the published abstract final configuration. *)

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
  MinskyNaN16LiteralLoopHalt MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralSetup.

(** ** Initial source symbols *)

Lemma nth_lt8_of_forallb :
  forall l d,
    d < 8 ->
    forallb (fun x => x <? 8) l = true ->
    forall n, nth n l d < 8.
Proof.
  intros l d Hd H n. revert l d Hd H.
  induction n as [|n IH]; intros l d Hd H.
  - destruct l as [|a l]; simpl.
    + exact Hd.
    + simpl in H. rewrite Bool.andb_true_iff in H.
      destruct H as [Ha _]. apply Nat.ltb_lt in Ha. exact Ha.
  - destruct l as [|a l]; simpl.
    + exact Hd.
    + simpl in H. rewrite Bool.andb_true_iff in H.
      destruct H as [_ Hl]. apply IH; assumption.
Qed.

Lemma initial_cells_lt8 :
  forallb (fun x => x <? 8) initial_cells = true.
Proof. vm_compute. reflexivity. Qed.

Lemma initial_tape_lt8 :
  forall z, a_tape initial_address_config z < 8.
Proof.
  intros z. change (list_tape initial_cells z < 8).
  unfold list_tape.
  destruct (z <? 0)%Z eqn:E.
  - change (2 < 8). lia.
  - apply nth_lt8_of_forallb.
    + change (2 < 8). lia.
    + apply initial_cells_lt8.
Qed.

Lemma initial_entry_in :
  forall e,
    find_entry (a_state initial_address_config)
      (a_tape initial_address_config (a_head initial_address_config)) = Some e ->
    In e minsky_entries.
Proof.
  intros e H.
  apply (fixture_entry_in 5
    (a_tape initial_address_config (a_head initial_address_config)) e).
  - lia.
  - apply initial_tape_lt8.
  - change (find_entry 5
      (a_tape initial_address_config (a_head initial_address_config)) = Some e).
    exact H.
Qed.

Lemma initial_head_eq :
  a_head initial_address_config = (Z.of_nat 166 - Z.of_nat 128)%Z.
Proof. vm_compute. reflexivity. Qed.

(** ** The first body call *)

Theorem first_body_run :
  forall e,
    find_entry (a_state initial_address_config)
      (a_tape initial_address_config (a_head initial_address_config)) = Some e ->
    e_halt e = false ->
    0 < BodyNewHead (e_move e) 166 ->
    BodyNewHead (e_move e) 166 + 1 < 256 ->
    exists k X,
      lp_run k P10 = X /\
      LoopFrame X (address_step_with find_entry initial_address_config)
        128 100 (BodyNewHead (e_move e) 166).
Proof.
  intros e Hfind Hhalt Hnhpos Hnhsucc.
  assert (HwfP : MemP_wf (lp_mem P10)).
  { rewrite lp_mem_setup. apply MemP_wf_setup. }
  assert (HcodeP : CodeOKm (lp_mem P10)).
  { rewrite lp_mem_setup. apply CodeOKm_setup. }
  assert (HtableP : forall i, i < 184 -> TableRowInv (lp_mem P10) i).
  { intros i Hi. rewrite lp_mem_setup. apply TableRowInv_setup. exact Hi. }
  assert (HwinP : WindowTape (lp_mem P10) initial_address_config 128).
  { rewrite lp_mem_setup. apply WindowTape_setup. }
  assert (Hzero : word_payload (mem_get (lp_mem P10) 102) = 0%N)
    by exact P10_p102.
  assert (Hsi : StepInv P10 (a_state initial_address_config) 166).
  { unfold StepInv. repeat match goal with |- _ /\ _ => split end.
    - exact P10_pc.
    - exact P10_halted.
    - exact P10_len.
    - exact HwfP.
    - exact HcodeP.
    - exact P10_r15.
    - exact P10_r0.
    - change (word_payload (mem_get (lp_mem P10) 100) = N.of_nat 5).
      exact P10_p100.
    - exact P10_p101.
    - exact P10_p99.
    - lia. }
  assert (Hload : lget_regN
      (lp_reg (SP11 P10)) 4 =
      N.of_nat (a_tape initial_address_config
        (a_head initial_address_config))).
  { apply (SP11_symbol P10 (a_state initial_address_config) 166
      initial_address_config 128 Hsi HwinP initial_head_eq Hzero). }
  assert (Hin : In e minsky_entries)
    by (apply initial_entry_in; exact Hfind).
  assert (Hah : a_halted initial_address_config = false) by reflexivity.
  assert (Hst : a_state initial_address_config < 23)
    by (change (5 < 23); lia).
  assert (Hsym : a_tape initial_address_config
      (a_head initial_address_config) < 8)
    by (apply initial_tape_lt8).
  assert (Hnh : (N.of_nat (BodyNewHead (e_move e) 166) < 2 ^ 32)%N).
  { apply nat_lt_two32_N.
    apply Nat.lt_trans with 256.
    - lia.
    - exact two32_gt_256. }
  destruct (body_step_memory P10 initial_address_config 128 166 e
    Hah Hfind Hsi Hst Hsym HtableP Hload Hzero P10_r13 initial_head_eq
    ltac:(lia) ltac:(lia) HwinP Hnh)
    as [k [X [Hrun [Hpost [Hmem [H100 [H101 [H102 HwinX]]]]]]]].
  destruct Hpost as [HpcX [HhaltX [HlenX [HcodeX [H11X [H13X [Hr0X Hr15X]]]]]]].
  assert (HwfX : MemP_wf (lp_mem X)).
  { rewrite Hmem. apply MemP_wf_BodyMem. exact HwfP. }
  assert (HtableX : forall i, i < 184 -> TableRowInv (lp_mem X) i).
  { intros i Hi. rewrite Hmem.
    apply (BodyMem_table P10 166
      (8 * a_state initial_address_config +
        a_tape initial_address_config (a_head initial_address_config))
      (BodyNewHead (e_move e) 166) (e_halt e) i HwfP ltac:(lia) Hi).
    apply HtableP. exact Hi. }
  assert (Hc1halt : a_halted
      (address_step_with find_entry initial_address_config) = false).
  { rewrite (address_step_halted initial_address_config e Hah Hfind).
    exact Hhalt. }
  assert (Hc1head : a_head
      (address_step_with find_entry initial_address_config) =
      (Z.of_nat (BodyNewHead (e_move e) 166) - Z.of_nat 128)%Z).
  { rewrite (address_step_head initial_address_config e Hah Hfind).
    rewrite initial_head_eq.
    pose proof (BodyNewHead_Z e 166 128 Hin ltac:(lia)). lia. }
  assert (Hsym1 : forall z,
      a_tape (address_step_with find_entry initial_address_config) z < 8).
  { intros z. rewrite (address_step_tape initial_address_config e Hah Hfind).
    apply write_at_lt8.
    - apply minsky_entry_write_lt8. exact Hin.
    - apply initial_tape_lt8. }
  exists k, X. split; [exact Hrun|].
  refine {| lf_pc := HpcX;
            lf_halted := HhaltX;
            lf_len := HlenX;
            lf_code := _;
            lf_wf := HwfX;
            lf_r11 := _;
            lf_r13 := H13X;
            lf_r0 := Hr0X;
            lf_r15 := Hr15X;
            lf_state := _;
            lf_ahalted := Hc1halt;
            lf_head_eq := Hc1head;
            lf_p100 := H100;
            lf_p101 := H101;
            lf_p99 := _;
            lf_p103 := _;
            lf_pad := _;
            lf_p102 := _;
            lf_window := HwinX;
            lf_table := HtableX;
            lf_sym := Hsym1;
            lf_head_bound := _;
            lf_head_pos := Hnhpos;
            lf_head_succ := Hnhsucc |}.
  - unfold CodeOK, CodeOKm in *. exact HcodeX.
  - rewrite H11X. exact P10_r11.
  - rewrite (address_step_state initial_address_config e Hah Hfind).
    apply minsky_entry_to_lt23. exact Hin.
  - rewrite Hmem.
    transitivity (word_payload (mem_get (lp_mem P10) 99)).
    + apply (BodyMem_payload99 P10 166
        (8 * a_state initial_address_config +
          a_tape initial_address_config (a_head initial_address_config))
        (BodyNewHead (e_move e) 166) (e_halt e) HwfP ltac:(lia)).
    + exact P10_p99.
  - rewrite Hmem.
    transitivity (word_payload (mem_get (lp_mem P10) 103)).
    + apply (BodyMem_payload103 P10 166
        (8 * a_state initial_address_config +
          a_tape initial_address_config (a_head initial_address_config))
        (BodyNewHead (e_move e) 166) (e_halt e) HwfP ltac:(lia)).
    + exact P10_p103.
  - intros i Hi. rewrite Hmem.
    transitivity (mem_get (lp_mem P10) (1576 + i)).
    + apply (BodyMem_pad P10 166
        (8 * a_state initial_address_config +
          a_tape initial_address_config (a_head initial_address_config))
        (BodyNewHead (e_move e) 166) (e_halt e) i HwfP ltac:(lia) Hi).
    + rewrite lp_mem_setup. apply setup_mem_pad. exact Hi.
  - rewrite H102, (address_step_halted initial_address_config e Hah Hfind),
      Hhalt. reflexivity.
  - lia.
Qed.

(** ** The full 100-step fixture *)

Theorem fixture_run100 :
  exists k X2 X c' head2,
    LoopFrame X2 c' 128 1 head2 /\
    X = TestState X2 /\
    lp_run (10 + k) lp_reset = X /\
    lp_pc X = 34 /\
    lp_halted X = false /\
    lget_regN (lp_reg X) 11 = 0%N /\
    c' = address_run 100 address_step_indexed initial_address_config /\
    a_state c' = 2 /\
    a_head c' = 38%Z /\
    a_halted c' = false.
Proof.
  assert (Hok100 : ok_run (S 99) initial_address_config 128 = true).
  { change (ok_run 100 initial_address_config 128 = true).
    exact ok_run_100_initial. }
  destruct (ok_run_succ 99 initial_address_config 128 Hok100)
    as [e [Hfind [Hhalt [Hheadok Hok99]]]].
  pose proof (head_ok_true _ _ Hheadok) as [Hhoppos Hhopsucc].
  assert (Hnew : head_of
      (address_step_with find_entry initial_address_config) 128 =
      BodyNewHead (e_move e) 166).
  { apply (head_of_step initial_address_config 128 166 e).
    - vm_compute. reflexivity.
    - exact Hfind.
    - exact initial_head_eq.
    - apply initial_entry_in. exact Hfind.
    - lia. }
  rewrite Hnew in Hhoppos, Hhopsucc.
  destruct (first_body_run e Hfind Hhalt Hhoppos Hhopsucc)
    as [k1 [X1 [Hrun1 Hfr1]]].
  assert (Hlt : S 99 < 2 ^ 32).
  { apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  destruct (body_iters_run 99 X1
    (address_step_with find_entry initial_address_config) 128
    (BodyNewHead (e_move e) 166) Hlt Hfr1 Hok99)
    as [k2 [X2 [c2 [head2 [Hrun2 [Hfr2 Hc2]]]]]].
  assert (Hcounter : AtCounter X2 1).
  { unfold AtCounter. split; [exact (lf_pc Hfr2)|].
    split; [exact (lf_halted Hfr2)|].
    split; [exact (lf_len Hfr2)|].
    split; [exact (lf_code Hfr2)|].
    split.
    - rewrite (lf_r11 Hfr2). reflexivity.
    - exact (lf_r13 Hfr2). }
  destruct (loop_sub_jmp_zero X2 Hcounter)
    as [Hrun3 [Hpc3 [Hhalt3 [Hr11 Hmem3]]]].
  assert (Hcfinal : c2 =
      address_run 100 address_step_indexed initial_address_config).
  { rewrite Hc2.
    rewrite (address_run_succ 99 initial_address_config
      ltac:(vm_compute; reflexivity)).
    reflexivity. }
  exists (k1 + (k2 + 2)), X2, (TestState X2), c2, head2.
  split.
  - exact Hfr2.
  - split.
    + reflexivity.
    + split.
      * rewrite (lp_run_add 10 (k1 + (k2 + 2)) lp_reset).
        2: { rewrite lp_run_setup. exact P10_halted. }
        rewrite lp_run_setup.
        rewrite (lp_run_add k1 (k2 + 2) P10).
        2: { rewrite Hrun1. exact (lf_halted Hfr1). }
        rewrite Hrun1.
        rewrite (lp_run_add k2 2 X1).
        2: { rewrite Hrun2. exact (lf_halted Hfr2). }
        rewrite Hrun2.
        exact Hrun3.
      * split; [exact Hpc3|].
        split; [exact Hhalt3|].
        split; [exact Hr11|].
        split.
        -- exact Hcfinal.
        -- split.
           ++ rewrite Hcfinal. exact initial_final_state.
           ++ split; [rewrite Hcfinal; exact initial_final_head|
                      rewrite Hcfinal; exact initial_final_halted].
Qed.
