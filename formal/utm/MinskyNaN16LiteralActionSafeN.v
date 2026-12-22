(** * Tape-size-parameterized action and writeback safety

    The [lp_run_safeN] mirrors of the action prelude, move branch and
    writeback safety certificates in [MinskyNaN16LiteralActionPrelude].
    The only parameterized side condition is the store-address bound in
    [LPInstrSideN], which uses [image_len_of tn]. *)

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
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralActionPreludeN MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN.

(** ** Action prelude *)

Lemma action_prelude1_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_run_safeN tn 1 L fixture_prog_full.
Proof.
  intros tn L j head H. eapply lp_run_safe_one_stepN.
  - apply (AIN_halted tn L j head H).
  - rewrite (AIN_pc tn L j head H).
    rewrite (AIN_code tn L j head H 57 ltac:(lia)). reflexivity.
  - rewrite (AIN_pc tn L j head H). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma A1_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_run_safeN tn 1 (A1N tn L) fixture_prog_full.
Proof.
  intros tn L j head H. eapply lp_run_safe_one_stepN.
  - apply (A1_haltedN tn L j head H).
  - rewrite (A1_pcN tn L j head H).
    rewrite (A1_codeN tn L j head H 58 ltac:(lia)). reflexivity.
  - rewrite (A1_pcN tn L j head H). reflexivity.
  - apply LPInstrSideN_st; [lia|lia|].
    rewrite (reg3_of_N (A1N tn L) head (A1_regN3N tn L j head H)).
    pose proof (AIN_head tn L j head H).
    unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma A2_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_run_safeN tn 1 (A2N tn L) fixture_prog_full.
Proof.
  intros tn L j head H. eapply lp_run_safe_one_stepN.
  - apply (A2_haltedN tn L j head H).
  - rewrite (A2_pcN tn L j head H).
    rewrite (A2_codeN tn L j head H 59 ltac:(lia)). reflexivity.
  - rewrite (A2_pcN tn L j head H). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma A3_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_run_safeN tn 1 (A3N tn L) fixture_prog_full.
Proof.
  intros tn L j head H. eapply lp_run_safe_one_stepN.
  - apply (A3_haltedN tn L j head H).
  - rewrite (A3_pcN tn L j head H).
    rewrite (A3_codeN tn L j head H 60 ltac:(lia)). reflexivity.
  - rewrite (A3_pcN tn L j head H). reflexivity.
  - apply LPInstrSideN_movi; [lia|lia|].
    apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma A4_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_run_safeN tn 1 (A4N tn L) fixture_prog_full.
Proof.
  intros tn L j head H. eapply lp_run_safe_one_stepN.
  - apply (A4_haltedN tn L j head H).
  - rewrite (A4_pcN tn L j head H).
    rewrite (A4_codeN tn L j head H 61 ltac:(lia)). reflexivity.
  - rewrite (A4_pcN tn L j head H). reflexivity.
  - apply LPInstrSideN_cmp; lia.
Qed.

Lemma A5_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_run_safeN tn 1 (A5N tn L) fixture_prog_full.
Proof.
  intros tn L j head H. eapply lp_run_safe_one_stepN.
  - apply (A5_haltedN tn L j head H).
  - rewrite (A5_pcN tn L j head H).
    rewrite (A5_codeN tn L j head H 62 ltac:(lia)). reflexivity.
  - rewrite (A5_pcN tn L j head H). reflexivity.
  - apply LPInstrSideN_jmp.
    rewrite (A5_kN tn L j head H), N_ltb_zero_false.
    apply pack_k_lf_false_neq3.
Qed.

