(** * Parameterized lookup-failure family at the x86-64 byte level

    The source family [p1f_shift_start R] halts at the R-independent
    native clock [p1f_native_m].  The byte-level construction is packaged
    generically over [R] from explicit non-halting-prefix and checker
    premises, and a concrete shifted-boundary instance [R = 1] is
    discharged by computation. *)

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
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1FFam MinskyNaN16LiteralUnifiedP1R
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

Theorem p1f_R_x64_binary_halt_of_check :
  forall R bound,
    (forall i, i < p1f_native_m ->
      c_halted (run i (lic_native_init p1r_rows
        (p1f_shift_start R) p1f_native_m)) = false) ->
    x64_run_extra_halted_check p1f_x64_tn bound
      (x64_embedded_loop_init p1f_x64_tn p1r_rows
        (p1f_shift_start R) p1f_native_m p1f_native_m) = true ->
    X64BinaryHaltRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intros R bound Hbefore Hchk.
  apply (x64_binary_halt_of_native_check 1 p1r_rows
    (p1f_shift_start R)
    p1f_native_m p1f_native_m p1f_x64_tn bound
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
    Hbefore Hchk).
Qed.

(** ** Concrete shifted boundary [R = 1] *)

Definition p1f_r1_x64_loop0 : LPState :=
  x64_embedded_loop_init p1f_x64_tn p1r_rows (p1f_shift_start 1)
    p1f_native_m p1f_native_m.

Definition p1f_r1_x64_bound : nat := 1000000.

Lemma p1f_r1_x64_no_halt_check :
  no_halt_before_cfg p1f_native_m
    (lic_native_init p1r_rows (p1f_shift_start 1) p1f_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1f_r1_x64_check :
  x64_run_extra_halted_check p1f_x64_tn p1f_r1_x64_bound
    p1f_r1_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1f_r1_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows (p1f_shift_start 1).
Proof.
  apply (p1f_R_x64_binary_halt_of_check 1 p1f_r1_x64_bound).
  - intros i Hi. exact (no_halt_before_cfg_sound p1f_native_m
      (lic_native_init p1r_rows (p1f_shift_start 1) p1f_native_m)
      p1f_r1_x64_no_halt_check i Hi).
  - change (x64_run_extra_halted_check p1f_x64_tn p1f_r1_x64_bound
      p1f_r1_x64_loop0 = true).
    exact p1f_r1_x64_check.
Qed.

(** ** Further concrete shifted boundaries *)

Definition p1f_r2_x64_loop0 : LPState :=
  x64_embedded_loop_init p1f_x64_tn p1r_rows (p1f_shift_start 2)
    p1f_native_m p1f_native_m.

Definition p1f_r2_x64_bound : nat := 1000000.

Lemma p1f_r2_x64_no_halt_check :
  no_halt_before_cfg p1f_native_m
    (lic_native_init p1r_rows (p1f_shift_start 2) p1f_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1f_r2_x64_check :
  x64_run_extra_halted_check p1f_x64_tn p1f_r2_x64_bound
    p1f_r2_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1f_r2_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows (p1f_shift_start 2).
Proof.
  apply (p1f_R_x64_binary_halt_of_check 2 p1f_r2_x64_bound).
  - intros i Hi. exact (no_halt_before_cfg_sound p1f_native_m
      (lic_native_init p1r_rows (p1f_shift_start 2) p1f_native_m)
      p1f_r2_x64_no_halt_check i Hi).
  - change (x64_run_extra_halted_check p1f_x64_tn p1f_r2_x64_bound
      p1f_r2_x64_loop0 = true).
    exact p1f_r2_x64_check.
Qed.

Definition p1f_r3_x64_loop0 : LPState :=
  x64_embedded_loop_init p1f_x64_tn p1r_rows (p1f_shift_start 3)
    p1f_native_m p1f_native_m.

Definition p1f_r3_x64_bound : nat := 1000000.

Lemma p1f_r3_x64_no_halt_check :
  no_halt_before_cfg p1f_native_m
    (lic_native_init p1r_rows (p1f_shift_start 3) p1f_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1f_r3_x64_check :
  x64_run_extra_halted_check p1f_x64_tn p1f_r3_x64_bound
    p1f_r3_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1f_r3_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows (p1f_shift_start 3).
Proof.
  apply (p1f_R_x64_binary_halt_of_check 3 p1f_r3_x64_bound).
  - intros i Hi. exact (no_halt_before_cfg_sound p1f_native_m
      (lic_native_init p1r_rows (p1f_shift_start 3) p1f_native_m)
      p1f_r3_x64_no_halt_check i Hi).
  - change (x64_run_extra_halted_check p1f_x64_tn p1f_r3_x64_bound
      p1f_r3_x64_loop0 = true).
    exact p1f_r3_x64_check.
Qed.

Print Assumptions p1f_native_m_eq_clock.
Print Assumptions p1f_R_x64_binary_halt_of_check.
Print Assumptions p1f_r1_x64_no_halt_check.
Print Assumptions p1f_r1_x64_check.
Print Assumptions p1f_r1_x64_binary_halt.
Print Assumptions p1f_r2_x64_no_halt_check.
Print Assumptions p1f_r2_x64_check.
Print Assumptions p1f_r2_x64_binary_halt.
Print Assumptions p1f_r3_x64_no_halt_check.
Print Assumptions p1f_r3_x64_check.
Print Assumptions p1f_r3_x64_binary_halt.
