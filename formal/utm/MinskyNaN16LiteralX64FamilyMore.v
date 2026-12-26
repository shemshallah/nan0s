(** * Concrete boundary [R = 0] of the p1r family at x86-64 level

    Instantiates the parameterized two-row right-boundary family at the
    smallest boundary with a computed native clock, non-halting prefix
    proof, and combined x86-64 byte-level checker. *)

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
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralWanderN
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1RFam
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Opaque lp_run lp_runN x64_driver_run x64_full_state_of_lp x64_lim32.

Definition p1r_fam0_kw : nat := p1r_fam_clock 0.
Definition p1r_fam0_tn : nat := 2 * p1r_fam0_kw + 2.

Definition p1r_fam0_loop0 : LPState :=
  x64_embedded_loop_init p1r_fam0_tn p1r_rows (p1r_fam_start 0)
    p1r_fam0_kw p1r_fam0_kw.

Definition p1r_fam0_bound : nat := 1000000.

Lemma p1r_fam0_kw_ge1 : (1 <= p1r_fam0_kw)%nat.
Proof.
  unfold p1r_fam0_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_fam0_kw_ge131 : (131 <= p1r_fam0_kw)%nat.
Proof.
  unfold p1r_fam0_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_fam0_kw_lt20 : p1r_fam0_kw < 2 ^ 20.
Proof.
  unfold p1r_fam0_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1r_fam0_no_halt_check :
  no_halt_before_cfg p1r_fam0_kw
    (lic_native_init p1r_rows (p1r_fam_start 0) p1r_fam0_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1r_fam0_check :
  x64_run_extra_halted_check p1r_fam0_tn p1r_fam0_bound
    p1r_fam0_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1r_fam0_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows (p1r_fam_start 0).
Proof.
  apply (x64_binary_halt_of_native_check 1 p1r_rows
    (p1r_fam_start 0)
    p1r_fam0_kw p1r_fam0_kw p1r_fam0_tn p1r_fam0_bound
    p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length 0) (p1r_fam_left_infinite_ok 0) eq_refl
    p1r_fam0_kw_ge1 (Nat.le_refl p1r_fam0_kw)
    (x64_lt32_of_lt20 p1r_fam0_kw p1r_fam0_kw_lt20)
    (x64_tn_bound_of_lt20 p1r_fam0_kw p1r_fam0_kw_lt20)
    ltac:(unfold p1r_fam0_tn; lia)
    (x64_tn_ge264_of_ge131 p1r_fam0_kw p1r_fam0_kw_ge131)
    (p1r_fam_native_halted_of_clock 0 p1r_fam0_kw eq_refl
      p1r_fam0_kw_ge1)
    ltac:(intros i Hi; exact (no_halt_before_cfg_sound p1r_fam0_kw
      (lic_native_init p1r_rows (p1r_fam_start 0) p1r_fam0_kw)
      p1r_fam0_no_halt_check i Hi))).
  change (x64_run_extra_halted_check p1r_fam0_tn p1r_fam0_bound
    p1r_fam0_loop0 = true).
  exact p1r_fam0_check.
Qed.

Print Assumptions p1r_fam0_kw_ge1.
Print Assumptions p1r_fam0_kw_ge131.
Print Assumptions p1r_fam0_kw_lt20.
Print Assumptions p1r_fam0_no_halt_check.
Print Assumptions p1r_fam0_check.
Print Assumptions p1r_fam0_x64_binary_halt.