Lemma action_prelude_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_run_safeN tn 6 L fixture_prog_full.
Proof.
  intros tn L j head H.
  change (lp_run_safeN tn (1 + 5) L fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 1) (b := 5).
  - apply (action_prelude1_safeN tn L j head H).
  - rewrite (lp_run_one_step_eqN tn L (AIN_halted tn L j head H)).
    rewrite (A1_stepN tn L j head H).
    change (lp_run_safeN tn (1 + 4) (A1N tn L) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 4).
    + apply (A1_safeN tn L j head H).
    + rewrite (lp_run_one_step_eqN tn (A1N tn L) (A1_haltedN tn L j head H)).
      rewrite (A2_stepN tn L j head H).
      change (lp_run_safeN tn (1 + 3) (A2N tn L) fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 1) (b := 3).
      * apply (A2_safeN tn L j head H).
      * rewrite (lp_run_one_step_eqN tn (A2N tn L) (A2_haltedN tn L j head H)).
        rewrite (A3_stepN tn L j head H).
        change (lp_run_safeN tn (1 + 2) (A3N tn L) fixture_prog_full).
        eapply lp_run_safe_appendN with (a := 1) (b := 2).
        -- apply (A3_safeN tn L j head H).
        -- rewrite (lp_run_one_step_eqN tn (A3N tn L)
             (A3_haltedN tn L j head H)).
           rewrite (A4_stepN tn L j head H).
           change (lp_run_safeN tn (1 + 1) (A4N tn L) fixture_prog_full).
           eapply lp_run_safe_appendN with (a := 1) (b := 1).
           ++ apply (A4_safeN tn L j head H).
           ++ rewrite (lp_run_one_step_eqN tn (A4N tn L)
                (A4_haltedN tn L j head H)).
              rewrite (A5_stepN tn L j head H).
              exact (A5_safeN tn L j head H).
Qed.

(** ** Move branches *)

