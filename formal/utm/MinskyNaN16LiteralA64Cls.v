(** * Symbolic proof for the native AArch64 `cls` helper routine

    The native AArch64 kernel classifies a 16-bit NaN16 header by
    extracting bit 3 and bit 15 into a two-bit class index, or returns
    `0xFFFFFFFF` when the header is not one of the four valid encodings.
    This module encodes the leaf routine as an abstract A64 program and
    proves its symbolic ten-step execution from an arbitrary state. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralA64Asm
  MinskyNaN16LiteralA64Exec MinskyNaN16LiteralA64Decode
  MinskyNaN16LiteralA64Step MinskyNaN16LiteralA64Helpers.

Open Scope N_scope.

Definition a64_cls_program : list A64Instr :=
  [a64_ubfx false 4 2 3%N 1%N;
   a64_shift_imm false a64_shift_lsr 5 2 15%N;
   a64_movz_w 6 0x7FF1%N 0;
   a64_movz_w 7 7%N 0;
   a64_madd false 6 4 7 6;
   a64_add_shift false false 6 6 5 a64_shift_lsl 15%N;
   a64_adds_reg false true 31 6 2;
   a64_b_cond 1%N 3%N;
   a64_add_shift false false 2 5 4 a64_shift_lsl 1%N;
   a64_ret;
   a64_logic_shift false a64_op_orr true 2 31 31 a64_shift_lsl 0%N;
   a64_ret].

Definition a64_cls_q (v : N) : N :=
  a64_ubfx_val false v 3%N 1%N.

Definition a64_cls_hi (v : N) : N :=
  a64_shift_val false a64_shift_lsr v 15%N.

Definition a64_cls_part (v : N) : N :=
  a64_madd_val false (a64_cls_q v) 7%N 0x7FF1%N.

Definition a64_cls_expected (v : N) : N :=
  a64_add_shift_val false false (a64_cls_part v) (a64_cls_hi v)
    a64_shift_lsl 15%N.

Definition a64_cls_cmp_a (v : N) : N :=
  N.land (a64_cls_expected v) a64_mask32.

Definition a64_cls_cmp_b (v : N) : N :=
  N.land v a64_mask32.

Definition a64_cls_cmp_res (v : N) : N :=
  a64_sub_w (a64_cls_cmp_a v) (a64_cls_cmp_b v).

Definition a64_cls_zf (v : N) : bool :=
  N.eqb (a64_cls_cmp_res v) 0%N.

Definition a64_cls_cf (v : N) : bool :=
  N.leb (a64_cls_cmp_b v) (a64_cls_cmp_a v).

Definition a64_cls_nf (v : N) : bool :=
  a64_sign_bit false (a64_cls_cmp_res v).

Definition a64_cls_vf (v : N) : bool :=
  a64_overflow_sub false (a64_cls_cmp_a v) (a64_cls_cmp_b v)
    (a64_cls_cmp_res v).

Definition a64_cls_success (v : N) : N :=
  a64_add_shift_val false false (a64_cls_hi v) (a64_cls_q v)
    a64_shift_lsl 1%N.

Lemma a64_decode_cls_ubfx :
  a64_decode_word (a64_word (a64_ubfx false 4 2 3%N 1%N)) =
  Some (a64_ubfx false 4 2 3%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_cls_lsr :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsr 5 2 15%N)) =
  Some (a64_shift_imm false a64_shift_lsr 5 2 15%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_cls_add_shift_expected :
  a64_decode_word
    (a64_word (a64_add_shift false false 6 6 5 a64_shift_lsl 15%N)) =
  Some (a64_add_shift false false 6 6 5 a64_shift_lsl 15%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_cls_cmp :
  a64_decode_word (a64_word (a64_adds_reg false true 31 6 2)) =
  Some (a64_adds_reg false true 31 6 2).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_cls_bne :
  a64_decode_word (a64_word (a64_b_cond 1%N 3%N)) =
  Some (a64_b_cond 1%N 3%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_cls_add_shift_success :
  a64_decode_word
    (a64_word (a64_add_shift false false 2 5 4 a64_shift_lsl 1%N)) =
  Some (a64_add_shift false false 2 5 4 a64_shift_lsl 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_cls_mvn_wzr :
  a64_decode_word
    (a64_word (a64_logic_shift false a64_op_orr true 2 31 31
      a64_shift_lsl 0%N)) =
  Some (a64_logic_shift false a64_op_orr true 2 31 31
    a64_shift_lsl 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_cls_bad :
  a64_rel_target19 28%N 3%N = 40%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_logic_shift_mvn_wzr_val :
  a64_logic_shift_val false a64_op_orr true 0%N 0%N
    a64_shift_lsl 0%N = 0xFFFFFFFF%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_run_cls_program :
  forall s rest,
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_cls_program rest ->
    a64_halted s = false ->
    a64_pc (a64_run 10%nat s) = a64_reg s 30 /\
    a64_reg (a64_run 10%nat s) 2 =
      (if a64_cls_zf (a64_reg s 2)
       then a64_cls_success (a64_reg s 2)
       else 0xFFFFFFFF%N) /\
    a64_reg (a64_run 10%nat s) 4 = a64_cls_q (a64_reg s 2) /\
    a64_reg (a64_run 10%nat s) 5 = a64_cls_hi (a64_reg s 2) /\
    a64_reg (a64_run 10%nat s) 6 = a64_cls_expected (a64_reg s 2) /\
    a64_reg (a64_run 10%nat s) 7 = 7%N /\
    a64_reg (a64_run 10%nat s) 30 = a64_reg s 30 /\
    a64_halted (a64_run 10%nat s) = false /\
    a64_mem (a64_run 10%nat s) = a64_mem s /\
    a64_out (a64_run 10%nat s) = a64_out s.
Proof.
  intros s rest Hpc Hmem Hhalt.
  set (s1 := a64_set_pc
    (a64_set_reg s 4 (a64_cls_q (a64_reg s 2))) 4%N).
  set (s2 := a64_set_pc
    (a64_set_reg s1 5 (a64_cls_hi (a64_reg s 2))) 8%N).
  set (s3 := a64_set_pc (a64_set_reg s2 6 0x7FF1%N) 12%N).
  set (s4 := a64_set_pc (a64_set_reg s3 7 7%N) 16%N).
  set (s5 := a64_set_pc
    (a64_set_reg s4 6 (a64_cls_part (a64_reg s 2))) 20%N).
  set (s6 := a64_set_pc
    (a64_set_reg s5 6 (a64_cls_expected (a64_reg s 2))) 24%N).
  set (s7 := a64_set_pc
    (a64_set_nzcv s6
      (a64_cls_zf (a64_reg s 2)) (a64_cls_cf (a64_reg s 2))
      (a64_cls_nf (a64_reg s 2)) (a64_cls_vf (a64_reg s 2)))
    28%N).
  set (s8s := a64_set_pc s7 32%N).
  set (s9s := a64_set_pc
    (a64_set_reg s8s 2 (a64_cls_success (a64_reg s 2))) 36%N).
  set (s10s := a64_set_pc s9s (a64_reg s 30)).
  set (s8b := a64_set_pc s7 40%N).
  set (s9b := a64_set_pc (a64_set_reg s8b 2 0xFFFFFFFF%N) 44%N).
  set (s10b := a64_set_pc s9b (a64_reg s 30)).
  assert (Hk0 : (0 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk10 : (10 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_cls_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc8s : a64_pc s8s = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc9s : a64_pc s9s = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hpc8b : a64_pc s8b = N.of_nat (4 * 10)%nat) by reflexivity.
  assert (Hpc9b : a64_pc s9b = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_cls_program rest).
  { unfold s1. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_cls_program rest).
  { unfold s2. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_cls_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_cls_program rest).
  { unfold s4. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_cls_program rest).
  { unfold s5. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_cls_program rest).
  { unfold s6. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_cls_program rest).
  { unfold s7. exact Hmem6. }
  assert (Hmem8s : a64_mem s8s = a64_program_mem a64_cls_program rest).
  { unfold s8s. exact Hmem7. }
  assert (Hmem9s : a64_mem s9s = a64_program_mem a64_cls_program rest).
  { unfold s9s. exact Hmem8s. }
  assert (Hmem8b : a64_mem s8b = a64_program_mem a64_cls_program rest).
  { unfold s8b. exact Hmem7. }
  assert (Hmem9b : a64_mem s9b = a64_program_mem a64_cls_program rest).
  { unfold s9b. exact Hmem8b. }
  assert (Hhalt1 : a64_halted s1 = false) by (unfold s1; exact Hhalt).
  assert (Hhalt2 : a64_halted s2 = false) by (unfold s2; exact Hhalt1).
  assert (Hhalt3 : a64_halted s3 = false) by (unfold s3; exact Hhalt2).
  assert (Hhalt4 : a64_halted s4 = false) by (unfold s4; exact Hhalt3).
  assert (Hhalt5 : a64_halted s5 = false) by (unfold s5; exact Hhalt4).
  assert (Hhalt6 : a64_halted s6 = false) by (unfold s6; exact Hhalt5).
  assert (Hhalt7 : a64_halted s7 = false) by (unfold s7; exact Hhalt6).
  assert (Hhalt8s : a64_halted s8s = false) by (unfold s8s; exact Hhalt7).
  assert (Hhalt9s : a64_halted s9s = false) by (unfold s9s; exact Hhalt8s).
  assert (Hhalt8b : a64_halted s8b = false) by (unfold s8b; exact Hhalt7).
  assert (Hhalt9b : a64_halted s9b = false) by (unfold s9b; exact Hhalt8b).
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
  assert (Hreg2_s6 : a64_reg s6 2 = a64_reg s 2).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s5. }
  assert (Hreg4_s2 : a64_reg s2 4 = a64_cls_q (a64_reg s 2)).
  { unfold s2, s1. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg4_s3 : a64_reg s3 4 = a64_cls_q (a64_reg s 2)).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg4_s2. }
  assert (Hreg4_s4 : a64_reg s4 4 = a64_cls_q (a64_reg s 2)).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg4_s3. }
  assert (Hreg4_s5 : a64_reg s5 4 = a64_cls_q (a64_reg s 2)).
  { unfold s5. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg4_s4. }
  assert (Hreg4_s6 : a64_reg s6 4 = a64_cls_q (a64_reg s 2)).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg4_s5. }
  assert (Hreg4_s7 : a64_reg s7 4 = a64_cls_q (a64_reg s 2)).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg4_s6. }
  assert (Hreg4_s8s : a64_reg s8s 4 = a64_cls_q (a64_reg s 2)).
  { unfold s8s. cbn [a64_reg a64_set_pc]. exact Hreg4_s7. }
  assert (Hreg4_s8b : a64_reg s8b 4 = a64_cls_q (a64_reg s 2)).
  { unfold s8b. cbn [a64_reg a64_set_pc]. exact Hreg4_s7. }
  assert (Hreg5_s2 : a64_reg s2 5 = a64_cls_hi (a64_reg s 2)).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg5_s3 : a64_reg s3 5 = a64_cls_hi (a64_reg s 2)).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg5_s2. }
  assert (Hreg5_s4 : a64_reg s4 5 = a64_cls_hi (a64_reg s 2)).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg5_s3. }
  assert (Hreg5_s5 : a64_reg s5 5 = a64_cls_hi (a64_reg s 2)).
  { unfold s5. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg5_s4. }
  assert (Hreg5_s6 : a64_reg s6 5 = a64_cls_hi (a64_reg s 2)).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg5_s5. }
  assert (Hreg5_s7 : a64_reg s7 5 = a64_cls_hi (a64_reg s 2)).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg5_s6. }
  assert (Hreg5_s8s : a64_reg s8s 5 = a64_cls_hi (a64_reg s 2)).
  { unfold s8s. cbn [a64_reg a64_set_pc]. exact Hreg5_s7. }
  assert (Hreg5_s8b : a64_reg s8b 5 = a64_cls_hi (a64_reg s 2)).
  { unfold s8b. cbn [a64_reg a64_set_pc]. exact Hreg5_s7. }
  assert (Hreg6_s3 : a64_reg s3 6 = 0x7FF1%N).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg6_s4 : a64_reg s4 6 = 0x7FF1%N).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg6_s3. }
  assert (Hreg7_s4 : a64_reg s4 7 = 7%N).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg6_s5 : a64_reg s5 6 = a64_cls_part (a64_reg s 2)).
  { unfold s5. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg6_s6 : a64_reg s6 6 = a64_cls_expected (a64_reg s 2)).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg6_s7 : a64_reg s7 6 = a64_cls_expected (a64_reg s 2)).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg6_s6. }
  assert (Hreg6_s8s : a64_reg s8s 6 = a64_cls_expected (a64_reg s 2)).
  { unfold s8s. cbn [a64_reg a64_set_pc]. exact Hreg6_s7. }
  assert (Hreg6_s8b : a64_reg s8b 6 = a64_cls_expected (a64_reg s 2)).
  { unfold s8b. cbn [a64_reg a64_set_pc]. exact Hreg6_s7. }
  assert (Hreg7_s7 : a64_reg s7 7 = 7%N).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg7_s4. }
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
  assert (Hreg30_s7 : a64_reg s7 30 = a64_reg s 30).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg30_s6. }
  assert (Hreg30_s8s : a64_reg s8s 30 = a64_reg s 30).
  { unfold s8s. cbn [a64_reg a64_set_pc]. exact Hreg30_s7. }
  assert (Hreg30_s8b : a64_reg s8b 30 = a64_reg s 30).
  { unfold s8b. cbn [a64_reg a64_set_pc]. exact Hreg30_s7. }
  assert (Hreg30_s9s : a64_reg s9s 30 = a64_reg s 30).
  { unfold s9s. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg30_s8s. }
  assert (Hreg30_s9b : a64_reg s9b 30 = a64_reg s 30).
  { unfold s9b. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg30_s8b. }
  assert (Hzf7 : a64_zf s7 = a64_cls_zf (a64_reg s 2)).
  { unfold s7. cbn [a64_zf a64_set_pc a64_set_nzcv]. reflexivity. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_cls_program rest
      0%nat s (a64_ubfx false 4 2 3%N 1%N)
      Hk0 eq_refl a64_decode_cls_ubfx
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1, a64_cls_q.
    unfold a64_exec.
    rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_cls_program rest
      1%nat s1 (a64_shift_imm false a64_shift_lsr 5 2 15%N)
      Hk1 eq_refl a64_decode_cls_lsr
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2, a64_cls_hi.
    unfold a64_exec.
    rewrite Hreg2_s1, Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_cls_program rest
      2%nat s2 (a64_movz_w 6 0x7FF1%N 0)
      Hk2 eq_refl a64_decode_mkhead_movz_7ff1
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3.
    unfold a64_exec.
    rewrite a64_shift_imm16_7ff1_hw0, Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_cls_program rest
      3%nat s3 (a64_movz_w 7 7%N 0)
      Hk3 eq_refl a64_decode_mkhead_movz_7
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4.
    unfold a64_exec.
    rewrite a64_shift_imm16_7_hw0, Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_cls_program rest
      4%nat s4 (a64_madd false 6 4 7 6)
      Hk4 eq_refl a64_decode_mkhead_madd
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5, a64_cls_part, a64_cls_q.
    unfold a64_exec.
    rewrite Hreg4_s4, Hreg7_s4, Hreg6_s4, Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_cls_program rest
      5%nat s5 (a64_add_shift false false 6 6 5 a64_shift_lsl 15%N)
      Hk5 eq_refl a64_decode_cls_add_shift_expected
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6, a64_cls_expected.
    unfold a64_exec.
    rewrite Hreg6_s5, Hreg5_s5, Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_cls_program rest
      6%nat s6 (a64_adds_reg false true 31 6 2)
      Hk6 eq_refl a64_decode_cls_cmp
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7.
    unfold a64_cls_zf, a64_cls_cf, a64_cls_nf, a64_cls_vf,
      a64_cls_cmp_res, a64_cls_cmp_a, a64_cls_cmp_b.
    unfold a64_exec.
    cbn zeta.
    rewrite Hreg6_s6, Hreg2_s6, Hpc6.
    cbn [a64_width_mask a64_add_or_sub_reg Nat.eqb
      Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hrun7 : a64_run 7%nat s = s7).
  { change (a64_step (a64_step (a64_step (a64_step
      (a64_step (a64_step (a64_step s)))))) = s7).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6, Hstep7.
    reflexivity. }
  destruct (a64_cls_zf (a64_reg s 2)) eqn:Hz.
  - assert (Hcond7 : a64_cond_holds 1%N s7 = false).
    { change (negb (a64_zf s7) = false).
      rewrite Hzf7. first [reflexivity | rewrite Hz; reflexivity]. }
    assert (Hstep8 : a64_step s7 = s8s).
    { pose proof (a64_step_program_nth_control a64_cls_program rest
        7%nat s7 (a64_b_cond 1%N 3%N)
        Hk7 eq_refl a64_decode_cls_bne
        Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
      rewrite Hraw. unfold s8s, a64_exec.
      rewrite Hcond7, Hpc7.
      cbn [N.add Nat.mul N.of_nat].
      reflexivity. }
    assert (Hstep9 : a64_step s8s = s9s).
    { pose proof (a64_step_program_nth_noncontrol a64_cls_program rest
        8%nat s8s (a64_add_shift false false 2 5 4 a64_shift_lsl 1%N)
        Hk8 eq_refl a64_decode_cls_add_shift_success
        Hpc8s Hmem8s Hhalt8s eq_refl) as Hraw.
      rewrite Hraw. unfold s9s, a64_cls_success.
      unfold a64_exec.
      rewrite Hreg5_s8s, Hreg4_s8s, Hpc8s.
      cbn [Nat.mul N.of_nat N.add].
      reflexivity. }
    assert (Hstep10 : a64_step s9s = s10s).
    { pose proof (a64_step_program_nth_control a64_cls_program rest
        9%nat s9s a64_ret
        Hk9 eq_refl a64_decode_encode_ret
        Hpc9s Hmem9s Hhalt9s eq_refl) as Hraw.
      rewrite Hraw. unfold s10s, a64_exec.
      rewrite Hreg30_s9s.
      reflexivity. }
    assert (Hrun10 : a64_run 10%nat s = s10s).
    { replace 10%nat with (7 + 3)%nat by lia.
      rewrite a64_run_add, Hrun7.
      change (a64_step (a64_step (a64_step s7)) = s10s).
      rewrite Hstep8, Hstep9, Hstep10.
      reflexivity. }
    rewrite Hrun10.
    unfold s10s, s9s, s8s, s7, s6, s5, s4, s3, s2, s1.
    cbn [a64_pc a64_reg a64_halted a64_mem a64_out
      a64_set_pc a64_set_reg a64_set_nzcv Nat.eqb].
    repeat split; try reflexivity; try exact Hhalt.
  - assert (Hcond7 : a64_cond_holds 1%N s7 = true).
    { change (negb (a64_zf s7) = true).
      rewrite Hzf7. first [reflexivity | rewrite Hz; reflexivity]. }
    assert (Hstep8 : a64_step s7 = s8b).
    { pose proof (a64_step_program_nth_control a64_cls_program rest
        7%nat s7 (a64_b_cond 1%N 3%N)
        Hk7 eq_refl a64_decode_cls_bne
        Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
      rewrite Hraw. unfold s8b, a64_exec.
      rewrite Hcond7, Hpc7.
      cbn [Nat.mul N.of_nat].
      rewrite a64_rel_target19_cls_bad.
      cbn [N.add].
      reflexivity. }
    assert (Hstep9 : a64_step s8b = s9b).
    { pose proof (a64_step_program_nth_noncontrol a64_cls_program rest
        10%nat s8b
        (a64_logic_shift false a64_op_orr true 2 31 31
          a64_shift_lsl 0%N)
        Hk10 eq_refl a64_decode_cls_mvn_wzr
        Hpc8b Hmem8b Hhalt8b eq_refl) as Hraw.
      rewrite Hraw. unfold s9b.
      unfold a64_exec.
      cbn zeta.
      cbn [Nat.eqb].
      change (a64_set_pc
        (a64_set_reg s8b 2
          (a64_logic_shift_val false a64_op_orr true 0%N 0%N
            a64_shift_lsl 0%N))
        (N.add (a64_pc s8b) 4%N) =
        a64_set_pc (a64_set_reg s8b 2 0xFFFFFFFF%N) 44%N).
      rewrite a64_logic_shift_mvn_wzr_val, Hpc8b.
      cbn [N.add Nat.mul N.of_nat].
      reflexivity. }
    assert (Hstep10 : a64_step s9b = s10b).
    { pose proof (a64_step_program_nth_control a64_cls_program rest
        11%nat s9b a64_ret
        Hk11 eq_refl a64_decode_encode_ret
        Hpc9b Hmem9b Hhalt9b eq_refl) as Hraw.
      rewrite Hraw. unfold s10b, a64_exec.
      rewrite Hreg30_s9b.
      reflexivity. }
    assert (Hrun10 : a64_run 10%nat s = s10b).
    { replace 10%nat with (7 + 3)%nat by lia.
      rewrite a64_run_add, Hrun7.
      change (a64_step (a64_step (a64_step s7)) = s10b).
      rewrite Hstep8, Hstep9, Hstep10.
      reflexivity. }
    rewrite Hrun10.
    unfold s10b, s9b, s8b, s7, s6, s5, s4, s3, s2, s1.
    cbn [a64_pc a64_reg a64_halted a64_mem a64_out
      a64_set_pc a64_set_reg a64_set_nzcv Nat.eqb].
    repeat split; try reflexivity; try exact Hhalt.
Qed.

Print Assumptions a64_decode_cls_ubfx.
Print Assumptions a64_decode_cls_lsr.
Print Assumptions a64_decode_cls_add_shift_expected.
Print Assumptions a64_decode_cls_cmp.
Print Assumptions a64_decode_cls_bne.
Print Assumptions a64_decode_cls_add_shift_success.
Print Assumptions a64_decode_cls_mvn_wzr.
Print Assumptions a64_rel_target19_cls_bad.
Print Assumptions a64_logic_shift_mvn_wzr_val.
Print Assumptions a64_run_cls_program.
