(** * Native AArch64 guest-layout address model

    The native AArch64 kernel keeps the 16 guest 32-bit registers in a
    word-indexed table at `0x43F00000` and accesses them as
    `x21 + 4*r`.  This module records the concrete layout constants,
    proves the indexed-addressing arithmetic used by the native
    `ldr w?, [x21, x9, lsl #2]` and `str w?, [x21, x9, lsl #2]`
    instructions, and exposes their effect on the guest table. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralA64Asm
  MinskyNaN16LiteralA64Exec MinskyNaN16LiteralA64Decode
  MinskyNaN16LiteralA64Step.

Open Scope N_scope.

Definition a64_guest_reg_base : N := 0x43F00000%N.
Definition a64_guest_mem_base : N := 0x44000000%N.
Definition a64_uart_base : N := 0x09000000%N.

Definition a64_guest_reg_addr (r : nat) : N :=
  N.add a64_guest_reg_base (N.mul 4%N (N.of_nat r)).

Lemma a64_guest_reg_addr_shift :
  forall r,
    N.add a64_guest_reg_base (N.shiftl (N.of_nat r) 2%N) =
    a64_guest_reg_addr r.
Proof.
  intro r.
  unfold a64_guest_reg_base, a64_guest_reg_addr.
  rewrite N.shiftl_mul_pow2.
  cbn [N.pow].
  rewrite N.mul_comm.
  reflexivity.
Qed.

Lemma a64_N_to_nat_guest_reg_base :
  N.to_nat a64_guest_reg_base = 1139802112%nat.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_guest_reg_addr_to_nat :
  forall r,
    N.to_nat (a64_guest_reg_addr r) =
    (N.to_nat a64_guest_reg_base + 4 * r)%nat.
Proof.
  intro r.
  unfold a64_guest_reg_addr.
  rewrite N2Nat.inj_add, N2Nat.inj_mul.
  rewrite Nat2N.id.
  change (N.to_nat 4%N) with 4%nat.
  rewrite Nat2N.id.
  reflexivity.
Qed.

Lemma a64_guest_reg_addr_lt_two64 :
  forall r,
    (r < 16)%nat ->
    (a64_guest_reg_addr r < 2 ^ 64)%N.
Proof.
  intros r Hr.
  assert (Hlt32 : (N.to_nat (a64_guest_reg_addr r) < 2 ^ 32)%nat).
  { rewrite a64_guest_reg_addr_to_nat, a64_N_to_nat_guest_reg_base.
    lia. }
  assert (Hp : (2 ^ 32 < 2 ^ 64)%nat).
  { change (2 ^ 32 < 2 ^ 64)%nat.
    apply Nat.pow_lt_mono_r. lia. }
  rewrite <- (N2Nat.id (a64_guest_reg_addr r)).
  apply a64_N_of_nat_lt_two64.
  eapply Nat.lt_trans; [exact Hlt32 | exact Hp].
Qed.

Lemma a64_guest_reg_idx_addr :
  forall r,
    (r < 16)%nat ->
    a64_idx_addr false a64_guest_reg_base (N.of_nat r) =
    a64_guest_reg_addr r.
Proof.
  intros r Hr.
  unfold a64_idx_addr.
  cbn [a64_idx_addr_scaled].
  rewrite <- a64_guest_reg_addr_shift.
  apply a64_N_land_mask64_small.
  apply a64_guest_reg_addr_lt_two64.
  exact Hr.
Qed.

Lemma a64_guest_reg_addr_inj :
  forall r1 r2,
    a64_guest_reg_addr r1 = a64_guest_reg_addr r2 ->
    r1 = r2.
Proof.
  intros r1 r2 H.
  apply (f_equal N.to_nat) in H.
  rewrite !a64_guest_reg_addr_to_nat in H.
  rewrite a64_N_to_nat_guest_reg_base in H.
  lia.
Qed.

Lemma a64_guest_ldr_w_idx_reg :
  forall s rt r,
    a64_reg s 21 = a64_guest_reg_base ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_reg (a64_exec (a64_ldr_w_idx rt 21 9) s) rt =
    N.land (a64_mem s (a64_guest_reg_addr r)) a64_mask32.
Proof.
  intros s rt r Hbase Hidx Hr.
  unfold a64_exec.
  cbn zeta.
  rewrite Hbase, Hidx.
  rewrite a64_guest_reg_idx_addr by exact Hr.
  apply a64_set_reg_same.
Qed.

Lemma a64_guest_ldr_w_idx_mem :
  forall s rt rn rm,
    a64_mem (a64_exec (a64_ldr_w_idx rt rn rm) s) = a64_mem s.
Proof. intros. reflexivity. Qed.

Lemma a64_guest_str_w_idx_mem :
  forall s rt r,
    a64_reg s 21 = a64_guest_reg_base ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    (rt < 31)%nat ->
    a64_mem (a64_exec (a64_str_w_idx rt 21 9) s)
      (a64_guest_reg_addr r) =
    N.land (a64_reg s rt) a64_mask32.
Proof.
  intros s rt r Hbase Hidx Hr Hrt.
  assert (Hneq : Nat.eqb rt 31 = false).
  { apply Nat.eqb_neq. lia. }
  unfold a64_exec.
  cbn zeta.
  rewrite Hbase, Hidx.
  rewrite a64_guest_reg_idx_addr by exact Hr.
  rewrite Hneq.
  cbn zeta.
  apply a64_set_mem_same.
Qed.

Lemma a64_guest_str_w_idx_other :
  forall s rt r x,
    a64_reg s 21 = a64_guest_reg_base ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    (rt < 31)%nat ->
    x <> a64_guest_reg_addr r ->
    a64_mem (a64_exec (a64_str_w_idx rt 21 9) s) x =
    a64_mem s x.
Proof.
  intros s rt r x Hbase Hidx Hr Hrt Hx.
  assert (Hneq : Nat.eqb rt 31 = false).
  { apply Nat.eqb_neq. lia. }
  unfold a64_exec.
  cbn zeta.
  rewrite Hbase, Hidx.
  rewrite a64_guest_reg_idx_addr by exact Hr.
  rewrite Hneq.
  cbn zeta.
  apply a64_set_mem_other.
  exact Hx.
Qed.

Lemma a64_guest_str_w_idx_other_reg :
  forall s rt r r',
    a64_reg s 21 = a64_guest_reg_base ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    (r' < 16)%nat ->
    (rt < 31)%nat ->
    r' <> r ->
    a64_mem (a64_exec (a64_str_w_idx rt 21 9) s)
      (a64_guest_reg_addr r') =
    a64_mem s (a64_guest_reg_addr r').
Proof.
  intros s rt r r' Hbase Hidx Hr Hr' Hrt Hne.
  apply a64_guest_str_w_idx_other; auto.
  intro Heq.
  exact (Hne (a64_guest_reg_addr_inj r' r Heq)).
Qed.

Print Assumptions a64_guest_reg_addr_shift.
Print Assumptions a64_guest_reg_addr_to_nat.
Print Assumptions a64_guest_reg_addr_lt_two64.
Print Assumptions a64_guest_reg_idx_addr.
Print Assumptions a64_guest_reg_addr_inj.
Print Assumptions a64_guest_ldr_w_idx_reg.
Print Assumptions a64_guest_ldr_w_idx_mem.
Print Assumptions a64_guest_str_w_idx_mem.
Print Assumptions a64_guest_str_w_idx_other.
Print Assumptions a64_guest_str_w_idx_other_reg.
