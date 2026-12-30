(** * Native AArch64 guest-layout address model

    The native AArch64 kernel keeps the 16 guest 32-bit registers in a
    word-indexed table at `0x43F00000` and accesses them as
    `x21 + 4*r`.  This module records the concrete layout constants,
    proves the indexed-addressing arithmetic used by the native
    `ldr w?, [x21, x9, lsl #2]` and `str w?, [x21, x9, lsl #2]`
    instructions, and exposes their effect on the guest table. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralA64Asm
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

Lemma a64_guest_reg_addr_lt_two64 :
  forall r,
    (r < 16)%nat ->
    (a64_guest_reg_addr r < 2 ^ 64)%N.
Proof.
  intros r Hr.
  destruct r as [|[|[|[|[|[|[|[|[|[|[|[|[|[|[|[|r]]]]]]]]]]]]]]]];
    try (exfalso; lia);
    vm_compute; reflexivity.
Qed.

Lemma a64_guest_reg_addr_inj :
  forall r1 r2,
    a64_guest_reg_addr r1 = a64_guest_reg_addr r2 ->
    r1 = r2.
Proof.
  intros r1 r2 H.
  apply (f_equal N.to_nat) in H.
  unfold a64_guest_reg_addr in H.
  rewrite !N2Nat.inj_add, !N2Nat.inj_mul in H.
  change (N.to_nat 4%N) with 4%nat in H.
  rewrite !Nat2N.id in H.
  lia.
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
  refine (a64_guest_str_w_idx_other s rt r (a64_guest_reg_addr r')
    Hbase Hidx Hr Hrt _).
  intro Heq.
  exact (Hne (a64_guest_reg_addr_inj r' r Heq)).
Qed.

Lemma a64_lset_word_length :
  forall l i v,
    length (lset_word l i v) = length l.
Proof.
  induction l as [|x xs IH]; intros i v; destruct i; simpl.
  - reflexivity.
  - reflexivity.
  - reflexivity.
  - rewrite IH. reflexivity.
Qed.

Lemma a64_lset_word_nth_eq :
  forall l i v,
    (i < length l)%nat ->
    nth i (lset_word l i v) 0%N = v.
Proof.
  induction l as [|x xs IH]; intros i v Hi;
    destruct i as [|i]; simpl in *.
  - lia.
  - lia.
  - reflexivity.
  - apply IH. lia.
Qed.

Lemma a64_lset_word_nth_neq :
  forall l i j v,
    i <> j ->
    nth j (lset_word l i v) 0%N = nth j l 0%N.
Proof.
  intros l. induction l as [|x xs IH]; intros i j v Hne.
  - destruct i, j; simpl; reflexivity.
  - destruct i as [|i], j as [|j]; simpl.
    + exfalso. apply Hne. reflexivity.
    + reflexivity.
    + reflexivity.
    + apply IH. congruence.
Qed.

Definition A64GuestRegsOk (s : A64State) (regs : list N) : Prop :=
  a64_reg s 21 = a64_guest_reg_base /\
  length regs = 16%nat /\
  forall r,
    (r < 16)%nat ->
    a64_mem s (a64_guest_reg_addr r) =
    N.land (nth r regs 0%N) a64_mask32.

Lemma a64_exec_ldr_w_idx_other_reg :
  forall s rt rn rm i,
    i <> rt ->
    a64_reg (a64_exec (a64_ldr_w_idx rt rn rm) s) i =
    a64_reg s i.
Proof.
  intros s rt rn rm i Hne.
  unfold a64_exec.
  cbn zeta.
  unfold a64_set_reg.
  cbn.
  destruct (Nat.eqb i rt) eqn:E.
  - apply Nat.eqb_eq in E. contradiction.
  - reflexivity.
Qed.

Lemma a64_exec_str_w_idx_reg :
  forall s rt rn rm i,
    a64_reg (a64_exec (a64_str_w_idx rt rn rm) s) i =
    a64_reg s i.
Proof. intros. reflexivity. Qed.

Lemma a64_guest_regs_ok_ldr_w_idx_value :
  forall s regs rt r,
    A64GuestRegsOk s regs ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_reg (a64_exec (a64_ldr_w_idx rt 21 9) s) rt =
    N.land (nth r regs 0%N) a64_mask32.
Proof.
  intros s regs rt r Hrep Hidx Hr.
  destruct Hrep as (Hbase & Hlen & Hmem).
  rewrite (a64_guest_ldr_w_idx_reg s rt r Hbase Hidx Hr).
  rewrite (Hmem r Hr).
  apply N_land_mask32_idem.
Qed.

Lemma a64_guest_regs_ok_ldr_w_idx_frame :
  forall s regs rt r,
    A64GuestRegsOk s regs ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    (rt <> 21)%nat ->
    A64GuestRegsOk (a64_exec (a64_ldr_w_idx rt 21 9) s) regs.
Proof.
  intros s regs rt r Hrep Hidx Hr Hrt.
  destruct Hrep as (Hbase & Hlen & Hmem).
  split.
  - rewrite a64_exec_ldr_w_idx_other_reg; [exact Hbase|].
    intro H. apply Hrt. symmetry. exact H.
  - split.
    + exact Hlen.
    + intros r' Hr'.
      rewrite a64_guest_ldr_w_idx_mem.
      apply Hmem. exact Hr'.
Qed.

Lemma a64_guest_regs_ok_str_w_idx :
  forall s regs rt r,
    A64GuestRegsOk s regs ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    (rt < 31)%nat ->
    A64GuestRegsOk (a64_exec (a64_str_w_idx rt 21 9) s)
      (lset_word regs r (N.land (a64_reg s rt) a64_mask32)).
Proof.
  intros s regs rt r Hrep Hidx Hr Hrt.
  destruct Hrep as (Hbase & Hlen & Hmem).
  split.
  - rewrite a64_exec_str_w_idx_reg. exact Hbase.
  - split.
    + rewrite a64_lset_word_length. exact Hlen.
    + intros r' Hr'.
      destruct (Nat.eq_dec r' r) as [-> | Hne].
      * rewrite (a64_guest_str_w_idx_mem s rt r Hbase Hidx Hr Hrt).
        rewrite a64_lset_word_nth_eq.
        -- symmetry. apply N_land_mask32_idem.
        -- rewrite Hlen. exact Hr.
      * rewrite (a64_guest_str_w_idx_other_reg s rt r r'
          Hbase Hidx Hr Hr' Hrt Hne).
        rewrite (Hmem r' Hr').
        rewrite a64_lset_word_nth_neq.
        -- reflexivity.
        -- intro H. apply Hne. symmetry. exact H.
Qed.

Definition a64_guest_cell_addr (idx : N) : N :=
  a64_idx_addr true a64_guest_mem_base idx.

Lemma a64_guest_ldr_x_idx_reg :
  forall s rt rm idx,
    a64_reg s 19 = a64_guest_mem_base ->
    a64_reg s rm = idx ->
    a64_reg (a64_exec (a64_ldr_x_idx rt 19 rm) s) rt =
    N.land (a64_mem s (a64_guest_cell_addr idx)) a64_mask64.
Proof.
  intros s rt rm idx Hbase Hidx.
  unfold a64_exec.
  cbn zeta.
  rewrite Hbase, Hidx.
  unfold a64_guest_cell_addr.
  apply a64_set_reg_same.
Qed.

Lemma a64_guest_ldr_x_idx_mem :
  forall s rt rn rm,
    a64_mem (a64_exec (a64_ldr_x_idx rt rn rm) s) = a64_mem s.
Proof. intros. reflexivity. Qed.

Lemma a64_guest_str_x_idx_mem :
  forall s rt rm idx,
    a64_reg s 19 = a64_guest_mem_base ->
    a64_reg s rm = idx ->
    (rt < 31)%nat ->
    a64_mem (a64_exec (a64_str_x_idx rt 19 rm) s)
      (a64_guest_cell_addr idx) =
    N.land (a64_reg s rt) a64_mask64.
Proof.
  intros s rt rm idx Hbase Hidx Hrt.
  assert (Hneq : Nat.eqb rt 31 = false).
  { apply Nat.eqb_neq. lia. }
  unfold a64_exec.
  cbn zeta.
  rewrite Hbase, Hidx.
  unfold a64_guest_cell_addr.
  rewrite Hneq.
  cbn zeta.
  apply a64_set_mem_same.
Qed.

Lemma a64_guest_str_x_idx_other :
  forall s rt rm idx x,
    a64_reg s 19 = a64_guest_mem_base ->
    a64_reg s rm = idx ->
    (rt < 31)%nat ->
    x <> a64_guest_cell_addr idx ->
    a64_mem (a64_exec (a64_str_x_idx rt 19 rm) s) x =
    a64_mem s x.
Proof.
  intros s rt rm idx x Hbase Hidx Hrt Hx.
  assert (Hneq : Nat.eqb rt 31 = false).
  { apply Nat.eqb_neq. lia. }
  unfold a64_exec.
  cbn zeta.
  rewrite Hbase, Hidx.
  unfold a64_guest_cell_addr in Hx |- *.
  rewrite Hneq.
  cbn zeta.
  apply a64_set_mem_other.
  exact Hx.
Qed.

Lemma a64_guest_ldr_x_idx_other_reg :
  forall s rt rn rm i,
    i <> rt ->
    a64_reg (a64_exec (a64_ldr_x_idx rt rn rm) s) i =
    a64_reg s i.
Proof.
  intros s rt rn rm i Hne.
  unfold a64_exec.
  cbn zeta.
  unfold a64_set_reg.
  cbn.
  destruct (Nat.eqb i rt) eqn:E.
  - apply Nat.eqb_eq in E. contradiction.
  - reflexivity.
Qed.

Lemma a64_guest_str_x_idx_reg :
  forall s rt rn rm i,
    a64_reg (a64_exec (a64_str_x_idx rt rn rm) s) i =
    a64_reg s i.
Proof. intros. reflexivity. Qed.

Definition A64GuestMemOk
    (bound : nat) (mem : nat -> N) (s : A64State) : Prop :=
  forall a,
    (a < bound)%nat ->
    a64_mem s (a64_guest_cell_addr (N.of_nat a)) = mem a.

Lemma a64_guest_mem_ok_ldr_x_idx :
  forall bound mem s rt rm a,
    A64GuestMemOk bound mem s ->
    a64_reg s 19 = a64_guest_mem_base ->
    a64_reg s rm = N.of_nat a ->
    (a < bound)%nat ->
    a64_reg (a64_exec (a64_ldr_x_idx rt 19 rm) s) rt =
    N.land (mem a) a64_mask64.
Proof.
  intros bound mem s rt rm a Hok Hbase Hidx Ha.
  rewrite (a64_guest_ldr_x_idx_reg s rt rm (N.of_nat a) Hbase Hidx).
  rewrite (Hok a Ha).
  reflexivity.
Qed.

Lemma a64_guest_mem_ok_ldr_x_idx_frame :
  forall bound mem s rt rn rm,
    A64GuestMemOk bound mem s ->
    A64GuestMemOk bound mem (a64_exec (a64_ldr_x_idx rt rn rm) s).
Proof.
  intros bound mem s rt rn rm Hok a Ha.
  rewrite a64_guest_ldr_x_idx_mem.
  apply Hok. exact Ha.
Qed.

Lemma a64_guest_mem_base_lt_two32 :
  (a64_guest_mem_base < 2 ^ 32)%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_guest_cell_addr_of_nat :
  forall a,
    (a < 4366)%nat ->
    a64_guest_cell_addr (N.of_nat a) =
    N.add a64_guest_mem_base (N.mul 8%N (N.of_nat a)).
Proof.
  intros a Ha.
  unfold a64_guest_cell_addr, a64_idx_addr, a64_idx_addr_scaled.
  change (N.land
    (N.add a64_guest_mem_base (N.shiftl (N.of_nat a) 3%N))
    a64_mask64 =
    N.add a64_guest_mem_base (N.mul 8%N (N.of_nat a))).
  rewrite N.shiftl_mul_pow2.
  cbn [N.pow].
  rewrite N.mul_comm.
  apply a64_N_land_mask64_small.
  rewrite <- (N2Nat.id (N.add a64_guest_mem_base
    (N.mul 8%N (N.of_nat a)))).
  apply a64_N_of_nat_lt_two64.
  rewrite N2Nat.inj_add, N2Nat.inj_mul.
  change (N.to_nat 8%N) with 8%nat.
  try rewrite Nat2N.id.
  assert (Hb : (N.to_nat a64_guest_mem_base <
                N.to_nat 0x50000000)%nat).
  { apply N_lt_to_nat_lt. vm_compute. reflexivity. }
  assert (Hlim : (N.to_nat 0x50000000 + 8 * 4366 < 2 ^ 64)%nat).
  { assert (HcmpN : (N.add 0x50000000%N
       (N.of_nat (8 * 4366)%nat) < 2 ^ 64)%N).
    { vm_compute. reflexivity. }
    pose proof (N_lt_to_nat_lt _ _ HcmpN) as H.
    rewrite N2Nat.inj_add, a64_N_to_nat_two64 in H.
    try rewrite Nat2N.id in H.
    exact H. }
  assert (H8a : (8 * a < 8 * 4366)%nat) by lia.
  lia.
Qed.

Lemma a64_guest_cell_addr_inj :
  forall a1 a2,
    (a1 < 4366)%nat ->
    (a2 < 4366)%nat ->
    a64_guest_cell_addr (N.of_nat a1) =
    a64_guest_cell_addr (N.of_nat a2) ->
    a1 = a2.
Proof.
  intros a1 a2 H1 H2 H.
  rewrite (a64_guest_cell_addr_of_nat a1 H1),
          (a64_guest_cell_addr_of_nat a2 H2) in H.
  apply (f_equal N.to_nat) in H.
  rewrite !N2Nat.inj_add, !N2Nat.inj_mul in H.
  change (N.to_nat 8%N) with 8%nat in H.
  try rewrite !Nat2N.id in H.
  lia.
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
  - rewrite (a64_guest_str_x_idx_other s rt rm (N.of_nat a)
      (a64_guest_cell_addr (N.of_nat a')) Hbase Hidx Hrt).
    + rewrite (Hok a' Ha').
      destruct (Nat.eqb a' a) eqn:E.
      * apply Nat.eqb_eq in E. contradiction.
      * reflexivity.
    + intro Heq.
      apply Hne.
      apply (a64_guest_cell_addr_inj a' a).
      * eapply Nat.lt_le_trans; [exact Ha' | exact Hb].
      * eapply Nat.lt_le_trans; [exact Ha | exact Hb].
      * exact Heq.
Qed.

Lemma a64_guest_reg_addr_to_nat :
  forall r,
    N.to_nat (a64_guest_reg_addr r) =
    (N.to_nat a64_guest_reg_base + 4 * r)%nat.
Proof.
  intro r.
  unfold a64_guest_reg_addr.
  rewrite N2Nat.inj_add, N2Nat.inj_mul.
  change (N.to_nat 4%N) with 4%nat.
  try rewrite Nat2N.id.
  reflexivity.
Qed.

Lemma a64_guest_cell_addr_to_nat :
  forall a,
    (a < 4366)%nat ->
    N.to_nat (a64_guest_cell_addr (N.of_nat a)) =
    (N.to_nat a64_guest_mem_base + 8 * a)%nat.
Proof.
  intros a Ha.
  rewrite a64_guest_cell_addr_of_nat by exact Ha.
  rewrite N2Nat.inj_add, N2Nat.inj_mul.
  change (N.to_nat 8%N) with 8%nat.
  try rewrite Nat2N.id.
  reflexivity.
Qed.

Lemma a64_guest_reg_cell_disjoint :
  forall r a,
    (r < 16)%nat ->
    (a < 4366)%nat ->
    a64_guest_reg_addr r <> a64_guest_cell_addr (N.of_nat a).
Proof.
  intros r a Hr Ha H.
  apply (f_equal N.to_nat) in H.
  rewrite a64_guest_reg_addr_to_nat in H.
  rewrite a64_guest_cell_addr_to_nat in H; [| exact Ha].
  assert (Hr4 : (4 * r < 64)%nat) by lia.
  assert (Hcmp : (N.add a64_guest_reg_base (N.of_nat 64) <
                  a64_guest_mem_base)%N).
  { vm_compute. reflexivity. }
  assert (Hgap : (N.to_nat a64_guest_reg_base + 64 <
                  N.to_nat a64_guest_mem_base)%nat).
  { pose proof (N_lt_to_nat_lt _ _ Hcmp) as Hlt.
    rewrite N2Nat.inj_add in Hlt.
    try rewrite Nat2N.id in Hlt.
    exact Hlt. }
  lia.
Qed.

Definition A64GuestStateOk
    (bound tn : nat) (L : LPState) (s : A64State) : Prop :=
  a64_reg s 19 = a64_guest_mem_base /\
  a64_reg s 20 = N.of_nat (lp_pc L) /\
  a64_reg s 22 = N.of_nat (lp_k L) /\
  A64GuestRegsOk s (lp_reg L) /\
  A64GuestMemOk bound (fun a => mem_getN tn (lp_mem L) a) s.

Definition a64_guest_lp_set_reg
    (L : LPState) (r : nat) (v : N) : LPState :=
  {| lp_pc := lp_pc L;
     lp_reg := lset_word (lp_reg L) r v;
     lp_mem := lp_mem L;
     lp_k := lp_k L;
     lp_halted := lp_halted L;
     lp_out := lp_out L |}.

Lemma a64_guest_state_ok_ldr_w_guest_reg :
  forall bound tn L s rt r,
    A64GuestStateOk bound tn L s ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    a64_reg (a64_exec (a64_ldr_w_idx rt 21 9) s) rt =
    N.land (nth r (lp_reg L) 0%N) a64_mask32.
Proof.
  intros bound tn L s rt r Hstate Hidx Hr.
  destruct Hstate as (_ & _ & _ & Hreg & _).
  exact (a64_guest_regs_ok_ldr_w_idx_value s (lp_reg L) rt r
    Hreg Hidx Hr).
Qed.

Lemma a64_guest_state_ok_ldr_x_cell :
  forall bound tn L s rt rm a,
    A64GuestStateOk bound tn L s ->
    a64_reg s rm = N.of_nat a ->
    (a < bound)%nat ->
    a64_reg (a64_exec (a64_ldr_x_idx rt 19 rm) s) rt =
    N.land (mem_getN tn (lp_mem L) a) a64_mask64.
Proof.
  intros bound tn L s rt rm a Hstate Hidx Ha.
  destruct Hstate as (Hbmem & _ & _ & _ & Hmem).
  exact (a64_guest_mem_ok_ldr_x_idx bound
    (fun a' => mem_getN tn (lp_mem L) a') s rt rm a
    Hmem Hbmem Hidx Ha).
Qed.

Lemma a64_guest_state_ok_str_w_guest_reg :
  forall bound tn L s rt r,
    (bound <= 4366)%nat ->
    A64GuestStateOk bound tn L s ->
    a64_reg s 9 = N.of_nat r ->
    (r < 16)%nat ->
    (rt < 31)%nat ->
    A64GuestStateOk bound tn
      (a64_guest_lp_set_reg L r
        (N.land (a64_reg s rt) a64_mask32))
      (a64_exec (a64_str_w_idx rt 21 9) s).
Proof.
  intros bound tn L s rt r Hb Hstate Hidx Hr Hrt.
  destruct Hstate as (Hbmem & Hpc & Hk & Hreg & Hmem).
  assert (Hreg' := a64_guest_regs_ok_str_w_idx s (lp_reg L) rt r
    Hreg Hidx Hr Hrt).
  destruct Hreg as (Hbase21 & Hlen & Htab).
  split.
  - rewrite a64_exec_str_w_idx_reg. exact Hbmem.
  - split.
    + rewrite a64_exec_str_w_idx_reg. exact Hpc.
    + split.
      * rewrite a64_exec_str_w_idx_reg. exact Hk.
      * split.
        -- exact Hreg'.
        -- intros a Ha.
           assert (Ha4366 : (a < 4366)%nat).
           { eapply Nat.lt_le_trans; [exact Ha | exact Hb]. }
           assert (Hdisj : a64_guest_cell_addr (N.of_nat a) <>
                           a64_guest_reg_addr r).
           { intro Heq. symmetry in Heq.
             exact (a64_guest_reg_cell_disjoint r a Hr Ha4366 Heq). }
           rewrite (a64_guest_str_w_idx_other s rt r
             (a64_guest_cell_addr (N.of_nat a))
             Hbase21 Hidx Hr Hrt Hdisj).
           apply Hmem. exact Ha.
Qed.

Print Assumptions a64_guest_reg_addr_shift.
Print Assumptions a64_guest_reg_addr_lt_two64.
Print Assumptions a64_guest_reg_idx_addr.
Print Assumptions a64_guest_reg_addr_inj.
Print Assumptions a64_guest_ldr_w_idx_reg.
Print Assumptions a64_guest_ldr_w_idx_mem.
Print Assumptions a64_guest_str_w_idx_mem.
Print Assumptions a64_guest_str_w_idx_other.
Print Assumptions a64_guest_str_w_idx_other_reg.
Print Assumptions a64_lset_word_length.
Print Assumptions a64_lset_word_nth_eq.
Print Assumptions a64_lset_word_nth_neq.
Print Assumptions a64_guest_regs_ok_ldr_w_idx_value.
Print Assumptions a64_guest_regs_ok_ldr_w_idx_frame.
Print Assumptions a64_guest_regs_ok_str_w_idx.
Print Assumptions a64_guest_ldr_x_idx_reg.
Print Assumptions a64_guest_ldr_x_idx_mem.
Print Assumptions a64_guest_str_x_idx_mem.
Print Assumptions a64_guest_str_x_idx_other.
Print Assumptions a64_guest_ldr_x_idx_other_reg.
Print Assumptions a64_guest_str_x_idx_reg.
Print Assumptions a64_guest_mem_ok_ldr_x_idx.
Print Assumptions a64_guest_mem_ok_ldr_x_idx_frame.
Print Assumptions a64_guest_mem_base_lt_two32.
Print Assumptions a64_guest_cell_addr_of_nat.
Print Assumptions a64_guest_cell_addr_inj.
Print Assumptions a64_guest_mem_ok_str_x_idx.
Print Assumptions a64_guest_reg_addr_to_nat.
Print Assumptions a64_guest_cell_addr_to_nat.
Print Assumptions a64_guest_reg_cell_disjoint.
Print Assumptions a64_guest_state_ok_ldr_w_guest_reg.
Print Assumptions a64_guest_state_ok_ldr_x_cell.
Print Assumptions a64_guest_state_ok_str_w_guest_reg.
