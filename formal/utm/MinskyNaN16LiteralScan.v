(** * Generic skip-phase safety for the literal scan loop

    This module keeps the skip-phase induction out of
    [MinskyNaN16LiteralValue.v].  It uses only the nine-step safety
    certificate and the run equality of one scan block; no iterated-state
    Fixpoint is needed for safety. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralStaticSafety MinskyNaN16RunConcrete
  MinskyAddressRefinement MinskyNaN16LiteralValue.

Lemma scan_iter_safe :
  forall c K j r7 r9 n,
    j + n <= 40 ->
    lp_run_safe (9 * n) (Scan c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 n. revert j r7 r9.
  induction n as [|n IH]; intros j r7 r9 Hle.
  - simpl. exact I.
  - assert (Hj : j < 40) by lia.
    assert (Hle' : j + 1 + n <= 40) by lia.
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    rewrite Hfuel.
    eapply lp_run_safe_append with (a := 9) (b := 9 * n).
    + apply (Scan_run_safe_nine c K j r7 r9 Hj).
    + destruct (Scan_step_full c K j r7 r9 Hj) as [Hrun _].
      rewrite Hrun.
      apply (IH (j + 1) _ _ Hle').
Qed.

Print Assumptions scan_iter_safe.
