(** * Tape-size-parameterized safety for the run100 loop

    [body_step_memory_fullN] packages the [N] body-step memory result
    with the synchronized [body_fuel] safety certificate, and
    [body_iter_run_safeN]/[body_iters_run_safeN] iterate it over
    [ok_runN]. *)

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
  MinskyNaN16LiteralBodyStepN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralStepSafeN MinskyNaN16LiteralActionSafeN
  MinskyNaN16LiteralScanSafeN MinskyNaN16LiteralBodySafeN
  MinskyNaN16LiteralLoopControlN MinskyNaN16LiteralLoopFrameN
  MinskyNaN16LiteralLoopStepN MinskyNaN16LiteralLoopHaltN
  MinskyNaN16LiteralLoopIterN MinskyNaN16LiteralBodySafe
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopStep
  MinskyNaN16LiteralLoopHalt MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopSafe.

Theorem body_step_memory_fullN :
  forall tn L c K head e,
    tape_lo + tn <= 2 ^ 32 ->
    a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    StepInvN tn L (a_state c) head ->
    a_state c < 23 ->
    a_tape c (a_head c) < 8 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    lget_regN (lp_reg (SP11N tn L)) 4 =
      N.of_nat (a_tape c (a_head c)) ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < tn ->
    WindowTapeWN tn (lp_mem L) c K tn ->
    (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N ->
    exists k X,
      lp_runN tn k L = X /\
      BodyPostN tn L X /\
      lp_mem X = BodyMemN tn L head
        (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) /\
      word_payload (mem_getN tn (lp_mem X) 100) =
        N.of_nat (a_state (address_step_with find_entry c)) /\
      word_payload (mem_getN tn (lp_mem X) 101) =
        N.of_nat (BodyNewHead (e_move e) head) /\
      word_payload (mem_getN tn (lp_mem X) 102) =
        (if a_halted (address_step_with find_entry c) then 1 else 0)%N /\
      WindowTapeWN tn (lp_mem X) (address_step_with find_entry c) K tn /\
      lp_run_safeN tn k L fixture_prog_full.
Proof.
  intros tn L c K head e Htn Hhalt Hfind Hstep Hst Hsym Hall Hload Hzero
    H13 Hah Hpos Hsucc Hwin Hnh.
  set (c' := address_step_with find_entry c).
  assert (Hc' : c' =
      {| a_state := e_to e;
         a_head := (a_head c + e_move e)%Z;
         a_tape := write_at (a_tape c) (a_head c) (e_write e);
         a_halted := e_halt e |}).
  { unfold c'. unfold address_step_with.
    rewrite Hhalt, Hfind. reflexivity. }
  destruct (body_run_generic_fullN tn L (a_state c) head
    (a_tape c (a_head c)) e
    Hstep Hzero H13 Hst Hsym Hload Hall Htn Hfind Hpos Hsucc)
    as [X [Hrun [Hpost [Hmem Hsafe]]]].
  assert (Hwf : MemP_wfN tn (lp_mem L)) by exact (SIN_wf tn L _ _ Hstep).
  assert (Hhead : head < tn) by exact (SIN_head_bound tn L _ _ Hstep).
  assert (Hw4 : (N.of_nat (nth 4
      (nth (8 * a_state c + a_tape c (a_head c)) fixture_table [])
      0%nat) < 2 ^ 32)%N).
  { apply nat_lt_two32_N.
    apply Nat.lt_trans with 23.
    - apply (fixture_to_lt23 (a_state c) (a_tape c (a_head c)) Hst Hsym).
    - apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (Hw2 : (N.of_nat (nth 2
      (nth (8 * a_state c + a_tape c (a_head c)) fixture_table [])
      0%nat) < 2 ^ 32)%N).
  { apply nat_lt_two32_N.
    apply Nat.lt_trans with 8.
    - apply (fixture_write_lt8 (a_state c) (a_tape c (a_head c)) Hst Hsym).
    - apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (P100 : word_payload (mem_getN tn (lp_mem X) 100) =
      N.of_nat (a_state c')).
  { rewrite Hmem.
    rewrite (BodyMem_payload100N tn L head
      (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead Hw4).
    rewrite (fixture_row_field4 (a_state c) (a_tape c (a_head c)) e
      Hst Hsym Hfind).
    rewrite Hc'. cbn. reflexivity. }
  assert (P101 : word_payload (mem_getN tn (lp_mem X) 101) =
      N.of_nat (BodyNewHead (e_move e) head)).
  { rewrite Hmem.
    apply (BodyMem_payload101N tn L head
      (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead Hnh). }
  assert (P102 : word_payload (mem_getN tn (lp_mem X) 102) =
      (if a_halted c' then 1 else 0)%N).
  { rewrite Hmem. rewrite Hc'.
    apply (BodyMem_payload102N tn L head
      (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead Hzero). }
  assert (Pwin : WindowTapeWN tn (lp_mem X) c' K tn).
  { rewrite Hmem.
    apply (WindowTapeWN_same_tape tn
      (BodyMemN tn L head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e))
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth (8 * a_state c + a_tape c (a_head c))
                       fixture_table []) 0);
         a_halted := a_halted c |}
      c' K tn).
    - rewrite Hc'. cbn [a_tape].
      rewrite (fixture_row_field2 (a_state c) (a_tape c (a_head c)) e
        Hst Hsym Hfind).
      reflexivity.
    - apply (BodyMem_windowWN tn L c K tn head
        (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e)).
      + lia.
      + exact Hwf.
      + exact Hhead.
      + exact Hw2.
      + exact Hah.
      + exact Hwin. }
  exists (body_fuel (a_state c) (a_tape c (a_head c)) e), X.
  split; [exact Hrun|split; [exact Hpost|split; [exact Hmem|]]].
  - split; [exact P100|split; [exact P101|split; [exact P102|split; [exact Pwin|exact Hsafe]]]].
Qed.

Print Assumptions body_step_memory_fullN.

Lemma loop_sub_safeN :
  forall tn L n, 0 < n -> AtCounterN tn L (S n) ->
    lp_run_safeN tn 1 L fixture_prog_full.
Proof.
  intros tn L n Hpos H. eapply lp_run_safe_one_stepN.
  - apply (AtCounterN_halted tn L (S n) H).
  - rewrite (AtCounterN_pc tn L (S n) H).
    rewrite (AtCounterN_code tn L (S n) H 32 ltac:(lia)). reflexivity.
  - rewrite (AtCounterN_pc tn L (S n) H). reflexivity.
  - apply LPInstrSideN_sub_local; [lia|lia|lia|lia|].
    rewrite (AtCounterN_regN13 tn L (S n) H).
    rewrite (AtCounterN_regN11 tn L (S n) H).
    rewrite Nat2N.id. cbn. lia.
Qed.

Lemma loop_test_safeN :
  forall tn L n, 0 < n -> AtCounterN tn L (S n) ->
    lp_run_safeN tn 1 (SubStateN tn L) fixture_prog_full.
Proof.
  intros tn L n Hpos H. eapply lp_run_safe_one_stepN.
  - apply (SubStateN_halted tn L (S n) H).
  - rewrite (SubStateN_pc tn L (S n) H).
    rewrite (SubStateN_mem tn L).
    rewrite (AtCounterN_code tn L (S n) H 33 ltac:(lia)). reflexivity.
  - rewrite (SubStateN_pc tn L (S n) H). reflexivity.
  - apply LPInstrSideN_jmp.
    unfold SubStateN. rewrite lp_execN_sub_k.
    rewrite (AtCounterN_regN11 tn L (S n) H),
      (AtCounterN_regN13 tn L (S n) H).
    rewrite (N_ltb_nat_one_false_local (S n) ltac:(lia)).
    apply pack_k_lf_false_neq3.
Qed.

Lemma loop_call_safeN :
  forall tn L, AtCallTN tn L ->
    lp_run_safeN tn 1 L fixture_prog_full.
Proof.
  intros tn L H. eapply lp_run_safe_one_stepN.
  - apply (AtCallTN_halted tn L H).
  - rewrite (AtCallTN_pc tn L H).
    rewrite (AtCallTN_code tn L H 31 ltac:(lia)). reflexivity.
  - rewrite (AtCallTN_pc tn L H). reflexivity.
  - apply LPInstrSideN_call. rewrite (AtCallTN_pc tn L H). lia.
Qed.

Lemma loop_control_safeN :
  forall tn L n, 0 < n -> S n < 2 ^ 32 ->
    AtCounterN tn L (S n) ->
    lp_run_safeN tn 3 L fixture_prog_full.
Proof.
  intros tn L n Hpos Hlt H.
  destruct (loop_sub_jmp_succN tn L n Hpos Hlt H)
    as [Hrun [HpcT [HhaltT [Hr11T HmemT]]]].
  change (lp_run_safeN tn (2 + 1) L fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 2) (b := 1).
  - change (lp_run_safeN tn (1 + 1) L fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 1).
    + apply (loop_sub_safeN tn L n Hpos H).
    + rewrite (lp_run_one_step_eqN tn L (AtCounterN_halted tn L (S n) H)).
      rewrite (SubStateN_step tn L (S n) H).
      apply (loop_test_safeN tn L n Hpos H).
  - rewrite Hrun.
    apply (loop_call_safeN tn (TestStateN tn L)).
    apply (TestStateN_AtCallTN tn L n Hpos H HpcT).
Qed.

Print Assumptions loop_control_safeN.

Theorem body_iter_run_safeN :
  forall tn L c K n head e,
    0 < n -> S n < 2 ^ 32 ->
    LoopFrameN tn L c K (S n) head ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    e_halt e = false ->
    0 < BodyNewHead (e_move e) head ->
    BodyNewHead (e_move e) head + 1 < tn ->
    exists k X,
      lp_runN tn k L = X /\
      LoopFrameN tn X (address_step_with find_entry c) K n
        (BodyNewHead (e_move e) head) /\
      lp_run_safeN tn k L fixture_prog_full.
Proof.
  intros tn L c K n head e Hnpos Hnlt Hfr Hfind Hhalt Hnhpos Hnhsucc.
  pose proof (lfn_ahalted Hfr) as Hah.
  pose proof (lfn_head_eq Hfr) as Hahd.
  pose proof (lfn_head_bound Hfr) as Hhead.
  pose proof (lfn_wf Hfr) as Hwf.
  pose proof (lfn_tape_bound Hfr) as Htn.
  assert (Hcounter : AtCounterN tn L (S n)).
  { unfold AtCounterN. split; [exact (lfn_pc Hfr)|].
    split; [exact (lfn_halted Hfr)|].
    split; [exact (lfn_len Hfr)|].
    split; [exact (lfn_code Hfr)|].
    split; [exact (lfn_r11 Hfr)| exact (lfn_r13 Hfr)]. }
  destruct (loop_sub_jmp_succN tn L n Hnpos Hnlt Hcounter)
    as [Hrun2 [HpcT [HhaltT [Hr11T HmemT]]]].
  assert (Hcall : AtCallTN tn (TestStateN tn L)).
  { unfold AtCallTN. split; [exact HpcT|].
    split; [exact HhaltT|].
    split.
    - unfold TestStateN. rewrite lp_execN_reg_length.
      unfold SubStateN. rewrite lp_execN_reg_length.
      exact (lfn_len Hfr).
    - apply (TestStateN_codeN tn L (S n) Hcounter). }
  assert (Hrun3 : lp_runN tn 3 L = CallStateN tn (TestStateN tn L)).
  { change (lp_runN tn (2 + 1) L = CallStateN tn (TestStateN tn L)).
    rewrite (lp_run_addN tn 2 1 L).
    2: { rewrite Hrun2. exact HhaltT. }
    rewrite Hrun2. apply (loop_call_runN tn (TestStateN tn L) Hcall). }
  assert (Hf102 : word_payload
      (mem_getN tn (lp_mem (CallStateN tn (TestStateN tn L))) 102) = 0%N).
  { rewrite CallStateN_mem, (TestStateN_mem tn L). exact (lfn_p102 Hfr). }
  assert (HwinX : WindowTapeWN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) c K tn).
  { rewrite CallStateN_mem, (TestStateN_mem tn L).
    exact (lfn_window Hfr). }
  pose proof (lfn_code Hfr) as HcodeL.
  assert (Hsi : StepInvN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head).
  { unfold StepInvN. repeat match goal with |- _ /\ _ => split end.
    - apply CallStateN_pc.
    - apply CallStateN_halted. exact Hcall.
    - unfold CallStateN. rewrite lp_execN_reg_length.
      exact (AtCallTN_length tn (TestStateN tn L) Hcall).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact Hwf.
    - unfold CodeOKmN. intros pc Hpc.
      rewrite CallStateN_mem, (TestStateN_mem tn L).
      apply HcodeL. exact Hpc.
    - apply CallStateN_regN15. exact Hcall.
    - unfold CallStateN. rewrite (lp_execN_call_regN_neq tn _ 36 0) by lia.
      unfold TestStateN. rewrite lp_execN_jmp_regN.
      unfold SubStateN.
      rewrite (lp_execN_sub_regN_neq tn L 11 11 13 0) by lia.
      exact (lfn_r0 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (lfn_p100 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (lfn_p101 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (lfn_p99 Hfr).
    - exact Hhead. }
  assert (Hload : lget_regN
      (lp_reg (SP11N tn (CallStateN tn (TestStateN tn L)))) 4 =
      N.of_nat (a_tape c (a_head c))).
  { apply (SP11_symbolN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head c K Hsi HwinX Hahd Hf102 Htn). }
  assert (H13X : lget_regN
      (lp_reg (CallStateN tn (TestStateN tn L))) 13 = 1%N).
  { unfold CallStateN. rewrite (lp_execN_call_regN_neq tn _ 36 13) by lia.
    unfold TestStateN. rewrite lp_execN_jmp_regN.
    unfold SubStateN.
    rewrite (lp_execN_sub_regN_neq tn L 11 11 13 13) by lia.
    exact (lfn_r13 Hfr). }
  assert (HtableX : forall i, i < 184 ->
      TableRowInvN tn (lp_mem (CallStateN tn (TestStateN tn L))) i).
  { intros i Hi. rewrite CallStateN_mem, (TestStateN_mem tn L).
    apply (lfn_table Hfr). exact Hi. }
  assert (Hin : In e minsky_entries).
  { eapply fixture_entry_in.
    - exact (lfn_state Hfr).
    - apply (lfn_sym Hfr (a_head c)).
    - exact Hfind. }
  assert (Hnh : (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N).
  { apply (BodyNewHead_lt_two32_N tn e head Hin Hhead).
    unfold tape_lo in Htn; lia. }
  destruct (body_step_memory_fullN tn
    (CallStateN tn (TestStateN tn L)) c K head e
    Htn Hah Hfind Hsi (lfn_state Hfr) (lfn_sym Hfr (a_head c))
    HtableX Hload Hf102 H13X Hahd (lfn_head_pos Hfr)
    (lfn_head_succ Hfr) HwinX Hnh)
    as [k [X [Hrun [Hpost [Hmem [H100 [H101 [H102 [HwinX' Hsafe]]]]]]]]].
  destruct Hpost as
    [HpcX [HhaltX [HlenX [HcodeX [H11X [H13X' [Hr0X Hr15X]]]]]]].
  assert (Hwf' : MemP_wfN tn
      (lp_mem (CallStateN tn (TestStateN tn L)))).
  { rewrite CallStateN_mem, (TestStateN_mem tn L). exact Hwf. }
  assert (HrunAll : lp_runN tn (3 + k) L = X).
  { rewrite (lp_run_addN tn 3 k L).
    2: { rewrite Hrun3. apply (CallStateN_halted tn (TestStateN tn L) Hcall). }
    rewrite Hrun3. exact Hrun. }
  assert (Hsafe3 : lp_run_safeN tn (3 + k) L fixture_prog_full).
  { eapply lp_run_safe_appendN with (a := 3) (b := k).
    - apply (loop_control_safeN tn L n Hnpos Hnlt Hcounter).
    - rewrite Hrun3. exact Hsafe. }
  exists (3 + k), X.
  refine (conj HrunAll (conj _ Hsafe3)).
  refine {| lfn_pc := HpcX;
            lfn_halted := HhaltX;
            lfn_len := HlenX;
            lfn_code := HcodeX;
            lfn_wf := _;
            lfn_r11 := _;
            lfn_r13 := H13X';
            lfn_r0 := Hr0X;
            lfn_r15 := Hr15X;
            lfn_state := _;
            lfn_ahalted := _;
            lfn_head_eq := _;
            lfn_p100 := H100;
            lfn_p101 := H101;
            lfn_p99 := _;
            lfn_p103 := _;
            lfn_pad := _;
            lfn_p102 := _;
            lfn_window := HwinX';
            lfn_table := _;
            lfn_sym := _;
            lfn_head_bound := _;
            lfn_head_pos := Hnhpos;
            lfn_head_succ := Hnhsucc;
            lfn_tape_bound := Htn |}.
  - rewrite Hmem. apply MemP_wf_BodyMemN. exact Hwf'.
  - rewrite H11X, (CallStateN_regN11 tn (TestStateN tn L)). exact Hr11T.
  - rewrite (address_step_state c e Hah Hfind).
    apply minsky_entry_to_lt23. exact Hin.
  - rewrite (address_step_halted c e Hah Hfind). exact Hhalt.
  - rewrite (address_step_head c e Hah Hfind), Hahd.
    symmetry. apply (BodyNewHead_Z e head K Hin (lfn_head_pos Hfr)).
  - rewrite Hmem.
    transitivity (word_payload (mem_getN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) 99)).
    + apply (BodyMem_payload99N tn (CallStateN tn (TestStateN tn L))
        head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) Hwf' Hhead).
    + rewrite CallStateN_mem, (TestStateN_mem tn L).
      exact (lfn_p99 Hfr).
  - rewrite Hmem.
    transitivity (word_payload (mem_getN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) 103)).
    + apply (BodyMem_payload103N tn (CallStateN tn (TestStateN tn L))
        head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) Hwf' Hhead).
    + rewrite CallStateN_mem, (TestStateN_mem tn L).
      exact (lfn_p103 Hfr).
  - intros i Hi. rewrite Hmem.
    transitivity (mem_getN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) (1576 + i)).
    + apply (BodyMem_padN tn (CallStateN tn (TestStateN tn L))
        head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) i Hwf' Hhead Hi).
    + rewrite CallStateN_mem, (TestStateN_mem tn L).
      exact (lfn_pad Hfr i Hi).
  - rewrite H102, (address_step_halted c e Hah Hfind), Hhalt.
    reflexivity.
  - intros i Hi. rewrite Hmem.
    apply (BodyMem_tableN tn (CallStateN tn (TestStateN tn L))
      head (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) i Hwf' Hhead Hi).
    rewrite CallStateN_mem, (TestStateN_mem tn L).
    apply (lfn_table Hfr). exact Hi.
  - intros z. rewrite (address_step_tape c e Hah Hfind).
    apply write_at_lt8.
    + apply minsky_entry_write_lt8. exact Hin.
    + apply (lfn_sym Hfr).
  - lia.
Qed.

Print Assumptions body_iter_run_safeN.

Theorem body_iters_run_safeN :
  forall tn n L c K head,
    S n < 2 ^ 32 ->
    LoopFrameN tn L c K (S n) head ->
    ok_runN tn n c K = true ->
    exists k X c' head',
      lp_runN tn k L = X /\
      LoopFrameN tn X c' K 1 head' /\
      c' = address_run n address_step_indexed c /\
      lp_run_safeN tn k L fixture_prog_full.
Proof.
  induction n as [|n IH]; intros L c K head Hlt Hfr Hok.
  - exists 0, L, c, head. split; [reflexivity|split; [exact Hfr|]].
    split; [reflexivity|]. cbn. exact I.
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
    destruct (body_iter_run_safeN tn L c K (S n) head e
      ltac:(lia) Hlt Hfr Hfind Hhalt Hnhpos Hnhsucc)
      as [k1 [X1 [Hrun1 [Hfr1 Hsafe1]]]].
    assert (Hlt' : S n < 2 ^ 32) by lia.
    destruct (IH X1 (address_step_with find_entry c) K
      (BodyNewHead (e_move e) head) Hlt' Hfr1 Hok')
      as [k2 [X2 [c2 [head2 [Hrun2 [Hfr2 [Hc2 Hsafe2]]]]]]].
    exists (k1 + k2), X2, c2, head2. split.
    + rewrite (lp_run_addN tn k1 k2 L).
      2: { rewrite Hrun1. exact (lfn_halted Hfr1). }
      rewrite Hrun1. exact Hrun2.
    + split; [exact Hfr2|].
      split.
      * rewrite Hc2.
        rewrite (address_run_succ n c (lfn_ahalted Hfr)).
        reflexivity.
      * eapply lp_run_safe_appendN with (a := k1) (b := k2).
        -- exact Hsafe1.
        -- rewrite Hrun1. exact Hsafe2.
Qed.

Print Assumptions body_iters_run_safeN.

Theorem body_run100_safeN :
  forall L,
    LoopFrameN 256 L initial_address_config 128 101 166 ->
    exists k X c' head',
      lp_runN 256 k L = X /\
      LoopFrameN 256 X c' 128 1 head' /\
      c' = address_run 100 address_step_indexed initial_address_config /\
      a_state c' = 2 /\
      a_head c' = 38%Z /\
      a_halted c' = false /\
      lp_run_safeN 256 k L fixture_prog_full.
Proof.
  intros L Hfr.
  destruct (body_iters_run_safeN 256 100 L initial_address_config 128 166
    ltac:(apply Nat.lt_trans with 256; [lia|exact two32_gt_256])
    Hfr ok_run_100_initialN)
    as [k [X [c' [head' [Hrun [Hfr' [Hc' Hsafe]]]]]]].
  exists k, X, c', head'. split; [exact Hrun|].
  split; [exact Hfr'|].
  split; [exact Hc'|].
  split.
  - rewrite Hc'. exact initial_final_state.
  - split.
    + rewrite Hc'. exact initial_final_head.
    + split.
      * rewrite Hc'. exact initial_final_halted.
      * exact Hsafe.
Qed.

Print Assumptions body_run100_safeN.
