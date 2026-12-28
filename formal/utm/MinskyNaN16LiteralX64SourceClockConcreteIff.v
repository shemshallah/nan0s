(** * Unconditional source/byte-level equivalences for concrete families

    Combines the concrete source-clock reference certificates with the
    generic clock-window reflection theorem, yielding unconditional
    equivalences between source halting and byte-level clock-window
    reference halting for each previously certified family instance. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClockFamilies
  MinskyNaN16LiteralX64SourceClockConcrete
  MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1RFam
  MinskyNaN16LiteralUnifiedP1W
  MinskyNaN16LiteralUnifiedP1WFam
  MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2RFam
  MinskyNaN16LiteralUnifiedP3R
  MinskyNaN16LiteralUnifiedP3RFam
  MinskyNaN16LiteralUnifiedPWRight
  MinskyNaN16LiteralUnifiedPWLookup
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyWideSource.

Open Scope nat_scope.

Theorem p1r_fam0_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p1r_rows (p1r_fam_start 0) <->
  X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 0).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 p1r_rows
    (p1r_fam_start 0) p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length 0) (p1r_fam_left_infinite_ok 0)
    p1r_fam0_source_x64_clock_reference).
Qed.

Theorem p1r_r1_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p1r_rows (p1r_fam_start 1) <->
  X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 1).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 p1r_rows
    (p1r_fam_start 1) p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length 1) (p1r_fam_left_infinite_ok 1)
    p1r_r1_source_x64_clock_reference).
Qed.

Theorem p1r_r2_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p1r_rows (p1r_fam_start 2) <->
  X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 2).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 p1r_rows
    (p1r_fam_start 2) p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length 2) (p1r_fam_left_infinite_ok 2)
    p1r_r2_source_x64_clock_reference).
Qed.

Theorem p1r_r3_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p1r_rows (p1r_fam_start 3) <->
  X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 3).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 p1r_rows
    (p1r_fam_start 3) p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length 3) (p1r_fam_left_infinite_ok 3)
    p1r_r3_source_x64_clock_reference).
Qed.

Theorem p1w_r0_source_x64_clock_reference_iff :
  left_infinite_eventually_halts [p1w_row] (p1w_start_R 0) <->
  X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R 0).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 [p1w_row]
    (p1w_start_R 0) p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length 0) (p1w_R_left_infinite_ok 0)
    p1w_r0_source_x64_clock_reference).
Qed.

Theorem p1w_r1_source_x64_clock_reference_iff :
  left_infinite_eventually_halts [p1w_row] (p1w_start_R 1) <->
  X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R 1).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 [p1w_row]
    (p1w_start_R 1) p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length 1) (p1w_R_left_infinite_ok 1)
    p1w_r1_source_x64_clock_reference).
Qed.

Theorem p1w_r2_source_x64_clock_reference_iff :
  left_infinite_eventually_halts [p1w_row] (p1w_start_R 2) <->
  X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R 2).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 [p1w_row]
    (p1w_start_R 2) p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length 2) (p1w_R_left_infinite_ok 2)
    p1w_r2_source_x64_clock_reference).
Qed.

Theorem p2r_r0_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p2r_rows (p2r_start_R 0) <->
  X64ClockReferenceHaltedRunN 2 p2r_rows (p2r_start_R 0).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 2 p2r_rows
    (p2r_start_R 0) p2r_rows_wellformed p2r_rows_nonempty
    (p2r_start_R_state_length 0) (p2r_start_R_left_infinite_ok 0)
    p2r_r0_source_x64_clock_reference).
Qed.

Theorem p2r_r1_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p2r_rows (p2r_start_R 1) <->
  X64ClockReferenceHaltedRunN 2 p2r_rows (p2r_start_R 1).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 2 p2r_rows
    (p2r_start_R 1) p2r_rows_wellformed p2r_rows_nonempty
    (p2r_start_R_state_length 1) (p2r_start_R_left_infinite_ok 1)
    p2r_r1_source_x64_clock_reference).
