(** * Checker-free parameterized family wrappers

    Direct variants of the source-family wrappers that construct
    [X64BinaryHaltRunN] and [X64ReferenceHaltedRunN] from the source
    clock and head-bound facts alone.  The old
    [x64_run_extra_halted_check] witnesses are no longer needed. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralMemory MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX64RunProjection
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64BinaryDirect
  MinskyNaN16LiteralX64ReferenceBinary
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64FamilyWrappers
  MinskyNaN16LiteralX64FamilyBinaryHalt
  MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1FFam MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1RFam MinskyNaN16LiteralUnifiedP1W
  MinskyNaN16LiteralUnifiedP1WFam MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2RFam MinskyNaN16LiteralUnifiedP3R
  MinskyNaN16LiteralUnifiedP3RFam MinskyNaN16LiteralUnifiedPWRight
  MinskyNaN16LiteralUnifiedPWLookup
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem p1f_R_x64_binary_halt_direct :
  forall R,
    (forall i, i < p1f_native_m ->
      c_halted (run i (lic_native_init p1r_rows
        (p1f_shift_start R) p1f_native_m)) = false) ->
    X64BinaryHaltRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intros R Hbefore.
  apply (x64_binary_halt_of_native_head_bounds 1 p1r_rows
    (p1f_shift_start R)
    p1f_native_m p1f_native_m p1f_x64_tn
    p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R) eq_refl
    ltac:(pose proof p1f_native_m_ge1; lia)
    (Nat.le_refl p1f_native_m)
    (x64_lt32_of_lt20 p1f_native_m p1f_native_m_lt)
    (x64_tn_bound_of_lt20 p1f_native_m p1f_native_m_lt)
    ltac:(unfold p1f_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p1f_native_m p1f_x64_m_ge131)
    (p1f_R_native_halted_of_clock R p1f_native_m
      (p1f_native_m_eq_clock R) p1f_native_m_ge1)
    Hbefore).
Qed.

Theorem p1r_R_x64_binary_halt_direct :
  forall R Kw,
    Kw = p1r_fam_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p1r_rows
        (p1r_fam_start R) Kw)) = false) ->
    X64BinaryHaltRunN 1 p1r_rows (p1r_fam_start R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply (x64_binary_halt_of_native_head_bounds 1 p1r_rows
    (p1r_fam_start R) Kw Kw (2 * Kw + 2)
    p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length R) (p1r_fam_left_infinite_ok R) eq_refl
    ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia)
    Hge264 (p1r_fam_native_halted_of_clock R Kw HKw Hge)
    Hbefore).
Qed.

Theorem p1w_R_x64_binary_halt_direct :
  forall R Kw,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init [p1w_row]
        (p1w_start_R R) Kw)) = false) ->
    X64BinaryHaltRunN 1 [p1w_row] (p1w_start_R R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply (x64_binary_halt_of_native_head_bounds 1 [p1w_row]
    (p1w_start_R R) Kw Kw (2 * Kw + 2)
    p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length R) (p1w_R_left_infinite_ok R) eq_refl
    ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia)
    Hge264 (p1w_R_native_halted_of_clock R Kw HKw Hge)
    Hbefore).
Qed.

Theorem p2r_R_x64_binary_halt_direct :
  forall R Kw,
    Kw = p2r_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p2r_rows
        (p2r_start_R R) Kw)) = false) ->
    X64BinaryHaltRunN 2 p2r_rows (p2r_start_R R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply (x64_binary_halt_of_native_head_bounds 2 p2r_rows
    (p2r_start_R R) Kw Kw (2 * Kw + 2)
    p2r_rows_wellformed p2r_rows_nonempty
    (p2r_start_R_state_length R) (p2r_start_R_left_infinite_ok R) eq_refl
    ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia)
    Hge264 (p2r_R_native_halted_of_clock R Kw HKw Hge)
    Hbefore).
Qed.

Theorem p3r_R_x64_binary_halt_direct :
  forall R Kw,
    Kw = p3r_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p3r_rows
        (p3r_start_R R) Kw)) = false) ->
    X64BinaryHaltRunN 3 p3r_rows (p3r_start_R R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply (x64_binary_halt_of_native_head_bounds 3 p3r_rows
    (p3r_start_R R) Kw Kw (2 * Kw + 2)
    p3r_rows_wellformed p3r_rows_nonempty
    (p3r_start_R_state_length R) (p3r_start_R_left_infinite_ok R) eq_refl
    ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia)
    Hge264 (p3r_R_native_halted_of_clock R Kw HKw Hge)
    Hbefore).
Qed.

