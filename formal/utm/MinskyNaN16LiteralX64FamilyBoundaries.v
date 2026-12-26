(** * Additional concrete right-boundary family instances

    Extends the computed boundary witnesses for the one-row right-move
    family ([p1r]) to boundaries 2 and 3, and for the write-right
    family ([p1w]) to boundary 2. *)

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
  MinskyNaN16LiteralX64FamilyExtra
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

(** ** One-row right-move boundary 2 *)

Definition p1r_r2_kw : nat := p1r_fam_clock 2.
Definition p1r_r2_tn : nat := 2 * p1r_r2_kw + 2.
Definition p1r_r2_loop0 : LPState :=
  x64_embedded_loop_init p1r_r2_tn p1r_rows (p1r_fam_start 2)
    p1r_r2_kw p1r_r2_kw.
Definition p1r_r2_bound : nat := 1000000.

Lemma p1r_r2_kw_ge1 : (1 <= p1r_r2_kw)%nat.
Proof.
  unfold p1r_r2_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_r2_kw_ge131 : (131 <= p1r_r2_kw)%nat.
Proof.
  unfold p1r_r2_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_r2_kw_lt20 : p1r_r2_kw < 2 ^ 20.
Proof.
  unfold p1r_r2_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1r_r2_no_halt_check :
  no_halt_before_cfg p1r_r2_kw
    (lic_native_init p1r_rows (p1r_fam_start 2) p1r_r2_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1r_r2_check :
  x64_run_extra_halted_check p1r_r2_tn p1r_r2_bound p1r_r2_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1r_r2_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows (p1r_fam_start 2).
Proof.
  apply (p1r_R_x64_binary_halt_of_check 2 p1r_r2_kw p1r_r2_bound).
  - reflexivity.
  - pose proof p1r_r2_kw_ge131; lia.
  - exact (x64_lt32_of_lt20 p1r_r2_kw p1r_r2_kw_lt20).
  - exact (x64_tn_bound_of_lt20 p1r_r2_kw p1r_r2_kw_lt20).
  - exact (x64_tn_ge264_of_ge131 p1r_r2_kw p1r_r2_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound p1r_r2_kw
      (lic_native_init p1r_rows (p1r_fam_start 2) p1r_r2_kw)
      p1r_r2_no_halt_check i Hi).
  - change (x64_run_extra_halted_check p1r_r2_tn p1r_r2_bound
      p1r_r2_loop0 = true).
    exact p1r_r2_check.
Qed.

(** ** One-row right-move boundary 3 *)

Definition p1r_r3_kw : nat := p1r_fam_clock 3.
Definition p1r_r3_tn : nat := 2 * p1r_r3_kw + 2.
Definition p1r_r3_loop0 : LPState :=
  x64_embedded_loop_init p1r_r3_tn p1r_rows (p1r_fam_start 3)
    p1r_r3_kw p1r_r3_kw.
Definition p1r_r3_bound : nat := 1000000.

Lemma p1r_r3_kw_ge1 : (1 <= p1r_r3_kw)%nat.
Proof.
  unfold p1r_r3_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_r3_kw_ge131 : (131 <= p1r_r3_kw)%nat.
Proof.
  unfold p1r_r3_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_r3_kw_lt20 : p1r_r3_kw < 2 ^ 20.
Proof.
  unfold p1r_r3_kw, p1r_fam_clock, p1r_fam_start, p1r_shift_cfg.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1r_r3_no_halt_check :
  no_halt_before_cfg p1r_r3_kw
    (lic_native_init p1r_rows (p1r_fam_start 3) p1r_r3_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1r_r3_check :
  x64_run_extra_halted_check p1r_r3_tn p1r_r3_bound p1r_r3_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1r_r3_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows (p1r_fam_start 3).
Proof.
  apply (p1r_R_x64_binary_halt_of_check 3 p1r_r3_kw p1r_r3_bound).
  - reflexivity.
  - pose proof p1r_r3_kw_ge131; lia.
  - exact (x64_lt32_of_lt20 p1r_r3_kw p1r_r3_kw_lt20).
  - exact (x64_tn_bound_of_lt20 p1r_r3_kw p1r_r3_kw_lt20).
  - exact (x64_tn_ge264_of_ge131 p1r_r3_kw p1r_r3_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound p1r_r3_kw
      (lic_native_init p1r_rows (p1r_fam_start 3) p1r_r3_kw)
      p1r_r3_no_halt_check i Hi).
  - change (x64_run_extra_halted_check p1r_r3_tn p1r_r3_bound
      p1r_r3_loop0 = true).
    exact p1r_r3_check.
Qed.

(** ** Write-right boundary 2 *)

Definition p1w_r2_kw : nat := p1w_R_clock 2.
Definition p1w_r2_tn : nat := 2 * p1w_r2_kw + 2.
Definition p1w_r2_loop0 : LPState :=
  x64_embedded_loop_init p1w_r2_tn p1w_rows (p1w_start_R 2)
    p1w_r2_kw p1w_r2_kw.
Definition p1w_r2_bound : nat := 1000000.

Lemma p1w_r2_kw_ge1 : (1 <= p1w_r2_kw)%nat.
Proof.
  unfold p1w_r2_kw, p1w_R_clock, p1w_start_R, p1w_shift_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1w_r2_kw_ge131 : (131 <= p1w_r2_kw)%nat.
Proof.
  unfold p1w_r2_kw, p1w_R_clock, p1w_start_R, p1w_shift_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1w_r2_kw_lt20 : p1w_r2_kw < 2 ^ 20.
Proof.
  unfold p1w_r2_kw, p1w_R_clock, p1w_start_R, p1w_shift_start.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1w_r2_no_halt_check :
  no_halt_before_cfg p1w_r2_kw
    (lic_native_init p1w_rows (p1w_start_R 2) p1w_r2_kw) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1w_r2_check :
  x64_run_extra_halted_check p1w_r2_tn p1w_r2_bound p1w_r2_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1w_r2_x64_binary_halt :
  X64BinaryHaltRunN 1 p1w_rows (p1w_start_R 2).
Proof.
  apply (p1w_R_x64_binary_halt_of_check 2 p1w_r2_kw p1w_r2_bound).
  - reflexivity.
  - pose proof p1w_r2_kw_ge131; lia.
  - exact (x64_lt32_of_lt20 p1w_r2_kw p1w_r2_kw_lt20).
  - exact (x64_tn_bound_of_lt20 p1w_r2_kw p1w_r2_kw_lt20).
  - exact (x64_tn_ge264_of_ge131 p1w_r2_kw p1w_r2_kw_ge131).
  - intros i Hi. exact (no_halt_before_cfg_sound p1w_r2_kw
      (lic_native_init p1w_rows (p1w_start_R 2) p1w_r2_kw)
      p1w_r2_no_halt_check i Hi).
  - change (x64_run_extra_halted_check p1w_r2_tn p1w_r2_bound
      p1w_r2_loop0 = true).
    exact p1w_r2_check.
Qed.

Print Assumptions p1r_r2_x64_binary_halt.
Print Assumptions p1r_r3_x64_binary_halt.
Print Assumptions p1w_r2_x64_binary_halt.