Qed.

Theorem p3r_r0_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p3r_rows (p3r_start_R 0) <->
  X64ClockReferenceHaltedRunN 3 p3r_rows (p3r_start_R 0).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 3 p3r_rows
    (p3r_start_R 0) p3r_rows_wellformed p3r_rows_nonempty
    (p3r_start_R_state_length 0) (p3r_start_R_left_infinite_ok 0)
    p3r_r0_source_x64_clock_reference).
Qed.

Theorem pwr2r0_source_x64_clock_reference_iff :
  left_infinite_eventually_halts (pwr_rows 2) (pwr_start_R 2 0) <->
  X64ClockReferenceHaltedRunN 2 (pwr_rows 2) (pwr_start_R 2 0).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 2 (pwr_rows 2)
    (pwr_start_R 2 0) (pwr_rows_wellformed 2) (pwr_rows_nonempty 2)
    (pwr_start_R_state_length 2 0) (pwr_start_R_left_infinite_ok 2 0)
    pwr2r0_source_x64_clock_reference).
Qed.

Theorem pwr3r0_source_x64_clock_reference_iff :
  left_infinite_eventually_halts (pwr_rows 3) (pwr_start_R 3 0) <->
  X64ClockReferenceHaltedRunN 3 (pwr_rows 3) (pwr_start_R 3 0).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 3 (pwr_rows 3)
    (pwr_start_R 3 0) (pwr_rows_wellformed 3) (pwr_rows_nonempty 3)
    (pwr_start_R_state_length 3 0) (pwr_start_R_left_infinite_ok 3 0)
    pwr3r0_source_x64_clock_reference).
Qed.

Theorem pwl1_source_x64_clock_reference_iff :
  left_infinite_eventually_halts (pwl_rows 1) (pwl_start 1) <->
  X64ClockReferenceHaltedRunN 1 (pwl_rows 1) (pwl_start 1).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 1 (pwl_rows 1)
    (pwl_start 1) (pwl_rows_wellformed 1 ltac:(lia))
    (pwl_rows_nonempty 1) (pwl_start_state_length 1)
    (pwl_start_left_infinite_ok 1) pwl1_source_x64_clock_reference).
Qed.

Theorem pwl2_source_x64_clock_reference_iff :
  left_infinite_eventually_halts (pwl_rows 2) (pwl_start 2) <->
  X64ClockReferenceHaltedRunN 2 (pwl_rows 2) (pwl_start 2).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 2 (pwl_rows 2)
    (pwl_start 2) (pwl_rows_wellformed 2 ltac:(lia))
    (pwl_rows_nonempty 2) (pwl_start_state_length 2)
    (pwl_start_left_infinite_ok 2) pwl2_source_x64_clock_reference).
Qed.

Theorem pwl3_source_x64_clock_reference_iff :
  left_infinite_eventually_halts (pwl_rows 3) (pwl_start 3) <->
  X64ClockReferenceHaltedRunN 3 (pwl_rows 3) (pwl_start 3).
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 3 (pwl_rows 3)
    (pwl_start 3) (pwl_rows_wellformed 3 ltac:(lia))
    (pwl_rows_nonempty 3) (pwl_start_state_length 3)
    (pwl_start_left_infinite_ok 3) pwl3_source_x64_clock_reference).
Qed.

Print Assumptions p1r_fam0_source_x64_clock_reference_iff.
Print Assumptions p1r_r2_source_x64_clock_reference_iff.
Print Assumptions p1w_r1_source_x64_clock_reference_iff.
Print Assumptions p2r_r1_source_x64_clock_reference_iff.
Print Assumptions p3r_r0_source_x64_clock_reference_iff.
Print Assumptions pwr2r0_source_x64_clock_reference_iff.
Print Assumptions pwl3_source_x64_clock_reference_iff.
