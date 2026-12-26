(** * More concrete family instances at the x86-64 byte level

    Completes small width/right-boundary instances of the lookup-failure
    and right-move families: `p1w` at boundary 1, `p2r` at boundary 1,
    `p3r` at boundary 0, `pwl` at width 2, and `pwr` at width 2,
    boundary 0. *)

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
  MinskyNaN16LiteralX64FamilyWrappers
  MinskyNaN16LiteralX64FamilyWidth MinskyNaN16LiteralX64FamilyMore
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

(** ** One-counter write-right family at boundary 1 *)

Definition p1w_r1_kw : nat := p1w_R_clock 1.
Definition p1w_r1_tn : nat := 2 * p1w_r1_kw + 2.
Definition p1w_r1_loop0 : LPState :=
  x64_embedded_loop_init p1w_r1_tn p1w_rows (p1w_start_R 1)
    p1w_r1_kw p1w_r1_kw.
Definition p1w_r1_bound : nat := 1000000.

Lemma p1w_r1_kw_ge1 : (1 <= p1w_r1_kw)%nat.
Proof.
  unfold p1w_r1_kw, p1w_R_clock, p1w_start_R, p1w_shift_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1w_r1_kw_ge131 : (131 <= p1w_r1_kw)%nat.
Proof.
  unfold p1w_r1_kw, p1w_R_clock, p1w_start_R, p1w_shift_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1w_r1_kw_lt20 : p1w_r1_kw < 2 ^ 20.
