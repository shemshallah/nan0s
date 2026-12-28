(** * Parameterized lookup-failure source clock certificates

    The shifted lookup-failure family [p1f_shift_start R] halts after
    one source step for every boundary [R].  Applying the source
    clock-window theorem uniformly yields a clock-window reference
    certificate and an unconditional source/byte-level halting
    equivalence for the whole family. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1FFam
  MinskyNaN16LiteralUnifiedP1R
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun.

Open Scope nat_scope.

Lemma p1f_R_source_forward_clock_eq :
  forall R,
    lic_source_forward_clock p1r_rows (p1f_shift_start R) 1
    = p1f_R_clock R.
Proof.
  intro R.
  unfold lic_source_forward_clock, p1f_R_clock.
  apply lic_forward_clock_lo_ind.
Qed.

Lemma p1f_R_source_clock_bound :
  forall R,
    (tape_lo + Nat.max 1 (p1f_R_clock R) + p1f_R_clock R + 2
      <= 2 ^ 32)%nat.
Proof.
  intro R.
  rewrite (Nat.max_r 1 (p1f_R_clock R) (p1f_R_clock_pos R)).
  pose proof (p1f_R_clock_lt20 R) as Hlt.
  pose proof tape_twice20_bound as Hbase.
  lia.
Qed.

Theorem p1f_R_source_x64_clock_reference :
  forall R,
    X64ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intro R.
  apply (nan0s_unified_image_x64_source_clock_reference 1 p1r_rows
    (p1f_shift_start R) 1 p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R) eq_refl).
  split; [apply p1f_shift_step_halted|].
  rewrite p1f_R_source_forward_clock_eq.
  exact (p1f_R_source_clock_bound R).
Qed.

Theorem p1f_R_source_x64_clock_reference_halt_iff :
  forall R,
    left_infinite_eventually_halts p1r_rows (p1f_shift_start R) <->
    X64ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intro R. split.
  - intros _H. exact (p1f_R_source_x64_clock_reference R).
  - intro Href.
    exact (X64ClockReferenceHaltedRunN_to_source_halt 1 p1r_rows
      (p1f_shift_start R) p1r_rows_wellformed p1r_rows_nonempty
      (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R)
      Href).
Qed.

Print Assumptions p1f_R_source_forward_clock_eq.
Print Assumptions p1f_R_source_clock_bound.
Print Assumptions p1f_R_source_x64_clock_reference.
Print Assumptions p1f_R_source_x64_clock_reference_halt_iff.
