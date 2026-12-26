(** * Additional concrete width instances at x86-64 byte level

    Instantiates the width-parameterized lookup-failure family at widths
    1 and 3, and the width-three repeated-right family at boundary 0. *)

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

Definition pwl1_kw : nat := pwl_clock 1.
Definition pwl1_tn : nat := 2 * pwl1_kw + 2.

Definition pwl1_loop0 : LPState :=
  x64_embedded_loop_init pwl1_tn (pwl_rows 1) (pwl_start 1)
    pwl1_kw pwl1_kw.

Definition pwl1_bound : nat := 1000000.

Lemma pwl1_kw_ge1 : (1 <= pwl1_kw)%nat.
Proof.
  unfold pwl1_kw, pwl_clock, pwl_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwl1_kw_ge131 : (131 <= pwl1_kw)%nat.
Proof.
  unfold pwl1_kw, pwl_clock, pwl_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwl1_kw_lt20 : pwl1_kw < 2 ^ 20.
Proof.
  unfold pwl1_kw, pwl_clock, pwl_start.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma pwl1_no_halt_check :
  no_halt_before_cfg pwl1_kw
    (lic_native_init (pwl_rows 1) (pwl_start 1) pwl1_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma pwl1_check :
  x64_run_extra_halted_check pwl1_tn pwl1_bound pwl1_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem pwl1_x64_binary_halt :
  X64BinaryHaltRunN 1 (pwl_rows 1) (pwl_start 1).
Proof.
  apply (pwl_x64_binary_halt_of_check 1 pwl1_kw pwl1_bound).
  - exact (le_n 1).
  - reflexivity.
  - ltac:(pose proof pwl1_kw_ge131; lia).
  - exact (x64_lt32_of_lt20 pwl1_kw pwl1_kw_lt20).
  - exact (x64_tn_bound_of_lt20 pwl1_kw pwl1_kw_lt20).
  - exact (x64_tn_ge264_of_ge131 pwl1_kw pwl1_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound pwl1_kw
      (lic_native_init (pwl_rows 1) (pwl_start 1) pwl1_kw)
      pwl1_no_halt_check i Hi).
  - change (x64_run_extra_halted_check pwl1_tn pwl1_bound pwl1_loop0 = true).
    exact pwl1_check.
Qed.
Definition pwl3_kw : nat := pwl_clock 3.
Definition pwl3_tn : nat := 2 * pwl3_kw + 2.

Definition pwl3_loop0 : LPState :=
  x64_embedded_loop_init pwl3_tn (pwl_rows 3) (pwl_start 3)
    pwl3_kw pwl3_kw.

Definition pwl3_bound : nat := 1000000.

Lemma pwl3_kw_ge1 : (1 <= pwl3_kw)%nat.
Proof.
  unfold pwl3_kw, pwl_clock, pwl_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwl3_kw_ge131 : (131 <= pwl3_kw)%nat.
Proof.
  unfold pwl3_kw, pwl_clock, pwl_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwl3_kw_lt20 : pwl3_kw < 2 ^ 20.
Proof.
  unfold pwl3_kw, pwl_clock, pwl_start.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma pwl3_no_halt_check :
  no_halt_before_cfg pwl3_kw
    (lic_native_init (pwl_rows 3) (pwl_start 3) pwl3_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma pwl3_check :
  x64_run_extra_halted_check pwl3_tn pwl3_bound pwl3_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem pwl3_x64_binary_halt :
  X64BinaryHaltRunN 3 (pwl_rows 3) (pwl_start 3).
Proof.
  apply (pwl_x64_binary_halt_of_check 3 pwl3_kw pwl3_bound).
  - exact (le_n 1).
  - reflexivity.
  - ltac:(pose proof pwl3_kw_ge131; lia).
  - exact (x64_lt32_of_lt20 pwl3_kw pwl3_kw_lt20).
  - exact (x64_tn_bound_of_lt20 pwl3_kw pwl3_kw_lt20).
  - exact (x64_tn_ge264_of_ge131 pwl3_kw pwl3_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound pwl3_kw
      (lic_native_init (pwl_rows 3) (pwl_start 3) pwl3_kw)
      pwl3_no_halt_check i Hi).
  - change (x64_run_extra_halted_check pwl3_tn pwl3_bound pwl3_loop0 = true).
    exact pwl3_check.
Qed.
Definition pwr3r0_kw : nat := pwr_R_clock 3 0.
Definition pwr3r0_tn : nat := 2 * pwr3r0_kw + 2.

Definition pwr3r0_loop0 : LPState :=
  x64_embedded_loop_init pwr3r0_tn (pwr_rows 3) (pwr_start_R 3 0)
    pwr3r0_kw pwr3r0_kw.

Definition pwr3r0_bound : nat := 1000000.

Lemma pwr3r0_kw_ge1 : (1 <= pwr3r0_kw)%nat.
Proof.
  unfold pwr3r0_kw, pwr_R_clock, pwr_start_R, pwr_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwr3r0_kw_ge131 : (131 <= pwr3r0_kw)%nat.
Proof.
  unfold pwr3r0_kw, pwr_R_clock, pwr_start_R, pwr_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma pwr3r0_kw_lt20 : pwr3r0_kw < 2 ^ 20.
Proof.
  unfold pwr3r0_kw, pwr_R_clock, pwr_start_R, pwr_shift_cfg.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma pwr3r0_no_halt_check :
  no_halt_before_cfg pwr3r0_kw
    (lic_native_init (pwr_rows 3) (pwr_start_R 3 0) pwr3r0_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma pwr3r0_check :
  x64_run_extra_halted_check pwr3r0_tn pwr3r0_bound pwr3r0_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem pwr3r0_x64_binary_halt :
  X64BinaryHaltRunN 3 (pwr_rows 3) (pwr_start_R 3 0).
Proof.
  apply (pwr_R_x64_binary_halt_of_check 3 0 pwr3r0_kw pwr3r0_bound).
  - reflexivity.
  - ltac:(pose proof pwr3r0_kw_ge131; lia).
  - exact (x64_lt32_of_lt20 pwr3r0_kw pwr3r0_kw_lt20).
  - exact (x64_tn_bound_of_lt20 pwr3r0_kw pwr3r0_kw_lt20).
  - exact (x64_tn_ge264_of_ge131 pwr3r0_kw pwr3r0_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound pwr3r0_kw
      (lic_native_init (pwr_rows 3) (pwr_start_R 3 0) pwr3r0_kw)
      pwr3r0_no_halt_check i Hi).
  - change (x64_run_extra_halted_check pwr3r0_tn pwr3r0_bound pwr3r0_loop0 = true).
    exact pwr3r0_check.
Qed.

Print Assumptions pwl1_kw_ge1.
Print Assumptions pwl1_kw_ge131.
Print Assumptions pwl1_kw_lt20.
Print Assumptions pwl1_no_halt_check.
Print Assumptions pwl1_check.
Print Assumptions pwl1_pwl1_x64_binary_halt.
Print Assumptions pwl3_kw_ge1.
Print Assumptions pwl3_kw_ge131.
Print Assumptions pwl3_kw_lt20.
Print Assumptions pwl3_no_halt_check.
Print Assumptions pwl3_check.
Print Assumptions pwl3_pwl3_x64_binary_halt.
Print Assumptions pwr3r0_kw_ge1.
Print Assumptions pwr3r0_kw_ge131.
Print Assumptions pwr3r0_kw_lt20.
Print Assumptions pwr3r0_no_halt_check.
Print Assumptions pwr3r0_check.
Print Assumptions pwr3r0_pwr3r0_x64_binary_halt.
