(** * Generic skip-phase iteration for the literal scan loop

    This module keeps the parameterized skip-phase induction out of
    [MinskyNaN16LiteralValue.v].  The named loop-head state, the nine-step
    run/safety certificates, and the post-state identity live in the value
    module; here we iterate that block over the zero-state-field prefix. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralStaticSafety MinskyNaN16RunConcrete
  MinskyAddressRefinement MinskyNaN16LiteralValue.

Fixpoint scan_run
    (c : AddressConfig) (K j : nat) (r7 r9 : N) (n : nat) : LPState :=
  match n with
  | 0 => Scan c K j r7 r9
  | S n' =>
      scan_run c K (j + 1)
        (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
        (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9) n'
  end.

Lemma scan_iter_spec :
  forall c K j r7 r9 n,
    j + n <= 40 ->
    lp_run_safe (9 * n) (Scan c K j r7 r9) fixture_prog_full /\
    lp_run (9 * n) (Scan c K j r7 r9) = scan_run c K j r7 r9 n.
Proof.
  intros c K j r7 r9 n. revert j r7 r9.
  induction n as [|n IH]; intros j r7 r9 Hle.
  - simpl. split; [exact I | reflexivity].
  - assert (Hj : j < 40) by lia.
    assert (Hle' : j + 1 + n <= 40) by lia.
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    change (lp_run_safe (9 * S n) (Scan c K j r7 r9) fixture_prog_full /\
            lp_run (9 * S n) (Scan c K j r7 r9) =
            scan_run c K (j + 1)
              (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
              (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9) n).
    split.
    + rewrite Hfuel.
      eapply lp_run_safe_append with (a := 9) (b := 9 * n).
      * apply (Scan_run_safe_nine c K j r7 r9 Hj).
      * rewrite (Scan_run_nine c K j r7 r9 Hj).
        rewrite (Scan9_eq_Scan_succ c K j r7 r9 Hj).
        exact (proj1 (IH (j+1) _ _ Hle')).
    + rewrite Hfuel.
      rewrite (lp_run_add 9 (9 * n) (Scan c K j r7 r9)).
      2: { rewrite (Scan_run_nine c K j r7 r9 Hj).
           exact (Scan9_halted c K j r7 r9). }
      rewrite (Scan_run_nine c K j r7 r9 Hj).
      rewrite (Scan9_eq_Scan_succ c K j r7 r9 Hj).
      exact (proj2 (IH (j+1) _ _ Hle')).
Qed.

Print Assumptions scan_iter_spec.