Theorem pwr_R_x64_binary_halt_direct :
  forall p R Kw,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init (pwr_rows p)
        (pwr_start_R p R) Kw)) = false) ->
    X64BinaryHaltRunN p (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply (x64_binary_halt_of_native_head_bounds p (pwr_rows p)
    (pwr_start_R p R) Kw Kw (2 * Kw + 2)
    (pwr_rows_wellformed p) (pwr_rows_nonempty p)
    (pwr_start_R_state_length p R) (pwr_start_R_left_infinite_ok p R)
    eq_refl ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn
    ltac:(lia) Hge264
    (pwr_R_native_halted_of_clock p R Kw HKw Hge) Hbefore).
Qed.

Theorem pwl_x64_binary_halt_direct :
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
    X64BinaryHaltRunN p (pwl_rows p) (pwl_start p).
Proof.
  intros p Kw Hp HKw Hge HKw32 Htn Hge264 Hbefore.
  apply (x64_binary_halt_of_native_head_bounds p (pwl_rows p)
    (pwl_start p) Kw Kw (2 * Kw + 2)
    (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p)
    (pwl_start_state_length p) (pwl_start_left_infinite_ok p) eq_refl
    ltac:(lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia) Hge264
    (pwl_native_halted_of_clock p Kw Hp HKw Hge) Hbefore).
Qed.

Theorem p1f_R_x64_reference_halted_direct :
  forall R,
    (forall i, i < p1f_native_m ->
      c_halted (run i (lic_native_init p1r_rows
        (p1f_shift_start R) p1f_native_m)) = false) ->
    X64ReferenceHaltedRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intros R Hbefore.
  apply X64ReferenceHaltedRunN_of_binary_halt.
  exact (p1f_R_x64_binary_halt_direct R Hbefore).
Qed.

Theorem p1r_R_x64_reference_halted_direct :
  forall R Kw,
    Kw = p1r_fam_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p1r_rows
        (p1r_fam_start R) Kw)) = false) ->
    X64ReferenceHaltedRunN 1 p1r_rows (p1r_fam_start R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply X64ReferenceHaltedRunN_of_binary_halt.
  exact (p1r_R_x64_binary_halt_direct R Kw HKw Hge HKw32 Htn Hge264 Hbefore).
Qed.

Theorem p1w_R_x64_reference_halted_direct :
  forall R Kw,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init [p1w_row]
        (p1w_start_R R) Kw)) = false) ->
    X64ReferenceHaltedRunN 1 [p1w_row] (p1w_start_R R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply X64ReferenceHaltedRunN_of_binary_halt.
  exact (p1w_R_x64_binary_halt_direct R Kw HKw Hge HKw32 Htn Hge264 Hbefore).
Qed.

Theorem p2r_R_x64_reference_halted_direct :
  forall R Kw,
    Kw = p2r_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p2r_rows
        (p2r_start_R R) Kw)) = false) ->
    X64ReferenceHaltedRunN 2 p2r_rows (p2r_start_R R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply X64ReferenceHaltedRunN_of_binary_halt.
  exact (p2r_R_x64_binary_halt_direct R Kw HKw Hge HKw32 Htn Hge264 Hbefore).
Qed.

Theorem p3r_R_x64_reference_halted_direct :
  forall R Kw,
    Kw = p3r_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p3r_rows
        (p3r_start_R R) Kw)) = false) ->
    X64ReferenceHaltedRunN 3 p3r_rows (p3r_start_R R).
Proof.
  intros R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply X64ReferenceHaltedRunN_of_binary_halt.
  exact (p3r_R_x64_binary_halt_direct R Kw HKw Hge HKw32 Htn Hge264 Hbefore).
Qed.

Theorem pwr_R_x64_reference_halted_direct :
  forall p R Kw,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init (pwr_rows p)
        (pwr_start_R p R) Kw)) = false) ->
    X64ReferenceHaltedRunN p (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R Kw HKw Hge HKw32 Htn Hge264 Hbefore.
  apply X64ReferenceHaltedRunN_of_binary_halt.
  exact (pwr_R_x64_binary_halt_direct p R Kw HKw Hge HKw32 Htn Hge264 Hbefore).
Qed.

Theorem pwl_x64_reference_halted_direct :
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
    X64ReferenceHaltedRunN p (pwl_rows p) (pwl_start p).
Proof.
  intros p Kw Hp HKw Hge HKw32 Htn Hge264 Hbefore.
  apply X64ReferenceHaltedRunN_of_binary_halt.
  exact (pwl_x64_binary_halt_direct p Kw Hp HKw Hge HKw32 Htn Hge264 Hbefore).
Qed.

Theorem p1f_r2_x64_reference_halted_direct :
  X64ReferenceHaltedRunN 1 p1r_rows (p1f_shift_start 2).
Proof.
  apply (p1f_R_x64_reference_halted_direct 2).
  intros i Hi.
  exact (no_halt_before_cfg_sound p1f_native_m
    (lic_native_init p1r_rows (p1f_shift_start 2) p1f_native_m)
    p1f_r2_x64_no_halt_check i Hi).
Qed.

Print Assumptions p1f_R_x64_binary_halt_direct.
Print Assumptions p1r_R_x64_binary_halt_direct.
Print Assumptions pwl_x64_binary_halt_direct.
Print Assumptions p1f_R_x64_reference_halted_direct.
Print Assumptions p1f_r2_x64_reference_halted_direct.