Lemma DL1_safeN :
  forall tn L j head, ActionInvN tn L j head -> 0 < head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run_safeN tn 1 (DL1N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hpos Hmove. eapply lp_run_safe_one_stepN.
  - apply (DL1_haltedN tn L j head H).
  - rewrite (DL1_pcN tn L j head H Hmove).
    rewrite (DL1_codeN tn L j head H 68 ltac:(lia)). reflexivity.
  - rewrite (DL1_pcN tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_jmp.
    unfold DL1N. rewrite lp_execN_sub_k.
    rewrite (A6_regN2N tn L j head H), (A6_regN13N tn L j head H).
    assert (Hhead1 : 1 <= head) by lia.
    rewrite (N_ltb_nat_one_false_local head Hhead1).
    apply pack_k_lf_false_neq3.
Qed.

Lemma DL2_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run_safeN tn 1 (DL2N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hmove. eapply lp_run_safe_one_stepN.
  - apply (DL2_haltedN tn L j head H).
  - rewrite (DL2_pcN tn L j head H Hmove).
    rewrite (DL2_codeN tn L j head H 70 ltac:(lia)). reflexivity.
  - rewrite (DL2_pcN tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_st; [lia|lia|].
    unfold lget_reg. rewrite (DL2_regN0_genN tn L), (AIN_reg0 tn L j head H).
    cbn. unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma A6_safe_move0N :
  forall tn L j head, ActionInvN tn L j head -> 0 < head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run_safeN tn 1 (A6N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hpos Hmove. eapply lp_run_safe_one_stepN.
  - apply (A6_haltedN tn L j head H).
  - rewrite (A6_pc_move0N tn L j head H Hmove).
    rewrite (A6_codeN tn L j head H 67 ltac:(lia)). reflexivity.
  - rewrite (A6_pc_move0N tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_sub_local; [lia|lia|lia|lia|].
    rewrite (A6_regN13N tn L j head H), (A6_regN2N tn L j head H).
    rewrite Nat2N.id. cbn. lia.
Qed.

Lemma A6_safe_move_ne0N :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 1 (A6N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hmove. eapply lp_run_safe_one_stepN.
  - apply (A6_haltedN tn L j head H).
  - rewrite (A6_pc_move_ne0N tn L j head H Hmove).
    rewrite (A6_codeN tn L j head H 63 ltac:(lia)). reflexivity.
  - rewrite (A6_pc_move_ne0N tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_movi; [lia|lia|].
    apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma action_move0_safeN :
  forall tn L j head, ActionInvN tn L j head -> 0 < head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run_safeN tn 2 (A6N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hpos Hmove.
  change (lp_run_safeN tn (1 + 1) (A6N tn L) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 1) (b := 1).
  - apply (A6_safe_move0N tn L j head H Hpos Hmove).
  - rewrite (lp_run_one_step_eqN tn (A6N tn L) (A6_haltedN tn L j head H)).
    rewrite (DL1_stepN tn L j head H Hmove).
    apply (DL1_safeN tn L j head H Hpos Hmove).
Qed.

Lemma DR2_k_move1N :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_k (DR2N tn L) = 1.
Proof.
  intros tn L j head H Hmove.
  rewrite (DR2_kN tn L j head H), Hmove. vm_compute. reflexivity.
Qed.

Lemma DR2_k_move2N :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_k (DR2N tn L) = 2.
Proof.
  intros tn L j head H Hmove.
  rewrite (DR2_kN tn L j head H), Hmove. vm_compute. reflexivity.
Qed.

Lemma DR1_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 1 (DR1N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hmove. eapply lp_run_safe_one_stepN.
  - apply (DR1_haltedN tn L j head H).
  - rewrite (DR1_pcN tn L j head H Hmove).
    rewrite (DR1_codeN tn L j head H 64 ltac:(lia)). reflexivity.
  - rewrite (DR1_pcN tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_cmp; lia.
Qed.

Lemma DR2_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 1 (DR2N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hmove. eapply lp_run_safe_one_stepN.
  - apply (DR2_haltedN tn L j head H).
  - rewrite (DR2_pcN tn L j head H Hmove).
    rewrite (DR2_codeN tn L j head H 65 ltac:(lia)). reflexivity.
  - rewrite (DR2_pcN tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_jmp.
    rewrite (DR2_kN tn L j head H). apply pack_k_eqb_ltb_neq3.
Qed.

Lemma DR3_safe_move1N :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_run_safeN tn 1 (DR3N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hmove. eapply lp_run_safe_one_stepN.
  - apply (DR3_haltedN tn L j head H).
  - rewrite (DR3_pc_move1N tn L j head H Hmove).
    rewrite (DR3_codeN tn L j head H 66 ltac:(lia)). reflexivity.
  - rewrite (DR3_pc_move1N tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_jmp.
    unfold DR3N. rewrite lp_execN_jmp_k.
    rewrite (DR2_k_move1N tn L j head H Hmove). discriminate.
Qed.

Lemma DR3_safe_move2N :
  forall tn L j head, ActionInvN tn L j head -> tn < 2 ^ 32 ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_run_safeN tn 1 (DR3N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Htn Hmove. eapply lp_run_safe_one_stepN.
  - apply (DR3_haltedN tn L j head H).
  - rewrite (DR3_pc_move2N tn L j head H Hmove).
    rewrite (DR3_codeN tn L j head H 69 ltac:(lia)). reflexivity.
  - rewrite (DR3_pc_move2N tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_add_local; [lia|lia|lia|lia|].
    rewrite (DR3_regN2N tn L j head H), (DR3_regN13N tn L j head H).
    change (N.to_nat (N.of_nat head) + 1 < 2 ^ 32).
    rewrite Nat2N.id.
    pose proof (AIN_head tn L j head H). lia.
Qed.

Lemma DM_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_run_safeN tn 1 (DMN tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hmove. eapply lp_run_safe_one_stepN.
  - apply (DM_haltedN tn L j head H).
  - rewrite (DM_pcN tn L j head H Hmove).
    rewrite (DM_codeN tn L j head H 70 ltac:(lia)). reflexivity.
  - rewrite (DM_pcN tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_st; [lia|lia|].
    unfold lget_reg. rewrite (DM_regN0_genN tn L), (AIN_reg0 tn L j head H).
    cbn. unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma DR4_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_run_safeN tn 1 (DR4N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hmove. eapply lp_run_safe_one_stepN.
  - apply (DR4_haltedN tn L j head H).
  - rewrite (DR4_pcN tn L j head H Hmove).
    rewrite (DR4_codeN tn L j head H 70 ltac:(lia)). reflexivity.
  - rewrite (DR4_pcN tn L j head H Hmove). reflexivity.
  - apply LPInstrSideN_st; [lia|lia|].
    unfold lget_reg. rewrite (DR4_regN0_genN tn L), (AIN_reg0 tn L j head H).
    cbn. unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma action_move1_safeN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_run_safeN tn 4 (A6N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Hmove.
  assert (Hne : nth 3 (nth j fixture_table []) 0 <> 0) by lia.
  change (lp_run_safeN tn (1 + 3) (A6N tn L) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 1) (b := 3).
  - apply (A6_safe_move_ne0N tn L j head H Hne).
  - rewrite (lp_run_one_step_eqN tn (A6N tn L) (A6_haltedN tn L j head H)).
    rewrite (DR1_stepN tn L j head H Hne).
    change (lp_run_safeN tn (1 + 2) (DR1N tn L) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 2).
    + apply (DR1_safeN tn L j head H Hne).
    + rewrite (lp_run_one_step_eqN tn (DR1N tn L)
        (DR1_haltedN tn L j head H)).
      rewrite (DR2_stepN tn L j head H Hne).
      change (lp_run_safeN tn (1 + 1) (DR2N tn L) fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 1) (b := 1).
      * apply (DR2_safeN tn L j head H Hne).
      * rewrite (lp_run_one_step_eqN tn (DR2N tn L)
          (DR2_haltedN tn L j head H)).
        rewrite (DR3_stepN tn L j head H Hne).
        apply (DR3_safe_move1N tn L j head H Hmove).
Qed.

Lemma action_move2_safeN :
  forall tn L j head, ActionInvN tn L j head -> tn < 2 ^ 32 ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_run_safeN tn 4 (A6N tn L) fixture_prog_full.
Proof.
  intros tn L j head H Htn Hmove.
  assert (Hne : nth 3 (nth j fixture_table []) 0 <> 0) by lia.
  change (lp_run_safeN tn (1 + 3) (A6N tn L) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 1) (b := 3).
  - apply (A6_safe_move_ne0N tn L j head H Hne).
  - rewrite (lp_run_one_step_eqN tn (A6N tn L) (A6_haltedN tn L j head H)).
    rewrite (DR1_stepN tn L j head H Hne).
    change (lp_run_safeN tn (1 + 2) (DR1N tn L) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 2).
    + apply (DR1_safeN tn L j head H Hne).
    + rewrite (lp_run_one_step_eqN tn (DR1N tn L)
        (DR1_haltedN tn L j head H)).
      rewrite (DR2_stepN tn L j head H Hne).
      change (lp_run_safeN tn (1 + 1) (DR2N tn L) fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 1) (b := 1).
      * apply (DR2_safeN tn L j head H Hne).
      * rewrite (lp_run_one_step_eqN tn (DR2N tn L)
          (DR2_haltedN tn L j head H)).
        rewrite (DR3_stepN tn L j head H Hne).
        apply (DR3_safe_move2N tn L j head H Htn Hmove).
Qed.

(** ** Writeback *)

Lemma W1_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_run_safeN tn 1 X fixture_prog_full.
Proof.
  intros tn X j nh H. eapply lp_run_safe_one_stepN.
  - apply (win_halted tn X j nh H).
  - rewrite (win_pc tn X j nh H).
    rewrite (win_code tn X j nh H 70 ltac:(lia)). reflexivity.
  - rewrite (win_pc tn X j nh H). reflexivity.
  - apply LPInstrSideN_st; [lia|lia|].
    unfold lget_reg. rewrite (win_reg0 tn X j nh H). cbn.
    unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma W2_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_run_safeN tn 1 (W1N tn X) fixture_prog_full.
Proof.
  intros tn X j nh H. eapply lp_run_safe_one_stepN.
  - apply (W1_haltedN tn X j nh H).
  - rewrite (W1_pcN tn X j nh H).
    rewrite (W1_codeN tn X j nh H 71 ltac:(lia)). reflexivity.
  - rewrite (W1_pcN tn X j nh H). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma W3_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_run_safeN tn 1 (W2N tn X) fixture_prog_full.
Proof.
  intros tn X j nh H. eapply lp_run_safe_one_stepN.
  - apply (W2_haltedN tn X j nh H).
  - rewrite (W2_pcN tn X j nh H).
    rewrite (W2_codeN tn X j nh H 72 ltac:(lia)). reflexivity.
  - rewrite (W2_pcN tn X j nh H). reflexivity.
  - apply LPInstrSideN_st; [lia|lia|].
    unfold lget_reg. rewrite (W2_reg0N tn X j nh H). cbn.
    unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma W4_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_run_safeN tn 1 (W3N tn X) fixture_prog_full.
Proof.
  intros tn X j nh H. eapply lp_run_safe_one_stepN.
  - apply (W3_haltedN tn X j nh H).
  - rewrite (W3_pcN tn X j nh H).
    rewrite (W3_codeN tn X j nh H 73 ltac:(lia)). reflexivity.
  - rewrite (W3_pcN tn X j nh H). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma W5_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_run_safeN tn 1 (W4N tn X) fixture_prog_full.
Proof.
  intros tn X j nh H. eapply lp_run_safe_one_stepN.
  - apply (W4_haltedN tn X j nh H).
  - rewrite (W4_pcN tn X j nh H).
    rewrite (W4_codeN tn X j nh H 74 ltac:(lia)). reflexivity.
  - rewrite (W4_pcN tn X j nh H). reflexivity.
  - apply LPInstrSideN_cmp; lia.
Qed.

Lemma W5_jmp_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_run_safeN tn 1 (W5N tn X) fixture_prog_full.
Proof.
  intros tn X j nh H. eapply lp_run_safe_one_stepN.
  - apply (W5_haltedN tn X j nh H).
  - rewrite (W5_pcN tn X j nh H).
    rewrite (W5_codeN tn X j nh H 75 ltac:(lia)). reflexivity.
  - rewrite (W5_pcN tn X j nh H). reflexivity.
  - apply LPInstrSideN_jmp.
    rewrite (W5_kN tn X j nh H), N_ltb_zero_false.
    apply pack_k_lf_false_neq3.
Qed.

Lemma writeback_common_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_run_safeN tn 6 X fixture_prog_full.
Proof.
  intros tn X j nh H.
  change (lp_run_safeN tn (1 + 5) X fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 1) (b := 5).
  - apply (W1_safeN tn X j nh H).
  - rewrite (lp_run_one_step_eqN tn X (win_halted tn X j nh H)).
    rewrite (W1_stepN tn X j nh H).
    change (lp_run_safeN tn (1 + 4) (W1N tn X) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 4).
    + apply (W2_safeN tn X j nh H).
    + rewrite (lp_run_one_step_eqN tn (W1N tn X) (W1_haltedN tn X j nh H)).
      rewrite (W2_stepN tn X j nh H).
      change (lp_run_safeN tn (1 + 3) (W2N tn X) fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 1) (b := 3).
      * apply (W3_safeN tn X j nh H).
      * rewrite (lp_run_one_step_eqN tn (W2N tn X) (W2_haltedN tn X j nh H)).
        rewrite (W3_stepN tn X j nh H).
        change (lp_run_safeN tn (1 + 2) (W3N tn X) fixture_prog_full).
        eapply lp_run_safe_appendN with (a := 1) (b := 2).
        -- apply (W4_safeN tn X j nh H).
        -- rewrite (lp_run_one_step_eqN tn (W3N tn X)
             (W3_haltedN tn X j nh H)).
           rewrite (W4_stepN tn X j nh H).
           change (lp_run_safeN tn (1 + 1) (W4N tn X) fixture_prog_full).
           eapply lp_run_safe_appendN with (a := 1) (b := 1).
           ++ apply (W5_safeN tn X j nh H).
           ++ rewrite (lp_run_one_step_eqN tn (W4N tn X)
                (W4_haltedN tn X j nh H)).
              rewrite (W5_stepN tn X j nh H).
              exact (W5_jmp_safeN tn X j nh H).
Qed.

Lemma W6_safe_halt0N :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safeN tn 1 (W6N tn X) fixture_prog_full.
Proof.
  intros tn X j nh H Hhalt. eapply lp_run_safe_one_stepN.
  - apply (W6_haltedN tn X j nh H).
  - rewrite (W6_pc_halt0N tn X j nh H Hhalt).
    rewrite (W6_codeN tn X j nh H 78 ltac:(lia)). reflexivity.
  - rewrite (W6_pc_halt0N tn X j nh H Hhalt). reflexivity.
  - change True. exact I.
Qed.

Lemma WH1_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 1 (W6N tn X) fixture_prog_full.
Proof.
  intros tn X j nh H Hhalt. eapply lp_run_safe_one_stepN.
  - apply (W6_haltedN tn X j nh H).
  - rewrite (W6_pc_halt1N tn X j nh H Hhalt).
    rewrite (W6_codeN tn X j nh H 76 ltac:(lia)). reflexivity.
  - rewrite (W6_pc_halt1N tn X j nh H Hhalt). reflexivity.
  - apply LPInstrSideN_movi; [lia|lia|].
    apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma WH2_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 1 (WH1N tn X) fixture_prog_full.
Proof.
  intros tn X j nh H Hhalt. eapply lp_run_safe_one_stepN.
  - apply (WH1_haltedN tn X j nh H).
  - rewrite (WH1_pcN tn X j nh H Hhalt).
    rewrite (WH1_codeN tn X j nh H 77 ltac:(lia)). reflexivity.
  - rewrite (WH1_pcN tn X j nh H Hhalt). reflexivity.
  - apply LPInstrSideN_st; [lia|lia|].
    unfold lget_reg. rewrite (WH1_reg0N tn X j nh H). cbn.
    unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
Qed.

Lemma WH3_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 1 (WH2N tn X) fixture_prog_full.
Proof.
  intros tn X j nh H Hhalt. eapply lp_run_safe_one_stepN.
  - apply (WH2_haltedN tn X j nh H).
  - rewrite (WH2_pcN tn X j nh H Hhalt).
    rewrite (WH2_codeN tn X j nh H 78 ltac:(lia)). reflexivity.
  - rewrite (WH2_pcN tn X j nh H Hhalt). reflexivity.
  - change True. exact I.
Qed.

Lemma writeback_halt0_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safeN tn 7 X fixture_prog_full.
Proof.
  intros tn X j nh H Hhalt.
  change (lp_run_safeN tn (6 + 1) X fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 6) (b := 1).
  - apply (writeback_common_safeN tn X j nh H).
  - rewrite (writeback_common_runN tn X j nh H).
    apply (W6_safe_halt0N tn X j nh H Hhalt).
Qed.

Lemma writeback_halt1_safeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 9 X fixture_prog_full.
Proof.
  intros tn X j nh H Hhalt.
  change (lp_run_safeN tn (6 + 3) X fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 6) (b := 3).
  - apply (writeback_common_safeN tn X j nh H).
  - rewrite (writeback_common_runN tn X j nh H).
    change (lp_run_safeN tn (1 + 2) (W6N tn X) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 2).
    + apply (WH1_safeN tn X j nh H Hhalt).
    + rewrite (lp_run_one_step_eqN tn (W6N tn X) (W6_haltedN tn X j nh H)).
      rewrite (WH1_stepN tn X j nh H Hhalt).
      change (lp_run_safeN tn (1 + 1) (WH1N tn X) fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 1) (b := 1).
      * apply (WH2_safeN tn X j nh H Hhalt).
      * rewrite (lp_run_one_step_eqN tn (WH1N tn X)
          (WH1_haltedN tn X j nh H)).
        rewrite (WH2_stepN tn X j nh H Hhalt).
        apply (WH3_safeN tn X j nh H Hhalt).
Qed.

Print Assumptions action_prelude_safeN.
Print Assumptions action_move0_safeN.
Print Assumptions action_move1_safeN.
Print Assumptions action_move2_safeN.
Print Assumptions writeback_halt0_safeN.
Print Assumptions writeback_halt1_safeN.
