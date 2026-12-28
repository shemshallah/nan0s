(** * Uniform [2^20] horizon for the shifted lookup-failure family

    The clock of [p1f_shift_start R] is uniformly below [2^20] for
    every boundary [R].  Hence the whole family fits the concrete
    source-bounded horizon theorem. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX64SourceClockFamily
  MinskyNaN16LiteralX64SourceBounded
  MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1FFam
  MinskyNaN16LiteralUnifiedP1R
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyWideSource.

Open Scope nat_scope.

Lemma lic_source_bounded_halting_of_clock_window :
  forall rows c0 k,
    lic_source_clock_window rows c0 k ->
    lic_source_bounded_halting rows c0
      (Nat.max k (lic_source_forward_clock rows c0 k)).
Proof.
  intros rows c0 k [Hhalt _Hbound].
  exists k. split; [apply Nat.le_max_l|].
  split; [exact Hhalt|apply Nat.le_max_r].
Qed.

Lemma p1f_R_source_bounded_2pow20 :
  forall R,
    lic_source_bounded_halting p1r_rows (p1f_shift_start R) (2 ^ 20).
Proof.
  intro R.
  exists 1%nat. split.
  { change (2 ^ 0 <= 2 ^ 20)%nat.
    apply Nat.pow_le_mono_r; lia. }
  split; [apply p1f_shift_step_halted|].
  rewrite p1f_R_source_forward_clock_eq.
  apply Nat.lt_le_incl.
  exact (p1f_R_clock_lt20 R).
Qed.

Theorem p1f_R_source_x64_clock_reference_iff_2pow20 :
  forall R,
    left_infinite_eventually_halts p1r_rows (p1f_shift_start R) <->
    X64ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intro R.
  exact (nan0s_unified_image_x64_source_halting_within_2pow20 1 p1r_rows
    (p1f_shift_start R) p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R) eq_refl
    (p1f_R_source_bounded_2pow20 R)).
Qed.

Print Assumptions lic_source_bounded_halting_of_clock_window.
Print Assumptions p1f_R_source_bounded_2pow20.
Print Assumptions p1f_R_source_x64_clock_reference_iff_2pow20.
