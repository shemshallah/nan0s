(** * Source clock certificates for the remaining base source classes

    Applies the bounded source-clock theorem to the original concrete
    source classes [p1], [p1rf], [p2], [p2s], [p2r] and [p3r], using
    the already checked [*_native_m_lt20] bounds. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX64SourceClockFamilies
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedP1
  MinskyNaN16LiteralUnifiedP1RF
  MinskyNaN16LiteralUnifiedP2
  MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2S
  MinskyNaN16LiteralUnifiedP3R
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteSentinel
  MinskyLeftInfiniteUniversality MinskyLeftInfiniteClockRun
  MinskyWideSource.

Open Scope nat_scope.

Lemma source_clock_physical_of_lt20_base :
  forall T, T < 2 ^ 20 ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat.
Proof.
  intros T Hlt.
  pose proof tape_twice20_bound as Hbase.
  lia.
Qed.

(** ** Immediate boundary [p1] *)

Lemma p1_source_forward_clock_eq :
  lic_source_forward_clock [p1_row] p1_start 1 = p1_native_m.
Proof.
  unfold lic_source_forward_clock, p1_native_m.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p1_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 [p1_row] p1_start.
Proof.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 1 [p1_row]
    p1_start 1 p1_native_m p1_rows_wellformed p1_rows_nonempty
    p1_state_length p1_left_infinite_ok eq_refl
    p1_step_halted p1_native_m_pos).
  - rewrite p1_source_forward_clock_eq. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20_base. exact p1_native_m_lt20.
Qed.

Theorem p1_source_x64_clock_reference_iff :
  left_infinite_eventually_halts [p1_row] p1_start <->
  X64ClockReferenceHaltedRunN 1 [p1_row] p1_start.
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 [p1_row]
    p1_start p1_rows_wellformed p1_rows_nonempty p1_state_length
    p1_left_infinite_ok p1_source_x64_clock_reference).
Qed.

(** ** Boundary at [R = 1] with two rows [p1rf] *)

Lemma p1rf_source_forward_clock_eq :
  lic_source_forward_clock [p1_row] p1rf_start 2 = p1rf_native_m.
Proof.
  unfold lic_source_forward_clock, p1rf_native_m, p1rf_R_clock.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p1rf_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 [p1_row] p1rf_start.
Proof.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 1 [p1_row]
    p1rf_start 2 p1rf_native_m p1_rows_wellformed p1_rows_nonempty
    (p1rf_R_state_length 1) (p1rf_R_left_infinite_ok 1) eq_refl
    (p1rf_R_step_halted 1) p1rf_native_m_ge2).
  - rewrite p1rf_source_forward_clock_eq. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20_base. exact p1rf_native_m_lt20.
Qed.

Theorem p1rf_source_x64_clock_reference_iff :
  left_infinite_eventually_halts [p1_row] p1rf_start <->
  X64ClockReferenceHaltedRunN 1 [p1_row] p1rf_start.
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 [p1_row]
    p1rf_start p1_rows_wellformed p1_rows_nonempty
    (p1rf_R_state_length 1) (p1rf_R_left_infinite_ok 1)
    p1rf_source_x64_clock_reference).
Qed.

(** ** Width-two immediate boundary [p2] *)

Lemma p2_source_forward_clock_eq :
  lic_source_forward_clock p2_rows p2_start 1 = p2_native_m.
Proof.
  unfold lic_source_forward_clock, p2_native_m.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p2_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 2 p2_rows p2_start.
Proof.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 2 p2_rows
    p2_start 1 p2_native_m p2_rows_wellformed p2_rows_nonempty
    p2_state_length p2_left_infinite_ok eq_refl
    p2_step_halted p2_native_m_pos).
  - rewrite p2_source_forward_clock_eq. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20_base. exact p2_native_m_lt20.
Qed.

Theorem p2_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p2_rows p2_start <->
  X64ClockReferenceHaltedRunN 2 p2_rows p2_start.
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 2 p2_rows
    p2_start p2_rows_wellformed p2_rows_nonempty p2_state_length
    p2_left_infinite_ok p2_source_x64_clock_reference).
