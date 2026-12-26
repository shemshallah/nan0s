(** * Parameterized x86-64 family wrappers under explicit checker premises

    Each source family gets a theorem whose only remaining hypotheses are
    the family clock equation and range side conditions, the non-halting
    prefix, and a passing combined x86-64 checker computation. *)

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
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP1W
  MinskyNaN16LiteralUnifiedP1WFam MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1RFam MinskyNaN16LiteralUnifiedP2
  MinskyNaN16LiteralUnifiedP2R MinskyNaN16LiteralUnifiedP2RFam
  MinskyNaN16LiteralUnifiedP3R MinskyNaN16LiteralUnifiedP3RFam
  MinskyNaN16LiteralUnifiedPWRight MinskyNaN16LiteralUnifiedPWLookup
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Opaque lp_run lp_runN x64_driver_run x64_full_state_of_lp x64_lim32.

Theorem p1r_R_x64_binary_halt_of_check :
  forall R Kw bound,
    Kw = p1r_fam_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p1r_rows
        (p1r_fam_start R) Kw)) = false) ->
    x64_run_extra_halted_check (2 * Kw + 2) bound
      (x64_embedded_loop_init (2 * Kw + 2) p1r_rows
        (p1r_fam_start R) Kw Kw) = true ->
    X64BinaryHaltRunN 1 p1r_rows (p1r_fam_start R).
Proof.
  intros R Kw bound HKw Hge HKw32 Htn Hge264 Hbefore Hchk.
  apply (x64_binary_halt_of_native_check 1 p1r_rows (p1r_fam_start R)
    Kw Kw (2 * Kw + 2) bound
    p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length R) (p1r_fam_left_infinite_ok R) eq_refl
    ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia)
    Hge264 (p1r_fam_native_halted_of_clock R Kw HKw Hge)
    Hbefore Hchk).
Qed.

Theorem p1w_R_x64_binary_halt_of_check :
  forall R Kw bound,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init [p1w_row]
        (p1w_start_R R) Kw)) = false) ->
    x64_run_extra_halted_check (2 * Kw + 2) bound
      (x64_embedded_loop_init (2 * Kw + 2) [p1w_row]
        (p1w_start_R R) Kw Kw) = true ->
    X64BinaryHaltRunN 1 [p1w_row] (p1w_start_R R).
Proof.
  intros R Kw bound HKw Hge HKw32 Htn Hge264 Hbefore Hchk.
  apply (x64_binary_halt_of_native_check 1 [p1w_row] (p1w_start_R R)
    Kw Kw (2 * Kw + 2) bound
    p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length R) (p1w_R_left_infinite_ok R) eq_refl
    ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia)
    Hge264 (p1w_R_native_halted_of_clock R Kw HKw Hge)
    Hbefore Hchk).
Qed.

Theorem p2r_R_x64_binary_halt_of_check :
  forall R Kw bound,
    Kw = p2r_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p2r_rows
        (p2r_start_R R) Kw)) = false) ->
    x64_run_extra_halted_check (2 * Kw + 2) bound
      (x64_embedded_loop_init (2 * Kw + 2) p2r_rows
        (p2r_start_R R) Kw Kw) = true ->
    X64BinaryHaltRunN 2 p2r_rows (p2r_start_R R).
Proof.
  intros R Kw bound HKw Hge HKw32 Htn Hge264 Hbefore Hchk.
  apply (x64_binary_halt_of_native_check 2 p2r_rows (p2r_start_R R)
    Kw Kw (2 * Kw + 2) bound
    p2r_rows_wellformed p2r_rows_nonempty
    (p2r_start_R_state_length R) (p2r_start_R_left_infinite_ok R) eq_refl
    ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia)
    Hge264 (p2r_R_native_halted_of_clock R Kw HKw Hge)
    Hbefore Hchk).
Qed.

