(** * Parameterized left-moving source clock certificates

    The left-moving family [p1l_start_R R] halts after two source
    steps by lookup failure, and its canonical forward clock is
    independent of the right boundary [R].  The source clock-window
    theorem therefore yields uniform clock-window certificates and an
    unconditional source/byte-level halting equivalence for the whole
    family. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedP1L
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteUniversality MinskyLeftInfiniteClockRun.

Open Scope nat_scope.

Lemma p1l_R_source_forward_clock_eq :
  forall R,
    lic_source_forward_clock p1l_rows (p1l_start_R R) 2
    = p1l_R_clock R.
Proof.
  intro R.
  unfold lic_source_forward_clock, p1l_R_clock.
  apply lic_forward_clock_lo_ind.
Qed.

Lemma p1l_R_clock_indep :
  forall R, p1l_R_clock R = p1l_native_m.
Proof.
  intro R.
  unfold p1l_R_clock, p1l_native_m, p1l_start_R.
  vm_compute. reflexivity.
Qed.

Lemma p1l_native_m_lt20 : p1l_native_m < 2 ^ 20.
Proof.
  unfold p1l_native_m, p1l_R_clock, p1l_start_R.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1l_R_source_clock_bound :
  forall R,
    (tape_lo + Nat.max 2 (p1l_R_clock R) + p1l_R_clock R + 2
      <= 2 ^ 32)%nat.
Proof.
  intro R.
  rewrite p1l_R_clock_indep.
  rewrite (Nat.max_r 2 p1l_native_m p1l_native_m_ge2).
  pose proof p1l_native_m_lt20 as Hlt.
  pose proof tape_twice20_bound as Hbase.
  lia.
Qed.

Theorem p1l_R_source_x64_clock_reference :
  forall R,
    X64ClockReferenceHaltedRunN 1 p1l_rows (p1l_start_R R).
Proof.
  intro R.
  apply (nan0s_unified_image_x64_source_clock_reference 1 p1l_rows
    (p1l_start_R R) 2 p1l_rows_wellformed p1l_rows_nonempty
    (p1l_R_state_length R) (p1l_R_left_infinite_ok R) eq_refl).
  split; [exact (p1l_R_step_halted R)|].
  rewrite p1l_R_source_forward_clock_eq.
  exact (p1l_R_source_clock_bound R).
Qed.

Theorem p1l_R_source_x64_clock_reference_halt_iff :
  forall R,
    left_infinite_eventually_halts p1l_rows (p1l_start_R R) <->
    X64ClockReferenceHaltedRunN 1 p1l_rows (p1l_start_R R).
Proof.
  intro R. split.
  - intros _H. exact (p1l_R_source_x64_clock_reference R).
  - intro Href.
    exact (X64ClockReferenceHaltedRunN_to_source_halt 1 p1l_rows
      (p1l_start_R R) p1l_rows_wellformed p1l_rows_nonempty
      (p1l_R_state_length R) (p1l_R_left_infinite_ok R) Href).
Qed.

Print Assumptions p1l_R_source_forward_clock_eq.
Print Assumptions p1l_R_clock_indep.
Print Assumptions p1l_native_m_lt20.
Print Assumptions p1l_R_source_clock_bound.
Print Assumptions p1l_R_source_x64_clock_reference.
Print Assumptions p1l_R_source_x64_clock_reference_halt_iff.
