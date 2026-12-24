(** * Tape-size-parameterized step prelude safety

    [lp_run_safeN] certificates for the pc 36..47 step prelude, mirroring
    the safety tower in [MinskyNaN16LiteralStepPrelude].  The stage-6
    addition uses the tape-size bound [tape_lo + tn <= 2 ^ 32] to keep
    the computed tape address below [2 ^ 32]. *)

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
  MinskyNaN16LiteralStepPrelude MinskyNaN16LiteralExecN
  MinskyNaN16LiteralStepPreludeN MinskyNaN16LiteralRunSafeN.

Lemma step_prelude1_safeN :
  forall tn L state head, StepInvN tn L state head ->
    lp_run_safeN tn 1 L fixture_prog_full.
Proof.
  intros tn L state head H. eapply lp_run_safe_one_stepN.
  - apply (SIN_halted tn L state head H).
  - rewrite (SIN_pc tn L state head H).
    rewrite (SIN_code tn L state head H 36 ltac:(lia)). reflexivity.
  - rewrite (SIN_pc tn L state head H). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma SP1_safeN :
  forall tn L state head, StepInvN tn L state head ->
    lp_run_safeN tn 1 (SP1N tn L) fixture_prog_full.
Proof.
  intros tn L state head H. eapply lp_run_safe_one_stepN.
  - apply (SP1_haltedN tn L state head H).
  - rewrite (SP1_pcN tn L state head H).
    rewrite (SP1_codeN tn L state head H 37 ltac:(lia)). reflexivity.
  - rewrite (SP1_pcN tn L state head H). reflexivity.
  - apply LPInstrSideN_cmp; lia.
Qed.

