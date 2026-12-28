(** * Clock-window reference certificates for the source families

    Composes the reference-augmented clock-window theorem with the
    checker-free direct family wrappers.  The resulting certificates
    live in the broader clock-window class rather than the old
    [m <= Kw] class. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64FamilyDirect
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceBinary
  MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1FFam MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1RFam MinskyNaN16LiteralUnifiedP1W
  MinskyNaN16LiteralUnifiedP1WFam MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2RFam MinskyNaN16LiteralUnifiedP3R
  MinskyNaN16LiteralUnifiedP3RFam MinskyNaN16LiteralUnifiedPWRight
  MinskyNaN16LiteralUnifiedPWLookup
  MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyWideSource
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem p1f_R_x64_clock_reference_halted_direct :
  forall R,
    (forall i, i < p1f_native_m ->
      c_halted (run i (lic_native_init p1r_rows
        (p1f_shift_start R) p1f_native_m)) = false) ->
    X64ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intros R Hbefore.
  exact (X64ClockReferenceHaltedRunN_of_reference 1 p1r_rows
    (p1f_shift_start R) p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R) eq_refl
    (p1f_R_x64_reference_halted_direct R Hbefore)).
Qed.

Theorem p1r_R_x64_clock_reference_halted_direct :
  forall R Kw,
    Kw = p1r_fam_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p1r_rows
        (p1r_fam_start R) Kw)) = false) ->
    X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  exact (X64ClockReferenceHaltedRunN_of_reference 1 p1r_rows
    (p1r_fam_start R) p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length R) (p1r_fam_left_infinite_ok R) eq_refl
    (p1r_R_x64_reference_halted_direct R Kw HKw Hge HKw32 Htn Hge264
      Hbefore)).
Qed.

Theorem p1w_R_x64_clock_reference_halted_direct :
  forall R Kw,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init [p1w_row]
        (p1w_start_R R) Kw)) = false) ->
    X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  exact (X64ClockReferenceHaltedRunN_of_reference 1 [p1w_row]
    (p1w_start_R R) p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length R) (p1w_R_left_infinite_ok R) eq_refl
    (p1w_R_x64_reference_halted_direct R Kw HKw Hge HKw32 Htn Hge264
      Hbefore)).
Qed.

Theorem p2r_R_x64_clock_reference_halted_direct :
  forall R Kw,
    Kw = p2r_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p2r_rows
        (p2r_start_R R) Kw)) = false) ->
    X64ClockReferenceHaltedRunN 2 p2r_rows (p2r_start_R R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  exact (X64ClockReferenceHaltedRunN_of_reference 2 p2r_rows
    (p2r_start_R R) p2r_rows_wellformed p2r_rows_nonempty
    (p2r_start_R_state_length R) (p2r_start_R_left_infinite_ok R) eq_refl
    (p2r_R_x64_reference_halted_direct R Kw HKw Hge HKw32 Htn Hge264
      Hbefore)).
Qed.

Theorem p3r_R_x64_clock_reference_halted_direct :
  forall R Kw,
    Kw = p3r_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p3r_rows
        (p3r_start_R R) Kw)) = false) ->
    X64ClockReferenceHaltedRunN 3 p3r_rows (p3r_start_R R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  exact (X64ClockReferenceHaltedRunN_of_reference 3 p3r_rows
    (p3r_start_R R) p3r_rows_wellformed p3r_rows_nonempty
    (p3r_start_R_state_length R) (p3r_start_R_left_infinite_ok R) eq_refl
    (p3r_R_x64_reference_halted_direct R Kw HKw Hge HKw32 Htn Hge264
      Hbefore)).
Qed.

Theorem pwr_R_x64_clock_reference_halted_direct :
  forall p R Kw,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init (pwr_rows p)
        (pwr_start_R p R) Kw)) = false) ->
    X64ClockReferenceHaltedRunN p (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  exact (X64ClockReferenceHaltedRunN_of_reference p (pwr_rows p)
    (pwr_start_R p R) (pwr_rows_wellformed p) (pwr_rows_nonempty p)
    (pwr_start_R_state_length p R) (pwr_start_R_left_infinite_ok p R)
    eq_refl
    (pwr_R_x64_reference_halted_direct p R Kw HKw Hge HKw32 Htn Hge264
      Hbefore)).
Qed.

Theorem pwl_x64_clock_reference_halted_direct :
  forall p Kw,
    1 <= p ->
    Kw = pwl_clock p ->
    2 <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init (pwl_rows p)
        (pwl_start p) Kw)) = false) ->
    X64ClockReferenceHaltedRunN p (pwl_rows p) (pwl_start p).
Proof.
  intros p Kw Hp HKw Hge HKw32 Htn Hge264 Hbefore.
  exact (X64ClockReferenceHaltedRunN_of_reference p (pwl_rows p)
    (pwl_start p) (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p)
    (pwl_start_state_length p) (pwl_start_left_infinite_ok p) eq_refl
    (pwl_x64_reference_halted_direct p Kw Hp HKw Hge HKw32 Htn Hge264
      Hbefore)).
Qed.

Theorem p1f_r2_x64_clock_reference_halted_direct :
  X64ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start 2).
Proof.
  exact (X64ClockReferenceHaltedRunN_of_reference 1 p1r_rows
    (p1f_shift_start 2) p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length 2) (p1f_shift_left_infinite_ok 2) eq_refl
    p1f_r2_x64_reference_halted_direct).
Qed.

Print Assumptions p1f_R_x64_clock_reference_halted_direct.
Print Assumptions p1r_R_x64_clock_reference_halted_direct.
Print Assumptions p1w_R_x64_clock_reference_halted_direct.
Print Assumptions p2r_R_x64_clock_reference_halted_direct.
Print Assumptions p3r_R_x64_clock_reference_halted_direct.
Print Assumptions pwr_R_x64_clock_reference_halted_direct.
Print Assumptions pwl_x64_clock_reference_halted_direct.
Print Assumptions p1f_r2_x64_clock_reference_halted_direct.
