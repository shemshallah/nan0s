(** * Symbolic execution of native AArch64 dispatcher handlers

    Starts the handler-level dispatcher tower with the native `h_jmp`
    fragment (`mov w20, w11; b loop`), proving from the guest-state
    invariant that the handler updates the guest PC field, preserves
    the register/memory layout invariant, and reaches its branch target
    without disturbing memory, output, or halted status. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralA64Asm
  MinskyNaN16LiteralA64Exec MinskyNaN16LiteralA64Decode
  MinskyNaN16LiteralA64Step MinskyNaN16LiteralA64Guest.

Open Scope N_scope.

Definition a64_h_jmp_program : list A64Instr :=
  [a64_mov_w_reg 20 11; a64_b 1%N].

Definition a64_guest_lp_set_pc (L : LPState) (p : nat) : LPState :=
  {| lp_pc := p;
     lp_reg := lp_reg L;
     lp_mem := lp_mem L;
     lp_k := lp_k L;
     lp_halted := lp_halted L;
     lp_out := lp_out L |}.

Lemma a64_decode_h_jmp_mov :
  a64_decode_word (a64_word (a64_mov_w_reg 20 11)) =
  Some (a64_mov_w_reg 20 11).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_jmp_branch :
  a64_decode_word (a64_word (a64_b 1%N)) =
  Some (a64_b 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_jmp :
  a64_rel_target 4%N 1%N = 8%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_guest_regs_ok_set_pc :
  forall s regs p,
    A64GuestRegsOk s regs ->
    A64GuestRegsOk (a64_set_pc s p) regs.
Proof.
  intros s regs p H.
  destruct H as (Hbase & Hlen & Hmem).
  split.
  - change (a64_reg s 21 = a64_guest_reg_base). exact Hbase.
  - split.
    + exact Hlen.
    + intros r Hr.
      change (a64_mem s (a64_guest_reg_addr r) =
              N.land (nth r regs 0%N) a64_mask32).
      apply Hmem. exact Hr.
Qed.

Lemma a64_guest_regs_ok_set_reg_other :
  forall s regs (i : nat) v,
    (i <> 21)%nat ->
    A64GuestRegsOk s regs ->
    A64GuestRegsOk (a64_set_reg s i v) regs.
Proof.
  intros s regs i v Hne H.
  destruct H as (Hbase & Hlen & Hmem).
  split.
  - unfold a64_set_reg.
    change ((if Nat.eqb 21 i then v else a64_reg s 21) =
            a64_guest_reg_base).
    destruct (Nat.eqb 21 i) eqn:E.
    + apply Nat.eqb_eq in E. exfalso. apply Hne. symmetry. exact E.
    + exact Hbase.
  - split.
    + exact Hlen.
    + intros r Hr.
      change (a64_mem s (a64_guest_reg_addr r) =
              N.land (nth r regs 0%N) a64_mask32).
      apply Hmem. exact Hr.
Qed.

Lemma a64_guest_mem_ok_set_pc :
  forall bound mem s p,
    A64GuestMemOk bound mem s ->
    A64GuestMemOk bound mem (a64_set_pc s p).
Proof.
  intros bound mem s p H a Ha.
  change (a64_mem s (a64_guest_cell_addr (N.of_nat a)) = mem a).
  apply H. exact Ha.
Qed.

Lemma a64_guest_mem_ok_set_reg :
  forall bound mem s i v,
    A64GuestMemOk bound mem s ->
    A64GuestMemOk bound mem (a64_set_reg s i v).
Proof.
  intros bound mem s i v H a Ha.
  change (a64_mem s (a64_guest_cell_addr (N.of_nat a)) = mem a).
  apply H. exact Ha.
Qed.

Lemma a64_guest_state_ok_set_pc :
  forall bound tn L s p,
    A64GuestStateOk bound tn L s ->
    A64GuestStateOk bound tn L (a64_set_pc s p).
Proof.
  intros bound tn L s p Hstate.
  destruct Hstate as (Hbase19 & Hpc20 & Hflag22 & Hregs & Hmem).
  split.
  - change (a64_reg s 19 = a64_guest_mem_base). exact Hbase19.
  - split.
    + change (a64_reg s 20 = N.of_nat (lp_pc L)). exact Hpc20.
    + split.
      * change (a64_reg s 22 = N.of_nat (lp_k L)). exact Hflag22.
      * split.
        -- apply a64_guest_regs_ok_set_pc. exact Hregs.
        -- apply a64_guest_mem_ok_set_pc. exact Hmem.
Qed.

Lemma a64_guest_state_ok_set_guest_pc :
  forall bound tn L s p target,
    A64GuestStateOk bound tn L s ->
    A64GuestStateOk bound tn (a64_guest_lp_set_pc L target)
      (a64_set_pc (a64_set_reg s 20 (N.of_nat target)) p).
Proof.
  intros bound tn L s p target Hstate.
  destruct Hstate as (Hbase19 & Hpc20 & Hflag22 & Hregs & Hmem).
  unfold A64GuestStateOk, a64_guest_lp_set_pc.
  split.
  - change (a64_reg (a64_set_reg s 20 (N.of_nat target)) 19 =
            a64_guest_reg_base).
    rewrite (a64_set_reg_other s 20 (N.of_nat target) 19) by lia.
    exact Hbase19.
  - split.
    + change (a64_reg (a64_set_reg s 20 (N.of_nat target)) 20 =
              N.of_nat target).
      apply a64_set_reg_same.
    + split.
      * change (a64_reg (a64_set_reg s 20 (N.of_nat target)) 22 =
                N.of_nat (lp_k L)).
        rewrite (a64_set_reg_other s 20 (N.of_nat target) 22) by lia.
        exact Hflag22.
      * split.
        -- apply a64_guest_regs_ok_set_pc.
           apply a64_guest_regs_ok_set_reg_other; [lia | exact Hregs].
        -- apply a64_guest_mem_ok_set_pc.
           apply a64_guest_mem_ok_set_reg. exact Hmem.
Qed.

Lemma a64_run_h_jmp_program :
  forall bound tn L s rest target,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_jmp_program rest ->
    a64_halted s = false ->
    a64_reg s 11 = N.of_nat target ->
    (target < 2 ^ 32)%nat ->
    a64_pc (a64_run 2%nat s) = 8%N /\
    a64_reg (a64_run 2%nat s) 20 = N.of_nat target /\
    A64GuestStateOk bound tn (a64_guest_lp_set_pc L target)
      (a64_run 2%nat s) /\
    a64_halted (a64_run 2%nat s) = false /\
    a64_mem (a64_run 2%nat s) = a64_mem s /\
    a64_out (a64_run 2%nat s) = a64_out s.
Proof.
  intros bound tn L s rest target Hstate Hpc Hmem Hhalt Hsrc Htarget.
  set (s1 := a64_set_pc
    (a64_set_reg s 20 (N.of_nat target)) 4%N).
  set (s2 := a64_set_pc s1 8%N).
  assert (Hk0 : (0 < length a64_h_jmp_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_jmp_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_jmp_program rest).
  { unfold s1. exact Hmem. }
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. exact Hhalt. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_jmp_program rest
      0%nat s (a64_mov_w_reg 20 11)
      Hk0 eq_refl a64_decode_h_jmp_mov
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1, a64_exec.
    rewrite Hpc, Hsrc.
    rewrite (a64_land_nat_counter target Htarget).
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_control a64_h_jmp_program rest
      1%nat s1 (a64_b 1%N)
      Hk1 eq_refl a64_decode_h_jmp_branch
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2, a64_exec.
    rewrite Hpc1.
    cbn [Nat.mul N.of_nat].
    rewrite a64_rel_target_h_jmp.
    reflexivity. }
  assert (Hrun2 : a64_run 2%nat s = s2).
  { change (a64_step (a64_step s) = s2).
    rewrite Hstep1, Hstep2.
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn
      (a64_guest_lp_set_pc L target) s1).
  { unfold s1. apply a64_guest_state_ok_set_guest_pc. exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn
      (a64_guest_lp_set_pc L target) s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate1. }
  rewrite Hrun2.
  split.
  { unfold s2. reflexivity. }
  split.
  { unfold s2, s1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  split.
  { exact Hstate2. }
  split.
  { unfold s2, s1. exact Hhalt. }
  split.
  { unfold s2, s1. reflexivity. }
  { unfold s2, s1. reflexivity. }
Qed.

Print Assumptions a64_decode_h_jmp_mov.
Print Assumptions a64_decode_h_jmp_branch.
Print Assumptions a64_rel_target_h_jmp.
Print Assumptions a64_guest_regs_ok_set_pc.
Print Assumptions a64_guest_regs_ok_set_reg_other.
Print Assumptions a64_guest_mem_ok_set_pc.
Print Assumptions a64_guest_mem_ok_set_reg.
Print Assumptions a64_guest_state_ok_set_pc.
Print Assumptions a64_guest_state_ok_set_guest_pc.
Print Assumptions a64_run_h_jmp_program.