Lemma SP2_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_run_safeN tn 1 (SP2N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf. eapply lp_run_safe_one_stepN.
  - apply (SP2_haltedN tn L state head H).
  - rewrite (SP2_pcN tn L state head H).
    rewrite (SP2_codeN tn L state head H 38 ltac:(lia)). reflexivity.
  - rewrite (SP2_pcN tn L state head H). reflexivity.
  - apply LPInstrSideN_jmp.
    rewrite (SP2_kN tn L state head H), Hf. vm_compute. discriminate.
Qed.

Lemma SP3_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_run_safeN tn 1 (SP3N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf. eapply lp_run_safe_one_stepN.
  - apply (SP3_haltedN tn L state head H).
  - rewrite (SP3_pc_runN tn L state head H Hf).
    rewrite (SP3_codeN tn L state head H 39 ltac:(lia)). reflexivity.
  - rewrite (SP3_pc_runN tn L state head H Hf). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma SP4_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_run_safeN tn 1 (SP4N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf. eapply lp_run_safe_one_stepN.
  - apply (SP4_haltedN tn L state head H).
  - rewrite (SP4_pcN tn L state head H Hf).
    rewrite (SP4_codeN tn L state head H 40 ltac:(lia)). reflexivity.
  - rewrite (SP4_pcN tn L state head H Hf). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma SP5_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_run_safeN tn 1 (SP5N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf. eapply lp_run_safe_one_stepN.
  - apply (SP5_haltedN tn L state head H).
  - rewrite (SP5_pcN tn L state head H Hf).
    rewrite (SP5_codeN tn L state head H 41 ltac:(lia)). reflexivity.
  - rewrite (SP5_pcN tn L state head H Hf). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma SP6_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    tape_lo + tn <= 2 ^ 32 ->
    lp_run_safeN tn 1 (SP6N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf Htn. eapply lp_run_safe_one_stepN.
  - apply (SP6_haltedN tn L state head H).
  - rewrite (SP6_pcN tn L state head H Hf).
    rewrite (SP6_codeN tn L state head H 42 ltac:(lia)). reflexivity.
  - rewrite (SP6_pcN tn L state head H Hf). reflexivity.
  - apply LPInstrSideN_add_local; [lia|lia|lia|lia|].
    rewrite (SP6_regN3N tn L state head H Hf),
      (SP6_regN2N tn L state head H Hf).
    rewrite Nat2N.id, Nat2N.id.
    pose proof (SIN_head_bound tn L state head H).
    unfold tape_lo in *. lia.
Qed.

Lemma SP7_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_run_safeN tn 1 (SP7N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf. eapply lp_run_safe_one_stepN.
  - apply (SP7_haltedN tn L state head H).
  - rewrite (SP7_pcN tn L state head H Hf).
    rewrite (SP7_codeN tn L state head H 43 ltac:(lia)). reflexivity.
  - rewrite (SP7_pcN tn L state head H Hf). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma SP8_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_run_safeN tn 1 (SP8N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf. eapply lp_run_safe_one_stepN.
  - apply (SP8_haltedN tn L state head H).
  - rewrite (SP8_pcN tn L state head H Hf).
    rewrite (SP8_codeN tn L state head H 44 ltac:(lia)). reflexivity.
  - rewrite (SP8_pcN tn L state head H Hf). reflexivity.
  - apply LPInstrSideN_movi; [lia|lia|].
    apply Nat.lt_le_trans with 256; [lia|exact le_256_two32].
Qed.

Lemma SP9_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_run_safeN tn 1 (SP9N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf. eapply lp_run_safe_one_stepN.
  - apply (SP9_haltedN tn L state head H).
  - rewrite (SP9_pcN tn L state head H Hf).
    rewrite (SP9_codeN tn L state head H 45 ltac:(lia)). reflexivity.
  - rewrite (SP9_pcN tn L state head H Hf). reflexivity.
  - apply LPInstrSideN_movi; [lia|lia|].
    apply Nat.lt_le_trans with 256; [lia|exact le_256_two32].
Qed.

Lemma SP10_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_run_safeN tn 1 (SP10N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf. eapply lp_run_safe_one_stepN.
  - apply (SP10_haltedN tn L state head H).
  - rewrite (SP10_pcN tn L state head H Hf).
    rewrite (SP10_codeN tn L state head H 46 ltac:(lia)). reflexivity.
  - rewrite (SP10_pcN tn L state head H Hf). reflexivity.
  - apply LPInstrSideN_movi; [lia|lia|].
    apply Nat.lt_le_trans with 256; [lia|exact le_256_two32].
Qed.

Lemma step_prelude_safeN :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    tape_lo + tn <= 2 ^ 32 ->
    lp_run_safeN tn 11 L fixture_prog_full.
Proof.
  intros tn L state head H Hf Htn.
  change (lp_run_safeN tn (1 + 10) L fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 1) (b := 10).
  - apply (step_prelude1_safeN tn L state head H).
  - rewrite (lp_run_one_step_eqN tn L (SIN_halted tn L state head H)).
    rewrite (SP1_stepN tn L state head H).
    change (lp_run_safeN tn (1 + 9) (SP1N tn L) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 9).
    + apply (SP1_safeN tn L state head H).
    + rewrite (lp_run_one_step_eqN tn (SP1N tn L)
        (SP1_haltedN tn L state head H)).
      rewrite (SP2_stepN tn L state head H).
      change (lp_run_safeN tn (1 + 8) (SP2N tn L) fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 1) (b := 8).
      * apply (SP2_safeN tn L state head H Hf).
      * rewrite (lp_run_one_step_eqN tn (SP2N tn L)
          (SP2_haltedN tn L state head H)).
        rewrite (SP3_stepN tn L state head H).
        change (lp_run_safeN tn (1 + 7) (SP3N tn L) fixture_prog_full).
        eapply lp_run_safe_appendN with (a := 1) (b := 7).
        -- apply (SP3_safeN tn L state head H Hf).
        -- rewrite (lp_run_one_step_eqN tn (SP3N tn L)
             (SP3_haltedN tn L state head H)).
           rewrite (SP4_stepN tn L state head H Hf).
           change (lp_run_safeN tn (1 + 6) (SP4N tn L) fixture_prog_full).
           eapply lp_run_safe_appendN with (a := 1) (b := 6).
           ++ apply (SP4_safeN tn L state head H Hf).
           ++ rewrite (lp_run_one_step_eqN tn (SP4N tn L)
                (SP4_haltedN tn L state head H)).
              rewrite (SP5_stepN tn L state head H Hf).
              change (lp_run_safeN tn (1 + 5) (SP5N tn L) fixture_prog_full).
              eapply lp_run_safe_appendN with (a := 1) (b := 5).
              ** apply (SP5_safeN tn L state head H Hf).
              ** rewrite (lp_run_one_step_eqN tn (SP5N tn L)
                   (SP5_haltedN tn L state head H)).
                 rewrite (SP6_stepN tn L state head H Hf).
                 change (lp_run_safeN tn (1 + 4) (SP6N tn L) fixture_prog_full).
                 eapply lp_run_safe_appendN with (a := 1) (b := 4).
                 --- apply (SP6_safeN tn L state head H Hf Htn).
                 --- rewrite (lp_run_one_step_eqN tn (SP6N tn L)
                      (SP6_haltedN tn L state head H)).
                     rewrite (SP7_stepN tn L state head H Hf).
                     change (lp_run_safeN tn (1 + 3) (SP7N tn L)
                       fixture_prog_full).
                     eapply lp_run_safe_appendN with (a := 1) (b := 3).
                     +++ apply (SP7_safeN tn L state head H Hf).
                     +++ rewrite (lp_run_one_step_eqN tn (SP7N tn L)
                          (SP7_haltedN tn L state head H)).
                         rewrite (SP8_stepN tn L state head H Hf).
                         change (lp_run_safeN tn (1 + 2) (SP8N tn L)
                           fixture_prog_full).
                         eapply lp_run_safe_appendN with (a := 1) (b := 2).
                         *** apply (SP8_safeN tn L state head H Hf).
                         *** rewrite (lp_run_one_step_eqN tn (SP8N tn L)
                              (SP8_haltedN tn L state head H)).
                             rewrite (SP9_stepN tn L state head H Hf).
                             change (lp_run_safeN tn (1 + 1) (SP9N tn L)
                               fixture_prog_full).
                             eapply lp_run_safe_appendN with (a := 1) (b := 1).
                             ---- apply (SP9_safeN tn L state head H Hf).
                             ---- rewrite (lp_run_one_step_eqN tn (SP9N tn L)
                                   (SP9_haltedN tn L state head H)).
                                  rewrite (SP10_stepN tn L state head H Hf).
                                  apply (SP10_safeN tn L state head H Hf).
Qed.

Print Assumptions step_prelude_safeN.
