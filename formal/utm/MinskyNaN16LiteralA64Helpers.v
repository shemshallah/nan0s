(** * Symbolic proofs for native AArch64 helper routines

    The native AArch64 kernel (`aarch64/native/kan16_a64.xa64`) uses
    small leaf routines such as `mkhead` to translate a two-bit class
    index into a 16-bit NaN16 header.  This module starts the dispatcher
    tower by packaging the concrete instruction sequence of `mkhead` as
    an abstract A64 program and proving its symbolic execution from an
    arbitrary state whose memory contains the encoded program. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralA64Asm
  MinskyNaN16LiteralA64Exec MinskyNaN16LiteralA64Decode
  MinskyNaN16LiteralA64Step.

Open Scope N_scope.

Definition a64_mkhead_program : list A64Instr :=
  [a64_ubfx false 4 2 1%N 1%N;
   a64_ubfx false 5 2 0%N 1%N;
   a64_movz_w 6 0x7FF1%N 0;
   a64_movz_w 7 7%N 0;
   a64_madd false 6 4 7 6;
   a64_add_shift false false 2 6 5 a64_shift_lsl 15%N;
   a64_ret].

Definition a64_mkhead_q (v : N) : N :=
  a64_ubfx_val false v 1%N 1%N.

Definition a64_mkhead_s (v : N) : N :=
  a64_ubfx_val false v 0%N 1%N.

Definition a64_mkhead_part (v : N) : N :=
  a64_madd_val false (a64_mkhead_q v) 7%N 0x7FF1%N.

Definition a64_mkhead_head (v : N) : N :=
  a64_add_shift_val false false (a64_mkhead_part v)
    (a64_mkhead_s v) a64_shift_lsl 15%N.

Lemma a64_decode_mkhead_ubfx_q :
  a64_decode_word (a64_word (a64_ubfx false 4 2 1%N 1%N)) =
  Some (a64_ubfx false 4 2 1%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_mkhead_ubfx_s :
  a64_decode_word (a64_word (a64_ubfx false 5 2 0%N 1%N)) =
  Some (a64_ubfx false 5 2 0%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_mkhead_movz_7ff1 :
  a64_decode_word (a64_word (a64_movz_w 6 0x7FF1%N 0)) =
  Some (a64_movz_w 6 0x7FF1%N 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_mkhead_movz_7 :
  a64_decode_word (a64_word (a64_movz_w 7 7%N 0)) =
  Some (a64_movz_w 7 7%N 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_mkhead_madd :
  a64_decode_word (a64_word (a64_madd false 6 4 7 6)) =
  Some (a64_madd false 6 4 7 6).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_mkhead_add_shift :
  a64_decode_word
    (a64_word (a64_add_shift false false 2 6 5 a64_shift_lsl 15%N)) =
  Some (a64_add_shift false false 2 6 5 a64_shift_lsl 15%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_shift_imm16_7ff1_hw0 :
  a64_shift_imm16 0x7FF1%N 0 a64_mask32 = 0x7FF1%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_shift_imm16_7_hw0 :
  a64_shift_imm16 7%N 0 a64_mask32 = 7%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_run_mkhead_program :
  forall s rest,
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_mkhead_program rest ->
    a64_halted s = false ->
    a64_pc (a64_run 7%nat s) = a64_reg s 30 /\
    a64_reg (a64_run 7%nat s) 2 =
      a64_mkhead_head (a64_reg s 2) /\
    a64_reg (a64_run 7%nat s) 4 = a64_mkhead_q (a64_reg s 2) /\
    a64_reg (a64_run 7%nat s) 5 = a64_mkhead_s (a64_reg s 2) /\
    a64_reg (a64_run 7%nat s) 6 = a64_mkhead_part (a64_reg s 2) /\
    a64_reg (a64_run 7%nat s) 7 = 7%N /\
    a64_reg (a64_run 7%nat s) 30 = a64_reg s 30 /\
    a64_halted (a64_run 7%nat s) = false /\
    a64_mem (a64_run 7%nat s) = a64_mem s /\
    a64_out (a64_run 7%nat s) = a64_out s.
Proof.
  intros s rest Hpc Hmem Hhalt.
  set (s1 := a64_set_pc
    (a64_set_reg s 4 (a64_mkhead_q (a64_reg s 2))) 4%N).
  set (s2 := a64_set_pc
    (a64_set_reg s1 5 (a64_mkhead_s (a64_reg s 2))) 8%N).
  set (s3 := a64_set_pc (a64_set_reg s2 6 0x7FF1%N) 12%N).
  set (s4 := a64_set_pc (a64_set_reg s3 7 7%N) 16%N).
  set (s5 := a64_set_pc
    (a64_set_reg s4 6 (a64_mkhead_part (a64_reg s 2))) 20%N).
  set (s6 := a64_set_pc
    (a64_set_reg s5 2 (a64_mkhead_head (a64_reg s 2))) 24%N).
  set (s7 := a64_set_pc s6 (a64_reg s 30)).
  assert (Hk0 : (0 < length a64_mkhead_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_mkhead_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_mkhead_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_mkhead_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_mkhead_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_mkhead_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_mkhead_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_mkhead_program rest).
  { unfold s1. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_mkhead_program rest).
  { unfold s2. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_mkhead_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_mkhead_program rest).
  { unfold s4. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_mkhead_program rest).
  { unfold s5. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_mkhead_program rest).
  { unfold s6. exact Hmem5. }
  assert (Hhalt1 : a64_halted s1 = false) by (unfold s1; exact Hhalt).
  assert (Hhalt2 : a64_halted s2 = false) by (unfold s2; exact Hhalt1).
  assert (Hhalt3 : a64_halted s3 = false) by (unfold s3; exact Hhalt2).
  assert (Hhalt4 : a64_halted s4 = false) by (unfold s4; exact Hhalt3).
  assert (Hhalt5 : a64_halted s5 = false) by (unfold s5; exact Hhalt4).
  assert (Hhalt6 : a64_halted s6 = false) by (unfold s6; exact Hhalt5).
  assert (Hreg2_s1 : a64_reg s1 2 = a64_reg s 2).
  { unfold s1. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg2_s2 : a64_reg s2 2 = a64_reg s 2).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s1. }
  assert (Hreg2_s3 : a64_reg s3 2 = a64_reg s 2).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s2. }
  assert (Hreg2_s4 : a64_reg s4 2 = a64_reg s 2).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s3. }
  assert (Hreg2_s5 : a64_reg s5 2 = a64_reg s 2).
  { unfold s5. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s4. }
  assert (Hreg4_s4 : a64_reg s4 4 = a64_mkhead_q (a64_reg s 2)).
  { unfold s4, s3, s2, s1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg5_s5 : a64_reg s5 5 = a64_mkhead_s (a64_reg s 2)).
  { unfold s5, s4, s3, s2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg6_s4 : a64_reg s4 6 = 0x7FF1%N).
  { unfold s4, s3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg7_s4 : a64_reg s4 7 = 7%N).
  { unfold s4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg6_s5 : a64_reg s5 6 = a64_mkhead_part (a64_reg s 2)).
  { unfold s5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg30_s1 : a64_reg s1 30 = a64_reg s 30).
  { unfold s1. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg30_s2 : a64_reg s2 30 = a64_reg s 30).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s1. }
  assert (Hreg30_s3 : a64_reg s3 30 = a64_reg s 30).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s2. }
  assert (Hreg30_s4 : a64_reg s4 30 = a64_reg s 30).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s3. }
  assert (Hreg30_s5 : a64_reg s5 30 = a64_reg s 30).
  { unfold s5. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s4. }
  assert (Hreg30_s6 : a64_reg s6 30 = a64_reg s 30).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s5. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_mkhead_program rest
      0%nat s (a64_ubfx false 4 2 1%N 1%N)
      Hk0 eq_refl a64_decode_mkhead_ubfx_q
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1, a64_mkhead_q.
    unfold a64_exec.
    rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_mkhead_program rest
      1%nat s1 (a64_ubfx false 5 2 0%N 1%N)
      Hk1 eq_refl a64_decode_mkhead_ubfx_s
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2, a64_mkhead_s.
    unfold a64_exec.
    rewrite Hreg2_s1, Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_mkhead_program rest
      2%nat s2 (a64_movz_w 6 0x7FF1%N 0)
      Hk2 eq_refl a64_decode_mkhead_movz_7ff1
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3.
    unfold a64_exec.
    rewrite a64_shift_imm16_7ff1_hw0, Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_mkhead_program rest
      3%nat s3 (a64_movz_w 7 7%N 0)
      Hk3 eq_refl a64_decode_mkhead_movz_7
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4.
    unfold a64_exec.
    rewrite a64_shift_imm16_7_hw0, Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_mkhead_program rest
      4%nat s4 (a64_madd false 6 4 7 6)
      Hk4 eq_refl a64_decode_mkhead_madd
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5, a64_mkhead_part.
    unfold a64_exec.
    rewrite Hreg4_s4, Hreg7_s4, Hreg6_s4, Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_mkhead_program rest
      5%nat s5 (a64_add_shift false false 2 6 5 a64_shift_lsl 15%N)
      Hk5 eq_refl a64_decode_mkhead_add_shift
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6, a64_mkhead_head.
    unfold a64_exec.
    rewrite Hreg6_s5, Hreg5_s5, Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_control a64_mkhead_program rest
      6%nat s6 a64_ret
      Hk6 eq_refl a64_decode_encode_ret
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7, a64_exec.
    rewrite Hreg30_s6.
    reflexivity. }
  assert (Hrun7 : a64_run 7%nat s = s7).
  { change (a64_step (a64_step (a64_step (a64_step
      (a64_step (a64_step (a64_step s)))))) = s7).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6, Hstep7.
    reflexivity. }
  rewrite Hrun7.
  unfold s7, s6, s5, s4, s3, s2, s1.
  cbn [a64_pc a64_reg a64_halted a64_mem a64_out
    a64_set_pc a64_set_reg Nat.eqb].
  repeat split; try reflexivity; try exact Hhalt.
Qed.

Print Assumptions a64_decode_mkhead_ubfx_q.
Print Assumptions a64_decode_mkhead_ubfx_s.
Print Assumptions a64_decode_mkhead_movz_7ff1.
Print Assumptions a64_decode_mkhead_movz_7.
Print Assumptions a64_decode_mkhead_madd.
Print Assumptions a64_decode_mkhead_add_shift.
Print Assumptions a64_shift_imm16_7ff1_hw0.
Print Assumptions a64_shift_imm16_7_hw0.
Print Assumptions a64_run_mkhead_program.
