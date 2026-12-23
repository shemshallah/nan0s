(** * Track D x86-64 literal-subset instruction semantics

    This module defines the arithmetic, control-flow and halt fragments
    of the word-level x86-64 model used by the Track D refinement.  The
    model shares [X86State] and the byte-addressed memory operations
    with [MinskyNaN16LiteralFlatMemory.v].  Each instruction updates
    only the state components listed by its projection lemmas, and the
    arithmetic/cmp/shift fragments are proved to agree with the
    corresponding NaN16 literal-executor helpers on bounded 32-bit
    operands.

    The operational [x86_load64] / [x86_store64] instructions live in
    [MinskyNaN16LiteralFlatMemory.v]; this file adds [x86_movi],
    [x86_mov], [x86_add32], [x86_sub32], [x86_cmp32], [x86_shl32],
    [x86_shr32], [x86_jmp], [x86_jcc], [x86_call], [x86_ret],
    [x86_retp] and [x86_halt]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory.

Open Scope nat_scope.

(** ** Register and flag primitives *)

Definition x86_reg32 (st : X86State) (r : nat) : N :=
  N.land (x_reg st r) word_mask32.

Definition x86_sign32 (v : N) : bool :=
  N.eqb (N.land v 0x80000000%N) 0x80000000%N.

Definition x86_pred_holds (p : preg) (zf cf : bool) : bool :=
  match p with
  | pEQ => zf
  | pNE => negb zf
  | pLT => cf
  | pGE => orb zf (negb cf)
  | pGT => andb (negb zf) (negb cf)
  | pLE => orb zf cf
  | pALWAYS => true
  | pNEVER => false
  end.

Lemma word_mask32_eq_ones :
  word_mask32 = N.ones 32.
Proof. vm_compute. reflexivity. Qed.

Lemma N_land_mask32_small :
  forall x,
    (x < 2 ^ 32)%N ->
    N.land x word_mask32 = x.
Proof.
  intros x Hx.
  rewrite word_mask32_eq_ones.
  rewrite N.land_ones.
  apply N.mod_small. exact Hx.
Qed.

Lemma x86_reg32_eq_of_small :
  forall st r A,
    x_reg st r = A ->
    (A < 2 ^ 32)%N ->
    x86_reg32 st r = A.
Proof.
  intros st r A Hr HA.
  unfold x86_reg32. rewrite Hr.
  apply N_land_mask32_small. exact HA.
Qed.

(** ** Non-flag register updates *)

Definition x86_set_reg (st : X86State) (d : nat) (v : N) : X86State :=
  {| x_pc := S (x_pc st);
     x_reg := fun i => if Nat.eqb i d then word64 v else x_reg st i;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Definition x86_movi (st : X86State) (d : nat) (imm : nat) : X86State :=
  x86_set_reg st d (N.of_nat imm).

Definition x86_mov (st : X86State) (d s : nat) : X86State :=
  x86_set_reg st d (x86_reg64 st s).

Lemma x86_reg64_set_reg_eq :
  forall st d v,
    x86_reg64 (x86_set_reg st d v) d = word64 v.
Proof.
  intros st d v.
  unfold x86_reg64, x86_set_reg. cbn [x_reg].
  rewrite Nat.eqb_refl.
  apply word64_idem.
Qed.

Lemma x86_reg64_set_reg_neq :
  forall st d v r,
    r <> d ->
    x86_reg64 (x86_set_reg st d v) r = x86_reg64 st r.
Proof.
  intros st d v r Hne.
  unfold x86_reg64, x86_set_reg. cbn [x_reg].
  destruct (Nat.eqb r d) eqn:E.
  - apply Nat.eqb_eq in E. contradiction.
  - reflexivity.
Qed.

Lemma x86_set_reg_preserves_mem :
  forall st d v,
    x_mem (x86_set_reg st d v) = x_mem st.
Proof. reflexivity. Qed.

Lemma x86_set_reg_preserves_flags :
  forall st d v,
    x_zf (x86_set_reg st d v) = x_zf st /\
    x_cf (x86_set_reg st d v) = x_cf st /\
    x_sf (x86_set_reg st d v) = x_sf st /\
    x_halted (x86_set_reg st d v) = x_halted st.
Proof. intros. repeat split; reflexivity. Qed.

Lemma x86_movi_reg_eq :
  forall st d imm,
    x86_reg64 (x86_movi st d imm) d = word64 (N.of_nat imm).
Proof. intros. apply x86_reg64_set_reg_eq. Qed.

Lemma x86_mov_reg_eq :
  forall st d s,
    x86_reg64 (x86_mov st d s) d = x86_reg64 st s.
Proof.
  intros st d s.
  unfold x86_mov. rewrite x86_reg64_set_reg_eq.
  apply word64_idem.
Qed.

(** ** 32-bit ALU operations *)

Definition x86_alu32
    (st : X86State) (d : nat) (v : N) (cf : bool) : X86State :=
  {| x_pc := S (x_pc st);
     x_reg := fun i => if Nat.eqb i d then word64 v else x_reg st i;
     x_mem := x_mem st;
     x_zf := N.eqb v 0%N;
     x_cf := cf;
     x_sf := x86_sign32 v;
     x_halted := x_halted st |}.

Definition x86_add32
    (st : X86State) (d a b : nat) : X86State :=
  let A := x86_reg32 st a in
  let B := x86_reg32 st b in
  let s := N.add A B in
  x86_alu32 st d (N.land s word_mask32) (N.leb two32 s).

Definition x86_sub32
    (st : X86State) (d a b : nat) : X86State :=
  let A := x86_reg32 st a in
  let B := x86_reg32 st b in
  x86_alu32 st d (sub32N A B) (N.ltb A B).

Definition x86_cmp32
    (st : X86State) (a b : nat) : X86State :=
  let A := x86_reg32 st a in
  let B := x86_reg32 st b in
  {| x_pc := S (x_pc st);
     x_reg := x_reg st;
     x_mem := x_mem st;
     x_zf := N.eqb A B;
     x_cf := N.ltb A B;
     x_sf := x86_sign32 (sub32N A B);
     x_halted := x_halted st |}.

Definition x86_shl32
    (st : X86State) (d a imm : nat) : X86State :=
  let A := x86_reg32 st a in
  x86_alu32 st d (shl32N A (imm mod 32)) false.

Definition x86_shr32
    (st : X86State) (d a imm : nat) : X86State :=
  let A := x86_reg32 st a in
  x86_alu32 st d (shr32N A (imm mod 32)) false.

Lemma x86_alu32_reg64_eq :
  forall st d v cf,
    x86_reg64 (x86_alu32 st d v cf) d = word64 v.
Proof.
  intros st d v cf.
  unfold x86_reg64, x86_alu32. cbn [x_reg].
  rewrite Nat.eqb_refl.
  apply word64_idem.
Qed.

Lemma x86_alu32_reg64_neq :
  forall st d v cf r,
    r <> d ->
    x86_reg64 (x86_alu32 st d v cf) r = x86_reg64 st r.
Proof.
  intros st d v cf r Hne.
  unfold x86_reg64, x86_alu32. cbn [x_reg].
  destruct (Nat.eqb r d) eqn:E.
  - apply Nat.eqb_eq in E. contradiction.
  - reflexivity.
Qed.

Lemma x86_alu32_preserves_mem :
  forall st d v cf,
    x_mem (x86_alu32 st d v cf) = x_mem st.
Proof. reflexivity. Qed.

Lemma x86_alu32_preserves_halted :
  forall st d v cf,
    x_halted (x86_alu32 st d v cf) = x_halted st.
Proof. reflexivity. Qed.

(** ** ALU agreement with the literal executor helpers *)

Theorem x86_add32_matches_lp_add :
  forall st d a A b B,
    x_reg st a = A ->
    (A < 2 ^ 32)%N ->
    x_reg st b = B ->
    (B < 2 ^ 32)%N ->
    x86_reg64 (x86_add32 st d a b) d =
      word64 (mod32N (N.add A B)) /\
    x_zf (x86_add32 st d a b) =
      N.eqb (mod32N (N.add A B)) 0%N /\
    x_cf (x86_add32 st d a b) =
      N.leb two32 (N.add A B) /\
    x_pc (x86_add32 st d a b) = S (x_pc st) /\
    x_mem (x86_add32 st d a b) = x_mem st.
Proof.
  intros st d a A b B Ha HA Hb HB.
  pose proof (x86_reg32_eq_of_small st a A Ha HA) as Hra.
  pose proof (x86_reg32_eq_of_small st b B Hb HB) as Hrb.
  unfold x86_add32, mod32N. cbn zeta.
  rewrite Hra, Hrb.
  repeat split; try reflexivity.
  apply x86_alu32_reg64_eq.
Qed.

Theorem x86_add32_pack_k :
  forall st d a A b B,
    x_reg st a = A ->
    (A < 2 ^ 32)%N ->
    x_reg st b = B ->
    (B < 2 ^ 32)%N ->
    pack_k (x_zf (x86_add32 st d a b))
           (x_cf (x86_add32 st d a b)) =
    pack_k (N.eqb (mod32N (N.add A B)) 0%N)
           (N.leb two32 (N.add A B)).
Proof.
  intros st d a A b B Ha HA Hb HB.
  destruct (x86_add32_matches_lp_add st d a A b B Ha HA Hb HB)
    as [_ [Hzf [Hcf _]]].
  rewrite Hzf, Hcf. reflexivity.
Qed.

Theorem x86_sub32_matches_lp_sub :
  forall st d a A b B,
    x_reg st a = A ->
    (A < 2 ^ 32)%N ->
    x_reg st b = B ->
    (B < 2 ^ 32)%N ->
    x86_reg64 (x86_sub32 st d a b) d =
      word64 (sub32N A B) /\
    x_zf (x86_sub32 st d a b) = N.eqb (sub32N A B) 0%N /\
    x_cf (x86_sub32 st d a b) = N.ltb A B /\
    x_pc (x86_sub32 st d a b) = S (x_pc st) /\
    x_mem (x86_sub32 st d a b) = x_mem st.
Proof.
  intros st d a A b B Ha HA Hb HB.
  pose proof (x86_reg32_eq_of_small st a A Ha HA) as Hra.
  pose proof (x86_reg32_eq_of_small st b B Hb HB) as Hrb.
  unfold x86_sub32. cbn zeta.
  rewrite Hra, Hrb.
  repeat split; try reflexivity.
  apply x86_alu32_reg64_eq.
Qed.

Theorem x86_sub32_pack_k :
  forall st d a A b B,
    x_reg st a = A ->
    (A < 2 ^ 32)%N ->
    x_reg st b = B ->
    (B < 2 ^ 32)%N ->
    pack_k (x_zf (x86_sub32 st d a b))
           (x_cf (x86_sub32 st d a b)) =
    pack_k (N.eqb (sub32N A B) 0%N) (N.ltb A B).
Proof.
  intros st d a A b B Ha HA Hb HB.
  destruct (x86_sub32_matches_lp_sub st d a A b B Ha HA Hb HB)
    as [_ [Hzf [Hcf _]]].
  rewrite Hzf, Hcf. reflexivity.
Qed.

Theorem x86_cmp32_matches_lp_cmp :
  forall st a A b B,
    x_reg st a = A ->
    (A < 2 ^ 32)%N ->
    x_reg st b = B ->
    (B < 2 ^ 32)%N ->
    x_pc (x86_cmp32 st a b) = S (x_pc st) /\
    x_reg (x86_cmp32 st a b) = x_reg st /\
    x_mem (x86_cmp32 st a b) = x_mem st /\
    x_zf (x86_cmp32 st a b) = N.eqb A B /\
    x_cf (x86_cmp32 st a b) = N.ltb A B.
Proof.
  intros st a A b B Ha HA Hb HB.
  pose proof (x86_reg32_eq_of_small st a A Ha HA) as Hra.
  pose proof (x86_reg32_eq_of_small st b B Hb HB) as Hrb.
  unfold x86_cmp32. cbn zeta.
  rewrite Hra, Hrb.
  repeat split; reflexivity.
Qed.

Theorem x86_cmp32_pack_k :
  forall st a A b B,
    x_reg st a = A ->
    (A < 2 ^ 32)%N ->
    x_reg st b = B ->
    (B < 2 ^ 32)%N ->
    pack_k (x_zf (x86_cmp32 st a b))
           (x_cf (x86_cmp32 st a b)) =
    pack_k (N.eqb A B) (N.ltb A B).
Proof.
  intros st a A b B Ha HA Hb HB.
  destruct (x86_cmp32_matches_lp_cmp st a A b B Ha HA Hb HB)
    as [Hpc [Hreg [Hmem [Hzf Hcf]]]].
  rewrite Hzf, Hcf. reflexivity.
Qed.

Theorem x86_shl32_matches_lp_shl :
  forall st d a A imm,
    x_reg st a = A ->
    (A < 2 ^ 32)%N ->
    x86_reg64 (x86_shl32 st d a imm) d =
      word64 (shl32N A (imm mod 32)) /\
    x_zf (x86_shl32 st d a imm) =
      N.eqb (shl32N A (imm mod 32)) 0%N /\
    x_cf (x86_shl32 st d a imm) = false /\
    x_pc (x86_shl32 st d a imm) = S (x_pc st) /\
    x_mem (x86_shl32 st d a imm) = x_mem st.
Proof.
  intros st d a A imm Ha HA.
  pose proof (x86_reg32_eq_of_small st a A Ha HA) as Hra.
  unfold x86_shl32. cbn zeta. rewrite Hra.
  repeat split; try reflexivity.
  apply x86_alu32_reg64_eq.
Qed.

Theorem x86_shr32_matches_lp_shr :
  forall st d a A imm,
    x_reg st a = A ->
    (A < 2 ^ 32)%N ->
    x86_reg64 (x86_shr32 st d a imm) d =
      word64 (shr32N A (imm mod 32)) /\
    x_zf (x86_shr32 st d a imm) =
      N.eqb (shr32N A (imm mod 32)) 0%N /\
    x_cf (x86_shr32 st d a imm) = false /\
    x_pc (x86_shr32 st d a imm) = S (x_pc st) /\
    x_mem (x86_shr32 st d a imm) = x_mem st.
Proof.
  intros st d a A imm Ha HA.
  pose proof (x86_reg32_eq_of_small st a A Ha HA) as Hra.
  unfold x86_shr32. cbn zeta. rewrite Hra.
  repeat split; try reflexivity.
  apply x86_alu32_reg64_eq.
Qed.

(** ** Predicates and control flow *)

Lemma x86_pred_holds_matches_pack_k :
  forall p zf cf,
    pack_k zf cf <> 3 ->
    x86_pred_holds p zf cf = pred_passes (pred_nat p) (pack_k zf cf).
Proof.
  intros p zf cf Hne.
  pose proof (pred_agrees p (pack_k zf cf) (pack_k_lt_4 zf cf) Hne)
    as H.
  rewrite pack_k_zf, pack_k_lf in H.
  unfold x86_pred_holds. exact H.
Qed.

Definition x86_jmp (st : X86State) (target : nat) : X86State :=
  {| x_pc := target;
     x_reg := x_reg st;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Definition x86_jcc
    (st : X86State) (p : preg) (target : nat) : X86State :=
  {| x_pc := if x86_pred_holds p (x_zf st) (x_cf st)
             then target else S (x_pc st);
     x_reg := x_reg st;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Theorem x86_jmp_matches_lp_jmp :
  forall st target,
    x_pc (x86_jmp st target) = target /\
    x_reg (x86_jmp st target) = x_reg st /\
    x_mem (x86_jmp st target) = x_mem st /\
    x_zf (x86_jmp st target) = x_zf st /\
    x_cf (x86_jmp st target) = x_cf st.
Proof. intros. repeat split; reflexivity. Qed.

Theorem x86_jcc_matches_lp_jmp :
  forall st p target,
    pack_k (x_zf st) (x_cf st) <> 3 ->
    x_pc (x86_jcc st p target) =
      (if pred_passes (pred_nat p) (pack_k (x_zf st) (x_cf st))
       then target else S (x_pc st)) /\
    x_reg (x86_jcc st p target) = x_reg st /\
    x_mem (x86_jcc st p target) = x_mem st /\
    x_zf (x86_jcc st p target) = x_zf st /\
    x_cf (x86_jcc st p target) = x_cf st.
Proof.
  intros st p target Hne.
  unfold x86_jcc.
  rewrite (x86_pred_holds_matches_pack_k p (x_zf st) (x_cf st) Hne).
  repeat split; reflexivity.
Qed.

Definition x86_call (st : X86State) (target : nat) : X86State :=
  {| x_pc := target;
     x_reg := fun i =>
       if Nat.eqb i 15 then word64 (N.of_nat (S (x_pc st)))
       else x_reg st i;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Definition x86_ret (st : X86State) : X86State :=
  {| x_pc := N.to_nat (x86_reg64 st 15);
     x_reg := x_reg st;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Definition x86_retp (st : X86State) (p : preg) : X86State :=
  {| x_pc := if x86_pred_holds p (x_zf st) (x_cf st)
             then N.to_nat (x86_reg64 st 15)
             else S (x_pc st);
     x_reg := x_reg st;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Definition x86_halt (st : X86State) : X86State :=
  {| x_pc := x_pc st;
     x_reg := x_reg st;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := true |}.

Theorem x86_call_matches_lp_call :
  forall st target,
    x_pc (x86_call st target) = target /\
    x86_reg64 (x86_call st target) 15 =
      word64 (N.of_nat (S (x_pc st))) /\
    x_mem (x86_call st target) = x_mem st.
Proof.
  intros st target.
  unfold x86_call, x86_reg64. cbn [x_reg].
  rewrite Nat.eqb_refl.
  repeat split; try reflexivity.
  apply word64_idem.
Qed.

Theorem x86_ret_matches_lp_ret :
  forall st,
    x_pc (x86_ret st) = N.to_nat (x86_reg64 st 15) /\
    x_reg (x86_ret st) = x_reg st /\
    x_mem (x86_ret st) = x_mem st.
Proof. intros. repeat split; reflexivity. Qed.

Theorem x86_retp_matches_lp_retp :
  forall st p,
    pack_k (x_zf st) (x_cf st) <> 3 ->
    x_pc (x86_retp st p) =
      (if pred_passes (pred_nat p) (pack_k (x_zf st) (x_cf st))
       then N.to_nat (x86_reg64 st 15) else S (x_pc st)) /\
    x_reg (x86_retp st p) = x_reg st /\
    x_mem (x86_retp st p) = x_mem st.
Proof.
  intros st p Hne.
  unfold x86_retp.
  rewrite (x86_pred_holds_matches_pack_k p (x_zf st) (x_cf st) Hne).
  repeat split; reflexivity.
Qed.

Theorem x86_halt_matches_lp_halt :
  forall st,
    x_pc (x86_halt st) = x_pc st /\
    x_reg (x86_halt st) = x_reg st /\
    x_mem (x86_halt st) = x_mem st /\
    x_halted (x86_halt st) = true.
Proof. intros. repeat split; reflexivity. Qed.

(** ** Word index to byte address *)

Definition x86_word_byte_addr (a : N) : N := N.shiftl a 3.

Lemma to_nat_x86_word_byte_addr :
  forall a,
    N.to_nat (x86_word_byte_addr (N.of_nat a)) = 8 * a.
Proof.
  intro a.
  unfold x86_word_byte_addr.
  rewrite N.shiftl_mul_pow2.
  rewrite N2Nat.inj_mul.
  rewrite Nat2N.id.
  rewrite N2Nat.inj_pow.
  cbn.
  rewrite Nat.mul_comm. reflexivity.
Qed.

Print Assumptions x86_add32_matches_lp_add.
Print Assumptions x86_add32_pack_k.
Print Assumptions x86_sub32_matches_lp_sub.
Print Assumptions x86_sub32_pack_k.
Print Assumptions x86_cmp32_matches_lp_cmp.
Print Assumptions x86_cmp32_pack_k.
Print Assumptions x86_shl32_matches_lp_shl.
Print Assumptions x86_shr32_matches_lp_shr.
Print Assumptions x86_pred_holds_matches_pack_k.
Print Assumptions x86_jcc_matches_lp_jmp.
Print Assumptions x86_call_matches_lp_call.
Print Assumptions x86_ret_matches_lp_ret.
Print Assumptions x86_retp_matches_lp_retp.
Print Assumptions x86_halt_matches_lp_halt.
Print Assumptions to_nat_x86_word_byte_addr.
