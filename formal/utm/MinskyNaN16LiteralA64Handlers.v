(** * Symbolic execution of native AArch64 dispatcher handlers

    Starts the handler-level dispatcher tower with the native `h_jmp`
    fragment (`mov w20, w11; b loop`), proving from the guest-state
    invariant that the handler updates the guest PC field, preserves
    the register/memory layout invariant, and reaches its branch target
    without disturbing memory, output, or halted status. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralWordBounds MinskyNaN16LiteralA64Asm
  MinskyNaN16LiteralA64Exec MinskyNaN16LiteralA64Decode
  MinskyNaN16LiteralA64Step MinskyNaN16LiteralA64Guest
  MinskyNaN16LiteralA64Helpers MinskyNaN16LiteralA64Cls
  MinskyNaN16LiteralA64HeadClass.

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
  - unfold a64_set_pc. cbn [a64_reg Nat.eqb]. exact Hbase19.
  - split.
    + unfold a64_set_pc. cbn [a64_reg Nat.eqb]. reflexivity.
    + split.
      * unfold a64_set_pc. cbn [a64_reg Nat.eqb]. exact Hflag22.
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
    assert (Hpc1four : N.of_nat (4 * 1)%nat = 4%N) by reflexivity.
    rewrite Hpc1four, a64_rel_target_h_jmp.
    unfold s2.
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

Lemma a64_guest_state_ok_base21 :
  forall bound tn L s,
    A64GuestStateOk bound tn L s ->
    a64_reg s 21 = a64_guest_reg_base.
Proof.
  intros bound tn L s H.
  destruct H as (_ & _ & _ & Hreg & _).
  destruct Hreg as (Hb & _).
  exact Hb.
Qed.

Lemma a64_guest_reg_addr_neq_small :
  forall r k,
    (k < 256)%nat ->
    a64_guest_reg_addr r <> N.of_nat k.
Proof.
  intros r k Hk H.
  apply (f_equal N.to_nat) in H.
  rewrite a64_guest_reg_addr_to_nat, Nat2N.id in H.
  assert (Hc : (255%N < a64_guest_reg_base)%N)
    by (vm_compute; reflexivity).
  assert (Hgt : (255 < N.to_nat a64_guest_reg_base)%nat).
  { pose proof (N_lt_to_nat_lt _ _ Hc) as Hlt.
    change (N.to_nat 255%N < N.to_nat a64_guest_reg_base)%nat in Hlt.
    exact Hlt. }
  lia.
Qed.

Lemma a64_guest_str_w_idx_fetch32_4 :
  forall s rt r,
    a64_reg s 21 = a64_guest_reg_base ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    (rt < 31)%nat ->
    a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx rt 21 9) s)) 4%N =
    a64_fetch32 (a64_mem s) 4%N.
Proof.
  intros s rt r Hb Hid Hr Hrt.
  assert (H1 : N.add 4%N 1%N = 5%N) by (vm_compute; reflexivity).
  assert (H2 : N.add 4%N 2%N = 6%N) by (vm_compute; reflexivity).
  assert (H3 : N.add 4%N 3%N = 7%N) by (vm_compute; reflexivity).
  unfold a64_fetch32, a64_byte.
  rewrite H1, H2, H3.
  assert (Hne4 : 4%N <> a64_guest_reg_addr r).
  { intro Heq. exact (a64_guest_reg_addr_neq_small r 4 ltac:(lia)
      (eq_sym Heq)). }
  assert (Hne5 : 5%N <> a64_guest_reg_addr r).
  { intro Heq. exact (a64_guest_reg_addr_neq_small r 5 ltac:(lia)
      (eq_sym Heq)). }
  assert (Hne6 : 6%N <> a64_guest_reg_addr r).
  { intro Heq. exact (a64_guest_reg_addr_neq_small r 6 ltac:(lia)
      (eq_sym Heq)). }
  assert (Hne7 : 7%N <> a64_guest_reg_addr r).
  { intro Heq. exact (a64_guest_reg_addr_neq_small r 7 ltac:(lia)
      (eq_sym Heq)). }
  rewrite (a64_guest_str_w_idx_other s rt r 4%N Hb Hid Hr Hrt Hne4).
  rewrite (a64_guest_str_w_idx_other s rt r 5%N Hb Hid Hr Hrt Hne5).
  rewrite (a64_guest_str_w_idx_other s rt r 6%N Hb Hid Hr Hrt Hne6).
  rewrite (a64_guest_str_w_idx_other s rt r 7%N Hb Hid Hr Hrt Hne7).
  reflexivity.
Qed.

Lemma a64_guest_str_w_idx_fetch32_of_nat :
  forall s rt r k,
    (k < 252)%nat ->
    a64_reg s 21 = a64_guest_reg_base ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    (rt < 31)%nat ->
    a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx rt 21 9) s))
      (N.of_nat k) =
    a64_fetch32 (a64_mem s) (N.of_nat k).
Proof.
  intros s rt r k Hk Hb Hid Hr Hrt.
  assert (Hadd1 : N.add (N.of_nat k) 1%N = N.of_nat (k + 1)%nat) by
    (apply a64_N_of_nat_add1).
  assert (Hadd2 : N.add (N.of_nat k) 2%N = N.of_nat (k + 2)%nat) by
    (apply a64_N_of_nat_add2).
  assert (Hadd3 : N.add (N.of_nat k) 3%N = N.of_nat (k + 3)%nat) by
    (apply a64_N_of_nat_add3).
  unfold a64_fetch32, a64_byte.
  rewrite Hadd1, Hadd2, Hadd3.
  assert (Hne0 : N.of_nat k <> a64_guest_reg_addr r).
  { intro Hq. exact (a64_guest_reg_addr_neq_small r k ltac:(lia)
      (eq_sym Hq)). }
  assert (Hne1 : N.of_nat (k + 1)%nat <> a64_guest_reg_addr r).
  { intro Hq. exact (a64_guest_reg_addr_neq_small r (k + 1)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne2 : N.of_nat (k + 2)%nat <> a64_guest_reg_addr r).
  { intro Hq. exact (a64_guest_reg_addr_neq_small r (k + 2)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne3 : N.of_nat (k + 3)%nat <> a64_guest_reg_addr r).
  { intro Hq. exact (a64_guest_reg_addr_neq_small r (k + 3)%nat
      ltac:(lia) (eq_sym Hq)). }
  rewrite (a64_guest_str_w_idx_other s rt r (N.of_nat k)
    Hb Hid Hr Hrt Hne0).
  rewrite (a64_guest_str_w_idx_other s rt r (N.of_nat (k + 1)%nat)
    Hb Hid Hr Hrt Hne1).
  rewrite (a64_guest_str_w_idx_other s rt r (N.of_nat (k + 2)%nat)
    Hb Hid Hr Hrt Hne2).
  rewrite (a64_guest_str_w_idx_other s rt r (N.of_nat (k + 3)%nat)
    Hb Hid Hr Hrt Hne3).
  reflexivity.
Qed.

Lemma a64_guest_str_w_idx_fetch_program_nth :
  forall is rest s rt r k,
    (4 * k + 3 < 252)%nat ->
    (k < length is)%nat ->
    a64_mem s = a64_program_mem is rest ->
    a64_reg s 21 = a64_guest_reg_base ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    (rt < 31)%nat ->
    a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx rt 21 9) s))
      (N.of_nat (4 * k)) =
    N.land (a64_word (nth k is a64_nop)) a64_mask32.
Proof.
  intros is rest s rt r k Hsmall Hlen Hmem Hb Hid Hr Hrt.
  rewrite (a64_guest_str_w_idx_fetch32_of_nat s rt r (4 * k)
    ltac:(lia) Hb Hid Hr Hrt).
  rewrite Hmem.
  unfold a64_program_mem.
  apply a64_fetch32_program_nth. exact Hlen.
Qed.

Definition a64_h_movi_program : list A64Instr :=
  [a64_str_w_idx 11 21 9; a64_b 1%N].

Lemma a64_decode_h_movi_str :
  a64_decode_word (a64_word (a64_str_w_idx 11 21 9)) =
  Some (a64_str_w_idx 11 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_run_h_movi_program :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_movi_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_pc (a64_run 2%nat s) = 8%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (N.land (a64_reg s 11) a64_mask32))
      (a64_run 2%nat s) /\
    a64_halted (a64_run 2%nat s) = false /\
    a64_out (a64_run 2%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt Hidx Hr.
  set (s0 := a64_exec (a64_str_w_idx 11 21 9) s).
  set (s1 := a64_set_pc s0 4%N).
  set (s2 := a64_set_pc s1 8%N).
  assert (Hk0 : (0 < length a64_h_movi_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_movi_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1, s0. exact Hhalt. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_movi_program rest
      0%nat s (a64_str_w_idx 11 21 9)
      Hk0 eq_refl a64_decode_h_movi_str
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1, s0, a64_exec.
    rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate0 : A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r (N.land (a64_reg s 11) a64_mask32)) s0).
  { unfold s0.
    apply (a64_guest_state_ok_str_w_guest_reg bound tn L s 11 r
      Hb Hstate Hidx Hr).
    lia. }
  assert (Hstate1 : A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r (N.land (a64_reg s 11) a64_mask32)) s1).
  { unfold s1. apply a64_guest_state_ok_set_pc. exact Hstate0. }
  assert (Hbase21 : a64_reg s 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s Hstate). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s0) 4%N = a64_fetch32 (a64_mem s) 4%N).
  { unfold s0. apply (a64_guest_str_w_idx_fetch32_4 s 11 r
      Hbase21 Hidx Hr). lia. }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s0) (N.of_nat (4 * 1)%nat) =
    a64_fetch32 (a64_mem s) (N.of_nat (4 * 1)%nat)).
  { change (a64_fetch32 (a64_mem s0) 4%N =
            a64_fetch32 (a64_mem s) 4%N).
    exact Hfetch32eq. }
  assert (Hfetch : a64_fetch_instr s1 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 1)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq'.
    rewrite Hmem.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk1.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) = Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep2 : a64_step s1 = s2).
  { rewrite (a64_step_of_fetch s1 (a64_b 1%N) Hhalt1 Hfetch).
    cbn [a64_is_control a64_exec].
    rewrite Hpc1.
    assert (Hpc1four : N.of_nat (4 * 1)%nat = 4%N) by reflexivity.
    rewrite Hpc1four, a64_rel_target_h_jmp.
    unfold s2.
    reflexivity. }
  assert (Hstate2 : A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r (N.land (a64_reg s 11) a64_mask32)) s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate1. }
  assert (Hrun2 : a64_run 2%nat s = s2).
  { change (a64_step (a64_step s) = s2).
    rewrite Hstep1, Hstep2.
    reflexivity. }
  rewrite Hrun2.
  split.
  { unfold s2. reflexivity. }
  split.
  { exact Hstate2. }
  split.
  { unfold s2, s1, s0. exact Hhalt. }
  { unfold s2, s1, s0. reflexivity. }
Qed.

Definition a64_h_movhi_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 9;
   a64_ubfx false 13 13 0%N 16%N;
   a64_logic_shift false a64_op_orr false 13 13 11 a64_shift_lsl 16%N;
   a64_str_w_idx 13 21 9;
   a64_b 1%N].

Definition a64_h_movhi_val (old imm : N) : N :=
  N.land
    (a64_logic_shift_val false a64_op_orr false
      (a64_ubfx_val false old 0%N 16%N)
      imm a64_shift_lsl 16%N)
    a64_mask32.

Definition a64_h_movhi_new (L : LPState) (r : nat) (imm : N) : N :=
  a64_h_movhi_val (N.land (nth r (lp_reg L) 0%N) a64_mask32) imm.

Lemma a64_decode_h_movhi_ldr :
  a64_decode_word (a64_word (a64_ldr_w_idx 13 21 9)) =
  Some (a64_ldr_w_idx 13 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_movhi_ubfx :
  a64_decode_word (a64_word (a64_ubfx false 13 13 0%N 16%N)) =
  Some (a64_ubfx false 13 13 0%N 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_movhi_orr :
  a64_decode_word
    (a64_word (a64_logic_shift false a64_op_orr false 13 13 11
      a64_shift_lsl 16%N)) =
  Some (a64_logic_shift false a64_op_orr false 13 13 11
    a64_shift_lsl 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_movhi_str :
  a64_decode_word (a64_word (a64_str_w_idx 13 21 9)) =
  Some (a64_str_w_idx 13 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_movhi :
  a64_rel_target 16%N 1%N = 20%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_movhi_ldr :
  forall s,
    a64_exec (a64_ldr_w_idx 13 21 9) s =
    a64_set_reg s 13
      (N.land
        (a64_mem s (a64_idx_addr false (a64_reg s 21) (a64_reg s 9)))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_movhi_ubfx :
  forall s,
    a64_exec (a64_ubfx false 13 13 0%N 16%N) s =
    a64_set_reg s 13
      (a64_ubfx_val false (a64_reg s 13) 0%N 16%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_movhi_orr :
  forall s,
    a64_exec
      (a64_logic_shift false a64_op_orr false 13 13 11
        a64_shift_lsl 16%N) s =
    a64_set_reg s 13
      (a64_logic_shift_val false a64_op_orr false
        (a64_reg s 13) (a64_reg s 11) a64_shift_lsl 16%N).
Proof.
  intros. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_guest_state_ok_set_reg_work :
  forall bound tn L s i v,
    (i <> 19)%nat ->
    (i <> 20)%nat ->
    (i <> 21)%nat ->
    (i <> 22)%nat ->
    A64GuestStateOk bound tn L s ->
    A64GuestStateOk bound tn L (a64_set_reg s i v).
Proof.
  intros bound tn L s i v H19 H20 H21 H22 Hstate.
  destruct Hstate as (B19 & B20 & B22 & Hregs & Hmem).
  split.
  - unfold a64_set_reg.
    change ((if Nat.eqb 19 i then v else a64_reg s 19) =
            a64_guest_mem_base).
    destruct (Nat.eqb 19 i) eqn:E.
    + apply Nat.eqb_eq in E. exfalso. apply H19. symmetry. exact E.
    + exact B19.
  - split.
    + unfold a64_set_reg.
      change ((if Nat.eqb 20 i then v else a64_reg s 20) =
              N.of_nat (lp_pc L)).
      destruct (Nat.eqb 20 i) eqn:E.
      * apply Nat.eqb_eq in E. exfalso. apply H20. symmetry. exact E.
      * exact B20.
    + split.
      * unfold a64_set_reg.
        change ((if Nat.eqb 22 i then v else a64_reg s 22) =
                N.of_nat (lp_k L)).
        destruct (Nat.eqb 22 i) eqn:E.
        -- apply Nat.eqb_eq in E. exfalso. apply H22. symmetry. exact E.
        -- exact B22.
      * split.
        -- apply a64_guest_regs_ok_set_reg_other. exact H21. exact Hregs.
        -- apply a64_guest_mem_ok_set_reg. exact Hmem.
Qed.

Lemma a64_run_h_movhi_program :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_movhi_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_pc (a64_run 5%nat s) = 20%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (a64_h_movhi_new L r (a64_reg s 11)))
      (a64_run 5%nat s) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt Hidx Hr.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 9) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ubfx false 13 13 0%N 16%N) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_logic_shift false a64_op_orr false 13 13 11
      a64_shift_lsl 16%N) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_str_w_idx 13 21 9) s3) 16%N).
  set (s5 := a64_set_pc s4 20%N).
  assert (Hk0 : (0 < length a64_h_movhi_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_movhi_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_movhi_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_movhi_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_movhi_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_movhi_program rest).
  { unfold s1. rewrite a64_exec_h_movhi_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_movhi_program rest).
  { unfold s2. rewrite a64_exec_h_movhi_ubfx. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_movhi_program rest).
  { unfold s3. rewrite a64_exec_h_movhi_orr. exact Hmem2. }
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_movhi_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_movhi_ubfx. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_movhi_orr. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4, s3, s2, s1. exact Hhalt. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_movhi_program rest
      0%nat s (a64_ldr_w_idx 13 21 9)
      Hk0 eq_refl a64_decode_h_movhi_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_movhi_program rest
      1%nat s1 (a64_ubfx false 13 13 0%N 16%N)
      Hk1 eq_refl a64_decode_h_movhi_ubfx
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_movhi_program rest
      2%nat s2 (a64_logic_shift false a64_op_orr false 13 13 11
        a64_shift_lsl 16%N)
      Hk2 eq_refl a64_decode_h_movhi_orr
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_movhi_program rest
      3%nat s3 (a64_str_w_idx 13 21 9)
      Hk3 eq_refl a64_decode_h_movhi_str
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate_ldr : A64GuestStateOk bound tn L
      (a64_exec (a64_ldr_w_idx 13 21 9) s)).
  { rewrite a64_exec_h_movhi_ldr.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. apply a64_guest_state_ok_set_pc. exact Hstate_ldr. }
  assert (Hstate_ubfx : A64GuestStateOk bound tn L
      (a64_exec (a64_ubfx false 13 13 0%N 16%N) s1)).
  { rewrite a64_exec_h_movhi_ubfx.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate_ubfx. }
  assert (Hstate_orr : A64GuestStateOk bound tn L
      (a64_exec (a64_logic_shift false a64_op_orr false 13 13 11
        a64_shift_lsl 16%N) s2)).
  { rewrite a64_exec_h_movhi_orr.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate_orr. }
  assert (Hreg13_s1 : a64_reg s1 13 =
    N.land (nth r (lp_reg L) 0%N) a64_mask32).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg bound tn L s 13 r
      Hstate Hidx Hr). }
  assert (Hreg11_s1 : a64_reg s1 11 = a64_reg s 11).
  { unfold s1. rewrite a64_exec_h_movhi_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_movhi_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx. }
  assert (Hreg13_s2 : a64_reg s2 13 =
    a64_ubfx_val false
      (N.land (nth r (lp_reg L) 0%N) a64_mask32) 0%N 16%N).
  { unfold s2. rewrite a64_exec_h_movhi_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1. reflexivity. }
  assert (Hreg11_s2 : a64_reg s2 11 = a64_reg s 11).
  { unfold s2. rewrite a64_exec_h_movhi_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg11_s1. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_movhi_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s1. }
  assert (Hreg13_s3 : a64_reg s3 13 =
    a64_logic_shift_val false a64_op_orr false
      (a64_ubfx_val false
        (N.land (nth r (lp_reg L) 0%N) a64_mask32) 0%N 16%N)
      (a64_reg s 11) a64_shift_lsl 16%N).
  { unfold s3. rewrite a64_exec_h_movhi_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s2, Hreg11_s2. reflexivity. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. rewrite a64_exec_h_movhi_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s2. }
  assert (Hnew_eq : N.land (a64_reg s3 13) a64_mask32 =
    a64_h_movhi_new L r (a64_reg s 11)).
  { unfold a64_h_movhi_new, a64_h_movhi_val.
    rewrite Hreg13_s3. reflexivity. }
  assert (Hstate_str : A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (N.land (a64_reg s3 13) a64_mask32))
      (a64_exec (a64_str_w_idx 13 21 9) s3)).
  { apply (a64_guest_state_ok_str_w_guest_reg bound tn L s3 13 r
      Hb Hstate3 Hreg9_s3 Hr). lia. }
  rewrite Hnew_eq in Hstate_str.
  assert (Hstate4 : A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (a64_h_movhi_new L r (a64_reg s 11))) s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hfetch32eq :
    a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 13 21 9) s3))
      (N.of_nat 16%nat) =
    a64_fetch32 (a64_mem s3) (N.of_nat 16%nat)).
  { exact (a64_guest_str_w_idx_fetch32_of_nat s3 13 r 16
      ltac:(lia) (a64_guest_state_ok_base21 bound tn L s3 Hstate3)
      Hreg9_s3 Hr ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 13 21 9) s3))
      (N.of_nat (4 * 4)%nat) =
    a64_fetch32 (a64_mem s3) (N.of_nat (4 * 4)%nat)).
  { change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 13 21 9) s3))
      (N.of_nat 16%nat) =
      a64_fetch32 (a64_mem s3) (N.of_nat 16%nat)).
    exact Hfetch32eq. }
  assert (Hfetch : a64_fetch_instr s4 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32
        (a64_mem (a64_exec (a64_str_w_idx 13 21 9) s3))
        (N.of_nat (4 * 4)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem3.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk4.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep5 : a64_step s4 = s5).
  { rewrite (a64_step_of_fetch s4 (a64_b 1%N) Hhalt4 Hfetch).
    cbn [a64_is_control a64_exec].
    rewrite Hpc4.
    assert (Hpc4_16 : N.of_nat (4 * 4)%nat = 16%N) by reflexivity.
    rewrite Hpc4_16, a64_rel_target_h_movhi.
    unfold s5.
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (a64_h_movhi_new L r (a64_reg s 11))) s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step
      (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  rewrite Hrun5.
  split.
  { unfold s5. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { unfold s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s5, s4, s3, s2, s1. reflexivity. }
Qed.


Definition a64_fin_z_program : list A64Instr :=
  [a64_str_w_idx 2 21 9;
   a64_subs_w_imm 31 2 0%N;
   a64_cset false 22 0%N;
   a64_shift_imm false a64_shift_lsl 22 22 1%N;
   a64_b 1%N].

Definition a64_fin_z_zf (s : A64State) : bool :=
  a64_zf
    (a64_set_pc
      (a64_exec (a64_subs_w_imm 31 2 0%N)
        (a64_set_pc (a64_exec (a64_str_w_idx 2 21 9) s) 4%N))
      8%N).

Definition a64_guest_lp_set_k (L : LPState) (k : nat) : LPState :=
  {| lp_pc := lp_pc L;
     lp_reg := lp_reg L;
     lp_mem := lp_mem L;
     lp_k := k;
     lp_halted := lp_halted L;
     lp_out := lp_out L |}.

Lemma a64_guest_lp_set_k_overwrite :
  forall L k1 k2,
    a64_guest_lp_set_k (a64_guest_lp_set_k L k1) k2 =
    a64_guest_lp_set_k L k2.
Proof. intros. reflexivity. Qed.

Lemma a64_guest_state_ok_set_flag_reg :
  forall bound tn L s k,
    A64GuestStateOk bound tn L s ->
    A64GuestStateOk bound tn (a64_guest_lp_set_k L k)
      (a64_set_reg s 22 (N.of_nat k)).
Proof.
  intros bound tn L s k Hstate.
  destruct Hstate as (H19 & H20 & H22 & Hregs & Hmem).
  unfold A64GuestStateOk, a64_guest_lp_set_k.
  split.
  - rewrite (a64_set_reg_other s 22 (N.of_nat k) 19) by lia.
    exact H19.
  - split.
    + rewrite (a64_set_reg_other s 22 (N.of_nat k) 20) by lia.
      exact H20.
    + split.
      * rewrite a64_set_reg_same. reflexivity.
      * split.
        -- apply a64_guest_regs_ok_set_reg_other; [lia | exact Hregs].
        -- apply a64_guest_mem_ok_set_reg. exact Hmem.
Qed.

Lemma a64_guest_state_ok_set_nzcv :
  forall bound tn L s zf cf nf vf,
    A64GuestStateOk bound tn L s ->
    A64GuestStateOk bound tn L (a64_set_nzcv s zf cf nf vf).
Proof.
  intros bound tn L s zf cf nf vf Hstate.
  destruct Hstate as (H19 & H20 & H22 & Hregs & Hmem).
  split.
  - change (a64_reg s 19 = a64_guest_mem_base). exact H19.
  - split.
    + change (a64_reg s 20 = N.of_nat (lp_pc L)). exact H20.
    + split.
      * change (a64_reg s 22 = N.of_nat (lp_k L)). exact H22.
      * split.
        -- exact Hregs.
        -- exact Hmem.
Qed.

Lemma a64_decode_fin_z_str :
  a64_decode_word (a64_word (a64_str_w_idx 2 21 9)) =
  Some (a64_str_w_idx 2 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_fin_z_cmp :
  a64_decode_word (a64_word (a64_subs_w_imm 31 2 0%N)) =
  Some (a64_subs_w_imm 31 2 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_fin_z_cset :
  a64_decode_word (a64_word (a64_cset false 22 0%N)) =
  Some (a64_cset false 22 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_fin_z_lsl :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsl 22 22 1%N)) =
  Some (a64_shift_imm false a64_shift_lsl 22 22 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_fin_z :
  a64_rel_target 16%N 1%N = 20%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_fin_z_cmp :
  forall s,
    a64_exec (a64_subs_w_imm 31 2 0%N) s =
    a64_set_nzcv s
      (N.eqb
        (a64_sub_w (N.land (a64_reg s 2) a64_mask32) 0%N) 0%N)
      (N.leb 0%N (N.land (a64_reg s 2) a64_mask32))
      (a64_sign_bit false
        (a64_sub_w (N.land (a64_reg s 2) a64_mask32) 0%N))
      (a64_overflow_sub false
        (N.land (a64_reg s 2) a64_mask32) 0%N
        (a64_sub_w (N.land (a64_reg s 2) a64_mask32) 0%N)).
Proof.
  intro s. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_fin_z_cset :
  forall s,
    a64_exec (a64_cset false 22 0%N) s =
    a64_set_reg s 22
      (N.of_nat (if a64_zf s then 1%nat else 0%nat)).
Proof.
  intro s.
  unfold a64_cset.
  unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat Nat.eqb].
  destruct (a64_zf s); reflexivity.
Qed.

Lemma a64_exec_fin_z_lsl :
  forall s,
    a64_exec (a64_shift_imm false a64_shift_lsl 22 22 1%N) s =
    a64_set_reg s 22
      (a64_shift_val false a64_shift_lsl (a64_reg s 22) 1%N).
Proof. intros. reflexivity. Qed.

Lemma a64_shift_lsl_one_bool :
  forall b : bool,
    a64_shift_val false a64_shift_lsl
      (N.of_nat (if b then 1%nat else 0%nat)) 1%N =
    N.of_nat (if b then 2%nat else 0%nat).
Proof.
  intro b. destruct b; vm_compute; reflexivity.
Qed.

Lemma a64_run_fin_z_program :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_fin_z_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_pc (a64_run 5%nat s) = 20%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_k
        (a64_guest_lp_set_reg L r
          (N.land (a64_reg s 2) a64_mask32))
        (if a64_fin_z_zf s then 2%nat else 0%nat))
      (a64_run 5%nat s) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt Hidx Hr.
  set (s0 := a64_exec (a64_str_w_idx 2 21 9) s).
  set (s1 := a64_set_pc s0 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 2 0%N) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_cset false 22 0%N) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsl 22 22 1%N) s3) 16%N).
  set (s5 := a64_set_pc s4 20%N).
  set (L1 := a64_guest_lp_set_reg L r
    (N.land (a64_reg s 2) a64_mask32)).
  assert (Hk0 : (0 < length a64_fin_z_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_fin_z_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_fin_z_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_fin_z_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_fin_z_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1, s0. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_fin_z_cmp.
    change (a64_halted s1 = false). exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_fin_z_cset.
    change (a64_halted s2 = false). exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_fin_z_lsl.
    change (a64_halted s3 = false). exact Hhalt3. }
  assert (Hstate0 : A64GuestStateOk bound tn L1 s0).
  { unfold s0, L1.
    apply (a64_guest_state_ok_str_w_guest_reg bound tn L s 2 r
      Hb Hstate Hidx Hr). lia. }
  assert (Hstate1 : A64GuestStateOk bound tn L1 s1).
  { unfold s1. apply a64_guest_state_ok_set_pc. exact Hstate0. }
  assert (Hbase21 : a64_reg s 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s Hstate). }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_fin_z_program rest
      0%nat s (a64_str_w_idx 2 21 9)
      Hk0 eq_refl a64_decode_fin_z_str
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1, s0. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hfetch2 : a64_fetch_instr s1 =
    Some (a64_subs_w_imm 31 2 0%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 1)%nat)) =
      Some (a64_subs_w_imm 31 2 0%N)).
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s))
        (N.of_nat (4 * 1)%nat)) =
      Some (a64_subs_w_imm 31 2 0%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_fin_z_program rest s 2 r 1 ltac:(lia) Hk1 Hmem
      Hbase21 Hidx Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word (a64_word (a64_subs_w_imm 31 2 0%N)) =
      Some (a64_subs_w_imm 31 2 0%N)).
    apply a64_decode_fin_z_cmp. }
  assert (Hstep2 : a64_step s1 = s2).
  { rewrite (a64_step_of_fetch s1 (a64_subs_w_imm 31 2 0%N)
      Hhalt1 Hfetch2).
    cbn [a64_is_control].
    rewrite Hpc1.
    assert (Hpc1f : N.of_nat (4 * 1)%nat = 4%N) by reflexivity.
    rewrite Hpc1f.
    unfold s2.
    cbn [N.add].
    reflexivity. }
  assert (Hstate_cmp : A64GuestStateOk bound tn L1
    (a64_exec (a64_subs_w_imm 31 2 0%N) s1)).
  { rewrite a64_exec_fin_z_cmp.
    apply a64_guest_state_ok_set_nzcv. exact Hstate1. }
  assert (Hstate2 : A64GuestStateOk bound tn L1 s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate_cmp. }
  assert (Hfetch3 : a64_fetch_instr s2 =
    Some (a64_cset false 22 0%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 2)%nat)) =
      Some (a64_cset false 22 0%N)).
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s))
        (N.of_nat (4 * 2)%nat)) =
      Some (a64_cset false 22 0%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_fin_z_program rest s 2 r 2 ltac:(lia) Hk2 Hmem
      Hbase21 Hidx Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word (a64_word (a64_cset false 22 0%N)) =
      Some (a64_cset false 22 0%N)).
    apply a64_decode_fin_z_cset. }
  assert (Hstep3 : a64_step s2 = s3).
  { rewrite (a64_step_of_fetch s2 (a64_cset false 22 0%N)
      Hhalt2 Hfetch3).
    cbn [a64_is_control].
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    unfold s3.
    cbn [N.add].
    reflexivity. }
  assert (Hstate_cset : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L1
      (if a64_zf s2 then 1%nat else 0%nat))
    (a64_exec (a64_cset false 22 0%N) s2)).
  { rewrite a64_exec_fin_z_cset.
    apply a64_guest_state_ok_set_flag_reg. exact Hstate2. }
  assert (Hstate3 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L1
      (if a64_zf s2 then 1%nat else 0%nat)) s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate_cset. }
  assert (Hreg22_s3 : a64_reg s3 22 =
    N.of_nat (if a64_zf s2 then 1%nat else 0%nat)).
  { unfold s3. rewrite a64_exec_fin_z_cset.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hfetch4 : a64_fetch_instr s3 =
    Some (a64_shift_imm false a64_shift_lsl 22 22 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 3)%nat)) =
      Some (a64_shift_imm false a64_shift_lsl 22 22 1%N)).
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s))
        (N.of_nat (4 * 3)%nat)) =
      Some (a64_shift_imm false a64_shift_lsl 22 22 1%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_fin_z_program rest s 2 r 3 ltac:(lia) Hk3 Hmem
      Hbase21 Hidx Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word
      (a64_word (a64_shift_imm false a64_shift_lsl 22 22 1%N)) =
      Some (a64_shift_imm false a64_shift_lsl 22 22 1%N)).
    apply a64_decode_fin_z_lsl. }
  assert (Hstep4 : a64_step s3 = s4).
  { rewrite (a64_step_of_fetch s3
      (a64_shift_imm false a64_shift_lsl 22 22 1%N)
      Hhalt3 Hfetch4).
    cbn [a64_is_control].
    rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f.
    unfold s4.
    cbn [N.add].
    reflexivity. }
  assert (Hzf2 : a64_zf s2 = a64_fin_z_zf s).
  { unfold a64_fin_z_zf, s2, s1, s0. reflexivity. }
  assert (Hstate_lsl : A64GuestStateOk bound tn
    (a64_guest_lp_set_k
      (a64_guest_lp_set_k L1
        (if a64_zf s2 then 1%nat else 0%nat))
      (if a64_zf s2 then 2%nat else 0%nat))
    (a64_exec (a64_shift_imm false a64_shift_lsl 22 22 1%N) s3)).
  { rewrite a64_exec_fin_z_lsl.
    rewrite Hreg22_s3.
    rewrite a64_shift_lsl_one_bool.
    apply a64_guest_state_ok_set_flag_reg. exact Hstate3. }
  assert (Hstate4 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L1
      (if a64_fin_z_zf s then 2%nat else 0%nat)) s4).
  { unfold s4. apply a64_guest_state_ok_set_pc.
    rewrite <- Hzf2.
    change (A64GuestStateOk bound tn
      (a64_guest_lp_set_k
        (a64_guest_lp_set_k L1
          (if a64_zf s2 then 1%nat else 0%nat))
        (if a64_zf s2 then 2%nat else 0%nat))
      (a64_exec (a64_shift_imm false a64_shift_lsl 22 22 1%N) s3)).
    exact Hstate_lsl. }
  assert (Hfetch5 : a64_fetch_instr s4 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 4)%nat)) =
      Some (a64_b 1%N)).
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s))
        (N.of_nat (4 * 4)%nat)) =
      Some (a64_b 1%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_fin_z_program rest s 2 r 4 ltac:(lia) Hk4 Hmem
      Hbase21 Hidx Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word (a64_word (a64_b 1%N)) =
      Some (a64_b 1%N)).
    apply a64_decode_h_jmp_branch. }
  assert (Hstep5 : a64_step s4 = s5).
  { rewrite (a64_step_of_fetch s4 (a64_b 1%N) Hhalt4 Hfetch5).
    cbn [a64_is_control a64_exec].
    rewrite Hpc4.
    assert (Hpc4_16 : N.of_nat (4 * 4)%nat = 16%N) by reflexivity.
    rewrite Hpc4_16, a64_rel_target_fin_z.
    unfold s5.
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L1
      (if a64_fin_z_zf s then 2%nat else 0%nat)) s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step
      (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  rewrite Hrun5.
  unfold L1 in *.
  split.
  { unfold s5. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { unfold s5, s4, s3, s2, s1, s0. exact Hhalt. }
  { unfold s5, s4, s3, s2, s1, s0. reflexivity. }
Qed.


Definition a64_fin_zl_program : list A64Instr :=
  [a64_str_w_idx 2 21 9;
   a64_subs_w_imm 31 2 0%N;
   a64_cset false 4 0%N;
   a64_shift_imm false a64_shift_lsl 4 4 1%N;
   a64_logic_reg false a64_op_orr 22 4 3;
   a64_b 1%N].

Definition a64_fin_zl_lf (s : A64State) : bool :=
  N.eqb (a64_reg s 3) 1%N.

Lemma a64_decode_fin_zl_cset :
  a64_decode_word (a64_word (a64_cset false 4 0%N)) =
  Some (a64_cset false 4 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_fin_zl_lsl :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsl 4 4 1%N)) =
  Some (a64_shift_imm false a64_shift_lsl 4 4 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_fin_zl_orr :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_orr 22 4 3)) =
  Some (a64_logic_reg false a64_op_orr 22 4 3).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_fin_zl :
  a64_rel_target 20%N 1%N = 24%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_fin_zl_cset :
  forall s,
    a64_exec (a64_cset false 4 0%N) s =
    a64_set_reg s 4
      (N.of_nat (if a64_zf s then 1%nat else 0%nat)).
Proof.
  intro s.
  unfold a64_cset.
  unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat Nat.eqb].
  destruct (a64_zf s); reflexivity.
Qed.

Lemma a64_exec_fin_zl_lsl :
  forall s,
    a64_exec (a64_shift_imm false a64_shift_lsl 4 4 1%N) s =
    a64_set_reg s 4
      (a64_shift_val false a64_shift_lsl (a64_reg s 4) 1%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_fin_zl_orr :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 22 4 3) s =
    a64_set_reg s 22
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 4) a64_mask32)
        (N.land (a64_reg s 3) a64_mask32)).
Proof.
  intro s.
  unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity.
Qed.

Lemma a64_orr_fin_zl_value :
  forall (b : bool) (lf : nat),
    (lf < 2)%nat ->
    a64_logic_eval a64_op_orr
      (N.land (N.of_nat (if b then 2%nat else 0%nat)) a64_mask32)
      (N.land (N.of_nat lf) a64_mask32) =
    N.of_nat (pack_k b (N.eqb (N.of_nat lf) 1%N)).
Proof.
  intros b lf Hlf.
  destruct b; destruct lf as [|[|lf]]; try lia;
    vm_compute; reflexivity.
Qed.

Lemma a64_run_fin_zl_program :
  forall bound tn L s rest r lf,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_fin_zl_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_reg s 3 = N.of_nat lf ->
    (lf < 2)%nat ->
    a64_pc (a64_run 6%nat s) = 24%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_k
        (a64_guest_lp_set_reg L r
          (N.land (a64_reg s 2) a64_mask32))
        (pack_k (a64_fin_z_zf s) (a64_fin_zl_lf s)))
      (a64_run 6%nat s) /\
    a64_halted (a64_run 6%nat s) = false /\
    a64_out (a64_run 6%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r lf Hb Hstate Hpc Hmem Hhalt Hidx Hr
    Hw3 Hlf.
  set (s0 := a64_exec (a64_str_w_idx 2 21 9) s).
  set (s1 := a64_set_pc s0 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 2 0%N) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_cset false 4 0%N) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsl 4 4 1%N) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 22 4 3) s4) 20%N).
  set (s6 := a64_set_pc s5 24%N).
  set (L1 := a64_guest_lp_set_reg L r
    (N.land (a64_reg s 2) a64_mask32)).
  assert (Hk0 : (0 < length a64_fin_zl_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_fin_zl_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_fin_zl_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_fin_zl_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_fin_zl_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_fin_zl_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1, s0. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_fin_z_cmp.
    change (a64_halted s1 = false). exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_fin_zl_cset.
    change (a64_halted s2 = false). exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_fin_zl_lsl.
    change (a64_halted s3 = false). exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_fin_zl_orr.
    change (a64_halted s4 = false). exact Hhalt4. }
  assert (Hstate0 : A64GuestStateOk bound tn L1 s0).
  { unfold s0, L1.
    apply (a64_guest_state_ok_str_w_guest_reg bound tn L s 2 r
      Hb Hstate Hidx Hr). lia. }
  assert (Hstate1 : A64GuestStateOk bound tn L1 s1).
  { unfold s1. apply a64_guest_state_ok_set_pc. exact Hstate0. }
  assert (Hbase21 : a64_reg s 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s Hstate). }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_fin_zl_program rest
      0%nat s (a64_str_w_idx 2 21 9)
      Hk0 eq_refl a64_decode_fin_z_str
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1, s0. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hfetch2 : a64_fetch_instr s1 =
    Some (a64_subs_w_imm 31 2 0%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 1)%nat)) =
      Some (a64_subs_w_imm 31 2 0%N)).
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s))
        (N.of_nat (4 * 1)%nat)) =
      Some (a64_subs_w_imm 31 2 0%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_fin_zl_program rest s 2 r 1 ltac:(lia) Hk1 Hmem
      Hbase21 Hidx Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word (a64_word (a64_subs_w_imm 31 2 0%N)) =
      Some (a64_subs_w_imm 31 2 0%N)).
    apply a64_decode_fin_z_cmp. }
  assert (Hstep2 : a64_step s1 = s2).
  { rewrite (a64_step_of_fetch s1 (a64_subs_w_imm 31 2 0%N)
      Hhalt1 Hfetch2).
    cbn [a64_is_control].
    rewrite Hpc1.
    assert (Hpc1f : N.of_nat (4 * 1)%nat = 4%N) by reflexivity.
    rewrite Hpc1f.
    unfold s2.
    cbn [N.add].
    reflexivity. }
  assert (Hstate_cmp : A64GuestStateOk bound tn L1
    (a64_exec (a64_subs_w_imm 31 2 0%N) s1)).
  { rewrite a64_exec_fin_z_cmp.
    apply a64_guest_state_ok_set_nzcv. exact Hstate1. }
  assert (Hstate2 : A64GuestStateOk bound tn L1 s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate_cmp. }
  assert (Hfetch3 : a64_fetch_instr s2 =
    Some (a64_cset false 4 0%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 2)%nat)) =
      Some (a64_cset false 4 0%N)).
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s))
        (N.of_nat (4 * 2)%nat)) =
      Some (a64_cset false 4 0%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_fin_zl_program rest s 2 r 2 ltac:(lia) Hk2 Hmem
      Hbase21 Hidx Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word (a64_word (a64_cset false 4 0%N)) =
      Some (a64_cset false 4 0%N)).
    apply a64_decode_fin_zl_cset. }
  assert (Hstep3 : a64_step s2 = s3).
  { rewrite (a64_step_of_fetch s2 (a64_cset false 4 0%N)
      Hhalt2 Hfetch3).
    cbn [a64_is_control].
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    unfold s3.
    cbn [N.add].
    reflexivity. }
  assert (Hstate_cset : A64GuestStateOk bound tn L1
    (a64_exec (a64_cset false 4 0%N) s2)).
  { rewrite a64_exec_fin_zl_cset.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate3 : A64GuestStateOk bound tn L1 s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate_cset. }
  assert (Hreg4_s3 : a64_reg s3 4 =
    N.of_nat (if a64_zf s2 then 1%nat else 0%nat)).
  { unfold s3. rewrite a64_exec_fin_zl_cset.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg3_s1 : a64_reg s1 3 = N.of_nat lf).
  { unfold s1, s0. exact Hw3. }
  assert (Hreg3_s2 : a64_reg s2 3 = N.of_nat lf).
  { unfold s2. rewrite a64_exec_fin_z_cmp.
    change (a64_reg s1 3 = N.of_nat lf). exact Hreg3_s1. }
  assert (Hreg3_s3 : a64_reg s3 3 = N.of_nat lf).
  { unfold s3. rewrite a64_exec_fin_zl_cset.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s2. }
  assert (Hfetch4 : a64_fetch_instr s3 =
    Some (a64_shift_imm false a64_shift_lsl 4 4 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 3)%nat)) =
      Some (a64_shift_imm false a64_shift_lsl 4 4 1%N)).
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s))
        (N.of_nat (4 * 3)%nat)) =
      Some (a64_shift_imm false a64_shift_lsl 4 4 1%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_fin_zl_program rest s 2 r 3 ltac:(lia) Hk3 Hmem
      Hbase21 Hidx Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word
      (a64_word (a64_shift_imm false a64_shift_lsl 4 4 1%N)) =
      Some (a64_shift_imm false a64_shift_lsl 4 4 1%N)).
    apply a64_decode_fin_zl_lsl. }
  assert (Hstep4 : a64_step s3 = s4).
  { rewrite (a64_step_of_fetch s3
      (a64_shift_imm false a64_shift_lsl 4 4 1%N)
      Hhalt3 Hfetch4).
    cbn [a64_is_control].
    rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f.
    unfold s4.
    cbn [N.add].
    reflexivity. }
  assert (Hstate_lsl_exec : A64GuestStateOk bound tn L1
    (a64_exec (a64_shift_imm false a64_shift_lsl 4 4 1%N) s3)).
  { rewrite a64_exec_fin_zl_lsl.
    rewrite Hreg4_s3.
    rewrite a64_shift_lsl_one_bool.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate4 : A64GuestStateOk bound tn L1 s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate_lsl_exec. }
  assert (Hreg4_s4 : a64_reg s4 4 =
    N.of_nat (if a64_zf s2 then 2%nat else 0%nat)).
  { unfold s4. rewrite a64_exec_fin_zl_lsl.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg4_s3.
    apply a64_shift_lsl_one_bool. }
  assert (Hreg3_s4 : a64_reg s4 3 = N.of_nat lf).
  { unfold s4. rewrite a64_exec_fin_zl_lsl.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s3. }
  assert (Hzf2 : a64_zf s2 = a64_fin_z_zf s).
  { unfold a64_fin_z_zf, s2, s1, s0. reflexivity. }
  assert (Hlf_eq : a64_fin_zl_lf s = N.eqb (N.of_nat lf) 1%N).
  { unfold a64_fin_zl_lf. rewrite Hw3. reflexivity. }
  assert (Hfetch5 : a64_fetch_instr s4 =
    Some (a64_logic_reg false a64_op_orr 22 4 3)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 4)%nat)) =
      Some (a64_logic_reg false a64_op_orr 22 4 3)).
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s))
        (N.of_nat (4 * 4)%nat)) =
      Some (a64_logic_reg false a64_op_orr 22 4 3)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_fin_zl_program rest s 2 r 4 ltac:(lia) Hk4 Hmem
      Hbase21 Hidx Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word
      (a64_word (a64_logic_reg false a64_op_orr 22 4 3)) =
      Some (a64_logic_reg false a64_op_orr 22 4 3)).
    apply a64_decode_fin_zl_orr. }
  assert (Hstep5 : a64_step s4 = s5).
  { rewrite (a64_step_of_fetch s4
      (a64_logic_reg false a64_op_orr 22 4 3)
      Hhalt4 Hfetch5).
    cbn [a64_is_control].
    rewrite Hpc4.
    assert (Hpc4f : N.of_nat (4 * 4)%nat = 16%N) by reflexivity.
    rewrite Hpc4f.
    unfold s5.
    cbn [N.add].
    reflexivity. }
  assert (Hstate_orr_exec : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L1
      (pack_k (a64_fin_z_zf s) (a64_fin_zl_lf s)))
    (a64_exec (a64_logic_reg false a64_op_orr 22 4 3) s4)).
  { rewrite a64_exec_fin_zl_orr.
    rewrite Hreg4_s4, Hreg3_s4.
    rewrite (a64_orr_fin_zl_value (a64_zf s2) lf Hlf).
    rewrite Hzf2.
    rewrite <- Hlf_eq.
    apply a64_guest_state_ok_set_flag_reg. exact Hstate4. }
  assert (Hstate5 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L1
      (pack_k (a64_fin_z_zf s) (a64_fin_zl_lf s))) s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate_orr_exec. }
  assert (Hfetch6 : a64_fetch_instr s5 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s0) (N.of_nat (4 * 5)%nat)) =
      Some (a64_b 1%N)).
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s))
        (N.of_nat (4 * 5)%nat)) =
      Some (a64_b 1%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_fin_zl_program rest s 2 r 5 ltac:(lia) Hk5 Hmem
      Hbase21 Hidx Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word (a64_word (a64_b 1%N)) =
      Some (a64_b 1%N)).
    apply a64_decode_h_jmp_branch. }
  assert (Hstep6 : a64_step s5 = s6).
  { rewrite (a64_step_of_fetch s5 (a64_b 1%N) Hhalt5 Hfetch6).
    cbn [a64_is_control a64_exec].
    rewrite Hpc5.
    assert (Hpc5f : N.of_nat (4 * 5)%nat = 20%N) by reflexivity.
    rewrite Hpc5f, a64_rel_target_fin_zl.
    unfold s6.
    reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L1
      (pack_k (a64_fin_z_zf s) (a64_fin_zl_lf s))) s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate5. }
  assert (Hrun6 : a64_run 6%nat s = s6).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))) = s6).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6.
    reflexivity. }
  rewrite Hrun6.
  unfold L1 in *.
  split.
  { unfold s6. reflexivity. }
  split.
  { exact Hstate6. }
  split.
  { unfold s6, s5, s4, s3, s2, s1, s0. exact Hhalt. }
  { unfold s6, s5, s4, s3, s2, s1, s0. reflexivity. }
Qed.


Lemma a64_guest_state_ok_ldr_w_guest_reg_ri :
  forall bound tn L s rt ri r,
    A64GuestStateOk bound tn L s ->
    a64_reg s ri = N.of_nat r ->
    (r < 16)%nat ->
    a64_reg (a64_exec (a64_ldr_w_idx rt 21 ri) s) rt =
    N.land (nth r (lp_reg L) 0%N) a64_mask32.
Proof.
  intros bound tn L s rt ri r Hstate Hidx Hr.
  destruct Hstate as (_ & _ & _ & Hregs & _).
  destruct Hregs as (Hbase & Hlen & Htab).
  unfold a64_exec. cbn zeta.
  rewrite Hbase, Hidx.
  rewrite a64_guest_reg_idx_addr by exact Hr.
  cbn zeta.
  rewrite a64_set_reg_same.
  rewrite (Htab r Hr).
  apply N_land_mask32_idem.
Qed.

Definition a64_h_shift_program (op : A64ShiftOp) : list A64Instr :=
  [a64_ubfx false 14 11 0%N 5%N;
   a64_ldr_w_idx 13 21 10;
   a64_shift_reg false op 2 13 14;
   a64_b 1%N].

Lemma a64_decode_h_shift_ubfx :
  a64_decode_word (a64_word (a64_ubfx false 14 11 0%N 5%N)) =
  Some (a64_ubfx false 14 11 0%N 5%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_shift_ldr :
  a64_decode_word (a64_word (a64_ldr_w_idx 13 21 10)) =
  Some (a64_ldr_w_idx 13 21 10).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_shift_op :
  forall op,
    a64_decode_word (a64_word (a64_shift_reg false op 2 13 14)) =
    Some (a64_shift_reg false op 2 13 14).
Proof. intro op. destruct op; vm_compute; reflexivity. Qed.

Lemma a64_rel_target_h_shift :
  a64_rel_target 12%N 1%N = 16%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_shift_ubfx :
  forall s,
    a64_exec (a64_ubfx false 14 11 0%N 5%N) s =
    a64_set_reg s 14
      (a64_ubfx_val false (a64_reg s 11) 0%N 5%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_shift_ldr :
  forall s,
    a64_exec (a64_ldr_w_idx 13 21 10) s =
    a64_set_reg s 13
      (N.land
        (a64_mem s
          (a64_idx_addr false (a64_reg s 21) (a64_reg s 10)))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_shift_op :
  forall s op,
    a64_exec (a64_shift_reg false op 2 13 14) s =
    a64_set_reg s 2
      (a64_shift_val false op (a64_reg s 13) (a64_reg s 14)).
Proof. intros. destruct op; reflexivity. Qed.

Lemma a64_run_h_shift_program :
  forall bound tn L s rest op a,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem (a64_h_shift_program op) rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    (a < 16)%nat ->
    a64_pc (a64_run 4%nat s) = 16%N /\
    A64GuestStateOk bound tn L (a64_run 4%nat s) /\
    a64_reg (a64_run 4%nat s) 2 =
      a64_shift_val false op
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (a64_ubfx_val false (a64_reg s 11) 0%N 5%N) /\
    a64_halted (a64_run 4%nat s) = false /\
    a64_out (a64_run 4%nat s) = a64_out s.
Proof.
  intros bound tn L s rest op a Hstate Hpc Hmem Hhalt Hidx10 Ha.
  set (s1 := a64_set_pc
    (a64_exec (a64_ubfx false 14 11 0%N 5%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_shift_reg false op 2 13 14) s2) 12%N).
  set (s4 := a64_set_pc s3 16%N).
  assert (Hk0 : (0 < length (a64_h_shift_program op))%nat)
    by (simpl; lia).
  assert (Hk1 : (1 < length (a64_h_shift_program op))%nat)
    by (simpl; lia).
  assert (Hk2 : (2 < length (a64_h_shift_program op))%nat)
    by (simpl; lia).
  assert (Hk3 : (3 < length (a64_h_shift_program op))%nat)
    by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ubfx.
    change (a64_halted s = false). exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_shift_ldr.
    change (a64_halted s1 = false). exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_shift_op.
    change (a64_halted s2 = false). exact Hhalt2. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem (a64_h_shift_program op) rest).
  { unfold s1. rewrite a64_exec_h_shift_ubfx. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem (a64_h_shift_program op) rest).
  { unfold s2. rewrite a64_exec_h_shift_ldr. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem (a64_h_shift_program op) rest).
  { unfold s3. rewrite a64_exec_h_shift_op. exact Hmem2. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol
      (a64_h_shift_program op) rest 0%nat s
      (a64_ubfx false 14 11 0%N 5%N)
      Hk0 eq_refl a64_decode_h_shift_ubfx
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol
      (a64_h_shift_program op) rest 1%nat s1
      (a64_ldr_w_idx 13 21 10)
      Hk1 eq_refl a64_decode_h_shift_ldr
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol
      (a64_h_shift_program op) rest 2%nat s2
      (a64_shift_reg false op 2 13 14)
      Hk2 eq_refl (a64_decode_h_shift_op op)
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_control
      (a64_h_shift_program op) rest 3%nat s3 (a64_b 1%N)
      Hk3 eq_refl a64_decode_h_jmp_branch
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4, a64_exec.
    rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f, a64_rel_target_h_shift.
    reflexivity. }
  assert (Hstate_ubfx : A64GuestStateOk bound tn L
      (a64_exec (a64_ubfx false 14 11 0%N 5%N) s)).
  { rewrite a64_exec_h_shift_ubfx.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. apply a64_guest_state_ok_set_pc. exact Hstate_ubfx. }
  assert (Hstate_ldr : A64GuestStateOk bound tn L
      (a64_exec (a64_ldr_w_idx 13 21 10) s1)).
  { rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate_ldr. }
  assert (Hstate_op : A64GuestStateOk bound tn L
      (a64_exec (a64_shift_reg false op 2 13 14) s2)).
  { rewrite a64_exec_h_shift_op.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate_op. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate3. }
  assert (Hreg10_s1 : a64_reg s1 10 = N.of_nat a).
  { unfold s1. rewrite a64_exec_h_shift_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx10. }
  assert (Hreg13_s2 : a64_reg s2 13 =
    N.land (nth a (lp_reg L) 0%N) a64_mask32).
  { unfold s2.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 13 10 a Hstate1 Hreg10_s1 Ha). }
  assert (Hreg14_s1 : a64_reg s1 14 =
    a64_ubfx_val false (a64_reg s 11) 0%N 5%N).
  { unfold s1. rewrite a64_exec_h_shift_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg14_s2 : a64_reg s2 14 =
    a64_ubfx_val false (a64_reg s 11) 0%N 5%N).
  { unfold s2. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s1. }
  assert (Hreg2_s3 : a64_reg s3 2 =
    a64_shift_val false op (a64_reg s2 13) (a64_reg s2 14)).
  { unfold s3. rewrite a64_exec_h_shift_op.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hrun4 : a64_run 4%nat s = s4).
  { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4.
    reflexivity. }
  rewrite Hrun4.
  split.
  { unfold s4. reflexivity. }
  split.
  { exact Hstate4. }
  split.
  { unfold s4.
    change (a64_reg s3 2 =
      a64_shift_val false op
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (a64_ubfx_val false (a64_reg s 11) 0%N 5%N)).
    rewrite Hreg2_s3, Hreg13_s2, Hreg14_s2.
    reflexivity. }
  split.
  { unfold s4, s3, s2, s1. exact Hhalt. }
  { unfold s4, s3, s2, s1. reflexivity. }
Qed.


Definition a64_h_addsub_program (is_sub : bool) : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_adds_reg false is_sub 2 13 14;
   a64_cset false 3 (if is_sub then 3%N else 2%N);
   a64_b 1%N].

Lemma a64_decode_h_addsub_ldr14 :
  a64_decode_word (a64_word (a64_ldr_w_idx 14 21 12)) =
  Some (a64_ldr_w_idx 14 21 12).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_addsub_op :
  forall is_sub,
    a64_decode_word
      (a64_word (a64_adds_reg false is_sub 2 13 14)) =
    Some (a64_adds_reg false is_sub 2 13 14).
Proof. intro is_sub. destruct is_sub; vm_compute; reflexivity. Qed.

Lemma a64_decode_h_addsub_cset :
  forall (is_sub : bool),
    a64_decode_word
      (a64_word
        (a64_cset false 3 (if is_sub then 3%N else 2%N))) =
    Some (a64_cset false 3 (if is_sub then 3%N else 2%N)).
Proof. intro is_sub. destruct is_sub; vm_compute; reflexivity. Qed.

Lemma a64_exec_h_addsub_ldr14 :
  forall s,
    a64_exec (a64_ldr_w_idx 14 21 12) s =
    a64_set_reg s 14
      (N.land
        (a64_mem s
          (a64_idx_addr false (a64_reg s 21) (a64_reg s 12)))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_addsub_op :
  forall s is_sub,
    a64_exec (a64_adds_reg false is_sub 2 13 14) s =
    a64_set_nzcv
      (a64_set_reg s 2
        (a64_add_or_sub_reg false is_sub
          (N.land (a64_reg s 13) a64_mask32)
          (N.land (a64_reg s 14) a64_mask32)))
      (N.eqb
        (a64_add_or_sub_reg false is_sub
          (N.land (a64_reg s 13) a64_mask32)
          (N.land (a64_reg s 14) a64_mask32)) 0%N)
      (if is_sub
       then N.leb (N.land (a64_reg s 14) a64_mask32)
                  (N.land (a64_reg s 13) a64_mask32)
       else N.leb a64_two32
              (N.add (N.land (a64_reg s 13) a64_mask32)
                     (N.land (a64_reg s 14) a64_mask32)))
      (a64_sign_bit false
        (a64_add_or_sub_reg false is_sub
          (N.land (a64_reg s 13) a64_mask32)
          (N.land (a64_reg s 14) a64_mask32)))
      (if is_sub
       then a64_overflow_sub false
              (N.land (a64_reg s 13) a64_mask32)
              (N.land (a64_reg s 14) a64_mask32)
              (a64_add_or_sub_reg false is_sub
                (N.land (a64_reg s 13) a64_mask32)
                (N.land (a64_reg s 14) a64_mask32))
       else a64_overflow_add false
              (N.land (a64_reg s 13) a64_mask32)
              (N.land (a64_reg s 14) a64_mask32)
              (a64_add_or_sub_reg false is_sub
                (N.land (a64_reg s 13) a64_mask32)
                (N.land (a64_reg s 14) a64_mask32))).
Proof.
  intros s is_sub.
  unfold a64_exec. cbn zeta.
  destruct is_sub; reflexivity.
Qed.

Lemma a64_exec_h_addsub_cset :
  forall (s : A64State) (is_sub : bool),
    a64_exec
      (a64_cset false 3 (if is_sub then 3%N else 2%N)) s =
    a64_set_reg s 3
      (N.of_nat
        (if Bool.eqb (a64_cf s) (negb is_sub)
         then 1%nat else 0%nat)).
Proof.
  intros s is_sub.
  destruct is_sub.
  - unfold a64_cset. unfold a64_exec. cbn zeta.
    unfold a64_cond_holds. cbn [N.to_nat Nat.eqb].
    destruct (a64_cf s); reflexivity.
  - unfold a64_cset. unfold a64_exec. cbn zeta.
    unfold a64_cond_holds. cbn [N.to_nat Nat.eqb].
    destruct (a64_cf s); reflexivity.
Qed.

Lemma a64_run_h_addsub_program :
  forall bound tn L s rest is_sub a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem (a64_h_addsub_program is_sub) rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    a64_pc (a64_run 5%nat s) = 20%N /\
    A64GuestStateOk bound tn L (a64_run 5%nat s) /\
    a64_reg (a64_run 5%nat s) 2 =
      a64_add_or_sub_reg false is_sub
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32) /\
    a64_reg (a64_run 5%nat s) 3 =
      N.of_nat
        (if Bool.eqb (a64_cf (a64_run 3%nat s)) (negb is_sub)
         then 1%nat else 0%nat) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest is_sub a b Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Ha Hb.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_adds_reg false is_sub 2 13 14) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_cset false 3 (if is_sub then 3%N else 2%N)) s3)
    16%N).
  set (s5 := a64_set_pc s4 20%N).
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (lowB := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  assert (Hk0 : (0 < length (a64_h_addsub_program is_sub))%nat)
    by (simpl; lia).
  assert (Hk1 : (1 < length (a64_h_addsub_program is_sub))%nat)
    by (simpl; lia).
  assert (Hk2 : (2 < length (a64_h_addsub_program is_sub))%nat)
    by (simpl; lia).
  assert (Hk3 : (3 < length (a64_h_addsub_program is_sub))%nat)
    by (simpl; lia).
  assert (Hk4 : (4 < length (a64_h_addsub_program is_sub))%nat)
    by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    change (a64_halted s = false). exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    change (a64_halted s1 = false). exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_addsub_op.
    change (a64_halted s2 = false). exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_addsub_cset.
    change (a64_halted s3 = false). exact Hhalt3. }
  assert (Hmem1 : a64_mem s1 =
    a64_program_mem (a64_h_addsub_program is_sub) rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 =
    a64_program_mem (a64_h_addsub_program is_sub) rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 =
    a64_program_mem (a64_h_addsub_program is_sub) rest).
  { unfold s3. rewrite a64_exec_h_addsub_op. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 =
    a64_program_mem (a64_h_addsub_program is_sub) rest).
  { unfold s4. rewrite a64_exec_h_addsub_cset. exact Hmem3. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol
      (a64_h_addsub_program is_sub) rest 0%nat s
      (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol
      (a64_h_addsub_program is_sub) rest 1%nat s1
      (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol
      (a64_h_addsub_program is_sub) rest 2%nat s2
      (a64_adds_reg false is_sub 2 13 14)
      Hk2 eq_refl (a64_decode_h_addsub_op is_sub)
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol
      (a64_h_addsub_program is_sub) rest 3%nat s3
      (a64_cset false 3 (if is_sub then 3%N else 2%N))
      Hk3 eq_refl (a64_decode_h_addsub_cset is_sub)
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_control
      (a64_h_addsub_program is_sub) rest 4%nat s4 (a64_b 1%N)
      Hk4 eq_refl a64_decode_h_jmp_branch
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5, a64_exec.
    rewrite Hpc4.
    assert (Hpc4f : N.of_nat (4 * 4)%nat = 16%N) by reflexivity.
    rewrite Hpc4f, a64_rel_target_h_movhi.
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_addsub_op.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_addsub_cset.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx12. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = lowB).
  { unfold s2.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hidx12_s1 Hb). }
  assert (Hreg14_s3 : a64_reg s3 14 = lowB).
  { unfold s3. rewrite a64_exec_h_addsub_op.
    cbn [a64_reg a64_set_pc a64_set_nzcv a64_set_reg Nat.eqb].
    exact Hreg14_s2. }
  assert (HlowA : N.land lowA a64_mask32 = lowA).
  { unfold lowA. apply N_land_mask32_idem. }
  assert (HlowB : N.land lowB a64_mask32 = lowB).
  { unfold lowB. apply N_land_mask32_idem. }
  assert (Hreg2_s3 : a64_reg s3 2 =
    a64_add_or_sub_reg false is_sub lowA lowB).
  { unfold s3. rewrite a64_exec_h_addsub_op.
    cbn [a64_reg a64_set_pc a64_set_nzcv a64_set_reg Nat.eqb].
    rewrite Hreg13_s2, Hreg14_s2.
    rewrite HlowA, HlowB.
    reflexivity. }
  assert (Hreg3_s4 : a64_reg s4 3 =
    N.of_nat
      (if Bool.eqb (a64_cf s3) (negb is_sub)
       then 1%nat else 0%nat)).
  { unfold s4. rewrite a64_exec_h_addsub_cset.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  rewrite Hrun5.
  unfold lowA, lowB in *.
  split.
  { unfold s5. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { unfold s5, s4.
    change (a64_reg s3 2 =
      a64_add_or_sub_reg false is_sub
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32)).
    exact Hreg2_s3. }
  split.
  { unfold s5, s4.
    rewrite Hrun3.
    exact Hreg3_s4. }
  split.
  { unfold s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s5, s4, s3, s2, s1. reflexivity. }
Qed.


Definition a64_h_cmp_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_adds_reg false true 31 13 14;
   a64_cset false 3 0%N;
   a64_shift_imm false a64_shift_lsl 3 3 1%N;
   a64_cset false 4 3%N;
   a64_logic_reg false a64_op_orr 22 3 4;
   a64_b 1%N].

Lemma a64_decode_h_cmp_cmp :
  a64_decode_word (a64_word (a64_adds_reg false true 31 13 14)) =
  Some (a64_adds_reg false true 31 13 14).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_cmp_cset_eq :
  a64_decode_word (a64_word (a64_cset false 3 0%N)) =
  Some (a64_cset false 3 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_cmp_lsl :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsl 3 3 1%N)) =
  Some (a64_shift_imm false a64_shift_lsl 3 3 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_cmp_cset_lo :
  a64_decode_word (a64_word (a64_cset false 4 3%N)) =
  Some (a64_cset false 4 3%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_cmp_orr :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_orr 22 3 4)) =
  Some (a64_logic_reg false a64_op_orr 22 3 4).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_cmp :
  a64_rel_target 28%N 1%N = 32%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_cmp_cmp :
  forall s,
    a64_exec (a64_adds_reg false true 31 13 14) s =
    a64_set_nzcv s
      (N.eqb
        (a64_sub_w (N.land (a64_reg s 13) a64_mask32)
                   (N.land (a64_reg s 14) a64_mask32)) 0%N)
      (N.leb (N.land (a64_reg s 14) a64_mask32)
             (N.land (a64_reg s 13) a64_mask32))
      (a64_sign_bit false
        (a64_sub_w (N.land (a64_reg s 13) a64_mask32)
                   (N.land (a64_reg s 14) a64_mask32)))
      (a64_overflow_sub false
        (N.land (a64_reg s 13) a64_mask32)
        (N.land (a64_reg s 14) a64_mask32)
        (a64_sub_w (N.land (a64_reg s 13) a64_mask32)
                   (N.land (a64_reg s 14) a64_mask32))).
Proof.
  intro s.
  unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_add_or_sub_reg].
  reflexivity.
Qed.

Lemma a64_exec_h_cmp_cset_eq :
  forall s,
    a64_exec (a64_cset false 3 0%N) s =
    a64_set_reg s 3
      (N.of_nat (if a64_zf s then 1%nat else 0%nat)).
Proof.
  intro s.
  unfold a64_cset. unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat Nat.eqb].
  destruct (a64_zf s); reflexivity.
Qed.

Lemma a64_exec_h_cmp_lsl :
  forall s,
    a64_exec (a64_shift_imm false a64_shift_lsl 3 3 1%N) s =
    a64_set_reg s 3
      (a64_shift_val false a64_shift_lsl (a64_reg s 3) 1%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_cmp_cset_lo :
  forall s,
    a64_exec (a64_cset false 4 3%N) s =
    a64_set_reg s 4
      (N.of_nat
        (if negb (a64_cf s) then 1%nat else 0%nat)).
Proof.
  intro s.
  unfold a64_cset. unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat Nat.eqb].
  destruct (a64_cf s); reflexivity.
Qed.

Lemma a64_exec_h_cmp_orr :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 22 3 4) s =
    a64_set_reg s 22
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 3) a64_mask32)
        (N.land (a64_reg s 4) a64_mask32)).
Proof.
  intro s.
  unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity.
Qed.

Lemma a64_orr_h_cmp_value :
  forall (zf cf : bool),
    a64_logic_eval a64_op_orr
      (N.land (N.of_nat (if zf then 2%nat else 0%nat)) a64_mask32)
      (N.land (N.of_nat (if negb cf then 1%nat else 0%nat)) a64_mask32) =
    N.of_nat (pack_k zf (negb cf)).
Proof.
  intros zf cf.
  destruct zf, cf; vm_compute; reflexivity.
Qed.

Lemma a64_run_h_cmp_program :
  forall bound tn L s rest a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_cmp_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    a64_pc (a64_run 8%nat s) = 32%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_k L
        (pack_k (a64_zf (a64_run 3%nat s))
                (negb (a64_cf (a64_run 3%nat s)))))
      (a64_run 8%nat s) /\
    a64_halted (a64_run 8%nat s) = false /\
    a64_out (a64_run 8%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b Hstate Hpc Hmem Hhalt Hidx10 Hidx12 Ha Hb.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_adds_reg false true 31 13 14) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_cset false 3 0%N) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsl 3 3 1%N) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_cset false 4 3%N) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 22 3 4) s6) 28%N).
  set (s8 := a64_set_pc s7 32%N).
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (lowB := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  assert (Hk0 : (0 < length a64_h_cmp_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_cmp_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_cmp_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_cmp_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_cmp_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_cmp_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_cmp_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_cmp_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    change (a64_halted s = false). exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    change (a64_halted s1 = false). exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_cmp_cmp.
    change (a64_halted s2 = false). exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq.
    change (a64_halted s3 = false). exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_cmp_lsl.
    change (a64_halted s4 = false). exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_cmp_cset_lo.
    change (a64_halted s5 = false). exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_cmp_orr.
    change (a64_halted s6 = false). exact Hhalt6. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_cmp_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_cmp_program rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_cmp_program rest).
  { unfold s3. rewrite a64_exec_h_cmp_cmp. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_cmp_program rest).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_cmp_program rest).
  { unfold s5. rewrite a64_exec_h_cmp_lsl. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_cmp_program rest).
  { unfold s6. rewrite a64_exec_h_cmp_cset_lo. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_cmp_program rest).
  { unfold s7. rewrite a64_exec_h_cmp_orr. exact Hmem6. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmp_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmp_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmp_program rest
      2%nat s2 (a64_adds_reg false true 31 13 14)
      Hk2 eq_refl a64_decode_h_cmp_cmp
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmp_program rest
      3%nat s3 (a64_cset false 3 0%N)
      Hk3 eq_refl a64_decode_h_cmp_cset_eq
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmp_program rest
      4%nat s4 (a64_shift_imm false a64_shift_lsl 3 3 1%N)
      Hk4 eq_refl a64_decode_h_cmp_lsl
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmp_program rest
      5%nat s5 (a64_cset false 4 3%N)
      Hk5 eq_refl a64_decode_h_cmp_cset_lo
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmp_program rest
      6%nat s6 (a64_logic_reg false a64_op_orr 22 3 4)
      Hk6 eq_refl a64_decode_h_cmp_orr
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_control a64_h_cmp_program rest
      7%nat s7 (a64_b 1%N)
      Hk7 eq_refl a64_decode_h_jmp_branch
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw. unfold s8, a64_exec.
    rewrite Hpc7.
    assert (Hpc7f : N.of_nat (4 * 7)%nat = 28%N) by reflexivity.
    rewrite Hpc7f, a64_rel_target_h_cmp.
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_cmp_cmp.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_cmp_lsl.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_cmp_cset_lo.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx12. }
  assert (Hreg14_s2 : a64_reg s2 14 = lowB).
  { unfold s2.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hidx12_s1 Hb). }
  assert (Hzf_s4 : a64_zf s4 = a64_zf s3).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq.
    cbn [a64_zf a64_set_pc a64_set_reg]. reflexivity. }
  assert (Hcf_s5 : a64_cf s5 = a64_cf s3).
  { unfold s5. rewrite a64_exec_h_cmp_lsl.
    cbn [a64_cf a64_set_pc a64_set_reg].
    unfold s4. rewrite a64_exec_h_cmp_cset_eq.
    cbn [a64_cf a64_set_pc a64_set_reg]. reflexivity. }
  assert (Hreg3_s4 : a64_reg s4 3 =
    N.of_nat (if a64_zf s3 then 1%nat else 0%nat)).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg3_s5 : a64_reg s5 3 =
    N.of_nat (if a64_zf s3 then 2%nat else 0%nat)).
  { unfold s5. rewrite a64_exec_h_cmp_lsl.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg3_s4.
    apply a64_shift_lsl_one_bool. }
  assert (Hreg4_s6 : a64_reg s6 4 =
    N.of_nat (if negb (a64_cf s3) then 1%nat else 0%nat)).
  { unfold s6. rewrite a64_exec_h_cmp_cset_lo.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hcf_s5. reflexivity. }
  assert (Hreg3_s6 : a64_reg s6 3 =
    N.of_nat (if a64_zf s3 then 2%nat else 0%nat)).
  { unfold s6. rewrite a64_exec_h_cmp_cset_lo.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s5. }
  assert (Hstate_orr : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L
      (pack_k (a64_zf s3) (negb (a64_cf s3))))
    (a64_exec (a64_logic_reg false a64_op_orr 22 3 4) s6)).
  { rewrite a64_exec_h_cmp_orr.
    rewrite Hreg3_s6, Hreg4_s6.
    rewrite (a64_orr_h_cmp_value (a64_zf s3) (a64_cf s3)).
    apply a64_guest_state_ok_set_flag_reg. exact Hstate6. }
  assert (Hstate7 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L
      (pack_k (a64_zf s3) (negb (a64_cf s3)))) s7).
  { unfold s7. apply a64_guest_state_ok_set_pc. exact Hstate_orr. }
  assert (Hstate8 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L
      (pack_k (a64_zf s3) (negb (a64_cf s3)))) s8).
  { unfold s8. apply a64_guest_state_ok_set_pc. exact Hstate7. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  assert (Hrun8 : a64_run 8%nat s = s8).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))) = s8).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8.
    reflexivity. }
  rewrite Hrun8.
  split.
  { unfold s8. reflexivity. }
  split.
  { rewrite Hrun3. exact Hstate8. }
  split.
  { unfold s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.


Definition a64_h_ld_index
    (s : A64State) (L : LPState) (a : nat) : N :=
  let lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32 in
  let v1 := a64_add_or_sub_reg false false
              (N.land lowA a64_mask32)
              (N.land (a64_reg s 11) a64_mask32) in
  a64_logic_eval a64_op_and
    (N.land v1 a64_mask32)
    (N.land (a64_reg s 23) a64_mask32).

Definition a64_h_ld_value (cell : N) : N :=
  a64_ubfx_val true (N.land cell a64_mask64) 16%N 32%N.

Definition a64_h_ld_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_add_reg false false 13 13 11;
   a64_logic_reg false a64_op_and 13 13 23;
   a64_ldr_x_idx 1 19 13;
   a64_ubfx true 1 1 16%N 32%N;
   a64_str_w_idx 1 21 9;
   a64_b 1%N].

Lemma a64_decode_h_ld_add :
  a64_decode_word
    (a64_word (a64_add_reg false false 13 13 11)) =
  Some (a64_add_reg false false 13 13 11).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ld_and :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_and 13 13 23)) =
  Some (a64_logic_reg false a64_op_and 13 13 23).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ld_ldrx :
  a64_decode_word (a64_word (a64_ldr_x_idx 1 19 13)) =
  Some (a64_ldr_x_idx 1 19 13).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ld_ubfx :
  a64_decode_word
    (a64_word (a64_ubfx true 1 1 16%N 32%N)) =
  Some (a64_ubfx true 1 1 16%N 32%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ld_str :
  a64_decode_word (a64_word (a64_str_w_idx 1 21 9)) =
  Some (a64_str_w_idx 1 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_ld :
  a64_rel_target 24%N 1%N = 28%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_ld_add :
  forall s,
    a64_exec (a64_add_reg false false 13 13 11) s =
    a64_set_reg s 13
      (a64_add_or_sub_reg false false
        (N.land (a64_reg s 13) a64_mask32)
        (N.land (a64_reg s 11) a64_mask32)).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ld_and :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 13 13 23) s =
    a64_set_reg s 13
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 13) a64_mask32)
        (N.land (a64_reg s 23) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity.
Qed.

Lemma a64_exec_h_ld_ldrx :
  forall s,
    a64_exec (a64_ldr_x_idx 1 19 13) s =
    a64_set_reg s 1
      (N.land
        (a64_mem s
          (a64_idx_addr true (a64_reg s 19) (a64_reg s 13)))
        a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ld_ubfx :
  forall s,
    a64_exec (a64_ubfx true 1 1 16%N 32%N) s =
    a64_set_reg s 1
      (a64_ubfx_val true (a64_reg s 1) 16%N 32%N).
Proof. intros. reflexivity. Qed.

Lemma a64_run_h_ld_program :
  forall bound tn L s rest a r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_ld_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat r ->
    (a < 16)%nat ->
    (r < 16)%nat ->
    (N.to_nat (a64_h_ld_index s L a) < bound)%nat ->
    a64_pc (a64_run 7%nat s) = 28%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (N.land
          (a64_h_ld_value
            (mem_getN tn (lp_mem L)
              (N.to_nat (a64_h_ld_index s L a))))
          a64_mask32))
      (a64_run 7%nat s) /\
    a64_halted (a64_run 7%nat s) = false /\
    a64_out (a64_run 7%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a r Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hr Hbound.
  set (idx := a64_h_ld_index s L a).
  set (cell := mem_getN tn (lp_mem L) (N.to_nat idx)).
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_add_reg false false 13 13 11) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 13 13 23) s2) 12%N).
  set (s4 := a64_set_pc (a64_exec (a64_ldr_x_idx 1 19 13) s3) 16%N).
  set (s5 := a64_set_pc (a64_exec (a64_ubfx true 1 1 16%N 32%N) s4) 20%N).
  set (s6 := a64_set_pc (a64_exec (a64_str_w_idx 1 21 9) s5) 24%N).
  set (s7 := a64_set_pc s6 28%N).
  set (Ld := a64_guest_lp_set_reg L r
    (N.land (a64_h_ld_value cell) a64_mask32)).
  assert (Hk0 : (0 < length a64_h_ld_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_ld_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_ld_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_ld_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_ld_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_ld_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_ld_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    change (a64_halted s = false). exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_ld_add.
    change (a64_halted s1 = false). exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_ld_and.
    change (a64_halted s2 = false). exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_ld_ldrx.
    change (a64_halted s3 = false). exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_ld_ubfx.
    change (a64_halted s4 = false). exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. change (a64_halted s5 = false). exact Hhalt5. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ld_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_ld_program rest).
  { unfold s2. rewrite a64_exec_h_ld_add. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_ld_program rest).
  { unfold s3. rewrite a64_exec_h_ld_and. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_ld_program rest).
  { unfold s4. rewrite a64_exec_h_ld_ldrx. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_ld_program rest).
  { unfold s5. rewrite a64_exec_h_ld_ubfx. exact Hmem4. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ld_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ld_program rest
      1%nat s1 (a64_add_reg false false 13 13 11)
      Hk1 eq_refl a64_decode_h_ld_add
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ld_program rest
      2%nat s2 (a64_logic_reg false a64_op_and 13 13 23)
      Hk2 eq_refl a64_decode_h_ld_and
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ld_program rest
      3%nat s3 (a64_ldr_x_idx 1 19 13)
      Hk3 eq_refl a64_decode_h_ld_ldrx
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ld_program rest
      4%nat s4 (a64_ubfx true 1 1 16%N 32%N)
      Hk4 eq_refl a64_decode_h_ld_ubfx
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ld_program rest
      5%nat s5 (a64_str_w_idx 1 21 9)
      Hk5 eq_refl a64_decode_h_ld_str
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_ld_add.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_ld_and.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_ld_ldrx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_ld_ubfx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg13_s1 : a64_reg s1 13 =
    N.land (nth a (lp_reg L) 0%N) a64_mask32).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hreg11_s1 : a64_reg s1 11 = a64_reg s 11).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg23_s1 : a64_reg s1 23 = a64_reg s 23).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg23_s2 : a64_reg s2 23 = a64_reg s 23).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg23_s1. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s2. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat r).
  { unfold s4. rewrite a64_exec_h_ld_ldrx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat r).
  { unfold s5. rewrite a64_exec_h_ld_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s4. }
  assert (Hreg13_s2 : a64_reg s2 13 =
    a64_add_or_sub_reg false false
      (N.land (N.land (nth a (lp_reg L) 0%N) a64_mask32) a64_mask32)
      (N.land (a64_reg s 11) a64_mask32)).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1, Hreg11_s1. reflexivity. }
  assert (Hreg13_s3 : a64_reg s3 13 = idx).
  { unfold s3. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s2, Hreg23_s2.
    unfold idx, a64_h_ld_index. cbn zeta.
    reflexivity. }
  assert (Hidx13_nat : a64_reg s3 13 = N.of_nat (N.to_nat idx)).
  { rewrite N2Nat.id. exact Hreg13_s3. }
  assert (Hreg1_s4 : a64_reg s4 1 = N.land cell a64_mask64).
  { unfold s4.
    exact (a64_guest_state_ok_ldr_x_cell bound tn L s3 1 13
      (N.to_nat idx) Hstate3 Hidx13_nat Hbound). }
  assert (Hreg1_s5 : a64_reg s5 1 = a64_h_ld_value cell).
  { unfold s5. rewrite a64_exec_h_ld_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s4. reflexivity. }
  assert (Hstate_store : A64GuestStateOk bound tn Ld
    (a64_exec (a64_str_w_idx 1 21 9) s5)).
  { unfold Ld. rewrite <- Hreg1_s5.
    apply (a64_guest_state_ok_str_w_guest_reg bound tn L s5 1 r
      Hb Hstate5 Hreg9_s5 Hr). lia. }
  assert (Hstate6 : A64GuestStateOk bound tn Ld s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate_store. }
  assert (Hbase21_s5 : a64_reg s5 21 = a64_guest_reg_base).
  { exact (a64_guest_state_ok_base21 bound tn L s5 Hstate5). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s6) (N.of_nat 24%nat) =
    a64_fetch32 (a64_mem s5) (N.of_nat 24%nat)).
  { unfold s6.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 1 21 9) s5))
      (N.of_nat 24%nat) = a64_fetch32 (a64_mem s5) (N.of_nat 24%nat)).
    exact (a64_guest_str_w_idx_fetch32_of_nat s5 1 r 24
      ltac:(lia) Hbase21_s5 Hreg9_s5 Hr ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s6) (N.of_nat (4 * 6)%nat) =
    a64_fetch32 (a64_mem s5) (N.of_nat (4 * 6)%nat)).
  { change (a64_fetch32 (a64_mem s6) (N.of_nat 24%nat) =
            a64_fetch32 (a64_mem s5) (N.of_nat 24%nat)).
    exact Hfetch32eq. }
  assert (Hfetch7 : a64_fetch_instr s6 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s6) (N.of_nat (4 * 6)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem5.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk6.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep7 : a64_step s6 = s7).
  { rewrite (a64_step_of_fetch s6 (a64_b 1%N) Hhalt6 Hfetch7).
    cbn [a64_is_control a64_exec].
    rewrite Hpc6.
    assert (Hpc6f : N.of_nat (4 * 6)%nat = 24%N) by reflexivity.
    rewrite Hpc6f, a64_rel_target_h_ld.
    unfold s7.
    reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn Ld s7).
  { unfold s7. apply a64_guest_state_ok_set_pc. exact Hstate6. }
  assert (Hrun7 : a64_run 7%nat s = s7).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s)))))) = s7).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6, Hstep7.
    reflexivity. }
  rewrite Hrun7.
  unfold Ld, cell, idx in *.
  split.
  { unfold s7. reflexivity. }
  split.
  { exact Hstate7. }
  split.
  { unfold s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.


Lemma a64_guest_cell_addr_nat_neq_small :
  forall a k,
    (a < 4366)%nat ->
    (k < 256)%nat ->
    a64_guest_cell_addr (N.of_nat a) <> N.of_nat k.
Proof.
  intros a k Ha Hk H.
  rewrite a64_guest_cell_addr_of_nat in H by exact Ha.
  apply (f_equal N.to_nat) in H.
  rewrite N2Nat.inj_add, N2Nat.inj_mul in H.
  change (N.to_nat 8%N) with 8%nat in H.
  try rewrite !Nat2N.id in H.
  assert (Hc : (255%N < a64_guest_mem_base)%N)
    by (vm_compute; reflexivity).
  assert (Hgt : (255 < N.to_nat a64_guest_mem_base)%nat).
  { pose proof (N_lt_to_nat_lt _ _ Hc) as Hlt.
    change (N.to_nat 255%N < N.to_nat a64_guest_mem_base)%nat in Hlt.
    exact Hlt. }
  lia.
Qed.

Lemma a64_guest_str_x_idx_fetch32_of_nat :
  forall s rt rm a k,
    (k < 252)%nat ->
    (a < 4366)%nat ->
    a64_reg s 19 = a64_guest_mem_base ->
    a64_reg s rm = N.of_nat a ->
    (rt < 31)%nat ->
    a64_fetch32 (a64_mem (a64_exec (a64_str_x_idx rt 19 rm) s))
      (N.of_nat k) =
    a64_fetch32 (a64_mem s) (N.of_nat k).
Proof.
  intros s rt rm a k Hk Ha Hb Hid Hrt.
  assert (Hadd1 : N.add (N.of_nat k) 1%N = N.of_nat (k + 1)%nat) by
    (apply a64_N_of_nat_add1).
  assert (Hadd2 : N.add (N.of_nat k) 2%N = N.of_nat (k + 2)%nat) by
    (apply a64_N_of_nat_add2).
  assert (Hadd3 : N.add (N.of_nat k) 3%N = N.of_nat (k + 3)%nat) by
    (apply a64_N_of_nat_add3).
  unfold a64_fetch32, a64_byte.
  rewrite Hadd1, Hadd2, Hadd3.
  assert (Hne0 : N.of_nat k <> a64_guest_cell_addr (N.of_nat a)).
  { intro Hq. exact (a64_guest_cell_addr_nat_neq_small a k Ha ltac:(lia)
      (eq_sym Hq)). }
  assert (Hne1 : N.of_nat (k + 1)%nat <>
                 a64_guest_cell_addr (N.of_nat a)).
  { intro Hq. exact (a64_guest_cell_addr_nat_neq_small a (k + 1)%nat
      Ha ltac:(lia) (eq_sym Hq)). }
  assert (Hne2 : N.of_nat (k + 2)%nat <>
                 a64_guest_cell_addr (N.of_nat a)).
  { intro Hq. exact (a64_guest_cell_addr_nat_neq_small a (k + 2)%nat
      Ha ltac:(lia) (eq_sym Hq)). }
  assert (Hne3 : N.of_nat (k + 3)%nat <>
                 a64_guest_cell_addr (N.of_nat a)).
  { intro Hq. exact (a64_guest_cell_addr_nat_neq_small a (k + 3)%nat
      Ha ltac:(lia) (eq_sym Hq)). }
  rewrite (a64_guest_str_x_idx_other s rt rm (N.of_nat a)
    (N.of_nat k) Hb Hid Hrt Hne0).
  rewrite (a64_guest_str_x_idx_other s rt rm (N.of_nat a)
    (N.of_nat (k + 1)%nat) Hb Hid Hrt Hne1).
  rewrite (a64_guest_str_x_idx_other s rt rm (N.of_nat a)
    (N.of_nat (k + 2)%nat) Hb Hid Hrt Hne2).
  rewrite (a64_guest_str_x_idx_other s rt rm (N.of_nat a)
    (N.of_nat (k + 3)%nat) Hb Hid Hrt Hne3).
  reflexivity.
Qed.

Lemma a64_guest_mem_ok_str_x_idx :
  forall bound mem s rt rm a,
    (bound <= 4366)%nat ->
    A64GuestMemOk bound mem s ->
    a64_reg s 19 = a64_guest_mem_base ->
    a64_reg s rm = N.of_nat a ->
    (a < bound)%nat ->
    (rt < 31)%nat ->
    A64GuestMemOk bound
      (fun a' =>
        if Nat.eqb a' a
        then N.land (a64_reg s rt) a64_mask64
        else mem a')
      (a64_exec (a64_str_x_idx rt 19 rm) s).
Proof.
  intros bound mem s rt rm a Hb Hok Hbase Hidx Ha Hrt a' Ha'.
  destruct (Nat.eq_dec a' a) as [-> | Hne].
  - rewrite (a64_guest_str_x_idx_mem s rt rm (N.of_nat a)
      Hbase Hidx Hrt).
    rewrite Nat.eqb_refl.
    reflexivity.
  - assert (Hdisj :
      a64_guest_cell_addr (N.of_nat a') <>
      a64_guest_cell_addr (N.of_nat a)).
    { intro Heq. apply Hne. apply a64_guest_cell_addr_inj.
      - eapply Nat.lt_le_trans; [exact Ha' | exact Hb].
      - eapply Nat.lt_le_trans; [exact Ha | exact Hb].
      - exact Heq. }
    rewrite (a64_guest_str_x_idx_other s rt rm (N.of_nat a)
      (a64_guest_cell_addr (N.of_nat a')) Hbase Hidx Hrt Hdisj).
    rewrite (Hok a' Ha').
    destruct (Nat.eqb a' a) eqn:E.
    + apply Nat.eqb_eq in E. contradiction.
    + reflexivity.
Qed.



Definition a64_h_tick_value (s : A64State) : N :=
  a64_udiv_val true
    (N.land
      (N.mul
        (N.land (a64_cntvct s) a64_mask64)
        (N.land (a64_shift_imm16 1000%N 0 a64_mask64) a64_mask64))
      a64_mask64)
    (a64_cntfrq s).

Definition a64_h_tick_program : list A64Instr :=
  [a64_mrs_cntvct 13;
   a64_mrs_cntfrq 14;
   a64_movz_x 16 1000%N 0;
   a64_mul_reg true 13 13 16;
   a64_udiv true 13 13 14;
   a64_str_w_idx 13 21 9;
   a64_b 1%N].

Lemma a64_decode_h_tick_mrsvt :
  a64_decode_word (a64_word (a64_mrs_cntvct 13)) =
  Some (a64_mrs_cntvct 13).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_tick_mrsfrq :
  a64_decode_word (a64_word (a64_mrs_cntfrq 14)) =
  Some (a64_mrs_cntfrq 14).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_tick_movz :
  a64_decode_word (a64_word (a64_movz_x 16 1000%N 0)) =
  Some (a64_movz_x 16 1000%N 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_tick_mul :
  a64_decode_word
    (a64_word (a64_mul_reg true 13 13 16)) =
  Some (a64_mul_reg true 13 13 16).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_tick_udiv :
  a64_decode_word
    (a64_word (a64_udiv true 13 13 14)) =
  Some (a64_udiv true 13 13 14).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_tick_str :
  a64_decode_word (a64_word (a64_str_w_idx 13 21 9)) =
  Some (a64_str_w_idx 13 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_tick_mrsvt :
  forall s,
    a64_exec (a64_mrs_cntvct 13) s =
    a64_set_reg s 13 (a64_cntvct s).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_tick_mrsfrq :
  forall s,
    a64_exec (a64_mrs_cntfrq 14) s =
    a64_set_reg s 14 (a64_cntfrq s).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_tick_movz :
  forall s,
    a64_exec (a64_movz_x 16 1000%N 0) s =
    a64_set_reg s 16 (a64_shift_imm16 1000%N 0 a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_tick_mul :
  forall s,
    a64_exec (a64_mul_reg true 13 13 16) s =
    a64_set_reg s 13
      (N.land
        (N.mul
          (N.land (a64_reg s 13) a64_mask64)
          (N.land (a64_reg s 16) a64_mask64))
        a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_tick_udiv :
  forall s,
    a64_exec (a64_udiv true 13 13 14) s =
    a64_set_reg s 13
      (a64_udiv_val true (a64_reg s 13) (a64_reg s 14)).
Proof. intros. reflexivity. Qed.

Lemma a64_run_h_tick_program :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_tick_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_pc (a64_run 7%nat s) = 28%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (N.land (a64_h_tick_value s) a64_mask32))
      (a64_run 7%nat s) /\
    a64_halted (a64_run 7%nat s) = false /\
    a64_out (a64_run 7%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt Hidx9 Hr.
  set (s1 := a64_set_pc (a64_exec (a64_mrs_cntvct 13) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_mrs_cntfrq 14) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_movz_x 16 1000%N 0) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_mul_reg true 13 13 16) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_udiv true 13 13 14) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_str_w_idx 13 21 9) s5) 24%N).
  set (s7 := a64_set_pc s6 28%N).
  set (Ld := a64_guest_lp_set_reg L r
    (N.land (a64_h_tick_value s) a64_mask32)).
  assert (Hk0 : (0 < length a64_h_tick_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_tick_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_tick_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_tick_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_tick_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_tick_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_tick_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_tick_mrsvt.
    change (a64_halted s = false). exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_tick_mrsfrq.
    change (a64_halted s1 = false). exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_tick_movz.
    change (a64_halted s2 = false). exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_tick_mul.
    change (a64_halted s3 = false). exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_tick_udiv.
    change (a64_halted s4 = false). exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. change (a64_halted s5 = false). exact Hhalt5. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_tick_program rest).
  { unfold s1. rewrite a64_exec_h_tick_mrsvt. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_tick_program rest).
  { unfold s2. rewrite a64_exec_h_tick_mrsfrq. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_tick_program rest).
  { unfold s3. rewrite a64_exec_h_tick_movz. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_tick_program rest).
  { unfold s4. rewrite a64_exec_h_tick_mul. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_tick_program rest).
  { unfold s5. rewrite a64_exec_h_tick_udiv. exact Hmem4. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_tick_program rest
      0%nat s (a64_mrs_cntvct 13)
      Hk0 eq_refl a64_decode_h_tick_mrsvt
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_tick_program rest
      1%nat s1 (a64_mrs_cntfrq 14)
      Hk1 eq_refl a64_decode_h_tick_mrsfrq
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_tick_program rest
      2%nat s2 (a64_movz_x 16 1000%N 0)
      Hk2 eq_refl a64_decode_h_tick_movz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_tick_program rest
      3%nat s3 (a64_mul_reg true 13 13 16)
      Hk3 eq_refl a64_decode_h_tick_mul
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_tick_program rest
      4%nat s4 (a64_udiv true 13 13 14)
      Hk4 eq_refl a64_decode_h_tick_udiv
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_tick_mrsvt.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_tick_mrsfrq.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_tick_movz.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_tick_mul.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_tick_udiv.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg13_s1 : a64_reg s1 13 = a64_cntvct s).
  { unfold s1. rewrite a64_exec_h_tick_mrsvt.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg13_s2 : a64_reg s2 13 = a64_cntvct s).
  { unfold s2. rewrite a64_exec_h_tick_mrsfrq.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = a64_cntfrq s).
  { unfold s2. rewrite a64_exec_h_tick_mrsfrq.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    change (a64_cntfrq s1 = a64_cntfrq s).
    unfold s1. rewrite a64_exec_h_tick_mrsvt.
    reflexivity. }
  assert (Hreg16_s3 : a64_reg s3 16 =
    a64_shift_imm16 1000%N 0 a64_mask64).
  { unfold s3. rewrite a64_exec_h_tick_movz.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg13_s3 : a64_reg s3 13 = a64_cntvct s).
  { unfold s3. rewrite a64_exec_h_tick_movz.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s2. }
  assert (Hreg14_s3 : a64_reg s3 14 = a64_cntfrq s).
  { unfold s3. rewrite a64_exec_h_tick_movz.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s2. }
  assert (Hreg13_s4 : a64_reg s4 13 =
    N.land
      (N.mul
        (N.land (a64_cntvct s) a64_mask64)
        (N.land
          (a64_shift_imm16 1000%N 0 a64_mask64) a64_mask64))
      a64_mask64).
  { unfold s4. rewrite a64_exec_h_tick_mul.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s3, Hreg16_s3.
    reflexivity. }
  assert (Hreg14_s4 : a64_reg s4 14 = a64_cntfrq s).
  { unfold s4. rewrite a64_exec_h_tick_mul.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s3. }
  assert (Hreg13_s5 : a64_reg s5 13 = a64_h_tick_value s).
  { unfold s5. rewrite a64_exec_h_tick_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s4, Hreg14_s4.
    unfold a64_h_tick_value. reflexivity. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_tick_mrsvt.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_tick_mrsfrq.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. rewrite a64_exec_h_tick_movz.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s2. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat r).
  { unfold s4. rewrite a64_exec_h_tick_mul.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat r).
  { unfold s5. rewrite a64_exec_h_tick_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s4. }
  assert (Hstate_store : A64GuestStateOk bound tn Ld
    (a64_exec (a64_str_w_idx 13 21 9) s5)).
  { unfold Ld. rewrite <- Hreg13_s5.
    apply (a64_guest_state_ok_str_w_guest_reg bound tn L s5 13 r
      Hb Hstate5 Hreg9_s5 Hr). lia. }
  assert (Hstate6 : A64GuestStateOk bound tn Ld s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate_store. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_tick_program rest
      5%nat s5 (a64_str_w_idx 13 21 9)
      Hk5 eq_refl a64_decode_h_tick_str
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hbase21_s5 : a64_reg s5 21 = a64_guest_reg_base).
  { exact (a64_guest_state_ok_base21 bound tn L s5 Hstate5). }
  assert (Hfetch7 : a64_fetch_instr s6 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32
        (a64_mem (a64_exec (a64_str_w_idx 13 21 9) s5))
        (N.of_nat (4 * 6)%nat)) = Some (a64_b 1%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_h_tick_program rest s5 13 r 6 ltac:(lia) Hk6 Hmem5
      Hbase21_s5 Hreg9_s5 Hr ltac:(lia)).
    rewrite a64_decode_word_mask32.
    change (a64_decode_word (a64_word (a64_b 1%N)) =
      Some (a64_b 1%N)).
    apply a64_decode_h_jmp_branch. }
  assert (Hstep7 : a64_step s6 = s7).
  { rewrite (a64_step_of_fetch s6 (a64_b 1%N) Hhalt6 Hfetch7).
    cbn [a64_is_control a64_exec].
    rewrite Hpc6.
    assert (Hpc6f : N.of_nat (4 * 6)%nat = 24%N) by reflexivity.
    rewrite Hpc6f, a64_rel_target_h_ld.
    unfold s7.
    reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn Ld s7).
  { unfold s7. apply a64_guest_state_ok_set_pc. exact Hstate6. }
  assert (Hrun7 : a64_run 7%nat s = s7).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s)))))) = s7).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6, Hstep7.
    reflexivity. }
  rewrite Hrun7.
  unfold Ld in *.
  split.
  { unfold s7. reflexivity. }
  split.
  { exact Hstate7. }
  split.
  { unfold s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.


Definition a64_h_jmpf_value (s : A64State) : N :=
  a64_logic_eval a64_op_and
    (N.land (a64_ubfx_val false (a64_reg s 6) 0%N 24%N) a64_mask32)
    (N.land (a64_reg s 25) a64_mask32).

Definition a64_h_jmpf_program : list A64Instr :=
  [a64_ubfx false 2 6 0%N 24%N;
   a64_logic_reg false a64_op_and 20 2 25;
   a64_b 1%N].

Lemma a64_decode_h_jmpf_ubfx :
  a64_decode_word (a64_word (a64_ubfx false 2 6 0%N 24%N)) =
  Some (a64_ubfx false 2 6 0%N 24%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_jmpf_and :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_and 20 2 25)) =
  Some (a64_logic_reg false a64_op_and 20 2 25).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_jmpf :
  a64_rel_target 8%N 1%N = 12%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_jmpf_ubfx :
  forall s,
    a64_exec (a64_ubfx false 2 6 0%N 24%N) s =
    a64_set_reg s 2
      (a64_ubfx_val false (a64_reg s 6) 0%N 24%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_jmpf_and :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 20 2 25) s =
    a64_set_reg s 20
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 2) a64_mask32)
        (N.land (a64_reg s 25) a64_mask32)).
Proof.
  intro s.
  unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity.
Qed.

Lemma a64_guest_state_ok_set_guest_pc_reg :
  forall bound tn L s p,
    A64GuestStateOk bound tn L s ->
    A64GuestStateOk bound tn (a64_guest_lp_set_pc L p)
      (a64_set_reg s 20 (N.of_nat p)).
Proof.
  intros bound tn L s p Hstate.
  exact (a64_guest_state_ok_set_guest_pc bound tn L s 0%N p Hstate).
Qed.

Lemma a64_guest_state_ok_set_guest_pc_value :
  forall bound tn L s p v,
    A64GuestStateOk bound tn L s ->
    v = N.of_nat p ->
    A64GuestStateOk bound tn (a64_guest_lp_set_pc L p)
      (a64_set_reg s 20 v).
Proof.
  intros bound tn L s p v Hstate Hv.
  rewrite Hv.
  apply a64_guest_state_ok_set_guest_pc_reg. exact Hstate.
Qed.

Lemma a64_run_h_jmpf_program :
  forall bound tn L s rest,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_jmpf_program rest ->
    a64_halted s = false ->
    a64_pc (a64_run 3%nat s) = 12%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_pc L (N.to_nat (a64_h_jmpf_value s)))
      (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_out (a64_run 3%nat s) = a64_out s.
Proof.
  intros bound tn L s rest Hstate Hpc Hmem Hhalt.
  set (s1 := a64_set_pc
    (a64_exec (a64_ubfx false 2 6 0%N 24%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 20 2 25) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  assert (Hk0 : (0 < length a64_h_jmpf_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_jmpf_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_jmpf_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_jmpf_ubfx.
    change (a64_halted s = false). exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_jmpf_and.
    change (a64_halted s1 = false). exact Hhalt1. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_jmpf_program rest).
  { unfold s1. rewrite a64_exec_h_jmpf_ubfx. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_jmpf_program rest).
  { unfold s2. rewrite a64_exec_h_jmpf_and. exact Hmem1. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_jmpf_program rest
      0%nat s (a64_ubfx false 2 6 0%N 24%N)
      Hk0 eq_refl a64_decode_h_jmpf_ubfx
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_jmpf_ubfx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hreg2_s1 : a64_reg s1 2 =
    a64_ubfx_val false (a64_reg s 6) 0%N 24%N).
  { unfold s1. rewrite a64_exec_h_jmpf_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg25_s1 : a64_reg s1 25 = a64_reg s 25).
  { unfold s1. rewrite a64_exec_h_jmpf_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_jmpf_program rest
      1%nat s1 (a64_logic_reg false a64_op_and 20 2 25)
      Hk1 eq_refl a64_decode_h_jmpf_and
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate_and : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L (N.to_nat (a64_h_jmpf_value s)))
    (a64_exec (a64_logic_reg false a64_op_and 20 2 25) s1)).
  { rewrite a64_exec_h_jmpf_and.
    rewrite Hreg2_s1, Hreg25_s1.
    change (A64GuestStateOk bound tn
      (a64_guest_lp_set_pc L (N.to_nat (a64_h_jmpf_value s)))
      (a64_set_reg s1 20 (a64_h_jmpf_value s))).
    apply (a64_guest_state_ok_set_guest_pc_value bound tn L s1
      (N.to_nat (a64_h_jmpf_value s)) (a64_h_jmpf_value s) Hstate1).
    symmetry. apply N2Nat.id. }
  assert (Hstate2 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L (N.to_nat (a64_h_jmpf_value s))) s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate_and. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_jmpf_program rest
      2%nat s2 (a64_b 1%N)
      Hk2 eq_refl a64_decode_h_jmp_branch
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3, a64_exec.
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target_h_jmpf.
    reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L (N.to_nat (a64_h_jmpf_value s))) s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { unfold s3, s2, s1. exact Hhalt. }
  { unfold s3, s2, s1. reflexivity. }
Qed.


Definition a64_h_cmps_lt (s : A64State) : bool :=
  negb (Bool.eqb (a64_nf s) (a64_vf s)).

Definition a64_h_cmps_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_adds_reg false true 31 13 14;
   a64_cset false 3 0%N;
   a64_shift_imm false a64_shift_lsl 3 3 1%N;
   a64_cset false 4 11%N;
   a64_logic_reg false a64_op_orr 22 3 4;
   a64_b 1%N].

Lemma a64_decode_h_cmps_cset_lt :
  a64_decode_word (a64_word (a64_cset false 4 11%N)) =
  Some (a64_cset false 4 11%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_cmps_cset_lt :
  forall s,
    a64_exec (a64_cset false 4 11%N) s =
    a64_set_reg s 4
      (N.of_nat
        (if negb (Bool.eqb (a64_nf s) (a64_vf s))
         then 1%nat else 0%nat)).
Proof.
  intro s.
  unfold a64_cset. unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat Nat.eqb].
  destruct (a64_nf s), (a64_vf s); reflexivity.
Qed.

Lemma a64_orr_h_cmps_value :
  forall (zf nf vf : bool),
    a64_logic_eval a64_op_orr
      (N.land (N.of_nat (if zf then 2%nat else 0%nat)) a64_mask32)
      (N.land
        (N.of_nat
          (if negb (Bool.eqb nf vf) then 1%nat else 0%nat))
        a64_mask32) =
    N.of_nat (pack_k zf (negb (Bool.eqb nf vf))).
Proof.
  intros zf nf vf.
  destruct zf, nf, vf; vm_compute; reflexivity.
Qed.

Lemma a64_run_h_cmps_program :
  forall bound tn L s rest a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_cmps_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    a64_pc (a64_run 8%nat s) = 32%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_k L
        (pack_k (a64_zf (a64_run 3%nat s))
                (a64_h_cmps_lt (a64_run 3%nat s))))
      (a64_run 8%nat s) /\
    a64_halted (a64_run 8%nat s) = false /\
    a64_out (a64_run 8%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b Hstate Hpc Hmem Hhalt Hidx10 Hidx12 Ha Hb.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_adds_reg false true 31 13 14) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_cset false 3 0%N) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsl 3 3 1%N) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_cset false 4 11%N) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 22 3 4) s6) 28%N).
  set (s8 := a64_set_pc s7 32%N).
  assert (Hk0 : (0 < length a64_h_cmps_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_cmps_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_cmps_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_cmps_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_cmps_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_cmps_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_cmps_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_cmps_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    change (a64_halted s = false). exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    change (a64_halted s1 = false). exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_cmp_cmp.
    change (a64_halted s2 = false). exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq.
    change (a64_halted s3 = false). exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_cmp_lsl.
    change (a64_halted s4 = false). exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_cmps_cset_lt.
    change (a64_halted s5 = false). exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_cmp_orr.
    change (a64_halted s6 = false). exact Hhalt6. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_cmps_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_cmps_program rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_cmps_program rest).
  { unfold s3. rewrite a64_exec_h_cmp_cmp. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_cmps_program rest).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_cmps_program rest).
  { unfold s5. rewrite a64_exec_h_cmp_lsl. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_cmps_program rest).
  { unfold s6. rewrite a64_exec_h_cmps_cset_lt. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_cmps_program rest).
  { unfold s7. rewrite a64_exec_h_cmp_orr. exact Hmem6. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmps_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmps_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmps_program rest
      2%nat s2 (a64_adds_reg false true 31 13 14)
      Hk2 eq_refl a64_decode_h_cmp_cmp
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmps_program rest
      3%nat s3 (a64_cset false 3 0%N)
      Hk3 eq_refl a64_decode_h_cmp_cset_eq
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmps_program rest
      4%nat s4 (a64_shift_imm false a64_shift_lsl 3 3 1%N)
      Hk4 eq_refl a64_decode_h_cmp_lsl
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmps_program rest
      5%nat s5 (a64_cset false 4 11%N)
      Hk5 eq_refl a64_decode_h_cmps_cset_lt
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_cmps_program rest
      6%nat s6 (a64_logic_reg false a64_op_orr 22 3 4)
      Hk6 eq_refl a64_decode_h_cmp_orr
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_control a64_h_cmps_program rest
      7%nat s7 (a64_b 1%N)
      Hk7 eq_refl a64_decode_h_jmp_branch
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw. unfold s8, a64_exec.
    rewrite Hpc7.
    assert (Hpc7f : N.of_nat (4 * 7)%nat = 28%N) by reflexivity.
    rewrite Hpc7f, a64_rel_target_h_cmp.
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_cmp_cmp.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_cmp_lsl.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_cmps_cset_lt.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hreg3_s4 : a64_reg s4 3 =
    N.of_nat (if a64_zf s3 then 1%nat else 0%nat)).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hzf_s4 : a64_zf s4 = a64_zf s3).
  { unfold s4. rewrite a64_exec_h_cmp_cset_eq.
    cbn [a64_zf a64_set_pc a64_set_reg]. reflexivity. }
  assert (Hreg3_s5 : a64_reg s5 3 =
    N.of_nat (if a64_zf s3 then 2%nat else 0%nat)).
  { unfold s5. rewrite a64_exec_h_cmp_lsl.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg3_s4. apply a64_shift_lsl_one_bool. }
  assert (Hnf_s5 : a64_nf s5 = a64_nf s3).
  { unfold s5, s4.
    rewrite a64_exec_h_cmp_lsl, a64_exec_h_cmp_cset_eq.
    cbn [a64_nf a64_set_pc a64_set_reg]. reflexivity. }
  assert (Hvf_s5 : a64_vf s5 = a64_vf s3).
  { unfold s5, s4.
    rewrite a64_exec_h_cmp_lsl, a64_exec_h_cmp_cset_eq.
    cbn [a64_vf a64_set_pc a64_set_reg]. reflexivity. }
  assert (Hreg4_s6 : a64_reg s6 4 =
    N.of_nat
      (if negb (Bool.eqb (a64_nf s3) (a64_vf s3))
       then 1%nat else 0%nat)).
  { unfold s6. rewrite a64_exec_h_cmps_cset_lt.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hnf_s5, Hvf_s5. reflexivity. }
  assert (Hreg3_s6 : a64_reg s6 3 =
    N.of_nat (if a64_zf s3 then 2%nat else 0%nat)).
  { unfold s6. rewrite a64_exec_h_cmps_cset_lt.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s5. }
  assert (Hstate_orr : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L
      (pack_k (a64_zf s3)
              (negb (Bool.eqb (a64_nf s3) (a64_vf s3)))))
    (a64_exec (a64_logic_reg false a64_op_orr 22 3 4) s6)).
  { rewrite a64_exec_h_cmp_orr.
    rewrite Hreg3_s6, Hreg4_s6.
    rewrite (a64_orr_h_cmps_value (a64_zf s3) (a64_nf s3) (a64_vf s3)).
    apply a64_guest_state_ok_set_flag_reg. exact Hstate6. }
  assert (Hstate7 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L
      (pack_k (a64_zf s3)
              (negb (Bool.eqb (a64_nf s3) (a64_vf s3))))) s7).
  { unfold s7. apply a64_guest_state_ok_set_pc. exact Hstate_orr. }
  assert (Hstate8 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k L
      (pack_k (a64_zf s3)
              (negb (Bool.eqb (a64_nf s3) (a64_vf s3))))) s8).
  { unfold s8. apply a64_guest_state_ok_set_pc. exact Hstate7. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  assert (Hrun8 : a64_run 8%nat s = s8).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))) = s8).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8.
    reflexivity. }
  rewrite Hrun8.
  split.
  { unfold s8. reflexivity. }
  split.
  { rewrite Hrun3. unfold a64_h_cmps_lt.
    exact Hstate8. }
  split.
  { unfold s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma N_testbit_high_of_lt_pow2 :
  forall a k m,
    (a < 2 ^ k)%N ->
    (k <= m)%N ->
    N.testbit a m = false.
Proof.
  intros a k m Ha Hkm.
  assert (Hdiv : N.shiftr a k = 0%N).
  { rewrite N.shiftr_div_pow2. apply N.div_small. exact Ha. }
  assert (Hm : (m = (m - k) + k)%N).
  { symmetry. apply N.sub_add. exact Hkm. }
  rewrite Hm.
  rewrite <- (N.shiftr_spec' a k (m - k)).
  rewrite Hdiv.
  apply N.bits_0.
Qed.

Lemma N_land_shiftl_low_zero :
  forall a k c,
    (c < 2 ^ k)%N ->
    N.land (N.shiftl a k) c = 0%N.
Proof.
  intros a k c Hc.
  apply N.bits_inj.
  intro m.
  change (N.testbit (N.land (N.shiftl a k) c) m = N.testbit 0%N m).
  rewrite (N.bits_0 m).
  rewrite N.land_spec.
  destruct (N.lt_ge_cases m k) as [Hlt | Hge].
  - rewrite (N.shiftl_spec_low a k m Hlt).
    rewrite andb_false_l.
    reflexivity.
  - rewrite (N_testbit_high_of_lt_pow2 c k m Hc Hge).
    rewrite andb_false_r.
    reflexivity.
Qed.

Lemma N_land_mask32_lt_two32 :
  forall v, (N.land v a64_mask32 < 2 ^ 32)%N.
Proof.
  intro v.
  eapply N.le_lt_trans.
  - apply N.land_le_r.
  - vm_compute. reflexivity.
Qed.

Lemma N_shiftl16_lt_two64_of_lt_two32 :
  forall w,
    (w < 2 ^ 32)%N ->
    (N.shiftl w 16 < 2 ^ 64)%N.
Proof.
  intros w Hw.
  rewrite N.shiftl_mul_pow2.
  assert (Hpow : (2 ^ 48 = 2 ^ 32 * 2 ^ 16)%N).
  { change (2 ^ (32 + 16) = 2 ^ 32 * 2 ^ 16)%N.
    rewrite N.pow_add_r. reflexivity. }
  assert (Hpos : (0 < 2 ^ 16)%N) by (vm_compute; reflexivity).
  assert (H48 : (w * 2 ^ 16 < 2 ^ 48)%N).
  { rewrite Hpow.
    exact (proj1 (N.mul_lt_mono_pos_r (2 ^ 16) w (2 ^ 32) Hpos) Hw). }
  eapply N.lt_trans.
  - exact H48.
  - vm_compute. reflexivity.
Qed.

Lemma N_land_shiftl_high_zero :
  forall w,
    (w < 2 ^ 32)%N ->
    N.land 0x7FF8000000000000%N (N.shiftl w 16) = 0%N.
Proof.
  intros w Hw.
  apply N.bits_inj.
  intro m.
  change (N.testbit
    (N.land 0x7FF8000000000000%N (N.shiftl w 16)) m =
    N.testbit 0%N m).
  rewrite (N.bits_0 m).
  rewrite N.land_spec.
  destruct (N.lt_ge_cases m 48%N) as [Hlt | Hge].
  - assert (HA : 0x7FF8000000000000%N = N.shiftl 0x7FF8%N 48%N).
    { vm_compute. reflexivity. }
    rewrite HA.
    rewrite (N.shiftl_spec_low 0x7FF8%N 48%N m Hlt).
    rewrite andb_false_l.
    reflexivity.
  - assert (H16_48 : (16 <= 48)%N).
    { apply N.leb_le. vm_compute. reflexivity. }
    assert (H16ge : (16 <= m)%N).
    { eapply N.le_trans; [exact H16_48 | exact Hge]. }
    assert (Hm16 : (32 <= m - 16)%N).
    { apply N.le_add_le_sub_r. change (48 <= m)%N. exact Hge. }
    assert (Hbit : N.testbit (N.shiftl w 16) m = false).
    { rewrite (N.shiftl_spec_high' w 16 m H16ge).
      apply (N_testbit_high_of_lt_pow2 w 32 (m - 16) Hw Hm16). }
    rewrite Hbit.
    rewrite andb_false_r.
    reflexivity.
Qed.

Lemma N_lor_add_three_disjoint :
  forall a b c,
    N.land a b = 0%N ->
    N.land a c = 0%N ->
    N.land b c = 0%N ->
    N.lor (N.lor a b) c = (a + b + c)%N.
Proof.
  intros a b c Hab Hac Hbc.
  assert (Hab_lor : (a + b = N.lor a b)%N).
  { rewrite (N.add_nocarry_lxor a b Hab).
    rewrite (N.lxor_lor a b Hab).
    reflexivity. }
  assert (Habc_land : (N.land (N.lor a b) c = 0)%N).
  { rewrite N.land_lor_distr_l.
    rewrite Hac, Hbc, N.lor_0_l.
    reflexivity. }
  assert (Habc_lor : ((N.lor a b) + c = N.lor (N.lor a b) c)%N).
  { rewrite (N.add_nocarry_lxor (N.lor a b) c Habc_land).
    rewrite (N.lxor_lor (N.lor a b) c Habc_land).
    reflexivity. }
  rewrite <- Habc_lor, <- Hab_lor.
  reflexivity.
Qed.

Lemma a64_logic_shift_val_true_orr_lsl16 :
  forall C b,
    (C < 2 ^ 64)%N ->
    (b < 2 ^ 64)%N ->
    (N.shiftl b 16 < 2 ^ 64)%N ->
    a64_logic_shift_val true a64_op_orr false C b
      a64_shift_lsl 16%N =
    N.lor C (N.shiftl b 16).
Proof.
  intros C b HC Hb Hsh.
  assert (Hwm : a64_width_mask true = a64_mask64) by reflexivity.
  assert (Hamt : a64_shift_amount true 16%N = 16%N)
    by (vm_compute; reflexivity).
  unfold a64_logic_shift_val, a64_logic_eval, a64_shift_val.
  cbn zeta.
  rewrite Hwm, Hamt.
  rewrite (a64_N_land_mask64_small C HC).
  rewrite (a64_N_land_mask64_small b Hb).
  repeat rewrite (a64_N_land_mask64_small (N.shiftl b 16) Hsh).
  reflexivity.
Qed.

Lemma a64_h_st_word :
  forall v,
    a64_logic_shift_val true a64_op_orr false
      (a64_insert_imm16
        (a64_shift_imm16 0x7FF8%N 3%nat a64_mask64)
        0xF87F%N 0%nat a64_mask64)
      (N.land v a64_mask32) a64_shift_lsl 16%N =
    nan_mkwordN v 10.
Proof.
  intro v.
  set (w := N.land v a64_mask32).
  assert (Hw : (w < 2 ^ 32)%N).
  { unfold w. apply N_land_mask32_lt_two32. }
  assert (Hw64 : (w < 2 ^ 64)%N).
  { eapply N.lt_trans; [exact Hw | vm_compute; reflexivity]. }
  assert (Hsh64 : (N.shiftl w 16 < 2 ^ 64)%N).
  { apply N_shiftl16_lt_two64_of_lt_two32. exact Hw. }
  assert (HC64 : (0x7FF800000000F87F%N < 2 ^ 64)%N)
    by (vm_compute; reflexivity).
  assert (HCeq :
    a64_insert_imm16
      (a64_shift_imm16 0x7FF8%N 3%nat a64_mask64)
      0xF87F%N 0%nat a64_mask64 =
    0x7FF800000000F87F%N)
    by (vm_compute; reflexivity).
  rewrite HCeq.
  rewrite (a64_logic_shift_val_true_orr_lsl16
    0x7FF800000000F87F%N w HC64 Hw64 Hsh64).
  unfold nan_mkwordN.
  assert (Hhead : nan_head ((10 / 4) mod 4) = 0x7FF8%N)
    by (vm_compute; reflexivity).
  assert (Hfar : swap16 (nan_head (10 mod 4)) = 0xF87F%N)
    by (vm_compute; reflexivity).
  rewrite Hhead, Hfar.
  assert (HshA : N.shiftl 0x7FF8%N 48%N = 0x7FF8000000000000%N)
    by (vm_compute; reflexivity).
  rewrite HshA.
  change (N.lor 0x7FF800000000F87F%N (N.shiftl w 16) =
    (0x7FF8000000000000%N + N.shiftl w 16 + 0xF87F%N)%N).
  assert (HCeq2 :
    0x7FF800000000F87F%N =
    N.lor 0x7FF8000000000000%N 0xF87F%N)
    by (vm_compute; reflexivity).
  rewrite HCeq2.
  rewrite <- (N.lor_assoc 0x7FF8000000000000%N 0xF87F%N
    (N.shiftl w 16)).
  rewrite (N.lor_comm 0xF87F%N (N.shiftl w 16)).
  rewrite (N.lor_assoc 0x7FF8000000000000%N (N.shiftl w 16) 0xF87F%N).
  apply N_lor_add_three_disjoint.
  - apply N_land_shiftl_high_zero. exact Hw.
  - vm_compute. reflexivity.
  - apply N_land_shiftl_low_zero. vm_compute. reflexivity.
Qed.

Definition a64_guest_lp_set_mem
    (tn : nat) (L : LPState) (a : nat) (v : N) : LPState :=
  {| lp_pc := lp_pc L;
     lp_reg := lp_reg L;
     lp_mem := mem_setN tn (lp_mem L) a v;
     lp_k := lp_k L;
     lp_halted := lp_halted L;
     lp_out := lp_out L |}.

Lemma a64_guest_regs_ok_str_x_idx :
  forall s regs rt rm a,
    A64GuestRegsOk s regs ->
    a64_reg s 19 = a64_guest_mem_base ->
    a64_reg s rm = N.of_nat a ->
    (a < 4366)%nat ->
    (rt < 31)%nat ->
    A64GuestRegsOk (a64_exec (a64_str_x_idx rt 19 rm) s) regs.
Proof.
  intros s regs rt rm a Hregs Hbase Hidx Ha Hrt.
  destruct Hregs as (H21 & Hlen & Hmem).
  split.
  - rewrite a64_guest_str_x_idx_reg. exact H21.
  - split.
    + exact Hlen.
    + intros r Hr.
      rewrite (a64_guest_str_x_idx_other s rt rm (N.of_nat a)
        (a64_guest_reg_addr r) Hbase Hidx Hrt).
      * apply Hmem. exact Hr.
      * intro Heq.
        exact (a64_guest_reg_cell_disjoint r a Hr Ha Heq).
Qed.

Lemma a64_guest_mem_ok_str_x_idx_setN :
  forall bound tn L s rt rm a val,
    (bound <= 4366)%nat ->
    MemP_wfN tn (lp_mem L) ->
    (bound <= image_len_of tn)%nat ->
    A64GuestMemOk bound (fun x => mem_getN tn (lp_mem L) x) s ->
    a64_reg s 19 = a64_guest_mem_base ->
    a64_reg s rm = N.of_nat a ->
    (a < bound)%nat ->
    (rt < 31)%nat ->
    N.land (a64_reg s rt) a64_mask64 = val ->
    A64GuestMemOk bound
      (fun x => mem_getN tn (mem_setN tn (lp_mem L) a val) x)
      (a64_exec (a64_str_x_idx rt 19 rm) s).
Proof.
  intros bound tn L s rt rm a val Hb Hwf Himg Hok
    Hbase Hidx Ha Hrt Hval x Hx.
  rewrite (a64_guest_mem_ok_str_x_idx bound
    (fun x0 => mem_getN tn (lp_mem L) x0) s rt rm a
    Hb Hok Hbase Hidx Ha Hrt x Hx).
  destruct (Nat.eqb x a) eqn:E.
  - apply Nat.eqb_eq in E. subst x.
    rewrite Hval.
    symmetry.
    apply mem_getN_mem_setN_eq.
    + exact Hwf.
    + eapply Nat.lt_le_trans; [exact Ha | exact Himg].
  - symmetry.
    apply mem_getN_mem_setN_neq_all.
    + exact Hwf.
    + eapply Nat.lt_le_trans; [exact Ha | exact Himg].
    + intro Heq.
      rewrite Heq, Nat.eqb_refl in E.
      discriminate.
Qed.

Lemma a64_guest_state_ok_str_x_idx_setN :
  forall bound tn L s rt rm a val,
    (bound <= 4366)%nat ->
    MemP_wfN tn (lp_mem L) ->
    (bound <= image_len_of tn)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_reg s rm = N.of_nat a ->
    (a < bound)%nat ->
    (rt < 31)%nat ->
    N.land (a64_reg s rt) a64_mask64 = val ->
    A64GuestStateOk bound tn
      (a64_guest_lp_set_mem tn L a val)
      (a64_exec (a64_str_x_idx rt 19 rm) s).
Proof.
  intros bound tn L s rt rm a val Hb Hwf Himg Hstate
    Hidx Ha Hrt Hval.
  destruct Hstate as (H19 & H20 & H22 & Hregs & Hmem).
  unfold A64GuestStateOk, a64_guest_lp_set_mem.
  split.
  - rewrite a64_guest_str_x_idx_reg. exact H19.
  - split.
    + rewrite a64_guest_str_x_idx_reg. exact H20.
    + split.
      * rewrite a64_guest_str_x_idx_reg. exact H22.
      * split.
        -- apply (a64_guest_regs_ok_str_x_idx s (lp_reg L) rt rm a
              Hregs H19 Hidx).
           { eapply Nat.lt_le_trans; [exact Ha | exact Hb]. }
           exact Hrt.
        -- apply (a64_guest_mem_ok_str_x_idx_setN
              bound tn L s rt rm a val Hb Hwf Himg Hmem
              H19 Hidx Ha Hrt Hval).
Qed.

Definition a64_h_st_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_add_reg false false 13 13 11;
   a64_logic_reg false a64_op_and 13 13 23;
   a64_ldr_w_idx 2 21 9;
   a64_movz_x 1 0x7FF8%N 3%nat;
   a64_movk_x 1 0xF87F%N 0%nat;
   a64_logic_shift true a64_op_orr false 1 1 2 a64_shift_lsl 16%N;
   a64_str_x_idx 1 19 13;
   a64_b 1%N].

Lemma a64_decode_h_st_ldr2 :
  a64_decode_word (a64_word (a64_ldr_w_idx 2 21 9)) =
  Some (a64_ldr_w_idx 2 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_st_movz :
  a64_decode_word (a64_word (a64_movz_x 1 0x7FF8%N 3%nat)) =
  Some (a64_movz_x 1 0x7FF8%N 3%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_st_movk :
  a64_decode_word (a64_word (a64_movk_x 1 0xF87F%N 0%nat)) =
  Some (a64_movk_x 1 0xF87F%N 0%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_st_orr :
  a64_decode_word
    (a64_word (a64_logic_shift true a64_op_orr false 1 1 2
      a64_shift_lsl 16%N)) =
  Some (a64_logic_shift true a64_op_orr false 1 1 2
    a64_shift_lsl 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_st_str :
  a64_decode_word (a64_word (a64_str_x_idx 1 19 13)) =
  Some (a64_str_x_idx 1 19 13).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_st :
  a64_rel_target 32%N 1%N = 36%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_st_ldr2 :
  forall s,
    a64_exec (a64_ldr_w_idx 2 21 9) s =
    a64_set_reg s 2
      (N.land
        (a64_mem s (a64_idx_addr false (a64_reg s 21) (a64_reg s 9)))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_st_movz :
  forall s,
    a64_exec (a64_movz_x 1 0x7FF8%N 3%nat) s =
    a64_set_reg s 1
      (a64_shift_imm16 0x7FF8%N 3%nat a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_st_movk :
  forall s,
    a64_exec (a64_movk_x 1 0xF87F%N 0%nat) s =
    a64_set_reg s 1
      (a64_insert_imm16 (a64_reg s 1) 0xF87F%N 0%nat a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_st_orr :
  forall s,
    a64_exec
      (a64_logic_shift true a64_op_orr false 1 1 2
        a64_shift_lsl 16%N) s =
    a64_set_reg s 1
      (a64_logic_shift_val true a64_op_orr false
        (a64_reg s 1) (a64_reg s 2) a64_shift_lsl 16%N).
Proof.
  intros. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_st_str :
  forall s,
    a64_exec (a64_str_x_idx 1 19 13) s =
    a64_set_mem s
      (a64_idx_addr true (a64_reg s 19) (a64_reg s 13))
      (N.land (a64_reg s 1) a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_run_h_st_program :
  forall bound tn L s rest a d,
    (bound <= 4366)%nat ->
    (bound <= image_len_of tn)%nat ->
    MemP_wfN tn (lp_mem L) ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_st_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat d ->
    (a < 16)%nat ->
    (d < 16)%nat ->
    (N.to_nat (a64_h_ld_index s L a) < bound)%nat ->
    a64_pc (a64_run 9%nat s) = 36%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_mem tn L
        (N.to_nat (a64_h_ld_index s L a))
        (nan_mkwordN (lget_regN (lp_reg L) d) 10))
      (a64_run 9%nat s) /\
    a64_halted (a64_run 9%nat s) = false /\
    a64_out (a64_run 9%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a d Hb Himg Hwf Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hd Hbound.
  set (idx := a64_h_ld_index s L a).
  set (idx_nat := N.to_nat idx).
  set (val := nan_mkwordN (lget_regN (lp_reg L) d) 10).
  assert (Hidx_bound : (idx_nat < bound)%nat).
  { unfold idx_nat, idx. exact Hbound. }
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_add_reg false false 13 13 11) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 13 13 23) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 2 21 9) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_movz_x 1 0x7FF8%N 3%nat) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_movk_x 1 0xF87F%N 0%nat) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec
      (a64_logic_shift true a64_op_orr false 1 1 2
        a64_shift_lsl 16%N) s6) 28%N).
  set (s8 := a64_set_pc
    (a64_exec (a64_str_x_idx 1 19 13) s7) 32%N).
  set (s9 := a64_set_pc s8 36%N).
  assert (Hk0 : (0 < length a64_h_st_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_st_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_st_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_st_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_st_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_st_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_st_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_st_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_st_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s8 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_ld_add. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_ld_and. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_st_ldr2. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_st_movz. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_st_movk. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_st_orr. exact Hhalt6. }
  assert (Hhalt8 : a64_halted s8 = false).
  { unfold s8. rewrite a64_exec_h_st_str. exact Hhalt7. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_st_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_st_program rest).
  { unfold s2. rewrite a64_exec_h_ld_add. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_st_program rest).
  { unfold s3. rewrite a64_exec_h_ld_and. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_st_program rest).
  { unfold s4. rewrite a64_exec_h_st_ldr2. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_st_program rest).
  { unfold s5. rewrite a64_exec_h_st_movz. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_st_program rest).
  { unfold s6. rewrite a64_exec_h_st_movk. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_st_program rest).
  { unfold s7. rewrite a64_exec_h_st_orr. exact Hmem6. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_st_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_st_program rest
      1%nat s1 (a64_add_reg false false 13 13 11)
      Hk1 eq_refl a64_decode_h_ld_add
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_st_program rest
      2%nat s2 (a64_logic_reg false a64_op_and 13 13 23)
      Hk2 eq_refl a64_decode_h_ld_and
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_st_program rest
      3%nat s3 (a64_ldr_w_idx 2 21 9)
      Hk3 eq_refl a64_decode_h_st_ldr2
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_st_program rest
      4%nat s4 (a64_movz_x 1 0x7FF8%N 3%nat)
      Hk4 eq_refl a64_decode_h_st_movz
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_st_program rest
      5%nat s5 (a64_movk_x 1 0xF87F%N 0%nat)
      Hk5 eq_refl a64_decode_h_st_movk
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_st_program rest
      6%nat s6 (a64_logic_shift true a64_op_orr false 1 1 2
        a64_shift_lsl 16%N)
      Hk6 eq_refl a64_decode_h_st_orr
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_noncontrol a64_h_st_program rest
      7%nat s7 (a64_str_x_idx 1 19 13)
      Hk7 eq_refl a64_decode_h_st_str
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw. unfold s8. rewrite Hpc7.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_ld_add.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_ld_and.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_st_ldr2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_st_movz.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_st_movk.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. rewrite a64_exec_h_st_orr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate6. }
  assert (Hreg13_s1 : a64_reg s1 13 =
    N.land (nth a (lp_reg L) 0%N) a64_mask32).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hreg11_s1 : a64_reg s1 11 = a64_reg s 11).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg23_s1 : a64_reg s1 23 = a64_reg s 23).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg23_s2 : a64_reg s2 23 = a64_reg s 23).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg23_s1. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat d).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat d).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat d).
  { unfold s3. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s2. }
  assert (Hreg13_s2 : a64_reg s2 13 =
    a64_add_or_sub_reg false false
      (N.land (N.land (nth a (lp_reg L) 0%N) a64_mask32) a64_mask32)
      (N.land (a64_reg s 11) a64_mask32)).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1, Hreg11_s1. reflexivity. }
  assert (Hreg13_s3 : a64_reg s3 13 = idx).
  { unfold s3. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s2, Hreg23_s2.
    unfold idx, a64_h_ld_index. cbn zeta.
    reflexivity. }
  assert (Hreg2_s4 : a64_reg s4 2 =
    N.land (nth d (lp_reg L) 0%N) a64_mask32).
  { unfold s4.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s3 2 9 d Hstate3 Hreg9_s3 Hd). }
  assert (Hreg13_s4 : a64_reg s4 13 = idx).
  { unfold s4. rewrite a64_exec_h_st_ldr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s3. }
  assert (Hreg2_s5 : a64_reg s5 2 =
    N.land (nth d (lp_reg L) 0%N) a64_mask32).
  { unfold s5. rewrite a64_exec_h_st_movz.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s4. }
  assert (Hreg13_s5 : a64_reg s5 13 = idx).
  { unfold s5. rewrite a64_exec_h_st_movz.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s4. }
  assert (Hreg2_s6 : a64_reg s6 2 =
    N.land (nth d (lp_reg L) 0%N) a64_mask32).
  { unfold s6. rewrite a64_exec_h_st_movk.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s5. }
  assert (Hreg13_s6 : a64_reg s6 13 = idx).
  { unfold s6. rewrite a64_exec_h_st_movk.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s5. }
  assert (Hreg2_s7 : a64_reg s7 2 =
    N.land (nth d (lp_reg L) 0%N) a64_mask32).
  { unfold s7. rewrite a64_exec_h_st_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s6. }
  assert (Hreg13_s7 : a64_reg s7 13 = idx).
  { unfold s7. rewrite a64_exec_h_st_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s6. }
  assert (Hreg13_s7nat : a64_reg s7 13 = N.of_nat idx_nat).
  { unfold idx_nat. rewrite N2Nat.id. exact Hreg13_s7. }
  assert (Hreg1_s5 : a64_reg s5 1 =
    a64_shift_imm16 0x7FF8%N 3%nat a64_mask64).
  { unfold s5. rewrite a64_exec_h_st_movz.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg1_s6 : a64_reg s6 1 =
    a64_insert_imm16
      (a64_shift_imm16 0x7FF8%N 3%nat a64_mask64)
      0xF87F%N 0%nat a64_mask64).
  { unfold s6. rewrite a64_exec_h_st_movk.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s5. reflexivity. }
  assert (Hreg1_s7 : a64_reg s7 1 =
    nan_mkwordN (nth d (lp_reg L) 0%N) 10).
  { unfold s7. rewrite a64_exec_h_st_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s6, Hreg2_s6.
    apply a64_h_st_word. }
  assert (Hvalword : N.land (a64_reg s7 1) a64_mask64 = val).
  { rewrite Hreg1_s7.
    rewrite a64_N_land_mask64_small by apply nan_mkwordN_lt_two64.
    unfold val, lget_regN.
    reflexivity. }
  assert (Hbase19_s7 : a64_reg s7 19 = a64_guest_mem_base).
  { assert (Htmp := Hstate7).
    destruct Htmp as (H19 & _). exact H19. }
  assert (Hstate_str : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L idx_nat val)
    (a64_exec (a64_str_x_idx 1 19 13) s7)).
  { apply (a64_guest_state_ok_str_x_idx_setN
      bound tn L s7 1 13 idx_nat val
      Hb Hwf Himg Hstate7 Hreg13_s7nat Hidx_bound ltac:(lia) Hvalword). }
  assert (Hstate8 : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L idx_nat val) s8).
  { unfold s8. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s8) (N.of_nat 32%nat) =
    a64_fetch32 (a64_mem s7) (N.of_nat 32%nat)).
  { unfold s8.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_x_idx 1 19 13) s7))
      (N.of_nat 32%nat) =
      a64_fetch32 (a64_mem s7) (N.of_nat 32%nat)).
    apply (a64_guest_str_x_idx_fetch32_of_nat s7 1 13 idx_nat 32).
    - lia.
    - eapply Nat.lt_le_trans; [exact Hidx_bound | exact Hb].
    - exact Hbase19_s7.
    - exact Hreg13_s7nat.
    - lia. }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s8) (N.of_nat (4 * 8)%nat) =
    a64_fetch32 (a64_mem s7) (N.of_nat (4 * 8)%nat)).
  { change (a64_fetch32 (a64_mem s8) (N.of_nat 32%nat) =
            a64_fetch32 (a64_mem s7) (N.of_nat 32%nat)).
    exact Hfetch32eq. }
  assert (Hfetch9 : a64_fetch_instr s8 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s8) (N.of_nat (4 * 8)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem7.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk8.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep9 : a64_step s8 = s9).
  { rewrite (a64_step_of_fetch s8 (a64_b 1%N) Hhalt8 Hfetch9).
    cbn [a64_is_control a64_exec].
    rewrite Hpc8.
    assert (Hpc8f : N.of_nat (4 * 8)%nat = 32%N) by reflexivity.
    rewrite Hpc8f, a64_rel_target_h_st.
    unfold s9.
    reflexivity. }
  assert (Hstate9 : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L idx_nat val) s9).
  { unfold s9. apply a64_guest_state_ok_set_pc. exact Hstate8. }
  assert (Hrun9 : a64_run 9%nat s = s9).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (s))))))))) = s9).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8, Hstep9.
    reflexivity. }
  unfold idx_nat, idx, val in *.
  rewrite Hrun9.
  split.
  { unfold s9. reflexivity. }
  split.
  { exact Hstate9. }
  split.
  { unfold s9, s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s9, s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_guest_lp_set_pc_overwrite :
  forall L p1 p2,
    a64_guest_lp_set_pc (a64_guest_lp_set_pc L p1) p2 =
    a64_guest_lp_set_pc L p2.
Proof. intros. reflexivity. Qed.

Lemma a64_guest_state_ok_set_guest_pc_value_pc :
  forall bound tn L s p v pc,
    A64GuestStateOk bound tn L s ->
    v = N.of_nat p ->
    A64GuestStateOk bound tn (a64_guest_lp_set_pc L p)
      (a64_set_pc (a64_set_reg s 20 v) pc).
Proof.
  intros bound tn L s p v pc Hstate Hv.
  apply a64_guest_state_ok_set_pc.
  apply (a64_guest_state_ok_set_guest_pc_value bound tn L s p v
    Hstate Hv).
Qed.

Lemma a64_offset_guest_reg15 :
  a64_offset_addr a64_guest_reg_base 15%N =
  a64_guest_reg_addr 15%nat.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_guest_reg15_not_uart :
  N.eqb (a64_guest_reg_addr 15%nat) 0x09000000%N = false.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_str_w_guest15 :
  forall s,
    a64_reg s 21 = a64_guest_reg_base ->
    a64_exec (a64_str_w 20 21 15%N) s =
    a64_set_mem s (a64_guest_reg_addr 15%nat)
      (N.land (a64_reg s 20) a64_mask32).
Proof.
  intros s Hbase.
  unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  rewrite Hbase, a64_offset_guest_reg15.
  rewrite a64_guest_reg15_not_uart.
  cbn zeta.
  reflexivity.
Qed.

Lemma a64_exec_str_w_reg :
  forall s rt rn imm i,
    a64_reg (a64_exec (a64_str_w rt rn imm) s) i = a64_reg s i.
Proof.
  intros s rt rn imm i.
  unfold a64_exec. cbn zeta.
  destruct (Nat.eqb rt 31);
    destruct (N.eqb (a64_offset_addr (a64_reg s rn) imm) 0x09000000%N);
    reflexivity.
Qed.

Lemma a64_guest_str_w_guest15_other :
  forall s x,
    a64_reg s 21 = a64_guest_reg_base ->
    x <> a64_guest_reg_addr 15%nat ->
    a64_mem (a64_exec (a64_str_w 20 21 15%N) s) x =
    a64_mem s x.
Proof.
  intros s x Hbase Hx.
  rewrite a64_exec_str_w_guest15 by exact Hbase.
  apply a64_set_mem_other. exact Hx.
Qed.

Lemma a64_guest_str_w_guest15_mem :
  forall s,
    a64_reg s 21 = a64_guest_reg_base ->
    a64_mem (a64_exec (a64_str_w 20 21 15%N) s)
      (a64_guest_reg_addr 15%nat) =
    N.land (a64_reg s 20) a64_mask32.
Proof.
  intros s Hbase.
  rewrite a64_exec_str_w_guest15 by exact Hbase.
  apply a64_set_mem_same.
Qed.

Lemma a64_guest_regs_ok_str_w_guest15 :
  forall s regs,
    A64GuestRegsOk s regs ->
    a64_reg s 21 = a64_guest_reg_base ->
    A64GuestRegsOk (a64_exec (a64_str_w 20 21 15%N) s)
      (lset_word regs 15%nat (N.land (a64_reg s 20) a64_mask32)).
Proof.
  intros s regs Hrep Hbase.
  destruct Hrep as (H21 & Hlen & Hmem).
  split.
  - rewrite a64_exec_str_w_reg. exact H21.
  - split.
    + rewrite a64_lset_word_length. exact Hlen.
    + intros r Hr.
      destruct (Nat.eq_dec r 15%nat) as [-> | Hne].
      * rewrite (a64_guest_str_w_guest15_mem s Hbase).
        rewrite a64_lset_word_nth_eq.
        -- symmetry. apply N_land_mask32_idem.
        -- rewrite Hlen. exact Hr.
      * rewrite (a64_guest_str_w_guest15_other s
          (a64_guest_reg_addr r) Hbase).
        -- rewrite (Hmem r Hr).
           rewrite a64_lset_word_nth_neq.
           ++ reflexivity.
           ++ intro H. apply Hne. symmetry. exact H.
        -- intro Heq.
           exact (Hne (a64_guest_reg_addr_inj r 15%nat Heq)).
Qed.

Lemma a64_guest_state_ok_str_w_guest15 :
  forall bound tn L s,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L 15%nat (N.land (a64_reg s 20) a64_mask32))
      (a64_exec (a64_str_w 20 21 15%N) s).
Proof.
  intros bound tn L s Hb Hstate.
  destruct Hstate as (H19 & H20 & H22 & Hregs & Hmem).
  destruct Hregs as (H21 & Hlen & Htab).
  assert (Hregs' : A64GuestRegsOk (a64_exec (a64_str_w 20 21 15%N) s)
    (lset_word (lp_reg L) 15%nat (N.land (a64_reg s 20) a64_mask32))).
  { apply (a64_guest_regs_ok_str_w_guest15 s (lp_reg L)).
    - split; [exact H21 | split; [exact Hlen | exact Htab]].
    - exact H21. }
  unfold A64GuestStateOk, a64_guest_lp_set_reg.
  split.
  - rewrite a64_exec_str_w_reg. exact H19.
  - split.
    + rewrite a64_exec_str_w_reg. exact H20.
    + split.
      * rewrite a64_exec_str_w_reg. exact H22.
      * split.
        -- exact Hregs'.
        -- intros a Ha.
           assert (Ha4366 : (a < 4366)%nat).
           { eapply Nat.lt_le_trans; [exact Ha | exact Hb]. }
           assert (Hdisj :
             a64_guest_cell_addr (N.of_nat a) <> a64_guest_reg_addr 15%nat).
           { intro Heq. symmetry in Heq.
             exact (a64_guest_reg_cell_disjoint 15%nat a ltac:(lia)
               Ha4366 Heq). }
           rewrite (a64_guest_str_w_guest15_other s
             (a64_guest_cell_addr (N.of_nat a)) H21 Hdisj).
           apply Hmem. exact Ha.
Qed.

Lemma a64_exec_ldr_w_guest15_set_reg :
  forall bound tn L s,
    A64GuestStateOk bound tn L s ->
    a64_exec (a64_ldr_w 20 21 15%N) s =
    a64_set_reg s 20 (N.land (nth 15%nat (lp_reg L) 0%N) a64_mask32).
Proof.
  intros bound tn L s Hstate.
  destruct Hstate as (_ & _ & _ & Hregs & _).
  destruct Hregs as (H21 & Hlen & Htab).
  unfold a64_exec. cbn zeta.
  rewrite H21, a64_offset_guest_reg15.
  rewrite (Htab 15%nat ltac:(lia)).
  change (a64_set_reg s 20
    (N.land (N.land (nth 15%nat (lp_reg L) 0%N) a64_mask32) a64_mask32) =
    a64_set_reg s 20 (N.land (nth 15%nat (lp_reg L) 0%N) a64_mask32)).
  f_equal. apply N_land_mask32_idem.
Qed.

Lemma a64_exec_ldr_w_idx_guest_set_reg :
  forall bound tn L s a,
    A64GuestStateOk bound tn L s ->
    a64_reg s 10 = N.of_nat a ->
    (a < 16)%nat ->
    a64_exec (a64_ldr_w_idx 20 21 10) s =
    a64_set_reg s 20 (N.land (nth a (lp_reg L) 0%N) a64_mask32).
Proof.
  intros bound tn L s a Hstate Hidx10 Ha.
  destruct Hstate as (_ & _ & _ & Hregs & _).
  destruct Hregs as (H21 & Hlen & Htab).
  unfold a64_exec. cbn zeta.
  rewrite H21, Hidx10, a64_guest_reg_idx_addr by exact Ha.
  rewrite (Htab a Ha).
  change (a64_set_reg s 20
    (N.land (N.land (nth a (lp_reg L) 0%N) a64_mask32) a64_mask32) =
    a64_set_reg s 20 (N.land (nth a (lp_reg L) 0%N) a64_mask32)).
  f_equal. apply N_land_mask32_idem.
Qed.

Lemma a64_decode_h_ctrl_ldr15 :
  a64_decode_word (a64_word (a64_ldr_w 20 21 15%N)) =
  Some (a64_ldr_w 20 21 15%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ctrl_ldridx :
  a64_decode_word (a64_word (a64_ldr_w_idx 20 21 10)) =
  Some (a64_ldr_w_idx 20 21 10).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ctrl_and :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_and 20 20 25)) =
  Some (a64_logic_reg false a64_op_and 20 20 25).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_ctrl_and :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 20 20 25) s =
    a64_set_reg s 20
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 20) a64_mask32)
        (N.land (a64_reg s 25) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity.
Qed.

Lemma a64_rel_target_h_ret :
  a64_rel_target 8%N 1%N = 12%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_jmpr :
  a64_rel_target 8%N 1%N = 12%N.
Proof. vm_compute. reflexivity. Qed.

Definition a64_h_ret_value (s : A64State) (L : LPState) : N :=
  a64_logic_eval a64_op_and
    (N.land (nth 15%nat (lp_reg L) 0%N) a64_mask32)
    (N.land (a64_reg s 25) a64_mask32).

Definition a64_h_ret_program : list A64Instr :=
  [a64_ldr_w 20 21 15%N;
   a64_logic_reg false a64_op_and 20 20 25;
   a64_b 1%N].

Lemma a64_run_h_ret_program :
  forall bound tn L s rest,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_ret_program rest ->
    a64_halted s = false ->
    a64_pc (a64_run 3%nat s) = 12%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_pc L (N.to_nat (a64_h_ret_value s L)))
      (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_out (a64_run 3%nat s) = a64_out s.
Proof.
  intros bound tn L s rest Hstate Hpc Hmem Hhalt.
  set (loaded := N.land (nth 15%nat (lp_reg L) 0%N) a64_mask32).
  set (value := a64_logic_eval a64_op_and loaded
    (N.land (a64_reg s 25) a64_mask32)).
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w 20 21 15%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 20 20 25) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  assert (Hk0 : (0 < length a64_h_ret_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_ret_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_ret_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hexec_ldr :
    a64_exec (a64_ldr_w 20 21 15%N) s = a64_set_reg s 20 loaded).
  { unfold loaded.
    exact (a64_exec_ldr_w_guest15_set_reg bound tn L s Hstate). }
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite Hexec_ldr. exact Hhalt. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ret_program rest).
  { unfold s1. rewrite Hexec_ldr. exact Hmem. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ret_program rest
      0%nat s (a64_ldr_w 20 21 15%N)
      Hk0 eq_refl a64_decode_h_ctrl_ldr15
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L (N.to_nat loaded)) s1).
  { unfold s1. rewrite Hexec_ldr.
    apply (a64_guest_state_ok_set_guest_pc_value_pc
      bound tn L s (N.to_nat loaded) loaded 4%N Hstate).
    symmetry. apply N2Nat.id. }
  assert (Hreg25_s1 : a64_reg s1 25 = a64_reg s 25).
  { unfold s1. rewrite Hexec_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg20_s1 : a64_reg s1 20 = loaded).
  { unfold s1. rewrite Hexec_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    unfold loaded. reflexivity. }
  assert (Hexec_and :
    a64_exec (a64_logic_reg false a64_op_and 20 20 25) s1 =
    a64_set_reg s1 20 value).
  { rewrite a64_exec_h_ctrl_and.
    rewrite Hreg20_s1, Hreg25_s1.
    unfold value, loaded.
    rewrite N_land_mask32_idem.
    reflexivity. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite Hexec_and. exact Hhalt1. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_ret_program rest).
  { unfold s2. rewrite Hexec_and. exact Hmem1. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ret_program rest
      1%nat s1 (a64_logic_reg false a64_op_and 20 20 25)
      Hk1 eq_refl a64_decode_h_ctrl_and
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate2_exec : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc
      (a64_guest_lp_set_pc L (N.to_nat loaded)) (N.to_nat value))
    (a64_exec (a64_logic_reg false a64_op_and 20 20 25) s1)).
  { rewrite Hexec_and.
    apply (a64_guest_state_ok_set_guest_pc_value bound tn
      (a64_guest_lp_set_pc L (N.to_nat loaded)) s1
      (N.to_nat value) value Hstate1).
    symmetry. apply N2Nat.id. }
  rewrite a64_guest_lp_set_pc_overwrite in Hstate2_exec.
  assert (Hstate2 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L (N.to_nat value)) s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate2_exec. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_ret_program rest
      2%nat s2 (a64_b 1%N)
      Hk2 eq_refl a64_decode_h_jmp_branch
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3, a64_exec.
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target_h_ret.
    reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L (N.to_nat value)) s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  unfold value, loaded in *.
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { unfold s3, s2, s1. exact Hhalt. }
  { unfold s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_jmpr_value (s : A64State) (L : LPState) (a : nat) : N :=
  a64_logic_eval a64_op_and
    (N.land (nth a (lp_reg L) 0%N) a64_mask32)
    (N.land (a64_reg s 25) a64_mask32).

Definition a64_h_jmpr_program : list A64Instr :=
  [a64_ldr_w_idx 20 21 10;
   a64_logic_reg false a64_op_and 20 20 25;
   a64_b 1%N].

Lemma a64_run_h_jmpr_program :
  forall bound tn L s rest a,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_jmpr_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    (a < 16)%nat ->
    a64_pc (a64_run 3%nat s) = 12%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_pc L (N.to_nat (a64_h_jmpr_value s L a)))
      (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_out (a64_run 3%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a Hstate Hpc Hmem Hhalt Hidx10 Ha.
  set (loaded := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (value := a64_logic_eval a64_op_and loaded
    (N.land (a64_reg s 25) a64_mask32)).
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 20 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 20 20 25) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  assert (Hk0 : (0 < length a64_h_jmpr_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_jmpr_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_jmpr_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hexec_ldr :
    a64_exec (a64_ldr_w_idx 20 21 10) s = a64_set_reg s 20 loaded).
  { unfold loaded.
    exact (a64_exec_ldr_w_idx_guest_set_reg bound tn L s a
      Hstate Hidx10 Ha). }
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite Hexec_ldr. exact Hhalt. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_jmpr_program rest).
  { unfold s1. rewrite Hexec_ldr. exact Hmem. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_jmpr_program rest
      0%nat s (a64_ldr_w_idx 20 21 10)
      Hk0 eq_refl a64_decode_h_ctrl_ldridx
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L (N.to_nat loaded)) s1).
  { unfold s1. rewrite Hexec_ldr.
    apply (a64_guest_state_ok_set_guest_pc_value_pc
      bound tn L s (N.to_nat loaded) loaded 4%N Hstate).
    symmetry. apply N2Nat.id. }
  assert (Hreg25_s1 : a64_reg s1 25 = a64_reg s 25).
  { unfold s1. rewrite Hexec_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg20_s1 : a64_reg s1 20 = loaded).
  { unfold s1. rewrite Hexec_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    unfold loaded. reflexivity. }
  assert (Hexec_and :
    a64_exec (a64_logic_reg false a64_op_and 20 20 25) s1 =
    a64_set_reg s1 20 value).
  { rewrite a64_exec_h_ctrl_and.
    rewrite Hreg20_s1, Hreg25_s1.
    unfold value, loaded.
    rewrite N_land_mask32_idem.
    reflexivity. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite Hexec_and. exact Hhalt1. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_jmpr_program rest).
  { unfold s2. rewrite Hexec_and. exact Hmem1. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_jmpr_program rest
      1%nat s1 (a64_logic_reg false a64_op_and 20 20 25)
      Hk1 eq_refl a64_decode_h_ctrl_and
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate2_exec : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc
      (a64_guest_lp_set_pc L (N.to_nat loaded)) (N.to_nat value))
    (a64_exec (a64_logic_reg false a64_op_and 20 20 25) s1)).
  { rewrite Hexec_and.
    apply (a64_guest_state_ok_set_guest_pc_value bound tn
      (a64_guest_lp_set_pc L (N.to_nat loaded)) s1
      (N.to_nat value) value Hstate1).
    symmetry. apply N2Nat.id. }
  rewrite a64_guest_lp_set_pc_overwrite in Hstate2_exec.
  assert (Hstate2 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L (N.to_nat value)) s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate2_exec. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_jmpr_program rest
      2%nat s2 (a64_b 1%N)
      Hk2 eq_refl a64_decode_h_jmp_branch
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3, a64_exec.
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target_h_jmpr.
    reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L (N.to_nat value)) s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  unfold value, loaded in *.
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { unfold s3, s2, s1. exact Hhalt. }
  { unfold s3, s2, s1. reflexivity. }
Qed.

Lemma a64_guest_state_ok_reg20 :
  forall bound tn L s,
    A64GuestStateOk bound tn L s ->
    a64_reg s 20 = N.of_nat (lp_pc L).
Proof.
  intros bound tn L s Hstate.
  destruct Hstate as (_ & H20 & _).
  exact H20.
Qed.

Lemma a64_guest_str_w_guest15_fetch32_of_nat :
  forall s k,
    (k < 252)%nat ->
    a64_reg s 21 = a64_guest_reg_base ->
    a64_fetch32
      (a64_mem (a64_exec (a64_str_w 20 21 15%N) s))
      (N.of_nat k) =
    a64_fetch32 (a64_mem s) (N.of_nat k).
Proof.
  intros s k Hk Hbase.
  assert (Hadd1 : N.add (N.of_nat k) 1%N = N.of_nat (k + 1)%nat) by
    (apply a64_N_of_nat_add1).
  assert (Hadd2 : N.add (N.of_nat k) 2%N = N.of_nat (k + 2)%nat) by
    (apply a64_N_of_nat_add2).
  assert (Hadd3 : N.add (N.of_nat k) 3%N = N.of_nat (k + 3)%nat) by
    (apply a64_N_of_nat_add3).
  unfold a64_fetch32, a64_byte.
  rewrite Hadd1, Hadd2, Hadd3.
  assert (Hne0 : N.of_nat k <> a64_guest_reg_addr 15%nat).
  { intro Hq. exact (a64_guest_reg_addr_neq_small 15%nat k ltac:(lia)
      (eq_sym Hq)). }
  assert (Hne1 : N.of_nat (k + 1)%nat <> a64_guest_reg_addr 15%nat).
  { intro Hq. exact (a64_guest_reg_addr_neq_small 15%nat (k + 1)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne2 : N.of_nat (k + 2)%nat <> a64_guest_reg_addr 15%nat).
  { intro Hq. exact (a64_guest_reg_addr_neq_small 15%nat (k + 2)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne3 : N.of_nat (k + 3)%nat <> a64_guest_reg_addr 15%nat).
  { intro Hq. exact (a64_guest_reg_addr_neq_small 15%nat (k + 3)%nat
      ltac:(lia) (eq_sym Hq)). }
  rewrite (a64_guest_str_w_guest15_other s (N.of_nat k) Hbase Hne0).
  rewrite (a64_guest_str_w_guest15_other s (N.of_nat (k + 1)%nat)
    Hbase Hne1).
  rewrite (a64_guest_str_w_guest15_other s (N.of_nat (k + 2)%nat)
    Hbase Hne2).
  rewrite (a64_guest_str_w_guest15_other s (N.of_nat (k + 3)%nat)
    Hbase Hne3).
  reflexivity.
Qed.

Lemma a64_guest_str_w_guest15_fetch_program_nth :
  forall is rest s k,
    (4 * k + 3 < 252)%nat ->
    (k < length is)%nat ->
    a64_mem s = a64_program_mem is rest ->
    a64_reg s 21 = a64_guest_reg_base ->
    a64_fetch32
      (a64_mem (a64_exec (a64_str_w 20 21 15%N) s))
      (N.of_nat (4 * k)) =
    N.land (a64_word (nth k is a64_nop)) a64_mask32.
Proof.
  intros is rest s k Hsmall Hlen Hmem Hbase.
  rewrite (a64_guest_str_w_guest15_fetch32_of_nat s (4 * k)
    ltac:(lia) Hbase).
  rewrite Hmem.
  unfold a64_program_mem.
  apply a64_fetch32_program_nth. exact Hlen.
Qed.

Lemma a64_decode_h_ctrl_str15 :
  a64_decode_word (a64_word (a64_str_w 20 21 15%N)) =
  Some (a64_str_w 20 21 15%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_call :
  a64_rel_target 8%N 1%N = 12%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_nop :
  a64_rel_target 0%N 1%N = 4%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_call_mov :
  forall s target,
    a64_reg s 11 = N.of_nat target ->
    (target < 2 ^ 32)%nat ->
    a64_exec (a64_mov_w_reg 20 11) s =
    a64_set_reg s 20 (N.of_nat target).
Proof.
  intros s target Hsrc Htarget.
  unfold a64_exec. cbn zeta.
  rewrite Hsrc, (a64_land_nat_counter target Htarget).
  reflexivity.
Qed.

Definition a64_h_nop_program : list A64Instr :=
  [a64_b 1%N].

Lemma a64_run_h_nop_program :
  forall bound tn L s rest,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_nop_program rest ->
    a64_halted s = false ->
    a64_pc (a64_run 1%nat s) = 4%N /\
    A64GuestStateOk bound tn L (a64_run 1%nat s) /\
    a64_halted (a64_run 1%nat s) = false /\
    a64_out (a64_run 1%nat s) = a64_out s.
Proof.
  intros bound tn L s rest Hstate Hpc Hmem Hhalt.
  set (s1 := a64_set_pc s 4%N).
  assert (Hk0 : (0 < length a64_h_nop_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_control a64_h_nop_program rest
      0%nat s (a64_b 1%N)
      Hk0 eq_refl a64_decode_h_jmp_branch
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1, a64_exec.
    rewrite Hpc, a64_rel_target_h_nop.
    reflexivity. }
  assert (Hrun1 : a64_run 1%nat s = s1).
  { change (a64_step s = s1). exact Hstep1. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. apply a64_guest_state_ok_set_pc. exact Hstate. }
  rewrite Hrun1.
  split.
  { unfold s1. reflexivity. }
  split.
  { exact Hstate1. }
  split.
  { unfold s1. exact Hhalt. }
  { unfold s1. reflexivity. }
Qed.

Definition a64_h_call_program : list A64Instr :=
  [a64_str_w 20 21 15%N;
   a64_mov_w_reg 20 11;
   a64_b 1%N].

Lemma a64_run_h_call_program :
  forall bound tn L s rest target,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_call_program rest ->
    a64_halted s = false ->
    a64_reg s 11 = N.of_nat target ->
    (target < 2 ^ 32)%nat ->
    (lp_pc L < 2 ^ 32)%nat ->
    a64_pc (a64_run 3%nat s) = 12%N /\
    a64_reg (a64_run 3%nat s) 20 = N.of_nat target /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_pc
        (a64_guest_lp_set_reg L 15%nat (N.of_nat (lp_pc L)))
        target)
      (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_out (a64_run 3%nat s) = a64_out s.
Proof.
  intros bound tn L s rest target Hb Hstate Hpc Hmem Hhalt
    Hsrc Htarget Hpcbound.
  set (ret := N.of_nat (lp_pc L)).
  set (s1 := a64_set_pc
    (a64_exec (a64_str_w 20 21 15%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_mov_w_reg 20 11) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  assert (Hk0 : (0 < length a64_h_call_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_call_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_call_program)%nat) by (simpl; lia).
  assert (Hbase21 : a64_reg s 21 = a64_guest_reg_base)
    by (apply (a64_guest_state_ok_base21 bound tn L s Hstate)).
  assert (Hreg20 : a64_reg s 20 = ret).
  { unfold ret. apply (a64_guest_state_ok_reg20 bound tn L s Hstate). }
  assert (Hret_land : ret = N.land (a64_reg s 20) a64_mask32).
  { rewrite Hreg20. symmetry. unfold ret.
    apply a64_land_nat_counter. exact Hpcbound. }
  assert (Hexec_str :
    a64_exec (a64_str_w 20 21 15%N) s =
    a64_set_mem s (a64_guest_reg_addr 15%nat) ret).
  { rewrite (a64_exec_str_w_guest15 s Hbase21), <- Hret_land.
    reflexivity. }
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite Hexec_str. exact Hhalt. }
  assert (Hmem_s1 :
    a64_mem s1 = a64_mem (a64_exec (a64_str_w 20 21 15%N) s)).
  { unfold s1. reflexivity. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_call_program rest
      0%nat s (a64_str_w 20 21 15%N)
      Hk0 eq_refl a64_decode_h_ctrl_str15
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate_str : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L 15%nat ret)
    (a64_exec (a64_str_w 20 21 15%N) s)).
  { rewrite Hret_land.
    exact (a64_guest_state_ok_str_w_guest15 bound tn L s Hb Hstate). }
  assert (Hstate1 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L 15%nat ret) s1).
  { unfold s1. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hfetch2 :
    a64_fetch_instr s1 = Some (a64_mov_w_reg 20 11)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32
        (a64_mem (a64_exec (a64_str_w 20 21 15%N) s))
        (N.of_nat (4 * 1)%nat)) =
      Some (a64_mov_w_reg 20 11)).
    rewrite (a64_guest_str_w_guest15_fetch_program_nth
      a64_h_call_program rest s 1 ltac:(lia) Hk1 Hmem Hbase21).
    change (a64_decode_word
      (N.land (a64_word (a64_mov_w_reg 20 11)) a64_mask32) =
      Some (a64_mov_w_reg 20 11)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_mov. }
  assert (Hreg11_s1 : a64_reg s1 11 = N.of_nat target).
  { unfold s1.
    change (a64_reg
      (a64_exec (a64_str_w 20 21 15%N) s) 11 = N.of_nat target).
    rewrite a64_exec_str_w_reg. exact Hsrc. }
  assert (Hexec_mov :
    a64_exec (a64_mov_w_reg 20 11) s1 =
    a64_set_reg s1 20 (N.of_nat target)).
  { exact (a64_exec_h_call_mov s1 target Hreg11_s1 Htarget). }
  assert (Hstep2 : a64_step s1 = s2).
  { rewrite (a64_step_of_fetch s1 (a64_mov_w_reg 20 11)
      Hhalt1 Hfetch2).
    cbn [a64_is_control].
    unfold s2. rewrite Hexec_mov, Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate2_exec : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc
      (a64_guest_lp_set_reg L 15%nat ret) target)
    (a64_exec (a64_mov_w_reg 20 11) s1)).
  { rewrite Hexec_mov.
    apply (a64_guest_state_ok_set_guest_pc_value bound tn
      (a64_guest_lp_set_reg L 15%nat ret) s1 target
      (N.of_nat target) Hstate1).
    reflexivity. }
  assert (Hstate2 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc
      (a64_guest_lp_set_reg L 15%nat ret) target) s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate2_exec. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite Hexec_mov. exact Hhalt1. }
  assert (Hmem_s2 :
    a64_mem s2 = a64_mem (a64_exec (a64_str_w 20 21 15%N) s)).
  { unfold s2. rewrite Hexec_mov. exact Hmem_s1. }
  assert (Hfetch3 : a64_fetch_instr s2 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s2) (N.of_nat (4 * 2)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hmem_s2.
    rewrite (a64_guest_str_w_guest15_fetch_program_nth
      a64_h_call_program rest s 2 ltac:(lia) Hk2 Hmem Hbase21).
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep3 : a64_step s2 = s3).
  { rewrite (a64_step_of_fetch s2 (a64_b 1%N) Hhalt2 Hfetch3).
    cbn [a64_is_control a64_exec].
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target_h_call.
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc
      (a64_guest_lp_set_reg L 15%nat ret) target) s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  assert (Hout1 : a64_out s1 = a64_out s).
  { unfold s1. rewrite Hexec_str. reflexivity. }
  assert (Hout2 : a64_out s2 = a64_out s1).
  { unfold s2. rewrite Hexec_mov. reflexivity. }
  unfold ret in *.
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { unfold s3, s2. rewrite Hexec_mov.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { unfold s3. exact Hhalt2. }
  { unfold s3. change (a64_out s2 = a64_out s).
    rewrite Hout2, Hout1. reflexivity. }
Qed.

Definition a64_h_callr_lp (L : LPState) : LPState :=
  a64_guest_lp_set_reg L 15%nat (N.of_nat (lp_pc L)).

Definition a64_h_callr_value (s : A64State) (L : LPState) (a : nat) : N :=
  a64_h_jmpr_value s (a64_h_callr_lp L) a.

Definition a64_h_callr_program : list A64Instr :=
  [a64_str_w 20 21 15%N;
   a64_ldr_w_idx 20 21 10;
   a64_logic_reg false a64_op_and 20 20 25;
   a64_b 1%N].

Lemma a64_rel_target_h_callr :
  a64_rel_target 12%N 1%N = 16%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_run_h_callr_program :
  forall bound tn L s rest a,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_callr_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    (a < 16)%nat ->
    (lp_pc L < 2 ^ 32)%nat ->
    a64_pc (a64_run 4%nat s) = 16%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_pc (a64_h_callr_lp L)
        (N.to_nat (a64_h_callr_value s L a)))
      (a64_run 4%nat s) /\
    a64_halted (a64_run 4%nat s) = false /\
    a64_out (a64_run 4%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a Hb Hstate Hpc Hmem Hhalt
    Hidx10 Ha Hpcbound.
  set (ret := N.of_nat (lp_pc L)).
  set (L1 := a64_guest_lp_set_reg L 15%nat ret).
  set (loaded := N.land (nth a (lp_reg L1) 0%N) a64_mask32).
  set (value := a64_logic_eval a64_op_and loaded
    (N.land (a64_reg s 25) a64_mask32)).
  set (s1 := a64_set_pc
    (a64_exec (a64_str_w 20 21 15%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 20 21 10) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 20 20 25) s2) 12%N).
  set (s4 := a64_set_pc s3 16%N).
  assert (Hk0 : (0 < length a64_h_callr_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_callr_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_callr_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_callr_program)%nat) by (simpl; lia).
  assert (Hbase21 : a64_reg s 21 = a64_guest_reg_base)
    by (apply (a64_guest_state_ok_base21 bound tn L s Hstate)).
  assert (Hreg20 : a64_reg s 20 = ret).
  { unfold ret. apply (a64_guest_state_ok_reg20 bound tn L s Hstate). }
  assert (Hret_land : ret = N.land (a64_reg s 20) a64_mask32).
  { rewrite Hreg20. symmetry. unfold ret.
    apply a64_land_nat_counter. exact Hpcbound. }
  assert (Hexec_str :
    a64_exec (a64_str_w 20 21 15%N) s =
    a64_set_mem s (a64_guest_reg_addr 15%nat) ret).
  { rewrite (a64_exec_str_w_guest15 s Hbase21), <- Hret_land.
    reflexivity. }
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite Hexec_str. exact Hhalt. }
  assert (Hmem_s1 :
    a64_mem s1 = a64_mem (a64_exec (a64_str_w 20 21 15%N) s)).
  { unfold s1. reflexivity. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_callr_program rest
      0%nat s (a64_str_w 20 21 15%N)
      Hk0 eq_refl a64_decode_h_ctrl_str15
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate_str : A64GuestStateOk bound tn L1
    (a64_exec (a64_str_w 20 21 15%N) s)).
  { unfold L1. rewrite Hret_land.
    exact (a64_guest_state_ok_str_w_guest15 bound tn L s Hb Hstate). }
  assert (Hstate1 : A64GuestStateOk bound tn L1 s1).
  { unfold s1. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hfetch2 :
    a64_fetch_instr s1 = Some (a64_ldr_w_idx 20 21 10)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32
        (a64_mem (a64_exec (a64_str_w 20 21 15%N) s))
        (N.of_nat (4 * 1)%nat)) =
      Some (a64_ldr_w_idx 20 21 10)).
    rewrite (a64_guest_str_w_guest15_fetch_program_nth
      a64_h_callr_program rest s 1 ltac:(lia) Hk1 Hmem Hbase21).
    change (a64_decode_word
      (N.land (a64_word (a64_ldr_w_idx 20 21 10)) a64_mask32) =
      Some (a64_ldr_w_idx 20 21 10)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_ctrl_ldridx. }
  assert (Hreg10_s1 : a64_reg s1 10 = N.of_nat a).
  { unfold s1.
    change (a64_reg
      (a64_exec (a64_str_w 20 21 15%N) s) 10 = N.of_nat a).
    rewrite a64_exec_str_w_reg. exact Hidx10. }
  assert (Hexec_ldr :
    a64_exec (a64_ldr_w_idx 20 21 10) s1 =
    a64_set_reg s1 20 loaded).
  { unfold loaded.
    exact (a64_exec_ldr_w_idx_guest_set_reg bound tn L1 s1 a
      Hstate1 Hreg10_s1 Ha). }
  assert (Hstep2 : a64_step s1 = s2).
  { rewrite (a64_step_of_fetch s1 (a64_ldr_w_idx 20 21 10)
      Hhalt1 Hfetch2).
    cbn [a64_is_control].
    unfold s2. rewrite Hexec_ldr, Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate2_ldr : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L1 (N.to_nat loaded))
    (a64_exec (a64_ldr_w_idx 20 21 10) s1)).
  { rewrite Hexec_ldr.
    apply (a64_guest_state_ok_set_guest_pc_value bound tn L1 s1
      (N.to_nat loaded) loaded Hstate1).
    symmetry. apply N2Nat.id. }
  assert (Hstate2 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L1 (N.to_nat loaded)) s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate2_ldr. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite Hexec_ldr. exact Hhalt1. }
  assert (Hmem_s2 :
    a64_mem s2 = a64_mem (a64_exec (a64_str_w 20 21 15%N) s)).
  { unfold s2. rewrite Hexec_ldr. exact Hmem_s1. }
  assert (Hreg20_s2 : a64_reg s2 20 = loaded).
  { unfold s2. rewrite Hexec_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg25_s1 : a64_reg s1 25 = a64_reg s 25).
  { unfold s1.
    change (a64_reg (a64_exec (a64_str_w 20 21 15%N) s) 25 =
      a64_reg s 25).
    apply a64_exec_str_w_reg. }
  assert (Hreg25_s2 : a64_reg s2 25 = a64_reg s 25).
  { unfold s2. rewrite Hexec_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg25_s1. }
  assert (Hfetch3 :
    a64_fetch_instr s2 = Some (a64_logic_reg false a64_op_and 20 20 25)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s2) (N.of_nat (4 * 2)%nat)) =
      Some (a64_logic_reg false a64_op_and 20 20 25)).
    rewrite Hmem_s2.
    rewrite (a64_guest_str_w_guest15_fetch_program_nth
      a64_h_callr_program rest s 2 ltac:(lia) Hk2 Hmem Hbase21).
    change (a64_decode_word
      (N.land (a64_word (a64_logic_reg false a64_op_and 20 20 25))
        a64_mask32) =
      Some (a64_logic_reg false a64_op_and 20 20 25)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_ctrl_and. }
  assert (Hexec_and :
    a64_exec (a64_logic_reg false a64_op_and 20 20 25) s2 =
    a64_set_reg s2 20 value).
  { rewrite a64_exec_h_ctrl_and.
    rewrite Hreg20_s2, Hreg25_s2.
    unfold value, loaded.
    rewrite N_land_mask32_idem.
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { rewrite (a64_step_of_fetch s2
      (a64_logic_reg false a64_op_and 20 20 25) Hhalt2 Hfetch3).
    cbn [a64_is_control].
    unfold s3. rewrite Hexec_and, Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate3_and : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc
      (a64_guest_lp_set_pc L1 (N.to_nat loaded)) (N.to_nat value))
    (a64_exec (a64_logic_reg false a64_op_and 20 20 25) s2)).
  { rewrite Hexec_and.
    apply (a64_guest_state_ok_set_guest_pc_value bound tn
      (a64_guest_lp_set_pc L1 (N.to_nat loaded)) s2
      (N.to_nat value) value Hstate2).
    symmetry. apply N2Nat.id. }
  rewrite a64_guest_lp_set_pc_overwrite in Hstate3_and.
  assert (Hstate3 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L1 (N.to_nat value)) s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate3_and. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite Hexec_and. exact Hhalt2. }
  assert (Hmem_s3 :
    a64_mem s3 = a64_mem (a64_exec (a64_str_w 20 21 15%N) s)).
  { unfold s3. rewrite Hexec_and. exact Hmem_s2. }
  assert (Hfetch4 : a64_fetch_instr s3 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s3) (N.of_nat (4 * 3)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hmem_s3.
    rewrite (a64_guest_str_w_guest15_fetch_program_nth
      a64_h_callr_program rest s 3 ltac:(lia) Hk3 Hmem Hbase21).
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep4 : a64_step s3 = s4).
  { rewrite (a64_step_of_fetch s3 (a64_b 1%N) Hhalt3 Hfetch4).
    cbn [a64_is_control a64_exec].
    rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f, a64_rel_target_h_callr.
    unfold s4. reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn
    (a64_guest_lp_set_pc L1 (N.to_nat value)) s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate3. }
  assert (Hrun4 : a64_run 4%nat s = s4).
  { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4.
    reflexivity. }
  assert (Hout1 : a64_out s1 = a64_out s).
  { unfold s1. rewrite Hexec_str. reflexivity. }
  assert (Hout2 : a64_out s2 = a64_out s1).
  { unfold s2. rewrite Hexec_ldr. reflexivity. }
  assert (Hout3 : a64_out s3 = a64_out s2).
  { unfold s3. rewrite Hexec_and. reflexivity. }
  unfold ret, L1, loaded, value in *.
  unfold a64_h_callr_lp, a64_h_callr_value, a64_h_jmpr_value in *.
  rewrite Hrun4.
  split.
  { unfold s4. reflexivity. }
  split.
  { exact Hstate4. }
  split.
  { unfold s4. exact Hhalt3. }
  { unfold s4. change (a64_out s3 = a64_out s).
    rewrite Hout3, Hout2, Hout1. reflexivity. }
Qed.

Lemma a64_decode_h_addi_sbfx :
  a64_decode_word (a64_word (a64_sbfx false 14 11 0%N 16%N)) =
  Some (a64_sbfx false 14 11 0%N 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_addi_cset :
  a64_decode_word (a64_word (a64_cset false 3 2%N)) =
  Some (a64_cset false 3 2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_addi_sbfx :
  forall s,
    a64_exec (a64_sbfx false 14 11 0%N 16%N) s =
    a64_set_reg s 14
      (a64_sbfx_val false (a64_reg s 11) 0%N 16%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_addi_cset :
  forall s,
    a64_exec (a64_cset false 3 2%N) s =
    a64_set_reg s 3
      (N.of_nat (if a64_cf s then 1%nat else 0%nat)).
Proof.
  intro s.
  unfold a64_cset. unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat Nat.eqb].
  destruct (a64_cf s); reflexivity.
Qed.

Definition a64_h_addi_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_sbfx false 14 11 0%N 16%N;
   a64_adds_reg false false 2 13 14;
   a64_cset false 3 2%N;
   a64_b 1%N].

Lemma a64_run_h_addi_program :
  forall bound tn L s rest a,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_addi_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    (a < 16)%nat ->
    a64_pc (a64_run 5%nat s) = 20%N /\
    A64GuestStateOk bound tn L (a64_run 5%nat s) /\
    a64_reg (a64_run 5%nat s) 2 =
      a64_add_or_sub_reg false false
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land
          (a64_sbfx_val false (a64_reg s 11) 0%N 16%N)
          a64_mask32) /\
    a64_reg (a64_run 5%nat s) 3 =
      N.of_nat
        (if a64_cf (a64_run 3%nat s) then 1%nat else 0%nat) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a Hstate Hpc Hmem Hhalt Hidx10 Ha.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_sbfx false 14 11 0%N 16%N) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_adds_reg false false 2 13 14) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_cset false 3 2%N) s3) 16%N).
  set (s5 := a64_set_pc s4 20%N).
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (sval := a64_sbfx_val false (a64_reg s 11) 0%N 16%N).
  set (lowB := N.land sval a64_mask32).
  assert (Hk0 : (0 < length a64_h_addi_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_addi_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_addi_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_addi_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_addi_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addi_sbfx. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite (a64_exec_h_addsub_op s2 false). exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_addi_cset. exact Hhalt3. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_addi_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_addi_program rest).
  { unfold s2. rewrite a64_exec_h_addi_sbfx. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_addi_program rest).
  { unfold s3. rewrite (a64_exec_h_addsub_op s2 false). exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_addi_program rest).
  { unfold s4. rewrite a64_exec_h_addi_cset. exact Hmem3. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_addi_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_addi_program rest
      1%nat s1 (a64_sbfx false 14 11 0%N 16%N)
      Hk1 eq_refl a64_decode_h_addi_sbfx
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_addi_program rest
      2%nat s2 (a64_adds_reg false false 2 13 14)
      Hk2 eq_refl (a64_decode_h_addsub_op false)
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_addi_program rest
      3%nat s3 (a64_cset false 3 2%N)
      Hk3 eq_refl a64_decode_h_addi_cset
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_control a64_h_addi_program rest
      4%nat s4 (a64_b 1%N)
      Hk4 eq_refl a64_decode_h_jmp_branch
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5, a64_exec.
    rewrite Hpc4.
    assert (Hpc4f : N.of_nat (4 * 4)%nat = 16%N) by reflexivity.
    rewrite Hpc4f, a64_rel_target_h_movhi.
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addi_sbfx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite (a64_exec_h_addsub_op s2 false).
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_addi_cset.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_addi_sbfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = sval).
  { unfold s2. rewrite a64_exec_h_addi_sbfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    unfold sval. reflexivity. }
  assert (HlowA : N.land lowA a64_mask32 = lowA).
  { unfold lowA. apply N_land_mask32_idem. }
  assert (HlowB : N.land sval a64_mask32 = lowB).
  { unfold lowB. reflexivity. }
  assert (Hreg2_s3 : a64_reg s3 2 =
    a64_add_or_sub_reg false false lowA lowB).
  { unfold s3. rewrite (a64_exec_h_addsub_op s2 false).
    cbn [a64_reg a64_set_pc a64_set_nzcv a64_set_reg Nat.eqb].
    rewrite Hreg13_s2, Hreg14_s2.
    rewrite HlowA, HlowB.
    reflexivity. }
  assert (Hreg3_s4 : a64_reg s4 3 =
    N.of_nat (if a64_cf s3 then 1%nat else 0%nat)).
  { unfold s4. rewrite a64_exec_h_addi_cset.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  rewrite Hrun5.
  unfold lowA, sval, lowB in *.
  split.
  { unfold s5. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { unfold s5, s4.
    change (a64_reg s3 2 =
      a64_add_or_sub_reg false false
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land
          (a64_sbfx_val false (a64_reg s 11) 0%N 16%N)
          a64_mask32)).
    exact Hreg2_s3. }
  split.
  { unfold s5, s4.
    rewrite Hrun3.
    exact Hreg3_s4. }
  split.
  { unfold s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_decode_h_mul_w :
  a64_decode_word (a64_word (a64_mul_reg false 2 13 14)) =
  Some (a64_mul_reg false 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_mul_x :
  a64_decode_word (a64_word (a64_mul_reg true 2 13 14)) =
  Some (a64_mul_reg true 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_mul_lsr :
  a64_decode_word
    (a64_word (a64_shift_imm true a64_shift_lsr 2 2 32%N)) =
  Some (a64_shift_imm true a64_shift_lsr 2 2 32%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_mul_asr :
  a64_decode_word
    (a64_word (a64_shift_imm true a64_shift_asr 2 2 32%N)) =
  Some (a64_shift_imm true a64_shift_asr 2 2 32%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_mul_sbfx13 :
  a64_decode_word
    (a64_word (a64_sbfx true 13 13 0%N 32%N)) =
  Some (a64_sbfx true 13 13 0%N 32%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_mul_sbfx14 :
  a64_decode_word
    (a64_word (a64_sbfx true 14 14 0%N 32%N)) =
  Some (a64_sbfx true 14 14 0%N 32%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_mul :
  a64_rel_target 12%N 1%N = 16%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_mul_w :
  forall s,
    a64_exec (a64_mul_reg false 2 13 14) s =
    a64_set_reg s 2
      (N.land
        (N.mul
          (N.land (a64_reg s 13) a64_mask32)
          (N.land (a64_reg s 14) a64_mask32))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_mul_x :
  forall s,
    a64_exec (a64_mul_reg true 2 13 14) s =
    a64_set_reg s 2
      (N.land
        (N.mul
          (N.land (a64_reg s 13) a64_mask64)
          (N.land (a64_reg s 14) a64_mask64))
        a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_mul_lsr :
  forall s,
    a64_exec (a64_shift_imm true a64_shift_lsr 2 2 32%N) s =
    a64_set_reg s 2
      (a64_shift_val true a64_shift_lsr (a64_reg s 2) 32%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_mul_asr :
  forall s,
    a64_exec (a64_shift_imm true a64_shift_asr 2 2 32%N) s =
    a64_set_reg s 2
      (a64_shift_val true a64_shift_asr (a64_reg s 2) 32%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_mul_sbfx13 :
  forall s,
    a64_exec (a64_sbfx true 13 13 0%N 32%N) s =
    a64_set_reg s 13
      (a64_sbfx_val true (a64_reg s 13) 0%N 32%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_mul_sbfx14 :
  forall s,
    a64_exec (a64_sbfx true 14 14 0%N 32%N) s =
    a64_set_reg s 14
      (a64_sbfx_val true (a64_reg s 14) 0%N 32%N).
Proof. intros. reflexivity. Qed.

Lemma a64_land_mask64_land_mask32 :
  forall v,
    N.land (N.land v a64_mask32) a64_mask64 =
    N.land v a64_mask32.
Proof.
  intro v.
  apply a64_N_land_mask64_small.
  eapply N.lt_trans.
  - apply N_land_mask32_lt_two32.
  - vm_compute. reflexivity.
Qed.

Definition a64_h_mul_res (lowA lowB : N) : N :=
  N.land (N.mul lowA lowB) a64_mask32.

Definition a64_h_mulhu_res (lowA lowB : N) : N :=
  a64_shift_val true a64_shift_lsr
    (N.land (N.mul lowA lowB) a64_mask64) 32%N.

Definition a64_h_mulh_res (lowA lowB : N) : N :=
  a64_shift_val true a64_shift_asr
    (N.land (N.mul
      (N.land (a64_sbfx_val true lowA 0%N 32%N) a64_mask64)
      (N.land (a64_sbfx_val true lowB 0%N 32%N) a64_mask64))
      a64_mask64) 32%N.

Definition a64_h_mul_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_mul_reg false 2 13 14;
   a64_b 1%N].

Lemma a64_run_h_mul_program :
  forall bound tn L s rest a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_mul_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    a64_pc (a64_run 4%nat s) = 16%N /\
    A64GuestStateOk bound tn L (a64_run 4%nat s) /\
    a64_reg (a64_run 4%nat s) 2 =
      a64_h_mul_res
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32) /\
    a64_halted (a64_run 4%nat s) = false /\
    a64_out (a64_run 4%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Ha Hb.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_mul_reg false 2 13 14) s2) 12%N).
  set (s4 := a64_set_pc s3 16%N).
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (lowB := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  assert (Hk0 : (0 < length a64_h_mul_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_mul_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_mul_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_mul_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_mul_w. exact Hhalt2. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_mul_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_mul_program rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_mul_program rest).
  { unfold s3. rewrite a64_exec_h_mul_w. exact Hmem2. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mul_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mul_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mul_program rest
      2%nat s2 (a64_mul_reg false 2 13 14)
      Hk2 eq_refl a64_decode_h_mul_w
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_control a64_h_mul_program rest
      3%nat s3 (a64_b 1%N)
      Hk3 eq_refl a64_decode_h_jmp_branch
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4, a64_exec.
    rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f, a64_rel_target_h_mul.
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_mul_w.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate3. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx12. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = lowB).
  { unfold s2.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hidx12_s1 Hb). }
  assert (HlowA : N.land lowA a64_mask32 = lowA).
  { unfold lowA. apply N_land_mask32_idem. }
  assert (HlowB : N.land lowB a64_mask32 = lowB).
  { unfold lowB. apply N_land_mask32_idem. }
  assert (Hreg2_s3 : a64_reg s3 2 = a64_h_mul_res lowA lowB).
  { unfold s3. rewrite a64_exec_h_mul_w.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s2, Hreg14_s2, HlowA, HlowB.
    unfold a64_h_mul_res. reflexivity. }
  assert (Hrun4 : a64_run 4%nat s = s4).
  { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4.
    reflexivity. }
  rewrite Hrun4.
  unfold lowA, lowB in *.
  split.
  { unfold s4. reflexivity. }
  split.
  { exact Hstate4. }
  split.
  { unfold s4.
    change (a64_reg s3 2 =
      a64_h_mul_res
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32)).
    exact Hreg2_s3. }
  split.
  { unfold s4, s3, s2, s1. exact Hhalt. }
  { unfold s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_mulhu_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_mul_reg true 2 13 14;
   a64_shift_imm true a64_shift_lsr 2 2 32%N;
   a64_b 1%N].

Lemma a64_run_h_mulhu_program :
  forall bound tn L s rest a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_mulhu_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    a64_pc (a64_run 5%nat s) = 20%N /\
    A64GuestStateOk bound tn L (a64_run 5%nat s) /\
    a64_reg (a64_run 5%nat s) 2 =
      a64_h_mulhu_res
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Ha Hb.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_mul_reg true 2 13 14) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_shift_imm true a64_shift_lsr 2 2 32%N) s3) 16%N).
  set (s5 := a64_set_pc s4 20%N).
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (lowB := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  set (prod := N.land (N.mul lowA lowB) a64_mask64).
  assert (Hk0 : (0 < length a64_h_mulhu_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_mulhu_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_mulhu_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_mulhu_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_mulhu_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_mul_x. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_mul_lsr. exact Hhalt3. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_mulhu_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_mulhu_program rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_mulhu_program rest).
  { unfold s3. rewrite a64_exec_h_mul_x. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_mulhu_program rest).
  { unfold s4. rewrite a64_exec_h_mul_lsr. exact Hmem3. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulhu_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulhu_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulhu_program rest
      2%nat s2 (a64_mul_reg true 2 13 14)
      Hk2 eq_refl a64_decode_h_mul_x
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulhu_program rest
      3%nat s3 (a64_shift_imm true a64_shift_lsr 2 2 32%N)
      Hk3 eq_refl a64_decode_h_mul_lsr
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_control a64_h_mulhu_program rest
      4%nat s4 (a64_b 1%N)
      Hk4 eq_refl a64_decode_h_jmp_branch
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5, a64_exec.
    rewrite Hpc4.
    assert (Hpc4f : N.of_nat (4 * 4)%nat = 16%N) by reflexivity.
    rewrite Hpc4f, a64_rel_target_h_movhi.
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_mul_x.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_mul_lsr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx12. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = lowB).
  { unfold s2.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hidx12_s1 Hb). }
  assert (Hreg2_s3 : a64_reg s3 2 = prod).
  { unfold s3. rewrite a64_exec_h_mul_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s2, Hreg14_s2.
    unfold prod, lowA, lowB.
    rewrite a64_land_mask64_land_mask32.
    rewrite a64_land_mask64_land_mask32.
    reflexivity. }
  assert (Hreg2_s4 : a64_reg s4 2 =
    a64_shift_val true a64_shift_lsr prod 32%N).
  { unfold s4. rewrite a64_exec_h_mul_lsr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s3. reflexivity. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  rewrite Hrun5.
  unfold lowA, lowB, prod in *.
  split.
  { unfold s5. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { unfold s5.
    change (a64_reg s4 2 =
      a64_h_mulhu_res
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32)).
    exact Hreg2_s4. }
  split.
  { unfold s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s5, s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_mulh_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_sbfx true 13 13 0%N 32%N;
   a64_sbfx true 14 14 0%N 32%N;
   a64_mul_reg true 2 13 14;
   a64_shift_imm true a64_shift_asr 2 2 32%N;
   a64_b 1%N].

Lemma a64_run_h_mulh_program :
  forall bound tn L s rest a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_mulh_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    a64_pc (a64_run 7%nat s) = 28%N /\
    A64GuestStateOk bound tn L (a64_run 7%nat s) /\
    a64_reg (a64_run 7%nat s) 2 =
      a64_h_mulh_res
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32) /\
    a64_halted (a64_run 7%nat s) = false /\
    a64_out (a64_run 7%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Ha Hb.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_sbfx true 13 13 0%N 32%N) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_sbfx true 14 14 0%N 32%N) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_mul_reg true 2 13 14) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_shift_imm true a64_shift_asr 2 2 32%N) s5) 24%N).
  set (s7 := a64_set_pc s6 28%N).
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (lowB := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  set (svalA := a64_sbfx_val true lowA 0%N 32%N).
  set (svalB := a64_sbfx_val true lowB 0%N 32%N).
  set (prod := N.land (N.mul
    (N.land svalA a64_mask64) (N.land svalB a64_mask64)) a64_mask64).
  assert (Hk0 : (0 < length a64_h_mulh_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_mulh_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_mulh_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_mulh_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_mulh_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_mulh_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_mulh_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_mul_sbfx13. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_mul_sbfx14. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_mul_x. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_mul_asr. exact Hhalt5. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_mulh_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_mulh_program rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_mulh_program rest).
  { unfold s3. rewrite a64_exec_h_mul_sbfx13. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_mulh_program rest).
  { unfold s4. rewrite a64_exec_h_mul_sbfx14. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_mulh_program rest).
  { unfold s5. rewrite a64_exec_h_mul_x. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_mulh_program rest).
  { unfold s6. rewrite a64_exec_h_mul_asr. exact Hmem5. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulh_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulh_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulh_program rest
      2%nat s2 (a64_sbfx true 13 13 0%N 32%N)
      Hk2 eq_refl a64_decode_h_mul_sbfx13
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulh_program rest
      3%nat s3 (a64_sbfx true 14 14 0%N 32%N)
      Hk3 eq_refl a64_decode_h_mul_sbfx14
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulh_program rest
      4%nat s4 (a64_mul_reg true 2 13 14)
      Hk4 eq_refl a64_decode_h_mul_x
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_mulh_program rest
      5%nat s5 (a64_shift_imm true a64_shift_asr 2 2 32%N)
      Hk5 eq_refl a64_decode_h_mul_asr
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_control a64_h_mulh_program rest
      6%nat s6 (a64_b 1%N)
      Hk6 eq_refl a64_decode_h_jmp_branch
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7, a64_exec.
    rewrite Hpc6.
    assert (Hpc6f : N.of_nat (4 * 6)%nat = 24%N) by reflexivity.
    rewrite Hpc6f, a64_rel_target_h_ld.
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_mul_sbfx13.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_mul_sbfx14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_mul_x.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_mul_asr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. apply a64_guest_state_ok_set_pc. exact Hstate6. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx12. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = lowB).
  { unfold s2.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hidx12_s1 Hb). }
  assert (Hreg13_s3 : a64_reg s3 13 = svalA).
  { unfold s3. rewrite a64_exec_h_mul_sbfx13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    unfold svalA, lowA. rewrite Hreg13_s2. reflexivity. }
  assert (Hreg14_s3 : a64_reg s3 14 = lowB).
  { unfold s3. rewrite a64_exec_h_mul_sbfx13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s2. }
  assert (Hreg13_s4 : a64_reg s4 13 = svalA).
  { unfold s4. rewrite a64_exec_h_mul_sbfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s3. }
  assert (Hreg14_s4 : a64_reg s4 14 = svalB).
  { unfold s4. rewrite a64_exec_h_mul_sbfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    unfold svalB, lowB. rewrite Hreg14_s3. reflexivity. }
  assert (Hreg2_s5 : a64_reg s5 2 = prod).
  { unfold s5. rewrite a64_exec_h_mul_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s4, Hreg14_s4.
    unfold prod. reflexivity. }
  assert (Hreg2_s6 : a64_reg s6 2 =
    a64_shift_val true a64_shift_asr prod 32%N).
  { unfold s6. rewrite a64_exec_h_mul_asr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s5. reflexivity. }
  assert (Hrun7 : a64_run 7%nat s = s7).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s)))))) = s7).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6, Hstep7.
    reflexivity. }
  rewrite Hrun7.
  unfold lowA, lowB, svalA, svalB, prod in *.
  split.
  { unfold s7. reflexivity. }
  split.
  { exact Hstate7. }
  split.
  { unfold s7.
    change (a64_reg s6 2 =
      a64_h_mulh_res
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32)).
    exact Hreg2_s6. }
  split.
  { unfold s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_decode_h_bswapm_rev :
  a64_decode_word (a64_word (a64_rev true 1 1)) =
  Some (a64_rev true 1 1).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_bswapm_rev :
  forall s,
    a64_exec (a64_rev true 1 1) s =
    a64_set_reg s 1 (a64_rev_x_val (a64_reg s 1)).
Proof. intros. reflexivity. Qed.

Definition a64_h_bswapm_value (cell : N) : N :=
  N.land (a64_rev_x_val (N.land cell a64_mask64)) a64_mask64.

Definition a64_h_bswapm_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_add_reg false false 13 13 11;
   a64_logic_reg false a64_op_and 13 13 23;
   a64_ldr_x_idx 1 19 13;
   a64_rev true 1 1;
   a64_str_x_idx 1 19 13;
   a64_b 1%N].

Lemma a64_run_h_bswapm_program :
  forall bound tn L s rest a,
    (bound <= 4366)%nat ->
    (bound <= image_len_of tn)%nat ->
    MemP_wfN tn (lp_mem L) ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_bswapm_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    (a < 16)%nat ->
    (N.to_nat (a64_h_ld_index s L a) < bound)%nat ->
    a64_pc (a64_run 7%nat s) = 28%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_mem tn L
        (N.to_nat (a64_h_ld_index s L a))
        (a64_h_bswapm_value
          (mem_getN tn (lp_mem L)
            (N.to_nat (a64_h_ld_index s L a)))))
      (a64_run 7%nat s) /\
    a64_halted (a64_run 7%nat s) = false /\
    a64_out (a64_run 7%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a Hb Himg Hwf Hstate Hpc Hmem Hhalt
    Hidx10 Ha Hbound.
  set (idx := a64_h_ld_index s L a).
  set (idx_nat := N.to_nat idx).
  set (cell := mem_getN tn (lp_mem L) idx_nat).
  set (val := a64_h_bswapm_value cell).
  assert (Hidx_bound : (idx_nat < bound)%nat).
  { unfold idx_nat, idx. exact Hbound. }
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_add_reg false false 13 13 11) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 13 13 23) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_ldr_x_idx 1 19 13) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_rev true 1 1) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_str_x_idx 1 19 13) s5) 24%N).
  set (s7 := a64_set_pc s6 28%N).
  assert (Hk0 : (0 < length a64_h_bswapm_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_bswapm_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_bswapm_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_bswapm_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_bswapm_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_bswapm_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_bswapm_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_ld_add. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_ld_and. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_ld_ldrx. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_bswapm_rev. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_st_str. exact Hhalt5. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_bswapm_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_bswapm_program rest).
  { unfold s2. rewrite a64_exec_h_ld_add. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_bswapm_program rest).
  { unfold s3. rewrite a64_exec_h_ld_and. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_bswapm_program rest).
  { unfold s4. rewrite a64_exec_h_ld_ldrx. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_bswapm_program rest).
  { unfold s5. rewrite a64_exec_h_bswapm_rev. exact Hmem4. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bswapm_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bswapm_program rest
      1%nat s1 (a64_add_reg false false 13 13 11)
      Hk1 eq_refl a64_decode_h_ld_add
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bswapm_program rest
      2%nat s2 (a64_logic_reg false a64_op_and 13 13 23)
      Hk2 eq_refl a64_decode_h_ld_and
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bswapm_program rest
      3%nat s3 (a64_ldr_x_idx 1 19 13)
      Hk3 eq_refl a64_decode_h_ld_ldrx
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bswapm_program rest
      4%nat s4 (a64_rev true 1 1)
      Hk4 eq_refl a64_decode_h_bswapm_rev
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bswapm_program rest
      5%nat s5 (a64_str_x_idx 1 19 13)
      Hk5 eq_refl a64_decode_h_st_str
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_ld_add.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_ld_and.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_ld_ldrx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_bswapm_rev.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg13_s1 : a64_reg s1 13 =
    N.land (nth a (lp_reg L) 0%N) a64_mask32).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hreg11_s1 : a64_reg s1 11 = a64_reg s 11).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg23_s1 : a64_reg s1 23 = a64_reg s 23).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg23_s2 : a64_reg s2 23 = a64_reg s 23).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg23_s1. }
  assert (Hreg13_s2 : a64_reg s2 13 =
    a64_add_or_sub_reg false false
      (N.land (N.land (nth a (lp_reg L) 0%N) a64_mask32) a64_mask32)
      (N.land (a64_reg s 11) a64_mask32)).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1, Hreg11_s1. reflexivity. }
  assert (Hreg13_s3 : a64_reg s3 13 = idx).
  { unfold s3. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s2, Hreg23_s2.
    unfold idx, a64_h_ld_index. cbn zeta.
    reflexivity. }
  assert (Hreg13_s3nat : a64_reg s3 13 = N.of_nat idx_nat).
  { unfold idx_nat. rewrite N2Nat.id. exact Hreg13_s3. }
  assert (Hreg13_s4 : a64_reg s4 13 = idx).
  { unfold s4. rewrite a64_exec_h_ld_ldrx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s3. }
  assert (Hreg13_s5 : a64_reg s5 13 = idx).
  { unfold s5. rewrite a64_exec_h_bswapm_rev.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s4. }
  assert (Hreg13_s5nat : a64_reg s5 13 = N.of_nat idx_nat).
  { unfold idx_nat. rewrite N2Nat.id. exact Hreg13_s5. }
  assert (Hreg1_s4 : a64_reg s4 1 = N.land cell a64_mask64).
  { unfold s4.
    exact (a64_guest_state_ok_ldr_x_cell bound tn L s3 1 13
      (N.to_nat idx) Hstate3 Hreg13_s3nat Hidx_bound). }
  assert (Hreg1_s5 : a64_reg s5 1 =
    a64_rev_x_val (N.land cell a64_mask64)).
  { unfold s5. rewrite a64_exec_h_bswapm_rev.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s4. reflexivity. }
  assert (Hvalword : N.land (a64_reg s5 1) a64_mask64 = val).
  { rewrite Hreg1_s5.
    unfold val, a64_h_bswapm_value.
    reflexivity. }
  assert (Hbase19_s5 : a64_reg s5 19 = a64_guest_mem_base).
  { assert (Htmp := Hstate5). destruct Htmp as (H19 & _). exact H19. }
  assert (Hstate_str_exec : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L idx_nat val)
    (a64_exec (a64_str_x_idx 1 19 13) s5)).
  { apply (a64_guest_state_ok_str_x_idx_setN
      bound tn L s5 1 13 idx_nat val
      Hb Hwf Himg Hstate5 Hreg13_s5nat Hidx_bound
      ltac:(lia) Hvalword). }
  assert (Hstate6 : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L idx_nat val) s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate_str_exec. }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s6) (N.of_nat 24%nat) =
    a64_fetch32 (a64_mem s5) (N.of_nat 24%nat)).
  { unfold s6.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_x_idx 1 19 13) s5))
      (N.of_nat 24%nat) =
      a64_fetch32 (a64_mem s5) (N.of_nat 24%nat)).
    exact (a64_guest_str_x_idx_fetch32_of_nat s5 1 13 idx_nat 24
      ltac:(lia) ltac:(lia) Hbase19_s5 Hreg13_s5nat ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s6) (N.of_nat (4 * 6)%nat) =
    a64_fetch32 (a64_mem s5) (N.of_nat (4 * 6)%nat)).
  { change (a64_fetch32 (a64_mem s6) (N.of_nat 24%nat) =
            a64_fetch32 (a64_mem s5) (N.of_nat 24%nat)).
    exact Hfetch32eq. }
  assert (Hfetch7 : a64_fetch_instr s6 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s6) (N.of_nat (4 * 6)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem5.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk6.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep7 : a64_step s6 = s7).
  { rewrite (a64_step_of_fetch s6 (a64_b 1%N) Hhalt6 Hfetch7).
    cbn [a64_is_control a64_exec].
    rewrite Hpc6.
    assert (Hpc6f : N.of_nat (4 * 6)%nat = 24%N) by reflexivity.
    rewrite Hpc6f, a64_rel_target_h_ld.
    unfold s7. reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L idx_nat val) s7).
  { unfold s7. apply a64_guest_state_ok_set_pc. exact Hstate6. }
  assert (Hrun7 : a64_run 7%nat s = s7).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s)))))) = s7).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6, Hstep7.
    reflexivity. }
  unfold idx_nat, idx, cell, val in *.
  rewrite Hrun7.
  split.
  { unfold s7. reflexivity. }
  split.
  { exact Hstate7. }
  split.
  { unfold s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_ldb_addr (s : A64State) (L : LPState) (a : nat) : N :=
  a64_add_or_sub_reg false false
    (N.land (nth a (lp_reg L) 0%N) a64_mask32)
    (N.land (a64_reg s 11) a64_mask32).

Definition a64_h_ldb_shifted (s : A64State) (L : LPState) (a : nat) : N :=
  a64_shift_val false a64_shift_lsr (a64_h_ldb_addr s L a) 2%N.

Definition a64_h_ldb_index (s : A64State) (L : LPState) (a : nat) : N :=
  a64_logic_eval a64_op_and
    (N.land (a64_h_ldb_shifted s L a) a64_mask32)
    (N.land (a64_reg s 23) a64_mask32).

Definition a64_h_ldb_result
    (tn : nat) (L : LPState) (s : A64State) (a : nat) : N :=
  let idx := a64_h_ldb_index s L a in
  let cell := mem_getN tn (lp_mem L) (N.to_nat idx) in
  let payload :=
    a64_ubfx_val true (N.land cell a64_mask64) 16%N 32%N in
  let byteidx := a64_ubfx_val false (a64_h_ldb_addr s L a) 0%N 2%N in
  let shift := a64_shift_val false a64_shift_lsl byteidx 3%N in
  let shifted :=
    a64_shift_val false a64_shift_lsr payload shift in
  let byteval := a64_ubfx_val false shifted 0%N 8%N in
  N.land byteval a64_mask32.

Definition a64_h_ldb_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_add_reg false false 2 13 11;
   a64_shift_imm false a64_shift_lsr 3 2 2%N;
   a64_logic_reg false a64_op_and 3 3 23;
   a64_ldr_x_idx 1 19 3;
   a64_ubfx true 1 1 16%N 32%N;
   a64_ubfx false 4 2 0%N 2%N;
   a64_shift_imm false a64_shift_lsl 4 4 3%N;
   a64_shift_reg false a64_shift_lsr 1 1 4;
   a64_ubfx false 1 1 0%N 8%N;
   a64_str_w_idx 1 21 9;
   a64_b 1%N].

Lemma a64_decode_h_ldb_add :
  a64_decode_word (a64_word (a64_add_reg false false 2 13 11)) =
  Some (a64_add_reg false false 2 13 11).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldb_lsr2 :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsr 3 2 2%N)) =
  Some (a64_shift_imm false a64_shift_lsr 3 2 2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldb_and :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_and 3 3 23)) =
  Some (a64_logic_reg false a64_op_and 3 3 23).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldb_ldrx :
  a64_decode_word (a64_word (a64_ldr_x_idx 1 19 3)) =
  Some (a64_ldr_x_idx 1 19 3).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldb_ubfx4 :
  a64_decode_word (a64_word (a64_ubfx false 4 2 0%N 2%N)) =
  Some (a64_ubfx false 4 2 0%N 2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldb_lsl4 :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsl 4 4 3%N)) =
  Some (a64_shift_imm false a64_shift_lsl 4 4 3%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldb_lsr1 :
  a64_decode_word
    (a64_word (a64_shift_reg false a64_shift_lsr 1 1 4)) =
  Some (a64_shift_reg false a64_shift_lsr 1 1 4).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldb_ubfx1 :
  a64_decode_word (a64_word (a64_ubfx false 1 1 0%N 8%N)) =
  Some (a64_ubfx false 1 1 0%N 8%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldb_str :
  a64_decode_word (a64_word (a64_str_w_idx 1 21 9)) =
  Some (a64_str_w_idx 1 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_ldb :
  a64_rel_target 44%N 1%N = 48%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_ldb_add :
  forall s,
    a64_exec (a64_add_reg false false 2 13 11) s =
    a64_set_reg s 2
      (a64_add_or_sub_reg false false
        (N.land (a64_reg s 13) a64_mask32)
        (N.land (a64_reg s 11) a64_mask32)).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldb_lsr2 :
  forall s,
    a64_exec (a64_shift_imm false a64_shift_lsr 3 2 2%N) s =
    a64_set_reg s 3
      (a64_shift_val false a64_shift_lsr (a64_reg s 2) 2%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldb_and :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 3 3 23) s =
    a64_set_reg s 3
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 3) a64_mask32)
        (N.land (a64_reg s 23) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity.
Qed.

Lemma a64_exec_h_ldb_ldrx :
  forall s,
    a64_exec (a64_ldr_x_idx 1 19 3) s =
    a64_set_reg s 1
      (N.land
        (a64_mem s
          (a64_idx_addr true (a64_reg s 19) (a64_reg s 3)))
        a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldb_ubfx4 :
  forall s,
    a64_exec (a64_ubfx false 4 2 0%N 2%N) s =
    a64_set_reg s 4
      (a64_ubfx_val false (a64_reg s 2) 0%N 2%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldb_lsl4 :
  forall s,
    a64_exec (a64_shift_imm false a64_shift_lsl 4 4 3%N) s =
    a64_set_reg s 4
      (a64_shift_val false a64_shift_lsl (a64_reg s 4) 3%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldb_lsr1 :
  forall s,
    a64_exec (a64_shift_reg false a64_shift_lsr 1 1 4) s =
    a64_set_reg s 1
      (a64_shift_val false a64_shift_lsr
        (a64_reg s 1) (a64_reg s 4)).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldb_ubfx1 :
  forall s,
    a64_exec (a64_ubfx false 1 1 0%N 8%N) s =
    a64_set_reg s 1
      (a64_ubfx_val false (a64_reg s 1) 0%N 8%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldb_str :
  forall s,
    a64_exec (a64_str_w_idx 1 21 9) s =
    a64_set_mem s
      (a64_idx_addr false (a64_reg s 21) (a64_reg s 9))
      (N.land (a64_reg s 1) a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_run_h_ldb_program :
  forall bound tn L s rest a r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_ldb_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat r ->
    (a < 16)%nat ->
    (r < 16)%nat ->
    (N.to_nat (a64_h_ldb_index s L a) < bound)%nat ->
    a64_pc (a64_run 12%nat s) = 48%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r (a64_h_ldb_result tn L s a))
      (a64_run 12%nat s) /\
    a64_halted (a64_run 12%nat s) = false /\
    a64_out (a64_run 12%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a r Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hr Hbound.
  set (addr := a64_h_ldb_addr s L a).
  set (lsr2 := a64_h_ldb_shifted s L a).
  set (idx := a64_h_ldb_index s L a).
  set (cell := mem_getN tn (lp_mem L) (N.to_nat idx)).
  set (payload :=
    a64_ubfx_val true (N.land cell a64_mask64) 16%N 32%N).
  set (byteidx := a64_ubfx_val false addr 0%N 2%N).
  set (shiftbits := a64_shift_val false a64_shift_lsl byteidx 3%N).
  set (lsrbyte := a64_shift_val false a64_shift_lsr payload shiftbits).
  set (byteval := a64_ubfx_val false lsrbyte 0%N 8%N).
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_add_reg false false 2 13 11) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsr 3 2 2%N) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 3 3 23) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_ldr_x_idx 1 19 3) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_ubfx true 1 1 16%N 32%N) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_ubfx false 4 2 0%N 2%N) s6) 28%N).
  set (s8 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsl 4 4 3%N) s7) 32%N).
  set (s9 := a64_set_pc
    (a64_exec (a64_shift_reg false a64_shift_lsr 1 1 4) s8) 36%N).
  set (s10 := a64_set_pc
    (a64_exec (a64_ubfx false 1 1 0%N 8%N) s9) 40%N).
  set (s11 := a64_set_pc
    (a64_exec (a64_str_w_idx 1 21 9) s10) 44%N).
  set (s12 := a64_set_pc s11 48%N).
  assert (Hidx_bound : (N.to_nat idx < bound)%nat).
  { unfold idx. exact Hbound. }
  assert (Hk0 : (0 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk10 : (10 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_h_ldb_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s8 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc9 : a64_pc s9 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hpc10 : a64_pc s10 = N.of_nat (4 * 10)%nat) by reflexivity.
  assert (Hpc11 : a64_pc s11 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_ldb_add. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_ldb_and. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_ld_ubfx. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4. exact Hhalt6. }
  assert (Hhalt8 : a64_halted s8 = false).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4. exact Hhalt7. }
  assert (Hhalt9 : a64_halted s9 = false).
  { unfold s9. rewrite a64_exec_h_ldb_lsr1. exact Hhalt8. }
  assert (Hhalt10 : a64_halted s10 = false).
  { unfold s10. rewrite a64_exec_h_ldb_ubfx1. exact Hhalt9. }
  assert (Hhalt11 : a64_halted s11 = false).
  { unfold s11. rewrite a64_exec_h_ldb_str. exact Hhalt10. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ldb_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_ldb_program rest).
  { unfold s2. rewrite a64_exec_h_ldb_add. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_ldb_program rest).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_ldb_program rest).
  { unfold s4. rewrite a64_exec_h_ldb_and. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_ldb_program rest).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_ldb_program rest).
  { unfold s6. rewrite a64_exec_h_ld_ubfx. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_ldb_program rest).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4. exact Hmem6. }
  assert (Hmem8 : a64_mem s8 = a64_program_mem a64_h_ldb_program rest).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4. exact Hmem7. }
  assert (Hmem9 : a64_mem s9 = a64_program_mem a64_h_ldb_program rest).
  { unfold s9. rewrite a64_exec_h_ldb_lsr1. exact Hmem8. }
  assert (Hmem10 : a64_mem s10 = a64_program_mem a64_h_ldb_program rest).
  { unfold s10. rewrite a64_exec_h_ldb_ubfx1. exact Hmem9. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      1%nat s1 (a64_add_reg false false 2 13 11)
      Hk1 eq_refl a64_decode_h_ldb_add
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      2%nat s2 (a64_shift_imm false a64_shift_lsr 3 2 2%N)
      Hk2 eq_refl a64_decode_h_ldb_lsr2
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      3%nat s3 (a64_logic_reg false a64_op_and 3 3 23)
      Hk3 eq_refl a64_decode_h_ldb_and
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      4%nat s4 (a64_ldr_x_idx 1 19 3)
      Hk4 eq_refl a64_decode_h_ldb_ldrx
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      5%nat s5 (a64_ubfx true 1 1 16%N 32%N)
      Hk5 eq_refl a64_decode_h_ld_ubfx
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      6%nat s6 (a64_ubfx false 4 2 0%N 2%N)
      Hk6 eq_refl a64_decode_h_ldb_ubfx4
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      7%nat s7 (a64_shift_imm false a64_shift_lsl 4 4 3%N)
      Hk7 eq_refl a64_decode_h_ldb_lsl4
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw. unfold s8. rewrite Hpc7.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep9 : a64_step s8 = s9).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      8%nat s8 (a64_shift_reg false a64_shift_lsr 1 1 4)
      Hk8 eq_refl a64_decode_h_ldb_lsr1
      Hpc8 Hmem8 Hhalt8 eq_refl) as Hraw.
    rewrite Hraw. unfold s9. rewrite Hpc8.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep10 : a64_step s9 = s10).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      9%nat s9 (a64_ubfx false 1 1 0%N 8%N)
      Hk9 eq_refl a64_decode_h_ldb_ubfx1
      Hpc9 Hmem9 Hhalt9 eq_refl) as Hraw.
    rewrite Hraw. unfold s10. rewrite Hpc9.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep11 : a64_step s10 = s11).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldb_program rest
      10%nat s10 (a64_str_w_idx 1 21 9)
      Hk10 eq_refl a64_decode_h_ldb_str
      Hpc10 Hmem10 Hhalt10 eq_refl) as Hraw.
    rewrite Hraw. unfold s11. rewrite Hpc10.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_ldb_add.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_ldb_and.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_ld_ubfx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate6. }
  assert (Hstate8 : A64GuestStateOk bound tn L s8).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate7. }
  assert (Hstate9 : A64GuestStateOk bound tn L s9).
  { unfold s9. rewrite a64_exec_h_ldb_lsr1.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate8. }
  assert (Hstate10 : A64GuestStateOk bound tn L s10).
  { unfold s10. rewrite a64_exec_h_ldb_ubfx1.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate9. }
  assert (Hreg13_s1 : a64_reg s1 13 =
    N.land (nth a (lp_reg L) 0%N) a64_mask32).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hreg11_s1 : a64_reg s1 11 = a64_reg s 11).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg23_s1 : a64_reg s1 23 = a64_reg s 23).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (HlowA : N.land
    (N.land (nth a (lp_reg L) 0%N) a64_mask32) a64_mask32 =
    N.land (nth a (lp_reg L) 0%N) a64_mask32)
    by apply N_land_mask32_idem.
  assert (Hreg2_s2 : a64_reg s2 2 = addr).
  { unfold s2, addr, a64_h_ldb_addr.
    rewrite a64_exec_h_ldb_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1, Hreg11_s1.
    rewrite HlowA.
    reflexivity. }
  assert (Hreg2_s3 : a64_reg s3 2 = addr).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s2. }
  assert (Hreg2_s4 : a64_reg s4 2 = addr).
  { unfold s4. rewrite a64_exec_h_ldb_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s3. }
  assert (Hreg3_s3 : a64_reg s3 3 = lsr2).
  { unfold s3, lsr2, a64_h_ldb_shifted.
    rewrite a64_exec_h_ldb_lsr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s2. reflexivity. }
  assert (Hreg23_s2 : a64_reg s2 23 = a64_reg s 23).
  { unfold s2. rewrite a64_exec_h_ldb_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg23_s1. }
  assert (Hreg23_s3 : a64_reg s3 23 = a64_reg s 23).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg23_s2. }
  assert (Hreg3_s4 : a64_reg s4 3 = idx).
  { unfold s4, idx, a64_h_ldb_index.
    rewrite a64_exec_h_ldb_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg3_s3, Hreg23_s3.
    unfold lsr2, a64_h_ldb_shifted. reflexivity. }
  assert (Hreg3_s4nat : a64_reg s4 3 = N.of_nat (N.to_nat idx)).
  { rewrite N2Nat.id. exact Hreg3_s4. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_ldb_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s2. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat r).
  { unfold s4. rewrite a64_exec_h_ldb_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat r).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s4. }
  assert (Hreg9_s6 : a64_reg s6 9 = N.of_nat r).
  { unfold s6. rewrite a64_exec_h_ld_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s5. }
  assert (Hreg9_s7 : a64_reg s7 9 = N.of_nat r).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s6. }
  assert (Hreg9_s8 : a64_reg s8 9 = N.of_nat r).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s7. }
  assert (Hreg9_s9 : a64_reg s9 9 = N.of_nat r).
  { unfold s9. rewrite a64_exec_h_ldb_lsr1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s8. }
  assert (Hreg9_s10 : a64_reg s10 9 = N.of_nat r).
  { unfold s10. rewrite a64_exec_h_ldb_ubfx1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s9. }
  assert (Hreg1_s5 : a64_reg s5 1 = N.land cell a64_mask64).
  { unfold s5.
    exact (a64_guest_state_ok_ldr_x_cell bound tn L s4 1 3
      (N.to_nat idx) Hstate4 Hreg3_s4nat Hidx_bound). }
  assert (Hreg2_s5 : a64_reg s5 2 = addr).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s4. }
  assert (Hreg1_s6 : a64_reg s6 1 = payload).
  { unfold s6, payload.
    rewrite a64_exec_h_ld_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s5. reflexivity. }
  assert (Hreg2_s6 : a64_reg s6 2 = addr).
  { unfold s6. rewrite a64_exec_h_ld_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s5. }
  assert (Hreg4_s7 : a64_reg s7 4 = byteidx).
  { unfold s7, byteidx.
    rewrite a64_exec_h_ldb_ubfx4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s6.
    unfold addr, a64_h_ldb_addr. reflexivity. }
  assert (Hreg4_s8 : a64_reg s8 4 = shiftbits).
  { unfold s8, shiftbits.
    rewrite a64_exec_h_ldb_lsl4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg4_s7. reflexivity. }
  assert (Hreg1_s7 : a64_reg s7 1 = payload).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s6. }
  assert (Hreg1_s8 : a64_reg s8 1 = payload).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s7. }
  assert (Hreg1_s9 : a64_reg s9 1 = lsrbyte).
  { unfold s9, lsrbyte.
    rewrite a64_exec_h_ldb_lsr1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s8, Hreg4_s8. reflexivity. }
  assert (Hreg1_s10 : a64_reg s10 1 = byteval).
  { unfold s10, byteval.
    rewrite a64_exec_h_ldb_ubfx1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s9. reflexivity. }
  assert (Hstate_str_exec : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r
      (N.land (a64_reg s10 1) a64_mask32))
    (a64_exec (a64_str_w_idx 1 21 9) s10)).
  { apply (a64_guest_state_ok_str_w_guest_reg
      bound tn L s10 1 r Hb Hstate10 Hreg9_s10 Hr).
    lia. }
  rewrite Hreg1_s10 in Hstate_str_exec.
  assert (Hstate11 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r
      (N.land byteval a64_mask32)) s11).
  { unfold s11. apply a64_guest_state_ok_set_pc. exact Hstate_str_exec. }
  assert (Hbase21_s10 : a64_reg s10 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s10 Hstate10). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s11) (N.of_nat 44%nat) =
    a64_fetch32 (a64_mem s10) (N.of_nat 44%nat)).
  { unfold s11.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 1 21 9) s10))
      (N.of_nat 44%nat) =
      a64_fetch32 (a64_mem s10) (N.of_nat 44%nat)).
    exact (a64_guest_str_w_idx_fetch32_of_nat s10 1 r 44
      ltac:(lia) Hbase21_s10 Hreg9_s10 Hr ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s11) (N.of_nat (4 * 11)%nat) =
    a64_fetch32 (a64_mem s10) (N.of_nat (4 * 11)%nat)).
  { change (a64_fetch32 (a64_mem s11) (N.of_nat 44%nat) =
            a64_fetch32 (a64_mem s10) (N.of_nat 44%nat)).
    exact Hfetch32eq. }
  assert (Hfetch12 : a64_fetch_instr s11 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s11) (N.of_nat (4 * 11)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem10.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk11.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep12 : a64_step s11 = s12).
  { rewrite (a64_step_of_fetch s11 (a64_b 1%N) Hhalt11 Hfetch12).
    cbn [a64_is_control a64_exec].
    rewrite Hpc11.
    assert (Hpc11f : N.of_nat (4 * 11)%nat = 44%N) by reflexivity.
    rewrite Hpc11f, a64_rel_target_h_ldb.
    unfold s12. reflexivity. }
  assert (Hstate12 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r (N.land byteval a64_mask32)) s12).
  { unfold s12. apply a64_guest_state_ok_set_pc. exact Hstate11. }
  assert (Hrun12 : a64_run 12%nat s = s12).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))))))) = s12).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8, Hstep9, Hstep10, Hstep11, Hstep12.
    reflexivity. }
  unfold addr, lsr2, idx, cell, payload, byteidx, shiftbits,
    lsrbyte, byteval in *.
  unfold a64_h_ldb_result, a64_h_ldb_index, a64_h_ldb_shifted,
    a64_h_ldb_addr in *.
  rewrite Hrun12.
  split.
  { unfold s12. reflexivity. }
  split.
  { exact Hstate12. }
  split.
  { unfold s12, s11, s10, s9, s8, s7, s6, s5, s4, s3, s2, s1.
    exact Hhalt. }
  { unfold s12, s11, s10, s9, s8, s7, s6, s5, s4, s3, s2, s1.
    reflexivity. }
Qed.

Definition a64_h_divu_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_cbz_w 14 3%N;
   a64_udiv false 2 13 14;
   a64_b 4%N;
   a64_str_w_idx 31 21 9;
   a64_movz_w 22 3%N 0%nat;
   a64_b 2%N].

Lemma a64_decode_h_divu_cbz :
  a64_decode_word (a64_word (a64_cbz_w 14 3%N)) =
  Some (a64_cbz_w 14 3%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_divu_udiv :
  a64_decode_word (a64_word (a64_udiv false 2 13 14)) =
  Some (a64_udiv false 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_divu_bfin :
  a64_decode_word (a64_word (a64_b 4%N)) =
  Some (a64_b 4%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_divu_strzr :
  a64_decode_word (a64_word (a64_str_w_idx 31 21 9)) =
  Some (a64_str_w_idx 31 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_divu_movz :
  a64_decode_word (a64_word (a64_movz_w 22 3%N 0%nat)) =
  Some (a64_movz_w 22 3%N 0%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_divu_bloop :
  a64_decode_word (a64_word (a64_b 2%N)) =
  Some (a64_b 2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_divu :
  a64_rel_target19 8%N 3%N = 20%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_divu_fin :
  a64_rel_target 16%N 4%N = 32%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_divu_loop :
  a64_rel_target 28%N 2%N = 36%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_divu_cbz :
  forall s,
    a64_exec (a64_cbz_w 14 3%N) s =
    a64_set_pc s
      (if N.eqb (N.land (a64_reg s 14) a64_mask32) 0%N
       then a64_rel_target19 (a64_pc s) 3%N
       else N.add (a64_pc s) 4%N).
Proof.
  intros. unfold a64_exec. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_divu_udiv :
  forall s,
    a64_exec (a64_udiv false 2 13 14) s =
    a64_set_reg s 2
      (a64_udiv_val false (a64_reg s 13) (a64_reg s 14)).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_divu_strzr :
  forall s,
    a64_exec (a64_str_w_idx 31 21 9) s =
    a64_set_mem s
      (a64_idx_addr false (a64_reg s 21) (a64_reg s 9)) 0%N.
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_divu_strzr_reg :
  forall s i,
    a64_reg (a64_exec (a64_str_w_idx 31 21 9) s) i =
    a64_reg s i.
Proof.
  intros. rewrite a64_exec_h_divu_strzr. reflexivity.
Qed.

Lemma a64_exec_h_divu_movz :
  forall s,
    a64_exec (a64_movz_w 22 3%N 0%nat) s =
    a64_set_reg s 22 (N.of_nat 3%nat).
Proof.
  intros.
  unfold a64_exec. cbn zeta.
  change (a64_set_reg s 22
    (a64_shift_imm16 3%N 0%nat a64_mask32) =
    a64_set_reg s 22 (N.of_nat 3%nat)).
  assert (H : a64_shift_imm16 3%N 0%nat a64_mask32 =
    N.of_nat 3%nat) by (vm_compute; reflexivity).
  rewrite H. reflexivity.
Qed.

Lemma a64_N_eqb_zero_false_of_neq :
  forall x,
    x <> 0%N ->
    N.eqb x 0%N = false.
Proof.
  intros x Hx.
  destruct (N.eqb x 0%N) eqn:E.
  - exfalso. apply Hx. apply N.eqb_eq in E. exact E.
  - reflexivity.
Qed.

Lemma a64_guest_state_ok_str_w_guest_zr :
  forall bound tn L s r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r 0%N)
      (a64_exec (a64_str_w_idx 31 21 9) s).
Proof.
  intros bound tn L s r Hb Hstate Hidx Hr.
  destruct Hstate as (H19 & H20 & H22 & Hregs & Hmem).
  destruct Hregs as (H21 & Hlen & Htab).
  assert (Haddr :
    a64_idx_addr false (a64_reg s 21) (a64_reg s 9) =
    a64_guest_reg_addr r).
  { rewrite H21, Hidx. apply a64_guest_reg_idx_addr. exact Hr. }
  assert (Hregs' : A64GuestRegsOk
    (a64_exec (a64_str_w_idx 31 21 9) s)
    (lset_word (lp_reg L) r 0%N)).
  { split.
    - rewrite a64_exec_h_divu_strzr_reg. exact H21.
    - split.
      + rewrite a64_lset_word_length. exact Hlen.
      + intros r' Hr'.
        destruct (Nat.eq_dec r' r) as [-> | Hne].
        * rewrite a64_exec_h_divu_strzr.
          rewrite Haddr.
          rewrite a64_set_mem_same.
          rewrite a64_lset_word_nth_eq.
          -- symmetry. apply N.land_0_l.
          -- rewrite Hlen. exact Hr.
        * rewrite a64_exec_h_divu_strzr.
          rewrite Haddr.
          rewrite a64_set_mem_other.
          -- rewrite (Htab r' Hr').
             rewrite a64_lset_word_nth_neq.
             ++ reflexivity.
             ++ intro H. apply Hne. symmetry. exact H.
          -- intro Heq.
             apply Hne. exact (a64_guest_reg_addr_inj r' r Heq). }
  unfold A64GuestStateOk, a64_guest_lp_set_reg.
  split.
  - rewrite a64_exec_h_divu_strzr_reg. exact H19.
  - split.
    + rewrite a64_exec_h_divu_strzr_reg. exact H20.
    + split.
      * rewrite a64_exec_h_divu_strzr_reg. exact H22.
      * split.
        -- exact Hregs'.
        -- intros a Ha.
           assert (Ha4366 : (a < 4366)%nat).
           { eapply Nat.lt_le_trans; [exact Ha | exact Hb]. }
           assert (Hdisj : a64_guest_cell_addr (N.of_nat a) <>
                           a64_idx_addr false
                             (a64_reg s 21) (a64_reg s 9)).
           { rewrite Haddr.
             intro Heq. symmetry in Heq.
             exact (a64_guest_reg_cell_disjoint r a Hr Ha4366 Heq). }
           rewrite a64_exec_h_divu_strzr.
           rewrite (a64_set_mem_other s
             (a64_idx_addr false (a64_reg s 21) (a64_reg s 9))
             0%N (a64_guest_cell_addr (N.of_nat a)) Hdisj).
           apply Hmem. exact Ha.
Qed.

Lemma a64_guest_str_w_idx_zr_fetch32_of_nat :
  forall s r k,
    (k < 252)%nat ->
    a64_reg s 21 = a64_guest_reg_base ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 31 21 9) s))
      (N.of_nat k) =
    a64_fetch32 (a64_mem s) (N.of_nat k).
Proof.
  intros s r k Hk Hbase Hidx Hr.
  assert (Haddr :
    a64_idx_addr false (a64_reg s 21) (a64_reg s 9) =
    a64_guest_reg_addr r).
  { rewrite Hbase, Hidx. apply a64_guest_reg_idx_addr. exact Hr. }
  assert (Hadd1 : N.add (N.of_nat k) 1%N = N.of_nat (k + 1)%nat) by
    (apply a64_N_of_nat_add1).
  assert (Hadd2 : N.add (N.of_nat k) 2%N = N.of_nat (k + 2)%nat) by
    (apply a64_N_of_nat_add2).
  assert (Hadd3 : N.add (N.of_nat k) 3%N = N.of_nat (k + 3)%nat) by
    (apply a64_N_of_nat_add3).
  unfold a64_fetch32, a64_byte.
  rewrite Hadd1, Hadd2, Hadd3.
  rewrite a64_exec_h_divu_strzr, Haddr.
  assert (Hne0 : N.of_nat k <> a64_guest_reg_addr r).
  { intro Hq. exact (a64_guest_reg_addr_neq_small r k ltac:(lia)
      (eq_sym Hq)). }
  assert (Hne1 : N.of_nat (k + 1)%nat <> a64_guest_reg_addr r).
  { intro Hq. exact (a64_guest_reg_addr_neq_small r (k + 1)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne2 : N.of_nat (k + 2)%nat <> a64_guest_reg_addr r).
  { intro Hq. exact (a64_guest_reg_addr_neq_small r (k + 2)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne3 : N.of_nat (k + 3)%nat <> a64_guest_reg_addr r).
  { intro Hq. exact (a64_guest_reg_addr_neq_small r (k + 3)%nat
      ltac:(lia) (eq_sym Hq)). }
  rewrite (a64_set_mem_other s (a64_guest_reg_addr r) 0%N
    (N.of_nat k) Hne0).
  rewrite (a64_set_mem_other s (a64_guest_reg_addr r) 0%N
    (N.of_nat (k + 1)%nat) Hne1).
  rewrite (a64_set_mem_other s (a64_guest_reg_addr r) 0%N
    (N.of_nat (k + 2)%nat) Hne2).
  rewrite (a64_set_mem_other s (a64_guest_reg_addr r) 0%N
    (N.of_nat (k + 3)%nat) Hne3).
  reflexivity.
Qed.

Lemma a64_guest_str_w_idx_zr_fetch_program_nth :
  forall is rest s r k,
    (4 * k + 3 < 252)%nat ->
    (k < length is)%nat ->
    a64_mem s = a64_program_mem is rest ->
    a64_reg s 21 = a64_guest_reg_base ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 31 21 9) s))
      (N.of_nat (4 * k)) =
    N.land (a64_word (nth k is a64_nop)) a64_mask32.
Proof.
  intros is rest s r k Hsmall Hlen Hmem Hbase Hidx Hr.
  rewrite (a64_guest_str_w_idx_zr_fetch32_of_nat s r (4 * k)
    ltac:(lia) Hbase Hidx Hr).
  rewrite Hmem.
  unfold a64_program_mem.
  apply a64_fetch32_program_nth. exact Hlen.
Qed.

Lemma a64_run_h_divu_nz :
  forall bound tn L s rest a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_divu_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    (N.land (nth b (lp_reg L) 0%N) a64_mask32 <> 0%N) ->
    a64_pc (a64_run 5%nat s) = 32%N /\
    A64GuestStateOk bound tn L (a64_run 5%nat s) /\
    a64_reg (a64_run 5%nat s) 2 =
      a64_udiv_val false
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Ha Hb Hne.
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (lowB := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  assert (HneB : lowB <> 0%N) by exact Hne.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_udiv false 2 13 14) s3) 16%N).
  set (s5 := a64_set_pc s4 32%N).
  assert (Hk0 : (0 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_divu_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_divu_program rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_divu_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_divu_udiv. exact Hhalt3. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_divu_program rest).
  { unfold s4. rewrite a64_exec_h_divu_udiv. exact Hmem3. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_divu_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_divu_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx12. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = lowB).
  { unfold s2, lowB.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hidx12_s1 Hb). }
  assert (Hreg14_s2m :
    N.land (a64_reg s2 14) a64_mask32 = lowB).
  { rewrite Hreg14_s2. unfold lowB. apply N_land_mask32_idem. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_divu_program rest
      2%nat s2 (a64_cbz_w 14 3%N)
      Hk2 eq_refl a64_decode_h_divu_cbz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_divu_cbz, Hreg14_s2m.
    rewrite (a64_N_eqb_zero_false_of_neq lowB HneB).
    change (a64_set_pc s2 (N.add (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    cbn [N.add].
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hreg13_s3 : a64_reg s3 13 = lowA).
  { unfold s3. exact Hreg13_s2. }
  assert (Hreg14_s3 : a64_reg s3 14 = lowB).
  { unfold s3. exact Hreg14_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_divu_program rest
      3%nat s3 (a64_udiv false 2 13 14)
      Hk3 eq_refl a64_decode_h_divu_udiv
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_divu_udiv.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hreg2_s4 : a64_reg s4 2 =
    a64_udiv_val false lowA lowB).
  { unfold s4. rewrite a64_exec_h_divu_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s3, Hreg14_s3. reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_control a64_h_divu_program rest
      4%nat s4 (a64_b 4%N)
      Hk4 eq_refl a64_decode_h_divu_bfin
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5, a64_exec.
    rewrite Hpc4.
    assert (Hpc4f : N.of_nat (4 * 4)%nat = 16%N) by reflexivity.
    rewrite Hpc4f, a64_rel_target_h_divu_fin.
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  rewrite Hrun5.
  unfold lowA, lowB in *.
  split.
  { unfold s5. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { unfold s5, s4.
    change (a64_reg s4 2 =
      a64_udiv_val false
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)
        (N.land (nth b (lp_reg L) 0%N) a64_mask32)).
    exact Hreg2_s4. }
  split.
  { unfold s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_divu_z :
  forall bound tn L s rest a b r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_divu_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    a64_reg s 9 = N.of_nat r ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    (r < 16)%nat ->
    (N.land (nth b (lp_reg L) 0%N) a64_mask32 = 0%N) ->
    a64_pc (a64_run 6%nat s) = 36%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_k
        (a64_guest_lp_set_reg L r 0%N) 3%nat)
      (a64_run 6%nat s) /\
    a64_halted (a64_run 6%nat s) = false /\
    a64_out (a64_run 6%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b r Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Hidx9 Ha Hbreg Hr HlowB0.
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (lowB := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  assert (HlowB0' : lowB = 0%N) by (unfold lowB; exact HlowB0).
  set (Lreg := a64_guest_lp_set_reg L r 0%N).
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc s2 20%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_str_w_idx 31 21 9) s3) 24%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_movz_w 22 3%N 0%nat) s4) 28%N).
  set (s6 := a64_set_pc s5 36%N).
  assert (Hk0 : (0 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_divu_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_divu_strzr. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_divu_movz. exact Hhalt4. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_divu_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_divu_program rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_divu_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem_s4 :
    a64_mem s4 = a64_mem (a64_exec (a64_str_w_idx 31 21 9) s3)).
  { unfold s4. reflexivity. }
  assert (Hmem_s5 :
    a64_mem s5 = a64_mem (a64_exec (a64_str_w_idx 31 21 9) s3)).
  { unfold s5. rewrite a64_exec_h_divu_movz. exact Hmem_s4. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_divu_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_divu_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx12. }
  assert (Hidx9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx9. }
  assert (Hreg14_s2 : a64_reg s2 14 = lowB).
  { unfold s2, lowB.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hidx12_s1 Hbreg). }
  assert (Hreg14_s2m :
    N.land (a64_reg s2 14) a64_mask32 = lowB).
  { rewrite Hreg14_s2. unfold lowB. apply N_land_mask32_idem. }
  assert (Hidx9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx9_s1. }
  assert (HcondT : N.eqb lowB 0%N = true).
  { rewrite HlowB0'. apply N.eqb_eq. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_divu_program rest
      2%nat s2 (a64_cbz_w 14 3%N)
      Hk2 eq_refl a64_decode_h_divu_cbz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_divu_cbz, Hreg14_s2m, HcondT.
    change (a64_set_pc s2 (a64_rel_target19 (a64_pc s2) 3%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target19_h_divu.
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hidx9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. exact Hidx9_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_divu_program rest
      5%nat s3 (a64_str_w_idx 31 21 9)
      Hk5 eq_refl a64_decode_h_divu_strzr
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate_str : A64GuestStateOk bound tn Lreg
    (a64_exec (a64_str_w_idx 31 21 9) s3)).
  { unfold Lreg.
    exact (a64_guest_state_ok_str_w_guest_zr
      bound tn L s3 r Hb Hstate3 Hidx9_s3 Hr). }
  assert (Hstate4 : A64GuestStateOk bound tn Lreg s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hbase21_s3 : a64_reg s3 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s3 Hstate3). }
  assert (Hfetch5 :
    a64_fetch_instr s4 = Some (a64_movz_w 22 3%N 0%nat)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s4) (N.of_nat (4 * 6)%nat)) =
      Some (a64_movz_w 22 3%N 0%nat)).
    rewrite Hmem_s4.
    rewrite (a64_guest_str_w_idx_zr_fetch_program_nth
      a64_h_divu_program rest s3 r 6 ltac:(lia) Hk6 Hmem3
      Hbase21_s3 Hidx9_s3 Hr).
    change (a64_decode_word
      (N.land (a64_word (a64_movz_w 22 3%N 0%nat)) a64_mask32) =
      Some (a64_movz_w 22 3%N 0%nat)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_divu_movz. }
  assert (Hstep5 : a64_step s4 = s5).
  { rewrite (a64_step_of_fetch s4 (a64_movz_w 22 3%N 0%nat)
      Hhalt4 Hfetch5).
    cbn [a64_is_control].
    unfold s5. rewrite a64_exec_h_divu_movz, Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5_exec : A64GuestStateOk bound tn
    (a64_guest_lp_set_k Lreg 3%nat)
    (a64_exec (a64_movz_w 22 3%N 0%nat) s4)).
  { rewrite a64_exec_h_divu_movz.
    exact (a64_guest_state_ok_set_flag_reg
      bound tn Lreg s4 3%nat Hstate4). }
  assert (Hstate5 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k Lreg 3%nat) s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate5_exec. }
  assert (Hfetch6 : a64_fetch_instr s5 = Some (a64_b 2%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s5) (N.of_nat (4 * 7)%nat)) =
      Some (a64_b 2%N)).
    rewrite Hmem_s5.
    rewrite (a64_guest_str_w_idx_zr_fetch_program_nth
      a64_h_divu_program rest s3 r 7 ltac:(lia) Hk7 Hmem3
      Hbase21_s3 Hidx9_s3 Hr).
    change (a64_decode_word
      (N.land (a64_word (a64_b 2%N)) a64_mask32) =
      Some (a64_b 2%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_divu_bloop. }
  assert (Hstep6 : a64_step s5 = s6).
  { rewrite (a64_step_of_fetch s5 (a64_b 2%N) Hhalt5 Hfetch6).
    cbn [a64_is_control a64_exec].
    rewrite Hpc5.
    assert (Hpc5f : N.of_nat (4 * 7)%nat = 28%N) by reflexivity.
    rewrite Hpc5f, a64_rel_target_h_divu_loop.
    unfold s6. reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k Lreg 3%nat) s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate5. }
  assert (Hrun6 : a64_run 6%nat s = s6).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))) = s6).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6.
    reflexivity. }
  unfold lowA, lowB, Lreg in *.
  rewrite Hrun6.
  split.
  { unfold s6. reflexivity. }
  split.
  { exact Hstate6. }
  split.
  { unfold s6. exact Hhalt5. }
  { unfold s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_modu_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_cbz_w 14 4%N;
   a64_udiv false 3 13 14;
   a64_msub false 2 3 14 13;
   a64_b 4%N;
   a64_str_w_idx 13 21 9;
   a64_movz_w 22 3%N 0%nat;
   a64_b 2%N].

Lemma a64_decode_h_modu_cbz :
  a64_decode_word (a64_word (a64_cbz_w 14 4%N)) =
  Some (a64_cbz_w 14 4%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_modu_udiv :
  a64_decode_word (a64_word (a64_udiv false 3 13 14)) =
  Some (a64_udiv false 3 13 14).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_modu_msub :
  a64_decode_word (a64_word (a64_msub false 2 3 14 13)) =
  Some (a64_msub false 2 3 14 13).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_modu :
  a64_rel_target19 8%N 4%N = 24%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_modu_fin :
  a64_rel_target 20%N 4%N = 36%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_modu_loop :
  a64_rel_target 32%N 2%N = 40%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_modu_cbz :
  forall s,
    a64_exec (a64_cbz_w 14 4%N) s =
    a64_set_pc s
      (if N.eqb (N.land (a64_reg s 14) a64_mask32) 0%N
       then a64_rel_target19 (a64_pc s) 4%N
       else N.add (a64_pc s) 4%N).
Proof.
  intros. unfold a64_exec. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_modu_udiv :
  forall s,
    a64_exec (a64_udiv false 3 13 14) s =
    a64_set_reg s 3
      (a64_udiv_val false (a64_reg s 13) (a64_reg s 14)).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_modu_msub :
  forall s,
    a64_exec (a64_msub false 2 3 14 13) s =
    a64_set_reg s 2
      (a64_msub_val false
        (a64_reg s 3) (a64_reg s 14) (a64_reg s 13)).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_modu_str :
  forall s,
    a64_exec (a64_str_w_idx 13 21 9) s =
    a64_set_mem s
      (a64_idx_addr false (a64_reg s 21) (a64_reg s 9))
      (N.land (a64_reg s 13) a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_run_h_modu_nz :
  forall bound tn L s rest a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_modu_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    (N.land (nth b (lp_reg L) 0%N) a64_mask32 <> 0%N) ->
    a64_pc (a64_run 6%nat s) = 36%N /\
    A64GuestStateOk bound tn L (a64_run 6%nat s) /\
    a64_reg (a64_run 6%nat s) 2 =
      a64_msub_val false
        (a64_udiv_val false
          (N.land (nth a (lp_reg L) 0%N) a64_mask32)
          (N.land (nth b (lp_reg L) 0%N) a64_mask32))
        (N.land (nth b (lp_reg L) 0%N) a64_mask32)
        (N.land (nth a (lp_reg L) 0%N) a64_mask32) /\
    a64_halted (a64_run 6%nat s) = false /\
    a64_out (a64_run 6%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Ha Hb Hne.
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (lowB := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  assert (HneB : lowB <> 0%N) by exact Hne.
  set (q := a64_udiv_val false lowA lowB).
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_udiv false 3 13 14) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_msub false 2 3 14 13) s4) 20%N).
  set (s6 := a64_set_pc s5 36%N).
  assert (Hk0 : (0 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_modu_udiv. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_modu_msub. exact Hhalt4. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_modu_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_modu_program rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_modu_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_modu_program rest).
  { unfold s4. rewrite a64_exec_h_modu_udiv. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_modu_program rest).
  { unfold s5. rewrite a64_exec_h_modu_msub. exact Hmem4. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_modu_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_modu_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx12. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = lowB).
  { unfold s2, lowB.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hidx12_s1 Hb). }
  assert (Hreg14_s2m :
    N.land (a64_reg s2 14) a64_mask32 = lowB).
  { rewrite Hreg14_s2. unfold lowB. apply N_land_mask32_idem. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_modu_program rest
      2%nat s2 (a64_cbz_w 14 4%N)
      Hk2 eq_refl a64_decode_h_modu_cbz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_modu_cbz, Hreg14_s2m.
    rewrite (a64_N_eqb_zero_false_of_neq lowB HneB).
    change (a64_set_pc s2 (N.add (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    cbn [N.add].
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hreg13_s3 : a64_reg s3 13 = lowA).
  { unfold s3. exact Hreg13_s2. }
  assert (Hreg14_s3 : a64_reg s3 14 = lowB).
  { unfold s3. exact Hreg14_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_modu_program rest
      3%nat s3 (a64_udiv false 3 13 14)
      Hk3 eq_refl a64_decode_h_modu_udiv
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_modu_udiv.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hreg3_s4 : a64_reg s4 3 = q).
  { unfold s4, q. rewrite a64_exec_h_modu_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s3, Hreg14_s3. reflexivity. }
  assert (Hreg13_s4 : a64_reg s4 13 = lowA).
  { unfold s4. rewrite a64_exec_h_modu_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s3. }
  assert (Hreg14_s4 : a64_reg s4 14 = lowB).
  { unfold s4. rewrite a64_exec_h_modu_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s3. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_modu_program rest
      4%nat s4 (a64_msub false 2 3 14 13)
      Hk4 eq_refl a64_decode_h_modu_msub
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_modu_msub.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg2_s5 : a64_reg s5 2 =
    a64_msub_val false q lowB lowA).
  { unfold s5. rewrite a64_exec_h_modu_msub.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg3_s4, Hreg14_s4, Hreg13_s4. reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_control a64_h_modu_program rest
      5%nat s5 (a64_b 4%N)
      Hk5 eq_refl a64_decode_h_divu_bfin
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6, a64_exec.
    rewrite Hpc5.
    assert (Hpc5f : N.of_nat (4 * 5)%nat = 20%N) by reflexivity.
    rewrite Hpc5f, a64_rel_target_h_modu_fin.
    reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate5. }
  assert (Hrun6 : a64_run 6%nat s = s6).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))) = s6).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6.
    reflexivity. }
  rewrite Hrun6.
  unfold lowA, lowB, q in *.
  split.
  { unfold s6. reflexivity. }
  split.
  { exact Hstate6. }
  split.
  { unfold s6, s5.
    change (a64_reg s5 2 =
      a64_msub_val false
        (a64_udiv_val false
          (N.land (nth a (lp_reg L) 0%N) a64_mask32)
          (N.land (nth b (lp_reg L) 0%N) a64_mask32))
        (N.land (nth b (lp_reg L) 0%N) a64_mask32)
        (N.land (nth a (lp_reg L) 0%N) a64_mask32)).
    exact Hreg2_s5. }
  split.
  { unfold s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_modu_z :
  forall bound tn L s rest a b r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_modu_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    a64_reg s 9 = N.of_nat r ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    (r < 16)%nat ->
    (N.land (nth b (lp_reg L) 0%N) a64_mask32 = 0%N) ->
    a64_pc (a64_run 6%nat s) = 40%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_k
        (a64_guest_lp_set_reg L r
          (N.land (nth a (lp_reg L) 0%N) a64_mask32))
        3%nat)
      (a64_run 6%nat s) /\
    a64_halted (a64_run 6%nat s) = false /\
    a64_out (a64_run 6%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b r Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Hidx9 Ha Hbreg Hr HlowB0.
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (lowB := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  assert (HlowB0' : lowB = 0%N) by (unfold lowB; exact HlowB0).
  set (Lreg := a64_guest_lp_set_reg L r lowA).
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc s2 24%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_str_w_idx 13 21 9) s3) 28%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_movz_w 22 3%N 0%nat) s4) 32%N).
  set (s6 := a64_set_pc s5 40%N).
  assert (Hk0 : (0 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_modu_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_modu_str. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_divu_movz. exact Hhalt4. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_modu_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_modu_program rest).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_modu_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem_s4 :
    a64_mem s4 = a64_mem (a64_exec (a64_str_w_idx 13 21 9) s3)).
  { unfold s4. reflexivity. }
  assert (Hmem_s5 :
    a64_mem s5 = a64_mem (a64_exec (a64_str_w_idx 13 21 9) s3)).
  { unfold s5. rewrite a64_exec_h_divu_movz. exact Hmem_s4. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_modu_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_modu_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_addsub_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx12. }
  assert (Hidx9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx9. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = lowB).
  { unfold s2, lowB.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hidx12_s1 Hbreg). }
  assert (Hreg14_s2m :
    N.land (a64_reg s2 14) a64_mask32 = lowB).
  { rewrite Hreg14_s2. unfold lowB. apply N_land_mask32_idem. }
  assert (Hidx9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hidx9_s1. }
  assert (HcondT : N.eqb lowB 0%N = true).
  { rewrite HlowB0'. apply N.eqb_eq. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_modu_program rest
      2%nat s2 (a64_cbz_w 14 4%N)
      Hk2 eq_refl a64_decode_h_modu_cbz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_modu_cbz, Hreg14_s2m, HcondT.
    change (a64_set_pc s2 (a64_rel_target19 (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target19_h_modu.
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hidx9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. exact Hidx9_s2. }
  assert (Hreg13_s3 : a64_reg s3 13 = lowA).
  { unfold s3. exact Hreg13_s2. }
  assert (HlowA_id : N.land lowA a64_mask32 = lowA).
  { unfold lowA. apply N_land_mask32_idem. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_modu_program rest
      6%nat s3 (a64_str_w_idx 13 21 9)
      Hk6 eq_refl a64_decode_h_movhi_str
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate_str_raw :=
    a64_guest_state_ok_str_w_guest_reg bound tn L s3 13 r
      Hb Hstate3 Hidx9_s3 Hr ltac:(lia)).
  rewrite Hreg13_s3, HlowA_id in Hstate_str_raw.
  assert (Hstate_str : A64GuestStateOk bound tn Lreg
    (a64_exec (a64_str_w_idx 13 21 9) s3)).
  { unfold Lreg. exact Hstate_str_raw. }
  assert (Hstate4 : A64GuestStateOk bound tn Lreg s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hbase21_s3 : a64_reg s3 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s3 Hstate3). }
  assert (Hfetch5 :
    a64_fetch_instr s4 = Some (a64_movz_w 22 3%N 0%nat)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s4) (N.of_nat (4 * 7)%nat)) =
      Some (a64_movz_w 22 3%N 0%nat)).
    rewrite Hmem_s4.
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_h_modu_program rest s3 13 r 7 ltac:(lia) Hk7 Hmem3
      Hbase21_s3 Hidx9_s3 Hr ltac:(lia)).
    change (a64_decode_word
      (N.land (a64_word (a64_movz_w 22 3%N 0%nat)) a64_mask32) =
      Some (a64_movz_w 22 3%N 0%nat)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_divu_movz. }
  assert (Hstep5 : a64_step s4 = s5).
  { rewrite (a64_step_of_fetch s4 (a64_movz_w 22 3%N 0%nat)
      Hhalt4 Hfetch5).
    cbn [a64_is_control].
    unfold s5. rewrite a64_exec_h_divu_movz, Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5_exec : A64GuestStateOk bound tn
    (a64_guest_lp_set_k Lreg 3%nat)
    (a64_exec (a64_movz_w 22 3%N 0%nat) s4)).
  { rewrite a64_exec_h_divu_movz.
    exact (a64_guest_state_ok_set_flag_reg
      bound tn Lreg s4 3%nat Hstate4). }
  assert (Hstate5 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k Lreg 3%nat) s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate5_exec. }
  assert (Hfetch6 : a64_fetch_instr s5 = Some (a64_b 2%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s5) (N.of_nat (4 * 8)%nat)) =
      Some (a64_b 2%N)).
    rewrite Hmem_s5.
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_h_modu_program rest s3 13 r 8 ltac:(lia) Hk8 Hmem3
      Hbase21_s3 Hidx9_s3 Hr ltac:(lia)).
    change (a64_decode_word
      (N.land (a64_word (a64_b 2%N)) a64_mask32) =
      Some (a64_b 2%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_divu_bloop. }
  assert (Hstep6 : a64_step s5 = s6).
  { rewrite (a64_step_of_fetch s5 (a64_b 2%N) Hhalt5 Hfetch6).
    cbn [a64_is_control a64_exec].
    rewrite Hpc5.
    assert (Hpc5f : N.of_nat (4 * 8)%nat = 32%N) by reflexivity.
    rewrite Hpc5f, a64_rel_target_h_modu_loop.
    unfold s6. reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn
    (a64_guest_lp_set_k Lreg 3%nat) s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate5. }
  assert (Hrun6 : a64_run 6%nat s = s6).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))) = s6).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6.
    reflexivity. }
  unfold lowA, lowB, Lreg in *.
  rewrite Hrun6.
  split.
  { unfold s6. reflexivity. }
  split.
  { exact Hstate6. }
  split.
  { unfold s6. exact Hhalt5. }
  { unfold s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_dispq_value : N :=
  N.land
    (a64_logic_eval a64_op_orr
      (N.land (a64_shift_imm16 3%N 1 a64_mask32) a64_mask32)
      (N.land (a64_shift_imm16 0x1950%N 0 a64_mask32) a64_mask32))
    a64_mask32.

Definition a64_h_dispq_program : list A64Instr :=
  [a64_movz_w 2 3%N 1%nat;
   a64_movz_w 3 0x1950%N 0%nat;
   a64_logic_reg false a64_op_orr 2 2 3;
   a64_str_w_idx 2 21 9;
   a64_b 1%N].

Lemma a64_decode_h_dispq_movz2 :
  a64_decode_word (a64_word (a64_movz_w 2 3%N 1%nat)) =
  Some (a64_movz_w 2 3%N 1%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_dispq_movz3 :
  a64_decode_word (a64_word (a64_movz_w 3 0x1950%N 0%nat)) =
  Some (a64_movz_w 3 0x1950%N 0%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_dispq_orr :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_orr 2 2 3)) =
  Some (a64_logic_reg false a64_op_orr 2 2 3).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_dispq_str :
  a64_decode_word (a64_word (a64_str_w_idx 2 21 9)) =
  Some (a64_str_w_idx 2 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_dispq :
  a64_rel_target 16%N 1%N = 20%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_dispq_movz2 :
  forall s,
    a64_exec (a64_movz_w 2 3%N 1%nat) s =
    a64_set_reg s 2 (a64_shift_imm16 3%N 1 a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_dispq_movz3 :
  forall s,
    a64_exec (a64_movz_w 3 0x1950%N 0%nat) s =
    a64_set_reg s 3 (a64_shift_imm16 0x1950%N 0 a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_dispq_orr :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 2 2 3) s =
    a64_set_reg s 2
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 2) a64_mask32)
        (N.land (a64_reg s 3) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity.
Qed.

Lemma a64_exec_h_dispq_str :
  forall s,
    a64_exec (a64_str_w_idx 2 21 9) s =
    a64_set_mem s
      (a64_idx_addr false (a64_reg s 21) (a64_reg s 9))
      (N.land (a64_reg s 2) a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_run_h_dispq_program :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_dispq_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_pc (a64_run 5%nat s) = 20%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r a64_h_dispq_value)
      (a64_run 5%nat s) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt Hidx9 Hr.
  set (s1 := a64_set_pc
    (a64_exec (a64_movz_w 2 3%N 1%nat) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_movz_w 3 0x1950%N 0%nat) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 2 2 3) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_str_w_idx 2 21 9) s3) 16%N).
  set (s5 := a64_set_pc s4 20%N).
  assert (Hk0 : (0 < length a64_h_dispq_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_dispq_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_dispq_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_dispq_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_dispq_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_dispq_movz2. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_dispq_movz3. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_dispq_orr. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_dispq_str. exact Hhalt3. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_dispq_program rest).
  { unfold s1. rewrite a64_exec_h_dispq_movz2. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_dispq_program rest).
  { unfold s2. rewrite a64_exec_h_dispq_movz3. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_dispq_program rest).
  { unfold s3. rewrite a64_exec_h_dispq_orr. exact Hmem2. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispq_program rest
      0%nat s (a64_movz_w 2 3%N 1%nat)
      Hk0 eq_refl a64_decode_h_dispq_movz2
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispq_program rest
      1%nat s1 (a64_movz_w 3 0x1950%N 0%nat)
      Hk1 eq_refl a64_decode_h_dispq_movz3
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispq_program rest
      2%nat s2 (a64_logic_reg false a64_op_orr 2 2 3)
      Hk2 eq_refl a64_decode_h_dispq_orr
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispq_program rest
      3%nat s3 (a64_str_w_idx 2 21 9)
      Hk3 eq_refl a64_decode_h_dispq_str
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_dispq_movz2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_dispq_movz3.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_dispq_orr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hreg2_s1 : a64_reg s1 2 =
    a64_shift_imm16 3%N 1 a64_mask32).
  { unfold s1. rewrite a64_exec_h_dispq_movz2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg2_s2 : a64_reg s2 2 =
    a64_shift_imm16 3%N 1 a64_mask32).
  { unfold s2. rewrite a64_exec_h_dispq_movz3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s1. }
  assert (Hreg3_s2 : a64_reg s2 3 =
    a64_shift_imm16 0x1950%N 0 a64_mask32).
  { unfold s2. rewrite a64_exec_h_dispq_movz3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg2_s3 : a64_reg s3 2 =
    a64_logic_eval a64_op_orr
      (N.land (a64_shift_imm16 3%N 1 a64_mask32) a64_mask32)
      (N.land (a64_shift_imm16 0x1950%N 0 a64_mask32) a64_mask32)).
  { unfold s3. rewrite a64_exec_h_dispq_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s2, Hreg3_s2. reflexivity. }
  assert (Hidx9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_dispq_movz2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hidx9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_dispq_movz3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9_s1. }
  assert (Hidx9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. rewrite a64_exec_h_dispq_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9_s2. }
  assert (Hstate_str_raw :=
    a64_guest_state_ok_str_w_guest_reg bound tn L s3 2 r
      Hb Hstate3 Hidx9_s3 Hr ltac:(lia)).
  rewrite Hreg2_s3 in Hstate_str_raw.
  assert (Hstate4 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r a64_h_dispq_value) s4).
  { unfold s4, a64_h_dispq_value.
    apply a64_guest_state_ok_set_pc. exact Hstate_str_raw. }
  assert (Hbase21_s3 : a64_reg s3 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s3 Hstate3). }
  assert (Hfetch5 : a64_fetch_instr s4 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s4) (N.of_nat (4 * 4)%nat)) =
      Some (a64_b 1%N)).
    change (a64_decode_word
      (a64_fetch32
        (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s3))
        (N.of_nat (4 * 4)%nat)) =
      Some (a64_b 1%N)).
    rewrite (a64_guest_str_w_idx_fetch_program_nth
      a64_h_dispq_program rest s3 2 r 4 ltac:(lia) Hk4 Hmem3
      Hbase21_s3 Hidx9_s3 Hr ltac:(lia)).
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep5 : a64_step s4 = s5).
  { rewrite (a64_step_of_fetch s4 (a64_b 1%N) Hhalt4 Hfetch5).
    cbn [a64_is_control a64_exec].
    rewrite Hpc4.
    assert (Hpc4f : N.of_nat (4 * 4)%nat = 16%N) by reflexivity.
    rewrite Hpc4f, a64_rel_target_h_dispq.
    unfold s5. reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r a64_h_dispq_value) s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  rewrite Hrun5.
  split.
  { unfold s5. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { unfold s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s5, s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_stb_result
    (tn : nat) (L : LPState) (s : A64State) (a d : nat) : N :=
  let addr := a64_h_ldb_addr s L a in
  let idx := a64_h_ldb_index s L a in
  let cell := mem_getN tn (lp_mem L) (N.to_nat idx) in
  let payload :=
    a64_ubfx_val true (N.land cell a64_mask64) 16%N 32%N in
  let byteidx := a64_ubfx_val false addr 0%N 2%N in
  let shift := a64_shift_val false a64_shift_lsl byteidx 3%N in
  let mask0 := a64_shift_imm16 255%N 0%nat a64_mask32 in
  let mask := a64_shift_val false a64_shift_lsl mask0 shift in
  let cleared :=
    a64_logic_shift_val false a64_op_and true
      payload mask a64_shift_lsl 0%N in
  let gval := N.land (nth d (lp_reg L) 0%N) a64_mask32 in
  let lowbyte := a64_ubfx_val false gval 0%N 8%N in
  let byte := a64_shift_val false a64_shift_lsl lowbyte shift in
  let inserted :=
    a64_logic_eval a64_op_orr
      (N.land cleared a64_mask32) (N.land byte a64_mask32) in
  let head :=
    a64_insert_imm16
      (a64_shift_imm16 0x7FF8%N 3%nat a64_mask64)
      0xF87F%N 0%nat a64_mask64 in
  let word :=
    a64_logic_shift_val true a64_op_orr false
      head inserted a64_shift_lsl 16%N in
  N.land word a64_mask64.

Definition a64_h_stb_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_add_reg false false 2 13 11;
   a64_shift_imm false a64_shift_lsr 3 2 2%N;
   a64_logic_reg false a64_op_and 3 3 23;
   a64_ldr_x_idx 1 19 3;
   a64_ubfx true 1 1 16%N 32%N;
   a64_ubfx false 4 2 0%N 2%N;
   a64_shift_imm false a64_shift_lsl 4 4 3%N;
   a64_movz_w 5 255%N 0%nat;
   a64_shift_reg false a64_shift_lsl 5 5 4;
   a64_logic_shift false a64_op_and true 1 1 5 a64_shift_lsl 0%N;
   a64_ldr_w_idx 6 21 9;
   a64_ubfx false 6 6 0%N 8%N;
   a64_shift_reg false a64_shift_lsl 6 6 4;
   a64_logic_reg false a64_op_orr 1 1 6;
   a64_movz_x 7 0x7FF8%N 3%nat;
   a64_movk_x 7 0xF87F%N 0%nat;
   a64_logic_shift true a64_op_orr false 7 7 1 a64_shift_lsl 16%N;
   a64_str_x_idx 7 19 3;
   a64_b 1%N].

Lemma a64_decode_h_stb_movz5 :
  a64_decode_word (a64_word (a64_movz_w 5 255%N 0%nat)) = Some (a64_movz_w 5 255%N 0%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_lsl5 :
  a64_decode_word (a64_word (a64_shift_reg false a64_shift_lsl 5 5 4)) = Some (a64_shift_reg false a64_shift_lsl 5 5 4).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_bic :
  a64_decode_word (a64_word (a64_logic_shift false a64_op_and true 1 1 5 a64_shift_lsl 0%N)) = Some (a64_logic_shift false a64_op_and true 1 1 5 a64_shift_lsl 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_ldr6 :
  a64_decode_word (a64_word (a64_ldr_w_idx 6 21 9)) = Some (a64_ldr_w_idx 6 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_ubfx6 :
  a64_decode_word (a64_word (a64_ubfx false 6 6 0%N 8%N)) = Some (a64_ubfx false 6 6 0%N 8%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_lsl6 :
  a64_decode_word (a64_word (a64_shift_reg false a64_shift_lsl 6 6 4)) = Some (a64_shift_reg false a64_shift_lsl 6 6 4).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_orr1 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_orr 1 1 6)) = Some (a64_logic_reg false a64_op_orr 1 1 6).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_movz7 :
  a64_decode_word (a64_word (a64_movz_x 7 0x7FF8%N 3%nat)) = Some (a64_movz_x 7 0x7FF8%N 3%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_movk7 :
  a64_decode_word (a64_word (a64_movk_x 7 0xF87F%N 0%nat)) = Some (a64_movk_x 7 0xF87F%N 0%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_orr7 :
  a64_decode_word (a64_word (a64_logic_shift true a64_op_orr false 7 7 1 a64_shift_lsl 16%N)) = Some (a64_logic_shift true a64_op_orr false 7 7 1 a64_shift_lsl 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stb_str7 :
  a64_decode_word (a64_word (a64_str_x_idx 7 19 3)) = Some (a64_str_x_idx 7 19 3).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_stb :
  a64_rel_target 76%N 1%N = 80%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_stb_movz5 :
  forall s,
    a64_exec (a64_movz_w 5 255%N 0%nat) s =
    a64_set_reg s 5 (a64_shift_imm16 255%N 0%nat a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stb_lsl5 :
  forall s,
    a64_exec (a64_shift_reg false a64_shift_lsl 5 5 4) s =
    a64_set_reg s 5
      (a64_shift_val false a64_shift_lsl
        (a64_reg s 5) (a64_reg s 4)).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stb_bic :
  forall s,
    a64_exec
      (a64_logic_shift false a64_op_and true 1 1 5
        a64_shift_lsl 0%N) s =
    a64_set_reg s 1
      (a64_logic_shift_val false a64_op_and true
        (a64_reg s 1) (a64_reg s 5) a64_shift_lsl 0%N).
Proof. intros. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity. Qed.

Lemma a64_exec_h_stb_ldr6 :
  forall s,
    a64_exec (a64_ldr_w_idx 6 21 9) s =
    a64_set_reg s 6
      (N.land
        (a64_mem s
          (a64_idx_addr false (a64_reg s 21) (a64_reg s 9)))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stb_ubfx6 :
  forall s,
    a64_exec (a64_ubfx false 6 6 0%N 8%N) s =
    a64_set_reg s 6
      (a64_ubfx_val false (a64_reg s 6) 0%N 8%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stb_lsl6 :
  forall s,
    a64_exec (a64_shift_reg false a64_shift_lsl 6 6 4) s =
    a64_set_reg s 6
      (a64_shift_val false a64_shift_lsl
        (a64_reg s 6) (a64_reg s 4)).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stb_orr1 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 1 1 6) s =
    a64_set_reg s 1
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 1) a64_mask32)
        (N.land (a64_reg s 6) a64_mask32)).
Proof. intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity. Qed.

Lemma a64_exec_h_stb_movz7 :
  forall s,
    a64_exec (a64_movz_x 7 0x7FF8%N 3%nat) s =
    a64_set_reg s 7
      (a64_shift_imm16 0x7FF8%N 3%nat a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stb_movk7 :
  forall s,
    a64_exec (a64_movk_x 7 0xF87F%N 0%nat) s =
    a64_set_reg s 7
      (a64_insert_imm16 (a64_reg s 7) 0xF87F%N 0%nat a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stb_orr7 :
  forall s,
    a64_exec
      (a64_logic_shift true a64_op_orr false 7 7 1
        a64_shift_lsl 16%N) s =
    a64_set_reg s 7
      (a64_logic_shift_val true a64_op_orr false
        (a64_reg s 7) (a64_reg s 1) a64_shift_lsl 16%N).
Proof. intros. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity. Qed.

Lemma a64_exec_h_stb_str7 :
  forall s,
    a64_exec (a64_str_x_idx 7 19 3) s =
    a64_set_mem s
      (a64_idx_addr true (a64_reg s 19) (a64_reg s 3))
      (N.land (a64_reg s 7) a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_run_h_stb_program :
  forall bound tn L s rest a d,
    (bound <= 4366)%nat ->
    (bound <= image_len_of tn)%nat ->
    MemP_wfN tn (lp_mem L) ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_stb_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat d ->
    (a < 16)%nat ->
    (d < 16)%nat ->
    (N.to_nat (a64_h_ldb_index s L a) < bound)%nat ->
    a64_pc (a64_run 20%nat s) = 80%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_mem tn L
        (N.to_nat (a64_h_ldb_index s L a))
        (a64_h_stb_result tn L s a d))
      (a64_run 20%nat s) /\
    a64_halted (a64_run 20%nat s) = false /\
    a64_out (a64_run 20%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a d Hb Himg Hwf Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hd Hbound.

  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (addr := a64_h_ldb_addr s L a).
  set (lsr2 := a64_h_ldb_shifted s L a).
  set (idx := a64_h_ldb_index s L a).
  set (cell := mem_getN tn (lp_mem L) (N.to_nat idx)).
  set (payload :=
    a64_ubfx_val true (N.land cell a64_mask64) 16%N 32%N).
  set (byteidx := a64_ubfx_val false addr 0%N 2%N).
  set (shiftbits := a64_shift_val false a64_shift_lsl byteidx 3%N).
  set (mask0 := a64_shift_imm16 255%N 0%nat a64_mask32).
  set (maskbits := a64_shift_val false a64_shift_lsl mask0 shiftbits).
  set (cleared :=
    a64_logic_shift_val false a64_op_and true
      payload maskbits a64_shift_lsl 0%N).
  set (gval := N.land (nth d (lp_reg L) 0%N) a64_mask32).
  set (lowbyte := a64_ubfx_val false gval 0%N 8%N).
  set (byteshift := a64_shift_val false a64_shift_lsl lowbyte shiftbits).
  set (inserted :=
    a64_logic_eval a64_op_orr
      (N.land cleared a64_mask32) (N.land byteshift a64_mask32)).
  set (headA := a64_shift_imm16 0x7FF8%N 3%nat a64_mask64).
  set (head :=
    a64_insert_imm16 headA 0xF87F%N 0%nat a64_mask64).
  set (word0 :=
    a64_logic_shift_val true a64_op_orr false
      head inserted a64_shift_lsl 16%N).
  set (val := N.land word0 a64_mask64).
  assert (Hidx_bound : (N.to_nat idx < bound)%nat).
  { unfold idx. exact Hbound. }

  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_add_reg false false 2 13 11) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsr 3 2 2%N) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 3 3 23) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_ldr_x_idx 1 19 3) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_ubfx true 1 1 16%N 32%N) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_ubfx false 4 2 0%N 2%N) s6) 28%N).
  set (s8 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsl 4 4 3%N) s7) 32%N).
  set (s9 := a64_set_pc
    (a64_exec (a64_movz_w 5 255%N 0%nat) s8) 36%N).
  set (s10 := a64_set_pc
    (a64_exec (a64_shift_reg false a64_shift_lsl 5 5 4) s9) 40%N).
  set (s11 := a64_set_pc
    (a64_exec (a64_logic_shift false a64_op_and true 1 1 5 a64_shift_lsl 0%N) s10) 44%N).
  set (s12 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 6 21 9) s11) 48%N).
  set (s13 := a64_set_pc
    (a64_exec (a64_ubfx false 6 6 0%N 8%N) s12) 52%N).
  set (s14 := a64_set_pc
    (a64_exec (a64_shift_reg false a64_shift_lsl 6 6 4) s13) 56%N).
  set (s15 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 1 1 6) s14) 60%N).
  set (s16 := a64_set_pc
    (a64_exec (a64_movz_x 7 0x7FF8%N 3%nat) s15) 64%N).
  set (s17 := a64_set_pc
    (a64_exec (a64_movk_x 7 0xF87F%N 0%nat) s16) 68%N).
  set (s18 := a64_set_pc
    (a64_exec (a64_logic_shift true a64_op_orr false 7 7 1 a64_shift_lsl 16%N) s17) 72%N).
  set (s19 := a64_set_pc
    (a64_exec (a64_str_x_idx 7 19 3) s18) 76%N).
  set (s20 := a64_set_pc s19 80%N).
  assert (Hk0 : (0 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk10 : (10 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk12 : (12 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk13 : (13 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk14 : (14 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk15 : (15 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk16 : (16 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk17 : (17 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk18 : (18 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hk19 : (19 < length a64_h_stb_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s8 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc9 : a64_pc s9 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hpc10 : a64_pc s10 = N.of_nat (4 * 10)%nat) by reflexivity.
  assert (Hpc11 : a64_pc s11 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hpc12 : a64_pc s12 = N.of_nat (4 * 12)%nat) by reflexivity.
  assert (Hpc13 : a64_pc s13 = N.of_nat (4 * 13)%nat) by reflexivity.
  assert (Hpc14 : a64_pc s14 = N.of_nat (4 * 14)%nat) by reflexivity.
  assert (Hpc15 : a64_pc s15 = N.of_nat (4 * 15)%nat) by reflexivity.
  assert (Hpc16 : a64_pc s16 = N.of_nat (4 * 16)%nat) by reflexivity.
  assert (Hpc17 : a64_pc s17 = N.of_nat (4 * 17)%nat) by reflexivity.
  assert (Hpc18 : a64_pc s18 = N.of_nat (4 * 18)%nat) by reflexivity.
  assert (Hpc19 : a64_pc s19 = N.of_nat (4 * 19)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_ldb_add. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_ldb_and. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_ld_ubfx. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4. exact Hhalt6. }
  assert (Hhalt8 : a64_halted s8 = false).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4. exact Hhalt7. }
  assert (Hhalt9 : a64_halted s9 = false).
  { unfold s9. rewrite a64_exec_h_stb_movz5. exact Hhalt8. }
  assert (Hhalt10 : a64_halted s10 = false).
  { unfold s10. rewrite a64_exec_h_stb_lsl5. exact Hhalt9. }
  assert (Hhalt11 : a64_halted s11 = false).
  { unfold s11. rewrite a64_exec_h_stb_bic. exact Hhalt10. }
  assert (Hhalt12 : a64_halted s12 = false).
  { unfold s12. rewrite a64_exec_h_stb_ldr6. exact Hhalt11. }
  assert (Hhalt13 : a64_halted s13 = false).
  { unfold s13. rewrite a64_exec_h_stb_ubfx6. exact Hhalt12. }
  assert (Hhalt14 : a64_halted s14 = false).
  { unfold s14. rewrite a64_exec_h_stb_lsl6. exact Hhalt13. }
  assert (Hhalt15 : a64_halted s15 = false).
  { unfold s15. rewrite a64_exec_h_stb_orr1. exact Hhalt14. }
  assert (Hhalt16 : a64_halted s16 = false).
  { unfold s16. rewrite a64_exec_h_stb_movz7. exact Hhalt15. }
  assert (Hhalt17 : a64_halted s17 = false).
  { unfold s17. rewrite a64_exec_h_stb_movk7. exact Hhalt16. }
  assert (Hhalt18 : a64_halted s18 = false).
  { unfold s18. rewrite a64_exec_h_stb_orr7. exact Hhalt17. }
  assert (Hhalt19 : a64_halted s19 = false).
  { unfold s19. rewrite a64_exec_h_stb_str7. exact Hhalt18. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_stb_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_stb_program rest).
  { unfold s2. rewrite a64_exec_h_ldb_add. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_stb_program rest).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_stb_program rest).
  { unfold s4. rewrite a64_exec_h_ldb_and. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_stb_program rest).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_stb_program rest).
  { unfold s6. rewrite a64_exec_h_ld_ubfx. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_stb_program rest).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4. exact Hmem6. }
  assert (Hmem8 : a64_mem s8 = a64_program_mem a64_h_stb_program rest).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4. exact Hmem7. }
  assert (Hmem9 : a64_mem s9 = a64_program_mem a64_h_stb_program rest).
  { unfold s9. rewrite a64_exec_h_stb_movz5. exact Hmem8. }
  assert (Hmem10 : a64_mem s10 = a64_program_mem a64_h_stb_program rest).
  { unfold s10. rewrite a64_exec_h_stb_lsl5. exact Hmem9. }
  assert (Hmem11 : a64_mem s11 = a64_program_mem a64_h_stb_program rest).
  { unfold s11. rewrite a64_exec_h_stb_bic. exact Hmem10. }
  assert (Hmem12 : a64_mem s12 = a64_program_mem a64_h_stb_program rest).
  { unfold s12. rewrite a64_exec_h_stb_ldr6. exact Hmem11. }
  assert (Hmem13 : a64_mem s13 = a64_program_mem a64_h_stb_program rest).
  { unfold s13. rewrite a64_exec_h_stb_ubfx6. exact Hmem12. }
  assert (Hmem14 : a64_mem s14 = a64_program_mem a64_h_stb_program rest).
  { unfold s14. rewrite a64_exec_h_stb_lsl6. exact Hmem13. }
  assert (Hmem15 : a64_mem s15 = a64_program_mem a64_h_stb_program rest).
  { unfold s15. rewrite a64_exec_h_stb_orr1. exact Hmem14. }
  assert (Hmem16 : a64_mem s16 = a64_program_mem a64_h_stb_program rest).
  { unfold s16. rewrite a64_exec_h_stb_movz7. exact Hmem15. }
  assert (Hmem17 : a64_mem s17 = a64_program_mem a64_h_stb_program rest).
  { unfold s17. rewrite a64_exec_h_stb_movk7. exact Hmem16. }
  assert (Hmem18 : a64_mem s18 = a64_program_mem a64_h_stb_program rest).
  { unfold s18. rewrite a64_exec_h_stb_orr7. exact Hmem17. }
  assert (Hmem_s19 :
    a64_mem s19 = a64_mem (a64_exec (a64_str_x_idx 7 19 3) s18)).
  { unfold s19. reflexivity. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      1%nat s1 (a64_add_reg false false 2 13 11)
      Hk1 eq_refl a64_decode_h_ldb_add
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      2%nat s2 (a64_shift_imm false a64_shift_lsr 3 2 2%N)
      Hk2 eq_refl a64_decode_h_ldb_lsr2
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      3%nat s3 (a64_logic_reg false a64_op_and 3 3 23)
      Hk3 eq_refl a64_decode_h_ldb_and
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      4%nat s4 (a64_ldr_x_idx 1 19 3)
      Hk4 eq_refl a64_decode_h_ldb_ldrx
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      5%nat s5 (a64_ubfx true 1 1 16%N 32%N)
      Hk5 eq_refl a64_decode_h_ld_ubfx
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      6%nat s6 (a64_ubfx false 4 2 0%N 2%N)
      Hk6 eq_refl a64_decode_h_ldb_ubfx4
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      7%nat s7 (a64_shift_imm false a64_shift_lsl 4 4 3%N)
      Hk7 eq_refl a64_decode_h_ldb_lsl4
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw. unfold s8. rewrite Hpc7.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep9 : a64_step s8 = s9).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      8%nat s8 (a64_movz_w 5 255%N 0%nat)
      Hk8 eq_refl a64_decode_h_stb_movz5
      Hpc8 Hmem8 Hhalt8 eq_refl) as Hraw.
    rewrite Hraw. unfold s9. rewrite Hpc8.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep10 : a64_step s9 = s10).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      9%nat s9 (a64_shift_reg false a64_shift_lsl 5 5 4)
      Hk9 eq_refl a64_decode_h_stb_lsl5
      Hpc9 Hmem9 Hhalt9 eq_refl) as Hraw.
    rewrite Hraw. unfold s10. rewrite Hpc9.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep11 : a64_step s10 = s11).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      10%nat s10 (a64_logic_shift false a64_op_and true 1 1 5 a64_shift_lsl 0%N)
      Hk10 eq_refl a64_decode_h_stb_bic
      Hpc10 Hmem10 Hhalt10 eq_refl) as Hraw.
    rewrite Hraw. unfold s11. rewrite Hpc10.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep12 : a64_step s11 = s12).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      11%nat s11 (a64_ldr_w_idx 6 21 9)
      Hk11 eq_refl a64_decode_h_stb_ldr6
      Hpc11 Hmem11 Hhalt11 eq_refl) as Hraw.
    rewrite Hraw. unfold s12. rewrite Hpc11.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep13 : a64_step s12 = s13).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      12%nat s12 (a64_ubfx false 6 6 0%N 8%N)
      Hk12 eq_refl a64_decode_h_stb_ubfx6
      Hpc12 Hmem12 Hhalt12 eq_refl) as Hraw.
    rewrite Hraw. unfold s13. rewrite Hpc12.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep14 : a64_step s13 = s14).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      13%nat s13 (a64_shift_reg false a64_shift_lsl 6 6 4)
      Hk13 eq_refl a64_decode_h_stb_lsl6
      Hpc13 Hmem13 Hhalt13 eq_refl) as Hraw.
    rewrite Hraw. unfold s14. rewrite Hpc13.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep15 : a64_step s14 = s15).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      14%nat s14 (a64_logic_reg false a64_op_orr 1 1 6)
      Hk14 eq_refl a64_decode_h_stb_orr1
      Hpc14 Hmem14 Hhalt14 eq_refl) as Hraw.
    rewrite Hraw. unfold s15. rewrite Hpc14.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep16 : a64_step s15 = s16).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      15%nat s15 (a64_movz_x 7 0x7FF8%N 3%nat)
      Hk15 eq_refl a64_decode_h_stb_movz7
      Hpc15 Hmem15 Hhalt15 eq_refl) as Hraw.
    rewrite Hraw. unfold s16. rewrite Hpc15.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep17 : a64_step s16 = s17).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      16%nat s16 (a64_movk_x 7 0xF87F%N 0%nat)
      Hk16 eq_refl a64_decode_h_stb_movk7
      Hpc16 Hmem16 Hhalt16 eq_refl) as Hraw.
    rewrite Hraw. unfold s17. rewrite Hpc16.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep18 : a64_step s17 = s18).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      17%nat s17 (a64_logic_shift true a64_op_orr false 7 7 1 a64_shift_lsl 16%N)
      Hk17 eq_refl a64_decode_h_stb_orr7
      Hpc17 Hmem17 Hhalt17 eq_refl) as Hraw.
    rewrite Hraw. unfold s18. rewrite Hpc17.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep19 : a64_step s18 = s19).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stb_program rest
      18%nat s18 (a64_str_x_idx 7 19 3)
      Hk18 eq_refl a64_decode_h_stb_str7
      Hpc18 Hmem18 Hhalt18 eq_refl) as Hraw.
    rewrite Hraw. unfold s19. rewrite Hpc18.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_ldb_add.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_ldb_and.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_ld_ubfx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate6. }
  assert (Hstate8 : A64GuestStateOk bound tn L s8).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate7. }
  assert (Hstate9 : A64GuestStateOk bound tn L s9).
  { unfold s9. rewrite a64_exec_h_stb_movz5.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate8. }
  assert (Hstate10 : A64GuestStateOk bound tn L s10).
  { unfold s10. rewrite a64_exec_h_stb_lsl5.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate9. }
  assert (Hstate11 : A64GuestStateOk bound tn L s11).
  { unfold s11. rewrite a64_exec_h_stb_bic.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate10. }
  assert (Hstate12 : A64GuestStateOk bound tn L s12).
  { unfold s12. rewrite a64_exec_h_stb_ldr6.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate11. }
  assert (Hstate13 : A64GuestStateOk bound tn L s13).
  { unfold s13. rewrite a64_exec_h_stb_ubfx6.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate12. }
  assert (Hstate14 : A64GuestStateOk bound tn L s14).
  { unfold s14. rewrite a64_exec_h_stb_lsl6.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate13. }
  assert (Hstate15 : A64GuestStateOk bound tn L s15).
  { unfold s15. rewrite a64_exec_h_stb_orr1.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate14. }
  assert (Hstate16 : A64GuestStateOk bound tn L s16).
  { unfold s16. rewrite a64_exec_h_stb_movz7.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate15. }
  assert (Hstate17 : A64GuestStateOk bound tn L s17).
  { unfold s17. rewrite a64_exec_h_stb_movk7.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate16. }
  assert (Hstate18 : A64GuestStateOk bound tn L s18).
  { unfold s18. rewrite a64_exec_h_stb_orr7.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate17. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha).
  }
  assert (Hreg11_s1 : a64_reg s1 11 = a64_reg s 11).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity.
  }
  assert (Hreg23_s1 : a64_reg s1 23 = a64_reg s 23).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity.
  }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat d).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9.
  }
  assert (HlowA_id : N.land lowA a64_mask32 = lowA).
  { unfold lowA. apply N_land_mask32_idem. }
  assert (Hreg2_s2 : a64_reg s2 2 = addr).
  { unfold s2, addr, a64_h_ldb_addr. rewrite a64_exec_h_ldb_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1, Hreg11_s1, HlowA_id. reflexivity.
  }
  assert (Hreg23_s2 : a64_reg s2 23 = a64_reg s 23).
  { unfold s2. rewrite a64_exec_h_ldb_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg23_s1.
  }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat d).
  { unfold s2. rewrite a64_exec_h_ldb_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s1.
  }
  assert (Hreg3_s3 : a64_reg s3 3 = lsr2).
  { unfold s3, lsr2, a64_h_ldb_shifted. rewrite a64_exec_h_ldb_lsr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s2. reflexivity.
  }
  assert (Hreg2_s3 : a64_reg s3 2 = addr).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s2.
  }
  assert (Hreg23_s3 : a64_reg s3 23 = a64_reg s 23).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg23_s2.
  }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat d).
  { unfold s3. rewrite a64_exec_h_ldb_lsr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s2.
  }
  assert (Hreg3_s4 : a64_reg s4 3 = idx).
  { unfold s4, idx, a64_h_ldb_index. rewrite a64_exec_h_ldb_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg3_s3, Hreg23_s3.
    unfold lsr2, a64_h_ldb_shifted, addr, a64_h_ldb_addr. reflexivity.
  }
  assert (Hreg2_s4 : a64_reg s4 2 = addr).
  { unfold s4. rewrite a64_exec_h_ldb_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s3.
  }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat d).
  { unfold s4. rewrite a64_exec_h_ldb_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s3.
  }
  assert (Hreg3_s4nat : a64_reg s4 3 = N.of_nat (N.to_nat idx)).
  { rewrite N2Nat.id. exact Hreg3_s4. }
  assert (Hreg1_s5 : a64_reg s5 1 = N.land cell a64_mask64).
  { unfold s5.
    exact (a64_guest_state_ok_ldr_x_cell bound tn L s4 1 3
      (N.to_nat idx) Hstate4 Hreg3_s4nat Hidx_bound).
  }
  assert (Hreg2_s5 : a64_reg s5 2 = addr).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s4.
  }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat d).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s4.
  }
  assert (Hreg3_s5 : a64_reg s5 3 = idx).
  { unfold s5. rewrite a64_exec_h_ldb_ldrx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s4.
  }
  assert (Hreg1_s6 : a64_reg s6 1 = payload).
  { unfold s6, payload. rewrite a64_exec_h_ld_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s5. reflexivity.
  }
  assert (Hreg2_s6 : a64_reg s6 2 = addr).
  { unfold s6. rewrite a64_exec_h_ld_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s5.
  }
  assert (Hreg9_s6 : a64_reg s6 9 = N.of_nat d).
  { unfold s6. rewrite a64_exec_h_ld_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s5.
  }
  assert (Hreg3_s6 : a64_reg s6 3 = idx).
  { unfold s6. rewrite a64_exec_h_ld_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s5.
  }
  assert (Hreg4_s7 : a64_reg s7 4 = byteidx).
  { unfold s7, byteidx. rewrite a64_exec_h_ldb_ubfx4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s6.
    unfold addr, a64_h_ldb_addr. reflexivity.
  }
  assert (Hreg1_s7 : a64_reg s7 1 = payload).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s6.
  }
  assert (Hreg9_s7 : a64_reg s7 9 = N.of_nat d).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s6.
  }
  assert (Hreg3_s7 : a64_reg s7 3 = idx).
  { unfold s7. rewrite a64_exec_h_ldb_ubfx4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s6.
  }
  assert (Hreg4_s8 : a64_reg s8 4 = shiftbits).
  { unfold s8, shiftbits. rewrite a64_exec_h_ldb_lsl4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg4_s7. reflexivity.
  }
  assert (Hreg1_s8 : a64_reg s8 1 = payload).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s7.
  }
  assert (Hreg9_s8 : a64_reg s8 9 = N.of_nat d).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s7.
  }
  assert (Hreg3_s8 : a64_reg s8 3 = idx).
  { unfold s8. rewrite a64_exec_h_ldb_lsl4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s7.
  }
  assert (Hreg5_s9 : a64_reg s9 5 = mask0).
  { unfold s9, mask0. rewrite a64_exec_h_stb_movz5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity.
  }
  assert (Hreg4_s9 : a64_reg s9 4 = shiftbits).
  { unfold s9. rewrite a64_exec_h_stb_movz5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg4_s8.
  }
  assert (Hreg1_s9 : a64_reg s9 1 = payload).
  { unfold s9. rewrite a64_exec_h_stb_movz5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s8.
  }
  assert (Hreg9_s9 : a64_reg s9 9 = N.of_nat d).
  { unfold s9. rewrite a64_exec_h_stb_movz5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s8.
  }
  assert (Hreg3_s9 : a64_reg s9 3 = idx).
  { unfold s9. rewrite a64_exec_h_stb_movz5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s8.
  }
  assert (Hreg5_s10 : a64_reg s10 5 = maskbits).
  { unfold s10, maskbits. rewrite a64_exec_h_stb_lsl5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg5_s9, Hreg4_s9. reflexivity.
  }
  assert (Hreg4_s10 : a64_reg s10 4 = shiftbits).
  { unfold s10. rewrite a64_exec_h_stb_lsl5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg4_s9.
  }
  assert (Hreg1_s10 : a64_reg s10 1 = payload).
  { unfold s10. rewrite a64_exec_h_stb_lsl5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s9.
  }
  assert (Hreg9_s10 : a64_reg s10 9 = N.of_nat d).
  { unfold s10. rewrite a64_exec_h_stb_lsl5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s9.
  }
  assert (Hreg3_s10 : a64_reg s10 3 = idx).
  { unfold s10. rewrite a64_exec_h_stb_lsl5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s9.
  }
  assert (Hreg1_s11 : a64_reg s11 1 = cleared).
  { unfold s11, cleared. rewrite a64_exec_h_stb_bic.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s10, Hreg5_s10. reflexivity.
  }
  assert (Hreg4_s11 : a64_reg s11 4 = shiftbits).
  { unfold s11. rewrite a64_exec_h_stb_bic.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg4_s10.
  }
  assert (Hreg9_s11 : a64_reg s11 9 = N.of_nat d).
  { unfold s11. rewrite a64_exec_h_stb_bic.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s10.
  }
  assert (Hreg3_s11 : a64_reg s11 3 = idx).
  { unfold s11. rewrite a64_exec_h_stb_bic.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s10.
  }
  assert (Hreg6_s12 : a64_reg s12 6 = gval).
  { unfold s12, gval.
    exact (a64_guest_state_ok_ldr_w_guest_reg bound tn L s11 6 d
      Hstate11 Hreg9_s11 Hd).
  }
  assert (Hreg1_s12 : a64_reg s12 1 = cleared).
  { unfold s12. rewrite a64_exec_h_stb_ldr6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s11.
  }
  assert (Hreg4_s12 : a64_reg s12 4 = shiftbits).
  { unfold s12. rewrite a64_exec_h_stb_ldr6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg4_s11.
  }
  assert (Hreg3_s12 : a64_reg s12 3 = idx).
  { unfold s12. rewrite a64_exec_h_stb_ldr6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s11.
  }
  assert (Hreg6_s13 : a64_reg s13 6 = lowbyte).
  { unfold s13, lowbyte. rewrite a64_exec_h_stb_ubfx6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg6_s12. reflexivity.
  }
  assert (Hreg1_s13 : a64_reg s13 1 = cleared).
  { unfold s13. rewrite a64_exec_h_stb_ubfx6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s12.
  }
  assert (Hreg4_s13 : a64_reg s13 4 = shiftbits).
  { unfold s13. rewrite a64_exec_h_stb_ubfx6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg4_s12.
  }
  assert (Hreg3_s13 : a64_reg s13 3 = idx).
  { unfold s13. rewrite a64_exec_h_stb_ubfx6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s12.
  }
  assert (Hreg6_s14 : a64_reg s14 6 = byteshift).
  { unfold s14, byteshift. rewrite a64_exec_h_stb_lsl6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg6_s13, Hreg4_s13. reflexivity.
  }
  assert (Hreg1_s14 : a64_reg s14 1 = cleared).
  { unfold s14. rewrite a64_exec_h_stb_lsl6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s13.
  }
  assert (Hreg3_s14 : a64_reg s14 3 = idx).
  { unfold s14. rewrite a64_exec_h_stb_lsl6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s13.
  }
  assert (Hreg1_s15 : a64_reg s15 1 = inserted).
  { unfold s15, inserted. rewrite a64_exec_h_stb_orr1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s14, Hreg6_s14. reflexivity.
  }
  assert (Hreg3_s15 : a64_reg s15 3 = idx).
  { unfold s15. rewrite a64_exec_h_stb_orr1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s14.
  }
  assert (Hreg7_s16 : a64_reg s16 7 = headA).
  { unfold s16, headA. rewrite a64_exec_h_stb_movz7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity.
  }
  assert (Hreg1_s16 : a64_reg s16 1 = inserted).
  { unfold s16. rewrite a64_exec_h_stb_movz7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s15.
  }
  assert (Hreg3_s16 : a64_reg s16 3 = idx).
  { unfold s16. rewrite a64_exec_h_stb_movz7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s15.
  }
  assert (Hreg7_s17 : a64_reg s17 7 = head).
  { unfold s17, head. rewrite a64_exec_h_stb_movk7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg7_s16. reflexivity.
  }
  assert (Hreg1_s17 : a64_reg s17 1 = inserted).
  { unfold s17. rewrite a64_exec_h_stb_movk7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s16.
  }
  assert (Hreg3_s17 : a64_reg s17 3 = idx).
  { unfold s17. rewrite a64_exec_h_stb_movk7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s16.
  }
  assert (Hreg7_s18 : a64_reg s18 7 = word0).
  { unfold s18, word0. rewrite a64_exec_h_stb_orr7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg7_s17, Hreg1_s17. reflexivity.
  }
  assert (Hreg3_s18 : a64_reg s18 3 = idx).
  { unfold s18. rewrite a64_exec_h_stb_orr7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s17.
  }
  assert (Hreg3_s18nat : a64_reg s18 3 = N.of_nat (N.to_nat idx)).
  { rewrite N2Nat.id. exact Hreg3_s18. }
  assert (Hvalword : N.land (a64_reg s18 7) a64_mask64 = val).
  { rewrite Hreg7_s18. unfold val. reflexivity. }
  assert (Hbase19_s18 : a64_reg s18 19 = a64_guest_mem_base).
  { assert (Htmp := Hstate18). destruct Htmp as (H19 & _). exact H19. }
  assert (Hstate_str_exec : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L (N.to_nat idx) val)
    (a64_exec (a64_str_x_idx 7 19 3) s18)).
  { apply (a64_guest_state_ok_str_x_idx_setN
      bound tn L s18 7 3 (N.to_nat idx) val
      Hb Hwf Himg Hstate18 Hreg3_s18nat Hidx_bound
      ltac:(lia) Hvalword). }
  assert (Hstate19 : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L (N.to_nat idx) val) s19).
  { unfold s19. apply a64_guest_state_ok_set_pc. exact Hstate_str_exec. }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s19) (N.of_nat 76%nat) =
    a64_fetch32 (a64_mem s18) (N.of_nat 76%nat)).
  { unfold s19.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_x_idx 7 19 3) s18))
      (N.of_nat 76%nat) =
      a64_fetch32 (a64_mem s18) (N.of_nat 76%nat)).
    exact (a64_guest_str_x_idx_fetch32_of_nat s18 7 3
      (N.to_nat idx) 76 ltac:(lia) ltac:(lia)
      Hbase19_s18 Hreg3_s18nat ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s19) (N.of_nat (4 * 19)%nat) =
    a64_fetch32 (a64_mem s18) (N.of_nat (4 * 19)%nat)).
  { change (a64_fetch32 (a64_mem s19) (N.of_nat 76%nat) =
            a64_fetch32 (a64_mem s18) (N.of_nat 76%nat)).
    exact Hfetch32eq. }
  assert (Hfetch20 : a64_fetch_instr s19 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s19) (N.of_nat (4 * 19)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem18.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk19.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep20 : a64_step s19 = s20).
  { rewrite (a64_step_of_fetch s19 (a64_b 1%N) Hhalt19 Hfetch20).
    cbn [a64_is_control a64_exec].
    rewrite Hpc19.
    assert (Hpc19f : N.of_nat (4 * 19)%nat = 76%N) by reflexivity.
    rewrite Hpc19f, a64_rel_target_h_stb.
    unfold s20. reflexivity. }
  assert (Hstate20 : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L (N.to_nat idx) val) s20).
  { unfold s20. apply a64_guest_state_ok_set_pc. exact Hstate19. }
  assert (Hrun20 : a64_run 20%nat s = s20).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))))))))))))))) = s20).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8, Hstep9, Hstep10, Hstep11, Hstep12,
      Hstep13, Hstep14, Hstep15, Hstep16, Hstep17, Hstep18,
      Hstep19, Hstep20.
    reflexivity. }
  unfold lowA, addr, lsr2, idx, cell, payload, byteidx, shiftbits,
    mask0, maskbits, cleared, gval, lowbyte, byteshift, inserted,
    headA, head, word0, val in *.
  unfold a64_h_stb_result, a64_h_ldb_addr, a64_h_ldb_shifted,
    a64_h_ldb_index in *.
  rewrite Hrun20.
  split.
  { unfold s20. reflexivity. }
  split.
  { exact Hstate20. }
  split.
  { unfold s20, s19, s18, s17, s16, s15, s14, s13, s12, s11,
      s10, s9, s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s20, s19, s18, s17, s16, s15, s14, s13, s12, s11,
      s10, s9, s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_uart_lt_guest_bases :
  (a64_uart_base < a64_guest_reg_base)%N /\
  (a64_uart_base < a64_guest_mem_base)%N.
Proof.
  split; vm_compute; reflexivity.
Qed.

Lemma a64_guest_reg_addr_neq_uart :
  forall r,
    a64_guest_reg_addr r <> a64_uart_base.
Proof.
  intros r H.
  pose proof (proj1 a64_uart_lt_guest_bases) as Hlt.
  pose proof (N_lt_to_nat_lt _ _ Hlt) as HltN.
  apply (f_equal N.to_nat) in H.
  rewrite a64_guest_reg_addr_to_nat in H.
  lia.
Qed.

Lemma a64_guest_cell_addr_neq_uart :
  forall a,
    (a < 4366)%nat ->
    a64_guest_cell_addr (N.of_nat a) <> a64_uart_base.
Proof.
  intros a Ha H.
  pose proof (proj2 a64_uart_lt_guest_bases) as Hlt.
  pose proof (N_lt_to_nat_lt _ _ Hlt) as HltN.
  apply (f_equal N.to_nat) in H.
  rewrite a64_guest_cell_addr_to_nat in H by exact Ha.
  lia.
Qed.

Lemma a64_store_byte_reg :
  forall s addr v i,
    a64_reg (a64_store_byte s addr v) i = a64_reg s i.
Proof.
  intros. unfold a64_store_byte.
  destruct (N.eqb addr 0x09000000%N); reflexivity.
Qed.

Lemma a64_store_byte_halted :
  forall s addr v,
    a64_halted (a64_store_byte s addr v) = a64_halted s.
Proof.
  intros. unfold a64_store_byte.
  destruct (N.eqb addr 0x09000000%N); reflexivity.
Qed.

Lemma a64_store_byte_uart_out :
  forall s v,
    a64_out (a64_store_byte s a64_uart_base v) = a64_out s ++ [v].
Proof.
  intros s v.
  unfold a64_store_byte, a64_uart_base.
  assert (E : N.eqb 0x09000000%N 0x09000000%N = true).
  { apply N.eqb_eq. reflexivity. }
  rewrite E. reflexivity.
Qed.

Lemma a64_guest_state_ok_store_uart :
  forall bound tn L s v,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    A64GuestStateOk bound tn L
      (a64_store_byte s a64_uart_base v).
Proof.
  intros bound tn L s v Hb Hstate.
  destruct Hstate as (H19 & H20 & H22 & Hregs & Hmem).
  destruct Hregs as (H21 & Hlen & Htab).
  split.
  - rewrite a64_store_byte_reg. exact H19.
  - split.
    + rewrite a64_store_byte_reg. exact H20.
    + split.
      * rewrite a64_store_byte_reg. exact H22.
      * split.
        -- split.
           ++ rewrite a64_store_byte_reg. exact H21.
           ++ split.
              ** exact Hlen.
              ** intros r Hr.
                 rewrite (a64_store_byte_other s a64_uart_base v
                   (a64_guest_reg_addr r)
                   (a64_guest_reg_addr_neq_uart r)).
                 apply Htab. exact Hr.
        -- intros a Ha.
           assert (Ha4366 : (a < 4366)%nat).
           { eapply Nat.lt_le_trans; [exact Ha | exact Hb]. }
           rewrite (a64_store_byte_other s a64_uart_base v
             (a64_guest_cell_addr (N.of_nat a))
             (a64_guest_cell_addr_neq_uart a Ha4366)).
           apply Hmem. exact Ha.
Qed.

Lemma a64_uart_base_neq_small :
  forall k,
    (k < 256)%nat ->
    a64_uart_base <> N.of_nat k.
Proof.
  intros k Hk H.
  assert (Hlt : (255 < a64_uart_base)%N) by (vm_compute; reflexivity).
  pose proof (N_lt_to_nat_lt _ _ Hlt) as HltN.
  change (N.to_nat 255%N < N.to_nat a64_uart_base)%nat in HltN.
  apply (f_equal N.to_nat) in H.
  rewrite Nat2N.id in H.
  lia.
Qed.

Lemma a64_exec_h_putc_ldr13 :
  forall s,
    a64_exec (a64_ldr_w_idx 13 21 9) s =
    a64_set_reg s 13
      (N.land
        (a64_mem s
          (a64_idx_addr false (a64_reg s 21) (a64_reg s 9)))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_putc_ldr14 :
  forall s,
    a64_exec (a64_ldr_w 14 24 6%N) s =
    a64_set_reg s 14
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_putc_ubfx :
  forall s,
    a64_exec (a64_ubfx false 14 14 5%N 1%N) s =
    a64_set_reg s 14
      (a64_ubfx_val false (a64_reg s 14) 5%N 1%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_putc_cbnz :
  forall s,
    a64_exec (a64_cbnz_w 14 0x7FFFE%N) s =
    a64_set_pc s
      (if negb (N.eqb (N.land (a64_reg s 14) a64_mask32) 0%N)
       then a64_rel_target19 (a64_pc s) 0x7FFFE%N
       else N.add (a64_pc s) 4%N).
Proof.
  intros. unfold a64_exec. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_putc_strb :
  forall s,
    a64_reg s 24 = a64_uart_base ->
    a64_exec (a64_strb_w 13 24 0%N) s =
    a64_store_byte s a64_uart_base
      (N.land (a64_reg s 13) 0xFF%N).
Proof.
  intros s H24.
  unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  change (a64_store_byte s
    (a64_offset_addr_byte (a64_reg s 24) 0%N)
    (N.land (a64_reg s 13) 0xFF%N) =
    a64_store_byte s a64_uart_base
      (N.land (a64_reg s 13) 0xFF%N)).
  rewrite H24.
  unfold a64_offset_addr_byte.
  rewrite N.land_0_l, N.add_0_r.
  reflexivity.
Qed.

Lemma a64_guest_store_uart_fetch32_of_nat :
  forall s k,
    (k < 252)%nat ->
    a64_reg s 24 = a64_uart_base ->
    a64_fetch32
      (a64_mem (a64_exec (a64_strb_w 13 24 0%N) s))
      (N.of_nat k) =
    a64_fetch32 (a64_mem s) (N.of_nat k).
Proof.
  intros s k Hk H24.
  assert (Hadd1 : N.add (N.of_nat k) 1%N = N.of_nat (k + 1)%nat) by
    (apply a64_N_of_nat_add1).
  assert (Hadd2 : N.add (N.of_nat k) 2%N = N.of_nat (k + 2)%nat) by
    (apply a64_N_of_nat_add2).
  assert (Hadd3 : N.add (N.of_nat k) 3%N = N.of_nat (k + 3)%nat) by
    (apply a64_N_of_nat_add3).
  unfold a64_fetch32, a64_byte.
  rewrite Hadd1, Hadd2, Hadd3.
  rewrite (a64_exec_h_putc_strb s H24).
  assert (Hne0 : N.of_nat k <> a64_uart_base).
  { intro Hq. exact (a64_uart_base_neq_small k ltac:(lia) (eq_sym Hq)). }
  assert (Hne1 : N.of_nat (k + 1)%nat <> a64_uart_base).
  { intro Hq. exact (a64_uart_base_neq_small (k + 1)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne2 : N.of_nat (k + 2)%nat <> a64_uart_base).
  { intro Hq. exact (a64_uart_base_neq_small (k + 2)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne3 : N.of_nat (k + 3)%nat <> a64_uart_base).
  { intro Hq. exact (a64_uart_base_neq_small (k + 3)%nat
      ltac:(lia) (eq_sym Hq)). }
  rewrite (a64_store_byte_other s a64_uart_base (N.land (a64_reg s 13) 0xFF%N) (N.of_nat k) Hne0).
  rewrite (a64_store_byte_other s a64_uart_base (N.land (a64_reg s 13) 0xFF%N)
    (N.of_nat (k + 1)%nat) Hne1).
  rewrite (a64_store_byte_other s a64_uart_base (N.land (a64_reg s 13) 0xFF%N)
    (N.of_nat (k + 2)%nat) Hne2).
  rewrite (a64_store_byte_other s a64_uart_base (N.land (a64_reg s 13) 0xFF%N)
    (N.of_nat (k + 3)%nat) Hne3).
  reflexivity.
Qed.

Lemma a64_decode_h_putc_ldr13 :
  a64_decode_word (a64_word (a64_ldr_w_idx 13 21 9)) =
  Some (a64_ldr_w_idx 13 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_putc_ldr14 :
  a64_decode_word (a64_word (a64_ldr_w 14 24 6%N)) =
  Some (a64_ldr_w 14 24 6%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_putc_ubfx :
  a64_decode_word (a64_word (a64_ubfx false 14 14 5%N 1%N)) =
  Some (a64_ubfx false 14 14 5%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_putc_cbnz :
  a64_decode_word (a64_word (a64_cbnz_w 14 0x7FFFE%N)) =
  Some (a64_cbnz_w 14 0x7FFFE%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_putc_strb :
  a64_decode_word (a64_word (a64_strb_w 13 24 0%N)) =
  Some (a64_strb_w 13 24 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_putc :
  a64_rel_target 20%N 1%N = 24%N.
Proof. vm_compute. reflexivity. Qed.

Definition a64_h_putc_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 9;
   a64_ldr_w 14 24 6%N;
   a64_ubfx false 14 14 5%N 1%N;
   a64_cbnz_w 14 0x7FFFE%N;
   a64_strb_w 13 24 0%N;
   a64_b 1%N].

Lemma a64_run_h_putc_program :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_putc_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 6%nat s) = 24%N /\
    A64GuestStateOk bound tn L (a64_run 6%nat s) /\
    a64_halted (a64_run 6%nat s) = false /\
    a64_out (a64_run 6%nat s) =
      a64_out s ++
        [N.land
          (N.land (nth r (lp_reg L) 0%N) a64_mask32)
          0xFF%N].
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt
    Hidx9 Hr H24 Hready.
  set (lowA := N.land (nth r (lp_reg L) 0%N) a64_mask32).
  set (flag := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N)) a64_mask32).
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 9) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ldr_w 14 24 6%N) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_ubfx false 14 14 5%N 1%N) s2) 12%N).
  set (s4 := a64_set_pc s3 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_strb_w 13 24 0%N) s4) 20%N).
  set (s6 := a64_set_pc s5 24%N).
  assert (Hk0 : (0 < length a64_h_putc_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_putc_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_putc_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_putc_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_putc_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_putc_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_putc_ldr13. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_putc_ldr14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_putc_ubfx. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. exact Hhalt3. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_putc_program rest).
  { unfold s1. rewrite a64_exec_h_putc_ldr13. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_putc_program rest).
  { unfold s2. rewrite a64_exec_h_putc_ldr14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_putc_program rest).
  { unfold s3. rewrite a64_exec_h_putc_ubfx. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_putc_program rest).
  { unfold s4. exact Hmem3. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_putc_program rest
      0%nat s (a64_ldr_w_idx 13 21 9)
      Hk0 eq_refl a64_decode_h_putc_ldr13
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_putc_program rest
      1%nat s1 (a64_ldr_w 14 24 6%N)
      Hk1 eq_refl a64_decode_h_putc_ldr14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_putc_program rest
      2%nat s2 (a64_ubfx false 14 14 5%N 1%N)
      Hk2 eq_refl a64_decode_h_putc_ubfx
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_putc_ldr13.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_putc_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_putc_ubfx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate3. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_uart_base).
  { unfold s1. rewrite a64_exec_h_putc_ldr13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H24. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_uart_base).
  { unfold s2. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s1. }
  assert (Hreg24_s3 : a64_reg s3 24 = a64_uart_base).
  { unfold s3. rewrite a64_exec_h_putc_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s2. }
  assert (Hreg24_s4 : a64_reg s4 24 = a64_uart_base).
  { unfold s4. exact Hreg24_s3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite (a64_exec_h_putc_strb s4 Hreg24_s4).
    change (a64_halted
      (a64_store_byte s4 a64_uart_base
        (N.land (a64_reg s4 13) 0xFF%N)) = false).
    rewrite a64_store_byte_halted. exact Hhalt4. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 9 r Hstate Hidx9 Hr). }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s1. }
  assert (Hreg13_s3 : a64_reg s3 13 = lowA).
  { unfold s3. rewrite a64_exec_h_putc_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s2. }
  assert (Hreg13_s4 : a64_reg s4 13 = lowA).
  { unfold s4. exact Hreg13_s3. }
  assert (Hreg14_s2 : a64_reg s2 14 = flag).
  { unfold s2, flag. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg24_s1, Hmem1, <- Hmem, H24. reflexivity. }
  assert (Hreg14_s3 : a64_reg s3 14 = 0%N).
  { unfold s3. rewrite a64_exec_h_putc_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s2.
    unfold flag.
    exact Hready. }
  assert (Hreg14_s3m :
    N.land (a64_reg s3 14) a64_mask32 = 0%N).
  { rewrite Hreg14_s3. apply N.land_0_l. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_control a64_h_putc_program rest
      3%nat s3 (a64_cbnz_w 14 0x7FFFE%N)
      Hk3 eq_refl a64_decode_h_putc_cbnz
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_putc_cbnz, Hreg14_s3m.
    assert (Hcond : N.eqb 0%N 0%N = true)
      by (apply N.eqb_eq; reflexivity).
    rewrite Hcond.
    change (a64_set_pc s3 (N.add (a64_pc s3) 4%N) = s4).
    rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f.
    cbn [N.add].
    unfold s4. reflexivity. }
  assert (Hstate_str : A64GuestStateOk bound tn L
    (a64_store_byte s4 a64_uart_base
      (N.land (a64_reg s4 13) 0xFF%N))).
  { apply (a64_guest_state_ok_store_uart bound tn L s4
      (N.land (a64_reg s4 13) 0xFF%N) Hb Hstate4). }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_putc_program rest
      4%nat s4 (a64_strb_w 13 24 0%N)
      Hk4 eq_refl a64_decode_h_putc_strb
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite (a64_exec_h_putc_strb s4 Hreg24_s4).
    apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hout4_s : a64_out s4 = a64_out s).
  { unfold s4, s3, s2, s1. reflexivity. }
  assert (Hout5 : a64_out s5 =
    a64_out s ++
      [N.land
        (N.land (nth r (lp_reg L) 0%N) a64_mask32)
        0xFF%N]).
  { unfold s5. rewrite (a64_exec_h_putc_strb s4 Hreg24_s4).
    change (a64_out
      (a64_store_byte s4 a64_uart_base
        (N.land (a64_reg s4 13) 0xFF%N)) =
      a64_out s ++
        [N.land
          (N.land (nth r (lp_reg L) 0%N) a64_mask32)
          0xFF%N]).
    rewrite a64_store_byte_uart_out.
    rewrite Hreg13_s4.
    unfold lowA.
    rewrite Hout4_s.
    reflexivity. }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s5) (N.of_nat 20%nat) =
    a64_fetch32 (a64_mem s4) (N.of_nat 20%nat)).
  { unfold s5.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_strb_w 13 24 0%N) s4))
      (N.of_nat 20%nat) =
      a64_fetch32 (a64_mem s4) (N.of_nat 20%nat)).
    exact (a64_guest_store_uart_fetch32_of_nat s4 20
      ltac:(lia) Hreg24_s4). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s5) (N.of_nat (4 * 5)%nat) =
    a64_fetch32 (a64_mem s4) (N.of_nat (4 * 5)%nat)).
  { change (a64_fetch32 (a64_mem s5) (N.of_nat 20%nat) =
            a64_fetch32 (a64_mem s4) (N.of_nat 20%nat)).
    exact Hfetch32eq. }
  assert (Hfetch6 : a64_fetch_instr s5 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s5) (N.of_nat (4 * 5)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem4.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk5.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep6 : a64_step s5 = s6).
  { rewrite (a64_step_of_fetch s5 (a64_b 1%N) Hhalt5 Hfetch6).
    cbn [a64_is_control a64_exec].
    rewrite Hpc5.
    assert (Hpc5f : N.of_nat (4 * 5)%nat = 20%N) by reflexivity.
    rewrite Hpc5f, a64_rel_target_h_putc.
    unfold s6. reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate5. }
  assert (Hrun6 : a64_run 6%nat s = s6).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))) = s6).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6.
    reflexivity. }
  unfold lowA in *.
  rewrite Hrun6.
  split.
  { unfold s6. reflexivity. }
  split.
  { exact Hstate6. }
  split.
  { unfold s6. exact Hhalt5. }
  { unfold s6. change (a64_out s5 =
      a64_out s ++
        [N.land
          (N.land (nth r (lp_reg L) 0%N) a64_mask32)
          0xFF%N]).
    rewrite Hout5. reflexivity. }
Qed.

Definition a64_h_bool_result
    (s : A64State) (L : LPState) (a b : nat) : N :=
  let v13 := N.land (nth a (lp_reg L) 0%N) a64_mask32 in
  let v14 := N.land (nth b (lp_reg L) 0%N) a64_mask32 in
  let v16 := a64_logic_shift_val false a64_op_orr true 0%N v13 a64_shift_lsl 0%N in
  let v17 := a64_logic_shift_val false a64_op_orr true 0%N v14 a64_shift_lsl 0%N in
  let b0 := a64_ubfx_val false (a64_reg s 15) 0%N 1%N in
  let n0 := a64_sub_w 0%N (N.land b0 a64_mask32) in
  let a0 := a64_logic_eval a64_op_and (N.land v16 a64_mask32) (N.land v17 a64_mask32) in
  let c0 := a64_logic_eval a64_op_and (N.land a0 a64_mask32) (N.land n0 a64_mask32) in
  let b1 := a64_ubfx_val false (a64_reg s 15) 1%N 1%N in
  let n1 := a64_sub_w 0%N (N.land b1 a64_mask32) in
  let a1 := a64_logic_eval a64_op_and (N.land v16 a64_mask32) (N.land v14 a64_mask32) in
  let c1 := a64_logic_eval a64_op_and (N.land a1 a64_mask32) (N.land n1 a64_mask32) in
  let r1 := a64_logic_eval a64_op_orr (N.land c0 a64_mask32) (N.land c1 a64_mask32) in
  let b2 := a64_ubfx_val false (a64_reg s 15) 2%N 1%N in
  let n2 := a64_sub_w 0%N (N.land b2 a64_mask32) in
  let a2 := a64_logic_eval a64_op_and (N.land v13 a64_mask32) (N.land v17 a64_mask32) in
  let c2 := a64_logic_eval a64_op_and (N.land a2 a64_mask32) (N.land n2 a64_mask32) in
  let r2 := a64_logic_eval a64_op_orr (N.land r1 a64_mask32) (N.land c2 a64_mask32) in
  let b3 := a64_ubfx_val false (a64_reg s 15) 3%N 1%N in
  let n3 := a64_sub_w 0%N (N.land b3 a64_mask32) in
  let a3 := a64_logic_eval a64_op_and (N.land v13 a64_mask32) (N.land v14 a64_mask32) in
  let c3 := a64_logic_eval a64_op_and (N.land a3 a64_mask32) (N.land n3 a64_mask32) in
  let r3 := a64_logic_eval a64_op_orr (N.land r2 a64_mask32) (N.land c3 a64_mask32) in
  r3.

Definition a64_h_bool_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_logic_shift false a64_op_orr true 16 31 13 a64_shift_lsl 0%N;
   a64_logic_shift false a64_op_orr true 17 31 14 a64_shift_lsl 0%N;
   a64_ubfx false 0 15 0%N 1%N;
   a64_neg_reg false 0 0;
   a64_logic_reg false a64_op_and 3 16 17;
   a64_logic_reg false a64_op_and 2 3 0;
   a64_ubfx false 0 15 1%N 1%N;
   a64_neg_reg false 0 0;
   a64_logic_reg false a64_op_and 3 16 14;
   a64_logic_reg false a64_op_and 3 3 0;
   a64_logic_reg false a64_op_orr 2 2 3;
   a64_ubfx false 0 15 2%N 1%N;
   a64_neg_reg false 0 0;
   a64_logic_reg false a64_op_and 3 13 17;
   a64_logic_reg false a64_op_and 3 3 0;
   a64_logic_reg false a64_op_orr 2 2 3;
   a64_ubfx false 0 15 3%N 1%N;
   a64_neg_reg false 0 0;
   a64_logic_reg false a64_op_and 3 13 14;
   a64_logic_reg false a64_op_and 3 3 0;
   a64_logic_reg false a64_op_orr 2 2 3;
   a64_b 1%N].

Lemma a64_decode_h_bool0 :
  a64_decode_word (a64_word (a64_ldr_w_idx 13 21 10)) = Some (a64_ldr_w_idx 13 21 10).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool1 :
  a64_decode_word (a64_word (a64_ldr_w_idx 14 21 12)) = Some (a64_ldr_w_idx 14 21 12).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool2 :
  a64_decode_word (a64_word (a64_logic_shift false a64_op_orr true 16 31 13 a64_shift_lsl 0%N)) = Some (a64_logic_shift false a64_op_orr true 16 31 13 a64_shift_lsl 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool3 :
  a64_decode_word (a64_word (a64_logic_shift false a64_op_orr true 17 31 14 a64_shift_lsl 0%N)) = Some (a64_logic_shift false a64_op_orr true 17 31 14 a64_shift_lsl 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool4 :
  a64_decode_word (a64_word (a64_ubfx false 0 15 0%N 1%N)) = Some (a64_ubfx false 0 15 0%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool5 :
  a64_decode_word (a64_word (a64_neg_reg false 0 0)) = Some (a64_neg_reg false 0 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool6 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_and 3 16 17)) = Some (a64_logic_reg false a64_op_and 3 16 17).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool7 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_and 2 3 0)) = Some (a64_logic_reg false a64_op_and 2 3 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool8 :
  a64_decode_word (a64_word (a64_ubfx false 0 15 1%N 1%N)) = Some (a64_ubfx false 0 15 1%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool9 :
  a64_decode_word (a64_word (a64_neg_reg false 0 0)) = Some (a64_neg_reg false 0 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool10 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_and 3 16 14)) = Some (a64_logic_reg false a64_op_and 3 16 14).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool11 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_and 3 3 0)) = Some (a64_logic_reg false a64_op_and 3 3 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool12 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_orr 2 2 3)) = Some (a64_logic_reg false a64_op_orr 2 2 3).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool13 :
  a64_decode_word (a64_word (a64_ubfx false 0 15 2%N 1%N)) = Some (a64_ubfx false 0 15 2%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool14 :
  a64_decode_word (a64_word (a64_neg_reg false 0 0)) = Some (a64_neg_reg false 0 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool15 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_and 3 13 17)) = Some (a64_logic_reg false a64_op_and 3 13 17).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool16 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_and 3 3 0)) = Some (a64_logic_reg false a64_op_and 3 3 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool17 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_orr 2 2 3)) = Some (a64_logic_reg false a64_op_orr 2 2 3).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool18 :
  a64_decode_word (a64_word (a64_ubfx false 0 15 3%N 1%N)) = Some (a64_ubfx false 0 15 3%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool19 :
  a64_decode_word (a64_word (a64_neg_reg false 0 0)) = Some (a64_neg_reg false 0 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool20 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_and 3 13 14)) = Some (a64_logic_reg false a64_op_and 3 13 14).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool21 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_and 3 3 0)) = Some (a64_logic_reg false a64_op_and 3 3 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool22 :
  a64_decode_word (a64_word (a64_logic_reg false a64_op_orr 2 2 3)) = Some (a64_logic_reg false a64_op_orr 2 2 3).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bool23 :
  a64_decode_word (a64_word (a64_b 1%N)) = Some (a64_b 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_bool0 :
  forall s,
    a64_exec (a64_ldr_w_idx 13 21 10) s =
    a64_set_reg s 13 (N.land (a64_mem s (a64_idx_addr false (a64_reg s 21) (a64_reg s 10))) a64_mask32).
Proof.
  intros. reflexivity.
Qed.

Lemma a64_exec_h_bool1 :
  forall s,
    a64_exec (a64_ldr_w_idx 14 21 12) s =
    a64_set_reg s 14 (N.land (a64_mem s (a64_idx_addr false (a64_reg s 21) (a64_reg s 12))) a64_mask32).
Proof.
  intros. reflexivity.
Qed.

Lemma a64_exec_h_bool2 :
  forall s,
    a64_exec (a64_logic_shift false a64_op_orr true 16 31 13 a64_shift_lsl 0%N) s =
    a64_set_reg s 16
      (a64_logic_shift_val false a64_op_orr true
        0%N (a64_reg s 13) a64_shift_lsl 0%N).
Proof.
  intros. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_bool3 :
  forall s,
    a64_exec (a64_logic_shift false a64_op_orr true 17 31 14 a64_shift_lsl 0%N) s =
    a64_set_reg s 17
      (a64_logic_shift_val false a64_op_orr true
        0%N (a64_reg s 14) a64_shift_lsl 0%N).
Proof.
  intros. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_bool4 :
  forall s,
    a64_exec (a64_ubfx false 0 15 0%N 1%N) s =
    a64_set_reg s 0
      (a64_ubfx_val false (a64_reg s 15) 0%N 1%N).
Proof.
  intros. reflexivity.
Qed.

Lemma a64_exec_h_bool5 :
  forall s,
    a64_exec (a64_neg_reg false 0 0) s =
    a64_set_reg s 0
      (a64_sub_w 0%N (N.land (a64_reg s 0) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta. cbn [a64_width_mask].
  reflexivity.
Qed.

Lemma a64_exec_h_bool6 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 3 16 17) s =
    a64_set_reg s 3
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 16) a64_mask32)
        (N.land (a64_reg s 17) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool7 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 2 3 0) s =
    a64_set_reg s 2
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 3) a64_mask32)
        (N.land (a64_reg s 0) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool8 :
  forall s,
    a64_exec (a64_ubfx false 0 15 1%N 1%N) s =
    a64_set_reg s 0
      (a64_ubfx_val false (a64_reg s 15) 1%N 1%N).
Proof.
  intros. reflexivity.
Qed.

Lemma a64_exec_h_bool9 :
  forall s,
    a64_exec (a64_neg_reg false 0 0) s =
    a64_set_reg s 0
      (a64_sub_w 0%N (N.land (a64_reg s 0) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta. cbn [a64_width_mask].
  reflexivity.
Qed.

Lemma a64_exec_h_bool10 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 3 16 14) s =
    a64_set_reg s 3
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 16) a64_mask32)
        (N.land (a64_reg s 14) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool11 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 3 3 0) s =
    a64_set_reg s 3
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 3) a64_mask32)
        (N.land (a64_reg s 0) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool12 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 2 2 3) s =
    a64_set_reg s 2
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 2) a64_mask32)
        (N.land (a64_reg s 3) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool13 :
  forall s,
    a64_exec (a64_ubfx false 0 15 2%N 1%N) s =
    a64_set_reg s 0
      (a64_ubfx_val false (a64_reg s 15) 2%N 1%N).
Proof.
  intros. reflexivity.
Qed.

Lemma a64_exec_h_bool14 :
  forall s,
    a64_exec (a64_neg_reg false 0 0) s =
    a64_set_reg s 0
      (a64_sub_w 0%N (N.land (a64_reg s 0) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta. cbn [a64_width_mask].
  reflexivity.
Qed.

Lemma a64_exec_h_bool15 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 3 13 17) s =
    a64_set_reg s 3
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 13) a64_mask32)
        (N.land (a64_reg s 17) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool16 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 3 3 0) s =
    a64_set_reg s 3
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 3) a64_mask32)
        (N.land (a64_reg s 0) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool17 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 2 2 3) s =
    a64_set_reg s 2
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 2) a64_mask32)
        (N.land (a64_reg s 3) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool18 :
  forall s,
    a64_exec (a64_ubfx false 0 15 3%N 1%N) s =
    a64_set_reg s 0
      (a64_ubfx_val false (a64_reg s 15) 3%N 1%N).
Proof.
  intros. reflexivity.
Qed.

Lemma a64_exec_h_bool19 :
  forall s,
    a64_exec (a64_neg_reg false 0 0) s =
    a64_set_reg s 0
      (a64_sub_w 0%N (N.land (a64_reg s 0) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta. cbn [a64_width_mask].
  reflexivity.
Qed.

Lemma a64_exec_h_bool20 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 3 13 14) s =
    a64_set_reg s 3
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 13) a64_mask32)
        (N.land (a64_reg s 14) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool21 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_and 3 3 0) s =
    a64_set_reg s 3
      (a64_logic_eval a64_op_and
        (N.land (a64_reg s 3) a64_mask32)
        (N.land (a64_reg s 0) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_h_bool22 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 2 2 3) s =
    a64_set_reg s 2
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 2) a64_mask32)
        (N.land (a64_reg s 3) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_rel_target_h_bool :
  a64_rel_target 92%N 1%N = 96%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_run_h_bool_program :
  forall bound tn L s rest a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_bool_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    a64_pc (a64_run 24%nat s) = 96%N /\
    A64GuestStateOk bound tn L (a64_run 24%nat s) /\
    a64_reg (a64_run 24%nat s) 2 =
      a64_h_bool_result s L a b /\
    a64_halted (a64_run 24%nat s) = false /\
    a64_out (a64_run 24%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Ha Hb.

  set (v13 := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  set (v14 := N.land (nth b (lp_reg L) 0%N) a64_mask32).
  set (v16 := a64_logic_shift_val false a64_op_orr true 0%N v13 a64_shift_lsl 0%N).
  set (v17 := a64_logic_shift_val false a64_op_orr true 0%N v14 a64_shift_lsl 0%N).
  set (b0 := a64_ubfx_val false (a64_reg s 15) 0%N 1%N).
  set (n0 := a64_sub_w 0%N (N.land b0 a64_mask32)).
  set (a0 := a64_logic_eval a64_op_and (N.land v16 a64_mask32) (N.land v17 a64_mask32)).
  set (c0 := a64_logic_eval a64_op_and (N.land a0 a64_mask32) (N.land n0 a64_mask32)).
  set (b1 := a64_ubfx_val false (a64_reg s 15) 1%N 1%N).
  set (n1 := a64_sub_w 0%N (N.land b1 a64_mask32)).
  set (a1 := a64_logic_eval a64_op_and (N.land v16 a64_mask32) (N.land v14 a64_mask32)).
  set (c1 := a64_logic_eval a64_op_and (N.land a1 a64_mask32) (N.land n1 a64_mask32)).
  set (r1 := a64_logic_eval a64_op_orr (N.land c0 a64_mask32) (N.land c1 a64_mask32)).
  set (b2 := a64_ubfx_val false (a64_reg s 15) 2%N 1%N).
  set (n2 := a64_sub_w 0%N (N.land b2 a64_mask32)).
  set (a2 := a64_logic_eval a64_op_and (N.land v13 a64_mask32) (N.land v17 a64_mask32)).
  set (c2 := a64_logic_eval a64_op_and (N.land a2 a64_mask32) (N.land n2 a64_mask32)).
  set (r2 := a64_logic_eval a64_op_orr (N.land r1 a64_mask32) (N.land c2 a64_mask32)).
  set (b3 := a64_ubfx_val false (a64_reg s 15) 3%N 1%N).
  set (n3 := a64_sub_w 0%N (N.land b3 a64_mask32)).
  set (a3 := a64_logic_eval a64_op_and (N.land v13 a64_mask32) (N.land v14 a64_mask32)).
  set (c3 := a64_logic_eval a64_op_and (N.land a3 a64_mask32) (N.land n3 a64_mask32)).
  set (r3 := a64_logic_eval a64_op_orr (N.land r2 a64_mask32) (N.land c3 a64_mask32)).
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 14 21 12) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_logic_shift false a64_op_orr true 16 31 13 a64_shift_lsl 0%N) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_logic_shift false a64_op_orr true 17 31 14 a64_shift_lsl 0%N) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_ubfx false 0 15 0%N 1%N) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_neg_reg false 0 0) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 3 16 17) s6) 28%N).
  set (s8 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 2 3 0) s7) 32%N).
  set (s9 := a64_set_pc
    (a64_exec (a64_ubfx false 0 15 1%N 1%N) s8) 36%N).
  set (s10 := a64_set_pc
    (a64_exec (a64_neg_reg false 0 0) s9) 40%N).
  set (s11 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 3 16 14) s10) 44%N).
  set (s12 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 3 3 0) s11) 48%N).
  set (s13 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 2 2 3) s12) 52%N).
  set (s14 := a64_set_pc
    (a64_exec (a64_ubfx false 0 15 2%N 1%N) s13) 56%N).
  set (s15 := a64_set_pc
    (a64_exec (a64_neg_reg false 0 0) s14) 60%N).
  set (s16 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 3 13 17) s15) 64%N).
  set (s17 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 3 3 0) s16) 68%N).
  set (s18 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 2 2 3) s17) 72%N).
  set (s19 := a64_set_pc
    (a64_exec (a64_ubfx false 0 15 3%N 1%N) s18) 76%N).
  set (s20 := a64_set_pc
    (a64_exec (a64_neg_reg false 0 0) s19) 80%N).
  set (s21 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 3 13 14) s20) 84%N).
  set (s22 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 3 3 0) s21) 88%N).
  set (s23 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 2 2 3) s22) 92%N).
  set (s24 := a64_set_pc s23 96%N).
  assert (Hk0 : (0 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk10 : (10 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk12 : (12 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk13 : (13 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk14 : (14 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk15 : (15 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk16 : (16 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk17 : (17 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk18 : (18 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk19 : (19 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk20 : (20 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk21 : (21 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk22 : (22 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hk23 : (23 < length a64_h_bool_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s8 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc9 : a64_pc s9 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hpc10 : a64_pc s10 = N.of_nat (4 * 10)%nat) by reflexivity.
  assert (Hpc11 : a64_pc s11 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hpc12 : a64_pc s12 = N.of_nat (4 * 12)%nat) by reflexivity.
  assert (Hpc13 : a64_pc s13 = N.of_nat (4 * 13)%nat) by reflexivity.
  assert (Hpc14 : a64_pc s14 = N.of_nat (4 * 14)%nat) by reflexivity.
  assert (Hpc15 : a64_pc s15 = N.of_nat (4 * 15)%nat) by reflexivity.
  assert (Hpc16 : a64_pc s16 = N.of_nat (4 * 16)%nat) by reflexivity.
  assert (Hpc17 : a64_pc s17 = N.of_nat (4 * 17)%nat) by reflexivity.
  assert (Hpc18 : a64_pc s18 = N.of_nat (4 * 18)%nat) by reflexivity.
  assert (Hpc19 : a64_pc s19 = N.of_nat (4 * 19)%nat) by reflexivity.
  assert (Hpc20 : a64_pc s20 = N.of_nat (4 * 20)%nat) by reflexivity.
  assert (Hpc21 : a64_pc s21 = N.of_nat (4 * 21)%nat) by reflexivity.
  assert (Hpc22 : a64_pc s22 = N.of_nat (4 * 22)%nat) by reflexivity.
  assert (Hpc23 : a64_pc s23 = N.of_nat (4 * 23)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_bool0. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_bool1. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_bool2. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_bool3. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_bool4. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_bool5. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_bool6. exact Hhalt6. }
  assert (Hhalt8 : a64_halted s8 = false).
  { unfold s8. rewrite a64_exec_h_bool7. exact Hhalt7. }
  assert (Hhalt9 : a64_halted s9 = false).
  { unfold s9. rewrite a64_exec_h_bool8. exact Hhalt8. }
  assert (Hhalt10 : a64_halted s10 = false).
  { unfold s10. rewrite a64_exec_h_bool9. exact Hhalt9. }
  assert (Hhalt11 : a64_halted s11 = false).
  { unfold s11. rewrite a64_exec_h_bool10. exact Hhalt10. }
  assert (Hhalt12 : a64_halted s12 = false).
  { unfold s12. rewrite a64_exec_h_bool11. exact Hhalt11. }
  assert (Hhalt13 : a64_halted s13 = false).
  { unfold s13. rewrite a64_exec_h_bool12. exact Hhalt12. }
  assert (Hhalt14 : a64_halted s14 = false).
  { unfold s14. rewrite a64_exec_h_bool13. exact Hhalt13. }
  assert (Hhalt15 : a64_halted s15 = false).
  { unfold s15. rewrite a64_exec_h_bool14. exact Hhalt14. }
  assert (Hhalt16 : a64_halted s16 = false).
  { unfold s16. rewrite a64_exec_h_bool15. exact Hhalt15. }
  assert (Hhalt17 : a64_halted s17 = false).
  { unfold s17. rewrite a64_exec_h_bool16. exact Hhalt16. }
  assert (Hhalt18 : a64_halted s18 = false).
  { unfold s18. rewrite a64_exec_h_bool17. exact Hhalt17. }
  assert (Hhalt19 : a64_halted s19 = false).
  { unfold s19. rewrite a64_exec_h_bool18. exact Hhalt18. }
  assert (Hhalt20 : a64_halted s20 = false).
  { unfold s20. rewrite a64_exec_h_bool19. exact Hhalt19. }
  assert (Hhalt21 : a64_halted s21 = false).
  { unfold s21. rewrite a64_exec_h_bool20. exact Hhalt20. }
  assert (Hhalt22 : a64_halted s22 = false).
  { unfold s22. rewrite a64_exec_h_bool21. exact Hhalt21. }
  assert (Hhalt23 : a64_halted s23 = false).
  { unfold s23. rewrite a64_exec_h_bool22. exact Hhalt22. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_bool_program rest).
  { unfold s1. rewrite a64_exec_h_bool0. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_bool_program rest).
  { unfold s2. rewrite a64_exec_h_bool1. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_bool_program rest).
  { unfold s3. rewrite a64_exec_h_bool2. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_bool_program rest).
  { unfold s4. rewrite a64_exec_h_bool3. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_bool_program rest).
  { unfold s5. rewrite a64_exec_h_bool4. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_bool_program rest).
  { unfold s6. rewrite a64_exec_h_bool5. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_bool_program rest).
  { unfold s7. rewrite a64_exec_h_bool6. exact Hmem6. }
  assert (Hmem8 : a64_mem s8 = a64_program_mem a64_h_bool_program rest).
  { unfold s8. rewrite a64_exec_h_bool7. exact Hmem7. }
  assert (Hmem9 : a64_mem s9 = a64_program_mem a64_h_bool_program rest).
  { unfold s9. rewrite a64_exec_h_bool8. exact Hmem8. }
  assert (Hmem10 : a64_mem s10 = a64_program_mem a64_h_bool_program rest).
  { unfold s10. rewrite a64_exec_h_bool9. exact Hmem9. }
  assert (Hmem11 : a64_mem s11 = a64_program_mem a64_h_bool_program rest).
  { unfold s11. rewrite a64_exec_h_bool10. exact Hmem10. }
  assert (Hmem12 : a64_mem s12 = a64_program_mem a64_h_bool_program rest).
  { unfold s12. rewrite a64_exec_h_bool11. exact Hmem11. }
  assert (Hmem13 : a64_mem s13 = a64_program_mem a64_h_bool_program rest).
  { unfold s13. rewrite a64_exec_h_bool12. exact Hmem12. }
  assert (Hmem14 : a64_mem s14 = a64_program_mem a64_h_bool_program rest).
  { unfold s14. rewrite a64_exec_h_bool13. exact Hmem13. }
  assert (Hmem15 : a64_mem s15 = a64_program_mem a64_h_bool_program rest).
  { unfold s15. rewrite a64_exec_h_bool14. exact Hmem14. }
  assert (Hmem16 : a64_mem s16 = a64_program_mem a64_h_bool_program rest).
  { unfold s16. rewrite a64_exec_h_bool15. exact Hmem15. }
  assert (Hmem17 : a64_mem s17 = a64_program_mem a64_h_bool_program rest).
  { unfold s17. rewrite a64_exec_h_bool16. exact Hmem16. }
  assert (Hmem18 : a64_mem s18 = a64_program_mem a64_h_bool_program rest).
  { unfold s18. rewrite a64_exec_h_bool17. exact Hmem17. }
  assert (Hmem19 : a64_mem s19 = a64_program_mem a64_h_bool_program rest).
  { unfold s19. rewrite a64_exec_h_bool18. exact Hmem18. }
  assert (Hmem20 : a64_mem s20 = a64_program_mem a64_h_bool_program rest).
  { unfold s20. rewrite a64_exec_h_bool19. exact Hmem19. }
  assert (Hmem21 : a64_mem s21 = a64_program_mem a64_h_bool_program rest).
  { unfold s21. rewrite a64_exec_h_bool20. exact Hmem20. }
  assert (Hmem22 : a64_mem s22 = a64_program_mem a64_h_bool_program rest).
  { unfold s22. rewrite a64_exec_h_bool21. exact Hmem21. }
  assert (Hmem23 : a64_mem s23 = a64_program_mem a64_h_bool_program rest).
  { unfold s23. rewrite a64_exec_h_bool22. exact Hmem22. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_bool0
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      1%nat s1 (a64_ldr_w_idx 14 21 12)
      Hk1 eq_refl a64_decode_h_bool1
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      2%nat s2 (a64_logic_shift false a64_op_orr true 16 31 13 a64_shift_lsl 0%N)
      Hk2 eq_refl a64_decode_h_bool2
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      3%nat s3 (a64_logic_shift false a64_op_orr true 17 31 14 a64_shift_lsl 0%N)
      Hk3 eq_refl a64_decode_h_bool3
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      4%nat s4 (a64_ubfx false 0 15 0%N 1%N)
      Hk4 eq_refl a64_decode_h_bool4
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      5%nat s5 (a64_neg_reg false 0 0)
      Hk5 eq_refl a64_decode_h_bool5
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      6%nat s6 (a64_logic_reg false a64_op_and 3 16 17)
      Hk6 eq_refl a64_decode_h_bool6
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      7%nat s7 (a64_logic_reg false a64_op_and 2 3 0)
      Hk7 eq_refl a64_decode_h_bool7
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw. unfold s8. rewrite Hpc7.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep9 : a64_step s8 = s9).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      8%nat s8 (a64_ubfx false 0 15 1%N 1%N)
      Hk8 eq_refl a64_decode_h_bool8
      Hpc8 Hmem8 Hhalt8 eq_refl) as Hraw.
    rewrite Hraw. unfold s9. rewrite Hpc8.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep10 : a64_step s9 = s10).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      9%nat s9 (a64_neg_reg false 0 0)
      Hk9 eq_refl a64_decode_h_bool9
      Hpc9 Hmem9 Hhalt9 eq_refl) as Hraw.
    rewrite Hraw. unfold s10. rewrite Hpc9.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep11 : a64_step s10 = s11).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      10%nat s10 (a64_logic_reg false a64_op_and 3 16 14)
      Hk10 eq_refl a64_decode_h_bool10
      Hpc10 Hmem10 Hhalt10 eq_refl) as Hraw.
    rewrite Hraw. unfold s11. rewrite Hpc10.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep12 : a64_step s11 = s12).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      11%nat s11 (a64_logic_reg false a64_op_and 3 3 0)
      Hk11 eq_refl a64_decode_h_bool11
      Hpc11 Hmem11 Hhalt11 eq_refl) as Hraw.
    rewrite Hraw. unfold s12. rewrite Hpc11.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep13 : a64_step s12 = s13).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      12%nat s12 (a64_logic_reg false a64_op_orr 2 2 3)
      Hk12 eq_refl a64_decode_h_bool12
      Hpc12 Hmem12 Hhalt12 eq_refl) as Hraw.
    rewrite Hraw. unfold s13. rewrite Hpc12.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep14 : a64_step s13 = s14).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      13%nat s13 (a64_ubfx false 0 15 2%N 1%N)
      Hk13 eq_refl a64_decode_h_bool13
      Hpc13 Hmem13 Hhalt13 eq_refl) as Hraw.
    rewrite Hraw. unfold s14. rewrite Hpc13.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep15 : a64_step s14 = s15).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      14%nat s14 (a64_neg_reg false 0 0)
      Hk14 eq_refl a64_decode_h_bool14
      Hpc14 Hmem14 Hhalt14 eq_refl) as Hraw.
    rewrite Hraw. unfold s15. rewrite Hpc14.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep16 : a64_step s15 = s16).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      15%nat s15 (a64_logic_reg false a64_op_and 3 13 17)
      Hk15 eq_refl a64_decode_h_bool15
      Hpc15 Hmem15 Hhalt15 eq_refl) as Hraw.
    rewrite Hraw. unfold s16. rewrite Hpc15.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep17 : a64_step s16 = s17).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      16%nat s16 (a64_logic_reg false a64_op_and 3 3 0)
      Hk16 eq_refl a64_decode_h_bool16
      Hpc16 Hmem16 Hhalt16 eq_refl) as Hraw.
    rewrite Hraw. unfold s17. rewrite Hpc16.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep18 : a64_step s17 = s18).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      17%nat s17 (a64_logic_reg false a64_op_orr 2 2 3)
      Hk17 eq_refl a64_decode_h_bool17
      Hpc17 Hmem17 Hhalt17 eq_refl) as Hraw.
    rewrite Hraw. unfold s18. rewrite Hpc17.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep19 : a64_step s18 = s19).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      18%nat s18 (a64_ubfx false 0 15 3%N 1%N)
      Hk18 eq_refl a64_decode_h_bool18
      Hpc18 Hmem18 Hhalt18 eq_refl) as Hraw.
    rewrite Hraw. unfold s19. rewrite Hpc18.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep20 : a64_step s19 = s20).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      19%nat s19 (a64_neg_reg false 0 0)
      Hk19 eq_refl a64_decode_h_bool19
      Hpc19 Hmem19 Hhalt19 eq_refl) as Hraw.
    rewrite Hraw. unfold s20. rewrite Hpc19.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep21 : a64_step s20 = s21).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      20%nat s20 (a64_logic_reg false a64_op_and 3 13 14)
      Hk20 eq_refl a64_decode_h_bool20
      Hpc20 Hmem20 Hhalt20 eq_refl) as Hraw.
    rewrite Hraw. unfold s21. rewrite Hpc20.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep22 : a64_step s21 = s22).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      21%nat s21 (a64_logic_reg false a64_op_and 3 3 0)
      Hk21 eq_refl a64_decode_h_bool21
      Hpc21 Hmem21 Hhalt21 eq_refl) as Hraw.
    rewrite Hraw. unfold s22. rewrite Hpc21.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep23 : a64_step s22 = s23).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bool_program rest
      22%nat s22 (a64_logic_reg false a64_op_orr 2 2 3)
      Hk22 eq_refl a64_decode_h_bool22
      Hpc22 Hmem22 Hhalt22 eq_refl) as Hraw.
    rewrite Hraw. unfold s23. rewrite Hpc22.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_bool0.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_bool1.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_bool2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_bool3.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_bool4.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_bool5.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. rewrite a64_exec_h_bool6.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate6. }
  assert (Hstate8 : A64GuestStateOk bound tn L s8).
  { unfold s8. rewrite a64_exec_h_bool7.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate7. }
  assert (Hstate9 : A64GuestStateOk bound tn L s9).
  { unfold s9. rewrite a64_exec_h_bool8.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate8. }
  assert (Hstate10 : A64GuestStateOk bound tn L s10).
  { unfold s10. rewrite a64_exec_h_bool9.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate9. }
  assert (Hstate11 : A64GuestStateOk bound tn L s11).
  { unfold s11. rewrite a64_exec_h_bool10.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate10. }
  assert (Hstate12 : A64GuestStateOk bound tn L s12).
  { unfold s12. rewrite a64_exec_h_bool11.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate11. }
  assert (Hstate13 : A64GuestStateOk bound tn L s13).
  { unfold s13. rewrite a64_exec_h_bool12.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate12. }
  assert (Hstate14 : A64GuestStateOk bound tn L s14).
  { unfold s14. rewrite a64_exec_h_bool13.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate13. }
  assert (Hstate15 : A64GuestStateOk bound tn L s15).
  { unfold s15. rewrite a64_exec_h_bool14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate14. }
  assert (Hstate16 : A64GuestStateOk bound tn L s16).
  { unfold s16. rewrite a64_exec_h_bool15.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate15. }
  assert (Hstate17 : A64GuestStateOk bound tn L s17).
  { unfold s17. rewrite a64_exec_h_bool16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate16. }
  assert (Hstate18 : A64GuestStateOk bound tn L s18).
  { unfold s18. rewrite a64_exec_h_bool17.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate17. }
  assert (Hstate19 : A64GuestStateOk bound tn L s19).
  { unfold s19. rewrite a64_exec_h_bool18.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate18. }
  assert (Hstate20 : A64GuestStateOk bound tn L s20).
  { unfold s20. rewrite a64_exec_h_bool19.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate19. }
  assert (Hstate21 : A64GuestStateOk bound tn L s21).
  { unfold s21. rewrite a64_exec_h_bool20.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate20. }
  assert (Hstate22 : A64GuestStateOk bound tn L s22).
  { unfold s22. rewrite a64_exec_h_bool21.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate21. }
  assert (Hstate23 : A64GuestStateOk bound tn L s23).
  { unfold s23. rewrite a64_exec_h_bool22.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate22. }
  assert (Hreg12_s0 : a64_reg s 12 = N.of_nat b).
  { exact Hidx12. }
  assert (Hreg15_s0 : a64_reg s 15 = a64_reg s 15).
  { reflexivity. }
  assert (Hreg13_s1 : a64_reg s1 13 = v13).
  { unfold s1, v13.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hreg12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_bool0.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s0. }
  assert (Hreg15_s1 : a64_reg s1 15 = a64_reg s 15).
  { unfold s1. rewrite a64_exec_h_bool0.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s0. }
  assert (Hreg14_s2 : a64_reg s2 14 = v14).
  { unfold s2, v14.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s1 14 12 b Hstate1 Hreg12_s1 Hb). }
  assert (Hreg12_s2 : a64_reg s2 12 = N.of_nat b).
  { unfold s2. rewrite a64_exec_h_bool1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s1. }
  assert (Hreg15_s2 : a64_reg s2 15 = a64_reg s 15).
  { unfold s2. rewrite a64_exec_h_bool1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s1. }
  assert (Hreg13_s2 : a64_reg s2 13 = v13).
  { unfold s2. rewrite a64_exec_h_bool1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s1. }
  assert (Hreg16_s3 : a64_reg s3 16 = v16).
  { unfold s3, v16. rewrite a64_exec_h_bool2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s2. reflexivity. }
  assert (Hreg12_s3 : a64_reg s3 12 = N.of_nat b).
  { unfold s3. rewrite a64_exec_h_bool2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s2. }
  assert (Hreg15_s3 : a64_reg s3 15 = a64_reg s 15).
  { unfold s3. rewrite a64_exec_h_bool2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s2. }
  assert (Hreg13_s3 : a64_reg s3 13 = v13).
  { unfold s3. rewrite a64_exec_h_bool2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s2. }
  assert (Hreg14_s3 : a64_reg s3 14 = v14).
  { unfold s3. rewrite a64_exec_h_bool2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s2. }
  assert (Hreg17_s4 : a64_reg s4 17 = v17).
  { unfold s4, v17. rewrite a64_exec_h_bool3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s3. reflexivity. }
  assert (Hreg12_s4 : a64_reg s4 12 = N.of_nat b).
  { unfold s4. rewrite a64_exec_h_bool3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s3. }
  assert (Hreg15_s4 : a64_reg s4 15 = a64_reg s 15).
  { unfold s4. rewrite a64_exec_h_bool3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s3. }
  assert (Hreg13_s4 : a64_reg s4 13 = v13).
  { unfold s4. rewrite a64_exec_h_bool3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s3. }
  assert (Hreg14_s4 : a64_reg s4 14 = v14).
  { unfold s4. rewrite a64_exec_h_bool3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s3. }
  assert (Hreg16_s4 : a64_reg s4 16 = v16).
  { unfold s4. rewrite a64_exec_h_bool3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s3. }
  assert (Hreg0_s5 : a64_reg s5 0 = b0).
  { unfold s5, b0. rewrite a64_exec_h_bool4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg15_s4. reflexivity. }
  assert (Hreg12_s5 : a64_reg s5 12 = N.of_nat b).
  { unfold s5. rewrite a64_exec_h_bool4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s4. }
  assert (Hreg15_s5 : a64_reg s5 15 = a64_reg s 15).
  { unfold s5. rewrite a64_exec_h_bool4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s4. }
  assert (Hreg13_s5 : a64_reg s5 13 = v13).
  { unfold s5. rewrite a64_exec_h_bool4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s4. }
  assert (Hreg14_s5 : a64_reg s5 14 = v14).
  { unfold s5. rewrite a64_exec_h_bool4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s4. }
  assert (Hreg16_s5 : a64_reg s5 16 = v16).
  { unfold s5. rewrite a64_exec_h_bool4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s4. }
  assert (Hreg17_s5 : a64_reg s5 17 = v17).
  { unfold s5. rewrite a64_exec_h_bool4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s4. }
  assert (Hreg0_s6 : a64_reg s6 0 = n0).
  { unfold s6, n0. rewrite a64_exec_h_bool5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg0_s5. reflexivity. }
  assert (Hreg12_s6 : a64_reg s6 12 = N.of_nat b).
  { unfold s6. rewrite a64_exec_h_bool5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s5. }
  assert (Hreg15_s6 : a64_reg s6 15 = a64_reg s 15).
  { unfold s6. rewrite a64_exec_h_bool5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s5. }
  assert (Hreg13_s6 : a64_reg s6 13 = v13).
  { unfold s6. rewrite a64_exec_h_bool5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s5. }
  assert (Hreg14_s6 : a64_reg s6 14 = v14).
  { unfold s6. rewrite a64_exec_h_bool5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s5. }
  assert (Hreg16_s6 : a64_reg s6 16 = v16).
  { unfold s6. rewrite a64_exec_h_bool5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s5. }
  assert (Hreg17_s6 : a64_reg s6 17 = v17).
  { unfold s6. rewrite a64_exec_h_bool5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s5. }
  assert (Hreg3_s7 : a64_reg s7 3 = a0).
  { unfold s7, a0. rewrite a64_exec_h_bool6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg16_s6, Hreg17_s6. reflexivity. }
  assert (Hreg12_s7 : a64_reg s7 12 = N.of_nat b).
  { unfold s7. rewrite a64_exec_h_bool6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s6. }
  assert (Hreg15_s7 : a64_reg s7 15 = a64_reg s 15).
  { unfold s7. rewrite a64_exec_h_bool6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s6. }
  assert (Hreg13_s7 : a64_reg s7 13 = v13).
  { unfold s7. rewrite a64_exec_h_bool6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s6. }
  assert (Hreg14_s7 : a64_reg s7 14 = v14).
  { unfold s7. rewrite a64_exec_h_bool6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s6. }
  assert (Hreg16_s7 : a64_reg s7 16 = v16).
  { unfold s7. rewrite a64_exec_h_bool6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s6. }
  assert (Hreg17_s7 : a64_reg s7 17 = v17).
  { unfold s7. rewrite a64_exec_h_bool6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s6. }
  assert (Hreg0_s7 : a64_reg s7 0 = n0).
  { unfold s7. rewrite a64_exec_h_bool6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s6. }
  assert (Hreg2_s8 : a64_reg s8 2 = c0).
  { unfold s8, c0. rewrite a64_exec_h_bool7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg3_s7, Hreg0_s7. reflexivity. }
  assert (Hreg12_s8 : a64_reg s8 12 = N.of_nat b).
  { unfold s8. rewrite a64_exec_h_bool7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s7. }
  assert (Hreg15_s8 : a64_reg s8 15 = a64_reg s 15).
  { unfold s8. rewrite a64_exec_h_bool7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s7. }
  assert (Hreg13_s8 : a64_reg s8 13 = v13).
  { unfold s8. rewrite a64_exec_h_bool7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s7. }
  assert (Hreg14_s8 : a64_reg s8 14 = v14).
  { unfold s8. rewrite a64_exec_h_bool7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s7. }
  assert (Hreg16_s8 : a64_reg s8 16 = v16).
  { unfold s8. rewrite a64_exec_h_bool7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s7. }
  assert (Hreg17_s8 : a64_reg s8 17 = v17).
  { unfold s8. rewrite a64_exec_h_bool7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s7. }
  assert (Hreg0_s8 : a64_reg s8 0 = n0).
  { unfold s8. rewrite a64_exec_h_bool7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s7. }
  assert (Hreg3_s8 : a64_reg s8 3 = a0).
  { unfold s8. rewrite a64_exec_h_bool7.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s7. }
  assert (Hreg0_s9 : a64_reg s9 0 = b1).
  { unfold s9, b1. rewrite a64_exec_h_bool8.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg15_s8. reflexivity. }
  assert (Hreg12_s9 : a64_reg s9 12 = N.of_nat b).
  { unfold s9. rewrite a64_exec_h_bool8.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s8. }
  assert (Hreg15_s9 : a64_reg s9 15 = a64_reg s 15).
  { unfold s9. rewrite a64_exec_h_bool8.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s8. }
  assert (Hreg13_s9 : a64_reg s9 13 = v13).
  { unfold s9. rewrite a64_exec_h_bool8.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s8. }
  assert (Hreg14_s9 : a64_reg s9 14 = v14).
  { unfold s9. rewrite a64_exec_h_bool8.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s8. }
  assert (Hreg16_s9 : a64_reg s9 16 = v16).
  { unfold s9. rewrite a64_exec_h_bool8.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s8. }
  assert (Hreg17_s9 : a64_reg s9 17 = v17).
  { unfold s9. rewrite a64_exec_h_bool8.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s8. }
  assert (Hreg3_s9 : a64_reg s9 3 = a0).
  { unfold s9. rewrite a64_exec_h_bool8.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s8. }
  assert (Hreg2_s9 : a64_reg s9 2 = c0).
  { unfold s9. rewrite a64_exec_h_bool8.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s8. }
  assert (Hreg0_s10 : a64_reg s10 0 = n1).
  { unfold s10, n1. rewrite a64_exec_h_bool9.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg0_s9. reflexivity. }
  assert (Hreg12_s10 : a64_reg s10 12 = N.of_nat b).
  { unfold s10. rewrite a64_exec_h_bool9.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s9. }
  assert (Hreg15_s10 : a64_reg s10 15 = a64_reg s 15).
  { unfold s10. rewrite a64_exec_h_bool9.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s9. }
  assert (Hreg13_s10 : a64_reg s10 13 = v13).
  { unfold s10. rewrite a64_exec_h_bool9.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s9. }
  assert (Hreg14_s10 : a64_reg s10 14 = v14).
  { unfold s10. rewrite a64_exec_h_bool9.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s9. }
  assert (Hreg16_s10 : a64_reg s10 16 = v16).
  { unfold s10. rewrite a64_exec_h_bool9.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s9. }
  assert (Hreg17_s10 : a64_reg s10 17 = v17).
  { unfold s10. rewrite a64_exec_h_bool9.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s9. }
  assert (Hreg3_s10 : a64_reg s10 3 = a0).
  { unfold s10. rewrite a64_exec_h_bool9.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s9. }
  assert (Hreg2_s10 : a64_reg s10 2 = c0).
  { unfold s10. rewrite a64_exec_h_bool9.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s9. }
  assert (Hreg3_s11 : a64_reg s11 3 = a1).
  { unfold s11, a1. rewrite a64_exec_h_bool10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg16_s10, Hreg14_s10. reflexivity. }
  assert (Hreg12_s11 : a64_reg s11 12 = N.of_nat b).
  { unfold s11. rewrite a64_exec_h_bool10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s10. }
  assert (Hreg15_s11 : a64_reg s11 15 = a64_reg s 15).
  { unfold s11. rewrite a64_exec_h_bool10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s10. }
  assert (Hreg13_s11 : a64_reg s11 13 = v13).
  { unfold s11. rewrite a64_exec_h_bool10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s10. }
  assert (Hreg14_s11 : a64_reg s11 14 = v14).
  { unfold s11. rewrite a64_exec_h_bool10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s10. }
  assert (Hreg16_s11 : a64_reg s11 16 = v16).
  { unfold s11. rewrite a64_exec_h_bool10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s10. }
  assert (Hreg17_s11 : a64_reg s11 17 = v17).
  { unfold s11. rewrite a64_exec_h_bool10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s10. }
  assert (Hreg2_s11 : a64_reg s11 2 = c0).
  { unfold s11. rewrite a64_exec_h_bool10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s10. }
  assert (Hreg0_s11 : a64_reg s11 0 = n1).
  { unfold s11. rewrite a64_exec_h_bool10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s10. }
  assert (Hreg3_s12 : a64_reg s12 3 = c1).
  { unfold s12, c1. rewrite a64_exec_h_bool11.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg3_s11, Hreg0_s11. reflexivity. }
  assert (Hreg12_s12 : a64_reg s12 12 = N.of_nat b).
  { unfold s12. rewrite a64_exec_h_bool11.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s11. }
  assert (Hreg15_s12 : a64_reg s12 15 = a64_reg s 15).
  { unfold s12. rewrite a64_exec_h_bool11.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s11. }
  assert (Hreg13_s12 : a64_reg s12 13 = v13).
  { unfold s12. rewrite a64_exec_h_bool11.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s11. }
  assert (Hreg14_s12 : a64_reg s12 14 = v14).
  { unfold s12. rewrite a64_exec_h_bool11.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s11. }
  assert (Hreg16_s12 : a64_reg s12 16 = v16).
  { unfold s12. rewrite a64_exec_h_bool11.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s11. }
  assert (Hreg17_s12 : a64_reg s12 17 = v17).
  { unfold s12. rewrite a64_exec_h_bool11.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s11. }
  assert (Hreg2_s12 : a64_reg s12 2 = c0).
  { unfold s12. rewrite a64_exec_h_bool11.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s11. }
  assert (Hreg0_s12 : a64_reg s12 0 = n1).
  { unfold s12. rewrite a64_exec_h_bool11.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s11. }
  assert (Hreg2_s13 : a64_reg s13 2 = r1).
  { unfold s13, r1. rewrite a64_exec_h_bool12.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s12, Hreg3_s12. reflexivity. }
  assert (Hreg12_s13 : a64_reg s13 12 = N.of_nat b).
  { unfold s13. rewrite a64_exec_h_bool12.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s12. }
  assert (Hreg15_s13 : a64_reg s13 15 = a64_reg s 15).
  { unfold s13. rewrite a64_exec_h_bool12.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s12. }
  assert (Hreg13_s13 : a64_reg s13 13 = v13).
  { unfold s13. rewrite a64_exec_h_bool12.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s12. }
  assert (Hreg14_s13 : a64_reg s13 14 = v14).
  { unfold s13. rewrite a64_exec_h_bool12.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s12. }
  assert (Hreg16_s13 : a64_reg s13 16 = v16).
  { unfold s13. rewrite a64_exec_h_bool12.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s12. }
  assert (Hreg17_s13 : a64_reg s13 17 = v17).
  { unfold s13. rewrite a64_exec_h_bool12.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s12. }
  assert (Hreg0_s13 : a64_reg s13 0 = n1).
  { unfold s13. rewrite a64_exec_h_bool12.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s12. }
  assert (Hreg3_s13 : a64_reg s13 3 = c1).
  { unfold s13. rewrite a64_exec_h_bool12.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s12. }
  assert (Hreg0_s14 : a64_reg s14 0 = b2).
  { unfold s14, b2. rewrite a64_exec_h_bool13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg15_s13. reflexivity. }
  assert (Hreg12_s14 : a64_reg s14 12 = N.of_nat b).
  { unfold s14. rewrite a64_exec_h_bool13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s13. }
  assert (Hreg15_s14 : a64_reg s14 15 = a64_reg s 15).
  { unfold s14. rewrite a64_exec_h_bool13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s13. }
  assert (Hreg13_s14 : a64_reg s14 13 = v13).
  { unfold s14. rewrite a64_exec_h_bool13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s13. }
  assert (Hreg14_s14 : a64_reg s14 14 = v14).
  { unfold s14. rewrite a64_exec_h_bool13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s13. }
  assert (Hreg16_s14 : a64_reg s14 16 = v16).
  { unfold s14. rewrite a64_exec_h_bool13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s13. }
  assert (Hreg17_s14 : a64_reg s14 17 = v17).
  { unfold s14. rewrite a64_exec_h_bool13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s13. }
  assert (Hreg3_s14 : a64_reg s14 3 = c1).
  { unfold s14. rewrite a64_exec_h_bool13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s13. }
  assert (Hreg2_s14 : a64_reg s14 2 = r1).
  { unfold s14. rewrite a64_exec_h_bool13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s13. }
  assert (Hreg0_s15 : a64_reg s15 0 = n2).
  { unfold s15, n2. rewrite a64_exec_h_bool14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg0_s14. reflexivity. }
  assert (Hreg12_s15 : a64_reg s15 12 = N.of_nat b).
  { unfold s15. rewrite a64_exec_h_bool14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s14. }
  assert (Hreg15_s15 : a64_reg s15 15 = a64_reg s 15).
  { unfold s15. rewrite a64_exec_h_bool14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s14. }
  assert (Hreg13_s15 : a64_reg s15 13 = v13).
  { unfold s15. rewrite a64_exec_h_bool14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s14. }
  assert (Hreg14_s15 : a64_reg s15 14 = v14).
  { unfold s15. rewrite a64_exec_h_bool14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s14. }
  assert (Hreg16_s15 : a64_reg s15 16 = v16).
  { unfold s15. rewrite a64_exec_h_bool14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s14. }
  assert (Hreg17_s15 : a64_reg s15 17 = v17).
  { unfold s15. rewrite a64_exec_h_bool14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s14. }
  assert (Hreg3_s15 : a64_reg s15 3 = c1).
  { unfold s15. rewrite a64_exec_h_bool14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s14. }
  assert (Hreg2_s15 : a64_reg s15 2 = r1).
  { unfold s15. rewrite a64_exec_h_bool14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s14. }
  assert (Hreg3_s16 : a64_reg s16 3 = a2).
  { unfold s16, a2. rewrite a64_exec_h_bool15.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s15, Hreg17_s15. reflexivity. }
  assert (Hreg12_s16 : a64_reg s16 12 = N.of_nat b).
  { unfold s16. rewrite a64_exec_h_bool15.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s15. }
  assert (Hreg15_s16 : a64_reg s16 15 = a64_reg s 15).
  { unfold s16. rewrite a64_exec_h_bool15.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s15. }
  assert (Hreg13_s16 : a64_reg s16 13 = v13).
  { unfold s16. rewrite a64_exec_h_bool15.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s15. }
  assert (Hreg14_s16 : a64_reg s16 14 = v14).
  { unfold s16. rewrite a64_exec_h_bool15.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s15. }
  assert (Hreg16_s16 : a64_reg s16 16 = v16).
  { unfold s16. rewrite a64_exec_h_bool15.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s15. }
  assert (Hreg17_s16 : a64_reg s16 17 = v17).
  { unfold s16. rewrite a64_exec_h_bool15.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s15. }
  assert (Hreg2_s16 : a64_reg s16 2 = r1).
  { unfold s16. rewrite a64_exec_h_bool15.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s15. }
  assert (Hreg0_s16 : a64_reg s16 0 = n2).
  { unfold s16. rewrite a64_exec_h_bool15.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s15. }
  assert (Hreg3_s17 : a64_reg s17 3 = c2).
  { unfold s17, c2. rewrite a64_exec_h_bool16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg3_s16, Hreg0_s16. reflexivity. }
  assert (Hreg12_s17 : a64_reg s17 12 = N.of_nat b).
  { unfold s17. rewrite a64_exec_h_bool16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s16. }
  assert (Hreg15_s17 : a64_reg s17 15 = a64_reg s 15).
  { unfold s17. rewrite a64_exec_h_bool16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s16. }
  assert (Hreg13_s17 : a64_reg s17 13 = v13).
  { unfold s17. rewrite a64_exec_h_bool16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s16. }
  assert (Hreg14_s17 : a64_reg s17 14 = v14).
  { unfold s17. rewrite a64_exec_h_bool16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s16. }
  assert (Hreg16_s17 : a64_reg s17 16 = v16).
  { unfold s17. rewrite a64_exec_h_bool16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s16. }
  assert (Hreg17_s17 : a64_reg s17 17 = v17).
  { unfold s17. rewrite a64_exec_h_bool16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s16. }
  assert (Hreg2_s17 : a64_reg s17 2 = r1).
  { unfold s17. rewrite a64_exec_h_bool16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s16. }
  assert (Hreg0_s17 : a64_reg s17 0 = n2).
  { unfold s17. rewrite a64_exec_h_bool16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s16. }
  assert (Hreg2_s18 : a64_reg s18 2 = r2).
  { unfold s18, r2. rewrite a64_exec_h_bool17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s17, Hreg3_s17. reflexivity. }
  assert (Hreg12_s18 : a64_reg s18 12 = N.of_nat b).
  { unfold s18. rewrite a64_exec_h_bool17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s17. }
  assert (Hreg15_s18 : a64_reg s18 15 = a64_reg s 15).
  { unfold s18. rewrite a64_exec_h_bool17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s17. }
  assert (Hreg13_s18 : a64_reg s18 13 = v13).
  { unfold s18. rewrite a64_exec_h_bool17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s17. }
  assert (Hreg14_s18 : a64_reg s18 14 = v14).
  { unfold s18. rewrite a64_exec_h_bool17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s17. }
  assert (Hreg16_s18 : a64_reg s18 16 = v16).
  { unfold s18. rewrite a64_exec_h_bool17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s17. }
  assert (Hreg17_s18 : a64_reg s18 17 = v17).
  { unfold s18. rewrite a64_exec_h_bool17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s17. }
  assert (Hreg0_s18 : a64_reg s18 0 = n2).
  { unfold s18. rewrite a64_exec_h_bool17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s17. }
  assert (Hreg3_s18 : a64_reg s18 3 = c2).
  { unfold s18. rewrite a64_exec_h_bool17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s17. }
  assert (Hreg0_s19 : a64_reg s19 0 = b3).
  { unfold s19, b3. rewrite a64_exec_h_bool18.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg15_s18. reflexivity. }
  assert (Hreg12_s19 : a64_reg s19 12 = N.of_nat b).
  { unfold s19. rewrite a64_exec_h_bool18.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s18. }
  assert (Hreg15_s19 : a64_reg s19 15 = a64_reg s 15).
  { unfold s19. rewrite a64_exec_h_bool18.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s18. }
  assert (Hreg13_s19 : a64_reg s19 13 = v13).
  { unfold s19. rewrite a64_exec_h_bool18.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s18. }
  assert (Hreg14_s19 : a64_reg s19 14 = v14).
  { unfold s19. rewrite a64_exec_h_bool18.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s18. }
  assert (Hreg16_s19 : a64_reg s19 16 = v16).
  { unfold s19. rewrite a64_exec_h_bool18.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s18. }
  assert (Hreg17_s19 : a64_reg s19 17 = v17).
  { unfold s19. rewrite a64_exec_h_bool18.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s18. }
  assert (Hreg3_s19 : a64_reg s19 3 = c2).
  { unfold s19. rewrite a64_exec_h_bool18.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s18. }
  assert (Hreg2_s19 : a64_reg s19 2 = r2).
  { unfold s19. rewrite a64_exec_h_bool18.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s18. }
  assert (Hreg0_s20 : a64_reg s20 0 = n3).
  { unfold s20, n3. rewrite a64_exec_h_bool19.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg0_s19. reflexivity. }
  assert (Hreg12_s20 : a64_reg s20 12 = N.of_nat b).
  { unfold s20. rewrite a64_exec_h_bool19.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s19. }
  assert (Hreg15_s20 : a64_reg s20 15 = a64_reg s 15).
  { unfold s20. rewrite a64_exec_h_bool19.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s19. }
  assert (Hreg13_s20 : a64_reg s20 13 = v13).
  { unfold s20. rewrite a64_exec_h_bool19.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s19. }
  assert (Hreg14_s20 : a64_reg s20 14 = v14).
  { unfold s20. rewrite a64_exec_h_bool19.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s19. }
  assert (Hreg16_s20 : a64_reg s20 16 = v16).
  { unfold s20. rewrite a64_exec_h_bool19.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s19. }
  assert (Hreg17_s20 : a64_reg s20 17 = v17).
  { unfold s20. rewrite a64_exec_h_bool19.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s19. }
  assert (Hreg3_s20 : a64_reg s20 3 = c2).
  { unfold s20. rewrite a64_exec_h_bool19.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s19. }
  assert (Hreg2_s20 : a64_reg s20 2 = r2).
  { unfold s20. rewrite a64_exec_h_bool19.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s19. }
  assert (Hreg3_s21 : a64_reg s21 3 = a3).
  { unfold s21, a3. rewrite a64_exec_h_bool20.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s20, Hreg14_s20. reflexivity. }
  assert (Hreg12_s21 : a64_reg s21 12 = N.of_nat b).
  { unfold s21. rewrite a64_exec_h_bool20.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s20. }
  assert (Hreg15_s21 : a64_reg s21 15 = a64_reg s 15).
  { unfold s21. rewrite a64_exec_h_bool20.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s20. }
  assert (Hreg13_s21 : a64_reg s21 13 = v13).
  { unfold s21. rewrite a64_exec_h_bool20.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s20. }
  assert (Hreg14_s21 : a64_reg s21 14 = v14).
  { unfold s21. rewrite a64_exec_h_bool20.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s20. }
  assert (Hreg16_s21 : a64_reg s21 16 = v16).
  { unfold s21. rewrite a64_exec_h_bool20.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s20. }
  assert (Hreg17_s21 : a64_reg s21 17 = v17).
  { unfold s21. rewrite a64_exec_h_bool20.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s20. }
  assert (Hreg2_s21 : a64_reg s21 2 = r2).
  { unfold s21. rewrite a64_exec_h_bool20.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s20. }
  assert (Hreg0_s21 : a64_reg s21 0 = n3).
  { unfold s21. rewrite a64_exec_h_bool20.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s20. }
  assert (Hreg3_s22 : a64_reg s22 3 = c3).
  { unfold s22, c3. rewrite a64_exec_h_bool21.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg3_s21, Hreg0_s21. reflexivity. }
  assert (Hreg12_s22 : a64_reg s22 12 = N.of_nat b).
  { unfold s22. rewrite a64_exec_h_bool21.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s21. }
  assert (Hreg15_s22 : a64_reg s22 15 = a64_reg s 15).
  { unfold s22. rewrite a64_exec_h_bool21.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s21. }
  assert (Hreg13_s22 : a64_reg s22 13 = v13).
  { unfold s22. rewrite a64_exec_h_bool21.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s21. }
  assert (Hreg14_s22 : a64_reg s22 14 = v14).
  { unfold s22. rewrite a64_exec_h_bool21.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s21. }
  assert (Hreg16_s22 : a64_reg s22 16 = v16).
  { unfold s22. rewrite a64_exec_h_bool21.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s21. }
  assert (Hreg17_s22 : a64_reg s22 17 = v17).
  { unfold s22. rewrite a64_exec_h_bool21.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s21. }
  assert (Hreg2_s22 : a64_reg s22 2 = r2).
  { unfold s22. rewrite a64_exec_h_bool21.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s21. }
  assert (Hreg0_s22 : a64_reg s22 0 = n3).
  { unfold s22. rewrite a64_exec_h_bool21.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s21. }
  assert (Hreg2_s23 : a64_reg s23 2 = r3).
  { unfold s23, r3. rewrite a64_exec_h_bool22.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s22, Hreg3_s22. reflexivity. }
  assert (Hreg12_s23 : a64_reg s23 12 = N.of_nat b).
  { unfold s23. rewrite a64_exec_h_bool22.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg12_s22. }
  assert (Hreg15_s23 : a64_reg s23 15 = a64_reg s 15).
  { unfold s23. rewrite a64_exec_h_bool22.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg15_s22. }
  assert (Hreg13_s23 : a64_reg s23 13 = v13).
  { unfold s23. rewrite a64_exec_h_bool22.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s22. }
  assert (Hreg14_s23 : a64_reg s23 14 = v14).
  { unfold s23. rewrite a64_exec_h_bool22.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg14_s22. }
  assert (Hreg16_s23 : a64_reg s23 16 = v16).
  { unfold s23. rewrite a64_exec_h_bool22.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s22. }
  assert (Hreg17_s23 : a64_reg s23 17 = v17).
  { unfold s23. rewrite a64_exec_h_bool22.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg17_s22. }
  assert (Hreg0_s23 : a64_reg s23 0 = n3).
  { unfold s23. rewrite a64_exec_h_bool22.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s22. }
  assert (Hreg3_s23 : a64_reg s23 3 = c3).
  { unfold s23. rewrite a64_exec_h_bool22.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg3_s22. }
  assert (Hhalt24 : a64_halted s24 = false).
  { unfold s24. exact Hhalt23. }
  assert (Hmem24 : a64_mem s24 = a64_program_mem a64_h_bool_program rest).
  { unfold s24. exact Hmem23. }
  assert (Hstep24 : a64_step s23 = s24).
  { pose proof (a64_step_program_nth_control a64_h_bool_program rest
      23%nat s23 (a64_b 1%N)
      Hk23 eq_refl a64_decode_h_bool23
      Hpc23 Hmem23 Hhalt23 eq_refl) as Hraw.
    rewrite Hraw. unfold s24, a64_exec.
    rewrite Hpc23.
    assert (Hpc23f : N.of_nat (4 * 23)%nat = 92%N) by reflexivity.
    rewrite Hpc23f, a64_rel_target_h_bool.
    reflexivity. }
  assert (Hstate24 : A64GuestStateOk bound tn L s24).
  { unfold s24. apply a64_guest_state_ok_set_pc. exact Hstate23. }
  assert (Hrun24 : a64_run 24%nat s = s24).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))))))))))))))))))) = s24).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8, Hstep9, Hstep10, Hstep11, Hstep12,
      Hstep13, Hstep14, Hstep15, Hstep16, Hstep17, Hstep18,
      Hstep19, Hstep20, Hstep21, Hstep22, Hstep23, Hstep24.
    reflexivity. }
  unfold v13, v14, v16, v17, b0, n0, a0, c0, b1, n1, a1, c1, r1, b2, n2, a2, c2, r2, b3, n3, a3, c3, r3 in *.
  rewrite Hrun24.
  split.
  { unfold s24. reflexivity. }
  split.
  { exact Hstate24. }
  split.
  { unfold s24. change (a64_reg s23 2 = a64_h_bool_result s L a b).
    exact Hreg2_s23. }
  split.
  { unfold s24. exact Hhalt23. }
  { unfold s24. reflexivity. }
Qed.

Definition a64_h_vpeek_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_subs_w_imm 31 13 2000%N;
   a64_b_cond 2%N 4%N;
   a64_ldrh_w_idx 2 27 13;
   a64_str_w_idx 2 21 9;
   a64_b 1%N].

Definition a64_h_vpeek_value
    (s : A64State) (L : LPState) (a : nat) : N :=
  N.land
    (N.land
      (a64_mem s
        (a64_idx_addr_scaled 1%N (a64_reg s 27)
          (N.land (nth a (lp_reg L) 0%N) a64_mask32)))
      0xFFFF%N)
    a64_mask32.

Lemma a64_decode_h_vpeek_cmp :
  a64_decode_word (a64_word (a64_subs_w_imm 31 13 2000%N)) =
  Some (a64_subs_w_imm 31 13 2000%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_vpeek_bcond :
  a64_decode_word (a64_word (a64_b_cond 2%N 4%N)) =
  Some (a64_b_cond 2%N 4%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_vpeek_ldrh :
  a64_decode_word (a64_word (a64_ldrh_w_idx 2 27 13)) =
  Some (a64_ldrh_w_idx 2 27 13).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_vpeek_str :
  a64_decode_word (a64_word (a64_str_w_idx 2 21 9)) =
  Some (a64_str_w_idx 2 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_vpeek :
  a64_rel_target19 8%N 4%N = 24%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_vpeek_loop :
  a64_rel_target 20%N 1%N = 24%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_vpeek_cmp :
  forall s,
    a64_exec (a64_subs_w_imm 31 13 2000%N) s =
    a64_set_nzcv s
      (N.eqb
        (a64_sub_w (N.land (a64_reg s 13) a64_mask32) 2000%N) 0%N)
      (N.leb 2000%N (N.land (a64_reg s 13) a64_mask32))
      (a64_sign_bit false
        (a64_sub_w (N.land (a64_reg s 13) a64_mask32) 2000%N))
      (a64_overflow_sub false
        (N.land (a64_reg s 13) a64_mask32) 2000%N
        (a64_sub_w (N.land (a64_reg s 13) a64_mask32) 2000%N)).
Proof.
  intro s. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_vpeek_bcond :
  forall s,
    a64_exec (a64_b_cond 2%N 4%N) s =
    a64_set_pc s
      (if a64_cf s
       then a64_rel_target19 (a64_pc s) 4%N
       else N.add (a64_pc s) 4%N).
Proof.
  intro s. unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat].
  reflexivity.
Qed.

Lemma a64_exec_h_vpeek_ldrh :
  forall s,
    a64_exec (a64_ldrh_w_idx 2 27 13) s =
    a64_set_reg s 2
      (N.land
        (a64_mem s
          (a64_idx_addr_scaled 1%N (a64_reg s 27) (a64_reg s 13)))
        0xFFFF%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_vpeek_str :
  forall s,
    a64_exec (a64_str_w_idx 2 21 9) s =
    a64_set_mem s
      (a64_idx_addr false (a64_reg s 21) (a64_reg s 9))
      (N.land (a64_reg s 2) a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_run_h_vpeek_in :
  forall bound tn L s rest a r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_vpeek_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat r ->
    (a < 16)%nat ->
    (r < 16)%nat ->
    (N.leb 2000%N
      (N.land (nth a (lp_reg L) 0%N) a64_mask32) = false) ->
    a64_pc (a64_run 6%nat s) = 24%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r (a64_h_vpeek_value s L a))
      (a64_run 6%nat s) /\
    a64_halted (a64_run 6%nat s) = false /\
    a64_out (a64_run 6%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a r Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hr Hcf.
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  assert (Hcf_low : N.leb 2000%N lowA = false).
  { unfold lowA. exact Hcf. }
  set (raw :=
    N.land
      (a64_mem s
        (a64_idx_addr_scaled 1%N (a64_reg s 27) lowA))
      0xFFFF%N).
  set (val := N.land raw a64_mask32).
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 13 2000%N) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_ldrh_w_idx 2 27 13) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_str_w_idx 2 21 9) s4) 20%N).
  set (s6 := a64_set_pc s5 24%N).
  assert (Hk0 : (0 < length a64_h_vpeek_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_vpeek_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_vpeek_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_vpeek_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_vpeek_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_vpeek_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_vpeek_ldrh. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_vpeek_str. exact Hhalt4. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_vpeek_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_vpeek_program rest).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_vpeek_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_vpeek_program rest).
  { unfold s4. rewrite a64_exec_h_vpeek_ldrh. exact Hmem3. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpeek_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpeek_program rest
      1%nat s1 (a64_subs_w_imm 31 13 2000%N)
      Hk1 eq_refl a64_decode_h_vpeek_cmp
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (HlowA_id : N.land lowA a64_mask32 = lowA).
  { unfold lowA. apply N_land_mask32_idem. }
  assert (Hreg27_s1 : a64_reg s1 27 = a64_reg s 27).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg13_s1. }
  assert (Hreg27_s2 : a64_reg s2 27 = a64_reg s 27).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg27_s1. }
  assert (Hcf_s2 : a64_cf s2 =
    N.leb 2000%N (N.land (a64_reg s1 13) a64_mask32)).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_cf a64_set_pc a64_set_nzcv]. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_vpeek_program rest
      2%nat s2 (a64_b_cond 2%N 4%N)
      Hk2 eq_refl a64_decode_h_vpeek_bcond
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_vpeek_bcond, Hcf_s2.
    rewrite Hreg13_s1, HlowA_id, Hcf_low.
    change (a64_set_pc s2 (N.add (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    cbn [N.add].
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hreg13_s3 : a64_reg s3 13 = lowA).
  { unfold s3. exact Hreg13_s2. }
  assert (Hreg27_s3 : a64_reg s3 27 = a64_reg s 27).
  { unfold s3. exact Hreg27_s2. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. exact Hreg9_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpeek_program rest
      3%nat s3 (a64_ldrh_w_idx 2 27 13)
      Hk3 eq_refl a64_decode_h_vpeek_ldrh
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_vpeek_ldrh.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hreg2_s4 : a64_reg s4 2 = raw).
  { unfold s4, raw. rewrite a64_exec_h_vpeek_ldrh.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg27_s3, Hreg13_s3, Hmem3, <- Hmem. reflexivity. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat r).
  { unfold s4. rewrite a64_exec_h_vpeek_ldrh.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s3. }
  assert (Hstate_str_raw :=
    a64_guest_state_ok_str_w_guest_reg bound tn L s4 2 r
      Hb Hstate4 Hreg9_s4 Hr ltac:(lia)).
  rewrite Hreg2_s4 in Hstate_str_raw.
  assert (Hstate5 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r val) s5).
  { unfold s5, val. rewrite a64_exec_h_vpeek_str.
    apply a64_guest_state_ok_set_pc. exact Hstate_str_raw. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpeek_program rest
      4%nat s4 (a64_str_w_idx 2 21 9)
      Hk4 eq_refl a64_decode_h_vpeek_str
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hbase21_s4 : a64_reg s4 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s4 Hstate4). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s5) (N.of_nat 20%nat) =
    a64_fetch32 (a64_mem s4) (N.of_nat 20%nat)).
  { unfold s5.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s4))
      (N.of_nat 20%nat) =
      a64_fetch32 (a64_mem s4) (N.of_nat 20%nat)).
    exact (a64_guest_str_w_idx_fetch32_of_nat s4 2 r 20
      ltac:(lia) Hbase21_s4 Hreg9_s4 Hr ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s5) (N.of_nat (4 * 5)%nat) =
    a64_fetch32 (a64_mem s4) (N.of_nat (4 * 5)%nat)).
  { change (a64_fetch32 (a64_mem s5) (N.of_nat 20%nat) =
            a64_fetch32 (a64_mem s4) (N.of_nat 20%nat)).
    exact Hfetch32eq. }
  assert (Hfetch6 : a64_fetch_instr s5 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s5) (N.of_nat (4 * 5)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem4.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk5.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_jmp_branch. }
  assert (Hstep6 : a64_step s5 = s6).
  { rewrite (a64_step_of_fetch s5 (a64_b 1%N) Hhalt5 Hfetch6).
    cbn [a64_is_control a64_exec].
    rewrite Hpc5.
    assert (Hpc5f : N.of_nat (4 * 5)%nat = 20%N) by reflexivity.
    rewrite Hpc5f, a64_rel_target_h_vpeek_loop.
    unfold s6. reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r val) s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate5. }
  assert (Hrun6 : a64_run 6%nat s = s6).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))) = s6).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6.
    reflexivity. }
  unfold lowA, raw, val in *.
  rewrite Hrun6.
  split.
  { unfold s6. reflexivity. }
  split.
  { exact Hstate6. }
  split.
  { unfold s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_vpeek_out :
  forall bound tn L s rest a,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_vpeek_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    (a < 16)%nat ->
    (N.leb 2000%N
      (N.land (nth a (lp_reg L) 0%N) a64_mask32) = true) ->
    a64_pc (a64_run 3%nat s) = 24%N /\
    A64GuestStateOk bound tn L (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_out (a64_run 3%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a Hstate Hpc Hmem Hhalt Hidx10 Ha Hcf.
  set (lowA := N.land (nth a (lp_reg L) 0%N) a64_mask32).
  assert (Hcf_low : N.leb 2000%N lowA = true).
  { unfold lowA. exact Hcf. }
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 13 2000%N) s1) 8%N).
  set (s3 := a64_set_pc s2 24%N).
  assert (Hk0 : (0 < length a64_h_vpeek_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_vpeek_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_vpeek_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp. exact Hhalt1. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_vpeek_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_vpeek_program rest).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp. exact Hmem1. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpeek_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpeek_program rest
      1%nat s1 (a64_subs_w_imm 31 13 2000%N)
      Hk1 eq_refl a64_decode_h_vpeek_cmp
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (HlowA_id : N.land lowA a64_mask32 = lowA).
  { unfold lowA. apply N_land_mask32_idem. }
  assert (Hcf_s2 : a64_cf s2 =
    N.leb 2000%N (N.land (a64_reg s1 13) a64_mask32)).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_cf a64_set_pc a64_set_nzcv]. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_vpeek_program rest
      2%nat s2 (a64_b_cond 2%N 4%N)
      Hk2 eq_refl a64_decode_h_vpeek_bcond
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_vpeek_bcond, Hcf_s2, Hreg13_s1, HlowA_id, Hcf_low.
    change (a64_set_pc s2
      (a64_rel_target19 (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target19_h_vpeek.
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  unfold lowA in *.
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { unfold s3, s2, s1. exact Hhalt. }
  { unfold s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_keyq_program : list A64Instr :=
  [a64_ldr_w 14 24 6%N;
   a64_ubfx false 14 14 4%N 1%N;
   a64_cbz_w 14 3%N;
   a64_str_w_idx 31 21 9;
   a64_b 8%N;
   a64_ldr_w 2 24 0%N;
   a64_ubfx false 2 2 0%N 8%N;
   a64_subs_w_imm 31 2 127%N;
   a64_b_cond 1%N 2%N;
   a64_movz_w 2 8%N 0%nat;
   a64_str_w_idx 2 21 9;
   a64_b 1%N].

Definition a64_h_keyq_flag (s : A64State) : N :=
  N.land
    (a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32)
      4%N 1%N)
    a64_mask32.

Definition a64_h_keyq_byte (s : A64State) : N :=
  a64_ubfx_val false
    (N.land
      (a64_mem s (a64_offset_addr (a64_reg s 24) 0%N))
      a64_mask32)
    0%N 8%N.

Definition a64_h_keyq_zf (s : A64State) : bool :=
  N.eqb
    (a64_sub_w (N.land (a64_h_keyq_byte s) a64_mask32) 127%N)
    0%N.

Lemma a64_decode_h_keyq_ubfx14 :
  a64_decode_word (a64_word (a64_ubfx false 14 14 4%N 1%N)) =
  Some (a64_ubfx false 14 14 4%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_keyq_b8 :
  a64_decode_word (a64_word (a64_b 8%N)) =
  Some (a64_b 8%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_keyq_ldr2 :
  a64_decode_word (a64_word (a64_ldr_w 2 24 0%N)) =
  Some (a64_ldr_w 2 24 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_keyq_ubfx2 :
  a64_decode_word (a64_word (a64_ubfx false 2 2 0%N 8%N)) =
  Some (a64_ubfx false 2 2 0%N 8%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_keyq_cmp127 :
  a64_decode_word (a64_word (a64_subs_w_imm 31 2 127%N)) =
  Some (a64_subs_w_imm 31 2 127%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_keyq_bne :
  a64_decode_word (a64_word (a64_b_cond 1%N 2%N)) =
  Some (a64_b_cond 1%N 2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_keyq_movz2 :
  a64_decode_word (a64_word (a64_movz_w 2 8%N 0%nat)) =
  Some (a64_movz_w 2 8%N 0%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_keyq_b1 :
  a64_decode_word (a64_word (a64_b 1%N)) =
  Some (a64_b 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_keyq_b8 :
  a64_rel_target 16%N 8%N = 48%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_keyq_bne :
  a64_rel_target19 32%N 2%N = 40%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_keyq_loop :
  a64_rel_target 44%N 1%N = 48%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_keyq_ubfx14 :
  forall s,
    a64_exec (a64_ubfx false 14 14 4%N 1%N) s =
    a64_set_reg s 14
      (a64_ubfx_val false (a64_reg s 14) 4%N 1%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_keyq_ldr2 :
  forall s,
    a64_exec (a64_ldr_w 2 24 0%N) s =
    a64_set_reg s 2
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 0%N))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_keyq_ubfx2 :
  forall s,
    a64_exec (a64_ubfx false 2 2 0%N 8%N) s =
    a64_set_reg s 2
      (a64_ubfx_val false (a64_reg s 2) 0%N 8%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_keyq_cmp127 :
  forall s,
    a64_exec (a64_subs_w_imm 31 2 127%N) s =
    a64_set_nzcv s
      (N.eqb
        (a64_sub_w (N.land (a64_reg s 2) a64_mask32) 127%N) 0%N)
      (N.leb 127%N (N.land (a64_reg s 2) a64_mask32))
      (a64_sign_bit false
        (a64_sub_w (N.land (a64_reg s 2) a64_mask32) 127%N))
      (a64_overflow_sub false
        (N.land (a64_reg s 2) a64_mask32) 127%N
        (a64_sub_w (N.land (a64_reg s 2) a64_mask32) 127%N)).
Proof.
  intro s. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_keyq_bne :
  forall s,
    a64_exec (a64_b_cond 1%N 2%N) s =
    a64_set_pc s
      (if negb (a64_zf s)
       then a64_rel_target19 (a64_pc s) 2%N
       else N.add (a64_pc s) 4%N).
Proof.
  intro s. unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat].
  reflexivity.
Qed.

Lemma a64_exec_h_keyq_movz2 :
  forall s,
    a64_exec (a64_movz_w 2 8%N 0%nat) s =
    a64_set_reg s 2 (N.of_nat 8%nat).
Proof.
  intros.
  unfold a64_exec. cbn zeta.
  change (a64_set_reg s 2
    (a64_shift_imm16 8%N 0%nat a64_mask32) =
    a64_set_reg s 2 (N.of_nat 8%nat)).
  assert (H : a64_shift_imm16 8%N 0%nat a64_mask32 =
    N.of_nat 8%nat) by (vm_compute; reflexivity).
  rewrite H. reflexivity.
Qed.

Lemma a64_run_h_keyq_busy :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_keyq_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    N.eqb (a64_h_keyq_flag s) 0%N = false ->
    a64_pc (a64_run 5%nat s) = 48%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r 0%N)
      (a64_run 5%nat s) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt
    Hidx9 Hr Hbusy.
  set (flagbase := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N)) a64_mask32).
  set (flagv := N.land
    (a64_ubfx_val false flagbase 4%N 1%N) a64_mask32).
  assert (Hbusy' : N.eqb flagv 0%N = false).
  { unfold flagv, flagbase, a64_h_keyq_flag. exact Hbusy. }
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w 14 24 6%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ubfx false 14 14 4%N 1%N) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_str_w_idx 31 21 9) s3) 16%N).
  set (s5 := a64_set_pc s4 48%N).
  assert (Hk0 : (0 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_divu_strzr. exact Hhalt3. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_keyq_program rest).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_keyq_program rest).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_keyq_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      0%nat s (a64_ldr_w 14 24 6%N)
      Hk0 eq_refl a64_decode_h_putc_ldr14
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      1%nat s1 (a64_ubfx false 14 14 4%N 1%N)
      Hk1 eq_refl a64_decode_h_keyq_ubfx14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg14_s1 : a64_reg s1 14 = flagbase).
  { unfold s1, flagbase. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg14_s2 : a64_reg s2 14 =
    a64_ubfx_val false flagbase 4%N 1%N).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s1. reflexivity. }
  assert (Hflag_s2 : N.land (a64_reg s2 14) a64_mask32 = flagv).
  { rewrite Hreg14_s2. unfold flagv. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_keyq_program rest
      2%nat s2 (a64_cbz_w 14 3%N)
      Hk2 eq_refl a64_decode_h_divu_cbz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_divu_cbz, Hflag_s2, Hbusy'.
    change (a64_set_pc s2 (N.add (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    cbn [N.add].
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. exact Hreg9_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      3%nat s3 (a64_str_w_idx 31 21 9)
      Hk3 eq_refl a64_decode_h_divu_strzr
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate_str : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r 0%N)
    (a64_exec (a64_str_w_idx 31 21 9) s3)).
  { apply (a64_guest_state_ok_str_w_guest_zr
      bound tn L s3 r Hb Hstate3 Hreg9_s3 Hr). }
  assert (Hstate4 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r 0%N) s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hbase21_s3 : a64_reg s3 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s3 Hstate3). }
  assert (Hfetch5 : a64_fetch_instr s4 = Some (a64_b 8%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s4) (N.of_nat (4 * 4)%nat)) =
      Some (a64_b 8%N)).
    change (a64_decode_word
      (a64_fetch32
        (a64_mem (a64_exec (a64_str_w_idx 31 21 9) s3))
        (N.of_nat (4 * 4)%nat)) =
      Some (a64_b 8%N)).
    rewrite (a64_guest_str_w_idx_zr_fetch_program_nth
      a64_h_keyq_program rest s3 r 4 ltac:(lia) Hk4 Hmem3
      Hbase21_s3 Hreg9_s3 Hr).
    change (a64_decode_word
      (N.land (a64_word (a64_b 8%N)) a64_mask32) =
      Some (a64_b 8%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_keyq_b8. }
  assert (Hstep5 : a64_step s4 = s5).
  { rewrite (a64_step_of_fetch s4 (a64_b 8%N) Hhalt4 Hfetch5).
    cbn [a64_is_control a64_exec].
    rewrite Hpc4.
    assert (Hpc4f : N.of_nat (4 * 4)%nat = 16%N) by reflexivity.
    rewrite Hpc4f, a64_rel_target_h_keyq_b8.
    unfold s5. reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r 0%N) s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  rewrite Hrun5.
  split.
  { unfold s5. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { unfold s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_keyq_eq :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_keyq_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    N.eqb (a64_h_keyq_flag s) 0%N = true ->
    a64_h_keyq_zf s = true ->
    a64_pc (a64_run 10%nat s) = 48%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r (N.of_nat 8%nat))
      (a64_run 10%nat s) /\
    a64_halted (a64_run 10%nat s) = false /\
    a64_out (a64_run 10%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt
    Hidx9 Hr Hflag Hzeq.
  set (flagbase := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N)) a64_mask32).
  set (flagv := N.land
    (a64_ubfx_val false flagbase 4%N 1%N) a64_mask32).
  set (bytebase := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 0%N)) a64_mask32).
  set (byteval := a64_ubfx_val false bytebase 0%N 8%N).
  assert (Hflag' : N.eqb flagv 0%N = true).
  { unfold flagv, flagbase, a64_h_keyq_flag. exact Hflag. }
  assert (Hzeq' : a64_h_keyq_zf s = true) by exact Hzeq.
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w 14 24 6%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ubfx false 14 14 4%N 1%N) s1) 8%N).
  set (s3 := a64_set_pc s2 20%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_ldr_w 2 24 0%N) s3) 24%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_ubfx false 2 2 0%N 8%N) s4) 28%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 2 127%N) s5) 32%N).
  set (s7 := a64_set_pc s6 36%N).
  set (s8 := a64_set_pc
    (a64_exec (a64_movz_w 2 8%N 0%nat) s7) 40%N).
  set (s9 := a64_set_pc
    (a64_exec (a64_str_w_idx 2 21 9) s8) 44%N).
  set (s10 := a64_set_pc s9 48%N).
  assert (Hk0 : (0 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk10 : (10 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s8 = N.of_nat (4 * 10)%nat) by reflexivity.
  assert (Hpc9 : a64_pc s9 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_keyq_ldr2. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_keyq_ubfx2. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. exact Hhalt6. }
  assert (Hhalt8 : a64_halted s8 = false).
  { unfold s8. rewrite a64_exec_h_keyq_movz2. exact Hhalt7. }
  assert (Hhalt9 : a64_halted s9 = false).
  { unfold s9. rewrite a64_exec_h_dispq_str. exact Hhalt8. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_keyq_program rest).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_keyq_program rest).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_keyq_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_keyq_program rest).
  { unfold s4. rewrite a64_exec_h_keyq_ldr2. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_keyq_program rest).
  { unfold s5. rewrite a64_exec_h_keyq_ubfx2. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_keyq_program rest).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_keyq_program rest).
  { unfold s7. exact Hmem6. }
  assert (Hmem8 : a64_mem s8 = a64_program_mem a64_h_keyq_program rest).
  { unfold s8. rewrite a64_exec_h_keyq_movz2. exact Hmem7. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      0%nat s (a64_ldr_w 14 24 6%N)
      Hk0 eq_refl a64_decode_h_putc_ldr14
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      1%nat s1 (a64_ubfx false 14 14 4%N 1%N)
      Hk1 eq_refl a64_decode_h_keyq_ubfx14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg14_s1 : a64_reg s1 14 = flagbase).
  { unfold s1, flagbase. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg14_s2 : a64_reg s2 14 =
    a64_ubfx_val false flagbase 4%N 1%N).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s1. reflexivity. }
  assert (Hflag_s2 : N.land (a64_reg s2 14) a64_mask32 = flagv).
  { rewrite Hreg14_s2. unfold flagv. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_keyq_program rest
      2%nat s2 (a64_cbz_w 14 3%N)
      Hk2 eq_refl a64_decode_h_divu_cbz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_divu_cbz, Hflag_s2, Hflag'.
    change (a64_set_pc s2
      (a64_rel_target19 (a64_pc s2) 3%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target19_h_divu.
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_reg s 24).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_reg s 24).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s1. }
  assert (Hreg24_s3 : a64_reg s3 24 = a64_reg s 24).
  { unfold s3. exact Hreg24_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      5%nat s3 (a64_ldr_w 2 24 0%N)
      Hk5 eq_refl a64_decode_h_keyq_ldr2
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_keyq_ldr2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hreg2_s4 : a64_reg s4 2 = bytebase).
  { unfold s4, bytebase. rewrite a64_exec_h_keyq_ldr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg24_s3, Hmem3, <- Hmem. reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      6%nat s4 (a64_ubfx false 2 2 0%N 8%N)
      Hk6 eq_refl a64_decode_h_keyq_ubfx2
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_keyq_ubfx2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg2_s5 : a64_reg s5 2 = byteval).
  { unfold s5, byteval. rewrite a64_exec_h_keyq_ubfx2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s4. reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      7%nat s5 (a64_subs_w_imm 31 2 127%N)
      Hk7 eq_refl a64_decode_h_keyq_cmp127
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate5. }
  assert (Hreg2_s6 : a64_reg s6 2 = byteval).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg2_s5. }
  assert (Hzf_s6 : a64_zf s6 = a64_h_keyq_zf s).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_zf a64_set_pc a64_set_nzcv].
    rewrite Hreg2_s5.
    unfold a64_h_keyq_zf, a64_h_keyq_byte, byteval, bytebase.
    reflexivity. }
  assert (Hzeq_bool : negb (a64_zf s6) = false).
  { rewrite Hzf_s6, Hzeq'. reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_control a64_h_keyq_program rest
      8%nat s6 (a64_b_cond 1%N 2%N)
      Hk8 eq_refl a64_decode_h_keyq_bne
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_keyq_bne, Hzeq_bool.
    change (a64_set_pc s6 (N.add (a64_pc s6) 4%N) = s7).
    rewrite Hpc6.
    assert (Hpc6f : N.of_nat (4 * 8)%nat = 32%N) by reflexivity.
    rewrite Hpc6f.
    cbn [N.add].
    unfold s7. reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. apply a64_guest_state_ok_set_pc. exact Hstate6. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. exact Hreg9_s2. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat r).
  { unfold s4. rewrite a64_exec_h_keyq_ldr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat r).
  { unfold s5. rewrite a64_exec_h_keyq_ubfx2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s4. }
  assert (Hreg9_s6 : a64_reg s6 9 = N.of_nat r).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg9_s5. }
  assert (Hreg9_s7 : a64_reg s7 9 = N.of_nat r).
  { unfold s7. exact Hreg9_s6. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      9%nat s7 (a64_movz_w 2 8%N 0%nat)
      Hk9 eq_refl a64_decode_h_keyq_movz2
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw. unfold s8. rewrite Hpc7.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate8 : A64GuestStateOk bound tn L s8).
  { unfold s8. rewrite a64_exec_h_keyq_movz2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate7. }
  assert (Hreg2_s8 : a64_reg s8 2 = N.of_nat 8%nat).
  { unfold s8. rewrite a64_exec_h_keyq_movz2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg9_s8 : a64_reg s8 9 = N.of_nat r).
  { unfold s8. rewrite a64_exec_h_keyq_movz2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s7. }
  assert (H8 : N.land (N.of_nat 8%nat) a64_mask32 = N.of_nat 8%nat)
    by (vm_compute; reflexivity).
  assert (Hstate_str_raw :=
    a64_guest_state_ok_str_w_guest_reg bound tn L s8 2 r
      Hb Hstate8 Hreg9_s8 Hr ltac:(lia)).
  rewrite Hreg2_s8, H8 in Hstate_str_raw.
  assert (Hstep9 : a64_step s8 = s9).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      10%nat s8 (a64_str_w_idx 2 21 9)
      Hk10 eq_refl a64_decode_h_dispq_str
      Hpc8 Hmem8 Hhalt8 eq_refl) as Hraw.
    rewrite Hraw. unfold s9. rewrite Hpc8.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate9 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r (N.of_nat 8%nat)) s9).
  { unfold s9. apply a64_guest_state_ok_set_pc. exact Hstate_str_raw. }
  assert (Hbase21_s8 : a64_reg s8 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s8 Hstate8). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s9) (N.of_nat 44%nat) =
    a64_fetch32 (a64_mem s8) (N.of_nat 44%nat)).
  { unfold s9.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s8))
      (N.of_nat 44%nat) =
      a64_fetch32 (a64_mem s8) (N.of_nat 44%nat)).
    exact (a64_guest_str_w_idx_fetch32_of_nat s8 2 r 44
      ltac:(lia) Hbase21_s8 Hreg9_s8 Hr ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s9) (N.of_nat (4 * 11)%nat) =
    a64_fetch32 (a64_mem s8) (N.of_nat (4 * 11)%nat)).
  { change (a64_fetch32 (a64_mem s9) (N.of_nat 44%nat) =
            a64_fetch32 (a64_mem s8) (N.of_nat 44%nat)).
    exact Hfetch32eq. }
  assert (Hfetch10 : a64_fetch_instr s9 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s9) (N.of_nat (4 * 11)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem8.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk11.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_keyq_b1. }
  assert (Hstep10 : a64_step s9 = s10).
  { rewrite (a64_step_of_fetch s9 (a64_b 1%N) Hhalt9 Hfetch10).
    cbn [a64_is_control a64_exec].
    rewrite Hpc9.
    assert (Hpc9f : N.of_nat (4 * 11)%nat = 44%N) by reflexivity.
    rewrite Hpc9f, a64_rel_target_h_keyq_loop.
    unfold s10. reflexivity. }
  assert (Hstate10 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r (N.of_nat 8%nat)) s10).
  { unfold s10. apply a64_guest_state_ok_set_pc. exact Hstate9. }
  assert (Hrun10 : a64_run 10%nat s = s10).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))))) = s10).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8, Hstep9, Hstep10.
    reflexivity. }
  rewrite Hrun10.
  split.
  { unfold s10. reflexivity. }
  split.
  { exact Hstate10. }
  split.
  { unfold s10, s9, s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s10, s9, s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_keyq_neq :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_keyq_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    N.eqb (a64_h_keyq_flag s) 0%N = true ->
    a64_h_keyq_zf s = false ->
    a64_pc (a64_run 9%nat s) = 48%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (N.land (a64_h_keyq_byte s) a64_mask32))
      (a64_run 9%nat s) /\
    a64_halted (a64_run 9%nat s) = false /\
    a64_out (a64_run 9%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt
    Hidx9 Hr Hflag Hzneq.
  set (flagbase := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N)) a64_mask32).
  set (flagv := N.land
    (a64_ubfx_val false flagbase 4%N 1%N) a64_mask32).
  set (bytebase := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 0%N)) a64_mask32).
  set (byteval := a64_ubfx_val false bytebase 0%N 8%N).
  assert (Hflag' : N.eqb flagv 0%N = true).
  { unfold flagv, flagbase, a64_h_keyq_flag. exact Hflag. }
  assert (Hzneq' : a64_h_keyq_zf s = false) by exact Hzneq.
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w 14 24 6%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ubfx false 14 14 4%N 1%N) s1) 8%N).
  set (s3 := a64_set_pc s2 20%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_ldr_w 2 24 0%N) s3) 24%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_ubfx false 2 2 0%N 8%N) s4) 28%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 2 127%N) s5) 32%N).
  set (s7 := a64_set_pc s6 40%N).
  set (s8 := a64_set_pc
    (a64_exec (a64_str_w_idx 2 21 9) s7) 44%N).
  set (s9 := a64_set_pc s8 48%N).
  assert (Hk0 : (0 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk10 : (10 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_h_keyq_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 10)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s8 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_keyq_ldr2. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_keyq_ubfx2. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. exact Hhalt6. }
  assert (Hhalt8 : a64_halted s8 = false).
  { unfold s8. rewrite a64_exec_h_dispq_str. exact Hhalt7. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_keyq_program rest).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_keyq_program rest).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_keyq_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_keyq_program rest).
  { unfold s4. rewrite a64_exec_h_keyq_ldr2. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_keyq_program rest).
  { unfold s5. rewrite a64_exec_h_keyq_ubfx2. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_keyq_program rest).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_keyq_program rest).
  { unfold s7. exact Hmem6. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      0%nat s (a64_ldr_w 14 24 6%N)
      Hk0 eq_refl a64_decode_h_putc_ldr14
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      1%nat s1 (a64_ubfx false 14 14 4%N 1%N)
      Hk1 eq_refl a64_decode_h_keyq_ubfx14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg14_s1 : a64_reg s1 14 = flagbase).
  { unfold s1, flagbase. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg14_s2 : a64_reg s2 14 =
    a64_ubfx_val false flagbase 4%N 1%N).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s1. reflexivity. }
  assert (Hflag_s2 : N.land (a64_reg s2 14) a64_mask32 = flagv).
  { rewrite Hreg14_s2. unfold flagv. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_keyq_program rest
      2%nat s2 (a64_cbz_w 14 3%N)
      Hk2 eq_refl a64_decode_h_divu_cbz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_divu_cbz, Hflag_s2, Hflag'.
    change (a64_set_pc s2
      (a64_rel_target19 (a64_pc s2) 3%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target19_h_divu.
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_reg s 24).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_reg s 24).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s1. }
  assert (Hreg24_s3 : a64_reg s3 24 = a64_reg s 24).
  { unfold s3. exact Hreg24_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      5%nat s3 (a64_ldr_w 2 24 0%N)
      Hk5 eq_refl a64_decode_h_keyq_ldr2
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_keyq_ldr2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hreg2_s4 : a64_reg s4 2 = bytebase).
  { unfold s4, bytebase. rewrite a64_exec_h_keyq_ldr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg24_s3, Hmem3, <- Hmem. reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      6%nat s4 (a64_ubfx false 2 2 0%N 8%N)
      Hk6 eq_refl a64_decode_h_keyq_ubfx2
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_keyq_ubfx2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg2_s5 : a64_reg s5 2 = byteval).
  { unfold s5, byteval. rewrite a64_exec_h_keyq_ubfx2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s4. reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      7%nat s5 (a64_subs_w_imm 31 2 127%N)
      Hk7 eq_refl a64_decode_h_keyq_cmp127
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate5. }
  assert (Hreg2_s6 : a64_reg s6 2 = byteval).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg2_s5. }
  assert (Hzf_s6 : a64_zf s6 = a64_h_keyq_zf s).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_zf a64_set_pc a64_set_nzcv].
    rewrite Hreg2_s5.
    unfold a64_h_keyq_zf, a64_h_keyq_byte, byteval, bytebase.
    reflexivity. }
  assert (Hzneq_bool : negb (a64_zf s6) = true).
  { rewrite Hzf_s6, Hzneq'. reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_control a64_h_keyq_program rest
      8%nat s6 (a64_b_cond 1%N 2%N)
      Hk8 eq_refl a64_decode_h_keyq_bne
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_keyq_bne, Hzneq_bool.
    change (a64_set_pc s6
      (a64_rel_target19 (a64_pc s6) 2%N) = s7).
    rewrite Hpc6.
    assert (Hpc6f : N.of_nat (4 * 8)%nat = 32%N) by reflexivity.
    rewrite Hpc6f, a64_rel_target19_h_keyq_bne.
    unfold s7. reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. apply a64_guest_state_ok_set_pc. exact Hstate6. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. exact Hreg9_s2. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat r).
  { unfold s4. rewrite a64_exec_h_keyq_ldr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat r).
  { unfold s5. rewrite a64_exec_h_keyq_ubfx2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s4. }
  assert (Hreg9_s6 : a64_reg s6 9 = N.of_nat r).
  { unfold s6. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg9_s5. }
  assert (Hreg9_s7 : a64_reg s7 9 = N.of_nat r).
  { unfold s7. exact Hreg9_s6. }
  assert (Hreg2_s7 : a64_reg s7 2 = byteval).
  { unfold s7. exact Hreg2_s6. }
  assert (Hstate_str_raw :=
    a64_guest_state_ok_str_w_guest_reg bound tn L s7 2 r
      Hb Hstate7 Hreg9_s7 Hr ltac:(lia)).
  rewrite Hreg2_s7 in Hstate_str_raw.
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_noncontrol a64_h_keyq_program rest
      10%nat s7 (a64_str_w_idx 2 21 9)
      Hk10 eq_refl a64_decode_h_dispq_str
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw. unfold s8. rewrite Hpc7.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate8 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r (N.land byteval a64_mask32)) s8).
  { unfold s8. apply a64_guest_state_ok_set_pc. exact Hstate_str_raw. }
  assert (Hbase21_s7 : a64_reg s7 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s7 Hstate7). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s8) (N.of_nat 44%nat) =
    a64_fetch32 (a64_mem s7) (N.of_nat 44%nat)).
  { unfold s8.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s7))
      (N.of_nat 44%nat) =
      a64_fetch32 (a64_mem s7) (N.of_nat 44%nat)).
    exact (a64_guest_str_w_idx_fetch32_of_nat s7 2 r 44
      ltac:(lia) Hbase21_s7 Hreg9_s7 Hr ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s8) (N.of_nat (4 * 11)%nat) =
    a64_fetch32 (a64_mem s7) (N.of_nat (4 * 11)%nat)).
  { change (a64_fetch32 (a64_mem s8) (N.of_nat 44%nat) =
            a64_fetch32 (a64_mem s7) (N.of_nat 44%nat)).
    exact Hfetch32eq. }
  assert (Hfetch9 : a64_fetch_instr s8 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s8) (N.of_nat (4 * 11)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem7.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk11.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_keyq_b1. }
  assert (Hstep9 : a64_step s8 = s9).
  { rewrite (a64_step_of_fetch s8 (a64_b 1%N) Hhalt8 Hfetch9).
    cbn [a64_is_control a64_exec].
    rewrite Hpc8.
    assert (Hpc8f : N.of_nat (4 * 11)%nat = 44%N) by reflexivity.
    rewrite Hpc8f, a64_rel_target_h_keyq_loop.
    unfold s9. reflexivity. }
  assert (Hstate9 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r (N.land byteval a64_mask32)) s9).
  { unfold s9. apply a64_guest_state_ok_set_pc. exact Hstate8. }
  assert (Hrun9 : a64_run 9%nat s = s9).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s)))))))) = s9).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8, Hstep9.
    reflexivity. }
  unfold byteval, bytebase in *.
  rewrite Hrun9.
  split.
  { unfold s9. reflexivity. }
  split.
  { exact Hstate9. }
  split.
  { unfold s9, s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s9, s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_key_program : list A64Instr :=
  [a64_ldr_w 14 24 6%N;
   a64_ubfx false 14 14 4%N 1%N;
   a64_cbnz_w 14 0x7FFFE%N;
   a64_b 1%N;
   a64_ldr_w 2 24 0%N;
   a64_ubfx false 2 2 0%N 8%N;
   a64_subs_w_imm 31 2 127%N;
   a64_b_cond 1%N 2%N;
   a64_movz_w 2 8%N 0%nat;
   a64_str_w_idx 2 21 9;
   a64_b 1%N].

Lemma a64_decode_h_key_cbnz :
  a64_decode_word (a64_word (a64_cbnz_w 14 0x7FFFE%N)) =
  Some (a64_cbnz_w 14 0x7FFFE%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_key_busy :
  a64_rel_target19 8%N 0x7FFFE%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_key_krd :
  a64_rel_target 12%N 1%N = 16%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_key_bne :
  a64_rel_target19 28%N 2%N = 36%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_key_loop :
  a64_rel_target 40%N 1%N = 44%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_key_cbnz :
  forall s,
    a64_exec (a64_cbnz_w 14 0x7FFFE%N) s =
    a64_set_pc s
      (if negb (N.eqb (N.land (a64_reg s 14) a64_mask32) 0%N)
       then a64_rel_target19 (a64_pc s) 0x7FFFE%N
       else N.add (a64_pc s) 4%N).
Proof.
  intros. unfold a64_exec. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_run_h_key_eq :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_key_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    N.eqb (a64_h_keyq_flag s) 0%N = true ->
    a64_h_keyq_zf s = true ->
    a64_pc (a64_run 11%nat s) = 44%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r (N.of_nat 8%nat))
      (a64_run 11%nat s) /\
    a64_halted (a64_run 11%nat s) = false /\
    a64_out (a64_run 11%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt
    Hidx9 Hr Hflag Hzeq.
  set (flagbase := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N)) a64_mask32).
  set (flagv := N.land
    (a64_ubfx_val false flagbase 4%N 1%N) a64_mask32).
  set (bytebase := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 0%N)) a64_mask32).
  set (byteval := a64_ubfx_val false bytebase 0%N 8%N).
  assert (Hflag' : N.eqb flagv 0%N = true).
  { unfold flagv, flagbase, a64_h_keyq_flag. exact Hflag. }
  assert (Hzeq' : a64_h_keyq_zf s = true) by exact Hzeq.
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w 14 24 6%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ubfx false 14 14 4%N 1%N) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  set (s4 := a64_set_pc s3 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_ldr_w 2 24 0%N) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_ubfx false 2 2 0%N 8%N) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 2 127%N) s6) 28%N).
  set (s8 := a64_set_pc s7 32%N).
  set (s9 := a64_set_pc
    (a64_exec (a64_movz_w 2 8%N 0%nat) s8) 36%N).
  set (s10 := a64_set_pc
    (a64_exec (a64_str_w_idx 2 21 9) s9) 40%N).
  set (s11 := a64_set_pc s10 44%N).
  assert (Hk0 : (0 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk10 : (10 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s8 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc9 : a64_pc s9 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hpc10 : a64_pc s10 = N.of_nat (4 * 10)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_keyq_ldr2. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_keyq_ubfx2. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127. exact Hhalt6. }
  assert (Hhalt8 : a64_halted s8 = false).
  { unfold s8. exact Hhalt7. }
  assert (Hhalt9 : a64_halted s9 = false).
  { unfold s9. rewrite a64_exec_h_keyq_movz2. exact Hhalt8. }
  assert (Hhalt10 : a64_halted s10 = false).
  { unfold s10. rewrite a64_exec_h_dispq_str. exact Hhalt9. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_key_program rest).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_key_program rest).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_key_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_key_program rest).
  { unfold s4. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_key_program rest).
  { unfold s5. rewrite a64_exec_h_keyq_ldr2. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_key_program rest).
  { unfold s6. rewrite a64_exec_h_keyq_ubfx2. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_key_program rest).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127. exact Hmem6. }
  assert (Hmem8 : a64_mem s8 = a64_program_mem a64_h_key_program rest).
  { unfold s8. exact Hmem7. }
  assert (Hmem9 : a64_mem s9 = a64_program_mem a64_h_key_program rest).
  { unfold s9. rewrite a64_exec_h_keyq_movz2. exact Hmem8. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      0%nat s (a64_ldr_w 14 24 6%N)
      Hk0 eq_refl a64_decode_h_putc_ldr14
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      1%nat s1 (a64_ubfx false 14 14 4%N 1%N)
      Hk1 eq_refl a64_decode_h_keyq_ubfx14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg14_s1 : a64_reg s1 14 = flagbase).
  { unfold s1, flagbase. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg14_s2 : a64_reg s2 14 =
    a64_ubfx_val false flagbase 4%N 1%N).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s1. reflexivity. }
  assert (Hflag_s2 : N.land (a64_reg s2 14) a64_mask32 = flagv).
  { rewrite Hreg14_s2. unfold flagv. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_key_program rest
      2%nat s2 (a64_cbnz_w 14 0x7FFFE%N)
      Hk2 eq_refl a64_decode_h_key_cbnz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_key_cbnz, Hflag_s2, Hflag'.
    change (a64_set_pc s2 (N.add (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    cbn [N.add].
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_control a64_h_key_program rest
      3%nat s3 (a64_b 1%N)
      Hk3 eq_refl a64_decode_h_keyq_b1
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4, a64_exec.
    rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f, a64_rel_target_h_key_krd.
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate3. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_reg s 24).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_reg s 24).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s1. }
  assert (Hreg24_s3 : a64_reg s3 24 = a64_reg s 24).
  { unfold s3. exact Hreg24_s2. }
  assert (Hreg24_s4 : a64_reg s4 24 = a64_reg s 24).
  { unfold s4. exact Hreg24_s3. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      4%nat s4 (a64_ldr_w 2 24 0%N)
      Hk4 eq_refl a64_decode_h_keyq_ldr2
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_keyq_ldr2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg2_s5 : a64_reg s5 2 = bytebase).
  { unfold s5, bytebase. rewrite a64_exec_h_keyq_ldr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg24_s4, Hmem4, <- Hmem. reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      5%nat s5 (a64_ubfx false 2 2 0%N 8%N)
      Hk5 eq_refl a64_decode_h_keyq_ubfx2
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_keyq_ubfx2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hreg2_s6 : a64_reg s6 2 = byteval).
  { unfold s6, byteval. rewrite a64_exec_h_keyq_ubfx2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s5. reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      6%nat s6 (a64_subs_w_imm 31 2 127%N)
      Hk6 eq_refl a64_decode_h_keyq_cmp127
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate6. }
  assert (Hreg2_s7 : a64_reg s7 2 = byteval).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg2_s6. }
  assert (Hzf_s7 : a64_zf s7 = a64_h_keyq_zf s).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_zf a64_set_pc a64_set_nzcv].
    rewrite Hreg2_s6.
    unfold a64_h_keyq_zf, a64_h_keyq_byte, byteval, bytebase.
    reflexivity. }
  assert (Hzeq_bool : negb (a64_zf s7) = false).
  { rewrite Hzf_s7, Hzeq'. reflexivity. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_control a64_h_key_program rest
      7%nat s7 (a64_b_cond 1%N 2%N)
      Hk7 eq_refl a64_decode_h_keyq_bne
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_keyq_bne, Hzeq_bool.
    change (a64_set_pc s7 (N.add (a64_pc s7) 4%N) = s8).
    rewrite Hpc7.
    assert (Hpc7f : N.of_nat (4 * 7)%nat = 28%N) by reflexivity.
    rewrite Hpc7f.
    cbn [N.add].
    unfold s8. reflexivity. }
  assert (Hstate8 : A64GuestStateOk bound tn L s8).
  { unfold s8. apply a64_guest_state_ok_set_pc. exact Hstate7. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. exact Hreg9_s2. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat r).
  { unfold s4. exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat r).
  { unfold s5. rewrite a64_exec_h_keyq_ldr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s4. }
  assert (Hreg9_s6 : a64_reg s6 9 = N.of_nat r).
  { unfold s6. rewrite a64_exec_h_keyq_ubfx2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s5. }
  assert (Hreg9_s7 : a64_reg s7 9 = N.of_nat r).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg9_s6. }
  assert (Hreg9_s8 : a64_reg s8 9 = N.of_nat r).
  { unfold s8. exact Hreg9_s7. }
  assert (Hstep9 : a64_step s8 = s9).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      8%nat s8 (a64_movz_w 2 8%N 0%nat)
      Hk8 eq_refl a64_decode_h_keyq_movz2
      Hpc8 Hmem8 Hhalt8 eq_refl) as Hraw.
    rewrite Hraw. unfold s9. rewrite Hpc8.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate9 : A64GuestStateOk bound tn L s9).
  { unfold s9. rewrite a64_exec_h_keyq_movz2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate8. }
  assert (Hreg2_s9 : a64_reg s9 2 = N.of_nat 8%nat).
  { unfold s9. rewrite a64_exec_h_keyq_movz2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg9_s9 : a64_reg s9 9 = N.of_nat r).
  { unfold s9. rewrite a64_exec_h_keyq_movz2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s8. }
  assert (H8 : N.land (N.of_nat 8%nat) a64_mask32 = N.of_nat 8%nat)
    by (vm_compute; reflexivity).
  assert (Hstate_str_raw :=
    a64_guest_state_ok_str_w_guest_reg bound tn L s9 2 r
      Hb Hstate9 Hreg9_s9 Hr ltac:(lia)).
  rewrite Hreg2_s9, H8 in Hstate_str_raw.
  assert (Hstep10 : a64_step s9 = s10).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      9%nat s9 (a64_str_w_idx 2 21 9)
      Hk9 eq_refl a64_decode_h_dispq_str
      Hpc9 Hmem9 Hhalt9 eq_refl) as Hraw.
    rewrite Hraw. unfold s10. rewrite Hpc9.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate10 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r (N.of_nat 8%nat)) s10).
  { unfold s10. apply a64_guest_state_ok_set_pc. exact Hstate_str_raw. }
  assert (Hbase21_s9 : a64_reg s9 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s9 Hstate9). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s10) (N.of_nat 40%nat) =
    a64_fetch32 (a64_mem s9) (N.of_nat 40%nat)).
  { unfold s10.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s9))
      (N.of_nat 40%nat) =
      a64_fetch32 (a64_mem s9) (N.of_nat 40%nat)).
    exact (a64_guest_str_w_idx_fetch32_of_nat s9 2 r 40
      ltac:(lia) Hbase21_s9 Hreg9_s9 Hr ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s10) (N.of_nat (4 * 10)%nat) =
    a64_fetch32 (a64_mem s9) (N.of_nat (4 * 10)%nat)).
  { change (a64_fetch32 (a64_mem s10) (N.of_nat 40%nat) =
            a64_fetch32 (a64_mem s9) (N.of_nat 40%nat)).
    exact Hfetch32eq. }
  assert (Hfetch11 : a64_fetch_instr s10 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s10) (N.of_nat (4 * 10)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem9.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk10.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_keyq_b1. }
  assert (Hstep11 : a64_step s10 = s11).
  { rewrite (a64_step_of_fetch s10 (a64_b 1%N) Hhalt10 Hfetch11).
    cbn [a64_is_control a64_exec].
    rewrite Hpc10.
    assert (Hpc10f : N.of_nat (4 * 10)%nat = 40%N) by reflexivity.
    rewrite Hpc10f, a64_rel_target_h_key_loop.
    unfold s11. reflexivity. }
  assert (Hstate11 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r (N.of_nat 8%nat)) s11).
  { unfold s11. apply a64_guest_state_ok_set_pc. exact Hstate10. }
  assert (Hrun11 : a64_run 11%nat s = s11).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s)))))))))) = s11).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8, Hstep9, Hstep10, Hstep11.
    reflexivity. }
  rewrite Hrun11.
  split.
  { unfold s11. reflexivity. }
  split.
  { exact Hstate11. }
  split.
  { unfold s11, s10, s9, s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s11, s10, s9, s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_key_neq :
  forall bound tn L s rest r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_key_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    N.eqb (a64_h_keyq_flag s) 0%N = true ->
    a64_h_keyq_zf s = false ->
    a64_pc (a64_run 10%nat s) = 44%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (N.land (a64_h_keyq_byte s) a64_mask32))
      (a64_run 10%nat s) /\
    a64_halted (a64_run 10%nat s) = false /\
    a64_out (a64_run 10%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hb Hstate Hpc Hmem Hhalt
    Hidx9 Hr Hflag Hzneq.
  set (flagbase := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N)) a64_mask32).
  set (flagv := N.land
    (a64_ubfx_val false flagbase 4%N 1%N) a64_mask32).
  set (bytebase := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 0%N)) a64_mask32).
  set (byteval := a64_ubfx_val false bytebase 0%N 8%N).
  assert (Hflag' : N.eqb flagv 0%N = true).
  { unfold flagv, flagbase, a64_h_keyq_flag. exact Hflag. }
  assert (Hzneq' : a64_h_keyq_zf s = false) by exact Hzneq.
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w 14 24 6%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ubfx false 14 14 4%N 1%N) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  set (s4 := a64_set_pc s3 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_ldr_w 2 24 0%N) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_ubfx false 2 2 0%N 8%N) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 2 127%N) s6) 28%N).
  set (s8 := a64_set_pc s7 36%N).
  set (s9 := a64_set_pc
    (a64_exec (a64_str_w_idx 2 21 9) s8) 40%N).
  set (s10 := a64_set_pc s9 44%N).
  assert (Hk0 : (0 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hk10 : (10 < length a64_h_key_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s8 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hpc9 : a64_pc s9 = N.of_nat (4 * 10)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_keyq_ldr2. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_keyq_ubfx2. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127. exact Hhalt6. }
  assert (Hhalt8 : a64_halted s8 = false).
  { unfold s8. exact Hhalt7. }
  assert (Hhalt9 : a64_halted s9 = false).
  { unfold s9. rewrite a64_exec_h_dispq_str. exact Hhalt8. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_key_program rest).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_key_program rest).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_key_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_key_program rest).
  { unfold s4. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_key_program rest).
  { unfold s5. rewrite a64_exec_h_keyq_ldr2. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_key_program rest).
  { unfold s6. rewrite a64_exec_h_keyq_ubfx2. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_key_program rest).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127. exact Hmem6. }
  assert (Hmem8 : a64_mem s8 = a64_program_mem a64_h_key_program rest).
  { unfold s8. exact Hmem7. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      0%nat s (a64_ldr_w 14 24 6%N)
      Hk0 eq_refl a64_decode_h_putc_ldr14
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      1%nat s1 (a64_ubfx false 14 14 4%N 1%N)
      Hk1 eq_refl a64_decode_h_keyq_ubfx14
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg14_s1 : a64_reg s1 14 = flagbase).
  { unfold s1, flagbase. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg14_s2 : a64_reg s2 14 =
    a64_ubfx_val false flagbase 4%N 1%N).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s1. reflexivity. }
  assert (Hflag_s2 : N.land (a64_reg s2 14) a64_mask32 = flagv).
  { rewrite Hreg14_s2. unfold flagv. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_key_program rest
      2%nat s2 (a64_cbnz_w 14 0x7FFFE%N)
      Hk2 eq_refl a64_decode_h_key_cbnz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_key_cbnz, Hflag_s2, Hflag'.
    change (a64_set_pc s2 (N.add (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    cbn [N.add].
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_control a64_h_key_program rest
      3%nat s3 (a64_b 1%N)
      Hk3 eq_refl a64_decode_h_keyq_b1
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4, a64_exec.
    rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f, a64_rel_target_h_key_krd.
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate3. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_reg s 24).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_reg s 24).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s1. }
  assert (Hreg24_s3 : a64_reg s3 24 = a64_reg s 24).
  { unfold s3. exact Hreg24_s2. }
  assert (Hreg24_s4 : a64_reg s4 24 = a64_reg s 24).
  { unfold s4. exact Hreg24_s3. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      4%nat s4 (a64_ldr_w 2 24 0%N)
      Hk4 eq_refl a64_decode_h_keyq_ldr2
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_keyq_ldr2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg2_s5 : a64_reg s5 2 = bytebase).
  { unfold s5, bytebase. rewrite a64_exec_h_keyq_ldr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg24_s4, Hmem4, <- Hmem. reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      5%nat s5 (a64_ubfx false 2 2 0%N 8%N)
      Hk5 eq_refl a64_decode_h_keyq_ubfx2
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_keyq_ubfx2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hreg2_s6 : a64_reg s6 2 = byteval).
  { unfold s6, byteval. rewrite a64_exec_h_keyq_ubfx2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s5. reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      6%nat s6 (a64_subs_w_imm 31 2 127%N)
      Hk6 eq_refl a64_decode_h_keyq_cmp127
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate6. }
  assert (Hreg2_s7 : a64_reg s7 2 = byteval).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg2_s6. }
  assert (Hzf_s7 : a64_zf s7 = a64_h_keyq_zf s).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_zf a64_set_pc a64_set_nzcv].
    rewrite Hreg2_s6.
    unfold a64_h_keyq_zf, a64_h_keyq_byte, byteval, bytebase.
    reflexivity. }
  assert (Hzneq_bool : negb (a64_zf s7) = true).
  { rewrite Hzf_s7, Hzneq'. reflexivity. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_control a64_h_key_program rest
      7%nat s7 (a64_b_cond 1%N 2%N)
      Hk7 eq_refl a64_decode_h_keyq_bne
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_keyq_bne, Hzneq_bool.
    change (a64_set_pc s7
      (a64_rel_target19 (a64_pc s7) 2%N) = s8).
    rewrite Hpc7.
    assert (Hpc7f : N.of_nat (4 * 7)%nat = 28%N) by reflexivity.
    rewrite Hpc7f, a64_rel_target19_h_key_bne.
    unfold s8. reflexivity. }
  assert (Hstate8 : A64GuestStateOk bound tn L s8).
  { unfold s8. apply a64_guest_state_ok_set_pc. exact Hstate7. }
  assert (Hreg2_s8 : a64_reg s8 2 = byteval).
  { unfold s8. exact Hreg2_s7. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_keyq_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. exact Hreg9_s2. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat r).
  { unfold s4. exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat r).
  { unfold s5. rewrite a64_exec_h_keyq_ldr2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s4. }
  assert (Hreg9_s6 : a64_reg s6 9 = N.of_nat r).
  { unfold s6. rewrite a64_exec_h_keyq_ubfx2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s5. }
  assert (Hreg9_s7 : a64_reg s7 9 = N.of_nat r).
  { unfold s7. rewrite a64_exec_h_keyq_cmp127.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg9_s6. }
  assert (Hreg9_s8 : a64_reg s8 9 = N.of_nat r).
  { unfold s8. exact Hreg9_s7. }
  assert (Hstate_str_raw :=
    a64_guest_state_ok_str_w_guest_reg bound tn L s8 2 r
      Hb Hstate8 Hreg9_s8 Hr ltac:(lia)).
  rewrite Hreg2_s8 in Hstate_str_raw.
  assert (Hstep9 : a64_step s8 = s9).
  { pose proof (a64_step_program_nth_noncontrol a64_h_key_program rest
      9%nat s8 (a64_str_w_idx 2 21 9)
      Hk9 eq_refl a64_decode_h_dispq_str
      Hpc8 Hmem8 Hhalt8 eq_refl) as Hraw.
    rewrite Hraw. unfold s9. rewrite Hpc8.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate9 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r (N.land byteval a64_mask32)) s9).
  { unfold s9. apply a64_guest_state_ok_set_pc. exact Hstate_str_raw. }
  assert (Hbase21_s8 : a64_reg s8 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s8 Hstate8). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s9) (N.of_nat 40%nat) =
    a64_fetch32 (a64_mem s8) (N.of_nat 40%nat)).
  { unfold s9.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s8))
      (N.of_nat 40%nat) =
      a64_fetch32 (a64_mem s8) (N.of_nat 40%nat)).
    exact (a64_guest_str_w_idx_fetch32_of_nat s8 2 r 40
      ltac:(lia) Hbase21_s8 Hreg9_s8 Hr ltac:(lia)). }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s9) (N.of_nat (4 * 10)%nat) =
    a64_fetch32 (a64_mem s8) (N.of_nat (4 * 10)%nat)).
  { change (a64_fetch32 (a64_mem s9) (N.of_nat 40%nat) =
            a64_fetch32 (a64_mem s8) (N.of_nat 40%nat)).
    exact Hfetch32eq. }
  assert (Hfetch10 : a64_fetch_instr s9 = Some (a64_b 1%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s9) (N.of_nat (4 * 10)%nat)) =
      Some (a64_b 1%N)).
    rewrite Hfetch32eq', Hmem8.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk10.
    change (a64_decode_word
      (N.land (a64_word (a64_b 1%N)) a64_mask32) =
      Some (a64_b 1%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_keyq_b1. }
  assert (Hstep10 : a64_step s9 = s10).
  { rewrite (a64_step_of_fetch s9 (a64_b 1%N) Hhalt9 Hfetch10).
    cbn [a64_is_control a64_exec].
    rewrite Hpc9.
    assert (Hpc9f : N.of_nat (4 * 10)%nat = 40%N) by reflexivity.
    rewrite Hpc9f, a64_rel_target_h_key_loop.
    unfold s10. reflexivity. }
  assert (Hstate10 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L r (N.land byteval a64_mask32)) s10).
  { unfold s10. apply a64_guest_state_ok_set_pc. exact Hstate9. }
  assert (Hrun10 : a64_run 10%nat s = s10).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))))) = s10).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8, Hstep9, Hstep10.
    reflexivity. }
  unfold byteval, bytebase in *.
  rewrite Hrun10.
  split.
  { unfold s10. reflexivity. }
  split.
  { exact Hstate10. }
  split.
  { unfold s10, s9, s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s10, s9, s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_vpoke_index
    (s : A64State) (L : LPState) (a : nat) : N :=
  N.land (nth a (lp_reg L) 0%N) a64_mask32.

Definition a64_h_vpoke_char (L : LPState) (r : nat) : N :=
  a64_ubfx_val false
    (N.land (nth r (lp_reg L) 0%N) a64_mask32) 0%N 16%N.

Definition a64_h_vpoke_cell
    (s : A64State) (L : LPState) (a : nat) : N :=
  N.land
    (a64_mem s
      (a64_idx_addr_scaled 1%N (a64_reg s 27)
        (a64_h_vpoke_index s L a)))
    0xFFFF%N.

Definition a64_h_vpoke_eq
    (s : A64State) (L : LPState) (a r : nat) : bool :=
  N.eqb
    (a64_sub_w
      (N.land (a64_h_vpoke_char L r) a64_mask32)
      (N.land (a64_h_vpoke_cell s L a) a64_mask32))
    0%N.

Definition a64_h_vpoke_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_subs_w_imm 31 13 2000%N;
   a64_b_cond 2%N 6%N;
   a64_ldr_w_idx 14 21 9;
   a64_ubfx false 14 14 0%N 16%N;
   a64_ldrh_w_idx 2 27 13;
   a64_adds_reg false true 31 14 2;
   a64_b_cond 0%N 1%N].

Lemma a64_decode_h_vpoke_ldr14 :
  a64_decode_word (a64_word (a64_ldr_w_idx 14 21 9)) =
  Some (a64_ldr_w_idx 14 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_vpoke_ubfx14 :
  a64_decode_word
    (a64_word (a64_ubfx false 14 14 0%N 16%N)) =
  Some (a64_ubfx false 14 14 0%N 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_vpoke_cmp :
  a64_decode_word
    (a64_word (a64_adds_reg false true 31 14 2)) =
  Some (a64_adds_reg false true 31 14 2).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_vpoke_hs_branch :
  a64_decode_word (a64_word (a64_b_cond 2%N 6%N)) =
  Some (a64_b_cond 2%N 6%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_b_eq1 :
  a64_decode_word (a64_word (a64_b_cond 0%N 1%N)) =
  Some (a64_b_cond 0%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_vpoke_hs :
  a64_rel_target19 8%N 6%N = 32%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_vpoke_eq :
  a64_rel_target19 28%N 1%N = 32%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_vpoke_ldr14 :
  forall s,
    a64_exec (a64_ldr_w_idx 14 21 9) s =
    a64_set_reg s 14
      (N.land
        (a64_mem s
          (a64_idx_addr false (a64_reg s 21) (a64_reg s 9)))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_vpoke_ubfx14 :
  forall s,
    a64_exec (a64_ubfx false 14 14 0%N 16%N) s =
    a64_set_reg s 14
      (a64_ubfx_val false (a64_reg s 14) 0%N 16%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_vpoke_cmp :
  forall s,
    a64_exec (a64_adds_reg false true 31 14 2) s =
    a64_set_nzcv s
      (N.eqb
        (a64_sub_w
          (N.land (a64_reg s 14) a64_mask32)
          (N.land (a64_reg s 2) a64_mask32)) 0%N)
      (N.leb
        (N.land (a64_reg s 2) a64_mask32)
        (N.land (a64_reg s 14) a64_mask32))
      (a64_sign_bit false
        (a64_sub_w
          (N.land (a64_reg s 14) a64_mask32)
          (N.land (a64_reg s 2) a64_mask32)))
      (a64_overflow_sub false
        (N.land (a64_reg s 14) a64_mask32)
        (N.land (a64_reg s 2) a64_mask32)
        (a64_sub_w
          (N.land (a64_reg s 14) a64_mask32)
          (N.land (a64_reg s 2) a64_mask32))).
Proof.
  intro s.
  unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_add_or_sub_reg].
  reflexivity.
Qed.

Lemma a64_exec_h_vpoke_hs_branch :
  forall s,
    a64_exec (a64_b_cond 2%N 6%N) s =
    a64_set_pc s
      (if a64_cf s
       then a64_rel_target19 (a64_pc s) 6%N
       else N.add (a64_pc s) 4%N).
Proof.
  intro s. unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat].
  reflexivity.
Qed.

Lemma a64_exec_h_b_eq1 :
  forall s,
    a64_exec (a64_b_cond 0%N 1%N) s =
    a64_set_pc s
      (if a64_zf s
       then a64_rel_target19 (a64_pc s) 1%N
       else N.add (a64_pc s) 4%N).
Proof.
  intro s. unfold a64_exec. cbn zeta.
  unfold a64_cond_holds. cbn [N.to_nat].
  reflexivity.
Qed.

Lemma a64_run_h_vpoke_out :
  forall bound tn L s rest a,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_vpoke_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    (a < 16)%nat ->
    N.leb 2000%N (a64_h_vpoke_index s L a) = true ->
    a64_pc (a64_run 3%nat s) = 32%N /\
    A64GuestStateOk bound tn L (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_out (a64_run 3%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a Hstate Hpc Hmem Hhalt Hidx10 Ha Hhs.
  set (lowA := a64_h_vpoke_index s L a).
  assert (Hhs_low : N.leb 2000%N lowA = true).
  { unfold lowA, a64_h_vpoke_index. exact Hhs. }
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 13 2000%N) s1) 8%N).
  set (s3 := a64_set_pc s2 32%N).
  assert (Hk0 : (0 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp. exact Hhalt1. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_vpoke_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_vpoke_program rest).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp. exact Hmem1. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpoke_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpoke_program rest
      1%nat s1 (a64_subs_w_imm 31 13 2000%N)
      Hk1 eq_refl a64_decode_h_vpeek_cmp
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA, a64_h_vpoke_index.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (HlowA_id : N.land lowA a64_mask32 = lowA).
  { unfold lowA, a64_h_vpoke_index. apply N_land_mask32_idem. }
  assert (Hcf_s2 : a64_cf s2 =
    N.leb 2000%N (N.land (a64_reg s1 13) a64_mask32)).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_cf a64_set_pc a64_set_nzcv]. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_vpoke_program rest
      2%nat s2 (a64_b_cond 2%N 6%N)
      Hk2 eq_refl a64_decode_h_vpoke_hs_branch
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_vpoke_hs_branch, Hcf_s2, Hreg13_s1,
      HlowA_id, Hhs_low.
    change (a64_set_pc s2
      (a64_rel_target19 (a64_pc s2) 6%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target19_h_vpoke_hs.
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  unfold lowA in *.
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { unfold s3, s2, s1. exact Hhalt. }
  { unfold s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_vpoke_eq :
  forall bound tn L s rest a r,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_vpoke_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat r ->
    (a < 16)%nat ->
    (r < 16)%nat ->
    N.leb 2000%N (a64_h_vpoke_index s L a) = false ->
    a64_h_vpoke_eq s L a r = true ->
    a64_pc (a64_run 8%nat s) = 32%N /\
    A64GuestStateOk bound tn L (a64_run 8%nat s) /\
    a64_halted (a64_run 8%nat s) = false /\
    a64_out (a64_run 8%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a r Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hr Hcf Heq.
  set (lowA := a64_h_vpoke_index s L a).
  set (lowR := N.land (nth r (lp_reg L) 0%N) a64_mask32).
  set (charv := a64_ubfx_val false lowR 0%N 16%N).
  assert (Hcf_low : N.leb 2000%N lowA = false).
  { unfold lowA, a64_h_vpoke_index. exact Hcf. }
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 13 2000%N) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 14 21 9) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_ubfx false 14 14 0%N 16%N) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_ldrh_w_idx 2 27 13) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_adds_reg false true 31 14 2) s6) 28%N).
  set (s8 := a64_set_pc s7 32%N).
  assert (Hk0 : (0 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_vpoke_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_vpoke_ldr14. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_vpoke_ubfx14. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_vpeek_ldrh. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_vpoke_cmp. exact Hhalt6. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_vpoke_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_vpoke_program rest).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_vpoke_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_vpoke_program rest).
  { unfold s4. rewrite a64_exec_h_vpoke_ldr14. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_vpoke_program rest).
  { unfold s5. rewrite a64_exec_h_vpoke_ubfx14. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_vpoke_program rest).
  { unfold s6. rewrite a64_exec_h_vpeek_ldrh. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_vpoke_program rest).
  { unfold s7. rewrite a64_exec_h_vpoke_cmp. exact Hmem6. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpoke_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpoke_program rest
      1%nat s1 (a64_subs_w_imm 31 13 2000%N)
      Hk1 eq_refl a64_decode_h_vpeek_cmp
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA, a64_h_vpoke_index.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (HlowA_id : N.land lowA a64_mask32 = lowA).
  { unfold lowA, a64_h_vpoke_index. apply N_land_mask32_idem. }
  assert (Hcf_s2 : a64_cf s2 =
    N.leb 2000%N (N.land (a64_reg s1 13) a64_mask32)).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_cf a64_set_pc a64_set_nzcv]. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_vpoke_program rest
      2%nat s2 (a64_b_cond 2%N 6%N)
      Hk2 eq_refl a64_decode_h_vpoke_hs_branch
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_vpoke_hs_branch, Hcf_s2, Hreg13_s1,
      HlowA_id, Hcf_low.
    change (a64_set_pc s2 (N.add (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    cbn [N.add].
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg13_s1. }
  assert (Hreg13_s3 : a64_reg s3 13 = lowA).
  { unfold s3. exact Hreg13_s2. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat r).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat r).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat r).
  { unfold s3. exact Hreg9_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpoke_program rest
      3%nat s3 (a64_ldr_w_idx 14 21 9)
      Hk3 eq_refl a64_decode_h_vpoke_ldr14
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_vpoke_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hreg14_s4 : a64_reg s4 14 = lowR).
  { unfold s4, lowR.
    exact (a64_guest_state_ok_ldr_w_guest_reg
      bound tn L s3 14 r Hstate3 Hreg9_s3 Hr). }
  assert (Hreg13_s4 : a64_reg s4 13 = lowA).
  { unfold s4. rewrite a64_exec_h_vpoke_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s3. }
  assert (Hreg27_s1 : a64_reg s1 27 = a64_reg s 27).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg27_s2 : a64_reg s2 27 = a64_reg s 27).
  { unfold s2. rewrite a64_exec_h_vpeek_cmp.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg27_s1. }
  assert (Hreg27_s3 : a64_reg s3 27 = a64_reg s 27).
  { unfold s3. exact Hreg27_s2. }
  assert (Hreg27_s4 : a64_reg s4 27 = a64_reg s 27).
  { unfold s4. rewrite a64_exec_h_vpoke_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg27_s3. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpoke_program rest
      4%nat s4 (a64_ubfx false 14 14 0%N 16%N)
      Hk4 eq_refl a64_decode_h_vpoke_ubfx14
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_vpoke_ubfx14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg14_s5 : a64_reg s5 14 = charv).
  { unfold s5, charv. rewrite a64_exec_h_vpoke_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s4. reflexivity. }
  assert (Hreg13_s5 : a64_reg s5 13 = lowA).
  { unfold s5. rewrite a64_exec_h_vpoke_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s4. }
  assert (Hreg27_s5 : a64_reg s5 27 = a64_reg s 27).
  { unfold s5. rewrite a64_exec_h_vpoke_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg27_s4. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat r).
  { unfold s4. rewrite a64_exec_h_vpoke_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat r).
  { unfold s5. rewrite a64_exec_h_vpoke_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s4. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpoke_program rest
      5%nat s5 (a64_ldrh_w_idx 2 27 13)
      Hk5 eq_refl a64_decode_h_vpeek_ldrh
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_vpeek_ldrh.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hreg2_s6 : a64_reg s6 2 = a64_h_vpoke_cell s L a).
  { unfold s6, a64_h_vpoke_cell. rewrite a64_exec_h_vpeek_ldrh.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg27_s5, Hreg13_s5, Hmem5, <- Hmem.
    unfold lowA, a64_h_vpoke_index. reflexivity. }
  assert (Hreg14_s6 : a64_reg s6 14 = charv).
  { unfold s6. rewrite a64_exec_h_vpeek_ldrh.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg14_s5. }
  assert (Hreg9_s6 : a64_reg s6 9 = N.of_nat r).
  { unfold s6. rewrite a64_exec_h_vpeek_ldrh.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s5. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_vpoke_program rest
      6%nat s6 (a64_adds_reg false true 31 14 2)
      Hk6 eq_refl a64_decode_h_vpoke_cmp
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. rewrite a64_exec_h_vpoke_cmp.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate6. }
  assert (Hreg14_s7 : a64_reg s7 14 = charv).
  { unfold s7. rewrite a64_exec_h_vpoke_cmp.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg14_s6. }
  assert (Hreg2_s7 : a64_reg s7 2 = a64_h_vpoke_cell s L a).
  { unfold s7. rewrite a64_exec_h_vpoke_cmp.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg2_s6. }
  assert (Hzf_s7 : a64_zf s7 = a64_h_vpoke_eq s L a r).
  { unfold s7. rewrite a64_exec_h_vpoke_cmp.
    cbn [a64_zf a64_set_pc a64_set_nzcv].
    rewrite Hreg14_s6, Hreg2_s6.
    unfold a64_h_vpoke_eq, a64_h_vpoke_char, charv, lowR.
    reflexivity. }
  assert (Hzf_true : a64_zf s7 = true).
  { rewrite Hzf_s7. exact Heq. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_control a64_h_vpoke_program rest
      7%nat s7 (a64_b_cond 0%N 1%N)
      Hk7 eq_refl a64_decode_h_b_eq1
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_b_eq1, Hzf_true.
    change (a64_set_pc s7
      (a64_rel_target19 (a64_pc s7) 1%N) = s8).
    rewrite Hpc7.
    assert (Hpc7f : N.of_nat (4 * 7)%nat = 28%N) by reflexivity.
    rewrite Hpc7f, a64_rel_target19_h_vpoke_eq.
    unfold s8. reflexivity. }
  assert (Hstate8 : A64GuestStateOk bound tn L s8).
  { unfold s8. apply a64_guest_state_ok_set_pc. exact Hstate7. }
  assert (Hrun8 : a64_run 8%nat s = s8).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))) = s8).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8.
    reflexivity. }
  unfold lowA, lowR, charv in *.
  rewrite Hrun8.
  split.
  { unfold s8. reflexivity. }
  split.
  { exact Hstate8. }
  split.
  { unfold s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_dispset_index
    (s : A64State) (L : LPState) (r : nat) : N :=
  N.land (nth r (lp_reg L) 0%N) a64_mask32.

Definition a64_h_dispset_high
    (s : A64State) (L : LPState) (r : nat) : N :=
  N.land
    (a64_shift_val false a64_shift_lsr
      (a64_h_dispset_index s L r) 16%N)
    a64_mask32.

Definition a64_h_dispset_low
    (s : A64State) (L : LPState) (r : nat) : N :=
  N.land
    (a64_ubfx_val false
      (a64_h_dispset_index s L r) 0%N 8%N)
    a64_mask32.

Definition a64_h_dispset_eqbyte
    (s : A64State) (L : LPState) (r : nat) : bool :=
  N.eqb (a64_sub_w (a64_h_dispset_low s L r) 19%N) 0%N.

Definition a64_h_dispset_program : list A64Instr :=
  [a64_ldr_w_idx 13 21 9;
   a64_shift_imm false a64_shift_lsr 2 13 16%N;
   a64_cbnz_w 2 4%N;
   a64_ubfx false 13 13 0%N 8%N;
   a64_subs_w_imm 31 13 19%N;
   a64_b_cond 0%N 1%N].

Lemma a64_decode_h_dispset_ldr :
  a64_decode_word (a64_word (a64_ldr_w_idx 13 21 9)) =
  Some (a64_ldr_w_idx 13 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_dispset_lsr :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsr 2 13 16%N)) =
  Some (a64_shift_imm false a64_shift_lsr 2 13 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_dispset_cbnz :
  a64_decode_word (a64_word (a64_cbnz_w 2 4%N)) =
  Some (a64_cbnz_w 2 4%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_dispset_ubfx13 :
  a64_decode_word
    (a64_word (a64_ubfx false 13 13 0%N 8%N)) =
  Some (a64_ubfx false 13 13 0%N 8%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_dispset_cmp19 :
  a64_decode_word (a64_word (a64_subs_w_imm 31 13 19%N)) =
  Some (a64_subs_w_imm 31 13 19%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_dispset_cbnz :
  a64_rel_target19 8%N 4%N = 24%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_dispset_ldr :
  forall s,
    a64_exec (a64_ldr_w_idx 13 21 9) s =
    a64_set_reg s 13
      (N.land
        (a64_mem s
          (a64_idx_addr false (a64_reg s 21) (a64_reg s 9)))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_dispset_lsr :
  forall s,
    a64_exec (a64_shift_imm false a64_shift_lsr 2 13 16%N) s =
    a64_set_reg s 2
      (a64_shift_val false a64_shift_lsr (a64_reg s 13) 16%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_dispset_cbnz :
  forall s,
    a64_exec (a64_cbnz_w 2 4%N) s =
    a64_set_pc s
      (if negb (N.eqb (N.land (a64_reg s 2) a64_mask32) 0%N)
       then a64_rel_target19 (a64_pc s) 4%N
       else N.add (a64_pc s) 4%N).
Proof.
  intros. unfold a64_exec. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_dispset_ubfx13 :
  forall s,
    a64_exec (a64_ubfx false 13 13 0%N 8%N) s =
    a64_set_reg s 13
      (a64_ubfx_val false (a64_reg s 13) 0%N 8%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_dispset_cmp19 :
  forall s,
    a64_exec (a64_subs_w_imm 31 13 19%N) s =
    a64_set_nzcv s
      (N.eqb
        (a64_sub_w (N.land (a64_reg s 13) a64_mask32) 19%N) 0%N)
      (N.leb 19%N (N.land (a64_reg s 13) a64_mask32))
      (a64_sign_bit false
        (a64_sub_w (N.land (a64_reg s 13) a64_mask32) 19%N))
      (a64_overflow_sub false
        (N.land (a64_reg s 13) a64_mask32) 19%N
        (a64_sub_w (N.land (a64_reg s 13) a64_mask32) 19%N)).
Proof.
  intro s. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_run_h_dispset_high :
  forall bound tn L s rest r,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_dispset_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    N.eqb (a64_h_dispset_high s L r) 0%N = false ->
    a64_pc (a64_run 3%nat s) = 24%N /\
    A64GuestStateOk bound tn L (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_out (a64_run 3%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hstate Hpc Hmem Hhalt
    Hidx9 Hr Hhigh.
  set (lowA := a64_h_dispset_index s L r).
  assert (Hhigh' : N.eqb
    (N.land
      (a64_shift_val false a64_shift_lsr lowA 16%N)
      a64_mask32) 0%N = false).
  { unfold lowA, a64_h_dispset_index, a64_h_dispset_high. exact Hhigh. }
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 9) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsr 2 13 16%N) s1) 8%N).
  set (s3 := a64_set_pc s2 24%N).
  assert (Hk0 : (0 < length a64_h_dispset_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_dispset_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_dispset_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_dispset_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_dispset_lsr. exact Hhalt1. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_dispset_program rest).
  { unfold s1. rewrite a64_exec_h_dispset_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_dispset_program rest).
  { unfold s2. rewrite a64_exec_h_dispset_lsr. exact Hmem1. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispset_program rest
      0%nat s (a64_ldr_w_idx 13 21 9)
      Hk0 eq_refl a64_decode_h_dispset_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispset_program rest
      1%nat s1 (a64_shift_imm false a64_shift_lsr 2 13 16%N)
      Hk1 eq_refl a64_decode_h_dispset_lsr
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_dispset_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_dispset_lsr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA, a64_h_dispset_index.
    exact (a64_guest_state_ok_ldr_w_guest_reg
      bound tn L s 13 r Hstate Hidx9 Hr). }
  assert (Hreg2_s2 : a64_reg s2 2 =
    a64_shift_val false a64_shift_lsr lowA 16%N).
  { unfold s2. rewrite a64_exec_h_dispset_lsr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1. reflexivity. }
  assert (Hhigh_s2 : N.land (a64_reg s2 2) a64_mask32 =
    a64_h_dispset_high s L r).
  { rewrite Hreg2_s2. unfold a64_h_dispset_high, lowA,
      a64_h_dispset_index. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_dispset_program rest
      2%nat s2 (a64_cbnz_w 2 4%N)
      Hk2 eq_refl a64_decode_h_dispset_cbnz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_dispset_cbnz, Hhigh_s2, Hhigh.
    change (a64_set_pc s2
      (a64_rel_target19 (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f, a64_rel_target19_h_dispset_cbnz.
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  unfold lowA in *.
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { unfold s3, s2, s1. exact Hhalt. }
  { unfold s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_dispset_not_sentinel :
  forall bound tn L s rest r,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_dispset_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    N.eqb (a64_h_dispset_high s L r) 0%N = true ->
    a64_h_dispset_eqbyte s L r = false ->
    a64_pc (a64_run 6%nat s) = 24%N /\
    A64GuestStateOk bound tn L (a64_run 6%nat s) /\
    a64_halted (a64_run 6%nat s) = false /\
    a64_out (a64_run 6%nat s) = a64_out s.
Proof.
  intros bound tn L s rest r Hstate Hpc Hmem Hhalt
    Hidx9 Hr Hhigh Hsent.
  set (lowA := a64_h_dispset_index s L r).
  set (lowraw := a64_ubfx_val false lowA 0%N 8%N).
  assert (Hhigh' : N.eqb
    (N.land
      (a64_shift_val false a64_shift_lsr lowA 16%N)
      a64_mask32) 0%N = true).
  { unfold lowA, a64_h_dispset_index, a64_h_dispset_high. exact Hhigh. }
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 9) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsr 2 13 16%N) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_ubfx false 13 13 0%N 8%N) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 13 19%N) s4) 20%N).
  set (s6 := a64_set_pc s5 24%N).
  assert (Hk0 : (0 < length a64_h_dispset_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_dispset_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_dispset_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_dispset_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_dispset_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_dispset_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_dispset_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_dispset_lsr. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_dispset_ubfx13. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_dispset_cmp19. exact Hhalt4. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_dispset_program rest).
  { unfold s1. rewrite a64_exec_h_dispset_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_dispset_program rest).
  { unfold s2. rewrite a64_exec_h_dispset_lsr. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_dispset_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_dispset_program rest).
  { unfold s4. rewrite a64_exec_h_dispset_ubfx13. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_dispset_program rest).
  { unfold s5. rewrite a64_exec_h_dispset_cmp19. exact Hmem4. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispset_program rest
      0%nat s (a64_ldr_w_idx 13 21 9)
      Hk0 eq_refl a64_decode_h_dispset_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispset_program rest
      1%nat s1 (a64_shift_imm false a64_shift_lsr 2 13 16%N)
      Hk1 eq_refl a64_decode_h_dispset_lsr
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_dispset_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_dispset_lsr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA, a64_h_dispset_index.
    exact (a64_guest_state_ok_ldr_w_guest_reg
      bound tn L s 13 r Hstate Hidx9 Hr). }
  assert (Hreg2_s2 : a64_reg s2 2 =
    a64_shift_val false a64_shift_lsr lowA 16%N).
  { unfold s2. rewrite a64_exec_h_dispset_lsr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1. reflexivity. }
  assert (Hhigh_s2 : N.land (a64_reg s2 2) a64_mask32 =
    a64_h_dispset_high s L r).
  { rewrite Hreg2_s2. unfold a64_h_dispset_high, lowA,
      a64_h_dispset_index. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_dispset_program rest
      2%nat s2 (a64_cbnz_w 2 4%N)
      Hk2 eq_refl a64_decode_h_dispset_cbnz
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_dispset_cbnz, Hhigh_s2, Hhigh.
    change (a64_set_pc s2 (N.add (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f.
    cbn [N.add].
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hreg13_s2 : a64_reg s2 13 = lowA).
  { unfold s2. rewrite a64_exec_h_dispset_lsr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s1. }
  assert (Hreg13_s3 : a64_reg s3 13 = lowA).
  { unfold s3. exact Hreg13_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispset_program rest
      3%nat s3 (a64_ubfx false 13 13 0%N 8%N)
      Hk3 eq_refl a64_decode_h_dispset_ubfx13
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_dispset_ubfx13.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hreg13_s4 : a64_reg s4 13 = lowraw).
  { unfold s4, lowraw. rewrite a64_exec_h_dispset_ubfx13.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s3. reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_dispset_program rest
      4%nat s4 (a64_subs_w_imm 31 13 19%N)
      Hk4 eq_refl a64_decode_h_dispset_cmp19
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_dispset_cmp19.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate4. }
  assert (Hreg13_s5 : a64_reg s5 13 = lowraw).
  { unfold s5. rewrite a64_exec_h_dispset_cmp19.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg13_s4. }
  assert (Hzf_s5 : a64_zf s5 = a64_h_dispset_eqbyte s L r).
  { unfold s5. rewrite a64_exec_h_dispset_cmp19.
    cbn [a64_zf a64_set_pc a64_set_nzcv].
    rewrite Hreg13_s4.
    unfold a64_h_dispset_eqbyte, a64_h_dispset_low,
      lowraw, lowA, a64_h_dispset_index.
    reflexivity. }
  assert (Hzf_false : a64_zf s5 = false).
  { rewrite Hzf_s5. exact Hsent. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_control a64_h_dispset_program rest
      5%nat s5 (a64_b_cond 0%N 1%N)
      Hk5 eq_refl a64_decode_h_b_eq1
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_b_eq1, Hzf_false.
    change (a64_set_pc s5 (N.add (a64_pc s5) 4%N) = s6).
    rewrite Hpc5.
    assert (Hpc5f : N.of_nat (4 * 5)%nat = 20%N) by reflexivity.
    rewrite Hpc5f.
    cbn [N.add].
    unfold s6. reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. apply a64_guest_state_ok_set_pc. exact Hstate5. }
  assert (Hrun6 : a64_run 6%nat s = s6).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))) = s6).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6.
    reflexivity. }
  unfold lowA, lowraw in *.
  rewrite Hrun6.
  split.
  { unfold s6. reflexivity. }
  split.
  { exact Hstate6. }
  split.
  { unfold s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Definition a64_h_bcopy_count (L : LPState) (b : nat) : N :=
  N.land (nth b (lp_reg L) 0%N) a64_mask32.

Definition a64_h_bcopy_program : list A64Instr :=
  [a64_ldr_w_idx 16 21 9;
   a64_ldr_w_idx 13 21 10;
   a64_ldr_w_idx 14 21 12;
   a64_cbz_w 14 1%N].

Definition a64_h_bfill_program : list A64Instr :=
  a64_h_bcopy_program.

Lemma a64_decode_h_bcopy_ldr16 :
  a64_decode_word (a64_word (a64_ldr_w_idx 16 21 9)) =
  Some (a64_ldr_w_idx 16 21 9).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_bcopy_cbz :
  a64_decode_word (a64_word (a64_cbz_w 14 1%N)) =
  Some (a64_cbz_w 14 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_bcopy_zero :
  a64_rel_target19 12%N 1%N = 16%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_bcopy_ldr16 :
  forall s,
    a64_exec (a64_ldr_w_idx 16 21 9) s =
    a64_set_reg s 16
      (N.land
        (a64_mem s
          (a64_idx_addr false (a64_reg s 21) (a64_reg s 9)))
        a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_bcopy_cbz :
  forall s,
    a64_exec (a64_cbz_w 14 1%N) s =
    a64_set_pc s
      (if N.eqb (N.land (a64_reg s 14) a64_mask32) 0%N
       then a64_rel_target19 (a64_pc s) 1%N
       else N.add (a64_pc s) 4%N).
Proof.
  intros. unfold a64_exec. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_run_h_bcopy_zero :
  forall bound tn L s rest d a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_bcopy_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat d ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (d < 16)%nat ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    N.eqb (a64_h_bcopy_count L b) 0%N = true ->
    a64_pc (a64_run 4%nat s) = 16%N /\
    A64GuestStateOk bound tn L (a64_run 4%nat s) /\
    a64_halted (a64_run 4%nat s) = false /\
    a64_out (a64_run 4%nat s) = a64_out s.
Proof.
  intros bound tn L s rest d a b Hstate Hpc Hmem Hhalt
    Hidx9 Hidx10 Hidx12 Hd Ha Hb Hzero.
  set (count := a64_h_bcopy_count L b).
  assert (Hzero' : N.eqb count 0%N = true).
  { unfold count, a64_h_bcopy_count. exact Hzero. }
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 16 21 9) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 14 21 12) s2) 12%N).
  set (s4 := a64_set_pc s3 16%N).
  assert (Hk0 : (0 < length a64_h_bcopy_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_bcopy_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_bcopy_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_bcopy_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_bcopy_ldr16. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_shift_ldr. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_addsub_ldr14. exact Hhalt2. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_bcopy_program rest).
  { unfold s1. rewrite a64_exec_h_bcopy_ldr16. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_bcopy_program rest).
  { unfold s2. rewrite a64_exec_h_shift_ldr. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_bcopy_program rest).
  { unfold s3. rewrite a64_exec_h_addsub_ldr14. exact Hmem2. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bcopy_program rest
      0%nat s (a64_ldr_w_idx 16 21 9)
      Hk0 eq_refl a64_decode_h_bcopy_ldr16
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bcopy_program rest
      1%nat s1 (a64_ldr_w_idx 13 21 10)
      Hk1 eq_refl a64_decode_h_shift_ldr
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_bcopy_program rest
      2%nat s2 (a64_ldr_w_idx 14 21 12)
      Hk2 eq_refl a64_decode_h_addsub_ldr14
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_bcopy_ldr16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hidx10_s1 : a64_reg s1 10 = N.of_nat a).
  { unfold s1. rewrite a64_exec_h_bcopy_ldr16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx10. }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_bcopy_ldr16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx12. }
  assert (Hidx12_s2 : a64_reg s2 12 = N.of_nat b).
  { unfold s2. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx12_s1. }
  assert (Hcount_s3 : a64_reg s3 14 = count).
  { unfold s3, count, a64_h_bcopy_count.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s2 14 12 b Hstate2 Hidx12_s2 Hb). }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_control a64_h_bcopy_program rest
      3%nat s3 (a64_cbz_w 14 1%N)
      Hk3 eq_refl a64_decode_h_bcopy_cbz
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_bcopy_cbz, Hcount_s3.
    assert (Hcount_id : N.land count a64_mask32 = count).
    { unfold count, a64_h_bcopy_count. apply N_land_mask32_idem. }
    rewrite Hcount_id, Hzero'.
    change (a64_set_pc s3
      (a64_rel_target19 (a64_pc s3) 1%N) = s4).
    rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f, a64_rel_target19_h_bcopy_zero.
    unfold s4. reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate3. }
  assert (Hrun4 : a64_run 4%nat s = s4).
  { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4.
    reflexivity. }
  unfold count in *.
  rewrite Hrun4.
  split.
  { unfold s4. reflexivity. }
  split.
  { exact Hstate4. }
  split.
  { unfold s4, s3, s2, s1. exact Hhalt. }
  { unfold s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_bfill_zero :
  forall bound tn L s rest d a b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_bfill_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat d ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    (d < 16)%nat ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    N.eqb (a64_h_bcopy_count L b) 0%N = true ->
    a64_pc (a64_run 4%nat s) = 16%N /\
    A64GuestStateOk bound tn L (a64_run 4%nat s) /\
    a64_halted (a64_run 4%nat s) = false /\
    a64_out (a64_run 4%nat s) = a64_out s.
Proof.
  intros bound tn L s rest d a b Hstate Hpc Hmem Hhalt
    Hidx9 Hidx10 Hidx12 Hd Ha Hb Hzero.
  unfold a64_h_bfill_program.
  exact (a64_run_h_bcopy_zero bound tn L s rest d a b
    Hstate Hpc Hmem Hhalt Hidx9 Hidx10 Hidx12 Hd Ha Hb Hzero).
Qed.

Definition a64_h_stw_code : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_logic_reg false a64_op_and 13 13 23;
   a64_ldr_w_idx 14 21 12;
   a64_ubfx false 14 14 0%N 4%N;
   a64_ldr_w_idx 16 21 9;
   a64_ubfx false 2 14 2%N 2%N;
   a64_bl 9%N;
   a64_shift_imm true a64_shift_lsl 17 2 48%N;
   a64_ubfx false 2 14 0%N 2%N;
   a64_bl 6%N;
   a64_rev16 false 2 2;
   a64_logic_reg true a64_op_orr 17 17 2;
   a64_logic_shift true a64_op_orr false 17 17 16
     a64_shift_lsl 16%N;
   a64_str_x_idx 17 19 13;
   a64_b 8%N].

Definition a64_h_stw_program : list A64Instr :=
  a64_h_stw_code ++ a64_mkhead_program.

Lemma a64_decode_h_stw_ubfx14 :
  a64_decode_word
    (a64_word (a64_ubfx false 14 14 0%N 4%N)) =
  Some (a64_ubfx false 14 14 0%N 4%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_ubfx2_hi :
  a64_decode_word
    (a64_word (a64_ubfx false 2 14 2%N 2%N)) =
  Some (a64_ubfx false 2 14 2%N 2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_bl9 :
  a64_decode_word (a64_word (a64_bl 9%N)) =
  Some (a64_bl 9%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_lsl17 :
  a64_decode_word
    (a64_word (a64_shift_imm true a64_shift_lsl 17 2 48%N)) =
  Some (a64_shift_imm true a64_shift_lsl 17 2 48%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_ubfx2_lo :
  a64_decode_word
    (a64_word (a64_ubfx false 2 14 0%N 2%N)) =
  Some (a64_ubfx false 2 14 0%N 2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_bl6 :
  a64_decode_word (a64_word (a64_bl 6%N)) =
  Some (a64_bl 6%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_rev16 :
  a64_decode_word (a64_word (a64_rev16 false 2 2)) =
  Some (a64_rev16 false 2 2).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_orr_x :
  a64_decode_word
    (a64_word (a64_logic_reg true a64_op_orr 17 17 2)) =
  Some (a64_logic_reg true a64_op_orr 17 17 2).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_orr_lsl :
  a64_decode_word
    (a64_word (a64_logic_shift true a64_op_orr false 17 17 16
      a64_shift_lsl 16%N)) =
  Some (a64_logic_shift true a64_op_orr false 17 17 16
    a64_shift_lsl 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_str :
  a64_decode_word
    (a64_word (a64_str_x_idx 17 19 13)) =
  Some (a64_str_x_idx 17 19 13).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_stw_branch :
  a64_decode_word (a64_word (a64_b 8%N)) =
  Some (a64_b 8%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_stw_bl9 :
  a64_rel_target 24%N 9%N = 60%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_stw_bl6 :
  a64_rel_target 36%N 6%N = 60%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_stw_loop :
  a64_rel_target 56%N 8%N = 88%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_stw_ubfx14 :
  forall s,
    a64_exec (a64_ubfx false 14 14 0%N 4%N) s =
    a64_set_reg s 14
      (a64_ubfx_val false (a64_reg s 14) 0%N 4%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stw_ubfx2_hi :
  forall s,
    a64_exec (a64_ubfx false 2 14 2%N 2%N) s =
    a64_set_reg s 2
      (a64_ubfx_val false (a64_reg s 14) 2%N 2%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stw_bl9 :
  forall s,
    a64_exec (a64_bl 9%N) s =
    a64_set_pc
      (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
      (a64_rel_target (a64_pc s) 9%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stw_bl6 :
  forall s,
    a64_exec (a64_bl 6%N) s =
    a64_set_pc
      (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
      (a64_rel_target (a64_pc s) 6%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stw_lsl17 :
  forall s,
    a64_exec
      (a64_shift_imm true a64_shift_lsl 17 2 48%N) s =
    a64_set_reg s 17
      (a64_shift_val true a64_shift_lsl (a64_reg s 2) 48%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stw_ubfx2_lo :
  forall s,
    a64_exec (a64_ubfx false 2 14 0%N 2%N) s =
    a64_set_reg s 2
      (a64_ubfx_val false (a64_reg s 14) 0%N 2%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_stw_rev16 :
  forall s,
    a64_exec (a64_rev16 false 2 2) s =
    a64_set_reg s 2 (a64_rev16_w_val (a64_reg s 2)).
Proof.
  intros. unfold a64_exec. cbn zeta. reflexivity.
Qed.

Lemma a64_exec_h_stw_orr_x :
  forall s,
    a64_exec (a64_logic_reg true a64_op_orr 17 17 2) s =
    a64_set_reg s 17
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 17) a64_mask64)
        (N.land (a64_reg s 2) a64_mask64)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity.
Qed.

Lemma a64_exec_h_stw_orr_lsl :
  forall s,
    a64_exec
      (a64_logic_shift true a64_op_orr false 17 17 16
        a64_shift_lsl 16%N) s =
    a64_set_reg s 17
      (a64_logic_shift_val true a64_op_orr false
        (a64_reg s 17) (a64_reg s 16) a64_shift_lsl 16%N).
Proof.
  intros. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_stw_str :
  forall s,
    a64_exec (a64_str_x_idx 17 19 13) s =
    a64_set_mem s
      (a64_idx_addr true (a64_reg s 19) (a64_reg s 13))
      (N.land (a64_reg s 17) a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_guest_state_ok_of_same_layout :
  forall bound tn L s t,
    A64GuestStateOk bound tn L s ->
    a64_reg t 19 = a64_reg s 19 ->
    a64_reg t 20 = a64_reg s 20 ->
    a64_reg t 21 = a64_reg s 21 ->
    a64_reg t 22 = a64_reg s 22 ->
    a64_mem t = a64_mem s ->
    A64GuestStateOk bound tn L t.
Proof.
  intros bound tn L s t Hstate H19 H20 H21 H22 Hmem.
  destruct Hstate as (B19 & B20 & B22 & Hregs & Hmemok).
  destruct Hregs as (B21 & Hlen & Htab).
  unfold A64GuestStateOk.
  split.
  { rewrite H19. exact B19. }
  split.
  { rewrite H20. exact B20. }
  split.
  { rewrite H22. exact B22. }
  split.
  { split.
    - rewrite H21. exact B21.
    - split.
      + exact Hlen.
      + intros r Hr.
        rewrite Hmem. apply Htab. exact Hr. }
  { intros a Ha.
    rewrite Hmem. apply Hmemok. exact Ha. }
Qed.

Lemma a64_h_stw_nth15 :
  nth 15%nat a64_h_stw_program a64_nop =
  a64_ubfx false 4 2 1%N 1%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_h_stw_nth16 :
  nth 16%nat a64_h_stw_program a64_nop =
  a64_ubfx false 5 2 0%N 1%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_h_stw_nth17 :
  nth 17%nat a64_h_stw_program a64_nop =
  a64_movz_w 6 0x7FF1%N 0.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_h_stw_nth18 :
  nth 18%nat a64_h_stw_program a64_nop =
  a64_movz_w 7 7%N 0.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_h_stw_nth19 :
  nth 19%nat a64_h_stw_program a64_nop =
  a64_madd false 6 4 7 6.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_h_stw_nth20 :
  nth 20%nat a64_h_stw_program a64_nop =
  a64_add_shift false false 2 6 5 a64_shift_lsl 15%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_h_stw_nth21 :
  nth 21%nat a64_h_stw_program a64_nop = a64_ret.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_run_h_stw_mkhead :
  forall rest s,
    a64_pc s = 60%N ->
    a64_mem s = a64_program_mem a64_h_stw_program rest ->
    a64_halted s = false ->
    a64_pc (a64_run 7%nat s) = a64_reg s 30 /\
    a64_reg (a64_run 7%nat s) 2 =
      a64_mkhead_head (a64_reg s 2) /\
    a64_reg (a64_run 7%nat s) 13 = a64_reg s 13 /\
    a64_reg (a64_run 7%nat s) 14 = a64_reg s 14 /\
    a64_reg (a64_run 7%nat s) 16 = a64_reg s 16 /\
    a64_reg (a64_run 7%nat s) 17 = a64_reg s 17 /\
    a64_reg (a64_run 7%nat s) 19 = a64_reg s 19 /\
    a64_reg (a64_run 7%nat s) 20 = a64_reg s 20 /\
    a64_reg (a64_run 7%nat s) 21 = a64_reg s 21 /\
    a64_reg (a64_run 7%nat s) 22 = a64_reg s 22 /\
    a64_reg (a64_run 7%nat s) 30 = a64_reg s 30 /\
    a64_halted (a64_run 7%nat s) = false /\
    a64_mem (a64_run 7%nat s) = a64_mem s /\
    a64_out (a64_run 7%nat s) = a64_out s.
Proof.
  intros rest s Hpc Hmem Hhalt.
  set (s1 := a64_set_pc
    (a64_set_reg s 4 (a64_mkhead_q (a64_reg s 2))) 64%N).
  set (s2 := a64_set_pc
    (a64_set_reg s1 5 (a64_mkhead_s (a64_reg s 2))) 68%N).
  set (s3 := a64_set_pc (a64_set_reg s2 6 0x7FF1%N) 72%N).
  set (s4 := a64_set_pc (a64_set_reg s3 7 7%N) 76%N).
  set (s5 := a64_set_pc
    (a64_set_reg s4 6 (a64_mkhead_part (a64_reg s 2))) 80%N).
  set (s6 := a64_set_pc
    (a64_set_reg s5 2 (a64_mkhead_head (a64_reg s 2))) 84%N).
  set (s7 := a64_set_pc s6 (a64_reg s 30)).
  assert (Hk15 : (15 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk16 : (16 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk17 : (17 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk18 : (18 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk19 : (19 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk20 : (20 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk21 : (21 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hpc15 : a64_pc s = N.of_nat (4 * 15)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc16 : a64_pc s1 = N.of_nat (4 * 16)%nat) by reflexivity.
  assert (Hpc17 : a64_pc s2 = N.of_nat (4 * 17)%nat) by reflexivity.
  assert (Hpc18 : a64_pc s3 = N.of_nat (4 * 18)%nat) by reflexivity.
  assert (Hpc19 : a64_pc s4 = N.of_nat (4 * 19)%nat) by reflexivity.
  assert (Hpc20 : a64_pc s5 = N.of_nat (4 * 20)%nat) by reflexivity.
  assert (Hpc21 : a64_pc s6 = N.of_nat (4 * 21)%nat) by reflexivity.
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_stw_program rest).
  { unfold s1. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_stw_program rest).
  { unfold s2. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_stw_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_stw_program rest).
  { unfold s4. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_stw_program rest).
  { unfold s5. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_stw_program rest).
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
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      15%nat s (a64_ubfx false 4 2 1%N 1%N)
      Hk15 a64_h_stw_nth15 a64_decode_mkhead_ubfx_q
      Hpc15 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1, a64_mkhead_q.
    unfold a64_exec.
    rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      16%nat s1 (a64_ubfx false 5 2 0%N 1%N)
      Hk16 a64_h_stw_nth16 a64_decode_mkhead_ubfx_s
      Hpc16 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2, a64_mkhead_s.
    unfold a64_exec.
    rewrite Hreg2_s1, Hpc16.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      17%nat s2 (a64_movz_w 6 0x7FF1%N 0)
      Hk17 a64_h_stw_nth17 a64_decode_mkhead_movz_7ff1
      Hpc17 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3.
    unfold a64_exec.
    rewrite a64_shift_imm16_7ff1_hw0, Hpc17.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      18%nat s3 (a64_movz_w 7 7%N 0)
      Hk18 a64_h_stw_nth18 a64_decode_mkhead_movz_7
      Hpc18 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4.
    unfold a64_exec.
    rewrite a64_shift_imm16_7_hw0, Hpc18.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      19%nat s4 (a64_madd false 6 4 7 6)
      Hk19 a64_h_stw_nth19 a64_decode_mkhead_madd
      Hpc19 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5, a64_mkhead_part.
    unfold a64_exec.
    rewrite Hreg4_s4, Hreg7_s4, Hreg6_s4, Hpc19.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      20%nat s5 (a64_add_shift false false 2 6 5 a64_shift_lsl 15%N)
      Hk20 a64_h_stw_nth20 a64_decode_mkhead_add_shift
      Hpc20 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6, a64_mkhead_head.
    unfold a64_exec.
    rewrite Hreg6_s5, Hreg5_s5, Hpc20.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_control a64_h_stw_program rest
      21%nat s6 a64_ret
      Hk21 a64_h_stw_nth21 a64_decode_encode_ret
      Hpc21 Hmem6 Hhalt6 eq_refl) as Hraw.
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

Definition a64_h_stw_lowA (L : LPState) (a : nat) : N :=
  N.land (nth a (lp_reg L) 0%N) a64_mask32.

Definition a64_h_stw_addr
    (s : A64State) (L : LPState) (a : nat) : N :=
  a64_logic_eval a64_op_and
    (a64_h_stw_lowA L a)
    (N.land (a64_reg s 23) a64_mask32).

Definition a64_h_stw_class4 (L : LPState) (b : nat) : N :=
  a64_ubfx_val false
    (N.land (nth b (lp_reg L) 0%N) a64_mask32) 0%N 4%N.

Definition a64_h_stw_hi2 (L : LPState) (b : nat) : N :=
  a64_ubfx_val false (a64_h_stw_class4 L b) 2%N 2%N.

Definition a64_h_stw_lo2 (L : LPState) (b : nat) : N :=
  a64_ubfx_val false (a64_h_stw_class4 L b) 0%N 2%N.

Definition a64_h_stw_payload (L : LPState) (d : nat) : N :=
  N.land (nth d (lp_reg L) 0%N) a64_mask32.

Definition a64_h_stw_word (L : LPState) (d b : nat) : N :=
  let high :=
    a64_shift_val true a64_shift_lsl
      (a64_mkhead_head (a64_h_stw_hi2 L b)) 48%N in
  let low :=
    a64_rev16_w_val
      (a64_mkhead_head (a64_h_stw_lo2 L b)) in
  let joined :=
    a64_logic_eval a64_op_orr
      (N.land high a64_mask64) (N.land low a64_mask64) in
  N.land
    (a64_logic_shift_val true a64_op_orr false
      joined (a64_h_stw_payload L d) a64_shift_lsl 16%N)
    a64_mask64.

Lemma a64_run_h_stw_to_call1 :
  forall bound tn L s rest a b d,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_stw_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    a64_reg s 9 = N.of_nat d ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    (d < 16)%nat ->
    a64_pc (a64_run 7%nat s) = 60%N /\
    A64GuestStateOk bound tn L (a64_run 7%nat s) /\
    a64_halted (a64_run 7%nat s) = false /\
    a64_mem (a64_run 7%nat s) =
      a64_program_mem a64_h_stw_program rest /\
    a64_out (a64_run 7%nat s) = a64_out s /\
    a64_reg (a64_run 7%nat s) 30 = 28%N /\
    a64_reg (a64_run 7%nat s) 13 = a64_h_stw_addr s L a /\
    a64_reg (a64_run 7%nat s) 14 = a64_h_stw_class4 L b /\
    a64_reg (a64_run 7%nat s) 16 = a64_h_stw_payload L d /\
    a64_reg (a64_run 7%nat s) 2 = a64_h_stw_hi2 L b.
Proof.
  intros bound tn L s rest a b d Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Hidx9 Ha Hb Hd.
  set (lowA := a64_h_stw_lowA L a).
  set (idx := a64_h_stw_addr s L a).
  set (cls4 := a64_h_stw_class4 L b).
  set (payload := a64_h_stw_payload L d).
  set (hi2 := a64_h_stw_hi2 L b).
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 13 13 23) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 14 21 12) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_ubfx false 14 14 0%N 4%N) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_ldr_w_idx 16 21 9) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_ubfx false 2 14 2%N 2%N) s5) 24%N).
  set (s7 := a64_set_pc (a64_set_reg s6 30 28%N) 60%N).
  assert (Hk0 : (0 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_ld_and. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_addsub_ldr14. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_stw_ubfx14. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_bcopy_ldr16. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_stw_ubfx2_hi. exact Hhalt5. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_stw_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_stw_program rest).
  { unfold s2. rewrite a64_exec_h_ld_and. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_stw_program rest).
  { unfold s3. rewrite a64_exec_h_addsub_ldr14. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_stw_program rest).
  { unfold s4. rewrite a64_exec_h_stw_ubfx14. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_stw_program rest).
  { unfold s5. rewrite a64_exec_h_bcopy_ldr16. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_stw_program rest).
  { unfold s6. rewrite a64_exec_h_stw_ubfx2_hi. exact Hmem5. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      1%nat s1 (a64_logic_reg false a64_op_and 13 13 23)
      Hk1 eq_refl a64_decode_h_ld_and
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      2%nat s2 (a64_ldr_w_idx 14 21 12)
      Hk2 eq_refl a64_decode_h_addsub_ldr14
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      3%nat s3 (a64_ubfx false 14 14 0%N 4%N)
      Hk3 eq_refl a64_decode_h_stw_ubfx14
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      4%nat s4 (a64_ldr_w_idx 16 21 9)
      Hk4 eq_refl a64_decode_h_bcopy_ldr16
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      5%nat s5 (a64_ubfx false 2 14 2%N 2%N)
      Hk5 eq_refl a64_decode_h_stw_ubfx2_hi
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_ld_and.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_addsub_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_stw_ubfx14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_bcopy_ldr16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_stw_ubfx2_hi.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hreg13_s1 : a64_reg s1 13 = lowA).
  { unfold s1, lowA, a64_h_stw_lowA.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hreg23_s1 : a64_reg s1 23 = a64_reg s 23).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (HlowA_id : N.land lowA a64_mask32 = lowA).
  { unfold lowA, a64_h_stw_lowA. apply N_land_mask32_idem. }
  assert (Hreg13_s2 : a64_reg s2 13 = idx).
  { unfold s2, idx, a64_h_stw_addr. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1, Hreg23_s1, HlowA_id. reflexivity. }
  assert (Hreg13_s3 : a64_reg s3 13 = idx).
  { unfold s3. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s2. }
  assert (Hidx12_s1 : a64_reg s1 12 = N.of_nat b).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx12. }
  assert (Hidx12_s2 : a64_reg s2 12 = N.of_nat b).
  { unfold s2. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx12_s1. }
  assert (Hreg14_s3 : a64_reg s3 14 =
    N.land (nth b (lp_reg L) 0%N) a64_mask32).
  { unfold s3.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s2 14 12 b Hstate2 Hidx12_s2 Hb). }
  assert (Hreg14_s4 : a64_reg s4 14 = cls4).
  { unfold s4, cls4, a64_h_stw_class4. rewrite a64_exec_h_stw_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s3. reflexivity. }
  assert (Hreg13_s4 : a64_reg s4 13 = idx).
  { unfold s4. rewrite a64_exec_h_stw_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s3. }
  assert (Hidx9_s1 : a64_reg s1 9 = N.of_nat d).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hidx9_s2 : a64_reg s2 9 = N.of_nat d).
  { unfold s2. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9_s1. }
  assert (Hidx9_s3 : a64_reg s3 9 = N.of_nat d).
  { unfold s3. rewrite a64_exec_h_addsub_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9_s2. }
  assert (Hidx9_s4 : a64_reg s4 9 = N.of_nat d).
  { unfold s4. rewrite a64_exec_h_stw_ubfx14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9_s3. }
  assert (Hreg16_s5 : a64_reg s5 16 = payload).
  { unfold s5, payload, a64_h_stw_payload.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s4 16 9 d Hstate4 Hidx9_s4 Hd). }
  assert (Hreg14_s5 : a64_reg s5 14 = cls4).
  { unfold s5. rewrite a64_exec_h_bcopy_ldr16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg14_s4. }
  assert (Hreg2_s6 : a64_reg s6 2 = hi2).
  { unfold s6, hi2, a64_h_stw_hi2. rewrite a64_exec_h_stw_ubfx2_hi.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s5. reflexivity. }
  assert (Hreg13_s5 : a64_reg s5 13 = idx).
  { unfold s5. rewrite a64_exec_h_bcopy_ldr16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s4. }
  assert (Hreg13_s6 : a64_reg s6 13 = idx).
  { unfold s6. rewrite a64_exec_h_stw_ubfx2_hi.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s5. }
  assert (Hreg14_s6 : a64_reg s6 14 = cls4).
  { unfold s6. rewrite a64_exec_h_stw_ubfx2_hi.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg14_s5. }
  assert (Hreg16_s6 : a64_reg s6 16 = payload).
  { unfold s6. rewrite a64_exec_h_stw_ubfx2_hi.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg16_s5. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_control a64_h_stw_program rest
      6%nat s6 (a64_bl 9%N)
      Hk6 eq_refl a64_decode_h_stw_bl9
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_stw_bl9, Hpc6.
    assert (Hpc6f : N.of_nat (4 * 6)%nat = 24%N) by reflexivity.
    rewrite Hpc6f, a64_rel_target_h_stw_bl9.
    cbn [N.add].
    unfold s7. reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate6. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. exact Hhalt6. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_stw_program rest).
  { unfold s7. exact Hmem6. }
  assert (Hreg13_s7 : a64_reg s7 13 = idx).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s6. }
  assert (Hreg14_s7 : a64_reg s7 14 = cls4).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg14_s6. }
  assert (Hreg16_s7 : a64_reg s7 16 = payload).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg16_s6. }
  assert (Hreg2_s7 : a64_reg s7 2 = hi2).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s6. }
  assert (Hreg30_s7 : a64_reg s7 30 = 28%N).
  { unfold s7. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hrun7 : a64_run 7%nat s = s7).
  { change (a64_step (a64_step (a64_step (a64_step
      (a64_step (a64_step (a64_step s)))))) = s7).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6, Hstep7.
    reflexivity. }
  unfold lowA, idx, cls4, payload, hi2 in *.
  rewrite Hrun7.
  split.
  { unfold s7. reflexivity. }
  split.
  { exact Hstate7. }
  split.
  { exact Hhalt7. }
  split.
  { exact Hmem7. }
  split.
  { unfold s7, s6, s5, s4, s3, s2, s1. reflexivity. }
  split.
  { exact Hreg30_s7. }
  split.
  { exact Hreg13_s7. }
  split.
  { exact Hreg14_s7. }
  split.
  { exact Hreg16_s7. }
  { exact Hreg2_s7. }
Qed.

Lemma a64_run_h_stw_after_call1 :
  forall bound tn L s rest b,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 28%N ->
    a64_mem s = a64_program_mem a64_h_stw_program rest ->
    a64_halted s = false ->
    a64_reg s 2 =
      a64_mkhead_head (a64_h_stw_hi2 L b) ->
    a64_reg s 14 = a64_h_stw_class4 L b ->
    a64_pc (a64_run 3%nat s) = 60%N /\
    A64GuestStateOk bound tn L (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_mem (a64_run 3%nat s) =
      a64_program_mem a64_h_stw_program rest /\
    a64_out (a64_run 3%nat s) = a64_out s /\
    a64_reg (a64_run 3%nat s) 30 = 40%N /\
    a64_reg (a64_run 3%nat s) 2 = a64_h_stw_lo2 L b /\
    a64_reg (a64_run 3%nat s) 17 =
      a64_shift_val true a64_shift_lsl
        (a64_mkhead_head (a64_h_stw_hi2 L b)) 48%N /\
    a64_reg (a64_run 3%nat s) 13 = a64_reg s 13 /\
    a64_reg (a64_run 3%nat s) 14 = a64_reg s 14 /\
    a64_reg (a64_run 3%nat s) 16 = a64_reg s 16.
Proof.
  intros bound tn L s rest b Hstate Hpc Hmem Hhalt Hqhead Hcls4.
  set (s1 := a64_set_pc
    (a64_exec (a64_shift_imm true a64_shift_lsl 17 2 48%N) s) 32%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ubfx false 2 14 0%N 2%N) s1) 36%N).
  set (s3 := a64_set_pc (a64_set_reg s2 30 40%N) 60%N).
  assert (Hk7 : (7 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hpc7 : a64_pc s = N.of_nat (4 * 7)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc8 : a64_pc s1 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc9 : a64_pc s2 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_stw_lsl17. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_stw_ubfx2_lo. exact Hhalt1. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_stw_program rest).
  { unfold s1. rewrite a64_exec_h_stw_lsl17. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_stw_program rest).
  { unfold s2. rewrite a64_exec_h_stw_ubfx2_lo. exact Hmem1. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      7%nat s (a64_shift_imm true a64_shift_lsl 17 2 48%N)
      Hk7 eq_refl a64_decode_h_stw_lsl17
      Hpc7 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      8%nat s1 (a64_ubfx false 2 14 0%N 2%N)
      Hk8 eq_refl a64_decode_h_stw_ubfx2_lo
      Hpc8 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc8.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_stw_lsl17.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_stw_ubfx2_lo.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hreg17_s1 : a64_reg s1 17 =
    a64_shift_val true a64_shift_lsl
      (a64_mkhead_head (a64_h_stw_hi2 L b)) 48%N).
  { unfold s1. rewrite a64_exec_h_stw_lsl17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hqhead. reflexivity. }
  assert (Hreg14_s1 : a64_reg s1 14 = a64_h_stw_class4 L b).
  { unfold s1. rewrite a64_exec_h_stw_lsl17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hcls4. }
  assert (Hreg2_s2 : a64_reg s2 2 = a64_h_stw_lo2 L b).
  { unfold s2, a64_h_stw_lo2. rewrite a64_exec_h_stw_ubfx2_lo.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s1. reflexivity. }
  assert (Hreg13_s1 : a64_reg s1 13 = a64_reg s 13).
  { unfold s1. rewrite a64_exec_h_stw_lsl17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg13_s2 : a64_reg s2 13 = a64_reg s 13).
  { unfold s2. rewrite a64_exec_h_stw_ubfx2_lo.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s1. }
  assert (Hreg16_s1 : a64_reg s1 16 = a64_reg s 16).
  { unfold s1. rewrite a64_exec_h_stw_lsl17.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg16_s2 : a64_reg s2 16 = a64_reg s 16).
  { unfold s2. rewrite a64_exec_h_stw_ubfx2_lo.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg16_s1. }
  assert (Hreg17_s2 : a64_reg s2 17 =
    a64_shift_val true a64_shift_lsl
      (a64_mkhead_head (a64_h_stw_hi2 L b)) 48%N).
  { unfold s2. rewrite a64_exec_h_stw_ubfx2_lo.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg17_s1. }
  assert (Hreg14_s2 : a64_reg s2 14 = a64_h_stw_class4 L b).
  { unfold s2. rewrite a64_exec_h_stw_ubfx2_lo.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg14_s1. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_control a64_h_stw_program rest
      9%nat s2 (a64_bl 6%N)
      Hk9 eq_refl a64_decode_h_stw_bl6
      Hpc9 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_stw_bl6, Hpc9.
    assert (Hpc9f : N.of_nat (4 * 9)%nat = 36%N) by reflexivity.
    rewrite Hpc9f, a64_rel_target_h_stw_bl6.
    cbn [N.add].
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hreg30_s3 : a64_reg s3 30 = 40%N).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg17_s3 : a64_reg s3 17 =
    a64_shift_val true a64_shift_lsl
      (a64_mkhead_head (a64_h_stw_hi2 L b)) 48%N).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg17_s2. }
  assert (Hreg2_s3 : a64_reg s3 2 = a64_h_stw_lo2 L b).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s2. }
  assert (Hreg13_s3 : a64_reg s3 13 = a64_reg s 13).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s2. }
  assert (Hreg14_s3 : a64_reg s3 14 = a64_reg s 14).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s2. symmetry. exact Hcls4. }
  assert (Hreg16_s3 : a64_reg s3 16 = a64_reg s 16).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg16_s2. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3. reflexivity. }
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { unfold s3, s2, s1. exact Hhalt. }
  split.
  { unfold s3. exact Hmem2. }
  split.
  { unfold s3, s2, s1. reflexivity. }
  split.
  { exact Hreg30_s3. }
  split.
  { exact Hreg2_s3. }
  split.
  { exact Hreg17_s3. }
  split.
  { exact Hreg13_s3. }
  split.
  { exact Hreg14_s3. }
  { exact Hreg16_s3. }
Qed.

Lemma a64_run_h_stw_tail :
  forall bound tn L s rest b d addr_nat,
    (bound <= 4366)%nat ->
    (bound <= image_len_of tn)%nat ->
    MemP_wfN tn (lp_mem L) ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 40%N ->
    a64_mem s = a64_program_mem a64_h_stw_program rest ->
    a64_halted s = false ->
    a64_reg s 2 =
      a64_mkhead_head (a64_h_stw_lo2 L b) ->
    a64_reg s 13 = N.of_nat addr_nat ->
    a64_reg s 16 = a64_h_stw_payload L d ->
    a64_reg s 17 =
      a64_shift_val true a64_shift_lsl
        (a64_mkhead_head (a64_h_stw_hi2 L b)) 48%N ->
    (addr_nat < bound)%nat ->
    a64_pc (a64_run 5%nat s) = 88%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_mem tn L addr_nat (a64_h_stw_word L d b))
      (a64_run 5%nat s) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest b d addr_nat Hb Himg Hwf Hstate Hpc Hmem
    Hhalt Hlowhead Haddr Hpayload Hhigh Haddr_bound.
  set (low :=
    a64_rev16_w_val
      (a64_mkhead_head (a64_h_stw_lo2 L b))).
  set (joined :=
    a64_logic_eval a64_op_orr
      (N.land
        (a64_shift_val true a64_shift_lsl
          (a64_mkhead_head (a64_h_stw_hi2 L b)) 48%N)
        a64_mask64)
      (N.land low a64_mask64)).
  set (wordval :=
    N.land
      (a64_logic_shift_val true a64_op_orr false
        joined (a64_h_stw_payload L d) a64_shift_lsl 16%N)
      a64_mask64).
  assert (Hword_eq : a64_h_stw_word L d b = wordval).
  { unfold a64_h_stw_word, wordval, joined, low.
    reflexivity. }
  set (s1 := a64_set_pc
    (a64_exec (a64_rev16 false 2 2) s) 44%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_logic_reg true a64_op_orr 17 17 2) s1) 48%N).
  set (s3 := a64_set_pc
    (a64_exec
      (a64_logic_shift true a64_op_orr false 17 17 16
        a64_shift_lsl 16%N) s2) 52%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_str_x_idx 17 19 13) s3) 56%N).
  set (s5 := a64_set_pc s4 88%N).
  assert (Hk10 : (10 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk12 : (12 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk13 : (13 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hk14 : (14 < length a64_h_stw_program)%nat) by (simpl; lia).
  assert (Hpc10 : a64_pc s = N.of_nat (4 * 10)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc11 : a64_pc s1 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hpc12 : a64_pc s2 = N.of_nat (4 * 12)%nat) by reflexivity.
  assert (Hpc13 : a64_pc s3 = N.of_nat (4 * 13)%nat) by reflexivity.
  assert (Hpc14 : a64_pc s4 = N.of_nat (4 * 14)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_stw_rev16. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_stw_orr_x. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_stw_orr_lsl. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_stw_str. exact Hhalt3. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_stw_program rest).
  { unfold s1. rewrite a64_exec_h_stw_rev16. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_stw_program rest).
  { unfold s2. rewrite a64_exec_h_stw_orr_x. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_stw_program rest).
  { unfold s3. rewrite a64_exec_h_stw_orr_lsl. exact Hmem2. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      10%nat s (a64_rev16 false 2 2)
      Hk10 eq_refl a64_decode_h_stw_rev16
      Hpc10 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      11%nat s1 (a64_logic_reg true a64_op_orr 17 17 2)
      Hk11 eq_refl a64_decode_h_stw_orr_x
      Hpc11 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc11.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      12%nat s2
      (a64_logic_shift true a64_op_orr false 17 17 16
        a64_shift_lsl 16%N)
      Hk12 eq_refl a64_decode_h_stw_orr_lsl
      Hpc12 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc12.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_stw_rev16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_stw_orr_x.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_stw_orr_lsl.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hreg2_s1 : a64_reg s1 2 = low).
  { unfold s1, low. rewrite a64_exec_h_stw_rev16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hlowhead. reflexivity. }
  assert (Hreg17_s1 : a64_reg s1 17 = a64_reg s 17).
  { unfold s1. rewrite a64_exec_h_stw_rev16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg17_s2 : a64_reg s2 17 = joined).
  { unfold s2, joined. rewrite a64_exec_h_stw_orr_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg17_s1, Hreg2_s1, Hhigh. reflexivity. }
  assert (Hreg16_s1 : a64_reg s1 16 = a64_reg s 16).
  { unfold s1. rewrite a64_exec_h_stw_rev16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg16_s2 : a64_reg s2 16 = a64_reg s 16).
  { unfold s2. rewrite a64_exec_h_stw_orr_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg16_s1. }
  assert (Hreg16_s3 : a64_reg s3 16 = a64_reg s 16).
  { unfold s3. rewrite a64_exec_h_stw_orr_lsl.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg16_s2. }
  assert (Hreg13_s1 : a64_reg s1 13 = a64_reg s 13).
  { unfold s1. rewrite a64_exec_h_stw_rev16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg13_s2 : a64_reg s2 13 = a64_reg s 13).
  { unfold s2. rewrite a64_exec_h_stw_orr_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s1. }
  assert (Hreg13_s3 : a64_reg s3 13 = a64_reg s 13).
  { unfold s3. rewrite a64_exec_h_stw_orr_lsl.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s2. }
  assert (Hreg13_s3nat : a64_reg s3 13 = N.of_nat addr_nat).
  { rewrite Hreg13_s3. exact Haddr. }
  assert (Hreg17_s3 : a64_reg s3 17 =
    a64_logic_shift_val true a64_op_orr false
      joined (a64_h_stw_payload L d) a64_shift_lsl 16%N).
  { unfold s3. rewrite a64_exec_h_stw_orr_lsl.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg17_s2, Hreg16_s2.
    rewrite Hpayload. reflexivity. }
  assert (Hvalword : N.land (a64_reg s3 17) a64_mask64 = wordval).
  { rewrite Hreg17_s3. unfold wordval. reflexivity. }
  assert (Hbase19_s3 : a64_reg s3 19 = a64_guest_mem_base).
  { assert (Htmp := Hstate3).
    destruct Htmp as (H19 & _). exact H19. }
  assert (Hstate_str : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L addr_nat wordval)
    (a64_exec (a64_str_x_idx 17 19 13) s3)).
  { apply (a64_guest_state_ok_str_x_idx_setN
      bound tn L s3 17 13 addr_nat wordval
      Hb Hwf Himg Hstate3 Hreg13_s3nat ltac:(lia) ltac:(lia) Hvalword). }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_stw_program rest
      13%nat s3 (a64_str_x_idx 17 19 13)
      Hk13 eq_refl a64_decode_h_stw_str
      Hpc13 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc13.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L addr_nat wordval) s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s4) (N.of_nat 56%nat) =
    a64_fetch32 (a64_mem s3) (N.of_nat 56%nat)).
  { unfold s4.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_x_idx 17 19 13) s3))
      (N.of_nat 56%nat) =
      a64_fetch32 (a64_mem s3) (N.of_nat 56%nat)).
    apply (a64_guest_str_x_idx_fetch32_of_nat s3 17 13 addr_nat 56).
    - lia.
    - eapply Nat.lt_le_trans; [exact Haddr_bound | exact Hb].
    - exact Hbase19_s3.
    - exact Hreg13_s3nat.
    - lia. }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s4) (N.of_nat (4 * 14)%nat) =
    a64_fetch32 (a64_mem s3) (N.of_nat (4 * 14)%nat)).
  { change (a64_fetch32 (a64_mem s4) (N.of_nat 56%nat) =
            a64_fetch32 (a64_mem s3) (N.of_nat 56%nat)).
    exact Hfetch32eq. }
  assert (Hfetch15 : a64_fetch_instr s4 = Some (a64_b 8%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s4) (N.of_nat (4 * 14)%nat)) =
      Some (a64_b 8%N)).
    rewrite Hfetch32eq', Hmem3.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk14.
    change (a64_decode_word
      (N.land (a64_word (a64_b 8%N)) a64_mask32) =
      Some (a64_b 8%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_stw_branch. }
  assert (Hstep5 : a64_step s4 = s5).
  { rewrite (a64_step_of_fetch s4 (a64_b 8%N) Hhalt4 Hfetch15).
    cbn [a64_is_control a64_exec].
    rewrite Hpc14.
    assert (Hpc14f : N.of_nat (4 * 14)%nat = 56%N) by reflexivity.
    rewrite Hpc14f, a64_rel_target_h_stw_loop.
    unfold s5. reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn
    (a64_guest_lp_set_mem tn L addr_nat wordval) s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  rewrite Hrun5.
  split.
  { unfold s5. reflexivity. }
  split.
  { rewrite Hword_eq. exact Hstate5. }
  split.
  { unfold s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s5, s4, s3, s2, s1. reflexivity. }
Qed.
Lemma a64_run_h_stw_program :
  forall bound tn L s rest a b d,
    (bound <= 4366)%nat ->
    (bound <= image_len_of tn)%nat ->
    MemP_wfN tn (lp_mem L) ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_stw_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 12 = N.of_nat b ->
    a64_reg s 9 = N.of_nat d ->
    (a < 16)%nat ->
    (b < 16)%nat ->
    (d < 16)%nat ->
    (N.to_nat (a64_h_stw_addr s L a) < bound)%nat ->
    a64_pc (a64_run 29%nat s) = 88%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_mem tn L
        (N.to_nat (a64_h_stw_addr s L a))
        (a64_h_stw_word L d b))
      (a64_run 29%nat s) /\
    a64_halted (a64_run 29%nat s) = false /\
    a64_out (a64_run 29%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a b d Hb Himg Hwf Hstate Hpc Hmem Hhalt
    Hidx10 Hidx12 Hidx9 Ha Hb16 Hd Hbound.
  set (addr := a64_h_stw_addr s L a).
  set (addr_nat := N.to_nat addr).
  assert (Haddr_bound : (addr_nat < bound)%nat).
  { unfold addr_nat, addr. exact Hbound. }
  pose proof (a64_run_h_stw_to_call1 bound tn L s rest a b d
    Hstate Hpc Hmem Hhalt Hidx10 Hidx12 Hidx9 Ha Hb16 Hd) as Hpre.
  destruct Hpre as (HpcA & HstateA & HhaltA & HmemA & HoutA &
    Hreg30A & Hreg13A & Hreg14A & Hreg16A & Hreg2A).
  set (sA := a64_run 7%nat s) in *.
  pose proof (a64_run_h_stw_mkhead rest sA HpcA HmemA HhaltA) as Hmk1.
  destruct Hmk1 as (HpcBret & Hreg2Braw & Hreg13B & Hreg14B &
    Hreg16B & Hreg17B & Hreg19B & Hreg20B & Hreg21B & Hreg22B &
    Hreg30B & HhaltB & HmemB & HoutB).
  set (sB := a64_run 7%nat sA) in *.
  assert (HpcB : a64_pc sB = 28%N).
  { rewrite HpcBret, Hreg30A. reflexivity. }
  assert (HstateB : A64GuestStateOk bound tn L sB).
  { apply (a64_guest_state_ok_of_same_layout bound tn L sA sB HstateA);
      [exact Hreg19B | exact Hreg20B | exact Hreg21B |
       exact Hreg22B | exact HmemB]. }
  assert (HmemBprog :
    a64_mem sB = a64_program_mem a64_h_stw_program rest).
  { exact (eq_trans HmemB HmemA). }
  assert (HqheadB :
    a64_reg sB 2 =
    a64_mkhead_head (a64_h_stw_hi2 L b)).
  { rewrite Hreg2Braw, Hreg2A. reflexivity. }
  assert (Hcls4B : a64_reg sB 14 = a64_h_stw_class4 L b).
  { rewrite Hreg14B, Hreg14A. reflexivity. }
  pose proof (a64_run_h_stw_after_call1 bound tn L sB rest b
    HstateB HpcB HmemBprog HhaltB HqheadB Hcls4B) as Hmid.
  destruct Hmid as (HpcC & HstateC & HhaltC & HmemC & HoutC &
    Hreg30C & Hreg2C & Hreg17C & Hreg13Crel & Hreg14Crel &
    Hreg16Crel).
  set (sC := a64_run 3%nat sB) in *.
  pose proof (a64_run_h_stw_mkhead rest sC HpcC HmemC HhaltC) as Hmk2.
  destruct Hmk2 as (HpcDret & Hreg2Draw & Hreg13D & Hreg14D &
    Hreg16D & Hreg17D & Hreg19D & Hreg20D & Hreg21D & Hreg22D &
    Hreg30D & HhaltD & HmemD & HoutD).
  set (sD := a64_run 7%nat sC) in *.
  assert (HpcD : a64_pc sD = 40%N).
  { rewrite HpcDret, Hreg30C. reflexivity. }
  assert (HstateD : A64GuestStateOk bound tn L sD).
  { apply (a64_guest_state_ok_of_same_layout bound tn L sC sD HstateC);
      [exact Hreg19D | exact Hreg20D | exact Hreg21D |
       exact Hreg22D | exact HmemD]. }
  assert (HmemDprog :
    a64_mem sD = a64_program_mem a64_h_stw_program rest).
  { exact (eq_trans HmemD HmemC). }
  assert (HlowheadD :
    a64_reg sD 2 =
    a64_mkhead_head (a64_h_stw_lo2 L b)).
  { rewrite Hreg2Draw, Hreg2C. reflexivity. }
  assert (Hreg13Dnat : a64_reg sD 13 = N.of_nat addr_nat).
  { rewrite Hreg13D, Hreg13Crel, Hreg13B, Hreg13A.
    unfold addr_nat, addr. rewrite N2Nat.id. reflexivity. }
  assert (HpayloadD :
    a64_reg sD 16 = a64_h_stw_payload L d).
  { rewrite Hreg16D, Hreg16Crel, Hreg16B, Hreg16A. reflexivity. }
  assert (HhighD :
    a64_reg sD 17 =
    a64_shift_val true a64_shift_lsl
      (a64_mkhead_head (a64_h_stw_hi2 L b)) 48%N).
  { rewrite Hreg17D, Hreg17C. reflexivity. }
  pose proof (a64_run_h_stw_tail bound tn L sD rest b d addr_nat
    Hb Himg Hwf HstateD HpcD HmemDprog HhaltD HlowheadD
    Hreg13Dnat HpayloadD HhighD Haddr_bound) as Htail.
  destruct Htail as (HpcE & HstateE & HhaltE & HoutE).
  assert (Hrun29 : a64_run 29%nat s = a64_run 5%nat sD).
  { unfold sD, sC, sB, sA.
    replace (29%nat) with (7 + 7 + 3 + 7 + 5)%nat by lia.
    repeat rewrite a64_run_add.
    reflexivity. }
  rewrite Hrun29.
  split.
  { exact HpcE. }
  split.
  { unfold addr_nat, addr in *. exact HstateE. }
  split.
  { exact HhaltE. }
  { rewrite HoutE, HoutD, HoutC. exact (eq_trans HoutB HoutA). }
Qed.

Definition a64_h_ldn_code : list A64Instr :=
  [a64_ldr_w_idx 13 21 10;
   a64_add_reg false false 13 13 11;
   a64_logic_reg false a64_op_and 13 13 23;
   a64_ldr_x_idx 1 19 13;
   a64_shift_imm true a64_shift_lsr 2 1 48%N;
   a64_bl 16%N;
   a64_mov_w_reg 16 2;
   a64_ubfx false 2 1 0%N 16%N;
   a64_rev16 false 2 2;
   a64_bl 12%N;
   a64_subs_w_imm 31 16 3%N;
   a64_b_cond 8%N 7%N;
   a64_subs_w_imm 31 2 3%N;
   a64_b_cond 8%N 5%N;
   a64_shift_imm false a64_shift_lsl 16 16 2%N;
   a64_logic_reg false a64_op_orr 2 2 16;
   a64_str_w_idx 2 21 9;
   a64_b 16%N;
   a64_logic_shift false a64_op_orr true 2 31 31 a64_shift_lsl 0%N;
   a64_str_w_idx 2 21 9;
   a64_b 13%N].

Definition a64_h_ldn_program : list A64Instr :=
  a64_h_ldn_code ++ a64_cls_program.

Lemma a64_rel_target19_h_ldn_cls_bad :
  a64_rel_target19 (N.of_nat (4 * (21 + 7))%nat) 3%N = 124%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_run_h_ldn_cls :
  forall s rest,
    a64_pc s = 84%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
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
    a64_out (a64_run 10%nat s) = a64_out s /\
    a64_reg (a64_run 10%nat s) 1 = a64_reg s 1 /\
    a64_reg (a64_run 10%nat s) 9 = a64_reg s 9 /\
    a64_reg (a64_run 10%nat s) 10 = a64_reg s 10 /\
    a64_reg (a64_run 10%nat s) 11 = a64_reg s 11 /\
    a64_reg (a64_run 10%nat s) 12 = a64_reg s 12 /\
    a64_reg (a64_run 10%nat s) 13 = a64_reg s 13 /\
    a64_reg (a64_run 10%nat s) 16 = a64_reg s 16 /\
    a64_reg (a64_run 10%nat s) 19 = a64_reg s 19 /\
    a64_reg (a64_run 10%nat s) 20 = a64_reg s 20 /\
    a64_reg (a64_run 10%nat s) 21 = a64_reg s 21 /\
    a64_reg (a64_run 10%nat s) 22 = a64_reg s 22.
Proof.
  intros s rest Hpc Hmem Hhalt.
  set (s1 := a64_set_pc
    (a64_set_reg s 4 (a64_cls_q (a64_reg s 2))) 88%N).
  set (s2 := a64_set_pc
    (a64_set_reg s1 5 (a64_cls_hi (a64_reg s 2))) 92%N).
  set (s3 := a64_set_pc (a64_set_reg s2 6 0x7FF1%N) 96%N).
  set (s4 := a64_set_pc (a64_set_reg s3 7 7%N) 100%N).
  set (s5 := a64_set_pc
    (a64_set_reg s4 6 (a64_cls_part (a64_reg s 2))) 104%N).
  set (s6 := a64_set_pc
    (a64_set_reg s5 6 (a64_cls_expected (a64_reg s 2))) 108%N).
  set (s7 := a64_set_pc
    (a64_set_nzcv s6
      (a64_cls_zf (a64_reg s 2)) (a64_cls_cf (a64_reg s 2))
      (a64_cls_nf (a64_reg s 2)) (a64_cls_vf (a64_reg s 2)))
    112%N).
  set (s8s := a64_set_pc s7 116%N).
  set (s9s := a64_set_pc
    (a64_set_reg s8s 2 (a64_cls_success (a64_reg s 2))) 120%N).
  set (s10s := a64_set_pc s9s (a64_reg s 30)).
  set (s8b := a64_set_pc s7 124%N).
  set (s9b := a64_set_pc (a64_set_reg s8b 2 0xFFFFFFFF%N) 128%N).
  set (s10b := a64_set_pc s9b (a64_reg s 30)).
  assert (Hk21 : (21 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk22 : (22 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk23 : (23 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk24 : (24 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk25 : (25 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk26 : (26 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk27 : (27 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk28 : (28 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk29 : (29 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk30 : (30 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk31 : (31 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk32 : (32 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * (21 + 0))%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * (21 + 1))%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * (21 + 2))%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * (21 + 3))%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * (21 + 4))%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * (21 + 5))%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * (21 + 6))%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * (21 + 7))%nat) by reflexivity.
  assert (Hpc8s : a64_pc s8s = N.of_nat (4 * (21 + 8))%nat) by reflexivity.
  assert (Hpc9s : a64_pc s9s = N.of_nat (4 * (21 + 9))%nat) by reflexivity.
  assert (Hpc8b : a64_pc s8b = N.of_nat (4 * (21 + 10))%nat) by reflexivity.
  assert (Hpc9b : a64_pc s9b = N.of_nat (4 * (21 + 11))%nat) by reflexivity.
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ldn_program rest).
  { unfold s1. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_ldn_program rest).
  { unfold s2. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_ldn_program rest).
  { unfold s3. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_ldn_program rest).
  { unfold s4. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_ldn_program rest).
  { unfold s5. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_ldn_program rest).
  { unfold s6. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_h_ldn_program rest).
  { unfold s7. exact Hmem6. }
  assert (Hmem8s : a64_mem s8s = a64_program_mem a64_h_ldn_program rest).
  { unfold s8s. exact Hmem7. }
  assert (Hmem9s : a64_mem s9s = a64_program_mem a64_h_ldn_program rest).
  { unfold s9s. exact Hmem8s. }
  assert (Hmem8b : a64_mem s8b = a64_program_mem a64_h_ldn_program rest).
  { unfold s8b. exact Hmem7. }
  assert (Hmem9b : a64_mem s9b = a64_program_mem a64_h_ldn_program rest).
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
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      21%nat s (a64_ubfx false 4 2 3%N 1%N)
      Hk21 eq_refl a64_decode_cls_ubfx
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1, a64_cls_q.
    unfold a64_exec.
    rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      22%nat s1 (a64_shift_imm false a64_shift_lsr 5 2 15%N)
      Hk22 eq_refl a64_decode_cls_lsr
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2, a64_cls_hi.
    unfold a64_exec.
    rewrite Hreg2_s1, Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      23%nat s2 (a64_movz_w 6 0x7FF1%N 0)
      Hk23 eq_refl a64_decode_mkhead_movz_7ff1
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3.
    unfold a64_exec.
    rewrite a64_shift_imm16_7ff1_hw0, Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      24%nat s3 (a64_movz_w 7 7%N 0)
      Hk24 eq_refl a64_decode_mkhead_movz_7
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4.
    unfold a64_exec.
    rewrite a64_shift_imm16_7_hw0, Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      25%nat s4 (a64_madd false 6 4 7 6)
      Hk25 eq_refl a64_decode_mkhead_madd
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5, a64_cls_part, a64_cls_q.
    unfold a64_exec.
    rewrite Hreg4_s4, Hreg7_s4, Hreg6_s4, Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      26%nat s5 (a64_add_shift false false 6 6 5 a64_shift_lsl 15%N)
      Hk26 eq_refl a64_decode_cls_add_shift_expected
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6, a64_cls_expected.
    unfold a64_exec.
    rewrite Hreg6_s5, Hreg5_s5, Hpc5.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      27%nat s6 (a64_adds_reg false true 31 6 2)
      Hk27 eq_refl a64_decode_cls_cmp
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
    { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
        28%nat s7 (a64_b_cond 1%N 3%N)
        Hk28 eq_refl a64_decode_cls_bne
        Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
      rewrite Hraw. unfold s8s, a64_exec.
      rewrite Hcond7, Hpc7.
      cbn [N.add Nat.mul N.of_nat].
      reflexivity. }
    assert (Hstep9 : a64_step s8s = s9s).
    { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
        29%nat s8s (a64_add_shift false false 2 5 4 a64_shift_lsl 1%N)
        Hk29 eq_refl a64_decode_cls_add_shift_success
        Hpc8s Hmem8s Hhalt8s eq_refl) as Hraw.
      rewrite Hraw. unfold s9s, a64_cls_success.
      unfold a64_exec.
      rewrite Hreg5_s8s, Hreg4_s8s, Hpc8s.
      cbn [Nat.mul N.of_nat N.add].
      reflexivity. }
    assert (Hstep10 : a64_step s9s = s10s).
    { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
        30%nat s9s a64_ret
        Hk30 eq_refl a64_decode_encode_ret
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
    { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
        28%nat s7 (a64_b_cond 1%N 3%N)
        Hk28 eq_refl a64_decode_cls_bne
        Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
      rewrite Hraw. unfold s8b, a64_exec.
      rewrite Hcond7, Hpc7, a64_rel_target19_h_ldn_cls_bad.
      cbn [N.add Nat.mul N.of_nat].
      reflexivity. }
    assert (Hstep9 : a64_step s8b = s9b).
    { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
        31%nat s8b
        (a64_logic_shift false a64_op_orr true 2 31 31
          a64_shift_lsl 0%N)
        Hk31 eq_refl a64_decode_cls_mvn_wzr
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
        a64_set_pc (a64_set_reg s8b 2 0xFFFFFFFF%N) 128%N).
      rewrite a64_logic_shift_mvn_wzr_val, Hpc8b.
      cbn [N.add Nat.mul N.of_nat].
      reflexivity. }
    assert (Hstep10 : a64_step s9b = s10b).
    { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
        32%nat s9b a64_ret
        Hk32 eq_refl a64_decode_encode_ret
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

Definition a64_h_ldn_cell (tn : nat) (L : LPState) (a : nat) : N :=
  N.land (mem_getN tn (lp_mem L) a) a64_mask64.

Definition a64_h_ldn_hi_word (cell : N) : N :=
  a64_shift_val true a64_shift_lsr cell 48%N.

Definition a64_h_ldn_lo_word (cell : N) : N :=
  a64_rev16_w_val (a64_ubfx_val false cell 0%N 16%N).

Definition a64_h_ldn_hi_result (cell : N) : N :=
  if a64_cls_zf (a64_h_ldn_hi_word cell)
  then a64_cls_success (a64_h_ldn_hi_word cell)
  else 0xFFFFFFFF%N.

Definition a64_h_ldn_lo_result (cell : N) : N :=
  if a64_cls_zf (a64_h_ldn_lo_word cell)
  then a64_cls_success (a64_h_ldn_lo_word cell)
  else 0xFFFFFFFF%N.

Definition a64_h_ldn_success_word (cell : N) : N :=
  let h := N.land (a64_h_ldn_hi_result cell) a64_mask32 in
  let l := N.land (a64_h_ldn_lo_result cell) a64_mask32 in
  let hl := a64_shift_val false a64_shift_lsl h 2%N in
  N.land
    (a64_logic_eval a64_op_orr l (N.land hl a64_mask32))
    a64_mask32.

Lemma a64_decode_h_ldn_lsr48 :
  a64_decode_word
    (a64_word (a64_shift_imm true a64_shift_lsr 2 1 48%N)) =
  Some (a64_shift_imm true a64_shift_lsr 2 1 48%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_bl16 :
  a64_decode_word (a64_word (a64_bl 16%N)) =
  Some (a64_bl 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_mov16 :
  a64_decode_word (a64_word (a64_mov_w_reg 16 2)) =
  Some (a64_mov_w_reg 16 2).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_ubfx16 :
  a64_decode_word (a64_word (a64_ubfx false 2 1 0%N 16%N)) =
  Some (a64_ubfx false 2 1 0%N 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_bl12 :
  a64_decode_word (a64_word (a64_bl 12%N)) =
  Some (a64_bl 12%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_ldn_bl16 :
  a64_rel_target 20%N 16%N = 84%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_ldn_bl12 :
  a64_rel_target 36%N 12%N = 84%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_ldn_lsr48 :
  forall s,
    a64_exec (a64_shift_imm true a64_shift_lsr 2 1 48%N) s =
    a64_set_reg s 2
      (a64_shift_val true a64_shift_lsr (a64_reg s 1) 48%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldn_bl16 :
  forall s,
    a64_exec (a64_bl 16%N) s =
    a64_set_pc
      (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
      (a64_rel_target (a64_pc s) 16%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldn_mov16 :
  forall s,
    a64_exec (a64_mov_w_reg 16 2) s =
    a64_set_reg s 16 (N.land (a64_reg s 2) a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldn_ubfx16 :
  forall s,
    a64_exec (a64_ubfx false 2 1 0%N 16%N) s =
    a64_set_reg s 2
      (a64_ubfx_val false (a64_reg s 1) 0%N 16%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldn_bl12 :
  forall s,
    a64_exec (a64_bl 12%N) s =
    a64_set_pc
      (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
      (a64_rel_target (a64_pc s) 12%N).
Proof. intros. reflexivity. Qed.

Lemma a64_run_h_ldn_to_call1 :
  forall bound tn L s rest a d,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat d ->
    (a < 16)%nat ->
    (d < 16)%nat ->
    (N.to_nat (a64_h_ld_index s L a) < bound)%nat ->
    a64_pc (a64_run 6%nat s) = 84%N /\
    A64GuestStateOk bound tn L (a64_run 6%nat s) /\
    a64_halted (a64_run 6%nat s) = false /\
    a64_mem (a64_run 6%nat s) =
      a64_program_mem a64_h_ldn_program rest /\
    a64_out (a64_run 6%nat s) = a64_out s /\
    a64_reg (a64_run 6%nat s) 30 = 24%N /\
    a64_reg (a64_run 6%nat s) 13 =
      N.of_nat (N.to_nat (a64_h_ld_index s L a)) /\
    a64_reg (a64_run 6%nat s) 1 =
      a64_h_ldn_cell tn L (N.to_nat (a64_h_ld_index s L a)) /\
    a64_reg (a64_run 6%nat s) 2 =
      a64_h_ldn_hi_word
        (a64_h_ldn_cell tn L (N.to_nat (a64_h_ld_index s L a))) /\
    a64_reg (a64_run 6%nat s) 9 = N.of_nat d.
Proof.
  intros bound tn L s rest a d Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hd Hbound.
  set (idx := a64_h_ld_index s L a).
  set (idx_nat := N.to_nat idx).
  set (cell := a64_h_ldn_cell tn L idx_nat).
  set (hi := a64_h_ldn_hi_word cell).
  assert (Hidx_bound : (idx_nat < bound)%nat) by exact Hbound.
  set (s1 := a64_set_pc (a64_exec (a64_ldr_w_idx 13 21 10) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_add_reg false false 13 13 11) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_and 13 13 23) s2) 12%N).
  set (s4 := a64_set_pc (a64_exec (a64_ldr_x_idx 1 19 13) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_shift_imm true a64_shift_lsr 2 1 48%N) s4) 20%N).
  set (s6 := a64_set_pc (a64_set_reg s5 30 24%N) 84%N).
  assert (Hk0 : (0 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_ld_add. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_ld_and. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_h_ld_ldrx. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_ldn_lsr48. exact Hhalt4. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ldn_program rest).
  { unfold s1. rewrite a64_exec_h_shift_ldr. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_ldn_program rest).
  { unfold s2. rewrite a64_exec_h_ld_add. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_ldn_program rest).
  { unfold s3. rewrite a64_exec_h_ld_and. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_ldn_program rest).
  { unfold s4. rewrite a64_exec_h_ld_ldrx. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_ldn_program rest).
  { unfold s5. rewrite a64_exec_h_ldn_lsr48. exact Hmem4. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      0%nat s (a64_ldr_w_idx 13 21 10)
      Hk0 eq_refl a64_decode_h_shift_ldr
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      1%nat s1 (a64_add_reg false false 13 13 11)
      Hk1 eq_refl a64_decode_h_ld_add
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      2%nat s2 (a64_logic_reg false a64_op_and 13 13 23)
      Hk2 eq_refl a64_decode_h_ld_and
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      3%nat s3 (a64_ldr_x_idx 1 19 13)
      Hk3 eq_refl a64_decode_h_ld_ldrx
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      4%nat s4 (a64_shift_imm true a64_shift_lsr 2 1 48%N)
      Hk4 eq_refl a64_decode_h_ldn_lsr48
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_ld_add.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_ld_and.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_h_ld_ldrx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_ldn_lsr48.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hreg13_s1 : a64_reg s1 13 =
    N.land (nth a (lp_reg L) 0%N) a64_mask32).
  { unfold s1.
    exact (a64_guest_state_ok_ldr_w_guest_reg_ri
      bound tn L s 13 10 a Hstate Hidx10 Ha). }
  assert (Hreg11_s1 : a64_reg s1 11 = a64_reg s 11).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg23_s1 : a64_reg s1 23 = a64_reg s 23).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg13_s2 : a64_reg s2 13 =
    a64_add_or_sub_reg false false
      (N.land (N.land (nth a (lp_reg L) 0%N) a64_mask32) a64_mask32)
      (N.land (a64_reg s 11) a64_mask32)).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s1, Hreg11_s1. reflexivity. }
  assert (Hreg23_s2 : a64_reg s2 23 = a64_reg s 23).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg23_s1. }
  assert (Hreg13_s3 : a64_reg s3 13 = idx).
  { unfold s3. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s2, Hreg23_s2.
    unfold idx, a64_h_ld_index. cbn zeta.
    reflexivity. }
  assert (Hidx13_s3 : a64_reg s3 13 = N.of_nat idx_nat).
  { unfold idx_nat. rewrite N2Nat.id. exact Hreg13_s3. }
  assert (Hreg1_s4 : a64_reg s4 1 = cell).
  { unfold s4, cell, a64_h_ldn_cell, idx_nat.
    exact (a64_guest_state_ok_ldr_x_cell bound tn L s3 1 13
      (N.to_nat idx) Hstate3 Hidx13_s3 Hidx_bound). }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
      5%nat s5 (a64_bl 16%N)
      Hk5 eq_refl a64_decode_h_ldn_bl16
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. rewrite a64_exec_h_ldn_bl16, Hpc5.
    assert (Hpc5f : N.of_nat (4 * 5)%nat = 20%N) by reflexivity.
    rewrite Hpc5f, a64_rel_target_h_ldn_bl16.
    cbn [N.add]. unfold s6. reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. exact Hhalt5. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_ldn_program rest).
  { unfold s6. exact Hmem5. }
  assert (Hreg1_s5 : a64_reg s5 1 = cell).
  { unfold s5. rewrite a64_exec_h_ldn_lsr48.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg1_s4. }
  assert (Hreg2_s5 : a64_reg s5 2 = hi).
  { unfold s5, hi, a64_h_ldn_hi_word. rewrite a64_exec_h_ldn_lsr48.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s4. reflexivity. }
  assert (Hreg13_s4 : a64_reg s4 13 = idx).
  { unfold s4. rewrite a64_exec_h_ld_ldrx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s3. }
  assert (Hreg13_s5 : a64_reg s5 13 = idx).
  { unfold s5. rewrite a64_exec_h_ldn_lsr48.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg13_s4. reflexivity. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat d).
  { unfold s1. rewrite a64_exec_h_shift_ldr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat d).
  { unfold s2. rewrite a64_exec_h_ld_add.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat d).
  { unfold s3. rewrite a64_exec_h_ld_and.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s2. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat d).
  { unfold s4. rewrite a64_exec_h_ld_ldrx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat d).
  { unfold s5. rewrite a64_exec_h_ldn_lsr48.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s4. }
  assert (Hreg13_s6 : a64_reg s6 13 = idx).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s5. }
  assert (Hreg1_s6 : a64_reg s6 1 = cell).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s5. }
  assert (Hreg2_s6 : a64_reg s6 2 = hi).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s5. }
  assert (Hreg9_s6 : a64_reg s6 9 = N.of_nat d).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s5. }
  assert (Hreg30_s6 : a64_reg s6 30 = 24%N).
  { unfold s6. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg13_s6nat : a64_reg s6 13 = N.of_nat idx_nat).
  { unfold idx_nat. rewrite N2Nat.id. exact Hreg13_s6. }
  assert (Hrun6 : a64_run 6%nat s = s6).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))) = s6).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6.
    reflexivity. }
  unfold idx, idx_nat, cell, hi in *.
  rewrite Hrun6.
  split.
  { unfold s6. reflexivity. }
  split.
  { exact Hstate6. }
  split.
  { exact Hhalt6. }
  split.
  { exact Hmem6. }
  split.
  { unfold s6, s5, s4, s3, s2, s1. reflexivity. }
  split.
  { exact Hreg30_s6. }
  split.
  { exact Hreg13_s6nat. }
  split.
  { exact Hreg1_s6. }
  split.
  { exact Hreg2_s6. }
  { exact Hreg9_s6. }
Qed.

Lemma a64_run_h_ldn_after_call1 :
  forall bound tn L s rest hi cell,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 24%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 2 = hi ->
    a64_reg s 1 = cell ->
    a64_pc (a64_run 4%nat s) = 84%N /\
    A64GuestStateOk bound tn L (a64_run 4%nat s) /\
    a64_halted (a64_run 4%nat s) = false /\
    a64_mem (a64_run 4%nat s) =
      a64_program_mem a64_h_ldn_program rest /\
    a64_out (a64_run 4%nat s) = a64_out s /\
    a64_reg (a64_run 4%nat s) 30 = 40%N /\
    a64_reg (a64_run 4%nat s) 16 = N.land hi a64_mask32 /\
    a64_reg (a64_run 4%nat s) 2 = a64_h_ldn_lo_word cell /\
    a64_reg (a64_run 4%nat s) 1 = cell /\
    a64_reg (a64_run 4%nat s) 9 = a64_reg s 9 /\
    a64_reg (a64_run 4%nat s) 13 = a64_reg s 13.
Proof.
  intros bound tn L s rest hi cell Hstate Hpc Hmem Hhalt Hhi Hcell.
  set (s1 := a64_set_pc
    (a64_exec (a64_mov_w_reg 16 2) s) 28%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ubfx false 2 1 0%N 16%N) s1) 32%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_rev16 false 2 2) s2) 36%N).
  set (s4 := a64_set_pc (a64_set_reg s3 30 40%N) 84%N).
  assert (Hk6 : (6 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hpc6 : a64_pc s = N.of_nat (4 * 6)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc7 : a64_pc s1 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s2 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc9 : a64_pc s3 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_ldn_mov16. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_ldn_ubfx16. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_stw_rev16. exact Hhalt2. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ldn_program rest).
  { unfold s1. rewrite a64_exec_h_ldn_mov16. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_ldn_program rest).
  { unfold s2. rewrite a64_exec_h_ldn_ubfx16. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_ldn_program rest).
  { unfold s3. rewrite a64_exec_h_stw_rev16. exact Hmem2. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      6%nat s (a64_mov_w_reg 16 2)
      Hk6 eq_refl a64_decode_h_ldn_mov16
      Hpc6 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      7%nat s1 (a64_ubfx false 2 1 0%N 16%N)
      Hk7 eq_refl a64_decode_h_ldn_ubfx16
      Hpc7 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc7.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      8%nat s2 (a64_rev16 false 2 2)
      Hk8 eq_refl a64_decode_h_stw_rev16
      Hpc8 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc8.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_ldn_mov16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_ldn_ubfx16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_stw_rev16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hreg16_s1 : a64_reg s1 16 = N.land hi a64_mask32).
  { unfold s1. rewrite a64_exec_h_ldn_mov16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hhi. reflexivity. }
  assert (Hreg1_s1 : a64_reg s1 1 = cell).
  { unfold s1. rewrite a64_exec_h_ldn_mov16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hcell. }
  assert (Hreg2_s2 : a64_reg s2 2 =
    a64_ubfx_val false cell 0%N 16%N).
  { unfold s2. rewrite a64_exec_h_ldn_ubfx16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg1_s1. reflexivity. }
  assert (Hreg2_s3 : a64_reg s3 2 = a64_h_ldn_lo_word cell).
  { unfold s3, a64_h_ldn_lo_word. rewrite a64_exec_h_stw_rev16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s2. reflexivity. }
  assert (Hreg16_s2 : a64_reg s2 16 = N.land hi a64_mask32).
  { unfold s2. rewrite a64_exec_h_ldn_ubfx16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg16_s1. }
  assert (Hreg16_s3 : a64_reg s3 16 = N.land hi a64_mask32).
  { unfold s3. rewrite a64_exec_h_stw_rev16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg16_s2. }
  assert (Hreg1_s2 : a64_reg s2 1 = cell).
  { unfold s2. rewrite a64_exec_h_ldn_ubfx16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg1_s1. }
  assert (Hreg1_s3 : a64_reg s3 1 = cell).
  { unfold s3. rewrite a64_exec_h_stw_rev16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg1_s2. }
  assert (Hreg9_s1 : a64_reg s1 9 = a64_reg s 9).
  { unfold s1. rewrite a64_exec_h_ldn_mov16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg9_s2 : a64_reg s2 9 = a64_reg s 9).
  { unfold s2. rewrite a64_exec_h_ldn_ubfx16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = a64_reg s 9).
  { unfold s3. rewrite a64_exec_h_stw_rev16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s2. }
  assert (Hreg13_s1 : a64_reg s1 13 = a64_reg s 13).
  { unfold s1. rewrite a64_exec_h_ldn_mov16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg13_s2 : a64_reg s2 13 = a64_reg s 13).
  { unfold s2. rewrite a64_exec_h_ldn_ubfx16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s1. }
  assert (Hreg13_s3 : a64_reg s3 13 = a64_reg s 13).
  { unfold s3. rewrite a64_exec_h_stw_rev16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg13_s2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
      9%nat s3 (a64_bl 12%N)
      Hk9 eq_refl a64_decode_h_ldn_bl12
      Hpc9 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. rewrite a64_exec_h_ldn_bl12, Hpc9.
    assert (Hpc9f : N.of_nat (4 * 9)%nat = 36%N) by reflexivity.
    rewrite Hpc9f, a64_rel_target_h_ldn_bl12.
    cbn [N.add]. unfold s4. reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hreg30_s4 : a64_reg s4 30 = 40%N).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg16_s4 : a64_reg s4 16 = N.land hi a64_mask32).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg16_s3. }
  assert (Hreg2_s4 : a64_reg s4 2 = a64_h_ldn_lo_word cell).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg2_s3. }
  assert (Hreg1_s4 : a64_reg s4 1 = cell).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg1_s3. }
  assert (Hreg9_s4 : a64_reg s4 9 = a64_reg s 9).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg9_s3. }
  assert (Hreg13_s4 : a64_reg s4 13 = a64_reg s 13).
  { unfold s4. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg13_s3. }
  assert (Hrun4 : a64_run 4%nat s = s4).
  { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4.
    reflexivity. }
  rewrite Hrun4.
  split.
  { unfold s4. reflexivity. }
  split.
  { exact Hstate4. }
  split.
  { unfold s4, s3, s2, s1. exact Hhalt. }
  split.
  { unfold s4. exact Hmem3. }
  split.
  { unfold s4, s3, s2, s1. reflexivity. }
  split.
  { exact Hreg30_s4. }
  split.
  { exact Hreg16_s4. }
  split.
  { exact Hreg2_s4. }
  split.
  { exact Hreg1_s4. }
  split.
  { exact Hreg9_s4. }
  { exact Hreg13_s4. }
Qed.

Lemma a64_decode_h_ldn_cmp16 :
  a64_decode_word (a64_word (a64_subs_w_imm 31 16 3%N)) =
  Some (a64_subs_w_imm 31 16 3%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_bhi7 :
  a64_decode_word (a64_word (a64_b_cond 8%N 7%N)) =
  Some (a64_b_cond 8%N 7%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_cmp2 :
  a64_decode_word (a64_word (a64_subs_w_imm 31 2 3%N)) =
  Some (a64_subs_w_imm 31 2 3%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_bhi5 :
  a64_decode_word (a64_word (a64_b_cond 8%N 5%N)) =
  Some (a64_b_cond 8%N 5%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_lsl16 :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsl 16 16 2%N)) =
  Some (a64_shift_imm false a64_shift_lsl 16 16 2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_orr :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_orr 2 2 16)) =
  Some (a64_logic_reg false a64_op_orr 2 2 16).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_b16 :
  a64_decode_word (a64_word (a64_b 16%N)) =
  Some (a64_b 16%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_ldn_b13 :
  a64_decode_word (a64_word (a64_b 13%N)) =
  Some (a64_b 13%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_ldn_hi_taken :
  a64_rel_target19 44%N 7%N = 72%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_h_ldn_lo_taken :
  a64_rel_target19 52%N 5%N = 72%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_ldn_loop_succ :
  a64_rel_target 68%N 16%N = 132%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_ldn_loop_bad :
  a64_rel_target 80%N 13%N = 132%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_ldn_cmp16 :
  forall s,
    a64_exec (a64_subs_w_imm 31 16 3%N) s =
    a64_set_nzcv s
      (N.eqb
        (a64_sub_w (N.land (a64_reg s 16) a64_mask32) 3%N) 0%N)
      (N.leb 3%N (N.land (a64_reg s 16) a64_mask32))
      (a64_sign_bit false
        (a64_sub_w (N.land (a64_reg s 16) a64_mask32) 3%N))
      (a64_overflow_sub false
        (N.land (a64_reg s 16) a64_mask32) 3%N
        (a64_sub_w (N.land (a64_reg s 16) a64_mask32) 3%N)).
Proof.
  intro s. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_ldn_cmp2 :
  forall s,
    a64_exec (a64_subs_w_imm 31 2 3%N) s =
    a64_set_nzcv s
      (N.eqb
        (a64_sub_w (N.land (a64_reg s 2) a64_mask32) 3%N) 0%N)
      (N.leb 3%N (N.land (a64_reg s 2) a64_mask32))
      (a64_sign_bit false
        (a64_sub_w (N.land (a64_reg s 2) a64_mask32) 3%N))
      (a64_overflow_sub false
        (N.land (a64_reg s 2) a64_mask32) 3%N
        (a64_sub_w (N.land (a64_reg s 2) a64_mask32) 3%N)).
Proof.
  intro s. unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  reflexivity.
Qed.

Lemma a64_exec_h_ldn_bhi7 :
  forall s,
    a64_exec (a64_b_cond 8%N 7%N) s =
    a64_set_pc s
      (if a64_cond_holds 8%N s
       then a64_rel_target19 (a64_pc s) 7%N
       else N.add (a64_pc s) 4%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldn_bhi5 :
  forall s,
    a64_exec (a64_b_cond 8%N 5%N) s =
    a64_set_pc s
      (if a64_cond_holds 8%N s
       then a64_rel_target19 (a64_pc s) 5%N
       else N.add (a64_pc s) 4%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldn_lsl16 :
  forall s,
    a64_exec (a64_shift_imm false a64_shift_lsl 16 16 2%N) s =
    a64_set_reg s 16
      (a64_shift_val false a64_shift_lsl (a64_reg s 16) 2%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_ldn_orr :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 2 2 16) s =
    a64_set_reg s 2
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 2) a64_mask32)
        (N.land (a64_reg s 16) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask].
  reflexivity.
Qed.

Lemma a64_exec_h_ldn_mvn :
  forall s,
    a64_exec
      (a64_logic_shift false a64_op_orr true 2 31 31
        a64_shift_lsl 0%N) s =
    a64_set_reg s 2 0xFFFFFFFF%N.
Proof.
  intros s.
  unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  change (a64_set_reg s 2
    (a64_logic_shift_val false a64_op_orr true 0%N 0%N
      a64_shift_lsl 0%N) = a64_set_reg s 2 0xFFFFFFFF%N).
  rewrite a64_logic_shift_mvn_wzr_val.
  reflexivity.
Qed.

Lemma a64_cond8_false_subs3 :
  forall s r,
    (a64_reg s r < 4)%N ->
    a64_cond_holds 8%N
      (a64_exec (a64_subs_w_imm 31 r 3%N) s) = false.
Proof.
  intros s r Hr.
  destruct (N_lt4_cases (a64_reg s r) Hr) as [H | [H | [H | H]]];
    unfold a64_cond_holds; cbn [N.to_nat];
    unfold a64_exec; cbn zeta; cbn [Nat.eqb];
    rewrite H; vm_compute; reflexivity.
Qed.

Lemma a64_cond8_true_subs3_ff :
  forall s r,
    a64_reg s r = 0xFFFFFFFF%N ->
    a64_cond_holds 8%N
      (a64_exec (a64_subs_w_imm 31 r 3%N) s) = true.
Proof.
  intros s r Hr.
  unfold a64_cond_holds; cbn [N.to_nat];
    unfold a64_exec; cbn zeta; cbn [Nat.eqb];
    rewrite Hr; vm_compute; reflexivity.
Qed.

Lemma a64_run_h_ldn_post_success :
  forall bound tn L s rest d cell,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 40%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat d ->
    (d < 16)%nat ->
    (a64_reg s 16 < 4)%N ->
    (a64_reg s 2 < 4)%N ->
    a64_reg s 16 =
      N.land (a64_h_ldn_hi_result cell) a64_mask32 ->
    a64_reg s 2 = a64_h_ldn_lo_result cell ->
    a64_pc (a64_run 8%nat s) = 132%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L d (a64_h_ldn_success_word cell))
      (a64_run 8%nat s) /\
    a64_halted (a64_run 8%nat s) = false /\
    a64_out (a64_run 8%nat s) = a64_out s.
Proof.
  intros bound tn L s rest d cell Hb Hstate Hpc Hmem Hhalt
    Hidx9 Hd H16lt H2lt H16eq H2eq.
  set (wordval := a64_h_ldn_success_word cell).
  set (s1 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 16 3%N) s) 44%N).
  set (s2 := a64_set_pc s1 48%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 2 3%N) s2) 52%N).
  set (s4 := a64_set_pc s3 56%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsl 16 16 2%N) s4)
    60%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 2 2 16) s5) 64%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_str_w_idx 2 21 9) s6) 68%N).
  set (s8 := a64_set_pc s7 132%N).
  assert (Hk10 : (10 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk12 : (12 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk13 : (13 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk14 : (14 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk15 : (15 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk16 : (16 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk17 : (17 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hpc10 : a64_pc s = N.of_nat (4 * 10)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc11 : a64_pc s1 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hpc12 : a64_pc s2 = N.of_nat (4 * 12)%nat) by reflexivity.
  assert (Hpc13 : a64_pc s3 = N.of_nat (4 * 13)%nat) by reflexivity.
  assert (Hpc14 : a64_pc s4 = N.of_nat (4 * 14)%nat) by reflexivity.
  assert (Hpc15 : a64_pc s5 = N.of_nat (4 * 15)%nat) by reflexivity.
  assert (Hpc16 : a64_pc s6 = N.of_nat (4 * 16)%nat) by reflexivity.
  assert (Hpc17 : a64_pc s7 = N.of_nat (4 * 17)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_ldn_cmp2. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_h_ldn_lsl16. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_h_ldn_orr. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_h_dispq_str. exact Hhalt6. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ldn_program rest).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_ldn_program rest).
  { unfold s2. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_ldn_program rest).
  { unfold s3. rewrite a64_exec_h_ldn_cmp2. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_ldn_program rest).
  { unfold s4. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_h_ldn_program rest).
  { unfold s5. rewrite a64_exec_h_ldn_lsl16. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_h_ldn_program rest).
  { unfold s6. rewrite a64_exec_h_ldn_orr. exact Hmem5. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      10%nat s (a64_subs_w_imm 31 16 3%N)
      Hk10 eq_refl a64_decode_h_ldn_cmp16
      Hpc10 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
      11%nat s1 (a64_b_cond 8%N 7%N)
      Hk11 eq_refl a64_decode_h_ldn_bhi7
      Hpc11 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_ldn_bhi7.
    assert (Hcond1 : a64_cond_holds 8%N s1 = false).
    { unfold s1.
      change (a64_cond_holds 8%N
        (a64_exec (a64_subs_w_imm 31 16 3%N) s) = false).
      apply a64_cond8_false_subs3. exact H16lt. }
    rewrite Hcond1.
    change (a64_set_pc s1 (N.add (a64_pc s1) 4%N) = s2).
    rewrite Hpc11.
    assert (Hpc11f : N.of_nat (4 * 11)%nat = 44%N) by reflexivity.
    rewrite Hpc11f. cbn [N.add]. unfold s2. reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate1. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      12%nat s2 (a64_subs_w_imm 31 2 3%N)
      Hk12 eq_refl a64_decode_h_ldn_cmp2
      Hpc12 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc12.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_ldn_cmp2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
      13%nat s3 (a64_b_cond 8%N 5%N)
      Hk13 eq_refl a64_decode_h_ldn_bhi5
      Hpc13 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_ldn_bhi5.
    assert (Hreg2_s2 : a64_reg s2 2 = a64_reg s 2).
    { unfold s2, s1.
      cbn [a64_reg a64_set_pc a64_set_nzcv]. reflexivity. }
    assert (Hcond2 : a64_cond_holds 8%N s3 = false).
    { unfold s3.
      change (a64_cond_holds 8%N
        (a64_exec (a64_subs_w_imm 31 2 3%N) s2) = false).
      apply a64_cond8_false_subs3.
      rewrite Hreg2_s2. exact H2lt. }
    rewrite Hcond2.
    change (a64_set_pc s3 (N.add (a64_pc s3) 4%N) = s4).
    rewrite Hpc13.
    assert (Hpc13f : N.of_nat (4 * 13)%nat = 52%N) by reflexivity.
    rewrite Hpc13f. cbn [N.add]. unfold s4. reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate3. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      14%nat s4 (a64_shift_imm false a64_shift_lsl 16 16 2%N)
      Hk14 eq_refl a64_decode_h_ldn_lsl16
      Hpc14 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc14.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_h_ldn_lsl16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      15%nat s5 (a64_logic_reg false a64_op_orr 2 2 16)
      Hk15 eq_refl a64_decode_h_ldn_orr
      Hpc15 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc15.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_h_ldn_orr.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hreg16_s1 : a64_reg s1 16 = a64_reg s 16).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. reflexivity. }
  assert (Hreg16_s2 : a64_reg s2 16 = a64_reg s 16).
  { unfold s2. cbn [a64_reg a64_set_pc]. exact Hreg16_s1. }
  assert (Hreg16_s3 : a64_reg s3 16 = a64_reg s 16).
  { unfold s3. rewrite a64_exec_h_ldn_cmp2.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg16_s2. }
  assert (Hreg16_s4 : a64_reg s4 16 = a64_reg s 16).
  { unfold s4. cbn [a64_reg a64_set_pc]. exact Hreg16_s3. }
  assert (Hreg16_s5 : a64_reg s5 16 =
    a64_shift_val false a64_shift_lsl
      (N.land (a64_h_ldn_hi_result cell) a64_mask32) 2%N).
  { unfold s5. rewrite a64_exec_h_ldn_lsl16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg16_s4, H16eq. reflexivity. }
  assert (Hreg16_s6 : a64_reg s6 16 = a64_reg s5 16).
  { unfold s6. rewrite a64_exec_h_ldn_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg2_s1 : a64_reg s1 2 = a64_reg s 2).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. reflexivity. }
  assert (Hreg2_s2 : a64_reg s2 2 = a64_reg s 2).
  { unfold s2. cbn [a64_reg a64_set_pc]. exact Hreg2_s1. }
  assert (Hreg2_s3 : a64_reg s3 2 = a64_reg s 2).
  { unfold s3. rewrite a64_exec_h_ldn_cmp2.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg2_s2. }
  assert (Hreg2_s4 : a64_reg s4 2 = a64_reg s 2).
  { unfold s4. cbn [a64_reg a64_set_pc]. exact Hreg2_s3. }
  assert (Hreg2_s5 : a64_reg s5 2 = a64_reg s 2).
  { unfold s5. rewrite a64_exec_h_ldn_lsl16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s4. }
  assert (Hreg2_s6 : a64_reg s6 2 =
    a64_logic_eval a64_op_orr
      (N.land (a64_reg s 2) a64_mask32)
      (N.land (a64_reg s5 16) a64_mask32)).
  { unfold s6. rewrite a64_exec_h_ldn_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s5. reflexivity. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat d).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hidx9. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat d).
  { unfold s2. cbn [a64_reg a64_set_pc]. exact Hreg9_s1. }
  assert (Hreg9_s3 : a64_reg s3 9 = N.of_nat d).
  { unfold s3. rewrite a64_exec_h_ldn_cmp2.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hreg9_s2. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat d).
  { unfold s4. cbn [a64_reg a64_set_pc]. exact Hreg9_s3. }
  assert (Hreg9_s5 : a64_reg s5 9 = N.of_nat d).
  { unfold s5. rewrite a64_exec_h_ldn_lsl16.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s4. }
  assert (Hreg9_s6 : a64_reg s6 9 = N.of_nat d).
  { unfold s6. rewrite a64_exec_h_ldn_orr.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg9_s5. }
  assert (Hvalword : N.land (a64_reg s6 2) a64_mask32 = wordval).
  { rewrite Hreg2_s6.
    unfold wordval, a64_h_ldn_success_word. cbn zeta.
    rewrite Hreg16_s5, H2eq.
    reflexivity. }
  assert (Hstate_str : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L d wordval)
    (a64_exec (a64_str_w_idx 2 21 9) s6)).
  { rewrite <- Hvalword.
    apply (a64_guest_state_ok_str_w_guest_reg
      bound tn L s6 2 d Hb Hstate6 Hreg9_s6 Hd ltac:(lia)). }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      16%nat s6 (a64_str_w_idx 2 21 9)
      Hk16 eq_refl a64_decode_h_dispq_str
      Hpc16 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc16.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate7 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L d wordval) s7).
  { unfold s7. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hbase21_s6 : a64_reg s6 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s6 Hstate6). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s7) (N.of_nat 68%nat) =
    a64_fetch32 (a64_mem s6) (N.of_nat 68%nat)).
  { unfold s7.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s6))
      (N.of_nat 68%nat) =
      a64_fetch32 (a64_mem s6) (N.of_nat 68%nat)).
    apply (a64_guest_str_w_idx_fetch32_of_nat s6 2 d 68).
    - lia.
    - exact Hbase21_s6.
    - exact Hreg9_s6.
    - exact Hd.
    - lia. }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s7) (N.of_nat (4 * 17)%nat) =
    a64_fetch32 (a64_mem s6) (N.of_nat (4 * 17)%nat)).
  { change (a64_fetch32 (a64_mem s7) (N.of_nat 68%nat) =
            a64_fetch32 (a64_mem s6) (N.of_nat 68%nat)).
    exact Hfetch32eq. }
  assert (Hfetch18 : a64_fetch_instr s7 = Some (a64_b 16%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s7) (N.of_nat (4 * 17)%nat)) =
      Some (a64_b 16%N)).
    rewrite Hfetch32eq', Hmem6.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk17.
    change (a64_decode_word
      (N.land (a64_word (a64_b 16%N)) a64_mask32) =
      Some (a64_b 16%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_ldn_b16. }
  assert (Hstep8 : a64_step s7 = s8).
  { rewrite (a64_step_of_fetch s7 (a64_b 16%N) Hhalt7 Hfetch18).
    cbn [a64_is_control a64_exec].
    rewrite Hpc17.
    assert (Hpc17f : N.of_nat (4 * 17)%nat = 68%N) by reflexivity.
    rewrite Hpc17f, a64_rel_target_h_ldn_loop_succ.
    unfold s8. reflexivity. }
  assert (Hstate8 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L d wordval) s8).
  { unfold s8. apply a64_guest_state_ok_set_pc. exact Hstate7. }
  assert (Hrun8 : a64_run 8%nat s = s8).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))) = s8).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8.
    reflexivity. }
  rewrite Hrun8.
  split.
  { unfold s8. reflexivity. }
  split.
  { unfold wordval in Hstate8. exact Hstate8. }
  split.
  { unfold s8, s7, s6, s5, s4, s3, s2, s1. exact Hhalt. }
  { unfold s8, s7, s6, s5, s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_ldn_bad_block :
  forall bound tn L s rest d,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 72%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat d ->
    (d < 16)%nat ->
    a64_pc (a64_run 3%nat s) = 132%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L d 0xFFFFFFFF%N)
      (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_out (a64_run 3%nat s) = a64_out s.
Proof.
  intros bound tn L s rest d Hb Hstate Hpc Hmem Hhalt Hidx9 Hd.
  set (s1 := a64_set_pc
    (a64_exec
      (a64_logic_shift false a64_op_orr true 2 31 31
        a64_shift_lsl 0%N) s) 76%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_str_w_idx 2 21 9) s1) 80%N).
  set (s3 := a64_set_pc s2 132%N).
  assert (Hk18 : (18 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk19 : (19 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk20 : (20 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hpc18 : a64_pc s = N.of_nat (4 * 18)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc19 : a64_pc s1 = N.of_nat (4 * 19)%nat) by reflexivity.
  assert (Hpc20 : a64_pc s2 = N.of_nat (4 * 20)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_ldn_mvn. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_dispq_str. exact Hhalt1. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ldn_program rest).
  { unfold s1. rewrite a64_exec_h_ldn_mvn. exact Hmem. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      18%nat s
      (a64_logic_shift false a64_op_orr true 2 31 31
        a64_shift_lsl 0%N)
      Hk18 eq_refl a64_decode_cls_mvn_wzr
      Hpc18 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_ldn_mvn.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hreg2_s1 : a64_reg s1 2 = 0xFFFFFFFF%N).
  { unfold s1. rewrite a64_exec_h_ldn_mvn.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg9_s1 : a64_reg s1 9 = N.of_nat d).
  { unfold s1. rewrite a64_exec_h_ldn_mvn.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hidx9. }
  assert (Hmaskff : N.land 0xFFFFFFFF%N a64_mask32 = 0xFFFFFFFF%N)
    by (vm_compute; reflexivity).
  assert (Hstate_str : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L d 0xFFFFFFFF%N)
    (a64_exec (a64_str_w_idx 2 21 9) s1)).
  { assert (Hraw := a64_guest_state_ok_str_w_guest_reg
      bound tn L s1 2 d Hb Hstate1 Hreg9_s1 Hd ltac:(lia)).
    rewrite Hreg2_s1, Hmaskff in Hraw.
    exact Hraw. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      19%nat s1 (a64_str_w_idx 2 21 9)
      Hk19 eq_refl a64_decode_h_dispq_str
      Hpc19 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc19.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate2 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L d 0xFFFFFFFF%N) s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate_str. }
  assert (Hstate3 : A64GuestStateOk bound tn
    (a64_guest_lp_set_reg L d 0xFFFFFFFF%N) s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hbase21_s1 : a64_reg s1 21 = a64_guest_reg_base).
  { apply (a64_guest_state_ok_base21 bound tn L s1 Hstate1). }
  assert (Hfetch32eq :
    a64_fetch32 (a64_mem s2) (N.of_nat 80%nat) =
    a64_fetch32 (a64_mem s1) (N.of_nat 80%nat)).
  { unfold s2.
    change (a64_fetch32
      (a64_mem (a64_exec (a64_str_w_idx 2 21 9) s1))
      (N.of_nat 80%nat) =
      a64_fetch32 (a64_mem s1) (N.of_nat 80%nat)).
    apply (a64_guest_str_w_idx_fetch32_of_nat s1 2 d 80).
    - lia.
    - exact Hbase21_s1.
    - exact Hreg9_s1.
    - exact Hd.
    - lia. }
  assert (Hfetch32eq' :
    a64_fetch32 (a64_mem s2) (N.of_nat (4 * 20)%nat) =
    a64_fetch32 (a64_mem s1) (N.of_nat (4 * 20)%nat)).
  { change (a64_fetch32 (a64_mem s2) (N.of_nat 80%nat) =
            a64_fetch32 (a64_mem s1) (N.of_nat 80%nat)).
    exact Hfetch32eq. }
  assert (Hfetch21 : a64_fetch_instr s2 = Some (a64_b 13%N)).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem s2) (N.of_nat (4 * 20)%nat)) =
      Some (a64_b 13%N)).
    rewrite Hfetch32eq', Hmem1.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk20.
    change (a64_decode_word
      (N.land (a64_word (a64_b 13%N)) a64_mask32) =
      Some (a64_b 13%N)).
    rewrite a64_decode_word_mask32.
    apply a64_decode_h_ldn_b13. }
  assert (Hstep3 : a64_step s2 = s3).
  { rewrite (a64_step_of_fetch s2 (a64_b 13%N) Hhalt2 Hfetch21).
    cbn [a64_is_control a64_exec].
    rewrite Hpc20.
    assert (Hpc20f : N.of_nat (4 * 20)%nat = 80%N) by reflexivity.
    rewrite Hpc20f, a64_rel_target_h_ldn_loop_bad.
    unfold s3. reflexivity. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3.
    reflexivity. }
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { exact Hhalt3. }
  { unfold s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_ldn_post_bad_high :
  forall bound tn L s rest d,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 40%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat d ->
    (d < 16)%nat ->
    a64_reg s 16 = 0xFFFFFFFF%N ->
    a64_pc (a64_run 5%nat s) = 132%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L d 0xFFFFFFFF%N)
      (a64_run 5%nat s) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) = a64_out s.
Proof.
  intros bound tn L s rest d Hb Hstate Hpc Hmem Hhalt Hidx9 Hd Hff.
  set (s1 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 16 3%N) s) 44%N).
  set (s2 := a64_set_pc s1 72%N).
  assert (Hk10 : (10 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hpc10 : a64_pc s = N.of_nat (4 * 10)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc11 : a64_pc s1 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16. exact Hhalt. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ldn_program rest).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16. exact Hmem. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      10%nat s (a64_subs_w_imm 31 16 3%N)
      Hk10 eq_refl a64_decode_h_ldn_cmp16
      Hpc10 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
      11%nat s1 (a64_b_cond 8%N 7%N)
      Hk11 eq_refl a64_decode_h_ldn_bhi7
      Hpc11 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_ldn_bhi7.
    assert (Hcond1 : a64_cond_holds 8%N s1 = true).
    { unfold s1.
      change (a64_cond_holds 8%N
        (a64_exec (a64_subs_w_imm 31 16 3%N) s) = true).
      apply a64_cond8_true_subs3_ff. exact Hff. }
    rewrite Hcond1.
    change (a64_set_pc s1
      (a64_rel_target19 (a64_pc s1) 7%N) = s2).
    rewrite Hpc11.
    assert (Hpc11f : N.of_nat (4 * 11)%nat = 44%N) by reflexivity.
    rewrite Hpc11f, a64_rel_target19_h_ldn_hi_taken.
    unfold s2. reflexivity. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate1. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. exact Hhalt1. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_ldn_program rest).
  { unfold s2. exact Hmem1. }
  assert (Hreg9_s2 : a64_reg s2 9 = N.of_nat d).
  { unfold s2, s1.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hidx9. }
  assert (Hpc2 : a64_pc s2 = 72%N) by reflexivity.
  assert (Hrun2 : a64_run 2%nat s = s2).
  { change (a64_step (a64_step s) = s2).
    rewrite Hstep1, Hstep2. reflexivity. }
  pose proof (a64_run_h_ldn_bad_block bound tn L s2 rest d
    Hb Hstate2 Hpc2 Hmem2 Hhalt2 Hreg9_s2 Hd) as Hbad.
  destruct Hbad as (Hpc3 & Hstate3 & Hhalt3 & Hout3).
  assert (Hrun5 : a64_run 5%nat s = a64_run 3%nat s2).
  { replace 5%nat with (2 + 3)%nat by lia.
    rewrite a64_run_add, Hrun2. reflexivity. }
  rewrite Hrun5.
  split.
  { exact Hpc3. }
  split.
  { exact Hstate3. }
  split.
  { exact Hhalt3. }
  { rewrite Hout3. unfold s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_ldn_post_bad_low :
  forall bound tn L s rest d,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 40%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 9 = N.of_nat d ->
    (d < 16)%nat ->
    (a64_reg s 16 < 4)%N ->
    a64_reg s 2 = 0xFFFFFFFF%N ->
    a64_pc (a64_run 7%nat s) = 132%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L d 0xFFFFFFFF%N)
      (a64_run 7%nat s) /\
    a64_halted (a64_run 7%nat s) = false /\
    a64_out (a64_run 7%nat s) = a64_out s.
Proof.
  intros bound tn L s rest d Hb Hstate Hpc Hmem Hhalt Hidx9 Hd H16lt Hff.
  set (s1 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 16 3%N) s) 44%N).
  set (s2 := a64_set_pc s1 48%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_subs_w_imm 31 2 3%N) s2) 52%N).
  set (s4 := a64_set_pc s3 72%N).
  assert (Hk10 : (10 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk12 : (12 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hk13 : (13 < length a64_h_ldn_program)%nat) by (simpl; lia).
  assert (Hpc10 : a64_pc s = N.of_nat (4 * 10)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc11 : a64_pc s1 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hpc12 : a64_pc s2 = N.of_nat (4 * 12)%nat) by reflexivity.
  assert (Hpc13 : a64_pc s3 = N.of_nat (4 * 13)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_h_ldn_cmp2. exact Hhalt2. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_h_ldn_program rest).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_h_ldn_program rest).
  { unfold s2. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_h_ldn_program rest).
  { unfold s3. rewrite a64_exec_h_ldn_cmp2. exact Hmem2. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      10%nat s (a64_subs_w_imm 31 16 3%N)
      Hk10 eq_refl a64_decode_h_ldn_cmp16
      Hpc10 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_ldn_cmp16.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
      11%nat s1 (a64_b_cond 8%N 7%N)
      Hk11 eq_refl a64_decode_h_ldn_bhi7
      Hpc11 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_ldn_bhi7.
    assert (Hcond1 : a64_cond_holds 8%N s1 = false).
    { unfold s1.
      change (a64_cond_holds 8%N
        (a64_exec (a64_subs_w_imm 31 16 3%N) s) = false).
      apply a64_cond8_false_subs3. exact H16lt. }
    rewrite Hcond1.
    change (a64_set_pc s1 (N.add (a64_pc s1) 4%N) = s2).
    rewrite Hpc11.
    assert (Hpc11f : N.of_nat (4 * 11)%nat = 44%N) by reflexivity.
    rewrite Hpc11f. cbn [N.add]. unfold s2. reflexivity. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. apply a64_guest_state_ok_set_pc. exact Hstate1. }
  assert (Hreg2_s2 : a64_reg s2 2 = 0xFFFFFFFF%N).
  { unfold s2, s1.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hff. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_h_ldn_program rest
      12%nat s2 (a64_subs_w_imm 31 2 3%N)
      Hk12 eq_refl a64_decode_h_ldn_cmp2
      Hpc12 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc12.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_h_ldn_cmp2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_nzcv. exact Hstate2. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_control a64_h_ldn_program rest
      13%nat s3 (a64_b_cond 8%N 5%N)
      Hk13 eq_refl a64_decode_h_ldn_bhi5
      Hpc13 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_ldn_bhi5.
    assert (Hcond2 : a64_cond_holds 8%N s3 = true).
    { unfold s3.
      change (a64_cond_holds 8%N
        (a64_exec (a64_subs_w_imm 31 2 3%N) s2) = true).
      apply a64_cond8_true_subs3_ff. exact Hreg2_s2. }
    rewrite Hcond2.
    change (a64_set_pc s3
      (a64_rel_target19 (a64_pc s3) 5%N) = s4).
    rewrite Hpc13.
    assert (Hpc13f : N.of_nat (4 * 13)%nat = 52%N) by reflexivity.
    rewrite Hpc13f, a64_rel_target19_h_ldn_lo_taken.
    unfold s4. reflexivity. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate3. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. exact Hhalt3. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_h_ldn_program rest).
  { unfold s4. exact Hmem3. }
  assert (Hreg9_s4 : a64_reg s4 9 = N.of_nat d).
  { unfold s4, s3, s2, s1.
    cbn [a64_reg a64_set_pc a64_set_nzcv]. exact Hidx9. }
  assert (Hpc4 : a64_pc s4 = 72%N) by reflexivity.
  assert (Hrun4 : a64_run 4%nat s = s4).
  { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4. reflexivity. }
  pose proof (a64_run_h_ldn_bad_block bound tn L s4 rest d
    Hb Hstate4 Hpc4 Hmem4 Hhalt4 Hreg9_s4 Hd) as Hbad.
  destruct Hbad as (Hpc5 & Hstate5 & Hhalt5 & Hout5).
  assert (Hrun7 : a64_run 7%nat s = a64_run 3%nat s4).
  { replace 7%nat with (4 + 3)%nat by lia.
    rewrite a64_run_add, Hrun4. reflexivity. }
  rewrite Hrun7.
  split.
  { exact Hpc5. }
  split.
  { exact Hstate5. }
  split.
  { exact Hhalt5. }
  { rewrite Hout5. unfold s4, s3, s2, s1. reflexivity. }
Qed.

Lemma a64_run_h_ldn_after_both_calls :
  forall bound tn L s rest a d,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat d ->
    (a < 16)%nat ->
    (d < 16)%nat ->
    (N.to_nat (a64_h_ld_index s L a) < bound)%nat ->
    a64_pc (a64_run 30%nat s) = 40%N /\
    A64GuestStateOk bound tn L (a64_run 30%nat s) /\
    a64_halted (a64_run 30%nat s) = false /\
    a64_mem (a64_run 30%nat s) =
      a64_program_mem a64_h_ldn_program rest /\
    a64_out (a64_run 30%nat s) = a64_out s /\
    a64_reg (a64_run 30%nat s) 16 =
      N.land
        (a64_h_ldn_hi_result
          (a64_h_ldn_cell tn L
            (N.to_nat (a64_h_ld_index s L a)))) a64_mask32 /\
    a64_reg (a64_run 30%nat s) 2 =
      a64_h_ldn_lo_result
        (a64_h_ldn_cell tn L
          (N.to_nat (a64_h_ld_index s L a))) /\
    a64_reg (a64_run 30%nat s) 9 = N.of_nat d.
Proof.
  intros bound tn L s rest a d Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hd Hbound.
  set (idx := a64_h_ld_index s L a).
  set (idx_nat := N.to_nat idx).
  set (cell := a64_h_ldn_cell tn L idx_nat).
  pose proof (a64_run_h_ldn_to_call1 bound tn L s rest a d
    Hb Hstate Hpc Hmem Hhalt Hidx10 Hidx9 Ha Hd Hbound) as Hpre.
  destruct Hpre as (HpcA & HstateA & HhaltA & HmemA & HoutA &
    Hreg30A & Hreg13A & Hreg1A & Hreg2A & Hreg9A).
  set (sA := a64_run 6%nat s) in *.
  pose proof (a64_run_h_ldn_cls sA rest HpcA HmemA HhaltA) as Hcls1.
  destruct Hcls1 as (HpcBret & Hreg2Braw & Hreg4B & Hreg5B & Hreg6B &
    Hreg7B & Hreg30B & HhaltB & HmemB & HoutB & Hreg1B & Hreg9B &
    Hreg10B & Hreg11B & Hreg12B & Hreg13B & Hreg16B &
    Hreg19B & Hreg20B & Hreg21B & Hreg22B).
  set (sB := a64_run 10%nat sA) in *.
  assert (HpcB : a64_pc sB = 24%N).
  { rewrite HpcBret, Hreg30A. reflexivity. }
  assert (HstateB : A64GuestStateOk bound tn L sB).
  { apply (a64_guest_state_ok_of_same_layout bound tn L sA sB HstateA);
      [exact Hreg19B | exact Hreg20B | exact Hreg21B |
       exact Hreg22B | exact HmemB]. }
  assert (HmemBprog :
    a64_mem sB = a64_program_mem a64_h_ldn_program rest).
  { exact (eq_trans HmemB HmemA). }
  assert (Hreg2B : a64_reg sB 2 = a64_h_ldn_hi_result cell).
  { rewrite Hreg2Braw, Hreg2A.
    unfold a64_h_ldn_hi_result, cell. reflexivity. }
  assert (Hreg1Bval : a64_reg sB 1 = cell).
  { rewrite Hreg1B. exact Hreg1A. }
  assert (Hreg9Bnat : a64_reg sB 9 = N.of_nat d).
  { rewrite Hreg9B. exact Hreg9A. }
  pose proof (a64_run_h_ldn_after_call1 bound tn L sB rest
    (a64_h_ldn_hi_result cell) cell
    HstateB HpcB HmemBprog HhaltB Hreg2B Hreg1Bval) as Hmid.
  destruct Hmid as (HpcC & HstateC & HhaltC & HmemC & HoutC &
    Hreg30C & Hreg16C & Hreg2C & Hreg1C & Hreg9Crel & Hreg13Crel).
  set (sC := a64_run 4%nat sB) in *.
  assert (Hreg9C : a64_reg sC 9 = N.of_nat d).
  { rewrite Hreg9Crel. exact Hreg9Bnat. }
  pose proof (a64_run_h_ldn_cls sC rest HpcC HmemC HhaltC) as Hcls2.
  destruct Hcls2 as (HpcDret & Hreg2Draw & Hreg4D & Hreg5D & Hreg6D &
    Hreg7D & Hreg30D & HhaltD & HmemD & HoutD & Hreg1D & Hreg9D &
    Hreg10D & Hreg11D & Hreg12D & Hreg13D & Hreg16Drel &
    Hreg19D & Hreg20D & Hreg21D & Hreg22D).
  set (sD := a64_run 10%nat sC) in *.
  assert (HpcD : a64_pc sD = 40%N).
  { rewrite HpcDret, Hreg30C. reflexivity. }
  assert (HstateD : A64GuestStateOk bound tn L sD).
  { apply (a64_guest_state_ok_of_same_layout bound tn L sC sD HstateC);
      [exact Hreg19D | exact Hreg20D | exact Hreg21D |
       exact Hreg22D | exact HmemD]. }
  assert (HmemDprog :
    a64_mem sD = a64_program_mem a64_h_ldn_program rest).
  { exact (eq_trans HmemD HmemC). }
  assert (Hreg2D : a64_reg sD 2 = a64_h_ldn_lo_result cell).
  { rewrite Hreg2Draw, Hreg2C.
    unfold a64_h_ldn_lo_result. reflexivity. }
  assert (Hreg16D : a64_reg sD 16 =
    N.land (a64_h_ldn_hi_result cell) a64_mask32).
  { rewrite Hreg16Drel. exact Hreg16C. }
  assert (Hreg9Dnat : a64_reg sD 9 = N.of_nat d).
  { rewrite Hreg9D. exact Hreg9C. }
  assert (HoutDfinal : a64_out sD = a64_out s).
  { rewrite HoutD, HoutC, HoutB, HoutA. reflexivity. }
  assert (Hrun30 : a64_run 30%nat s = sD).
  { unfold sD, sC, sB, sA.
    replace 30%nat with (6 + 10 + 4 + 10)%nat by lia.
    repeat rewrite a64_run_add.
    reflexivity. }
  unfold idx, idx_nat, cell in *.
  rewrite Hrun30.
  split.
  { exact HpcD. }
  split.
  { exact HstateD. }
  split.
  { exact HhaltD. }
  split.
  { exact HmemDprog. }
  split.
  { exact HoutDfinal. }
  split.
  { exact Hreg16D. }
  split.
  { exact Hreg2D. }
  { exact Hreg9Dnat. }
Qed.

Lemma a64_run_h_ldn_success :
  forall bound tn L s rest a d,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat d ->
    (a < 16)%nat ->
    (d < 16)%nat ->
    (N.to_nat (a64_h_ld_index s L a) < bound)%nat ->
    (a64_h_ldn_hi_result
      (a64_h_ldn_cell tn L (N.to_nat (a64_h_ld_index s L a))) < 4)%N ->
    (a64_h_ldn_lo_result
      (a64_h_ldn_cell tn L (N.to_nat (a64_h_ld_index s L a))) < 4)%N ->
    a64_pc (a64_run 38%nat s) = 132%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L d
        (a64_h_ldn_success_word
          (a64_h_ldn_cell tn L (N.to_nat (a64_h_ld_index s L a)))))
      (a64_run 38%nat s) /\
    a64_halted (a64_run 38%nat s) = false /\
    a64_out (a64_run 38%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a d Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hd Hbound Hhi4 Hlo4.
  set (cell := a64_h_ldn_cell tn L
    (N.to_nat (a64_h_ld_index s L a))).
  pose proof (a64_run_h_ldn_after_both_calls bound tn L s rest a d
    Hb Hstate Hpc Hmem Hhalt Hidx10 Hidx9 Ha Hd Hbound) as Hmid.
  destruct Hmid as (Hpc30 & Hstate30 & Hhalt30 & Hmem30 & Hout30 &
    Hreg16_30 & Hreg2_30 & Hreg9_30).
  set (sD := a64_run 30%nat s) in *.
  fold cell in Hreg16_30.
  fold cell in Hreg2_30.
  assert (Hhi_small :
    N.land (a64_h_ldn_hi_result cell) a64_mask32 =
    a64_h_ldn_hi_result cell).
  { apply a64_N_land_mask32_small.
    eapply N.lt_trans; [exact Hhi4 | vm_compute; reflexivity]. }
  assert (H16lt : (a64_reg sD 16 < 4)%N).
  { rewrite Hreg16_30, Hhi_small. exact Hhi4. }
  assert (H2lt : (a64_reg sD 2 < 4)%N).
  { rewrite Hreg2_30. exact Hlo4. }
  pose proof (a64_run_h_ldn_post_success bound tn L sD rest d cell
    Hb Hstate30 Hpc30 Hmem30 Hhalt30 Hreg9_30 Hd
    H16lt H2lt Hreg16_30 Hreg2_30) as Htail.
  destruct Htail as (HpcE & HstateE & HhaltE & HoutE).
  assert (Hrun38 : a64_run 38%nat s = a64_run 8%nat sD).
  { replace 38%nat with (30 + 8)%nat by lia.
    rewrite a64_run_add. reflexivity. }
  rewrite Hrun38.
  split.
  { exact HpcE. }
  split.
  { exact HstateE. }
  split.
  { exact HhaltE. }
  { rewrite HoutE, Hout30. reflexivity. }
Qed.

Lemma a64_run_h_ldn_bad_high :
  forall bound tn L s rest a d,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat d ->
    (a < 16)%nat ->
    (d < 16)%nat ->
    (N.to_nat (a64_h_ld_index s L a) < bound)%nat ->
    a64_h_ldn_hi_result
      (a64_h_ldn_cell tn L (N.to_nat (a64_h_ld_index s L a))) =
      0xFFFFFFFF%N ->
    a64_pc (a64_run 35%nat s) = 132%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L d 0xFFFFFFFF%N)
      (a64_run 35%nat s) /\
    a64_halted (a64_run 35%nat s) = false /\
    a64_out (a64_run 35%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a d Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hd Hbound Hff.
  set (cell := a64_h_ldn_cell tn L
    (N.to_nat (a64_h_ld_index s L a))).
  fold cell in Hff.
  pose proof (a64_run_h_ldn_after_both_calls bound tn L s rest a d
    Hb Hstate Hpc Hmem Hhalt Hidx10 Hidx9 Ha Hd Hbound) as Hmid.
  destruct Hmid as (Hpc30 & Hstate30 & Hhalt30 & Hmem30 & Hout30 &
    Hreg16_30 & Hreg2_30 & Hreg9_30).
  set (sD := a64_run 30%nat s) in *.
  fold cell in Hreg16_30.
  assert (Hff_small :
    N.land 0xFFFFFFFF%N a64_mask32 = 0xFFFFFFFF%N)
    by (vm_compute; reflexivity).
  assert (H16ff : a64_reg sD 16 = 0xFFFFFFFF%N).
  { rewrite Hreg16_30, Hff, Hff_small. reflexivity. }
  pose proof (a64_run_h_ldn_post_bad_high bound tn L sD rest d
    Hb Hstate30 Hpc30 Hmem30 Hhalt30 Hreg9_30 Hd H16ff) as Htail.
  destruct Htail as (HpcE & HstateE & HhaltE & HoutE).
  assert (Hrun35 : a64_run 35%nat s = a64_run 5%nat sD).
  { replace 35%nat with (30 + 5)%nat by lia.
    rewrite a64_run_add. reflexivity. }
  rewrite Hrun35.
  split.
  { exact HpcE. }
  split.
  { exact HstateE. }
  split.
  { exact HhaltE. }
  { rewrite HoutE, Hout30. reflexivity. }
Qed.

Lemma a64_run_h_ldn_bad_low :
  forall bound tn L s rest a d,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_h_ldn_program rest ->
    a64_halted s = false ->
    a64_reg s 10 = N.of_nat a ->
    a64_reg s 9 = N.of_nat d ->
    (a < 16)%nat ->
    (d < 16)%nat ->
    (N.to_nat (a64_h_ld_index s L a) < bound)%nat ->
    (a64_h_ldn_hi_result
      (a64_h_ldn_cell tn L (N.to_nat (a64_h_ld_index s L a))) < 4)%N ->
    a64_h_ldn_lo_result
      (a64_h_ldn_cell tn L (N.to_nat (a64_h_ld_index s L a))) =
      0xFFFFFFFF%N ->
    a64_pc (a64_run 37%nat s) = 132%N /\
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L d 0xFFFFFFFF%N)
      (a64_run 37%nat s) /\
    a64_halted (a64_run 37%nat s) = false /\
    a64_out (a64_run 37%nat s) = a64_out s.
Proof.
  intros bound tn L s rest a d Hb Hstate Hpc Hmem Hhalt
    Hidx10 Hidx9 Ha Hd Hbound Hhi4 Hff.
  set (cell := a64_h_ldn_cell tn L
    (N.to_nat (a64_h_ld_index s L a))).
  fold cell in Hff.
  pose proof (a64_run_h_ldn_after_both_calls bound tn L s rest a d
    Hb Hstate Hpc Hmem Hhalt Hidx10 Hidx9 Ha Hd Hbound) as Hmid.
  destruct Hmid as (Hpc30 & Hstate30 & Hhalt30 & Hmem30 & Hout30 &
    Hreg16_30 & Hreg2_30 & Hreg9_30).
  set (sD := a64_run 30%nat s) in *.
  fold cell in Hreg16_30.
  fold cell in Hreg2_30.
  assert (Hhi_small :
    N.land (a64_h_ldn_hi_result cell) a64_mask32 =
    a64_h_ldn_hi_result cell).
  { apply a64_N_land_mask32_small.
    eapply N.lt_trans; [exact Hhi4 | vm_compute; reflexivity]. }
  assert (H16lt : (a64_reg sD 16 < 4)%N).
  { rewrite Hreg16_30, Hhi_small. exact Hhi4. }
  assert (H2ff : a64_reg sD 2 = 0xFFFFFFFF%N).
  { rewrite Hreg2_30, Hff. reflexivity. }
  pose proof (a64_run_h_ldn_post_bad_low bound tn L sD rest d
    Hb Hstate30 Hpc30 Hmem30 Hhalt30 Hreg9_30 Hd H16lt H2ff) as Htail.
  destruct Htail as (HpcE & HstateE & HhaltE & HoutE).
  assert (Hrun37 : a64_run 37%nat s = a64_run 7%nat sD).
  { replace 37%nat with (30 + 7)%nat by lia.
    rewrite a64_run_add. reflexivity. }
  rewrite Hrun37.
  split.
  { exact HpcE. }
  split.
  { exact HstateE. }
  split.
  { exact HhaltE. }
  { rewrite HoutE, Hout30. reflexivity. }
Qed.

Lemma a64_store_byte_fetch32_of_nat :
  forall s k v,
    (k < 252)%nat ->
    a64_fetch32
      (a64_mem (a64_store_byte s a64_uart_base v))
      (N.of_nat k) =
    a64_fetch32 (a64_mem s) (N.of_nat k).
Proof.
  intros s k v Hk.
  assert (Hadd1 : N.add (N.of_nat k) 1%N = N.of_nat (k + 1)%nat) by
    (apply a64_N_of_nat_add1).
  assert (Hadd2 : N.add (N.of_nat k) 2%N = N.of_nat (k + 2)%nat) by
    (apply a64_N_of_nat_add2).
  assert (Hadd3 : N.add (N.of_nat k) 3%N = N.of_nat (k + 3)%nat) by
    (apply a64_N_of_nat_add3).
  unfold a64_fetch32, a64_byte.
  rewrite Hadd1, Hadd2, Hadd3.
  assert (Hne0 : N.of_nat k <> a64_uart_base).
  { intro Hq. exact (a64_uart_base_neq_small k ltac:(lia) (eq_sym Hq)). }
  assert (Hne1 : N.of_nat (k + 1)%nat <> a64_uart_base).
  { intro Hq. exact (a64_uart_base_neq_small (k + 1)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne2 : N.of_nat (k + 2)%nat <> a64_uart_base).
  { intro Hq. exact (a64_uart_base_neq_small (k + 2)%nat
      ltac:(lia) (eq_sym Hq)). }
  assert (Hne3 : N.of_nat (k + 3)%nat <> a64_uart_base).
  { intro Hq. exact (a64_uart_base_neq_small (k + 3)%nat
      ltac:(lia) (eq_sym Hq)). }
  rewrite (a64_store_byte_other s a64_uart_base v (N.of_nat k) Hne0).
  rewrite (a64_store_byte_other s a64_uart_base v
    (N.of_nat (k + 1)%nat) Hne1).
  rewrite (a64_store_byte_other s a64_uart_base v
    (N.of_nat (k + 2)%nat) Hne2).
  rewrite (a64_store_byte_other s a64_uart_base v
    (N.of_nat (k + 3)%nat) Hne3).
  reflexivity.
Qed.

Definition a64_uart_c_program : list A64Instr :=
  [a64_ldr_w 14 24 6%N;
   a64_ubfx false 14 14 5%N 1%N;
   a64_cbnz_w 14 0x7FFFE%N;
   a64_strb_w 0 24 0%N;
   a64_ret].

Lemma a64_decode_h_uartc_strb :
  a64_decode_word (a64_word (a64_strb_w 0 24 0%N)) =
  Some (a64_strb_w 0 24 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_uartc_strb :
  forall s,
    a64_reg s 24 = a64_uart_base ->
    a64_exec (a64_strb_w 0 24 0%N) s =
    a64_store_byte s a64_uart_base
      (N.land (a64_reg s 0) 0xFF%N).
Proof.
  intros s H24.
  unfold a64_exec. cbn zeta. cbn [Nat.eqb].
  change (a64_store_byte s
    (a64_offset_addr_byte (a64_reg s 24) 0%N)
    (N.land (a64_reg s 0) 0xFF%N) =
    a64_store_byte s a64_uart_base
      (N.land (a64_reg s 0) 0xFF%N)).
  rewrite H24.
  unfold a64_offset_addr_byte.
  rewrite N.land_0_l, N.add_0_r.
  reflexivity.
Qed.

Lemma a64_fetch32_program_uart_nth_at :
  forall mem is rest k,
    (k < length is)%nat ->
    (4 * k + 3 < 1000)%nat ->
    a64_uart_overwrite_ok mem (a64_program_mem is rest) ->
    a64_fetch32 mem (N.of_nat (4 * k)) =
    N.land (a64_word (nth k is a64_nop)) a64_mask32.
Proof.
  intros mem is rest k Hk Hsmall Hok.
  assert (Hbase1000 : (N.of_nat 1000 < 0x09000000)%N)
    by (vm_compute; reflexivity).
  assert (H0 : (N.of_nat (4 * k) < 0x09000000)%N).
  { apply N.lt_trans with (N.of_nat 1000).
    - apply a64_N_of_nat_lt_of_nat_lt. lia.
    - exact Hbase1000. }
  assert (H1 : (N.add (N.of_nat (4 * k)) 1%N < 0x09000000)%N).
  { rewrite (a64_N_of_nat_add1 (4 * k)%nat).
    apply N.lt_trans with (N.of_nat 1000).
    - apply a64_N_of_nat_lt_of_nat_lt. lia.
    - exact Hbase1000. }
  assert (H2 : (N.add (N.of_nat (4 * k)) 2%N < 0x09000000)%N).
  { rewrite (a64_N_of_nat_add2 (4 * k)%nat).
    apply N.lt_trans with (N.of_nat 1000).
    - apply a64_N_of_nat_lt_of_nat_lt. lia.
    - exact Hbase1000. }
  assert (H3 : (N.add (N.of_nat (4 * k)) 3%N < 0x09000000)%N).
  { rewrite (a64_N_of_nat_add3 (4 * k)%nat).
    apply N.lt_trans with (N.of_nat 1000).
    - apply a64_N_of_nat_lt_of_nat_lt. lia.
    - exact Hbase1000. }
  assert (Hfar := a64_fetch32_uart_overwrite_far mem
    (a64_program_mem is rest) (N.of_nat (4 * k))
    Hok H0 H1 H2 H3).
  rewrite Hfar.
  unfold a64_program_mem.
  rewrite a64_fetch32_program_nth by exact Hk.
  reflexivity.
Qed.

Lemma a64_fetch_instr_program_uart_nth_at :
  forall s is rest k i,
    (k < length is)%nat ->
    (4 * k + 3 < 1000)%nat ->
    nth k is a64_nop = i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_uart_overwrite_ok (a64_mem s) (a64_program_mem is rest) ->
    a64_fetch_instr s = a64_decode_word (a64_word i).
Proof.
  intros s is rest k i Hk Hsmall Hnth Hpc Hok.
  subst i.
  unfold a64_fetch_instr.
  rewrite Hpc.
  rewrite (a64_fetch32_program_uart_nth_at (a64_mem s) is rest k
    Hk Hsmall Hok).
  rewrite a64_decode_word_mask32.
  reflexivity.
Qed.

Lemma a64_step_program_uart_nth_noncontrol :
  forall is rest k s i,
    (k < length is)%nat ->
    (4 * k + 3 < 1000)%nat ->
    nth k is a64_nop = i ->
    a64_decode_word (a64_word i) = Some i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_uart_overwrite_ok (a64_mem s) (a64_program_mem is rest) ->
    a64_halted s = false ->
    a64_is_control i = false ->
    a64_step s =
      a64_set_pc (a64_exec i s) (N.add (a64_pc s) 4%N).
Proof.
  intros is rest k s i Hk Hsmall Hnth Hdec Hpc Hok Hhalt Hctl.
  assert (Hfetch : a64_fetch_instr s = Some i).
  { rewrite (a64_fetch_instr_program_uart_nth_at s is rest k i
      Hk Hsmall Hnth Hpc Hok).
    rewrite Hdec. reflexivity. }
  rewrite (a64_step_of_fetch s i Hhalt Hfetch).
  rewrite Hctl. reflexivity.
Qed.

Lemma a64_step_program_uart_nth_control :
  forall is rest k s i,
    (k < length is)%nat ->
    (4 * k + 3 < 1000)%nat ->
    nth k is a64_nop = i ->
    a64_decode_word (a64_word i) = Some i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_uart_overwrite_ok (a64_mem s) (a64_program_mem is rest) ->
    a64_halted s = false ->
    a64_is_control i = true ->
    a64_step s = a64_exec i s.
Proof.
  intros is rest k s i Hk Hsmall Hnth Hdec Hpc Hok Hhalt Hctl.
  assert (Hfetch : a64_fetch_instr s = Some i).
  { rewrite (a64_fetch_instr_program_uart_nth_at s is rest k i
      Hk Hsmall Hnth Hpc Hok).
    rewrite Hdec. reflexivity. }
  rewrite (a64_step_of_fetch s i Hhalt Hfetch).
  rewrite Hctl. reflexivity.
Qed.

Lemma a64_run_uart_c_program :
  forall bound tn L s rest,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_uart_c_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 5%nat s) = a64_reg s 30 /\
    A64GuestStateOk bound tn L (a64_run 5%nat s) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) =
      a64_out s ++ [N.land (a64_reg s 0) 0xFF%N] /\
    a64_uart_overwrite_ok (a64_mem (a64_run 5%nat s))
      (a64_program_mem a64_uart_c_program rest) /\
    a64_reg (a64_run 5%nat s) 0 = a64_reg s 0 /\
    a64_reg (a64_run 5%nat s) 24 = a64_uart_base /\
    a64_reg (a64_run 5%nat s) 29 = a64_reg s 29 /\
    a64_reg (a64_run 5%nat s) 30 = a64_reg s 30 /\
    (forall (i : nat), i <> 14%nat ->
      a64_reg (a64_run 5%nat s) i = a64_reg s i).
Proof.
  intros bound tn L s rest Hb Hstate Hpc Hok Hhalt H24 Hready.
  set (flag := N.land
    (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N)) a64_mask32).
  set (v := N.land (a64_reg s 0) 0xFF%N).
  set (s1 := a64_set_pc
    (a64_exec (a64_ldr_w 14 24 6%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_ubfx false 14 14 5%N 1%N) s1) 8%N).
  set (s3 := a64_set_pc s2 12%N).
  set (s4 := a64_set_pc
    (a64_store_byte s3 a64_uart_base
      (N.land (a64_reg s3 0) 0xFF%N)) 16%N).
  set (s5 := a64_set_pc s4 (a64_reg s 30)).
  assert (Hk0 : (0 < length a64_uart_c_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_uart_c_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_uart_c_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_uart_c_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_uart_c_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_putc_ldr14. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_putc_ubfx. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. cbn [a64_halted a64_set_pc].
    rewrite a64_store_byte_halted. exact Hhalt3. }
  assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1)
    (a64_program_mem a64_uart_c_program rest)).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_mem a64_set_pc a64_set_reg Nat.eqb]. exact Hok. }
  assert (Hok2 : a64_uart_overwrite_ok (a64_mem s2)
    (a64_program_mem a64_uart_c_program rest)).
  { unfold s2. rewrite a64_exec_h_putc_ubfx.
    cbn [a64_mem a64_set_pc a64_set_reg Nat.eqb]. exact Hok1. }
  assert (Hok3 : a64_uart_overwrite_ok (a64_mem s3)
    (a64_program_mem a64_uart_c_program rest)).
  { unfold s3. cbn [a64_mem a64_set_pc]. exact Hok2. }
  assert (Hs0 : (3 < 1000)%nat) by lia.
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_uart_c_program rest
      0%nat s (a64_ldr_w 14 24 6%N)
      Hk0 Hs0 eq_refl a64_decode_h_putc_ldr14
      Hpc0 Hok Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hs1 : (7 < 1000)%nat) by lia.
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_uart_c_program rest
      1%nat s1 (a64_ubfx false 14 14 5%N 1%N)
      Hk1 Hs1 eq_refl a64_decode_h_putc_ubfx
      Hpc1 Hok1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_putc_ubfx.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc. exact Hstate2. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_uart_base).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H24. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_uart_base).
  { unfold s2. rewrite a64_exec_h_putc_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s1. }
  assert (Hreg24_s3 : a64_reg s3 24 = a64_uart_base).
  { unfold s3. exact Hreg24_s2. }
  assert (Hreg14_s1 : a64_reg s1 14 = flag).
  { unfold s1, flag. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg14_s2 : a64_reg s2 14 = 0%N).
  { unfold s2. rewrite a64_exec_h_putc_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg14_s1. unfold flag. exact Hready. }
  assert (Hreg14_s2m :
    N.land (a64_reg s2 14) a64_mask32 = 0%N).
  { rewrite Hreg14_s2. apply N.land_0_l. }
  assert (Hs2 : (11 < 1000)%nat) by lia.
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_uart_nth_control a64_uart_c_program rest
      2%nat s2 (a64_cbnz_w 14 0x7FFFE%N)
      Hk2 Hs2 eq_refl a64_decode_h_putc_cbnz
      Hpc2 Hok2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw.
    rewrite a64_exec_h_putc_cbnz, Hreg14_s2m.
    assert (Hcond : N.eqb 0%N 0%N = true)
      by (apply N.eqb_eq; reflexivity).
    rewrite Hcond.
    change (a64_set_pc s2 (N.add (a64_pc s2) 4%N) = s3).
    rewrite Hpc2.
    assert (Hpc2f : N.of_nat (4 * 2)%nat = 8%N) by reflexivity.
    rewrite Hpc2f. cbn [N.add]. unfold s3. reflexivity. }
  assert (Hreg0_s1 : a64_reg s1 0 = a64_reg s 0).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg0_s2 : a64_reg s2 0 = a64_reg s 0).
  { unfold s2. rewrite a64_exec_h_putc_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg0_s1. }
  assert (Hreg0_s3 : a64_reg s3 0 = a64_reg s 0).
  { unfold s3. exact Hreg0_s2. }
  assert (Hreg30_s1 : a64_reg s1 30 = a64_reg s 30).
  { unfold s1. rewrite a64_exec_h_putc_ldr14.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg30_s2 : a64_reg s2 30 = a64_reg s 30).
  { unfold s2. rewrite a64_exec_h_putc_ubfx.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s1. }
  assert (Hreg30_s3 : a64_reg s3 30 = a64_reg s 30).
  { unfold s3. exact Hreg30_s2. }
  assert (Hstate4 : A64GuestStateOk bound tn L
    (a64_store_byte s3 a64_uart_base
      (N.land (a64_reg s3 0) 0xFF%N))).
  { apply (a64_guest_state_ok_store_uart bound tn L s3
      (N.land (a64_reg s3 0) 0xFF%N) Hb Hstate3). }
  assert (Hs3 : (15 < 1000)%nat) by lia.
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_uart_c_program rest
      3%nat s3 (a64_strb_w 0 24 0%N)
      Hk3 Hs3 eq_refl a64_decode_h_uartc_strb
      Hpc3 Hok3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    assert (Hpc3f : N.of_nat (4 * 3)%nat = 12%N) by reflexivity.
    rewrite Hpc3f.
    rewrite (a64_exec_h_uartc_strb s3 Hreg24_s3).
    cbn [N.add]. reflexivity. }
  assert (Hstate4' : A64GuestStateOk bound tn L s4).
  { unfold s4. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hhalt4' : a64_halted s4 = false).
  { unfold s4. cbn [a64_halted a64_set_pc].
    rewrite a64_store_byte_halted. exact Hhalt3. }
  assert (Hreg30_s4 : a64_reg s4 30 = a64_reg s 30).
  { unfold s4. cbn [a64_reg a64_set_pc].
    rewrite a64_store_byte_reg. exact Hreg30_s3. }
  assert (Hreg0_s4 : a64_reg s4 0 = a64_reg s 0).
  { unfold s4. cbn [a64_reg a64_set_pc].
    rewrite a64_store_byte_reg. exact Hreg0_s3. }
  assert (Hreg24_s4 : a64_reg s4 24 = a64_uart_base).
  { unfold s4. cbn [a64_reg a64_set_pc].
    rewrite a64_store_byte_reg. exact Hreg24_s3. }
  assert (Hok4 : a64_uart_overwrite_ok (a64_mem s4)
    (a64_program_mem a64_uart_c_program rest)).
  { intros a Ha. unfold s4. cbn [a64_mem a64_set_pc].
    rewrite (a64_store_byte_other s3 a64_uart_base
      (N.land (a64_reg s3 0) 0xFF%N) a Ha).
    exact (Hok3 a Ha). }
  assert (Hs4 : (19 < 1000)%nat) by lia.
  assert (Hfetch5 : a64_fetch_instr s4 = Some a64_ret).
  { rewrite (a64_fetch_instr_program_uart_nth_at s4
      a64_uart_c_program rest 4 a64_ret Hk4 Hs4 eq_refl
      Hpc4 Hok4).
    apply a64_decode_encode_ret. }
  assert (Hstep5 : a64_step s4 = s5).
  { rewrite (a64_step_of_fetch s4 a64_ret Hhalt4' Hfetch5).
    cbn [a64_is_control a64_exec].
    rewrite Hreg30_s4.
    unfold s5. reflexivity. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4'. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. exact Hhalt4'. }
  assert (Hreg0_s5 : a64_reg s5 0 = a64_reg s 0).
  { unfold s5. exact Hreg0_s4. }
  assert (Hreg24_s5 : a64_reg s5 24 = a64_uart_base).
  { unfold s5. exact Hreg24_s4. }
  assert (Hreg30_s5 : a64_reg s5 30 = a64_reg s 30).
  { unfold s5. exact Hreg30_s4. }
  assert (Hout4 : a64_out s4 =
    a64_out s ++ [N.land (a64_reg s 0) 0xFF%N]).
  { unfold s4. cbn [a64_out a64_set_pc].
    rewrite a64_store_byte_uart_out.
    assert (Ho3 : a64_out s3 = a64_out s).
    { unfold s3, s2, s1. reflexivity. }
    rewrite Ho3, Hreg0_s3. reflexivity. }
  assert (Hok5 : a64_uart_overwrite_ok (a64_mem s5)
    (a64_program_mem a64_uart_c_program rest)).
  { unfold s5. cbn [a64_mem a64_set_pc]. exact Hok4. }
  assert (Hreg29_s4 : a64_reg s4 29 = a64_reg s 29).
  { unfold s4. cbn [a64_reg a64_set_pc].
    rewrite a64_store_byte_reg.
    unfold s3, s2, s1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg29_s5 : a64_reg s5 29 = a64_reg s 29).
  { unfold s5. exact Hreg29_s4. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5.
    reflexivity. }
  assert (Hpres : forall (i : nat), i <> 14%nat ->
      a64_reg (a64_run 5%nat s) i = a64_reg s i).
  { intros i Hi.
    assert (Hp1 : a64_reg s1 i = a64_reg s i).
    { unfold s1. cbn [a64_reg a64_set_pc].
      rewrite a64_exec_h_putc_ldr14.
      apply a64_set_reg_other. exact Hi. }
    assert (Hp2 : a64_reg s2 i = a64_reg s i).
    { unfold s2. cbn [a64_reg a64_set_pc].
      rewrite a64_exec_h_putc_ubfx.
      rewrite (a64_set_reg_other s1 14 _ i Hi). exact Hp1. }
    assert (Hp3 : a64_reg s3 i = a64_reg s i).
    { unfold s3. cbn [a64_reg a64_set_pc]. exact Hp2. }
    assert (Hp4 : a64_reg s4 i = a64_reg s i).
    { unfold s4. cbn [a64_reg a64_set_pc].
      rewrite a64_store_byte_reg. exact Hp3. }
    assert (Hp5 : a64_reg s5 i = a64_reg s i).
    { unfold s5. cbn [a64_reg a64_set_pc]. exact Hp4. }
    rewrite Hrun5. exact Hp5. }
  unfold flag, v in *.
  rewrite Hrun5.
  split.
  { unfold s5. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { exact Hhalt5. }
  split.
  { unfold s5. exact Hout4. }
  split.
  { exact Hok5. }
  split.
  { exact Hreg0_s5. }
  split.
  { exact Hreg24_s5. }
  split.
  { exact Hreg29_s5. }
  split.
  { exact Hreg30_s5. }
  { intros i Hi. rewrite <- Hrun5. exact (Hpres i Hi). }
Qed.

Lemma a64_program_bytes_app :
  forall a b,
    a64_program_bytes (a ++ b) =
    a64_program_bytes a ++ a64_program_bytes b.
Proof.
  intros a b. induction a as [|i a IH].
  - reflexivity.
  - change (a64_encode i ++ a64_program_bytes (a ++ b) =
      (a64_encode i ++ a64_program_bytes a) ++ a64_program_bytes b).
    rewrite IH, app_assoc. reflexivity.
Qed.

Lemma a64_program_mem_app :
  forall a b rest,
    a64_program_mem (a ++ b) rest =
    a64_program_mem a (a64_program_bytes b ++ rest).
Proof.
  intros a b rest.
  unfold a64_program_mem.
  rewrite a64_program_bytes_app, app_assoc.
  reflexivity.
Qed.

Definition a64_esc_br_code : list A64Instr :=
  [a64_mov_x_reg 29 30;
   a64_movz_w 0 0x1B%N 0%nat;
   a64_bl 0x3FFFFF9%N;
   a64_movz_w 0 0x5B%N 0%nat;
   a64_bl 0x3FFFFF7%N;
   a64_br 29].

Definition a64_esc_br_program : list A64Instr :=
  a64_uart_c_program ++ a64_esc_br_code.

Lemma a64_decode_h_esc_mov_x :
  a64_decode_word (a64_word (a64_mov_x_reg 29 30)) =
  Some (a64_mov_x_reg 29 30).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_esc_movz1b :
  a64_decode_word (a64_word (a64_movz_w 0 0x1B%N 0%nat)) =
  Some (a64_movz_w 0 0x1B%N 0%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_esc_bl1 :
  a64_decode_word (a64_word (a64_bl 0x3FFFFF9%N)) =
  Some (a64_bl 0x3FFFFF9%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_esc_movz5b :
  a64_decode_word (a64_word (a64_movz_w 0 0x5B%N 0%nat)) =
  Some (a64_movz_w 0 0x5B%N 0%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_esc_bl2 :
  a64_decode_word (a64_word (a64_bl 0x3FFFFF7%N)) =
  Some (a64_bl 0x3FFFFF7%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_h_esc_br :
  a64_decode_word (a64_word (a64_br 29)) =
  Some (a64_br 29).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_esc_bl1 :
  a64_rel_target 28%N 0x3FFFFF9%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_h_esc_bl2 :
  a64_rel_target 36%N 0x3FFFFF7%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_shift_imm16_1b_hw0 :
  a64_shift_imm16 0x1B%N 0%nat a64_mask32 = 0x1B%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_shift_imm16_5b_hw0 :
  a64_shift_imm16 0x5B%N 0%nat a64_mask32 = 0x5B%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_h_esc_mov_x :
  forall s,
    a64_exec (a64_mov_x_reg 29 30) s =
    a64_set_reg s 29 (N.land (a64_reg s 30) a64_mask64).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_esc_movz1b :
  forall s,
    a64_exec (a64_movz_w 0 0x1B%N 0%nat) s =
    a64_set_reg s 0 (a64_shift_imm16 0x1B%N 0%nat a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_esc_movz5b :
  forall s,
    a64_exec (a64_movz_w 0 0x5B%N 0%nat) s =
    a64_set_reg s 0 (a64_shift_imm16 0x5B%N 0%nat a64_mask32).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_esc_bl1 :
  forall s,
    a64_exec (a64_bl 0x3FFFFF9%N) s =
    a64_set_pc
      (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
      (a64_rel_target (a64_pc s) 0x3FFFFF9%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_esc_bl2 :
  forall s,
    a64_exec (a64_bl 0x3FFFFF7%N) s =
    a64_set_pc
      (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
      (a64_rel_target (a64_pc s) 0x3FFFFF7%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_h_esc_br :
  forall s,
    a64_exec (a64_br 29) s = a64_set_pc s (a64_reg s 29).
Proof. intros. reflexivity. Qed.

Lemma a64_run_esc_br_to_call1 :
  forall bound tn L s rest,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 20%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_esc_br_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_pc (a64_run 3%nat s) = 0%N /\
    A64GuestStateOk bound tn L (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_uart_overwrite_ok (a64_mem (a64_run 3%nat s))
      (a64_program_mem a64_esc_br_program rest) /\
    a64_mem (a64_run 3%nat s) = a64_mem s /\
    a64_out (a64_run 3%nat s) = a64_out s /\
    a64_reg (a64_run 3%nat s) 29 =
      N.land (a64_reg s 30) a64_mask64 /\
    a64_reg (a64_run 3%nat s) 30 = 32%N /\
    a64_reg (a64_run 3%nat s) 0 = 0x1B%N /\
    a64_reg (a64_run 3%nat s) 24 = a64_uart_base.
Proof.
  intros bound tn L s rest Hb Hstate Hpc Hok Hhalt H24.
  set (s1 := a64_set_pc
    (a64_exec (a64_mov_x_reg 29 30) s) 24%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_movz_w 0 0x1B%N 0%nat) s1) 28%N).
  set (s3 := a64_set_pc (a64_set_reg s2 30 32%N) 0%N).
  assert (Hk5 : (5 < length a64_esc_br_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_esc_br_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_esc_br_program)%nat) by (simpl; lia).
  assert (Hpc5 : a64_pc s = N.of_nat (4 * 5)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc6 : a64_pc s1 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s2 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_esc_mov_x. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_h_esc_movz1b. exact Hhalt1. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_esc_br_program rest
      5%nat s (a64_mov_x_reg 29 30)
      Hk5 ltac:(lia) eq_refl a64_decode_h_esc_mov_x
      Hpc5 Hok Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_esc_br_program rest
      6%nat s1 (a64_movz_w 0 0x1B%N 0%nat)
      Hk6 ltac:(lia) eq_refl a64_decode_h_esc_movz1b
      Hpc6 Hok Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_esc_mov_x.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_h_esc_movz1b.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hmem1 : a64_mem s1 = a64_mem s).
  { unfold s1. cbn [a64_mem a64_set_pc a64_exec a64_set_reg]. reflexivity. }
  assert (Hmem2 : a64_mem s2 = a64_mem s).
  { unfold s2. cbn [a64_mem a64_set_pc a64_exec a64_set_reg]. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_mem s).
  { unfold s3. cbn [a64_mem a64_set_pc a64_set_reg]. exact Hmem2. }
  assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1)
    (a64_program_mem a64_esc_br_program rest)).
  { intros a Ha. rewrite Hmem1. exact (Hok a Ha). }
  assert (Hok2 : a64_uart_overwrite_ok (a64_mem s2)
    (a64_program_mem a64_esc_br_program rest)).
  { intros a Ha. rewrite Hmem2. exact (Hok a Ha). }
  assert (Hok3 : a64_uart_overwrite_ok (a64_mem s3)
    (a64_program_mem a64_esc_br_program rest)).
  { intros a Ha. rewrite Hmem3. exact (Hok a Ha). }
  assert (Hreg29_s1 : a64_reg s1 29 =
    N.land (a64_reg s 30) a64_mask64).
  { unfold s1. rewrite a64_exec_h_esc_mov_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg29_s2 : a64_reg s2 29 =
    N.land (a64_reg s 30) a64_mask64).
  { unfold s2. rewrite a64_exec_h_esc_movz1b.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg29_s1. }
  assert (Hreg29_s3 : a64_reg s3 29 =
    N.land (a64_reg s 30) a64_mask64).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg29_s2. }
  assert (Hreg0_s1 : a64_reg s1 0 = a64_reg s 0).
  { unfold s1. rewrite a64_exec_h_esc_mov_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg0_s2 : a64_reg s2 0 = 0x1B%N).
  { unfold s2. rewrite a64_exec_h_esc_movz1b.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite a64_shift_imm16_1b_hw0. reflexivity. }
  assert (Hreg0_s3 : a64_reg s3 0 = 0x1B%N).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s2. }
  assert (Hreg30_s1 : a64_reg s1 30 = a64_reg s 30).
  { unfold s1. rewrite a64_exec_h_esc_mov_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg30_s2 : a64_reg s2 30 = a64_reg s 30).
  { unfold s2. rewrite a64_exec_h_esc_movz1b.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s1. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_uart_base).
  { unfold s1. rewrite a64_exec_h_esc_mov_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H24. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_uart_base).
  { unfold s2. rewrite a64_exec_h_esc_movz1b.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s1. }
  assert (Hreg24_s3 : a64_reg s3 24 = a64_uart_base).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg24_s2. }
  assert (Hreg30_s3 : a64_reg s3 30 = 32%N).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_uart_nth_control a64_esc_br_program rest
      7%nat s2 (a64_bl 0x3FFFFF9%N)
      Hk7 ltac:(lia) eq_refl a64_decode_h_esc_bl1
      Hpc7 Hok2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. rewrite a64_exec_h_esc_bl1, Hpc7.
    assert (Hpc7f : N.of_nat (4 * 7)%nat = 28%N) by reflexivity.
    rewrite Hpc7f, a64_rel_target_h_esc_bl1.
    cbn [N.add]. unfold s3. reflexivity. }
  assert (Ho1 : a64_out s1 = a64_out s).
  { unfold s1. rewrite a64_exec_h_esc_mov_x. reflexivity. }
  assert (Ho2 : a64_out s2 = a64_out s).
  { unfold s2. rewrite a64_exec_h_esc_movz1b.
    change (a64_out s1 = a64_out s). exact Ho1. }
  assert (Ho3 : a64_out s3 = a64_out s).
  { unfold s3. change (a64_out s2 = a64_out s). exact Ho2. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3. reflexivity. }
  rewrite Hrun3.
  split.
  { unfold s3. reflexivity. }
  split.
  { exact Hstate3. }
  split.
  { exact Hhalt3. }
  split.
  { exact Hok3. }
  split.
  { exact Hmem3. }
  split.
  { exact Ho3. }
  split.
  { exact Hreg29_s3. }
  split.
  { exact Hreg30_s3. }
  split.
  { exact Hreg0_s3. }
  { exact Hreg24_s3. }
Qed.

Lemma a64_run_esc_br_between_calls :
  forall bound tn L s rest,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 32%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_esc_br_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_pc (a64_run 2%nat s) = 0%N /\
    A64GuestStateOk bound tn L (a64_run 2%nat s) /\
    a64_halted (a64_run 2%nat s) = false /\
    a64_uart_overwrite_ok (a64_mem (a64_run 2%nat s))
      (a64_program_mem a64_esc_br_program rest) /\
    a64_mem (a64_run 2%nat s) = a64_mem s /\
    a64_out (a64_run 2%nat s) = a64_out s /\
    a64_reg (a64_run 2%nat s) 30 = 40%N /\
    a64_reg (a64_run 2%nat s) 29 = a64_reg s 29 /\
    a64_reg (a64_run 2%nat s) 0 = 0x5B%N /\
    a64_reg (a64_run 2%nat s) 24 = a64_uart_base.
Proof.
  intros bound tn L s rest Hstate Hpc Hok Hhalt H24.
  set (s1 := a64_set_pc
    (a64_exec (a64_movz_w 0 0x5B%N 0%nat) s) 36%N).
  set (s2 := a64_set_pc (a64_set_reg s1 30 40%N) 0%N).
  assert (Hk8 : (8 < length a64_esc_br_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_esc_br_program)%nat) by (simpl; lia).
  assert (Hpc8 : a64_pc s = N.of_nat (4 * 8)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc9 : a64_pc s1 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_h_esc_movz5b. exact Hhalt. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_esc_br_program rest
      8%nat s (a64_movz_w 0 0x5B%N 0%nat)
      Hk8 ltac:(lia) eq_refl a64_decode_h_esc_movz5b
      Hpc8 Hok Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_h_esc_movz5b.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. exact Hhalt1. }
  assert (Hmem1 : a64_mem s1 = a64_mem s).
  { unfold s1. cbn [a64_mem a64_set_pc a64_exec a64_set_reg]. reflexivity. }
  assert (Hmem2 : a64_mem s2 = a64_mem s).
  { unfold s2. cbn [a64_mem a64_set_pc a64_set_reg]. exact Hmem1. }
  assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1)
    (a64_program_mem a64_esc_br_program rest)).
  { intros a Ha. rewrite Hmem1. exact (Hok a Ha). }
  assert (Hok2 : a64_uart_overwrite_ok (a64_mem s2)
    (a64_program_mem a64_esc_br_program rest)).
  { intros a Ha. rewrite Hmem2. exact (Hok a Ha). }
  assert (Hreg0_s1 : a64_reg s1 0 = 0x5B%N).
  { unfold s1. rewrite a64_exec_h_esc_movz5b.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite a64_shift_imm16_5b_hw0. reflexivity. }
  assert (Hreg0_s2 : a64_reg s2 0 = 0x5B%N).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s1. }
  assert (Hreg29_s1 : a64_reg s1 29 = a64_reg s 29).
  { unfold s1. rewrite a64_exec_h_esc_movz5b.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg29_s2 : a64_reg s2 29 = a64_reg s 29).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg29_s1. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_uart_base).
  { unfold s1. rewrite a64_exec_h_esc_movz5b.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H24. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_uart_base).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg24_s1. }
  assert (Hreg30_s2 : a64_reg s2 30 = 40%N).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_uart_nth_control a64_esc_br_program rest
      9%nat s1 (a64_bl 0x3FFFFF7%N)
      Hk9 ltac:(lia) eq_refl a64_decode_h_esc_bl2
      Hpc9 Hok1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. rewrite a64_exec_h_esc_bl2, Hpc9.
    assert (Hpc9f : N.of_nat (4 * 9)%nat = 36%N) by reflexivity.
    rewrite Hpc9f, a64_rel_target_h_esc_bl2.
    cbn [N.add]. unfold s2. reflexivity. }
  assert (Ho1 : a64_out s1 = a64_out s).
  { unfold s1. rewrite a64_exec_h_esc_movz5b. reflexivity. }
  assert (Ho2 : a64_out s2 = a64_out s).
  { unfold s2. change (a64_out s1 = a64_out s). exact Ho1. }
  assert (Hrun2 : a64_run 2%nat s = s2).
  { change (a64_step (a64_step s) = s2).
    rewrite Hstep1, Hstep2. reflexivity. }
  rewrite Hrun2.
  split.
  { unfold s2. reflexivity. }
  split.
  { exact Hstate2. }
  split.
  { exact Hhalt2. }
  split.
  { exact Hok2. }
  split.
  { exact Hmem2. }
  split.
  { exact Ho2. }
  split.
  { exact Hreg30_s2. }
  split.
  { exact Hreg29_s2. }
  split.
  { exact Hreg0_s2. }
  { exact Hreg24_s2. }
Qed.

Lemma a64_run_esc_br_total_split :
  forall s,
    a64_run 16%nat s =
    a64_step
      (a64_run 5%nat
        (a64_run 2%nat
          (a64_run 5%nat (a64_run 3%nat s)))).
Proof.
  intro s.
  replace 16%nat with (3 + 5 + 2 + 5 + 1)%nat by lia.
  repeat rewrite a64_run_add.
  reflexivity.
Qed.

Lemma a64_run_esc_br_after_call1 :
  forall bound tn L s rest,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 20%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_esc_br_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 8%nat s) = 32%N /\
    A64GuestStateOk bound tn L (a64_run 8%nat s) /\
    a64_halted (a64_run 8%nat s) = false /\
    a64_uart_overwrite_ok (a64_mem (a64_run 8%nat s))
      (a64_program_mem a64_esc_br_program rest) /\
    a64_out (a64_run 8%nat s) = a64_out s ++ [0x1B%N] /\
    a64_reg (a64_run 8%nat s) 29 =
      N.land (a64_reg s 30) a64_mask64 /\
    a64_reg (a64_run 8%nat s) 30 = 32%N /\
    a64_reg (a64_run 8%nat s) 24 = a64_uart_base /\
    a64_ubfx_val false
      (N.land
        (a64_mem (a64_run 8%nat s)
          (a64_offset_addr (a64_reg (a64_run 8%nat s) 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N.
Proof.
  intros bound tn L s rest Hb Hstate Hpc Hok Hhalt H24 Hready.
  set (restU := a64_program_bytes a64_esc_br_code ++ rest).
  pose proof (a64_run_esc_br_to_call1 bound tn L s rest
    Hb Hstate Hpc Hok Hhalt H24) as Hpre.
  destruct Hpre as (HpcA & HstateA & HhaltA & HokA & HmemA & HoutA &
    Hreg29A & Hreg30A & Hreg0A & Hreg24A).
  set (sA := a64_run 3%nat s) in *.
  assert (HreadyA : a64_ubfx_val false
    (N.land
      (a64_mem sA (a64_offset_addr (a64_reg sA 24) 6%N))
      a64_mask32) 5%N 1%N = 0%N).
  { rewrite HmemA, Hreg24A, <- H24. exact Hready. }
  assert (HokUA : a64_uart_overwrite_ok (a64_mem sA)
    (a64_program_mem a64_uart_c_program restU)).
  { unfold restU. unfold a64_esc_br_program in HokA.
    rewrite a64_program_mem_app in HokA. exact HokA. }
  pose proof (a64_run_uart_c_program bound tn L sA restU
    Hb HstateA HpcA HokUA HhaltA Hreg24A HreadyA) as Hcall1.
  destruct Hcall1 as (HpcBret & HstateB & HhaltB & HoutB &
    HokB_uart & Hreg0B & Hreg24B & Hreg29B & Hreg30B & HpresB).
  set (sB := a64_run 5%nat sA) in *.
  assert (HpcB : a64_pc sB = 32%N).
  { rewrite HpcBret, Hreg30A. reflexivity. }
  assert (Hland1b : N.land 0x1B%N 0xFF%N = 0x1B%N)
    by (vm_compute; reflexivity).
  assert (HoutB1 : a64_out sB = a64_out s ++ [0x1B%N]).
  { rewrite HoutB, HoutA, Hreg0A, Hland1b. reflexivity. }
  assert (HokBfull : a64_uart_overwrite_ok (a64_mem sB)
    (a64_program_mem a64_esc_br_program rest)).
  { unfold restU in HokB_uart.
    rewrite <- a64_program_mem_app in HokB_uart.
    unfold a64_esc_br_program. exact HokB_uart. }
  assert (Hreg29Bval : a64_reg sB 29 =
    N.land (a64_reg s 30) a64_mask64).
  { rewrite Hreg29B, Hreg29A. reflexivity. }
  assert (Hreg30Bval : a64_reg sB 30 = 32%N).
  { rewrite Hreg30B, Hreg30A. reflexivity. }
  assert (Hstatus_neq : a64_offset_addr a64_uart_base 6%N <> 0x09000000%N).
  { intro H. vm_compute in H. discriminate H. }
  assert (Hstatus_mem :
    a64_mem sB (a64_offset_addr a64_uart_base 6%N) =
    a64_mem sA (a64_offset_addr a64_uart_base 6%N)).
  { transitivity
      (a64_program_mem a64_uart_c_program restU
        (a64_offset_addr a64_uart_base 6%N)).
    - apply HokB_uart. exact Hstatus_neq.
    - symmetry. apply HokUA. exact Hstatus_neq. }
  assert (HreadyB : a64_ubfx_val false
    (N.land
      (a64_mem sB (a64_offset_addr (a64_reg sB 24) 6%N))
      a64_mask32) 5%N 1%N = 0%N).
  { rewrite Hreg24B, Hstatus_mem.
    rewrite <- Hreg24A. exact HreadyA. }
  assert (Hrun8 : a64_run 8%nat s = sB).
  { unfold sB, sA. replace 8%nat with (3 + 5)%nat by lia.
    rewrite a64_run_add. reflexivity. }
  rewrite Hrun8.
  split.
  { exact HpcB. }
  split.
  { exact HstateB. }
  split.
  { exact HhaltB. }
  split.
  { exact HokBfull. }
  split.
  { exact HoutB1. }
  split.
  { exact Hreg29Bval. }
  split.
  { exact Hreg30Bval. }
  split.
  { exact Hreg24B. }
  { exact HreadyB. }
Qed.

Lemma a64_run_esc_br_second_call :
  forall bound tn L s rest,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 32%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_esc_br_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 7%nat s) = 40%N /\
    A64GuestStateOk bound tn L (a64_run 7%nat s) /\
    a64_halted (a64_run 7%nat s) = false /\
    a64_uart_overwrite_ok (a64_mem (a64_run 7%nat s))
      (a64_program_mem a64_esc_br_program rest) /\
    a64_out (a64_run 7%nat s) = a64_out s ++ [0x5B%N] /\
    a64_reg (a64_run 7%nat s) 29 = a64_reg s 29 /\
    a64_reg (a64_run 7%nat s) 30 = 40%N /\
    a64_reg (a64_run 7%nat s) 24 = a64_uart_base.
Proof.
  intros bound tn L s rest Hb Hstate Hpc Hok Hhalt H24 Hready.
  set (restU := a64_program_bytes a64_esc_br_code ++ rest).
  pose proof (a64_run_esc_br_between_calls bound tn L s rest
    Hstate Hpc Hok Hhalt H24) as Hmid.
  destruct Hmid as (HpcC & HstateC & HhaltC & HokCfull & HmemC &
    HoutC & Hreg30C & Hreg29C & Hreg0C & Hreg24C).
  set (sC := a64_run 2%nat s) in *.
  assert (HreadyC : a64_ubfx_val false
    (N.land
      (a64_mem sC (a64_offset_addr (a64_reg sC 24) 6%N))
      a64_mask32) 5%N 1%N = 0%N).
  { rewrite HmemC, Hreg24C, <- H24. exact Hready. }
  assert (HokUC : a64_uart_overwrite_ok (a64_mem sC)
    (a64_program_mem a64_uart_c_program restU)).
  { unfold restU. unfold a64_esc_br_program in HokCfull.
    rewrite a64_program_mem_app in HokCfull. exact HokCfull. }
  pose proof (a64_run_uart_c_program bound tn L sC restU
    Hb HstateC HpcC HokUC HhaltC Hreg24C HreadyC) as Hcall2.
  destruct Hcall2 as (HpcDret & HstateD & HhaltD & HoutD &
    HokD_uart & Hreg0D & Hreg24D & Hreg29D & Hreg30D & HpresD).
  set (sD := a64_run 5%nat sC) in *.
  assert (HpcD : a64_pc sD = 40%N).
  { rewrite HpcDret, Hreg30C. reflexivity. }
  assert (Hland5b : N.land 0x5B%N 0xFF%N = 0x5B%N)
    by (vm_compute; reflexivity).
  assert (HoutDfinal : a64_out sD = a64_out s ++ [0x5B%N]).
  { rewrite HoutD, HoutC, Hreg0C, Hland5b. reflexivity. }
  assert (HokDfull : a64_uart_overwrite_ok (a64_mem sD)
    (a64_program_mem a64_esc_br_program rest)).
  { unfold restU in HokD_uart.
    rewrite <- a64_program_mem_app in HokD_uart.
    unfold a64_esc_br_program. exact HokD_uart. }
  assert (Hreg29Dval : a64_reg sD 29 = a64_reg s 29).
  { rewrite Hreg29D, Hreg29C. reflexivity. }
  assert (Hrun7 : a64_run 7%nat s = sD).
  { unfold sD, sC. replace 7%nat with (2 + 5)%nat by lia.
    rewrite a64_run_add. reflexivity. }
  rewrite Hrun7.
  split.
  { exact HpcD. }
  split.
  { exact HstateD. }
  split.
  { exact HhaltD. }
  split.
  { exact HokDfull. }
  split.
  { exact HoutDfinal. }
  split.
  { exact Hreg29Dval. }
  split.
  { rewrite Hreg30D, Hreg30C. reflexivity. }
  { exact Hreg24D. }
Qed.

Lemma a64_run_esc_br_final_step :
  forall bound tn L s rest ret,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 40%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_esc_br_program rest) ->
    a64_halted s = false ->
    a64_reg s 29 = ret ->
    a64_pc (a64_step s) = ret /\
    A64GuestStateOk bound tn L (a64_step s) /\
    a64_halted (a64_step s) = false /\
    a64_out (a64_step s) = a64_out s /\
    a64_uart_overwrite_ok (a64_mem (a64_step s))
      (a64_program_mem a64_esc_br_program rest) /\
    a64_reg (a64_step s) 29 = ret /\
    a64_reg (a64_step s) 24 = a64_reg s 24.
Proof.
  intros bound tn L s rest ret Hstate Hpc Hok Hhalt Hret.
  assert (Hk10 : (10 < length a64_esc_br_program)%nat) by (simpl; lia).
  assert (Hs10 : (4 * 10 + 3 < 1000)%nat) by lia.
  assert (Hpc10 : a64_pc s = N.of_nat (4 * 10)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hstep : a64_step s = a64_set_pc s (a64_reg s 29)).
  { pose proof (a64_step_program_uart_nth_control a64_esc_br_program rest
      10%nat s (a64_br 29)
      Hk10 Hs10 eq_refl a64_decode_h_esc_br
      Hpc10 Hok Hhalt eq_refl) as Hraw.
    rewrite Hraw, a64_exec_h_esc_br. reflexivity. }
  rewrite Hstep.
  split.
  { cbn [a64_pc a64_set_pc]. exact Hret. }
  split.
  { apply a64_guest_state_ok_set_pc. exact Hstate. }
  split.
  { exact Hhalt. }
  split.
  { reflexivity. }
  split.
  { intros a Ha. cbn [a64_mem a64_set_pc]. exact (Hok a Ha). }
  split.
  { cbn [a64_reg a64_set_pc]. exact Hret. }
  { cbn [a64_reg a64_set_pc]. reflexivity. }
Qed.

Lemma a64_run_esc_br_program :
  forall bound tn L s rest,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 20%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_esc_br_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_step (a64_run 7%nat (a64_run 8%nat s))) = N.land (a64_reg s 30) a64_mask64 /\
    A64GuestStateOk bound tn L (a64_step (a64_run 7%nat (a64_run 8%nat s))) /\
    a64_halted (a64_step (a64_run 7%nat (a64_run 8%nat s))) = false /\
    a64_out (a64_step (a64_run 7%nat (a64_run 8%nat s))) =
      a64_out s ++ [0x1B%N; 0x5B%N] /\
    a64_uart_overwrite_ok (a64_mem (a64_step (a64_run 7%nat (a64_run 8%nat s))))
      (a64_program_mem a64_esc_br_program rest) /\
    a64_reg (a64_step (a64_run 7%nat (a64_run 8%nat s))) 29 =
      N.land (a64_reg s 30) a64_mask64 /\
    a64_reg (a64_step (a64_run 7%nat (a64_run 8%nat s))) 24 = a64_uart_base.
Proof.
  intros bound tn L s rest Hb Hstate Hpc Hok Hhalt H24 Hready.
  pose proof (a64_run_esc_br_after_call1 bound tn L s rest
    Hb Hstate Hpc Hok Hhalt H24 Hready) as Hfirst.
  destruct Hfirst as (Hpc8 & Hstate8 & Hhalt8 & Hok8 & Hout8 &
    Hreg29_8 & Hreg30_8 & Hreg24_8 & Hready8).
  pose proof (a64_run_esc_br_second_call bound tn L
    (a64_run 8%nat s) rest
    Hb Hstate8 Hpc8 Hok8 Hhalt8 Hreg24_8 Hready8) as Hsecond.
  destruct Hsecond as (Hpc7 & Hstate7 & Hhalt7 & Hok7 & Hout7 &
    Hreg29_7 & Hreg30_7 & Hreg24_7).
  assert (Hret :
    a64_reg (a64_run 7%nat (a64_run 8%nat s)) 29 =
    N.land (a64_reg s 30) a64_mask64).
  { rewrite Hreg29_7, Hreg29_8. reflexivity. }
  pose proof (a64_run_esc_br_final_step bound tn L
    (a64_run 7%nat (a64_run 8%nat s)) rest
    (N.land (a64_reg s 30) a64_mask64)
    Hstate7 Hpc7 Hok7 Hhalt7 Hret) as Hfinal.
  destruct Hfinal as (HpcE & HstateE & HhaltE & HoutE & HokE &
    Hreg29E & Hreg24E).
  split.
  { exact HpcE. }
  split.
  { exact HstateE. }
  split.
  { exact HhaltE. }
  split.
  { rewrite HoutE, Hout7, Hout8.
    rewrite <- app_assoc. reflexivity. }
  split.
  { exact HokE. }
  split.
  { exact Hreg29E. }
  { rewrite Hreg24E, Hreg24_7. reflexivity. }
Qed.

Lemma a64_run_esc_br_16_eq :
  forall s,
    a64_run 16%nat s =
    a64_step (a64_run 7%nat (a64_run 8%nat s)).
Proof.
  intro s.
  assert (H16 : a64_run 16%nat s =
    a64_step (a64_run 15%nat s)).
  { exact (a64_run_step 15 s). }
  assert (H15 : a64_run 15%nat s =
    a64_run 7%nat (a64_run 8%nat s)).
  { exact (a64_run_add 8 7 s). }
  exact (eq_trans H16 (f_equal a64_step H15)).
Qed.

Lemma a64_run_esc_br_program_16 :
  forall bound tn L s rest,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 20%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_esc_br_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 16%nat s) = N.land (a64_reg s 30) a64_mask64 /\
    A64GuestStateOk bound tn L (a64_run 16%nat s) /\
    a64_halted (a64_run 16%nat s) = false /\
    a64_out (a64_run 16%nat s) =
      a64_out s ++ [0x1B%N; 0x5B%N] /\
    a64_uart_overwrite_ok (a64_mem (a64_run 16%nat s))
      (a64_program_mem a64_esc_br_program rest) /\
    a64_reg (a64_run 16%nat s) 29 =
      N.land (a64_reg s 30) a64_mask64 /\
    a64_reg (a64_run 16%nat s) 24 = a64_uart_base.
Proof.
  intros bound tn L s rest Hb Hstate Hpc Hok Hhalt H24 Hready.
  pose proof (a64_run_esc_br_program bound tn L s rest
    Hb Hstate Hpc Hok Hhalt H24 Hready) as Hmain.
  rewrite (a64_run_esc_br_16_eq s).
  exact Hmain.
Qed.

Definition a64_vga2ansi_value (v : N) : N :=
  let b1 :=
    a64_shift_val false a64_shift_lsl
      (a64_ubfx_val false v 1%N 1%N) 1%N in
  let b0 :=
    a64_shift_val false a64_shift_lsl
      (a64_ubfx_val false v 0%N 1%N) 2%N in
  let t :=
    a64_logic_eval a64_op_orr
      (N.land b1 a64_mask32) (N.land b0 a64_mask32) in
  let b2 := a64_ubfx_val false v 2%N 1%N in
  a64_logic_eval a64_op_orr
    (N.land t a64_mask32) (N.land b2 a64_mask32).

Definition a64_vga2ansi_program : list A64Instr :=
  [a64_ubfx false 4 2 1%N 1%N;
   a64_shift_imm false a64_shift_lsl 4 4 1%N;
   a64_ubfx false 5 2 0%N 1%N;
   a64_shift_imm false a64_shift_lsl 5 5 2%N;
   a64_logic_reg false a64_op_orr 4 4 5;
   a64_ubfx false 5 2 2%N 1%N;
   a64_logic_reg false a64_op_orr 2 4 5;
   a64_ret].

Lemma a64_decode_vga2ansi0 :
  a64_decode_word (a64_word (a64_ubfx false 4 2 1%N 1%N)) =
  Some (a64_ubfx false 4 2 1%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_vga2ansi1 :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsl 4 4 1%N)) =
  Some (a64_shift_imm false a64_shift_lsl 4 4 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_vga2ansi2 :
  a64_decode_word (a64_word (a64_ubfx false 5 2 0%N 1%N)) =
  Some (a64_ubfx false 5 2 0%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_vga2ansi3 :
  a64_decode_word
    (a64_word (a64_shift_imm false a64_shift_lsl 5 5 2%N)) =
  Some (a64_shift_imm false a64_shift_lsl 5 5 2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_vga2ansi4 :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_orr 4 4 5)) =
  Some (a64_logic_reg false a64_op_orr 4 4 5).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_vga2ansi5 :
  a64_decode_word (a64_word (a64_ubfx false 5 2 2%N 1%N)) =
  Some (a64_ubfx false 5 2 2%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_vga2ansi6 :
  a64_decode_word
    (a64_word (a64_logic_reg false a64_op_orr 2 4 5)) =
  Some (a64_logic_reg false a64_op_orr 2 4 5).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_vga2ansi0 :
  forall s,
    a64_exec (a64_ubfx false 4 2 1%N 1%N) s =
    a64_set_reg s 4
      (a64_ubfx_val false (a64_reg s 2) 1%N 1%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_vga2ansi1 :
  forall s,
    a64_exec (a64_shift_imm false a64_shift_lsl 4 4 1%N) s =
    a64_set_reg s 4
      (a64_shift_val false a64_shift_lsl (a64_reg s 4) 1%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_vga2ansi2 :
  forall s,
    a64_exec (a64_ubfx false 5 2 0%N 1%N) s =
    a64_set_reg s 5
      (a64_ubfx_val false (a64_reg s 2) 0%N 1%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_vga2ansi3 :
  forall s,
    a64_exec (a64_shift_imm false a64_shift_lsl 5 5 2%N) s =
    a64_set_reg s 5
      (a64_shift_val false a64_shift_lsl (a64_reg s 5) 2%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_vga2ansi4 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 4 4 5) s =
    a64_set_reg s 4
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 4) a64_mask32)
        (N.land (a64_reg s 5) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_exec_vga2ansi5 :
  forall s,
    a64_exec (a64_ubfx false 5 2 2%N 1%N) s =
    a64_set_reg s 5
      (a64_ubfx_val false (a64_reg s 2) 2%N 1%N).
Proof. intros. reflexivity. Qed.

Lemma a64_exec_vga2ansi6 :
  forall s,
    a64_exec (a64_logic_reg false a64_op_orr 2 4 5) s =
    a64_set_reg s 2
      (a64_logic_eval a64_op_orr
        (N.land (a64_reg s 4) a64_mask32)
        (N.land (a64_reg s 5) a64_mask32)).
Proof.
  intros. unfold a64_exec. cbn zeta.
  cbn [Nat.eqb a64_width_mask]. reflexivity.
Qed.

Lemma a64_run_vga2ansi_program :
  forall bound tn L s rest,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_vga2ansi_program rest ->
    a64_halted s = false ->
    a64_pc (a64_run 8%nat s) = a64_reg s 30 /\
    A64GuestStateOk bound tn L (a64_run 8%nat s) /\
    a64_reg (a64_run 8%nat s) 2 =
      a64_vga2ansi_value (a64_reg s 2) /\
    a64_halted (a64_run 8%nat s) = false /\
    a64_mem (a64_run 8%nat s) = a64_mem s /\
    a64_out (a64_run 8%nat s) = a64_out s /\
    a64_reg (a64_run 8%nat s) 30 = a64_reg s 30 /\
    (forall (i : nat), i <> 2%nat -> i <> 4%nat -> i <> 5%nat ->
      a64_reg (a64_run 8%nat s) i = a64_reg s i).
Proof.
  intros bound tn L s rest Hstate Hpc Hmem Hhalt.
  set (s1 := a64_set_pc
    (a64_exec (a64_ubfx false 4 2 1%N 1%N) s) 4%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsl 4 4 1%N) s1) 8%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_ubfx false 5 2 0%N 1%N) s2) 12%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_shift_imm false a64_shift_lsl 5 5 2%N) s3) 16%N).
  set (s5 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 4 4 5) s4) 20%N).
  set (s6 := a64_set_pc
    (a64_exec (a64_ubfx false 5 2 2%N 1%N) s5) 24%N).
  set (s7 := a64_set_pc
    (a64_exec (a64_logic_reg false a64_op_orr 2 4 5) s6) 28%N).
  set (s8 := a64_set_pc s7 (a64_reg s 30)).
  assert (Hk0 : (0 < length a64_vga2ansi_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_vga2ansi_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_vga2ansi_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_vga2ansi_program)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_vga2ansi_program)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_vga2ansi_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_vga2ansi_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_vga2ansi_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hpc3 : a64_pc s3 = N.of_nat (4 * 3)%nat) by reflexivity.
  assert (Hpc4 : a64_pc s4 = N.of_nat (4 * 4)%nat) by reflexivity.
  assert (Hpc5 : a64_pc s5 = N.of_nat (4 * 5)%nat) by reflexivity.
  assert (Hpc6 : a64_pc s6 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s7 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_vga2ansi0. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_vga2ansi1. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_vga2ansi2. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_vga2ansi3. exact Hhalt3. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. rewrite a64_exec_vga2ansi4. exact Hhalt4. }
  assert (Hhalt6 : a64_halted s6 = false).
  { unfold s6. rewrite a64_exec_vga2ansi5. exact Hhalt5. }
  assert (Hhalt7 : a64_halted s7 = false).
  { unfold s7. rewrite a64_exec_vga2ansi6. exact Hhalt6. }
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_vga2ansi_program rest).
  { unfold s1. rewrite a64_exec_vga2ansi0. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_vga2ansi_program rest).
  { unfold s2. rewrite a64_exec_vga2ansi1. exact Hmem1. }
  assert (Hmem3 : a64_mem s3 = a64_program_mem a64_vga2ansi_program rest).
  { unfold s3. rewrite a64_exec_vga2ansi2. exact Hmem2. }
  assert (Hmem4 : a64_mem s4 = a64_program_mem a64_vga2ansi_program rest).
  { unfold s4. rewrite a64_exec_vga2ansi3. exact Hmem3. }
  assert (Hmem5 : a64_mem s5 = a64_program_mem a64_vga2ansi_program rest).
  { unfold s5. rewrite a64_exec_vga2ansi4. exact Hmem4. }
  assert (Hmem6 : a64_mem s6 = a64_program_mem a64_vga2ansi_program rest).
  { unfold s6. rewrite a64_exec_vga2ansi5. exact Hmem5. }
  assert (Hmem7 : a64_mem s7 = a64_program_mem a64_vga2ansi_program rest).
  { unfold s7. rewrite a64_exec_vga2ansi6. exact Hmem6. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_vga2ansi_program rest
      0%nat s (a64_ubfx false 4 2 1%N 1%N)
      Hk0 eq_refl a64_decode_vga2ansi0
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_vga2ansi_program rest
      1%nat s1 (a64_shift_imm false a64_shift_lsl 4 4 1%N)
      Hk1 eq_refl a64_decode_vga2ansi1
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_vga2ansi_program rest
      2%nat s2 (a64_ubfx false 5 2 0%N 1%N)
      Hk2 eq_refl a64_decode_vga2ansi2
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_nth_noncontrol a64_vga2ansi_program rest
      3%nat s3 (a64_shift_imm false a64_shift_lsl 5 5 2%N)
      Hk3 eq_refl a64_decode_vga2ansi3
      Hpc3 Hmem3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc3.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_nth_noncontrol a64_vga2ansi_program rest
      4%nat s4 (a64_logic_reg false a64_op_orr 4 4 5)
      Hk4 eq_refl a64_decode_vga2ansi4
      Hpc4 Hmem4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw. unfold s5. rewrite Hpc4.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep6 : a64_step s5 = s6).
  { pose proof (a64_step_program_nth_noncontrol a64_vga2ansi_program rest
      5%nat s5 (a64_ubfx false 5 2 2%N 1%N)
      Hk5 eq_refl a64_decode_vga2ansi5
      Hpc5 Hmem5 Hhalt5 eq_refl) as Hraw.
    rewrite Hraw. unfold s6. rewrite Hpc5.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep7 : a64_step s6 = s7).
  { pose proof (a64_step_program_nth_noncontrol a64_vga2ansi_program rest
      6%nat s6 (a64_logic_reg false a64_op_orr 2 4 5)
      Hk6 eq_refl a64_decode_vga2ansi6
      Hpc6 Hmem6 Hhalt6 eq_refl) as Hraw.
    rewrite Hraw. unfold s7. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_vga2ansi0.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_vga2ansi1.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_vga2ansi2.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_vga2ansi3.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. rewrite a64_exec_vga2ansi4.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate4. }
  assert (Hstate6 : A64GuestStateOk bound tn L s6).
  { unfold s6. rewrite a64_exec_vga2ansi5.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate5. }
  assert (Hstate7 : A64GuestStateOk bound tn L s7).
  { unfold s7. rewrite a64_exec_vga2ansi6.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate6. }
  assert (Hreg2_s1 : a64_reg s1 2 = a64_reg s 2).
  { unfold s1. rewrite a64_exec_vga2ansi0.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg4_s1 : a64_reg s1 4 =
    a64_ubfx_val false (a64_reg s 2) 1%N 1%N).
  { unfold s1. rewrite a64_exec_vga2ansi0.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg2_s2 : a64_reg s2 2 = a64_reg s 2).
  { unfold s2. rewrite a64_exec_vga2ansi1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s1. }
  assert (Hreg4_s2 : a64_reg s2 4 =
    a64_shift_val false a64_shift_lsl
      (a64_ubfx_val false (a64_reg s 2) 1%N 1%N) 1%N).
  { unfold s2. rewrite a64_exec_vga2ansi1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg4_s1. reflexivity. }
  assert (Hreg2_s3 : a64_reg s3 2 = a64_reg s 2).
  { unfold s3. rewrite a64_exec_vga2ansi2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s2. }
  assert (Hreg4_s3 : a64_reg s3 4 =
    a64_shift_val false a64_shift_lsl
      (a64_ubfx_val false (a64_reg s 2) 1%N 1%N) 1%N).
  { unfold s3. rewrite a64_exec_vga2ansi2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg4_s2. }
  assert (Hreg5_s3 : a64_reg s3 5 =
    a64_ubfx_val false (a64_reg s 2) 0%N 1%N).
  { unfold s3. rewrite a64_exec_vga2ansi2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s2. reflexivity. }
  assert (Hreg2_s4 : a64_reg s4 2 = a64_reg s 2).
  { unfold s4. rewrite a64_exec_vga2ansi3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s3. }
  assert (Hreg4_s4 : a64_reg s4 4 =
    a64_shift_val false a64_shift_lsl
      (a64_ubfx_val false (a64_reg s 2) 1%N 1%N) 1%N).
  { unfold s4. rewrite a64_exec_vga2ansi3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg4_s3. }
  assert (Hreg5_s4 : a64_reg s4 5 =
    a64_shift_val false a64_shift_lsl
      (a64_ubfx_val false (a64_reg s 2) 0%N 1%N) 2%N).
  { unfold s4. rewrite a64_exec_vga2ansi3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg5_s3. reflexivity. }
  assert (Hreg2_s5 : a64_reg s5 2 = a64_reg s 2).
  { unfold s5. rewrite a64_exec_vga2ansi4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s4. }
  assert (Hreg4_s5 : a64_reg s5 4 =
    a64_logic_eval a64_op_orr
      (N.land
        (a64_shift_val false a64_shift_lsl
          (a64_ubfx_val false (a64_reg s 2) 1%N 1%N) 1%N)
        a64_mask32)
      (N.land
        (a64_shift_val false a64_shift_lsl
          (a64_ubfx_val false (a64_reg s 2) 0%N 1%N) 2%N)
        a64_mask32)).
  { unfold s5. rewrite a64_exec_vga2ansi4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg4_s4, Hreg5_s4. reflexivity. }
  assert (Hreg2_s6 : a64_reg s6 2 = a64_reg s 2).
  { unfold s6. rewrite a64_exec_vga2ansi5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg2_s5. }
  assert (Hreg4_s6 : a64_reg s6 4 = a64_reg s5 4).
  { unfold s6. rewrite a64_exec_vga2ansi5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg5_s6 : a64_reg s6 5 =
    a64_ubfx_val false (a64_reg s 2) 2%N 1%N).
  { unfold s6. rewrite a64_exec_vga2ansi5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg2_s5. reflexivity. }
  assert (Hreg2_s7 : a64_reg s7 2 =
    a64_vga2ansi_value (a64_reg s 2)).
  { unfold s7. rewrite a64_exec_vga2ansi6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg4_s6, Hreg5_s6, Hreg4_s5.
    unfold a64_vga2ansi_value. cbn zeta.
    reflexivity. }
  assert (Hreg30_s1 : a64_reg s1 30 = a64_reg s 30).
  { unfold s1. rewrite a64_exec_vga2ansi0.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg30_s2 : a64_reg s2 30 = a64_reg s 30).
  { unfold s2. rewrite a64_exec_vga2ansi1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s1. }
  assert (Hreg30_s3 : a64_reg s3 30 = a64_reg s 30).
  { unfold s3. rewrite a64_exec_vga2ansi2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s2. }
  assert (Hreg30_s4 : a64_reg s4 30 = a64_reg s 30).
  { unfold s4. rewrite a64_exec_vga2ansi3.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s3. }
  assert (Hreg30_s5 : a64_reg s5 30 = a64_reg s 30).
  { unfold s5. rewrite a64_exec_vga2ansi4.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s4. }
  assert (Hreg30_s6 : a64_reg s6 30 = a64_reg s 30).
  { unfold s6. rewrite a64_exec_vga2ansi5.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s5. }
  assert (Hreg30_s7 : a64_reg s7 30 = a64_reg s 30).
  { unfold s7. rewrite a64_exec_vga2ansi6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s6. }
  assert (Hstep8 : a64_step s7 = s8).
  { pose proof (a64_step_program_nth_control a64_vga2ansi_program rest
      7%nat s7 a64_ret
      Hk7 eq_refl a64_decode_encode_ret
      Hpc7 Hmem7 Hhalt7 eq_refl) as Hraw.
    rewrite Hraw. unfold s8, a64_exec.
    rewrite Hreg30_s7. reflexivity. }
  assert (Hstate8 : A64GuestStateOk bound tn L s8).
  { unfold s8. apply a64_guest_state_ok_set_pc. exact Hstate7. }
  assert (Hhalt8 : a64_halted s8 = false).
  { unfold s8. exact Hhalt7. }
  assert (Hmem_s8 : a64_mem s8 = a64_mem s).
  { unfold s8, s7, s6, s5, s4, s3, s2, s1.
    cbn [a64_mem a64_set_pc]. reflexivity. }
  assert (Hout_s8 : a64_out s8 = a64_out s).
  { unfold s8, s7, s6, s5, s4, s3, s2, s1.
    cbn [a64_out a64_set_pc]. reflexivity. }
  assert (Hreg2_s8 : a64_reg s8 2 =
    a64_vga2ansi_value (a64_reg s 2)).
  { unfold s8. exact Hreg2_s7. }
  assert (Hreg30_s8 : a64_reg s8 30 = a64_reg s 30).
  { unfold s8. exact Hreg30_s7. }
  assert (Hpc_s8 : a64_pc s8 = a64_reg s 30).
  { unfold s8. reflexivity. }
  assert (Hrun8 : a64_run 8%nat s = s8).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step (a64_step s))))))) = s8).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5, Hstep6,
      Hstep7, Hstep8.
    reflexivity. }
  assert (Hpres : forall (i : nat), i <> 2%nat -> i <> 4%nat -> i <> 5%nat ->
    a64_reg (a64_run 8%nat s) i = a64_reg s i).
  { intros i H2 H4 H5.
    assert (Hp1 : a64_reg s1 i = a64_reg s i).
    { unfold s1. rewrite a64_exec_vga2ansi0.
      cbn [a64_reg a64_set_pc]. apply a64_set_reg_other. exact H4. }
    assert (Hp2 : a64_reg s2 i = a64_reg s i).
    { unfold s2. rewrite a64_exec_vga2ansi1.
      cbn [a64_reg a64_set_pc]. rewrite (a64_set_reg_other s1 4 _ i H4).
      exact Hp1. }
    assert (Hp3 : a64_reg s3 i = a64_reg s i).
    { unfold s3. rewrite a64_exec_vga2ansi2.
      cbn [a64_reg a64_set_pc]. rewrite (a64_set_reg_other s2 5 _ i H5).
      exact Hp2. }
    assert (Hp4 : a64_reg s4 i = a64_reg s i).
    { unfold s4. rewrite a64_exec_vga2ansi3.
      cbn [a64_reg a64_set_pc]. rewrite (a64_set_reg_other s3 5 _ i H5).
      exact Hp3. }
    assert (Hp5 : a64_reg s5 i = a64_reg s i).
    { unfold s5. rewrite a64_exec_vga2ansi4.
      cbn [a64_reg a64_set_pc]. rewrite (a64_set_reg_other s4 4 _ i H4).
      exact Hp4. }
    assert (Hp6 : a64_reg s6 i = a64_reg s i).
    { unfold s6. rewrite a64_exec_vga2ansi5.
      cbn [a64_reg a64_set_pc]. rewrite (a64_set_reg_other s5 5 _ i H5).
      exact Hp5. }
    assert (Hp7 : a64_reg s7 i = a64_reg s i).
    { unfold s7. rewrite a64_exec_vga2ansi6.
      cbn [a64_reg a64_set_pc]. rewrite (a64_set_reg_other s6 2 _ i H2).
      exact Hp6. }
    assert (Hp8 : a64_reg s8 i = a64_reg s i).
    { unfold s8. exact Hp7. }
    rewrite Hrun8. exact Hp8. }
  rewrite Hrun8.
  split.
  { exact Hpc_s8. }
  split.
  { exact Hstate8. }
  split.
  { exact Hreg2_s8. }
  split.
  { exact Hhalt8. }
  split.
  { exact Hmem_s8. }
  split.
  { exact Hout_s8. }
  split.
  { exact Hreg30_s8. }
  { rewrite <- Hrun8. exact Hpres. }
Qed.

Definition a64_pdec_code : list A64Instr :=
  [a64_mov_x_reg 29 30;
   a64_mov_w_reg 6 0;
   a64_movz_w 7 10%N 0%nat;
   a64_udiv false 5 6 7;
   a64_cbz_w 5 3%N;
   a64_add_w_imm 0 5 0x30%N;
   a64_bl 0x3FFFFF5%N;
   a64_msub false 5 5 7 6;
   a64_add_w_imm 0 5 0x30%N;
   a64_bl 0x3FFFFF2%N;
   a64_br 29].

Definition a64_pdec_program : list A64Instr :=
  a64_uart_c_program ++ a64_pdec_code.

Definition a64_pdec_tens (v : N) : N :=
  a64_udiv_val false v 10%N.

Definition a64_pdec_ones (v : N) : N :=
  a64_msub_val false (a64_pdec_tens v) 10%N v.

Definition a64_pdec_digit (d : N) : N :=
  N.land (a64_add_w d 0x30%N) 0xFF%N.

Lemma a64_decode_pdec_mov_x :
  a64_decode_word (a64_word (a64_mov_x_reg 29 30)) =
  Some (a64_mov_x_reg 29 30).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_pdec_mov_w6 :
  a64_decode_word (a64_word (a64_mov_w_reg 6 0)) =
  Some (a64_mov_w_reg 6 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_pdec_movz10 :
  a64_decode_word (a64_word (a64_movz_w 7 10%N 0%nat)) =
  Some (a64_movz_w 7 10%N 0%nat).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_pdec_udiv :
  a64_decode_word (a64_word (a64_udiv false 5 6 7)) =
  Some (a64_udiv false 5 6 7).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_pdec_cbz :
  a64_decode_word (a64_word (a64_cbz_w 5 3%N)) =
  Some (a64_cbz_w 5 3%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_pdec_add30 :
  a64_decode_word (a64_word (a64_add_w_imm 0 5 0x30%N)) =
  Some (a64_add_w_imm 0 5 0x30%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_pdec_bl1 :
  a64_decode_word (a64_word (a64_bl 0x3FFFFF5%N)) =
  Some (a64_bl 0x3FFFFF5%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_pdec_msub :
  a64_decode_word (a64_word (a64_msub false 5 5 7 6)) =
  Some (a64_msub false 5 5 7 6).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_pdec_bl2 :
  a64_decode_word (a64_word (a64_bl 0x3FFFFF2%N)) =
  Some (a64_bl 0x3FFFFF2%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_pdec_br :
  a64_decode_word (a64_word (a64_br 29)) =
  Some (a64_br 29).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_pdec_bl1 :
  a64_rel_target 44%N 0x3FFFFF5%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_pdec_bl2 :
  a64_rel_target 56%N 0x3FFFFF2%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_pdec_cbz :
  a64_rel_target19 36%N 3%N = 48%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_shift_imm16_10 :
  a64_shift_imm16 10%N 0%nat a64_mask32 = 10%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_pdec_imm30 :
  N.land 0x30%N 0xFFF%N = 0x30%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_exec_pdec_mov_x :
  forall s,
    a64_exec (a64_mov_x_reg 29 30) s =
    a64_set_reg s 29 (N.land (a64_reg s 30) a64_mask64).
Proof. reflexivity. Qed.

Lemma a64_exec_pdec_mov_w6 :
  forall s,
    a64_exec (a64_mov_w_reg 6 0) s =
    a64_set_reg s 6 (N.land (a64_reg s 0) a64_mask32).
Proof. reflexivity. Qed.

Lemma a64_exec_pdec_movz10 :
  forall s,
    a64_exec (a64_movz_w 7 10%N 0%nat) s =
    a64_set_reg s 7 (a64_shift_imm16 10%N 0%nat a64_mask32).
Proof. reflexivity. Qed.

Lemma a64_exec_pdec_udiv :
  forall s,
    a64_exec (a64_udiv false 5 6 7) s =
    a64_set_reg s 5
      (a64_udiv_val false (a64_reg s 6) (a64_reg s 7)).
Proof. reflexivity. Qed.

Lemma a64_exec_pdec_cbz :
  forall s,
    a64_exec (a64_cbz_w 5 3%N) s =
    a64_set_pc s
      (if N.eqb (N.land (a64_reg s 5) a64_mask32) 0%N
       then a64_rel_target19 (a64_pc s) 3%N
       else N.add (a64_pc s) 4%N).
Proof.
  intros. unfold a64_exec. cbn [Nat.eqb]. reflexivity.
Qed.

Lemma a64_exec_pdec_add30 :
  forall s,
    a64_exec (a64_add_w_imm 0 5 0x30%N) s =
    a64_set_reg s 0
      (a64_add_w (a64_reg s 5) (N.land 0x30%N 0xFFF%N)).
Proof. reflexivity. Qed.

Lemma a64_exec_pdec_bl1 :
  forall s,
    a64_exec (a64_bl 0x3FFFFF5%N) s =
    a64_set_pc
      (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
      (a64_rel_target (a64_pc s) 0x3FFFFF5%N).
Proof. reflexivity. Qed.

Lemma a64_exec_pdec_msub :
  forall s,
    a64_exec (a64_msub false 5 5 7 6) s =
    a64_set_reg s 5
      (a64_msub_val false
        (a64_reg s 5) (a64_reg s 7) (a64_reg s 6)).
Proof. reflexivity. Qed.

Lemma a64_exec_pdec_bl2 :
  forall s,
    a64_exec (a64_bl 0x3FFFFF2%N) s =
    a64_set_pc
      (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
      (a64_rel_target (a64_pc s) 0x3FFFFF2%N).
Proof. reflexivity. Qed.

Lemma a64_exec_pdec_br :
  forall s,
    a64_exec (a64_br 29) s = a64_set_pc s (a64_reg s 29).
Proof. reflexivity. Qed.

Lemma a64_pdec_udiv_masked :
  forall v,
    a64_udiv_val false (N.land v a64_mask32) 10%N =
    a64_pdec_tens v.
Proof.
  intros v.
  unfold a64_pdec_tens, a64_udiv_val, a64_width_mask.
  cbn zeta. rewrite N_land_mask32_idem. reflexivity.
Qed.

Lemma a64_pdec_msub_masked :
  forall v,
    a64_msub_val false (a64_pdec_tens v) 10%N
      (N.land v a64_mask32) = a64_pdec_ones v.
Proof.
  intros v.
  unfold a64_pdec_ones, a64_msub_val, a64_width_mask.
  cbn zeta. rewrite N_land_mask32_idem. reflexivity.
Qed.

Lemma a64_pdec_ones_is_masked :
  forall v,
    N.land (a64_pdec_ones v) a64_mask32 = a64_pdec_ones v.
Proof.
  intro v.
  unfold a64_pdec_ones. apply N_land_mask32_idem.
Qed.

Lemma a64_pdec_tens_is_masked :
  forall v,
    N.land (a64_pdec_tens v) a64_mask32 = a64_pdec_tens v.
Proof.
  intro v.
  unfold a64_pdec_tens. apply N_land_mask32_idem.
Qed.

Lemma a64_run_pdec_uart_call :
  forall bound tn L s rest,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 0%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_pdec_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 5%nat s) = a64_reg s 30 /\
    A64GuestStateOk bound tn L (a64_run 5%nat s) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_out (a64_run 5%nat s) =
      a64_out s ++ [N.land (a64_reg s 0) 0xFF%N] /\
    a64_uart_overwrite_ok (a64_mem (a64_run 5%nat s))
      (a64_program_mem a64_pdec_program rest) /\
    a64_reg (a64_run 5%nat s) 0 = a64_reg s 0 /\
    a64_reg (a64_run 5%nat s) 24 = a64_uart_base /\
    a64_reg (a64_run 5%nat s) 29 = a64_reg s 29 /\
    a64_reg (a64_run 5%nat s) 30 = a64_reg s 30 /\
    a64_ubfx_val false
      (N.land
        (a64_mem (a64_run 5%nat s)
          (a64_offset_addr (a64_reg (a64_run 5%nat s) 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N /\
    (forall (i : nat), i <> 14%nat ->
      a64_reg (a64_run 5%nat s) i = a64_reg s i).
Proof.
  intros bound tn L s rest Hb Hstate Hpc Hok Hhalt H24 Hready.
  set (restU := a64_program_bytes a64_pdec_code ++ rest).
  assert (HokU : a64_uart_overwrite_ok (a64_mem s)
    (a64_program_mem a64_uart_c_program restU)).
  { unfold restU. unfold a64_pdec_program in Hok.
    rewrite a64_program_mem_app in Hok. exact Hok. }
  pose proof (a64_run_uart_c_program bound tn L s restU
    Hb Hstate Hpc HokU Hhalt H24 Hready) as Hcall.
  destruct Hcall as (HpcRet & Hstate5 & Hhalt5 & Hout5 & Hok5U &
    Hreg0_5 & Hreg24_5 & Hreg29_5 & Hreg30_5 & Hpres5).
  assert (Hstatus_neq : a64_offset_addr a64_uart_base 6%N <> 0x09000000%N).
  { intro H. vm_compute in H. discriminate H. }
  assert (Hstatus_mem :
    a64_mem (a64_run 5%nat s) (a64_offset_addr a64_uart_base 6%N) =
    a64_mem s (a64_offset_addr a64_uart_base 6%N)).
  { transitivity
      (a64_program_mem a64_uart_c_program restU
        (a64_offset_addr a64_uart_base 6%N)).
    - apply Hok5U. exact Hstatus_neq.
    - symmetry. apply HokU. exact Hstatus_neq. }
  assert (Hready5 : a64_ubfx_val false
    (N.land
      (a64_mem (a64_run 5%nat s)
        (a64_offset_addr (a64_reg (a64_run 5%nat s) 24) 6%N))
      a64_mask32) 5%N 1%N = 0%N).
  { rewrite Hreg24_5, Hstatus_mem, <- H24. exact Hready. }
  assert (Hok5 : a64_uart_overwrite_ok (a64_mem (a64_run 5%nat s))
    (a64_program_mem a64_pdec_program rest)).
  { unfold restU in Hok5U.
    rewrite <- a64_program_mem_app in Hok5U.
    unfold a64_pdec_program. exact Hok5U. }
  split.
  { exact HpcRet. }
  split.
  { exact Hstate5. }
  split.
  { exact Hhalt5. }
  split.
  { exact Hout5. }
  split.
  { exact Hok5. }
  split.
  { exact Hreg0_5. }
  split.
  { exact Hreg24_5. }
  split.
  { exact Hreg29_5. }
  split.
  { exact Hreg30_5. }
  split.
  { exact Hready5. }
  { exact Hpres5. }
Qed.

Lemma a64_run_pdec_prefix :
  forall bound tn L s rest,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 20%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_pdec_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 5%nat s) =
      (if N.eqb (a64_pdec_tens (a64_reg s 0)) 0%N
       then 48%N else 40%N) /\
    A64GuestStateOk bound tn L (a64_run 5%nat s) /\
    a64_halted (a64_run 5%nat s) = false /\
    a64_uart_overwrite_ok (a64_mem (a64_run 5%nat s))
      (a64_program_mem a64_pdec_program rest) /\
    a64_out (a64_run 5%nat s) = a64_out s /\
    a64_reg (a64_run 5%nat s) 5 = a64_pdec_tens (a64_reg s 0) /\
    a64_reg (a64_run 5%nat s) 6 = N.land (a64_reg s 0) a64_mask32 /\
    a64_reg (a64_run 5%nat s) 7 = 10%N /\
    a64_reg (a64_run 5%nat s) 0 = a64_reg s 0 /\
    a64_reg (a64_run 5%nat s) 24 = a64_uart_base /\
    a64_reg (a64_run 5%nat s) 29 = N.land (a64_reg s 30) a64_mask64 /\
    a64_reg (a64_run 5%nat s) 30 = a64_reg s 30 /\
    a64_ubfx_val false
      (N.land
        (a64_mem (a64_run 5%nat s)
          (a64_offset_addr (a64_reg (a64_run 5%nat s) 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N.
Proof.
  intros bound tn L s rest Hstate Hpc Hok Hhalt H24 Hready.
  set (q := a64_pdec_tens (a64_reg s 0)).
  set (v := a64_reg s 0).
  set (s1 := a64_set_pc
    (a64_exec (a64_mov_x_reg 29 30) s) 24%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_mov_w_reg 6 0) s1) 28%N).
  set (s3 := a64_set_pc
    (a64_exec (a64_movz_w 7 10%N 0%nat) s2) 32%N).
  set (s4 := a64_set_pc
    (a64_exec (a64_udiv false 5 6 7) s3) 36%N).
  set (s5 := a64_set_pc s4
    (if N.eqb q 0%N then 48%N else 40%N)).
  assert (Hk5 : (5 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hk6 : (6 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hk7 : (7 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hk8 : (8 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hk9 : (9 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hpc5 : a64_pc s = N.of_nat (4 * 5)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc6 : a64_pc s1 = N.of_nat (4 * 6)%nat) by reflexivity.
  assert (Hpc7 : a64_pc s2 = N.of_nat (4 * 7)%nat) by reflexivity.
  assert (Hpc8 : a64_pc s3 = N.of_nat (4 * 8)%nat) by reflexivity.
  assert (Hpc9 : a64_pc s4 = N.of_nat (4 * 9)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_pdec_mov_x. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_pdec_mov_w6. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. rewrite a64_exec_pdec_movz10. exact Hhalt2. }
  assert (Hhalt4 : a64_halted s4 = false).
  { unfold s4. rewrite a64_exec_pdec_udiv. exact Hhalt3. }
  assert (Hmem1 : a64_mem s1 = a64_mem s).
  { unfold s1. cbn [a64_mem a64_set_pc a64_exec a64_set_reg]. reflexivity. }
  assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem1. exact (Hok a Ha). }
  assert (Hmem2 : a64_mem s2 = a64_mem s).
  { unfold s2. rewrite a64_exec_pdec_mov_w6.
    cbn [a64_mem a64_set_pc a64_set_reg]. exact Hmem1. }
  assert (Hok2 : a64_uart_overwrite_ok (a64_mem s2)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem2. exact (Hok a Ha). }
  assert (Hmem3 : a64_mem s3 = a64_mem s).
  { unfold s3. rewrite a64_exec_pdec_movz10.
    cbn [a64_mem a64_set_pc a64_set_reg]. exact Hmem2. }
  assert (Hok3 : a64_uart_overwrite_ok (a64_mem s3)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem3. exact (Hok a Ha). }
  assert (Hmem4 : a64_mem s4 = a64_mem s).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    cbn [a64_mem a64_set_pc a64_set_reg]. exact Hmem3. }
  assert (Hok4 : a64_uart_overwrite_ok (a64_mem s4)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem4. exact (Hok a Ha). }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_pdec_program rest
      5%nat s (a64_mov_x_reg 29 30)
      Hk5 ltac:(lia) eq_refl a64_decode_pdec_mov_x
      Hpc5 Hok Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_pdec_program rest
      6%nat s1 (a64_mov_w_reg 6 0)
      Hk6 ltac:(lia) eq_refl a64_decode_pdec_mov_w6
      Hpc6 Hok1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc6.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_pdec_program rest
      7%nat s2 (a64_movz_w 7 10%N 0%nat)
      Hk7 ltac:(lia) eq_refl a64_decode_pdec_movz10
      Hpc7 Hok2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3. rewrite Hpc7.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep4 : a64_step s3 = s4).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_pdec_program rest
      8%nat s3 (a64_udiv false 5 6 7)
      Hk8 ltac:(lia) eq_refl a64_decode_pdec_udiv
      Hpc8 Hok3 Hhalt3 eq_refl) as Hraw.
    rewrite Hraw. unfold s4. rewrite Hpc8.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hout1 : a64_out s1 = a64_out s).
  { unfold s1. cbn [a64_out a64_set_pc a64_exec a64_set_reg]. reflexivity. }
  assert (Hout2 : a64_out s2 = a64_out s).
  { unfold s2. rewrite a64_exec_pdec_mov_w6.
    cbn [a64_out a64_set_pc a64_set_reg]. exact Hout1. }
  assert (Hout3 : a64_out s3 = a64_out s).
  { unfold s3. rewrite a64_exec_pdec_movz10.
    cbn [a64_out a64_set_pc a64_set_reg]. exact Hout2. }
  assert (Hout4 : a64_out s4 = a64_out s).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    cbn [a64_out a64_set_pc a64_set_reg]. exact Hout3. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_pdec_mov_x.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_pdec_mov_w6.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. rewrite a64_exec_pdec_movz10.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hstate4 : A64GuestStateOk bound tn L s4).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate3. }
  assert (Hreg29_s1 : a64_reg s1 29 =
    N.land (a64_reg s 30) a64_mask64).
  { unfold s1. rewrite a64_exec_pdec_mov_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg29_s2 : a64_reg s2 29 =
    N.land (a64_reg s 30) a64_mask64).
  { unfold s2. rewrite a64_exec_pdec_mov_w6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg29_s1. }
  assert (Hreg29_s3 : a64_reg s3 29 =
    N.land (a64_reg s 30) a64_mask64).
  { unfold s3. rewrite a64_exec_pdec_movz10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg29_s2. }
  assert (Hreg29_s4 : a64_reg s4 29 =
    N.land (a64_reg s 30) a64_mask64).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg29_s3. }
  assert (Hreg30_s1 : a64_reg s1 30 = a64_reg s 30).
  { unfold s1. rewrite a64_exec_pdec_mov_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg30_s2 : a64_reg s2 30 = a64_reg s 30).
  { unfold s2. rewrite a64_exec_pdec_mov_w6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s1. }
  assert (Hreg30_s3 : a64_reg s3 30 = a64_reg s 30).
  { unfold s3. rewrite a64_exec_pdec_movz10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s2. }
  assert (Hreg30_s4 : a64_reg s4 30 = a64_reg s 30).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg30_s3. }
  assert (Hreg0_s1 : a64_reg s1 0 = v).
  { unfold s1, v. rewrite a64_exec_pdec_mov_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. reflexivity. }
  assert (Hreg0_s2 : a64_reg s2 0 = v).
  { unfold s2. rewrite a64_exec_pdec_mov_w6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg0_s1. }
  assert (Hreg0_s3 : a64_reg s3 0 = v).
  { unfold s3. rewrite a64_exec_pdec_movz10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg0_s2. }
  assert (Hreg0_s4 : a64_reg s4 0 = v).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg0_s3. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_uart_base).
  { unfold s1. rewrite a64_exec_pdec_mov_x.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H24. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_uart_base).
  { unfold s2. rewrite a64_exec_pdec_mov_w6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s1. }
  assert (Hreg24_s3 : a64_reg s3 24 = a64_uart_base).
  { unfold s3. rewrite a64_exec_pdec_movz10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s2. }
  assert (Hreg24_s4 : a64_reg s4 24 = a64_uart_base).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s3. }
  assert (Hreg6_s2 : a64_reg s2 6 = N.land (a64_reg s 0) a64_mask32).
  { unfold s2. rewrite a64_exec_pdec_mov_w6.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. rewrite Hreg0_s1.
    unfold v. reflexivity. }
  assert (Hreg6_s3 : a64_reg s3 6 = N.land (a64_reg s 0) a64_mask32).
  { unfold s3. rewrite a64_exec_pdec_movz10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg6_s2. }
  assert (Hreg6_s4 : a64_reg s4 6 = N.land (a64_reg s 0) a64_mask32).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg6_s3. }
  assert (Hreg7_s3 : a64_reg s3 7 = 10%N).
  { unfold s3. rewrite a64_exec_pdec_movz10.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite a64_shift_imm16_10. reflexivity. }
  assert (Hreg7_s4 : a64_reg s4 7 = 10%N).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg7_s3. }
  assert (Hreg5_s4 : a64_reg s4 5 = q).
  { unfold s4. rewrite a64_exec_pdec_udiv.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg6_s3, Hreg7_s3.
    rewrite a64_pdec_udiv_masked.
    unfold q, v. reflexivity. }
  assert (Hqmask : N.land q a64_mask32 = q).
  { unfold q. apply a64_pdec_tens_is_masked. }
  assert (Hpc5eq : (if N.eqb q 0%N
      then a64_rel_target19 (a64_pc s4) 3%N
      else N.add (a64_pc s4) 4%N) =
    (if N.eqb q 0%N then 48%N else 40%N)).
  { assert (Hpc9lit : a64_pc s4 = 36%N).
    { rewrite Hpc9. reflexivity. }
    assert (Hadd9 : N.add 36%N 4%N = 40%N)
      by (vm_compute; reflexivity).
    rewrite Hpc9lit, a64_rel_target_pdec_cbz, Hadd9.
    destruct (N.eqb q 0%N); reflexivity. }
  assert (Hstep5 : a64_step s4 = s5).
  { pose proof (a64_step_program_uart_nth_control a64_pdec_program rest
      9%nat s4 (a64_cbz_w 5 3%N)
      Hk9 ltac:(lia) eq_refl a64_decode_pdec_cbz
      Hpc9 Hok4 Hhalt4 eq_refl) as Hraw.
    rewrite Hraw, a64_exec_pdec_cbz, Hreg5_s4,
      Hqmask, Hpc5eq.
    unfold s5. reflexivity. }
  assert (Hmem5 : a64_mem s5 = a64_mem s).
  { unfold s5. cbn [a64_mem a64_set_pc]. exact Hmem4. }
  assert (Hout5 : a64_out s5 = a64_out s).
  { unfold s5. cbn [a64_out a64_set_pc]. exact Hout4. }
  assert (Hhalt5 : a64_halted s5 = false).
  { unfold s5. cbn [a64_halted a64_set_pc]. exact Hhalt4. }
  assert (Hstate5 : A64GuestStateOk bound tn L s5).
  { unfold s5. apply a64_guest_state_ok_set_pc. exact Hstate4. }
  assert (Hok5 : a64_uart_overwrite_ok (a64_mem s5)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem5. exact (Hok a Ha). }
  assert (Hreg5_s5 : a64_reg s5 5 = q).
  { unfold s5. cbn [a64_reg a64_set_pc]. exact Hreg5_s4. }
  assert (Hreg6_s5 : a64_reg s5 6 = N.land (a64_reg s 0) a64_mask32).
  { unfold s5. cbn [a64_reg a64_set_pc]. exact Hreg6_s4. }
  assert (Hreg7_s5 : a64_reg s5 7 = 10%N).
  { unfold s5. cbn [a64_reg a64_set_pc]. exact Hreg7_s4. }
  assert (Hreg0_s5 : a64_reg s5 0 = a64_reg s 0).
  { unfold s5. cbn [a64_reg a64_set_pc]. rewrite Hreg0_s4. unfold v. reflexivity. }
  assert (Hreg24_s5 : a64_reg s5 24 = a64_uart_base).
  { unfold s5. cbn [a64_reg a64_set_pc]. exact Hreg24_s4. }
  assert (Hreg29_s5 : a64_reg s5 29 =
    N.land (a64_reg s 30) a64_mask64).
  { unfold s5. cbn [a64_reg a64_set_pc]. exact Hreg29_s4. }
  assert (Hreg30_s5 : a64_reg s5 30 = a64_reg s 30).
  { unfold s5. cbn [a64_reg a64_set_pc]. exact Hreg30_s4. }
  assert (Hrun5 : a64_run 5%nat s = s5).
  { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5. reflexivity. }
  rewrite Hrun5.
  split.
  { unfold s5. cbn [a64_pc a64_set_pc]. reflexivity. }
  split.
  { exact Hstate5. }
  split.
  { exact Hhalt5. }
  split.
  { exact Hok5. }
  split.
  { exact Hout5. }
  split.
  { exact Hreg5_s5. }
  split.
  { exact Hreg6_s5. }
  split.
  { exact Hreg7_s5. }
  split.
  { exact Hreg0_s5. }
  split.
  { exact Hreg24_s5. }
  split.
  { exact Hreg29_s5. }
  split.
  { exact Hreg30_s5. }
  { rewrite Hreg24_s5, Hmem5, <- H24. exact Hready. }
Qed.

Lemma a64_run_pdec_final_step :
  forall bound tn L s rest ret,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 60%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_pdec_program rest) ->
    a64_halted s = false ->
    a64_reg s 29 = ret ->
    a64_pc (a64_step s) = ret /\
    A64GuestStateOk bound tn L (a64_step s) /\
    a64_halted (a64_step s) = false /\
    a64_out (a64_step s) = a64_out s /\
    a64_mem (a64_step s) = a64_mem s /\
    a64_uart_overwrite_ok (a64_mem (a64_step s))
      (a64_program_mem a64_pdec_program rest) /\
    a64_reg (a64_step s) 29 = ret /\
    a64_reg (a64_step s) 24 = a64_reg s 24 /\
    (forall (i : nat), a64_reg (a64_step s) i = a64_reg s i).
Proof.
  intros bound tn L s rest ret Hstate Hpc Hok Hhalt Hret.
  assert (Hk15 : (15 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hs15 : (4 * 15 + 3 < 1000)%nat) by lia.
  assert (Hpc15 : a64_pc s = N.of_nat (4 * 15)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hstep : a64_step s = a64_set_pc s (a64_reg s 29)).
  { pose proof (a64_step_program_uart_nth_control a64_pdec_program rest
      15%nat s (a64_br 29)
      Hk15 Hs15 eq_refl a64_decode_pdec_br
      Hpc15 Hok Hhalt eq_refl) as Hraw.
    rewrite Hraw, a64_exec_pdec_br. reflexivity. }
  rewrite Hstep.
  split.
  { cbn [a64_pc a64_set_pc]. exact Hret. }
  split.
  { apply a64_guest_state_ok_set_pc. exact Hstate. }
  split.
  { exact Hhalt. }
  split.
  { reflexivity. }
  split.
  { reflexivity. }
  split.
  { intros a Ha. cbn [a64_mem a64_set_pc] in Ha. exact (Hok a Ha). }
  split.
  { cbn [a64_reg a64_set_pc]. exact Hret. }
  split.
  { cbn [a64_reg a64_set_pc]. reflexivity. }
  { intros i. cbn [a64_reg a64_set_pc]. reflexivity. }
Qed.

Lemma a64_run_pdec_suffix_pre :
  forall bound tn L s rest v ret,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 48%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_pdec_program rest) ->
    a64_halted s = false ->
    a64_reg s 5 = a64_pdec_tens v ->
    a64_reg s 6 = N.land v a64_mask32 ->
    a64_reg s 7 = 10%N ->
    a64_reg s 24 = a64_uart_base ->
    a64_reg s 29 = ret ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 3%nat s) = 0%N /\
    A64GuestStateOk bound tn L (a64_run 3%nat s) /\
    a64_halted (a64_run 3%nat s) = false /\
    a64_uart_overwrite_ok (a64_mem (a64_run 3%nat s))
      (a64_program_mem a64_pdec_program rest) /\
    a64_out (a64_run 3%nat s) = a64_out s /\
    a64_reg (a64_run 3%nat s) 0 =
      a64_add_w (a64_pdec_ones v) 0x30%N /\
    a64_reg (a64_run 3%nat s) 5 = a64_pdec_ones v /\
    a64_reg (a64_run 3%nat s) 6 = N.land v a64_mask32 /\
    a64_reg (a64_run 3%nat s) 7 = 10%N /\
    a64_reg (a64_run 3%nat s) 24 = a64_uart_base /\
    a64_reg (a64_run 3%nat s) 29 = ret /\
    a64_reg (a64_run 3%nat s) 30 = 60%N /\
    a64_ubfx_val false
      (N.land
        (a64_mem (a64_run 3%nat s)
          (a64_offset_addr (a64_reg (a64_run 3%nat s) 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N.
Proof.
  intros bound tn L s rest v ret Hstate Hpc Hok Hhalt
    H5 H6 H7 H24 H29 Hready.
  set (s1 := a64_set_pc
    (a64_exec (a64_msub false 5 5 7 6) s) 52%N).
  set (s2 := a64_set_pc
    (a64_exec (a64_add_w_imm 0 5 0x30%N) s1) 56%N).
  set (s3 := a64_set_pc (a64_set_reg s2 30 60%N) 0%N).
  assert (Hk12 : (12 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hk13 : (13 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hk14 : (14 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hpc12 : a64_pc s = N.of_nat (4 * 12)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc13 : a64_pc s1 = N.of_nat (4 * 13)%nat) by reflexivity.
  assert (Hpc14 : a64_pc s2 = N.of_nat (4 * 14)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_pdec_msub. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. rewrite a64_exec_pdec_add30. exact Hhalt1. }
  assert (Hmem1 : a64_mem s1 = a64_mem s).
  { unfold s1. rewrite a64_exec_pdec_msub.
    cbn [a64_mem a64_set_pc a64_set_reg]. reflexivity. }
  assert (Hmem2 : a64_mem s2 = a64_mem s).
  { unfold s2. rewrite a64_exec_pdec_add30.
    cbn [a64_mem a64_set_pc a64_set_reg]. exact Hmem1. }
  assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem1. exact (Hok a Ha). }
  assert (Hok2 : a64_uart_overwrite_ok (a64_mem s2)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem2. exact (Hok a Ha). }
  assert (Hout1 : a64_out s1 = a64_out s).
  { unfold s1. rewrite a64_exec_pdec_msub.
    cbn [a64_out a64_set_pc a64_set_reg]. reflexivity. }
  assert (Hout2 : a64_out s2 = a64_out s).
  { unfold s2. rewrite a64_exec_pdec_add30.
    cbn [a64_out a64_set_pc a64_set_reg]. exact Hout1. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_pdec_msub.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. rewrite a64_exec_pdec_add30.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_pdec_program rest
      12%nat s (a64_msub false 5 5 7 6)
      Hk12 ltac:(lia) eq_refl a64_decode_pdec_msub
      Hpc12 Hok Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_pdec_program rest
      13%nat s1 (a64_add_w_imm 0 5 0x30%N)
      Hk13 ltac:(lia) eq_refl a64_decode_pdec_add30
      Hpc13 Hok1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2. rewrite Hpc13.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hreg5_s1 : a64_reg s1 5 = a64_pdec_ones v).
  { unfold s1. rewrite a64_exec_pdec_msub.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite H5, H7, H6. rewrite a64_pdec_msub_masked. reflexivity. }
  assert (Hreg0_s2 : a64_reg s2 0 =
    a64_add_w (a64_pdec_ones v) 0x30%N).
  { unfold s2. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite Hreg5_s1, a64_pdec_imm30. reflexivity. }
  assert (Hreg5_s2 : a64_reg s2 5 = a64_pdec_ones v).
  { unfold s2. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg5_s1. }
  assert (Hreg6_s1 : a64_reg s1 6 = N.land v a64_mask32).
  { unfold s1. rewrite a64_exec_pdec_msub.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H6. }
  assert (Hreg6_s2 : a64_reg s2 6 = N.land v a64_mask32).
  { unfold s2. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg6_s1. }
  assert (Hreg7_s1 : a64_reg s1 7 = 10%N).
  { unfold s1. rewrite a64_exec_pdec_msub.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H7. }
  assert (Hreg7_s2 : a64_reg s2 7 = 10%N).
  { unfold s2. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg7_s1. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_uart_base).
  { unfold s1. rewrite a64_exec_pdec_msub.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H24. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_uart_base).
  { unfold s2. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg24_s1. }
  assert (Hreg29_s1 : a64_reg s1 29 = ret).
  { unfold s1. rewrite a64_exec_pdec_msub.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H29. }
  assert (Hreg29_s2 : a64_reg s2 29 = ret).
  { unfold s2. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact Hreg29_s1. }
  assert (Hpc14lit : a64_pc s2 = 56%N).
  { rewrite Hpc14. reflexivity. }
  assert (Hpc14eq : N.add (a64_pc s2) 4%N = 60%N).
  { rewrite Hpc14lit. vm_compute. reflexivity. }
  assert (Hrel14 : a64_rel_target (a64_pc s2) 0x3FFFFF2%N = 0%N).
  { rewrite Hpc14lit. apply a64_rel_target_pdec_bl2. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_uart_nth_control a64_pdec_program rest
      14%nat s2 (a64_bl 0x3FFFFF2%N)
      Hk14 ltac:(lia) eq_refl a64_decode_pdec_bl2
      Hpc14 Hok2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw, a64_exec_pdec_bl2, Hpc14eq, Hrel14.
    unfold s3. reflexivity. }
  assert (Hstate3 : A64GuestStateOk bound tn L s3).
  { unfold s3. apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate2. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. cbn [a64_halted a64_set_pc a64_set_reg]. exact Hhalt2. }
  assert (Hmem3 : a64_mem s3 = a64_mem s).
  { unfold s3. cbn [a64_mem a64_set_pc a64_set_reg]. exact Hmem2. }
  assert (Hout3 : a64_out s3 = a64_out s).
  { unfold s3. cbn [a64_out a64_set_pc a64_set_reg]. exact Hout2. }
  assert (Hok3 : a64_uart_overwrite_ok (a64_mem s3)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem3. exact (Hok a Ha). }
  assert (Hreg0_s3 : a64_reg s3 0 =
    a64_add_w (a64_pdec_ones v) 0x30%N).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s2. }
  assert (Hreg5_s3 : a64_reg s3 5 = a64_pdec_ones v).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg5_s2. }
  assert (Hreg6_s3 : a64_reg s3 6 = N.land v a64_mask32).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg6_s2. }
  assert (Hreg7_s3 : a64_reg s3 7 = 10%N).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg7_s2. }
  assert (Hreg24_s3 : a64_reg s3 24 = a64_uart_base).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg24_s2. }
  assert (Hreg29_s3 : a64_reg s3 29 = ret).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg29_s2. }
  assert (Hreg30_s3 : a64_reg s3 30 = 60%N).
  { unfold s3. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hpc_s3 : a64_pc s3 = 0%N).
  { unfold s3. reflexivity. }
  assert (Hready3 : a64_ubfx_val false
    (N.land
      (a64_mem s3 (a64_offset_addr (a64_reg s3 24) 6%N))
      a64_mask32) 5%N 1%N = 0%N).
  { rewrite Hreg24_s3, Hmem3, <- H24. exact Hready. }
  assert (Hrun3 : a64_run 3%nat s = s3).
  { change (a64_step (a64_step (a64_step s)) = s3).
    rewrite Hstep1, Hstep2, Hstep3. reflexivity. }
  rewrite Hrun3.
  split.
  { exact Hpc_s3. }
  split.
  { exact Hstate3. }
  split.
  { exact Hhalt3. }
  split.
  { exact Hok3. }
  split.
  { exact Hout3. }
  split.
  { exact Hreg0_s3. }
  split.
  { exact Hreg5_s3. }
  split.
  { exact Hreg6_s3. }
  split.
  { exact Hreg7_s3. }
  split.
  { exact Hreg24_s3. }
  split.
  { exact Hreg29_s3. }
  split.
  { exact Hreg30_s3. }
  { exact Hready3. }
Qed.

Lemma a64_run_pdec_suffix :
  forall bound tn L s rest v ret,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 48%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_pdec_program rest) ->
    a64_halted s = false ->
    a64_reg s 5 = a64_pdec_tens v ->
    a64_reg s 6 = N.land v a64_mask32 ->
    a64_reg s 7 = 10%N ->
    a64_reg s 24 = a64_uart_base ->
    a64_reg s 29 = ret ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 9%nat s) = ret /\
    A64GuestStateOk bound tn L (a64_run 9%nat s) /\
    a64_halted (a64_run 9%nat s) = false /\
    a64_out (a64_run 9%nat s) =
      a64_out s ++ [a64_pdec_digit (a64_pdec_ones v)] /\
    a64_uart_overwrite_ok (a64_mem (a64_run 9%nat s))
      (a64_program_mem a64_pdec_program rest) /\
    a64_reg (a64_run 9%nat s) 0 =
      a64_add_w (a64_pdec_ones v) 0x30%N /\
    a64_reg (a64_run 9%nat s) 24 = a64_uart_base /\
    a64_reg (a64_run 9%nat s) 29 = ret /\
    a64_reg (a64_run 9%nat s) 30 = 60%N /\
    a64_ubfx_val false
      (N.land
        (a64_mem (a64_run 9%nat s)
          (a64_offset_addr (a64_reg (a64_run 9%nat s) 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N.
Proof.
  intros bound tn L s rest v ret Hb Hstate Hpc Hok Hhalt
    H5 H6 H7 H24 H29 Hready.
  pose proof (a64_run_pdec_suffix_pre bound tn L s rest v ret
    Hstate Hpc Hok Hhalt H5 H6 H7 H24 H29 Hready) as Hpre.
  destruct Hpre as (Hpc3 & Hstate3 & Hhalt3 & Hok3 & Hout3 &
    Hreg0_3 & Hreg5_3 & Hreg6_3 & Hreg7_3 & Hreg24_3 &
    Hreg29_3 & Hreg30_3 & Hready3).
  set (s3 := a64_run 3%nat s) in *.
  pose proof (a64_run_pdec_uart_call bound tn L s3 rest
    Hb Hstate3 Hpc3 Hok3 Hhalt3 Hreg24_3 Hready3) as Hcall.
  destruct Hcall as (Hpc8 & Hstate8 & Hhalt8 & Hout8 & Hok8 &
    Hreg0_8 & Hreg24_8 & Hreg29_8 & Hreg30_8 & Hready8 & Hpres8).
  set (s8 := a64_run 5%nat s3) in *.
  assert (Hdigit8 : N.land (a64_reg s3 0) 0xFF%N =
    a64_pdec_digit (a64_pdec_ones v)).
  { rewrite Hreg0_3. unfold a64_pdec_digit. reflexivity. }
  assert (Hout8final : a64_out s8 =
    a64_out s ++ [a64_pdec_digit (a64_pdec_ones v)]).
  { rewrite Hout8, Hout3, Hdigit8. reflexivity. }
  assert (Hpc60 : a64_pc s8 = 60%N).
  { rewrite Hpc8, Hreg30_3. reflexivity. }
  assert (Hreg29_8ret : a64_reg s8 29 = ret).
  { rewrite Hreg29_8, Hreg29_3. reflexivity. }
  pose proof (a64_run_pdec_final_step bound tn L s8 rest ret
    Hstate8 Hpc60 Hok8 Hhalt8 Hreg29_8ret) as Hfinal.
  destruct Hfinal as (Hpc9 & Hstate9 & Hhalt9 & Hout9 & Hmem9 &
    Hok9 & Hreg29_9 & Hreg24_9 & Hpres9).
  set (s9 := a64_step s8) in *.
  assert (Hready9 : a64_ubfx_val false
    (N.land
      (a64_mem s9 (a64_offset_addr (a64_reg s9 24) 6%N))
      a64_mask32) 5%N 1%N = 0%N).
  { rewrite Hmem9, Hreg24_9. exact Hready8. }
  assert (Hrun9 : a64_run 9%nat s = s9).
  { unfold s9, s8, s3.
    replace 9%nat with (3 + (5 + 1))%nat by lia.
    rewrite a64_run_add.
    change (a64_run (5 + 1)%nat (a64_run 3%nat s) = a64_step (a64_run 5%nat (a64_run 3%nat s))).
    rewrite a64_run_add.
    change (a64_run 1%nat (a64_run 5%nat (a64_run 3%nat s)) = a64_step (a64_run 5%nat (a64_run 3%nat s))).
    cbn [a64_run]. reflexivity. }
  rewrite Hrun9.
  split.
  { exact Hpc9. }
  split.
  { exact Hstate9. }
  split.
  { exact Hhalt9. }
  split.
  { rewrite Hout9, Hout8final. reflexivity. }
  split.
  { exact Hok9. }
  split.
  { rewrite Hpres9, Hreg0_8, Hreg0_3. reflexivity. }
  split.
  { rewrite Hreg24_9, Hreg24_8. reflexivity. }
  split.
  { exact Hreg29_9. }
  split.
  { rewrite Hpres9, Hreg30_8, Hreg30_3. reflexivity. }
  { exact Hready9. }
Qed.

Lemma a64_run_pdec_call1_pre :
  forall bound tn L s rest v ret,
    A64GuestStateOk bound tn L s ->
    a64_pc s = 40%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_pdec_program rest) ->
    a64_halted s = false ->
    a64_reg s 5 = a64_pdec_tens v ->
    a64_reg s 6 = N.land v a64_mask32 ->
    a64_reg s 7 = 10%N ->
    a64_reg s 24 = a64_uart_base ->
    a64_reg s 29 = ret ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pc (a64_run 2%nat s) = 0%N /\
    A64GuestStateOk bound tn L (a64_run 2%nat s) /\
    a64_halted (a64_run 2%nat s) = false /\
    a64_uart_overwrite_ok (a64_mem (a64_run 2%nat s))
      (a64_program_mem a64_pdec_program rest) /\
    a64_out (a64_run 2%nat s) = a64_out s /\
    a64_reg (a64_run 2%nat s) 0 =
      a64_add_w (a64_pdec_tens v) 0x30%N /\
    a64_reg (a64_run 2%nat s) 5 = a64_pdec_tens v /\
    a64_reg (a64_run 2%nat s) 6 = N.land v a64_mask32 /\
    a64_reg (a64_run 2%nat s) 7 = 10%N /\
    a64_reg (a64_run 2%nat s) 24 = a64_uart_base /\
    a64_reg (a64_run 2%nat s) 29 = ret /\
    a64_reg (a64_run 2%nat s) 30 = 48%N /\
    a64_ubfx_val false
      (N.land
        (a64_mem (a64_run 2%nat s)
          (a64_offset_addr (a64_reg (a64_run 2%nat s) 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N.
Proof.
  intros bound tn L s rest v ret Hstate Hpc Hok Hhalt
    H5 H6 H7 H24 H29 Hready.
  set (s1 := a64_set_pc
    (a64_exec (a64_add_w_imm 0 5 0x30%N) s) 44%N).
  set (s2 := a64_set_pc (a64_set_reg s1 30 48%N) 0%N).
  assert (Hk10 : (10 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hk11 : (11 < length a64_pdec_program)%nat) by (simpl; lia).
  assert (Hpc10 : a64_pc s = N.of_nat (4 * 10)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc11 : a64_pc s1 = N.of_nat (4 * 11)%nat) by reflexivity.
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. rewrite a64_exec_pdec_add30. exact Hhalt. }
  assert (Hmem1 : a64_mem s1 = a64_mem s).
  { unfold s1. rewrite a64_exec_pdec_add30.
    cbn [a64_mem a64_set_pc a64_set_reg]. reflexivity. }
  assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem1. exact (Hok a Ha). }
  assert (Hout1 : a64_out s1 = a64_out s).
  { unfold s1. rewrite a64_exec_pdec_add30.
    cbn [a64_out a64_set_pc a64_set_reg]. reflexivity. }
  assert (Hstate1 : A64GuestStateOk bound tn L s1).
  { unfold s1. rewrite a64_exec_pdec_add30.
    apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_uart_nth_noncontrol a64_pdec_program rest
      10%nat s (a64_add_w_imm 0 5 0x30%N)
      Hk10 ltac:(lia) eq_refl a64_decode_pdec_add30
      Hpc10 Hok Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1. rewrite Hpc.
    cbn [Nat.mul N.of_nat N.add]. reflexivity. }
  assert (Hreg0_s1 : a64_reg s1 0 =
    a64_add_w (a64_pdec_tens v) 0x30%N).
  { unfold s1. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    rewrite H5, a64_pdec_imm30. reflexivity. }
  assert (Hreg5_s1 : a64_reg s1 5 = a64_pdec_tens v).
  { unfold s1. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H5. }
  assert (Hreg6_s1 : a64_reg s1 6 = N.land v a64_mask32).
  { unfold s1. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H6. }
  assert (Hreg7_s1 : a64_reg s1 7 = 10%N).
  { unfold s1. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H7. }
  assert (Hreg24_s1 : a64_reg s1 24 = a64_uart_base).
  { unfold s1. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H24. }
  assert (Hreg29_s1 : a64_reg s1 29 = ret).
  { unfold s1. rewrite a64_exec_pdec_add30.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb]. exact H29. }
  assert (Hpc11lit : a64_pc s1 = 44%N).
  { rewrite Hpc11. reflexivity. }
  assert (Hpc11eq : N.add (a64_pc s1) 4%N = 48%N).
  { rewrite Hpc11lit. vm_compute. reflexivity. }
  assert (Hrel11 : a64_rel_target (a64_pc s1) 0x3FFFFF5%N = 0%N).
  { rewrite Hpc11lit. apply a64_rel_target_pdec_bl1. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_uart_nth_control a64_pdec_program rest
      11%nat s1 (a64_bl 0x3FFFFF5%N)
      Hk11 ltac:(lia) eq_refl a64_decode_pdec_bl1
      Hpc11 Hok1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw, a64_exec_pdec_bl1, Hpc11eq, Hrel11.
    unfold s2. reflexivity. }
  assert (Hstate2 : A64GuestStateOk bound tn L s2).
  { unfold s2. apply a64_guest_state_ok_set_pc.
    apply a64_guest_state_ok_set_reg_work; try lia; exact Hstate1. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. cbn [a64_halted a64_set_pc a64_set_reg]. exact Hhalt1. }
  assert (Hmem2 : a64_mem s2 = a64_mem s).
  { unfold s2. cbn [a64_mem a64_set_pc a64_set_reg]. exact Hmem1. }
  assert (Hout2 : a64_out s2 = a64_out s).
  { unfold s2. cbn [a64_out a64_set_pc a64_set_reg]. exact Hout1. }
  assert (Hok2 : a64_uart_overwrite_ok (a64_mem s2)
    (a64_program_mem a64_pdec_program rest)).
  { intros a Ha. rewrite Hmem2. exact (Hok a Ha). }
  assert (Hreg0_s2 : a64_reg s2 0 =
    a64_add_w (a64_pdec_tens v) 0x30%N).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg0_s1. }
  assert (Hreg5_s2 : a64_reg s2 5 = a64_pdec_tens v).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg5_s1. }
  assert (Hreg6_s2 : a64_reg s2 6 = N.land v a64_mask32).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg6_s1. }
  assert (Hreg7_s2 : a64_reg s2 7 = 10%N).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg7_s1. }
  assert (Hreg24_s2 : a64_reg s2 24 = a64_uart_base).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg24_s1. }
  assert (Hreg29_s2 : a64_reg s2 29 = ret).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    exact Hreg29_s1. }
  assert (Hreg30_s2 : a64_reg s2 30 = 48%N).
  { unfold s2. cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hpc_s2 : a64_pc s2 = 0%N).
  { unfold s2. reflexivity. }
  assert (Hready2 : a64_ubfx_val false
    (N.land
      (a64_mem s2 (a64_offset_addr (a64_reg s2 24) 6%N))
      a64_mask32) 5%N 1%N = 0%N).
  { rewrite Hreg24_s2, Hmem2, <- H24. exact Hready. }
  assert (Hrun2 : a64_run 2%nat s = s2).
  { change (a64_step (a64_step s) = s2).
    rewrite Hstep1, Hstep2. reflexivity. }
  rewrite Hrun2.
  split.
  { exact Hpc_s2. }
  split.
  { exact Hstate2. }
  split.
  { exact Hhalt2. }
  split.
  { exact Hok2. }
  split.
  { exact Hout2. }
  split.
  { exact Hreg0_s2. }
  split.
  { exact Hreg5_s2. }
  split.
  { exact Hreg6_s2. }
  split.
  { exact Hreg7_s2. }
  split.
  { exact Hreg24_s2. }
  split.
  { exact Hreg29_s2. }
  split.
  { exact Hreg30_s2. }
  { exact Hready2. }
Qed.

Lemma a64_run_pdec_program_zero :
  forall bound tn L s rest,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 20%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_pdec_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pdec_tens (a64_reg s 0) = 0%N ->
    a64_pc (a64_run 14%nat s) =
      N.land (a64_reg s 30) a64_mask64 /\
    A64GuestStateOk bound tn L (a64_run 14%nat s) /\
    a64_halted (a64_run 14%nat s) = false /\
    a64_out (a64_run 14%nat s) =
      a64_out s ++ [a64_pdec_digit (a64_pdec_ones (a64_reg s 0))] /\
    a64_uart_overwrite_ok (a64_mem (a64_run 14%nat s))
      (a64_program_mem a64_pdec_program rest) /\
    a64_reg (a64_run 14%nat s) 0 =
      a64_add_w (a64_pdec_ones (a64_reg s 0)) 0x30%N /\
    a64_reg (a64_run 14%nat s) 24 = a64_uart_base /\
    a64_reg (a64_run 14%nat s) 29 =
      N.land (a64_reg s 30) a64_mask64 /\
    a64_reg (a64_run 14%nat s) 30 = 60%N /\
    a64_ubfx_val false
      (N.land
        (a64_mem (a64_run 14%nat s)
          (a64_offset_addr (a64_reg (a64_run 14%nat s) 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N.
Proof.
  intros bound tn L s rest Hb Hstate Hpc Hok Hhalt H24 Hready Hzero.
  pose proof (a64_run_pdec_prefix bound tn L s rest
    Hstate Hpc Hok Hhalt H24 Hready) as Hpre.
  destruct Hpre as (Hpc5 & Hstate5 & Hhalt5 & Hok5 & Hout5 &
    Hreg5_5 & Hreg6_5 & Hreg7_5 & Hreg0_5 & Hreg24_5 &
    Hreg29_5 & Hreg30_5 & Hready5).
  set (s5 := a64_run 5%nat s) in *.
  assert (Heqb : N.eqb (a64_pdec_tens (a64_reg s 0)) 0%N = true).
  { apply N.eqb_eq. exact Hzero. }
  assert (Hpc48 : a64_pc s5 = 48%N).
  { rewrite Hpc5, Heqb. reflexivity. }
  pose proof (a64_run_pdec_suffix bound tn L s5 rest (a64_reg s 0)
    (N.land (a64_reg s 30) a64_mask64)
    Hb Hstate5 Hpc48 Hok5 Hhalt5 Hreg5_5 Hreg6_5 Hreg7_5
    Hreg24_5 Hreg29_5 Hready5) as Hsuf.
  destruct Hsuf as (Hpc9 & Hstate9 & Hhalt9 & Hout9 & Hok9 &
    Hreg0_9 & Hreg24_9 & Hreg29_9 & Hreg30_9 & Hready9).
  assert (Hrun14 : a64_run 14%nat s = a64_run 9%nat s5).
  { unfold s5. replace 14%nat with (5 + 9)%nat by lia.
    rewrite a64_run_add. reflexivity. }
  rewrite Hrun14.
  split.
  { exact Hpc9. }
  split.
  { exact Hstate9. }
  split.
  { exact Hhalt9. }
  split.
  { rewrite Hout9, Hout5. reflexivity. }
  split.
  { exact Hok9. }
  split.
  { exact Hreg0_9. }
  split.
  { exact Hreg24_9. }
  split.
  { exact Hreg29_9. }
  split.
  { exact Hreg30_9. }
  { exact Hready9. }
Qed.

Lemma a64_run_pdec_program_nonzero :
  forall bound tn L s rest,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_pc s = 20%N ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_program_mem a64_pdec_program rest) ->
    a64_halted s = false ->
    a64_reg s 24 = a64_uart_base ->
    a64_ubfx_val false
      (N.land
        (a64_mem s (a64_offset_addr (a64_reg s 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N ->
    a64_pdec_tens (a64_reg s 0) <> 0%N ->
    a64_pc (a64_run 21%nat s) =
      N.land (a64_reg s 30) a64_mask64 /\
    A64GuestStateOk bound tn L (a64_run 21%nat s) /\
    a64_halted (a64_run 21%nat s) = false /\
    a64_out (a64_run 21%nat s) =
      a64_out s ++
        [a64_pdec_digit (a64_pdec_tens (a64_reg s 0));
         a64_pdec_digit (a64_pdec_ones (a64_reg s 0))] /\
    a64_uart_overwrite_ok (a64_mem (a64_run 21%nat s))
      (a64_program_mem a64_pdec_program rest) /\
    a64_reg (a64_run 21%nat s) 0 =
      a64_add_w (a64_pdec_ones (a64_reg s 0)) 0x30%N /\
    a64_reg (a64_run 21%nat s) 24 = a64_uart_base /\
    a64_reg (a64_run 21%nat s) 29 =
      N.land (a64_reg s 30) a64_mask64 /\
    a64_reg (a64_run 21%nat s) 30 = 60%N /\
    a64_ubfx_val false
      (N.land
        (a64_mem (a64_run 21%nat s)
          (a64_offset_addr (a64_reg (a64_run 21%nat s) 24) 6%N))
        a64_mask32) 5%N 1%N = 0%N.
Proof.
  intros bound tn L s rest Hb Hstate Hpc Hok Hhalt H24 Hready Hne.
  pose proof (a64_run_pdec_prefix bound tn L s rest
    Hstate Hpc Hok Hhalt H24 Hready) as Hpre.
  destruct Hpre as (Hpc5 & Hstate5 & Hhalt5 & Hok5 & Hout5 &
    Hreg5_5 & Hreg6_5 & Hreg7_5 & Hreg0_5 & Hreg24_5 &
    Hreg29_5 & Hreg30_5 & Hready5).
  set (s5 := a64_run 5%nat s) in *.
  assert (Heqb : N.eqb (a64_pdec_tens (a64_reg s 0)) 0%N = false).
  { destruct (N.eqb (a64_pdec_tens (a64_reg s 0)) 0%N) eqn:E.
    - exfalso. apply Hne. apply N.eqb_eq. exact E.
    - reflexivity. }
  assert (Hpc40 : a64_pc s5 = 40%N).
  { rewrite Hpc5, Heqb. reflexivity. }
  pose proof (a64_run_pdec_call1_pre bound tn L s5 rest (a64_reg s 0)
    (N.land (a64_reg s 30) a64_mask64)
    Hstate5 Hpc40 Hok5 Hhalt5 Hreg5_5 Hreg6_5 Hreg7_5
    Hreg24_5 Hreg29_5 Hready5) as Hcall1.
  destruct Hcall1 as (Hpc7 & Hstate7 & Hhalt7 & Hok7 & Hout7 &
    Hreg0_7 & Hreg5_7 & Hreg6_7 & Hreg7_7 & Hreg24_7 &
    Hreg29_7 & Hreg30_7 & Hready7).
  set (s7 := a64_run 2%nat s5) in *.
  pose proof (a64_run_pdec_uart_call bound tn L s7 rest
    Hb Hstate7 Hpc7 Hok7 Hhalt7 Hreg24_7 Hready7) as Hcall.
  destruct Hcall as (Hpc12ret & Hstate12 & Hhalt12 & Hout12 & Hok12 &
    Hreg0_12 & Hreg24_12 & Hreg29_12 & Hreg30_12 & Hready12 & Hpres12).
  set (s12 := a64_run 5%nat s7) in *.
  assert (Hpc48 : a64_pc s12 = 48%N).
  { rewrite Hpc12ret, Hreg30_7. reflexivity. }
  assert (Hreg5_12 : a64_reg s12 5 = a64_pdec_tens (a64_reg s 0)).
  { rewrite (Hpres12 5%nat ltac:(lia)). exact Hreg5_7. }
  assert (Hreg6_12 : a64_reg s12 6 = N.land (a64_reg s 0) a64_mask32).
  { rewrite (Hpres12 6%nat ltac:(lia)). exact Hreg6_7. }
  assert (Hreg7_12 : a64_reg s12 7 = 10%N).
  { rewrite (Hpres12 7%nat ltac:(lia)). exact Hreg7_7. }
  assert (Hdigit1 : N.land (a64_reg s7 0) 0xFF%N =
    a64_pdec_digit (a64_pdec_tens (a64_reg s 0))).
  { rewrite Hreg0_7. unfold a64_pdec_digit. reflexivity. }
  assert (Hout12full : a64_out s12 =
    a64_out s ++
      [a64_pdec_digit (a64_pdec_tens (a64_reg s 0))]).
  { rewrite Hout12, Hout7, Hout5, Hdigit1. reflexivity. }
  assert (Hreg29_12ret :
    a64_reg s12 29 = N.land (a64_reg s 30) a64_mask64).
  { rewrite Hreg29_12, Hreg29_7. reflexivity. }
  pose proof (a64_run_pdec_suffix bound tn L s12 rest (a64_reg s 0)
    (N.land (a64_reg s 30) a64_mask64)
    Hb Hstate12 Hpc48 Hok12 Hhalt12 Hreg5_12 Hreg6_12 Hreg7_12
    Hreg24_12 Hreg29_12ret Hready12) as Hsuf.
  destruct Hsuf as (Hpc21 & Hstate21 & Hhalt21 & Hout21 & Hok21 &
    Hreg0_21 & Hreg24_21 & Hreg29_21 & Hreg30_21 & Hready21).
  assert (Hrun7 : a64_run 7%nat s = s7).
  { unfold s7, s5. replace 7%nat with (5 + 2)%nat by lia.
    rewrite a64_run_add. reflexivity. }
  assert (Hrun12 : a64_run 12%nat s = s12).
  { unfold s12. rewrite <- Hrun7.
    replace 12%nat with (7 + 5)%nat by lia.
    rewrite a64_run_add. reflexivity. }
  assert (Hrun21 : a64_run 21%nat s = a64_run 9%nat s12).
  { rewrite <- Hrun12.
    replace 21%nat with (12 + 9)%nat by lia.
    rewrite a64_run_add. reflexivity. }
  rewrite Hrun21.
  split.
  { exact Hpc21. }
  split.
  { exact Hstate21. }
  split.
  { exact Hhalt21. }
  split.
  { rewrite Hout21, Hout12full. rewrite <- app_assoc. reflexivity. }
  split.
  { exact Hok21. }
  split.
  { exact Hreg0_21. }
  split.
  { exact Hreg24_21. }
  split.
  { exact Hreg29_21. }
  split.
  { exact Hreg30_21. }
  { exact Hready21. }
Qed.

Lemma a64_pdec_digit_of_nat_small :
  forall n,
    (n < 10)%nat ->
    a64_pdec_digit (N.of_nat n) = N.of_nat (n + 48)%nat.
Proof.
  intros n Hn.
  pose proof a64_two32_gt_256 as H256.
  unfold a64_pdec_digit, a64_add_w.
  assert (Hadd : N.add (N.of_nat n) 0x30%N =
    N.of_nat (n + 48)%nat).
  { apply N2Nat.inj.
    rewrite N2Nat.inj_add, !Nat2N.id.
    change (N.to_nat 0x30%N) with 48%nat.
    reflexivity. }
  assert (Hlt32 : (n + 48 < 2 ^ 32)%nat) by lia.
  assert (Hland32 : N.land (N.of_nat (n + 48)%nat) a64_mask32 =
    N.of_nat (n + 48)%nat).
  { apply a64_land_nat_counter. exact Hlt32. }
  assert (Hlt256 : N.of_nat (n + 48)%nat < 256%N).
  { change (N.of_nat (n + 48)%nat < N.of_nat 256%nat).
    apply a64_N_of_nat_lt_of_nat_lt. lia. }
  assert (Hbyte : N.land (N.of_nat (n + 48)%nat) 0xFF%N =
    N.of_nat (n + 48)%nat).
  { change (N.land (N.of_nat (n + 48)%nat) (N.ones 8) =
      N.of_nat (n + 48)%nat).
    rewrite N.land_ones.
    change (N.modulo (N.of_nat (n + 48)%nat) 256%N =
      N.of_nat (n + 48)%nat).
    apply N.mod_small. exact Hlt256. }
  rewrite Hadd, Hland32, Hbyte. reflexivity.
Qed.

Lemma a64_pdec_tens_of_nat :
  forall n,
    (n < 100)%nat ->
    a64_pdec_tens (N.of_nat n) = N.of_nat (n / 10)%nat.
Proof.
  intros n Hn.
  pose proof a64_two32_gt_256 as H256.
  unfold a64_pdec_tens, a64_udiv_val, a64_width_mask.
  cbn zeta.
  assert (Hlandn : N.land (N.of_nat n) a64_mask32 = N.of_nat n).
  { apply a64_land_nat_counter. lia. }
  assert (Hland10 : N.land 10%N a64_mask32 = 10%N)
    by (vm_compute; reflexivity).
  assert (Hneq : N.eqb 10%N 0%N = false)
    by (vm_compute; reflexivity).
  rewrite Hlandn, Hland10, Hneq.
  assert (Hdiv : N.div (N.of_nat n) 10%N =
    N.of_nat (n / 10)%nat).
  { apply N2Nat.inj.
    rewrite N2Nat.inj_div, !Nat2N.id.
    change (N.to_nat 10%N) with 10%nat.
    reflexivity. }
  rewrite Hdiv.
  assert (Hq256 : (n / 10 < 256)%nat).
  { apply (Nat.div_lt_upper_bound n 10 256); [lia | nia]. }
  apply a64_land_nat_counter.
  exact (Nat.lt_trans (n / 10) 256 (2 ^ 32) Hq256 H256).
Qed.

Lemma a64_pdec_ones_of_nat :
  forall n,
    (n < 100)%nat ->
    a64_pdec_ones (N.of_nat n) = N.of_nat (n mod 10)%nat.
Proof.
  intros n Hn.
  pose proof a64_two32_gt_256 as H256.
  unfold a64_pdec_ones, a64_msub_val, a64_width_mask.
  cbn zeta.
  pose proof (a64_pdec_tens_of_nat n Hn) as Htens.
  assert (Hlandq :
    N.land (a64_pdec_tens (N.of_nat n)) a64_mask32 =
    a64_pdec_tens (N.of_nat n)).
  { apply N_land_mask32_idem. }
  assert (Hland10 : N.land 10%N a64_mask32 = 10%N)
    by (vm_compute; reflexivity).
  assert (Hlandn : N.land (N.of_nat n) a64_mask32 = N.of_nat n).
  { apply a64_land_nat_counter. lia. }
  rewrite Hlandq, Hland10, Hlandn, Htens.
  assert (Hmul : N.mul (N.of_nat (n / 10)%nat) 10%N =
    N.of_nat ((n / 10) * 10)%nat).
  { apply N2Nat.inj.
    rewrite N2Nat.inj_mul, !Nat2N.id.
    change (N.to_nat 10%N) with 10%nat.
    reflexivity. }
  assert (Hmod : (n = 10 * (n / 10) + n mod 10)%nat).
  { apply Nat.div_mod. lia. }
  assert (Hprod256 : ((n / 10) * 10 < 256)%nat) by nia.
  assert (Hlandprod :
    N.land (N.mul (N.of_nat (n / 10)%nat) 10%N) a64_mask32 =
    N.of_nat ((n / 10) * 10)%nat).
  { rewrite Hmul. apply a64_land_nat_counter.
    exact (Nat.lt_trans ((n / 10) * 10) 256 (2 ^ 32)
      Hprod256 H256). }
  rewrite Hlandprod.
  assert (Hsub : a64_sub_w (N.of_nat n)
      (N.of_nat ((n / 10) * 10)%nat) =
      N.of_nat (n mod 10)%nat).
  { apply N2Nat.inj.
    rewrite a64_to_nat_sub_w.
    - rewrite !Nat2N.id. lia.
    - apply N_of_nat_lt_two32. lia.
    - rewrite !Nat2N.id. lia. }
  rewrite Hsub. reflexivity.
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
Print Assumptions a64_guest_state_ok_base21.
Print Assumptions a64_guest_reg_addr_neq_small.
Print Assumptions a64_guest_str_w_idx_fetch32_of_nat.
Print Assumptions a64_guest_str_w_idx_fetch_program_nth.
Print Assumptions a64_guest_str_w_idx_fetch32_4.
Print Assumptions a64_decode_h_movi_str.
Print Assumptions a64_run_h_movi_program.
Print Assumptions a64_decode_h_movhi_ldr.
Print Assumptions a64_decode_h_movhi_ubfx.
Print Assumptions a64_decode_h_movhi_orr.
Print Assumptions a64_decode_h_movhi_str.
Print Assumptions a64_rel_target_h_movhi.
Print Assumptions a64_exec_h_movhi_ldr.
Print Assumptions a64_exec_h_movhi_ubfx.
Print Assumptions a64_exec_h_movhi_orr.
Print Assumptions a64_guest_state_ok_set_reg_work.
Print Assumptions a64_run_h_movhi_program.
Print Assumptions a64_guest_lp_set_k_overwrite.
Print Assumptions a64_guest_state_ok_set_flag_reg.
Print Assumptions a64_guest_state_ok_set_nzcv.
Print Assumptions a64_decode_fin_z_str.
Print Assumptions a64_decode_fin_z_cmp.
Print Assumptions a64_decode_fin_z_cset.
Print Assumptions a64_decode_fin_z_lsl.
Print Assumptions a64_rel_target_fin_z.
Print Assumptions a64_exec_fin_z_cmp.
Print Assumptions a64_exec_fin_z_cset.
Print Assumptions a64_exec_fin_z_lsl.
Print Assumptions a64_shift_lsl_one_bool.
Print Assumptions a64_run_fin_z_program.
Print Assumptions a64_decode_fin_zl_cset.
Print Assumptions a64_decode_fin_zl_lsl.
Print Assumptions a64_decode_fin_zl_orr.
Print Assumptions a64_rel_target_fin_zl.
Print Assumptions a64_exec_fin_zl_cset.
Print Assumptions a64_exec_fin_zl_lsl.
Print Assumptions a64_exec_fin_zl_orr.
Print Assumptions a64_orr_fin_zl_value.
Print Assumptions a64_run_fin_zl_program.
Print Assumptions a64_guest_state_ok_ldr_w_guest_reg_ri.
Print Assumptions a64_decode_h_shift_ubfx.
Print Assumptions a64_decode_h_shift_ldr.
Print Assumptions a64_decode_h_shift_op.
Print Assumptions a64_rel_target_h_shift.
Print Assumptions a64_exec_h_shift_ubfx.
Print Assumptions a64_exec_h_shift_ldr.
Print Assumptions a64_exec_h_shift_op.
Print Assumptions a64_run_h_shift_program.
Print Assumptions a64_decode_h_addsub_ldr14.
Print Assumptions a64_decode_h_addsub_op.
Print Assumptions a64_decode_h_addsub_cset.
Print Assumptions a64_exec_h_addsub_ldr14.
Print Assumptions a64_exec_h_addsub_op.
Print Assumptions a64_exec_h_addsub_cset.
Print Assumptions a64_run_h_addsub_program.
Print Assumptions a64_decode_h_cmp_cmp.
Print Assumptions a64_decode_h_cmp_cset_eq.
Print Assumptions a64_decode_h_cmp_lsl.
Print Assumptions a64_decode_h_cmp_cset_lo.
Print Assumptions a64_decode_h_cmp_orr.
Print Assumptions a64_rel_target_h_cmp.
Print Assumptions a64_exec_h_cmp_cmp.
Print Assumptions a64_exec_h_cmp_cset_eq.
Print Assumptions a64_exec_h_cmp_lsl.
Print Assumptions a64_exec_h_cmp_cset_lo.
Print Assumptions a64_exec_h_cmp_orr.
Print Assumptions a64_orr_h_cmp_value.
Print Assumptions a64_run_h_cmp_program.
Print Assumptions a64_decode_h_ld_add.
Print Assumptions a64_decode_h_ld_and.
Print Assumptions a64_decode_h_ld_ldrx.
Print Assumptions a64_decode_h_ld_ubfx.
Print Assumptions a64_decode_h_ld_str.
Print Assumptions a64_rel_target_h_ld.
Print Assumptions a64_exec_h_ld_add.
Print Assumptions a64_exec_h_ld_and.
Print Assumptions a64_exec_h_ld_ldrx.
Print Assumptions a64_exec_h_ld_ubfx.
Print Assumptions a64_run_h_ld_program.
Print Assumptions a64_guest_cell_addr_nat_neq_small.
Print Assumptions a64_guest_str_x_idx_fetch32_of_nat.
Print Assumptions a64_guest_mem_ok_str_x_idx.
Print Assumptions a64_decode_h_tick_mrsvt.
Print Assumptions a64_decode_h_tick_mrsfrq.
Print Assumptions a64_decode_h_tick_movz.
Print Assumptions a64_decode_h_tick_mul.
Print Assumptions a64_decode_h_tick_udiv.
Print Assumptions a64_decode_h_tick_str.
Print Assumptions a64_exec_h_tick_mrsvt.
Print Assumptions a64_exec_h_tick_mrsfrq.
Print Assumptions a64_exec_h_tick_movz.
Print Assumptions a64_exec_h_tick_mul.
Print Assumptions a64_exec_h_tick_udiv.
Print Assumptions a64_run_h_tick_program.
Print Assumptions a64_decode_h_jmpf_ubfx.
Print Assumptions a64_decode_h_jmpf_and.
Print Assumptions a64_rel_target_h_jmpf.
Print Assumptions a64_exec_h_jmpf_ubfx.
Print Assumptions a64_exec_h_jmpf_and.
Print Assumptions a64_guest_state_ok_set_guest_pc_reg.
Print Assumptions a64_guest_state_ok_set_guest_pc_value.
Print Assumptions a64_run_h_jmpf_program.
Print Assumptions a64_decode_h_cmps_cset_lt.
Print Assumptions a64_exec_h_cmps_cset_lt.
Print Assumptions a64_orr_h_cmps_value.
Print Assumptions a64_run_h_cmps_program.
Print Assumptions N_testbit_high_of_lt_pow2.
Print Assumptions N_land_shiftl_low_zero.
Print Assumptions N_land_mask32_lt_two32.
Print Assumptions N_shiftl16_lt_two64_of_lt_two32.
Print Assumptions N_land_shiftl_high_zero.
Print Assumptions N_lor_add_three_disjoint.
Print Assumptions a64_logic_shift_val_true_orr_lsl16.
Print Assumptions a64_h_st_word.
Print Assumptions a64_guest_lp_set_mem.
Print Assumptions a64_guest_regs_ok_str_x_idx.
Print Assumptions a64_guest_mem_ok_str_x_idx_setN.
Print Assumptions a64_guest_state_ok_str_x_idx_setN.
Print Assumptions a64_h_st_program.
Print Assumptions a64_decode_h_st_ldr2.
Print Assumptions a64_decode_h_st_movz.
Print Assumptions a64_decode_h_st_movk.
Print Assumptions a64_decode_h_st_orr.
Print Assumptions a64_decode_h_st_str.
Print Assumptions a64_rel_target_h_st.
Print Assumptions a64_exec_h_st_ldr2.
Print Assumptions a64_exec_h_st_movz.
Print Assumptions a64_exec_h_st_movk.
Print Assumptions a64_exec_h_st_orr.
Print Assumptions a64_exec_h_st_str.
Print Assumptions a64_run_h_st_program.
Print Assumptions a64_guest_lp_set_pc_overwrite.
Print Assumptions a64_guest_state_ok_set_guest_pc_value_pc.
Print Assumptions a64_offset_guest_reg15.
Print Assumptions a64_guest_reg15_not_uart.
Print Assumptions a64_exec_str_w_guest15.
Print Assumptions a64_exec_str_w_reg.
Print Assumptions a64_guest_str_w_guest15_other.
Print Assumptions a64_guest_str_w_guest15_mem.
Print Assumptions a64_guest_regs_ok_str_w_guest15.
Print Assumptions a64_guest_state_ok_str_w_guest15.
Print Assumptions a64_exec_ldr_w_guest15_set_reg.
Print Assumptions a64_exec_ldr_w_idx_guest_set_reg.
Print Assumptions a64_decode_h_ctrl_ldr15.
Print Assumptions a64_decode_h_ctrl_ldridx.
Print Assumptions a64_decode_h_ctrl_and.
Print Assumptions a64_exec_h_ctrl_and.
Print Assumptions a64_rel_target_h_ret.
Print Assumptions a64_rel_target_h_jmpr.
Print Assumptions a64_h_ret_value.
Print Assumptions a64_h_ret_program.
Print Assumptions a64_run_h_ret_program.
Print Assumptions a64_h_jmpr_value.
Print Assumptions a64_h_jmpr_program.
Print Assumptions a64_run_h_jmpr_program.
Print Assumptions a64_guest_state_ok_reg20.
Print Assumptions a64_guest_str_w_guest15_fetch32_of_nat.
Print Assumptions a64_guest_str_w_guest15_fetch_program_nth.
Print Assumptions a64_decode_h_ctrl_str15.
Print Assumptions a64_rel_target_h_call.
Print Assumptions a64_rel_target_h_nop.
Print Assumptions a64_exec_h_call_mov.
Print Assumptions a64_h_nop_program.
Print Assumptions a64_run_h_nop_program.
Print Assumptions a64_h_call_program.
Print Assumptions a64_run_h_call_program.
Print Assumptions a64_h_callr_lp.
Print Assumptions a64_h_callr_value.
Print Assumptions a64_h_callr_program.
Print Assumptions a64_rel_target_h_callr.
Print Assumptions a64_run_h_callr_program.
Print Assumptions a64_decode_h_addi_sbfx.
Print Assumptions a64_decode_h_addi_cset.
Print Assumptions a64_exec_h_addi_sbfx.
Print Assumptions a64_exec_h_addi_cset.
Print Assumptions a64_h_addi_program.
Print Assumptions a64_run_h_addi_program.
Print Assumptions a64_decode_h_mul_w.
Print Assumptions a64_decode_h_mul_x.
Print Assumptions a64_decode_h_mul_lsr.
Print Assumptions a64_decode_h_mul_asr.
Print Assumptions a64_decode_h_mul_sbfx13.
Print Assumptions a64_decode_h_mul_sbfx14.
Print Assumptions a64_rel_target_h_mul.
Print Assumptions a64_exec_h_mul_w.
Print Assumptions a64_exec_h_mul_x.
Print Assumptions a64_exec_h_mul_lsr.
Print Assumptions a64_exec_h_mul_asr.
Print Assumptions a64_exec_h_mul_sbfx13.
Print Assumptions a64_exec_h_mul_sbfx14.
Print Assumptions a64_land_mask64_land_mask32.
Print Assumptions a64_h_mul_res.
Print Assumptions a64_h_mulhu_res.
Print Assumptions a64_h_mulh_res.
Print Assumptions a64_h_mul_program.
Print Assumptions a64_run_h_mul_program.
Print Assumptions a64_h_mulhu_program.
Print Assumptions a64_run_h_mulhu_program.
Print Assumptions a64_h_mulh_program.
Print Assumptions a64_run_h_mulh_program.
Print Assumptions a64_decode_h_bswapm_rev.
Print Assumptions a64_exec_h_bswapm_rev.
Print Assumptions a64_h_bswapm_value.
Print Assumptions a64_h_bswapm_program.
Print Assumptions a64_run_h_bswapm_program.
Print Assumptions a64_h_ldb_addr.
Print Assumptions a64_h_ldb_shifted.
Print Assumptions a64_h_ldb_index.
Print Assumptions a64_h_ldb_result.
Print Assumptions a64_h_ldb_program.
Print Assumptions a64_decode_h_ldb_add.
Print Assumptions a64_decode_h_ldb_lsr2.
Print Assumptions a64_decode_h_ldb_and.
Print Assumptions a64_decode_h_ldb_ldrx.
Print Assumptions a64_decode_h_ldb_ubfx4.
Print Assumptions a64_decode_h_ldb_lsl4.
Print Assumptions a64_decode_h_ldb_lsr1.
Print Assumptions a64_decode_h_ldb_ubfx1.
Print Assumptions a64_decode_h_ldb_str.
Print Assumptions a64_rel_target_h_ldb.
Print Assumptions a64_exec_h_ldb_add.
Print Assumptions a64_exec_h_ldb_lsr2.
Print Assumptions a64_exec_h_ldb_and.
Print Assumptions a64_exec_h_ldb_ldrx.
Print Assumptions a64_exec_h_ldb_ubfx4.
Print Assumptions a64_exec_h_ldb_lsl4.
Print Assumptions a64_exec_h_ldb_lsr1.
Print Assumptions a64_exec_h_ldb_ubfx1.
Print Assumptions a64_exec_h_ldb_str.
Print Assumptions a64_run_h_ldb_program.
Print Assumptions a64_h_divu_program.
Print Assumptions a64_decode_h_divu_cbz.
Print Assumptions a64_decode_h_divu_udiv.
Print Assumptions a64_decode_h_divu_bfin.
Print Assumptions a64_decode_h_divu_strzr.
Print Assumptions a64_decode_h_divu_movz.
Print Assumptions a64_decode_h_divu_bloop.
Print Assumptions a64_rel_target19_h_divu.
Print Assumptions a64_rel_target_h_divu_fin.
Print Assumptions a64_rel_target_h_divu_loop.
Print Assumptions a64_exec_h_divu_cbz.
Print Assumptions a64_exec_h_divu_udiv.
Print Assumptions a64_exec_h_divu_strzr.
Print Assumptions a64_exec_h_divu_strzr_reg.
Print Assumptions a64_exec_h_divu_movz.
Print Assumptions a64_N_eqb_zero_false_of_neq.
Print Assumptions a64_guest_state_ok_str_w_guest_zr.
Print Assumptions a64_guest_str_w_idx_zr_fetch32_of_nat.
Print Assumptions a64_guest_str_w_idx_zr_fetch_program_nth.
Print Assumptions a64_run_h_divu_nz.
Print Assumptions a64_run_h_divu_z.
Print Assumptions a64_h_modu_program.
Print Assumptions a64_decode_h_modu_cbz.
Print Assumptions a64_decode_h_modu_udiv.
Print Assumptions a64_decode_h_modu_msub.
Print Assumptions a64_rel_target19_h_modu.
Print Assumptions a64_rel_target_h_modu_fin.
Print Assumptions a64_rel_target_h_modu_loop.
Print Assumptions a64_exec_h_modu_cbz.
Print Assumptions a64_exec_h_modu_udiv.
Print Assumptions a64_exec_h_modu_msub.
Print Assumptions a64_exec_h_modu_str.
Print Assumptions a64_run_h_modu_nz.
Print Assumptions a64_run_h_modu_z.
Print Assumptions a64_h_dispq_value.
Print Assumptions a64_h_dispq_program.
Print Assumptions a64_decode_h_dispq_movz2.
Print Assumptions a64_decode_h_dispq_movz3.
Print Assumptions a64_decode_h_dispq_orr.
Print Assumptions a64_decode_h_dispq_str.
Print Assumptions a64_rel_target_h_dispq.
Print Assumptions a64_exec_h_dispq_movz2.
Print Assumptions a64_exec_h_dispq_movz3.
Print Assumptions a64_exec_h_dispq_orr.
Print Assumptions a64_exec_h_dispq_str.
Print Assumptions a64_run_h_dispq_program.
Print Assumptions a64_h_stb_result.
Print Assumptions a64_h_stb_program.
Print Assumptions a64_decode_h_stb_movz5.
Print Assumptions a64_decode_h_stb_lsl5.
Print Assumptions a64_decode_h_stb_bic.
Print Assumptions a64_decode_h_stb_ldr6.
Print Assumptions a64_decode_h_stb_ubfx6.
Print Assumptions a64_decode_h_stb_lsl6.
Print Assumptions a64_decode_h_stb_orr1.
Print Assumptions a64_decode_h_stb_movz7.
Print Assumptions a64_decode_h_stb_movk7.
Print Assumptions a64_decode_h_stb_orr7.
Print Assumptions a64_decode_h_stb_str7.
Print Assumptions a64_rel_target_h_stb.
Print Assumptions a64_exec_h_stb_movz5.
Print Assumptions a64_exec_h_stb_lsl5.
Print Assumptions a64_exec_h_stb_bic.
Print Assumptions a64_exec_h_stb_ldr6.
Print Assumptions a64_exec_h_stb_ubfx6.
Print Assumptions a64_exec_h_stb_lsl6.
Print Assumptions a64_exec_h_stb_orr1.
Print Assumptions a64_exec_h_stb_movz7.
Print Assumptions a64_exec_h_stb_movk7.
Print Assumptions a64_exec_h_stb_orr7.
Print Assumptions a64_exec_h_stb_str7.
Print Assumptions a64_run_h_stb_program.
Print Assumptions a64_uart_lt_guest_bases.
Print Assumptions a64_guest_reg_addr_neq_uart.
Print Assumptions a64_guest_cell_addr_neq_uart.
Print Assumptions a64_store_byte_reg.
Print Assumptions a64_store_byte_halted.
Print Assumptions a64_store_byte_uart_out.
Print Assumptions a64_guest_state_ok_store_uart.
Print Assumptions a64_uart_base_neq_small.
Print Assumptions a64_exec_h_putc_ldr13.
Print Assumptions a64_exec_h_putc_ldr14.
Print Assumptions a64_exec_h_putc_ubfx.
Print Assumptions a64_exec_h_putc_cbnz.
Print Assumptions a64_exec_h_putc_strb.
Print Assumptions a64_guest_store_uart_fetch32_of_nat.
Print Assumptions a64_decode_h_putc_ldr13.
Print Assumptions a64_decode_h_putc_ldr14.
Print Assumptions a64_decode_h_putc_ubfx.
Print Assumptions a64_decode_h_putc_cbnz.
Print Assumptions a64_decode_h_putc_strb.
Print Assumptions a64_rel_target_h_putc.
Print Assumptions a64_h_putc_program.
Print Assumptions a64_run_h_putc_program.
Print Assumptions a64_h_bool_result.
Print Assumptions a64_h_bool_program.
Print Assumptions a64_decode_h_bool0.
Print Assumptions a64_decode_h_bool1.
Print Assumptions a64_decode_h_bool2.
Print Assumptions a64_decode_h_bool3.
Print Assumptions a64_decode_h_bool4.
Print Assumptions a64_decode_h_bool5.
Print Assumptions a64_decode_h_bool6.
Print Assumptions a64_decode_h_bool7.
Print Assumptions a64_decode_h_bool8.
Print Assumptions a64_decode_h_bool9.
Print Assumptions a64_decode_h_bool10.
Print Assumptions a64_decode_h_bool11.
Print Assumptions a64_decode_h_bool12.
Print Assumptions a64_decode_h_bool13.
Print Assumptions a64_decode_h_bool14.
Print Assumptions a64_decode_h_bool15.
Print Assumptions a64_decode_h_bool16.
Print Assumptions a64_decode_h_bool17.
Print Assumptions a64_decode_h_bool18.
Print Assumptions a64_decode_h_bool19.
Print Assumptions a64_decode_h_bool20.
Print Assumptions a64_decode_h_bool21.
Print Assumptions a64_decode_h_bool22.
Print Assumptions a64_decode_h_bool23.
Print Assumptions a64_exec_h_bool0.
Print Assumptions a64_exec_h_bool1.
Print Assumptions a64_exec_h_bool2.
Print Assumptions a64_exec_h_bool3.
Print Assumptions a64_exec_h_bool4.
Print Assumptions a64_exec_h_bool5.
Print Assumptions a64_exec_h_bool6.
Print Assumptions a64_exec_h_bool7.
Print Assumptions a64_exec_h_bool8.
Print Assumptions a64_exec_h_bool9.
Print Assumptions a64_exec_h_bool10.
Print Assumptions a64_exec_h_bool11.
Print Assumptions a64_exec_h_bool12.
Print Assumptions a64_exec_h_bool13.
Print Assumptions a64_exec_h_bool14.
Print Assumptions a64_exec_h_bool15.
Print Assumptions a64_exec_h_bool16.
Print Assumptions a64_exec_h_bool17.
Print Assumptions a64_exec_h_bool18.
Print Assumptions a64_exec_h_bool19.
Print Assumptions a64_exec_h_bool20.
Print Assumptions a64_exec_h_bool21.
Print Assumptions a64_exec_h_bool22.
Print Assumptions a64_rel_target_h_bool.
Print Assumptions a64_run_h_bool_program.
Print Assumptions a64_h_vpeek_program.
Print Assumptions a64_h_vpeek_value.
Print Assumptions a64_decode_h_vpeek_cmp.
Print Assumptions a64_decode_h_vpeek_bcond.
Print Assumptions a64_decode_h_vpeek_ldrh.
Print Assumptions a64_decode_h_vpeek_str.
Print Assumptions a64_rel_target19_h_vpeek.
Print Assumptions a64_rel_target_h_vpeek_loop.
Print Assumptions a64_exec_h_vpeek_cmp.
Print Assumptions a64_exec_h_vpeek_bcond.
Print Assumptions a64_exec_h_vpeek_ldrh.
Print Assumptions a64_exec_h_vpeek_str.
Print Assumptions a64_run_h_vpeek_in.
Print Assumptions a64_run_h_vpeek_out.
Print Assumptions a64_h_keyq_program.
Print Assumptions a64_h_keyq_flag.
Print Assumptions a64_h_keyq_byte.
Print Assumptions a64_h_keyq_zf.
Print Assumptions a64_decode_h_keyq_ubfx14.
Print Assumptions a64_decode_h_keyq_b8.
Print Assumptions a64_decode_h_keyq_ldr2.
Print Assumptions a64_decode_h_keyq_ubfx2.
Print Assumptions a64_decode_h_keyq_cmp127.
Print Assumptions a64_decode_h_keyq_bne.
Print Assumptions a64_decode_h_keyq_movz2.
Print Assumptions a64_decode_h_keyq_b1.
Print Assumptions a64_rel_target_h_keyq_b8.
Print Assumptions a64_rel_target19_h_keyq_bne.
Print Assumptions a64_rel_target_h_keyq_loop.
Print Assumptions a64_exec_h_keyq_ubfx14.
Print Assumptions a64_exec_h_keyq_ldr2.
Print Assumptions a64_exec_h_keyq_ubfx2.
Print Assumptions a64_exec_h_keyq_cmp127.
Print Assumptions a64_exec_h_keyq_bne.
Print Assumptions a64_exec_h_keyq_movz2.
Print Assumptions a64_run_h_keyq_busy.
Print Assumptions a64_run_h_keyq_eq.
Print Assumptions a64_run_h_keyq_neq.
Print Assumptions a64_h_key_program.
Print Assumptions a64_decode_h_key_cbnz.
Print Assumptions a64_rel_target19_h_key_busy.
Print Assumptions a64_rel_target_h_key_krd.
Print Assumptions a64_rel_target19_h_key_bne.
Print Assumptions a64_rel_target_h_key_loop.
Print Assumptions a64_exec_h_key_cbnz.
Print Assumptions a64_run_h_key_eq.
Print Assumptions a64_run_h_key_neq.
Print Assumptions a64_h_vpoke_index.
Print Assumptions a64_h_vpoke_char.
Print Assumptions a64_h_vpoke_cell.
Print Assumptions a64_h_vpoke_eq.
Print Assumptions a64_h_vpoke_program.
Print Assumptions a64_decode_h_vpoke_ldr14.
Print Assumptions a64_decode_h_vpoke_ubfx14.
Print Assumptions a64_decode_h_vpoke_cmp.
Print Assumptions a64_decode_h_vpoke_hs_branch.
Print Assumptions a64_decode_h_b_eq1.
Print Assumptions a64_rel_target19_h_vpoke_hs.
Print Assumptions a64_rel_target19_h_vpoke_eq.
Print Assumptions a64_exec_h_vpoke_ldr14.
Print Assumptions a64_exec_h_vpoke_ubfx14.
Print Assumptions a64_exec_h_vpoke_cmp.
Print Assumptions a64_exec_h_vpoke_hs_branch.
Print Assumptions a64_exec_h_b_eq1.
Print Assumptions a64_run_h_vpoke_out.
Print Assumptions a64_run_h_vpoke_eq.
Print Assumptions a64_h_dispset_index.
Print Assumptions a64_h_dispset_high.
Print Assumptions a64_h_dispset_low.
Print Assumptions a64_h_dispset_eqbyte.
Print Assumptions a64_h_dispset_program.
Print Assumptions a64_decode_h_dispset_ldr.
Print Assumptions a64_decode_h_dispset_lsr.
Print Assumptions a64_decode_h_dispset_cbnz.
Print Assumptions a64_decode_h_dispset_ubfx13.
Print Assumptions a64_decode_h_dispset_cmp19.
Print Assumptions a64_rel_target19_h_dispset_cbnz.
Print Assumptions a64_exec_h_dispset_ldr.
Print Assumptions a64_exec_h_dispset_lsr.
Print Assumptions a64_exec_h_dispset_cbnz.
Print Assumptions a64_exec_h_dispset_ubfx13.
Print Assumptions a64_exec_h_dispset_cmp19.
Print Assumptions a64_run_h_dispset_high.
Print Assumptions a64_run_h_dispset_not_sentinel.
Print Assumptions a64_h_bcopy_count.
Print Assumptions a64_h_bcopy_program.
Print Assumptions a64_h_bfill_program.
Print Assumptions a64_decode_h_bcopy_ldr16.
Print Assumptions a64_decode_h_bcopy_cbz.
Print Assumptions a64_rel_target19_h_bcopy_zero.
Print Assumptions a64_exec_h_bcopy_ldr16.
Print Assumptions a64_exec_h_bcopy_cbz.
Print Assumptions a64_run_h_bcopy_zero.
Print Assumptions a64_run_h_bfill_zero.
Print Assumptions a64_h_stw_code.
Print Assumptions a64_h_stw_program.
Print Assumptions a64_decode_h_stw_ubfx14.
Print Assumptions a64_decode_h_stw_ubfx2_hi.
Print Assumptions a64_decode_h_stw_bl9.
Print Assumptions a64_decode_h_stw_lsl17.
Print Assumptions a64_decode_h_stw_ubfx2_lo.
Print Assumptions a64_decode_h_stw_bl6.
Print Assumptions a64_decode_h_stw_rev16.
Print Assumptions a64_decode_h_stw_orr_x.
Print Assumptions a64_decode_h_stw_orr_lsl.
Print Assumptions a64_decode_h_stw_str.
Print Assumptions a64_decode_h_stw_branch.
Print Assumptions a64_rel_target_h_stw_bl9.
Print Assumptions a64_rel_target_h_stw_bl6.
Print Assumptions a64_rel_target_h_stw_loop.
Print Assumptions a64_exec_h_stw_ubfx14.
Print Assumptions a64_exec_h_stw_ubfx2_hi.
Print Assumptions a64_exec_h_stw_bl9.
Print Assumptions a64_exec_h_stw_bl6.
Print Assumptions a64_exec_h_stw_lsl17.
Print Assumptions a64_exec_h_stw_ubfx2_lo.
Print Assumptions a64_exec_h_stw_rev16.
Print Assumptions a64_exec_h_stw_orr_x.
Print Assumptions a64_exec_h_stw_orr_lsl.
Print Assumptions a64_exec_h_stw_str.
Print Assumptions a64_guest_state_ok_of_same_layout.
Print Assumptions a64_h_stw_nth15.
Print Assumptions a64_h_stw_nth16.
Print Assumptions a64_h_stw_nth17.
Print Assumptions a64_h_stw_nth18.
Print Assumptions a64_h_stw_nth19.
Print Assumptions a64_h_stw_nth20.
Print Assumptions a64_h_stw_nth21.
Print Assumptions a64_run_h_stw_mkhead.
Print Assumptions a64_h_stw_lowA.
Print Assumptions a64_h_stw_addr.
Print Assumptions a64_h_stw_class4.
Print Assumptions a64_h_stw_hi2.
Print Assumptions a64_h_stw_lo2.
Print Assumptions a64_h_stw_payload.
Print Assumptions a64_h_stw_word.
Print Assumptions a64_run_h_stw_to_call1.
Print Assumptions a64_run_h_stw_after_call1.
Print Assumptions a64_run_h_stw_tail.
Print Assumptions a64_run_h_stw_program.
Print Assumptions a64_h_ldn_code.
Print Assumptions a64_h_ldn_program.
Print Assumptions a64_rel_target19_h_ldn_cls_bad.
Print Assumptions a64_run_h_ldn_cls.
Print Assumptions a64_h_ldn_cell.
Print Assumptions a64_h_ldn_hi_word.
Print Assumptions a64_h_ldn_lo_word.
Print Assumptions a64_h_ldn_hi_result.
Print Assumptions a64_h_ldn_lo_result.
Print Assumptions a64_h_ldn_success_word.
Print Assumptions a64_decode_h_ldn_lsr48.
Print Assumptions a64_decode_h_ldn_bl16.
Print Assumptions a64_decode_h_ldn_mov16.
Print Assumptions a64_decode_h_ldn_ubfx16.
Print Assumptions a64_decode_h_ldn_bl12.
Print Assumptions a64_rel_target_h_ldn_bl16.
Print Assumptions a64_rel_target_h_ldn_bl12.
Print Assumptions a64_exec_h_ldn_lsr48.
Print Assumptions a64_exec_h_ldn_bl16.
Print Assumptions a64_exec_h_ldn_mov16.
Print Assumptions a64_exec_h_ldn_ubfx16.
Print Assumptions a64_exec_h_ldn_bl12.
Print Assumptions a64_run_h_ldn_to_call1.
Print Assumptions a64_run_h_ldn_after_call1.
Print Assumptions a64_decode_h_ldn_cmp16.
Print Assumptions a64_decode_h_ldn_bhi7.
Print Assumptions a64_decode_h_ldn_cmp2.
Print Assumptions a64_decode_h_ldn_bhi5.
Print Assumptions a64_decode_h_ldn_lsl16.
Print Assumptions a64_decode_h_ldn_orr.
Print Assumptions a64_decode_h_ldn_b16.
Print Assumptions a64_decode_h_ldn_b13.
Print Assumptions a64_rel_target19_h_ldn_hi_taken.
Print Assumptions a64_rel_target19_h_ldn_lo_taken.
Print Assumptions a64_rel_target_h_ldn_loop_succ.
Print Assumptions a64_rel_target_h_ldn_loop_bad.
Print Assumptions a64_exec_h_ldn_cmp16.
Print Assumptions a64_exec_h_ldn_cmp2.
Print Assumptions a64_exec_h_ldn_bhi7.
Print Assumptions a64_exec_h_ldn_bhi5.
Print Assumptions a64_exec_h_ldn_lsl16.
Print Assumptions a64_exec_h_ldn_orr.
Print Assumptions a64_exec_h_ldn_mvn.
Print Assumptions a64_cond8_false_subs3.
Print Assumptions a64_cond8_true_subs3_ff.
Print Assumptions a64_run_h_ldn_post_success.
Print Assumptions a64_run_h_ldn_bad_block.
Print Assumptions a64_run_h_ldn_post_bad_high.
Print Assumptions a64_run_h_ldn_post_bad_low.
Print Assumptions a64_run_h_ldn_after_both_calls.
Print Assumptions a64_run_h_ldn_success.
Print Assumptions a64_run_h_ldn_bad_high.
Print Assumptions a64_run_h_ldn_bad_low.
Print Assumptions a64_store_byte_fetch32_of_nat.
Print Assumptions a64_uart_c_program.
Print Assumptions a64_decode_h_uartc_strb.
Print Assumptions a64_exec_h_uartc_strb.
Print Assumptions a64_run_uart_c_program.
Print Assumptions a64_program_bytes_app.
Print Assumptions a64_program_mem_app.
Print Assumptions a64_esc_br_code.
Print Assumptions a64_esc_br_program.
Print Assumptions a64_decode_h_esc_mov_x.
Print Assumptions a64_decode_h_esc_movz1b.
Print Assumptions a64_decode_h_esc_bl1.
Print Assumptions a64_decode_h_esc_movz5b.
Print Assumptions a64_decode_h_esc_bl2.
Print Assumptions a64_decode_h_esc_br.
Print Assumptions a64_rel_target_h_esc_bl1.
Print Assumptions a64_rel_target_h_esc_bl2.
Print Assumptions a64_shift_imm16_1b_hw0.
Print Assumptions a64_shift_imm16_5b_hw0.
Print Assumptions a64_exec_h_esc_mov_x.
Print Assumptions a64_exec_h_esc_movz1b.
Print Assumptions a64_exec_h_esc_movz5b.
Print Assumptions a64_exec_h_esc_bl1.
Print Assumptions a64_exec_h_esc_bl2.
Print Assumptions a64_exec_h_esc_br.
Print Assumptions a64_run_esc_br_to_call1.
Print Assumptions a64_run_esc_br_between_calls.
Print Assumptions a64_run_esc_br_total_split.
Print Assumptions a64_run_esc_br_after_call1.
Print Assumptions a64_run_esc_br_second_call.
Print Assumptions a64_run_esc_br_final_step.
Print Assumptions a64_run_esc_br_program.
Print Assumptions a64_run_esc_br_16_eq.
Print Assumptions a64_run_esc_br_program_16.
Print Assumptions a64_vga2ansi_value.
Print Assumptions a64_vga2ansi_program.
Print Assumptions a64_decode_vga2ansi0.
Print Assumptions a64_decode_vga2ansi1.
Print Assumptions a64_decode_vga2ansi2.
Print Assumptions a64_decode_vga2ansi3.
Print Assumptions a64_decode_vga2ansi4.
Print Assumptions a64_decode_vga2ansi5.
Print Assumptions a64_decode_vga2ansi6.
Print Assumptions a64_exec_vga2ansi0.
Print Assumptions a64_exec_vga2ansi1.
Print Assumptions a64_exec_vga2ansi2.
Print Assumptions a64_exec_vga2ansi3.
Print Assumptions a64_exec_vga2ansi4.
Print Assumptions a64_exec_vga2ansi5.
Print Assumptions a64_exec_vga2ansi6.
Print Assumptions a64_run_vga2ansi_program.
Print Assumptions a64_pdec_code.
Print Assumptions a64_pdec_program.
Print Assumptions a64_pdec_tens.
Print Assumptions a64_pdec_ones.
Print Assumptions a64_pdec_digit.
Print Assumptions a64_decode_pdec_mov_x.
Print Assumptions a64_decode_pdec_mov_w6.
Print Assumptions a64_decode_pdec_movz10.
Print Assumptions a64_decode_pdec_udiv.
Print Assumptions a64_decode_pdec_cbz.
Print Assumptions a64_decode_pdec_add30.
Print Assumptions a64_decode_pdec_bl1.
Print Assumptions a64_decode_pdec_msub.
Print Assumptions a64_decode_pdec_bl2.
Print Assumptions a64_decode_pdec_br.
Print Assumptions a64_rel_target_pdec_bl1.
Print Assumptions a64_rel_target_pdec_bl2.
Print Assumptions a64_rel_target_pdec_cbz.
Print Assumptions a64_shift_imm16_10.
Print Assumptions a64_pdec_imm30.
Print Assumptions a64_exec_pdec_mov_x.
Print Assumptions a64_exec_pdec_mov_w6.
Print Assumptions a64_exec_pdec_movz10.
Print Assumptions a64_exec_pdec_udiv.
Print Assumptions a64_exec_pdec_cbz.
Print Assumptions a64_exec_pdec_add30.
Print Assumptions a64_exec_pdec_bl1.
Print Assumptions a64_exec_pdec_msub.
Print Assumptions a64_exec_pdec_bl2.
Print Assumptions a64_exec_pdec_br.
Print Assumptions a64_pdec_udiv_masked.
Print Assumptions a64_pdec_msub_masked.
Print Assumptions a64_pdec_ones_is_masked.
Print Assumptions a64_pdec_tens_is_masked.
Print Assumptions a64_run_pdec_uart_call.
Print Assumptions a64_run_pdec_prefix.
Print Assumptions a64_run_pdec_final_step.
Print Assumptions a64_run_pdec_suffix_pre.
Print Assumptions a64_run_pdec_suffix.
Print Assumptions a64_run_pdec_call1_pre.
Print Assumptions a64_run_pdec_program_zero.
Print Assumptions a64_run_pdec_program_nonzero.
Print Assumptions a64_pdec_digit_of_nat_small.
Print Assumptions a64_pdec_tens_of_nat.
Print Assumptions a64_pdec_ones_of_nat.
