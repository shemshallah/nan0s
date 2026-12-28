(** * Concrete source-clock certificates for the family instances

    Instantiates the bounded source-clock family theorems at the
    previously certified small boundary/width instances.  The existing
    [*_kw_ge131] and [*_kw_lt20] facts discharge the source-halting
    horizon and the physical address/time bound without recomputing
    any byte-level checker. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX64SourceClockFamilies
  MinskyNaN16LiteralX86ConcreteBinaryHalt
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
  MinskyNaN16LiteralX64FamilyMore
  MinskyNaN16LiteralX64FamilyExtra
  MinskyNaN16LiteralX64FamilyBoundaries
  MinskyNaN16LiteralX64FamilyWidth
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyWideSource.

Open Scope nat_scope.

Lemma source_clock_physical_of_lt20 :
  forall T, T < 2 ^ 20 ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat.
Proof.
  intros T Hlt.
  pose proof tape_twice20_bound as Hbase.
  lia.
Qed.

Theorem p1r_fam0_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 0).
Proof.
  apply (p1r_R_source_x64_clock_reference_bounded 0 p1r_fam0_kw).
  - exact p1r_fam0_kw_ge1.
  - unfold p1r_fam0_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p1r_fam0_kw_lt20.
Qed.

Theorem p1r_r1_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 1).
Proof.
  apply (p1r_R_source_x64_clock_reference_bounded 1 p1r_r1_kw).
  - pose proof p1r_r1_kw_ge131. lia.
  - unfold p1r_r1_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p1r_r1_kw_lt20.
Qed.

Theorem p1r_r2_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 2).
Proof.
  apply (p1r_R_source_x64_clock_reference_bounded 2 p1r_r2_kw).
  - pose proof p1r_r2_kw_ge131. lia.
  - unfold p1r_r2_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p1r_r2_kw_lt20.
Qed.

Theorem p1r_r3_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 3).
Proof.
  apply (p1r_R_source_x64_clock_reference_bounded 3 p1r_r3_kw).
  - pose proof p1r_r3_kw_ge131. lia.
  - unfold p1r_r3_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p1r_r3_kw_lt20.
Qed.

Theorem p1w_r0_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R 0).
Proof.
  apply (p1w_R_source_x64_clock_reference_bounded 0 p1w_r0_kw).
  - exact p1w_r0_kw_ge1.
  - unfold p1w_r0_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p1w_r0_kw_lt20.
Qed.

Theorem p1w_r1_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R 1).
Proof.
  apply (p1w_R_source_x64_clock_reference_bounded 1 p1w_r1_kw).
  - pose proof p1w_r1_kw_ge131. lia.
  - unfold p1w_r1_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p1w_r1_kw_lt20.
Qed.

Theorem p1w_r2_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R 2).
Proof.
  apply (p1w_R_source_x64_clock_reference_bounded 2 p1w_r2_kw).
  - pose proof p1w_r2_kw_ge131. lia.
  - unfold p1w_r2_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p1w_r2_kw_lt20.
Qed.

Theorem p2r_r0_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 2 p2r_rows (p2r_start_R 0).
Proof.
  apply (p2r_R_source_x64_clock_reference_bounded 0 p2r_r0_kw).
  - exact p2r_r0_kw_ge1.
  - unfold p2r_r0_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p2r_r0_kw_lt20.
Qed.

Theorem p2r_r1_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 2 p2r_rows (p2r_start_R 1).
Proof.
  apply (p2r_R_source_x64_clock_reference_bounded 1 p2r_r1_kw).
  - pose proof p2r_r1_kw_ge131. lia.
  - unfold p2r_r1_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p2r_r1_kw_lt20.
Qed.

Theorem p3r_r0_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 3 p3r_rows (p3r_start_R 0).
Proof.
  apply (p3r_R_source_x64_clock_reference_bounded 0 p3r_r0_kw).
  - exact p3r_r0_kw_ge1.
  - unfold p3r_r0_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact p3r_r0_kw_lt20.
Qed.

Theorem pwr2r0_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 2 (pwr_rows 2) (pwr_start_R 2 0).
Proof.
  apply (pwr_R_source_x64_clock_reference_bounded 2 0 pwr2r0_kw).
  - exact pwr2r0_kw_ge1.
  - unfold pwr2r0_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact pwr2r0_kw_lt20.
Qed.

Theorem pwr3r0_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 3 (pwr_rows 3) (pwr_start_R 3 0).
Proof.
  apply (pwr_R_source_x64_clock_reference_bounded 3 0 pwr3r0_kw).
  - exact pwr3r0_kw_ge1.
  - unfold pwr3r0_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact pwr3r0_kw_lt20.
Qed.

Theorem pwl1_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 (pwl_rows 1) (pwl_start 1).
Proof.
  apply (pwl_source_x64_clock_reference_bounded 1 pwl1_kw).
  - lia.
  - pose proof pwl1_kw_ge131. lia.
  - unfold pwl1_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact pwl1_kw_lt20.
Qed.

Theorem pwl2_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 2 (pwl_rows 2) (pwl_start 2).
Proof.
  apply (pwl_source_x64_clock_reference_bounded 2 pwl2_kw).
  - lia.
  - pose proof pwl2_kw_ge131. lia.
  - unfold pwl2_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact pwl2_kw_lt20.
Qed.

Theorem pwl3_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 3 (pwl_rows 3) (pwl_start 3).
Proof.
  apply (pwl_source_x64_clock_reference_bounded 3 pwl3_kw).
  - lia.
  - pose proof pwl3_kw_ge131. lia.
  - unfold pwl3_kw. apply Nat.le_refl.
  - apply source_clock_physical_of_lt20. exact pwl3_kw_lt20.
Qed.

Print Assumptions p1r_fam0_source_x64_clock_reference.
Print Assumptions p1r_r1_source_x64_clock_reference.
Print Assumptions p1r_r2_source_x64_clock_reference.
Print Assumptions p1r_r3_source_x64_clock_reference.
Print Assumptions p1w_r0_source_x64_clock_reference.
Print Assumptions p1w_r1_source_x64_clock_reference.
Print Assumptions p1w_r2_source_x64_clock_reference.
Print Assumptions p2r_r0_source_x64_clock_reference.
Print Assumptions p2r_r1_source_x64_clock_reference.
Print Assumptions p3r_r0_source_x64_clock_reference.
Print Assumptions pwr2r0_source_x64_clock_reference.
Print Assumptions pwr3r0_source_x64_clock_reference.
Print Assumptions pwl1_source_x64_clock_reference.
Print Assumptions pwl2_source_x64_clock_reference.
Print Assumptions pwl3_source_x64_clock_reference.
