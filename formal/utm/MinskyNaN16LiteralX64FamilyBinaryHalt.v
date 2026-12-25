(** * Parameterized source family at the x86-64 byte level

    The lookup-failure family [p1f_shift_start R] differs from
    [p1f_start] only in the boundary field [lic_R], which does not affect
    the native encoding or the literal-machine run.  Hence the concrete
    [p1f] x86-64 checker and binary-HALT witness lift to every right
    boundary [R]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralBridge MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralLoaderN MinskyNaN16LiteralImageN
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralLoopControlN
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralLoopFrame
  MinskyNaN16LiteralLoopFrameN MinskyNaN16LiteralLoopHalt
  MinskyNaN16LiteralLoopHaltN MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopIterN MinskyNaN16LiteralLoopSafe
  MinskyNaN16LiteralLoopSafeN MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopRepN MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralStaticSafety
  MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Initial
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpLoop MinskyNaN16LiteralX86IpStep
  MinskyNaN16LiteralX86IpAll MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1
  MinskyNaN16LiteralUnifiedP1F MinskyNaN16LiteralUnifiedP1FFam
  MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Opaque lp_run lp_runN x64_driver_run x64_full_state_of_lp.

Lemma p1f_native_m_eq_clock :
  forall R, p1f_native_m = p1f_R_clock R.
Proof.
  intro R.
  unfold p1f_native_m, p1f_R_clock, p1f_start, p1f_shift_start.
  vm_compute. reflexivity.
Qed.

Lemma p1f_native_init_shift_eq :
  forall R Kw,
    lic_native_init p1r_rows (p1f_shift_start R) Kw =
    lic_native_init p1r_rows p1f_start Kw.
Proof.
  intros R Kw.
  unfold lic_native_init, lic_q5_encode, lic_lift_cfg, p1f_shift_start, p1f_start.
  cbn. reflexivity.
Qed.

Lemma p1f_R_x64_loop_shift :
  forall R,
    x64_embedded_loop_init p1f_x64_tn p1r_rows (p1f_shift_start R)
      p1f_native_m p1f_native_m = p1f_x64_loop0.
Proof.
  intro R.
  unfold x64_embedded_loop_init, p1f_x64_loop0.
  rewrite p1f_native_init_shift_eq.
  reflexivity.
Qed.

Lemma p1f_R_x64_check :
  forall R,
    x64_run_extra_halted_check p1f_x64_tn x64_check_bound
      (x64_embedded_loop_init p1f_x64_tn p1r_rows
        (p1f_shift_start R) p1f_native_m p1f_native_m) = true.
Proof.
  intro R.
  rewrite p1f_R_x64_loop_shift.
  exact p1f_x64_check.
Qed.

Theorem p1f_R_x64_binary_halt :
  forall R, X64BinaryHaltRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intro R.
  apply (x64_binary_halt_of_native_check 1 p1r_rows
    (p1f_shift_start R)
    p1f_native_m p1f_native_m p1f_x64_tn x64_check_bound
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
    ltac:(intros i Hi; rewrite p1f_native_init_shift_eq;
      exact (no_halt_before_cfg_sound p1f_native_m
        (lic_native_init p1r_rows p1f_start p1f_native_m)
        p1f_x64_no_halt_check i Hi))).
  change (x64_run_extra_halted_check p1f_x64_tn x64_check_bound
    (x64_embedded_loop_init p1f_x64_tn p1r_rows (p1f_shift_start R)
      p1f_native_m p1f_native_m) = true).
  exact (p1f_R_x64_check R).
Qed.

Print Assumptions p1f_native_m_eq_clock.
Print Assumptions p1f_native_init_shift_eq.
Print Assumptions p1f_R_x64_loop_shift.
Print Assumptions p1f_R_x64_check.
Print Assumptions p1f_R_x64_binary_halt.
