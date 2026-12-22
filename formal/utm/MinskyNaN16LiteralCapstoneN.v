(** * N = 256 compatibility and capstone

    The concrete fixture run is the [tn = 256] instance of the
    tape-size-parameterized executor.  [lp_execN_256], [lp_stepN_256],
    [lp_runN_256] and the safety equivalence identify the two semantics,
    and [fixture_bridge_and_finalN] restates the capstone with the N
    executor. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralRun
  MinskyNaN16LiteralPuts MinskyNaN16Action MinskyNaN16LiteralMemory
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralCapstone.

Lemma lp_execN_256 :
  forall L ins, lp_execN 256 L ins = lp_exec L ins.
Proof.
  intros L ins. destruct ins; cbn [lp_execN lp_exec];
    try reflexivity;
    try (rewrite mem_getN_256; reflexivity);
    try (rewrite mem_setN_256; reflexivity).
Qed.

Lemma lp_stepN_256 :
  forall L, lp_stepN 256 L = lp_step L.
Proof.
  intros L. unfold lp_stepN, lp_step. rewrite mem_getN_256.
  destruct (decode_word_p (mem_get (lp_mem L) (lp_pc L))) as [ins|].
  - rewrite lp_execN_256. reflexivity.
  - reflexivity.
Qed.

Lemma lp_runN_256 :
  forall fuel L, lp_runN 256 fuel L = lp_run fuel L.
Proof.
  induction fuel as [|fuel IH]; intros L.
  - reflexivity.
  - cbn [lp_runN lp_run].
    destruct (lp_halted L) eqn:E.
    + reflexivity.
    + rewrite lp_stepN_256. apply IH.
Qed.

Lemma LPInstrSideN_256_iff :
  forall L ins, LPInstrSideN 256 L ins <-> LPInstrSide L ins.
Proof.
  intros L ins. unfold LPInstrSideN, LPInstrSide.
  unfold image_len_of, str_lo_of, tape_hi_of, tape_lo.
  destruct ins; cbn; tauto.
Qed.

Lemma lp_run_safeN_256_iff :
  forall fuel L prog,
    lp_run_safeN 256 fuel L prog <-> lp_run_safe fuel L prog.
Proof.
  induction fuel as [|fuel IH]; intros L prog.
  - cbn; tauto.
  - cbn [lp_run_safeN lp_run_safe].
    rewrite mem_getN_256.
    destruct (lp_halted L) eqn:E.
    + tauto.
    + destruct (decode_word_p (mem_get (lp_mem L) (lp_pc L))) as [ins|].
      * rewrite lp_execN_256.
        split.
        -- intros (Hn & Hs & Ht). split.
           ++ exact Hn.
           ++ split.
              ** exact (proj1 (LPInstrSideN_256_iff L ins) Hs).
              ** exact (proj1 (IH (lp_exec L ins) prog) Ht).
        -- intros (Hn & Hs & Ht). split.
           ++ exact Hn.
           ++ split.
              ** exact (proj2 (LPInstrSideN_256_iff L ins) Hs).
              ** exact (proj2 (IH (lp_exec L ins) prog) Ht).
      * tauto.
Qed.

Theorem fixture_bridge_and_finalN :
  Rlp (lp_runN 256 21025 lp_reset)
      (vm_run_p 21025 fixture_prog_full (vm_of_lp lp_reset)) /\
  lp_halted (lp_runN 256 21025 lp_reset) = true /\
  lp_pc (lp_runN 256 21025 lp_reset) = 28 /\
  payload_word (mem_get (lp_mem (lp_runN 256 21025 lp_reset))
    action_state_addr) = 2 /\
  payload_word (mem_get (lp_mem (lp_runN 256 21025 lp_reset))
    action_head_addr) = 166 /\
  payload_word (mem_get (lp_mem (lp_runN 256 21025 lp_reset))
    action_halt_addr) = 0 /\
  lget_reg (lp_reg (lp_runN 256 21025 lp_reset)) 1 = 4357.
Proof.
  rewrite lp_runN_256.
  exact fixture_bridge_and_final.
Qed.

Print Assumptions lp_execN_256.
Print Assumptions lp_runN_256.
Print Assumptions lp_run_safeN_256_iff.
Print Assumptions fixture_bridge_and_finalN.