Proof.
  unfold p1w_r1_kw, p1w_R_clock, p1w_start_R, p1w_shift_start.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1w_r1_no_halt_check :
  no_halt_before_cfg p1w_r1_kw
    (lic_native_init p1w_rows (p1w_start_R 1) p1w_r1_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1w_r1_check :
  x64_run_extra_halted_check p1w_r1_tn p1w_r1_bound p1w_r1_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1w_r1_x64_binary_halt :
  X64BinaryHaltRunN 1 p1w_rows (p1w_start_R 1).
Proof.
  apply (p1w_R_x64_binary_halt_of_check 1 p1w_r1_kw p1w_r1_bound).
  - reflexivity.
  - pose proof p1w_r1_kw_ge131; lia.
  - exact (x64_lt32_of_lt20 p1w_r1_kw p1w_r1_kw_lt20).
  - exact (x64_tn_bound_of_lt20 p1w_r1_kw p1w_r1_kw_lt20).
  - unfold p1w_r1_tn. pose proof p1w_r1_kw_ge131. lia.
  - exact (x64_tn_ge264_of_ge131 p1w_r1_kw p1w_r1_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound p1w_r1_kw
      (lic_native_init p1w_rows (p1w_start_R 1) p1w_r1_kw)
      p1w_r1_no_halt_check i Hi).
  - change (x64_run_extra_halted_check p1w_r1_tn p1w_r1_bound
      p1w_r1_loop0 = true).
    exact p1w_r1_check.
Qed.

(** ** Two-row right-move family at boundary 1 *)

Definition p2r_r1_kw : nat := p2r_R_clock 1.
Definition p2r_r1_tn : nat := 2 * p2r_r1_kw + 2.
Definition p2r_r1_loop0 : LPState :=
  x64_embedded_loop_init p2r_r1_tn p2r_rows (p2r_start_R 1)
    p2r_r1_kw p2r_r1_kw.
Definition p2r_r1_bound : nat := 1000000.

Lemma p2r_r1_kw_ge1 : (1 <= p2r_r1_kw)%nat.
Proof.
  unfold p2r_r1_kw, p2r_R_clock, p2r_start_R, p2r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p2r_r1_kw_ge131 : (131 <= p2r_r1_kw)%nat.
Proof.
  unfold p2r_r1_kw, p2r_R_clock, p2r_start_R, p2r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p2r_r1_kw_lt20 : p2r_r1_kw < 2 ^ 20.
Proof.
  unfold p2r_r1_kw, p2r_R_clock, p2r_start_R, p2r_shift_cfg.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p2r_r1_no_halt_check :
  no_halt_before_cfg p2r_r1_kw
    (lic_native_init p2r_rows (p2r_start_R 1) p2r_r1_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p2r_r1_check :
  x64_run_extra_halted_check p2r_r1_tn p2r_r1_bound p2r_r1_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p2r_r1_x64_binary_halt :
  X64BinaryHaltRunN 2 p2r_rows (p2r_start_R 1).
Proof.
  apply (p2r_R_x64_binary_halt_of_check 1 p2r_r1_kw p2r_r1_bound).
  - reflexivity.
  - pose proof p2r_r1_kw_ge131; lia.
  - exact (x64_lt32_of_lt20 p2r_r1_kw p2r_r1_kw_lt20).
  - exact (x64_tn_bound_of_lt20 p2r_r1_kw p2r_r1_kw_lt20).
  - unfold p2r_r1_tn. pose proof p2r_r1_kw_ge131. lia.
  - exact (x64_tn_ge264_of_ge131 p2r_r1_kw p2r_r1_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound p2r_r1_kw
      (lic_native_init p2r_rows (p2r_start_R 1) p2r_r1_kw)
      p2r_r1_no_halt_check i Hi).
  - change (x64_run_extra_halted_check p2r_r1_tn p2r_r1_bound
      p2r_r1_loop0 = true).
    exact p2r_r1_check.
Qed.

(** ** Three-row right-move family at boundary 0 *)

Definition p3r_r0_kw : nat := p3r_R_clock 0.
Definition p3r_r0_tn : nat := 2 * p3r_r0_kw + 2.
Definition p3r_r0_loop0 : LPState :=
  x64_embedded_loop_init p3r_r0_tn p3r_rows (p3r_start_R 0)
    p3r_r0_kw p3r_r0_kw.
Definition p3r_r0_bound : nat := 1000000.

Lemma p3r_r0_kw_ge1 : (1 <= p3r_r0_kw)%nat.
Proof.
  unfold p3r_r0_kw, p3r_R_clock, p3r_start_R, p3r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p3r_r0_kw_ge131 : (131 <= p3r_r0_kw)%nat.
Proof.
  unfold p3r_r0_kw, p3r_R_clock, p3r_start_R, p3r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p3r_r0_kw_lt20 : p3r_r0_kw < 2 ^ 20.
Proof.
  unfold p3r_r0_kw, p3r_R_clock, p3r_start_R, p3r_shift_cfg.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p3r_r0_no_halt_check :
  no_halt_before_cfg p3r_r0_kw
    (lic_native_init p3r_rows (p3r_start_R 0) p3r_r0_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p3r_r0_check :
  x64_run_extra_halted_check p3r_r0_tn p3r_r0_bound p3r_r0_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p3r_r0_x64_binary_halt :
  X64BinaryHaltRunN 3 p3r_rows (p3r_start_R 0).
Proof.
  apply (p3r_R_x64_binary_halt_of_check 0 p3r_r0_kw p3r_r0_bound).
  - reflexivity.
  - pose proof p3r_r0_kw_ge1; lia.
  - exact (x64_lt32_of_lt20 p3r_r0_kw p3r_r0_kw_lt20).
  - exact (x64_tn_bound_of_lt20 p3r_r0_kw p3r_r0_kw_lt20).
  - unfold p3r_r0_tn. pose proof p3r_r0_kw_ge131. lia.
  - exact (x64_tn_ge264_of_ge131 p3r_r0_kw p3r_r0_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound p3r_r0_kw
      (lic_native_init p3r_rows (p3r_start_R 0) p3r_r0_kw)
      p3r_r0_no_halt_check i Hi).
  - change (x64_run_extra_halted_check p3r_r0_tn p3r_r0_bound
      p3r_r0_loop0 = true).
    exact p3r_r0_check.
Qed.

(** ** Width-2 lookup-failure family *)

Definition pwl2_kw : nat := pwl_clock 2.
Definition pwl2_tn : nat := 2 * pwl2_kw + 2.
Definition pwl2_loop0 : LPState :=
  x64_embedded_loop_init pwl2_tn (pwl_rows 2) (pwl_start 2)
    pwl2_kw pwl2_kw.
Definition pwl2_bound : nat := 1000000.

Lemma pwl2_kw_ge1 : (1 <= pwl2_kw)%nat.
Proof.
  unfold pwl2_kw, pwl_clock, pwl_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwl2_kw_ge131 : (131 <= pwl2_kw)%nat.
Proof.
  unfold pwl2_kw, pwl_clock, pwl_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwl2_kw_lt20 : pwl2_kw < 2 ^ 20.
Proof.
  unfold pwl2_kw, pwl_clock, pwl_start.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma pwl2_no_halt_check :
  no_halt_before_cfg pwl2_kw
    (lic_native_init (pwl_rows 2) (pwl_start 2) pwl2_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma pwl2_check :
  x64_run_extra_halted_check pwl2_tn pwl2_bound pwl2_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem pwl2_x64_binary_halt :
  X64BinaryHaltRunN 2 (pwl_rows 2) (pwl_start 2).
Proof.
  apply (pwl_x64_binary_halt_of_check 2 pwl2_kw pwl2_bound).
  - lia.
  - reflexivity.
  - pose proof pwl2_kw_ge131; lia.
  - exact (x64_lt32_of_lt20 pwl2_kw pwl2_kw_lt20).
  - exact (x64_tn_bound_of_lt20 pwl2_kw pwl2_kw_lt20).
  - unfold pwl2_tn. pose proof pwl2_kw_ge131. lia.
  - exact (x64_tn_ge264_of_ge131 pwl2_kw pwl2_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound pwl2_kw
      (lic_native_init (pwl_rows 2) (pwl_start 2) pwl2_kw)
      pwl2_no_halt_check i Hi).
  - change (x64_run_extra_halted_check pwl2_tn pwl2_bound pwl2_loop0 = true).
    exact pwl2_check.
Qed.

(** ** Width-2 right-move family at boundary 0 *)

Definition pwr2r0_kw : nat := pwr_R_clock 2 0.
Definition pwr2r0_tn : nat := 2 * pwr2r0_kw + 2.
Definition pwr2r0_loop0 : LPState :=
  x64_embedded_loop_init pwr2r0_tn (pwr_rows 2) (pwr_start_R 2 0)
    pwr2r0_kw pwr2r0_kw.
Definition pwr2r0_bound : nat := 1000000.

Lemma pwr2r0_kw_ge1 : (1 <= pwr2r0_kw)%nat.
Proof.
  unfold pwr2r0_kw, pwr_R_clock, pwr_start_R, pwr_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwr2r0_kw_ge131 : (131 <= pwr2r0_kw)%nat.
Proof.
  unfold pwr2r0_kw, pwr_R_clock, pwr_start_R, pwr_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwr2r0_kw_lt20 : pwr2r0_kw < 2 ^ 20.
Proof.
  unfold pwr2r0_kw, pwr_R_clock, pwr_start_R, pwr_shift_cfg.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma pwr2r0_no_halt_check :
  no_halt_before_cfg pwr2r0_kw
    (lic_native_init (pwr_rows 2) (pwr_start_R 2 0) pwr2r0_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma pwr2r0_check :
  x64_run_extra_halted_check pwr2r0_tn pwr2r0_bound pwr2r0_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem pwr2r0_x64_binary_halt :
  X64BinaryHaltRunN 2 (pwr_rows 2) (pwr_start_R 2 0).
Proof.
  apply (pwr_R_x64_binary_halt_of_check 2 0 pwr2r0_kw pwr2r0_bound).
  - reflexivity.
  - pose proof pwr2r0_kw_ge1; lia.
  - exact (x64_lt32_of_lt20 pwr2r0_kw pwr2r0_kw_lt20).
  - exact (x64_tn_bound_of_lt20 pwr2r0_kw pwr2r0_kw_lt20).
  - unfold pwr2r0_tn. pose proof pwr2r0_kw_ge131. lia.
  - exact (x64_tn_ge264_of_ge131 pwr2r0_kw pwr2r0_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound pwr2r0_kw
      (lic_native_init (pwr_rows 2) (pwr_start_R 2 0) pwr2r0_kw)
      pwr2r0_no_halt_check i Hi).
  - change (x64_run_extra_halted_check pwr2r0_tn pwr2r0_bound
      pwr2r0_loop0 = true).
    exact pwr2r0_check.
Qed.

Print Assumptions p1w_r1_x64_binary_halt.
Print Assumptions p2r_r1_x64_binary_halt.
Print Assumptions p3r_r0_x64_binary_halt.
Print Assumptions pwl2_x64_binary_halt.
Print Assumptions pwr2r0_x64_binary_halt.
