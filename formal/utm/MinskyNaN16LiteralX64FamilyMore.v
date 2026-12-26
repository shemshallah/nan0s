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
  MinskyNaN16LiteralUnifiedP1RFam MinskyNaN16LiteralUnifiedP1W
  MinskyNaN16LiteralUnifiedP1WFam MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2RFam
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


(** ** Additional concrete family boundaries *)

Definition p1r_r1_kw : nat := p1r_fam_clock 1.
Definition p1r_r1_tn : nat := 2 * p1r_r1_kw + 2.

Definition p1r_r1_loop0 : LPState :=
  x64_embedded_loop_init p1r_r1_tn p1r_rows (p1r_fam_start 1)
    p1r_r1_kw p1r_r1_kw.

Definition p1r_r1_bound : nat := 1000000.

Lemma p1r_r1_kw_ge1 : (1 <= p1r_r1_kw)%nat.
Proof.
  unfold p1r_r1_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_r1_kw_ge131 : (131 <= p1r_r1_kw)%nat.
Proof.
  unfold p1r_r1_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_r1_kw_lt20 : p1r_r1_kw < 2 ^ 20.
Proof.
  unfold p1r_r1_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1r_r1_no_halt_check :
  no_halt_before_cfg p1r_r1_kw
    (lic_native_init p1r_rows (p1r_fam_start 1) p1r_r1_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1r_r1_check :
  x64_run_extra_halted_check p1r_r1_tn p1r_r1_bound p1r_r1_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1r_r1_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows (p1r_fam_start 1).
Proof.
  apply (x64_binary_halt_of_native_check 1 p1r_rows (p1r_fam_start 1)
    p1r_r1_kw p1r_r1_kw p1r_r1_tn p1r_r1_bound
    p1r_rows_wellformed p1r_rows_nonempty (p1r_fam_state_length 1) (p1r_fam_left_infinite_ok 1) eq_refl
    ltac:(pose proof p1r_r1_kw_ge1; lia) (Nat.le_refl p1r_r1_kw)
    (x64_lt32_of_lt20 p1r_r1_kw p1r_r1_kw_lt20)
    (x64_tn_bound_of_lt20 p1r_r1_kw p1r_r1_kw_lt20)
    ltac:(unfold p1r_r1_tn; lia)
    (x64_tn_ge264_of_ge131 p1r_r1_kw p1r_r1_kw_ge131)
    (p1r_fam_native_halted_of_clock 1 p1r_r1_kw eq_refl ltac:(pose proof p1r_r1_kw_ge131; lia))
    ltac:(intros i Hi; exact (no_halt_before_cfg_sound p1r_r1_kw
      (lic_native_init p1r_rows (p1r_fam_start 1) p1r_r1_kw)
      p1r_r1_no_halt_check i Hi))).
  change (x64_run_extra_halted_check p1r_r1_tn p1r_r1_bound p1r_r1_loop0 = true).
  exact p1r_r1_check.
Qed.

Definition p1w_r0_kw : nat := p1w_R_clock 0.
Definition p1w_r0_tn : nat := 2 * p1w_r0_kw + 2.

Definition p1w_r0_loop0 : LPState :=
  x64_embedded_loop_init p1w_r0_tn p1w_rows (p1w_start_R 0)
    p1w_r0_kw p1w_r0_kw.

Definition p1w_r0_bound : nat := 1000000.

Lemma p1w_r0_kw_ge1 : (1 <= p1w_r0_kw)%nat.
Proof.
  unfold p1w_r0_kw, p1w_R_clock, p1w_start_R, p1w_shift_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1w_r0_kw_ge131 : (131 <= p1w_r0_kw)%nat.
Proof.
  unfold p1w_r0_kw, p1w_R_clock, p1w_start_R, p1w_shift_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1w_r0_kw_lt20 : p1w_r0_kw < 2 ^ 20.
Proof.
  unfold p1w_r0_kw, p1w_R_clock, p1w_start_R, p1w_shift_start.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1w_r0_no_halt_check :
  no_halt_before_cfg p1w_r0_kw
    (lic_native_init p1w_rows (p1w_start_R 0) p1w_r0_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1w_r0_check :
  x64_run_extra_halted_check p1w_r0_tn p1w_r0_bound p1w_r0_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1w_r0_x64_binary_halt :
  X64BinaryHaltRunN 1 p1w_rows (p1w_start_R 0).
Proof.
  apply (x64_binary_halt_of_native_check 1 p1w_rows (p1w_start_R 0)
    p1w_r0_kw p1w_r0_kw p1w_r0_tn p1w_r0_bound
    p1w_rows_wellformed p1w_rows_nonempty (p1w_R_state_length 0) (p1w_R_left_infinite_ok 0) eq_refl
    ltac:(pose proof p1w_r0_kw_ge1; lia) (Nat.le_refl p1w_r0_kw)
    (x64_lt32_of_lt20 p1w_r0_kw p1w_r0_kw_lt20)
    (x64_tn_bound_of_lt20 p1w_r0_kw p1w_r0_kw_lt20)
    ltac:(unfold p1w_r0_tn; lia)
    (x64_tn_ge264_of_ge131 p1w_r0_kw p1w_r0_kw_ge131)
    (p1w_R_native_halted_of_clock 0 p1w_r0_kw eq_refl ltac:(pose proof p1w_r0_kw_ge131; lia))
    ltac:(intros i Hi; exact (no_halt_before_cfg_sound p1w_r0_kw
      (lic_native_init p1w_rows (p1w_start_R 0) p1w_r0_kw)
      p1w_r0_no_halt_check i Hi))).
  change (x64_run_extra_halted_check p1w_r0_tn p1w_r0_bound p1w_r0_loop0 = true).
  exact p1w_r0_check.
Qed.

Definition p2r_r0_kw : nat := p2r_R_clock 0.
Definition p2r_r0_tn : nat := 2 * p2r_r0_kw + 2.

Definition p2r_r0_loop0 : LPState :=
  x64_embedded_loop_init p2r_r0_tn p2r_rows (p2r_start_R 0)
    p2r_r0_kw p2r_r0_kw.

Definition p2r_r0_bound : nat := 1000000.

Lemma p2r_r0_kw_ge1 : (1 <= p2r_r0_kw)%nat.
Proof.
  unfold p2r_r0_kw, p2r_R_clock, p2r_start_R, p2r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p2r_r0_kw_ge131 : (131 <= p2r_r0_kw)%nat.
Proof.
  unfold p2r_r0_kw, p2r_R_clock, p2r_start_R, p2r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p2r_r0_kw_lt20 : p2r_r0_kw < 2 ^ 20.
Proof.
  unfold p2r_r0_kw, p2r_R_clock, p2r_start_R, p2r_shift_cfg.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p2r_r0_no_halt_check :
  no_halt_before_cfg p2r_r0_kw
    (lic_native_init p2r_rows (p2r_start_R 0) p2r_r0_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p2r_r0_check :
  x64_run_extra_halted_check p2r_r0_tn p2r_r0_bound p2r_r0_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p2r_r0_x64_binary_halt :
  X64BinaryHaltRunN 1 p2r_rows (p2r_start_R 0).
Proof.
  apply (x64_binary_halt_of_native_check 1 p2r_rows (p2r_start_R 0)
    p2r_r0_kw p2r_r0_kw p2r_r0_tn p2r_r0_bound
    p2r_rows_wellformed p2r_rows_nonempty (p2r_start_R_state_length 0) (p2r_start_R_left_infinite_ok 0) eq_refl
    ltac:(pose proof p2r_r0_kw_ge1; lia) (Nat.le_refl p2r_r0_kw)
    (x64_lt32_of_lt20 p2r_r0_kw p2r_r0_kw_lt20)
    (x64_tn_bound_of_lt20 p2r_r0_kw p2r_r0_kw_lt20)
    ltac:(unfold p2r_r0_tn; lia)
    (x64_tn_ge264_of_ge131 p2r_r0_kw p2r_r0_kw_ge131)
    (p2r_R_native_halted_of_clock 0 p2r_r0_kw eq_refl ltac:(pose proof p2r_r0_kw_ge131; lia))
    ltac:(intros i Hi; exact (no_halt_before_cfg_sound p2r_r0_kw
      (lic_native_init p2r_rows (p2r_start_R 0) p2r_r0_kw)
      p2r_r0_no_halt_check i Hi))).
  change (x64_run_extra_halted_check p2r_r0_tn p2r_r0_bound p2r_r0_loop0 = true).
  exact p2r_r0_check.
Qed.

Print Assumptions p1r_fam0_kw_ge1.
Print Assumptions p1r_fam0_kw_ge131.
Print Assumptions p1r_fam0_kw_lt20.
Print Assumptions p1r_fam0_no_halt_check.
Print Assumptions p1r_fam0_check.
Print Assumptions p1r_fam0_x64_binary_halt.

Print Assumptions p1r_r1_kw_ge1.
Print Assumptions p1r_r1_kw_ge131.
Print Assumptions p1r_r1_kw_lt20.
Print Assumptions p1r_r1_no_halt_check.
Print Assumptions p1r_r1_check.
Print Assumptions p1r_r1_x64_binary_halt.
Print Assumptions p1w_r0_kw_ge1.
Print Assumptions p1w_r0_kw_ge131.
Print Assumptions p1w_r0_kw_lt20.
Print Assumptions p1w_r0_no_halt_check.
Print Assumptions p1w_r0_check.
Print Assumptions p1w_r0_x64_binary_halt.
Print Assumptions p2r_r0_kw_ge1.
Print Assumptions p2r_r0_kw_ge131.
Print Assumptions p2r_r0_kw_lt20.
Print Assumptions p2r_r0_no_halt_check.
Print Assumptions p2r_r0_check.
Print Assumptions p2r_r0_x64_binary_halt.