Qed.

(** ** Width-two running source [p2s] *)

Lemma p2s_source_forward_clock_eq :
  lic_source_forward_clock p2_rows p2s_start 2 = p2s_native_m.
Proof.
  unfold lic_source_forward_clock, p2s_native_m.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p2s_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 2 p2_rows p2s_start.
Proof.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 2 p2_rows
    p2s_start 2 p2s_native_m p2_rows_wellformed p2_rows_nonempty
    p2s_state_length p2s_left_infinite_ok eq_refl
    p2s_step_halted p2s_native_m_ge2).
  - rewrite p2s_source_forward_clock_eq. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20_base. exact p2s_native_m_lt20.
Qed.

Theorem p2s_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p2_rows p2s_start <->
  X64ClockReferenceHaltedRunN 2 p2_rows p2s_start.
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 2 p2_rows
    p2s_start p2_rows_wellformed p2_rows_nonempty p2s_state_length
    p2s_left_infinite_ok p2s_source_x64_clock_reference).
Qed.

(** ** Width-two base boundary [p2r] *)

Lemma p2r_source_forward_clock_eq :
  lic_source_forward_clock p2r_rows p2r_start 4 = p2r_native_m.
Proof.
  unfold lic_source_forward_clock, p2r_native_m.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p2r_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 2 p2r_rows p2r_start.
Proof.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 2 p2r_rows
    p2r_start 4 p2r_native_m p2r_rows_wellformed p2r_rows_nonempty
    p2r_state_length p2r_left_infinite_ok eq_refl
    p2r_step_halted p2r_native_m_ge4).
  - rewrite p2r_source_forward_clock_eq. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20_base. exact p2r_native_m_lt20.
Qed.

Theorem p2r_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p2r_rows p2r_start <->
  X64ClockReferenceHaltedRunN 2 p2r_rows p2r_start.
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 2 p2r_rows
    p2r_start p2r_rows_wellformed p2r_rows_nonempty p2r_state_length
    p2r_left_infinite_ok p2r_source_x64_clock_reference).
Qed.

(** ** Width-three base boundary [p3r] *)

Lemma p3r_source_forward_clock_eq :
  lic_source_forward_clock p3r_rows p3r_start 3 = p3r_native_m.
Proof.
  unfold lic_source_forward_clock, p3r_native_m.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p3r_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 3 p3r_rows p3r_start.
Proof.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 3 p3r_rows
    p3r_start 3 p3r_native_m p3r_rows_wellformed p3r_rows_nonempty
    p3r_state_length p3r_left_infinite_ok eq_refl
    p3r_step_halted p3r_native_m_ge3).
  - rewrite p3r_source_forward_clock_eq. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20_base. exact p3r_native_m_lt20.
Qed.

Theorem p3r_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p3r_rows p3r_start <->
  X64ClockReferenceHaltedRunN 3 p3r_rows p3r_start.
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 3 p3r_rows
    p3r_start p3r_rows_wellformed p3r_rows_nonempty p3r_state_length
    p3r_left_infinite_ok p3r_source_x64_clock_reference).
Qed.

Print Assumptions p1_source_x64_clock_reference.
Print Assumptions p1rf_source_x64_clock_reference.
Print Assumptions p2_source_x64_clock_reference.
Print Assumptions p2s_source_x64_clock_reference.
Print Assumptions p2r_source_x64_clock_reference.
Print Assumptions p3r_source_x64_clock_reference.
Print Assumptions p1_source_x64_clock_reference_iff.
Print Assumptions p1rf_source_x64_clock_reference_iff.
Print Assumptions p2_source_x64_clock_reference_iff.
Print Assumptions p2s_source_x64_clock_reference_iff.
Print Assumptions p2r_source_x64_clock_reference_iff.
Print Assumptions p3r_source_x64_clock_reference_iff.