Theorem p3r_R_x64_binary_halt_of_check :
  forall R Kw bound,
    Kw = p3r_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init p3r_rows
        (p3r_start_R R) Kw)) = false) ->
    x64_run_extra_halted_check (2 * Kw + 2) bound
      (x64_embedded_loop_init (2 * Kw + 2) p3r_rows
        (p3r_start_R R) Kw Kw) = true ->
    X64BinaryHaltRunN 3 p3r_rows (p3r_start_R R).
Proof.
  intros R Kw bound HKw Hge HKw32 Htn Hge264 Hbefore Hchk.
  apply (x64_binary_halt_of_native_check 3 p3r_rows (p3r_start_R R)
    Kw Kw (2 * Kw + 2) bound
    p3r_rows_wellformed p3r_rows_nonempty
    (p3r_start_R_state_length R) (p3r_start_R_left_infinite_ok R) eq_refl
    ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia)
    Hge264 (p3r_R_native_halted_of_clock R Kw HKw Hge)
    Hbefore Hchk).
Qed.

Theorem pwr_R_x64_binary_halt_of_check :
  forall p R Kw bound,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init (pwr_rows p)
        (pwr_start_R p R) Kw)) = false) ->
    x64_run_extra_halted_check (2 * Kw + 2) bound
      (x64_embedded_loop_init (2 * Kw + 2) (pwr_rows p)
        (pwr_start_R p R) Kw Kw) = true ->
    X64BinaryHaltRunN p (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R Kw bound HKw Hge HKw32 Htn Hge264 Hbefore Hchk.
  apply (x64_binary_halt_of_native_check p (pwr_rows p)
    (pwr_start_R p R) Kw Kw (2 * Kw + 2) bound
    (pwr_rows_wellformed p) (pwr_rows_nonempty p)
    (pwr_start_R_state_length p R) (pwr_start_R_left_infinite_ok p R)
    eq_refl ltac:(pose proof Hge; lia) (Nat.le_refl Kw) HKw32 Htn
    ltac:(lia) Hge264
    (pwr_R_native_halted_of_clock p R Kw HKw Hge) Hbefore Hchk).
Qed.

Theorem pwl_x64_binary_halt_of_check :
  forall p Kw bound,
    1 <= p ->
    Kw = pwl_clock p ->
    2 <= Kw ->
    Kw < 2 ^ 32 ->
    tape_lo + (2 * Kw + 2) <= 2 ^ 32 ->
    264 <= 2 * Kw + 2 ->
    (forall i, i < Kw ->
      c_halted (run i (lic_native_init (pwl_rows p)
        (pwl_start p) Kw)) = false) ->
    x64_run_extra_halted_check (2 * Kw + 2) bound
      (x64_embedded_loop_init (2 * Kw + 2) (pwl_rows p)
        (pwl_start p) Kw Kw) = true ->
    X64BinaryHaltRunN p (pwl_rows p) (pwl_start p).
Proof.
  intros p Kw bound Hp HKw Hge HKw32 Htn Hge264 Hbefore Hchk.
  apply (x64_binary_halt_of_native_check p (pwl_rows p) (pwl_start p)
    Kw Kw (2 * Kw + 2) bound
    (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p)
    (pwl_start_state_length p) (pwl_start_left_infinite_ok p) eq_refl
    ltac:(lia) (Nat.le_refl Kw) HKw32 Htn ltac:(lia) Hge264
    (pwl_native_halted_of_clock p Kw Hp HKw Hge) Hbefore Hchk).
Qed.

Print Assumptions p1r_R_x64_binary_halt_of_check.
Print Assumptions p1w_R_x64_binary_halt_of_check.
Print Assumptions p2r_R_x64_binary_halt_of_check.
Print Assumptions p3r_R_x64_binary_halt_of_check.
Print Assumptions pwr_R_x64_binary_halt_of_check.
Print Assumptions pwl_x64_binary_halt_of_check.
