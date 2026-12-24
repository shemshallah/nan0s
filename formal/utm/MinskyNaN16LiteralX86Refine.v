(** * Track D x86-64 core literal-step refinement

    This module relates the core literal executor [lp_execN] to the
    x86-64 word-level state.  [x86_repN] is the guest representation
    relation: program counter, 16 raw registers with their 32-bit
    bounds, flat byte memory, packed flags and the halted bit.  Each
    supported non-memory literal instruction is simulated by the
    corresponding fixed x86 block in [x86_exec_core], and the helper
    lemmas below prove that [x86_repN] is preserved by each block. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN.

Open Scope nat_scope.

Lemma word64_of_lt32 :
  forall x,
    (x < 2 ^ 32)%N ->
    word64 x = x.
Proof.
  intros x Hx.
  unfold word64.
  rewrite N.land_ones.
  apply N.mod_small.
  eapply N.lt_trans.
  - exact Hx.
  - vm_compute. reflexivity.
Qed.

Lemma word64_of_nat_lt32 :
  forall n,
    n < 2 ^ 32 ->
    word64 (N.of_nat n) = N.of_nat n.
Proof.
  intros n Hn.
  apply word64_of_lt32.
  apply N_of_nat_lt_two32.
  exact Hn.
Qed.

Lemma N_land_mask32_lt_two32 :
  forall x,
    (N.land x word_mask32 < 2 ^ 32)%N.
Proof.
  intro x.
  eapply N.le_lt_trans.
  - apply N.land_le_r.
  - vm_compute. reflexivity.
Qed.

Lemma mod32N_lt_two32 :
  forall x, (mod32N x < 2 ^ 32)%N.
Proof.
  intro x. unfold mod32N. apply N_land_mask32_lt_two32.
Qed.

Lemma sub32N_lt_two32 :
  forall a b, (sub32N a b < 2 ^ 32)%N.
Proof.
  intros a b. unfold sub32N. apply N_land_mask32_lt_two32.
Qed.

Lemma shl32N_lt_two32 :
  forall a n, (shl32N a n < 2 ^ 32)%N.
Proof.
  intros a n. unfold shl32N. apply N_land_mask32_lt_two32.
Qed.

Lemma shr32N_lt_two32 :
  forall a n, (shr32N a n < 2 ^ 32)%N.
Proof.
  intros a n. unfold shr32N. apply N_land_mask32_lt_two32.
Qed.

(** ** Guest representation relation *)

Record x86_repN (tn : nat) (L : LPState) (st : X86State) : Prop := {
  xr_pc : x_pc st = lp_pc L;
  xr_len : List.length (lp_reg L) = 16;
  xr_reg : forall i, i < 16 -> x_reg st i = lget_regN (lp_reg L) i;
  xr_bound : forall i, i < 16 -> (lget_regN (lp_reg L) i < 2 ^ 32)%N;
  xr_mem : x_mem st = flat_bytes (flat_wordsN (lp_mem L));
  xr_k : pack_k (x_zf st) (x_cf st) = lp_k L;
  xr_halted : x_halted st = lp_halted L;
  xr_wf : MemP_wfN tn (lp_mem L)
}.

Lemma x86_rep_regs_update :
  forall L st d v,
    List.length (lp_reg L) = 16 ->
    d < 16 ->
    (v < 2 ^ 32)%N ->
    (forall i, i < 16 -> x_reg st i = lget_regN (lp_reg L) i) ->
    (forall i, i < 16 -> (lget_regN (lp_reg L) i < 2 ^ 32)%N) ->
    (forall i, i < 16 ->
      (if Nat.eqb i d then word64 v else x_reg st i) =
      lget_regN (lset_word (lp_reg L) d v) i) /\
    (forall i, i < 16 ->
      (lget_regN (lset_word (lp_reg L) d v) i < 2 ^ 32)%N).
Proof.
  intros L st d v Hlen Hd Hv Hreg Hbound.
  split.
  - intros i Hi.
    destruct (Nat.eqb i d) eqn:E.
    + apply Nat.eqb_eq in E. subst i.
      rewrite lget_regN_lset_word_eq.
      2: { rewrite Hlen. exact Hi. }
      apply word64_of_lt32. exact Hv.
    + apply Nat.eqb_neq in E.
      rewrite (lget_regN_lset_word_neq (lp_reg L) d v i E).
      exact (Hreg i Hi).
  - intros i Hi.
    destruct (Nat.eqb i d) eqn:E.
    + apply Nat.eqb_eq in E. subst i.
      rewrite lget_regN_lset_word_eq.
      2: { rewrite Hlen. exact Hi. }
      exact Hv.
    + apply Nat.eqb_neq in E.
      rewrite (lget_regN_lset_word_neq (lp_reg L) d v i E).
      exact (Hbound i Hi).
Qed.

(** ** Generic step lemmas *)

Lemma x86_repN_set_reg_step :
  forall tn L st d v,
    x86_repN tn L st ->
    d < 16 ->
    (v < 2 ^ 32)%N ->
    x86_repN tn
      {| lp_pc := S (lp_pc L);
         lp_reg := lset_word (lp_reg L) d v;
         lp_mem := lp_mem L;
         lp_k := lp_k L;
         lp_halted := lp_halted L;
         lp_out := lp_out L |}
      (x86_set_reg st d v).
Proof.
  intros tn L st d v Hrep Hd Hv.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  destruct (x86_rep_regs_update L st d v Hlen Hd Hv Hreg Hbound)
    as [Hreg' Hbound'].
  unfold x86_set_reg.
  constructor.
  - simpl. rewrite Hpc. reflexivity.
  - simpl. rewrite lset_word_length. exact Hlen.
  - simpl. apply Hreg'.
  - simpl. apply Hbound'.
  - simpl. exact Hmem.
  - simpl. exact Hk.
  - simpl. exact Hhalt.
  - simpl. exact Hwf.
Qed.

Lemma x86_repN_alu_step :
  forall tn L st d v cf,
    x86_repN tn L st ->
    d < 16 ->
    (v < 2 ^ 32)%N ->
    x86_repN tn
      {| lp_pc := S (lp_pc L);
         lp_reg := lset_word (lp_reg L) d v;
         lp_mem := lp_mem L;
         lp_k := pack_k (N.eqb v 0%N) cf;
         lp_halted := lp_halted L;
         lp_out := lp_out L |}
      (x86_alu32 st d v cf).
Proof.
  intros tn L st d v cf Hrep Hd Hv.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  destruct (x86_rep_regs_update L st d v Hlen Hd Hv Hreg Hbound)
    as [Hreg' Hbound'].
  unfold x86_alu32.
  constructor.
  - simpl. rewrite Hpc. reflexivity.
  - simpl. rewrite lset_word_length. exact Hlen.
  - simpl. apply Hreg'.
  - simpl. apply Hbound'.
  - simpl. exact Hmem.
  - reflexivity.
  - simpl. exact Hhalt.
  - simpl. exact Hwf.
Qed.

Lemma x86_repN_cmp_step :
  forall tn L st a b,
    x86_repN tn L st ->
    a < 16 ->
    b < 16 ->
    x86_repN tn
      {| lp_pc := S (lp_pc L);
         lp_reg := lp_reg L;
         lp_mem := lp_mem L;
         lp_k := pack_k
                   (N.eqb (lget_regN (lp_reg L) a)
                          (lget_regN (lp_reg L) b))
                   (N.ltb (lget_regN (lp_reg L) a)
                          (lget_regN (lp_reg L) b));
         lp_halted := lp_halted L;
         lp_out := lp_out L |}
      (x86_cmp32 st a b).
Proof.
  intros tn L st a b Hrep Ha Hb.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  pose proof (x86_cmp32_matches_lp_cmp st a
    (lget_regN (lp_reg L) a) b (lget_regN (lp_reg L) b)
    (Hreg a Ha) (Hbound a Ha) (Hreg b Hb) (Hbound b Hb))
    as Hcmp.
  pose proof (x86_cmp32_pack_k st a
    (lget_regN (lp_reg L) a) b (lget_regN (lp_reg L) b)
    (Hreg a Ha) (Hbound a Ha) (Hreg b Hb) (Hbound b Hb))
    as Hcmpk.
  destruct Hcmp as [Hpc' [Hreg' [Hmem' [Hzf Hcf]]]].
  constructor.
  - rewrite Hpc'. rewrite Hpc. reflexivity.
  - simpl. exact Hlen.
  - intros i Hi. rewrite Hreg'. exact (Hreg i Hi).
  - intros i Hi. simpl. exact (Hbound i Hi).
  - rewrite Hmem'. exact Hmem.
  - exact Hcmpk.
  - simpl. exact Hhalt.
  - simpl. exact Hwf.
Qed.

Lemma x86_repN_jcc_step :
  forall tn L st p target,
    x86_repN tn L st ->
    lp_k L <> 3 ->
    x86_repN tn
      {| lp_pc := if pred_passes (pred_nat p) (lp_k L)
                  then target else S (lp_pc L);
         lp_reg := lp_reg L;
         lp_mem := lp_mem L;
         lp_k := lp_k L;
         lp_halted := lp_halted L;
         lp_out := lp_out L |}
      (x86_jcc st p target).
Proof.
  intros tn L st p target Hrep Hk3.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  assert (Hpk3 : pack_k (x_zf st) (x_cf st) <> 3).
  { intro Hc. apply Hk3. rewrite <- Hk. exact Hc. }
  pose proof (x86_jcc_matches_lp_jmp st p target Hpk3) as Hj.
  destruct Hj as [Hpc' [Hreg' [Hmem' [Hzf Hcf]]]].
  constructor.
  - rewrite Hpc', Hk, Hpc. reflexivity.
  - simpl. exact Hlen.
  - intros i Hi. rewrite Hreg'. exact (Hreg i Hi).
  - intros i Hi. simpl. exact (Hbound i Hi).
  - rewrite Hmem'. exact Hmem.
  - simpl. exact Hk.
  - simpl. exact Hhalt.
  - simpl. exact Hwf.
Qed.

Lemma x86_repN_call_step :
  forall tn L st target,
    x86_repN tn L st ->
    S (lp_pc L) < 2 ^ 32 ->
    x86_repN tn
      {| lp_pc := target;
         lp_reg := lset_word (lp_reg L) 15 (N.of_nat (S (lp_pc L)));
         lp_mem := lp_mem L;
         lp_k := lp_k L;
         lp_halted := lp_halted L;
         lp_out := lp_out L |}
      (x86_call st target).
Proof.
  intros tn L st target Hrep Hpc32.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  assert (Hv32 : (N.of_nat (S (lp_pc L)) < 2 ^ 32)%N).
  { apply N_of_nat_lt_two32. exact Hpc32. }
  destruct (x86_rep_regs_update L st 15 (N.of_nat (S (lp_pc L)))
    Hlen ltac:(lia) Hv32 Hreg Hbound) as [Hreg' Hbound'].
  unfold x86_call.
  rewrite Hpc.
  constructor.
  - reflexivity.
  - simpl. rewrite lset_word_length. exact Hlen.
  - simpl. apply Hreg'.
  - simpl. apply Hbound'.
  - simpl. exact Hmem.
  - simpl. exact Hk.
  - simpl. exact Hhalt.
  - simpl. exact Hwf.
Qed.

Lemma x86_repN_ret_step :
  forall tn L st,
    x86_repN tn L st ->
    x86_repN tn
      {| lp_pc := lget_reg (lp_reg L) 15;
         lp_reg := lp_reg L;
         lp_mem := lp_mem L;
         lp_k := lp_k L;
         lp_halted := lp_halted L;
         lp_out := lp_out L |}
      (x86_ret st).
Proof.
  intros tn L st Hrep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  pose proof (Hreg 15 ltac:(lia)) as Hr15.
  pose proof (Hbound 15 ltac:(lia)) as Hb15.
  unfold x86_ret, x86_reg64.
  rewrite Hr15.
  rewrite word64_of_lt32 by exact Hb15.
  unfold lget_reg.
  constructor.
  - reflexivity.
  - simpl. exact Hlen.
  - intros i Hi. simpl. exact (Hreg i Hi).
  - intros i Hi. simpl. exact (Hbound i Hi).
  - simpl. exact Hmem.
  - simpl. exact Hk.
  - simpl. exact Hhalt.
  - simpl. exact Hwf.
Qed.

Lemma x86_repN_retp_step :
  forall tn L st p,
    x86_repN tn L st ->
    lp_k L <> 3 ->
    x86_repN tn
      {| lp_pc := if pred_passes (pred_nat p) (lp_k L)
                  then lget_reg (lp_reg L) 15 else S (lp_pc L);
         lp_reg := lp_reg L;
         lp_mem := lp_mem L;
         lp_k := lp_k L;
         lp_halted := lp_halted L;
         lp_out := lp_out L |}
      (x86_retp st p).
Proof.
  intros tn L st p Hrep Hk3.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  pose proof (Hreg 15 ltac:(lia)) as Hr15.
  pose proof (Hbound 15 ltac:(lia)) as Hb15.
  assert (Hpk3 : pack_k (x_zf st) (x_cf st) <> 3).
  { intro Hc. apply Hk3. rewrite <- Hk. exact Hc. }
  pose proof (x86_retp_matches_lp_retp st p Hpk3) as Hrp.
  destruct Hrp as [Hpc' [Hreg' Hmem']].
  assert (Hret15 : N.to_nat (x86_reg64 st 15) =
      lget_reg (lp_reg L) 15).
  { unfold x86_reg64, lget_reg. rewrite Hr15.
    rewrite word64_of_lt32 by exact Hb15. reflexivity. }
  constructor.
  - rewrite Hpc', Hret15, Hk, Hpc. reflexivity.
  - simpl. exact Hlen.
  - intros i Hi. rewrite Hreg'. exact (Hreg i Hi).
  - intros i Hi. simpl. exact (Hbound i Hi).
  - rewrite Hmem'. exact Hmem.
  - simpl. exact Hk.
  - simpl. exact Hhalt.
  - simpl. exact Hwf.
Qed.

Lemma x86_repN_halt_step :
  forall tn L st,
    x86_repN tn L st ->
    x86_repN tn
      {| lp_pc := lp_pc L;
         lp_reg := lp_reg L;
         lp_mem := lp_mem L;
         lp_k := lp_k L;
         lp_halted := true;
         lp_out := lp_out L |}
      (x86_halt st).
Proof.
  intros tn L st Hrep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  unfold x86_halt.
  constructor.
  - exact Hpc.
  - exact Hlen.
  - intros i Hi. exact (Hreg i Hi).
  - intros i Hi. exact (Hbound i Hi).
  - exact Hmem.
  - exact Hk.
  - reflexivity.
  - exact Hwf.
Qed.


Lemma word64_of_lt64 :
  forall x,
    (x < 2 ^ 64)%N ->
    word64 x = x.
Proof.
  intros x Hx.
  unfold word64.
  rewrite N.land_ones.
  apply N.mod_small. exact Hx.
Qed.

Lemma word_payload_lt32N :
  forall w, (word_payload w < 2 ^ 32)%N.
Proof.
  intro w. unfold word_payload. apply N_land_mask32_lt_two32.
Qed.

Definition x86_ld32
    (st : X86State) (d a imm : nat) : X86State :=
  let addr := N.to_nat (x86_reg64 st a) + imm in
  let v := word_payload (read64_le (x_mem st) (8 * addr)) in
  {| x_pc := S (x_pc st);
     x_reg := fun i => if Nat.eqb i d then word64 v else x_reg st i;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Definition x86_st32
    (st : X86State) (a imm d : nat) : X86State :=
  let addr := N.to_nat (x86_reg64 st a) + imm in
  let v := nan_mkwordN (x86_reg64 st d) 10 in
  {| x_pc := S (x_pc st);
     x_reg := x_reg st;
     x_mem := write64_le (x_mem st) (8 * addr) (word64 v);
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Definition x86_bool32
    (st : X86State) (tbl d a b : nat) : X86State :=
  let A := x86_reg32 st a in
  let B := x86_reg32 st b in
  x86_alu32 st d (bool_resN tbl A B) false.

Definition x86_putc (st : X86State) (d : nat) : X86State :=
  {| x_pc := S (x_pc st);
     x_reg := x_reg st;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Lemma bool_resN_8 :
  forall a b,
    bool_resN 8 a b = N.land a b.
Proof.
  intros a b.
  unfold bool_resN.
  cbn.
  reflexivity.
Qed.

(** ** Core block dispatcher *)

Definition x86_exec_core (ins : InstrP) (st : X86State) : X86State :=
  match ins with
  | pMOVI d imm => x86_movi st d imm
  | pCMP a b => x86_cmp32 st a b
  | pJMP p target => x86_jcc st p target
  | pSHL d a imm => x86_shl32 st d a imm
  | pSHR d a imm => x86_shr32 st d a imm
  | pADD d a b => x86_add32 st d a b
  | pSUB d a b => x86_sub32 st d a b
  | pLD d a imm => x86_ld32 st d a imm
  | pST d a imm => x86_st32 st a imm d
  | pBOOL tbl d a b => x86_bool32 st tbl d a b
  | pPUTC d => x86_putc st d
  | pCALL target => x86_call st target
  | pRET => x86_ret st
  | pRETP p => x86_retp st p
  | pHALT => x86_halt st
  end.


(** ** Side conditions for the x86 step blocks *)

Inductive x86_step_side (tn : nat) (L : LPState) : InstrP -> Prop :=
| XSS_MOVI : forall d imm,
    d < 16 ->
    imm < 2 ^ 32 ->
    x86_step_side tn L (pMOVI d imm)
| XSS_CMP : forall a b,
    a < 16 ->
    b < 16 ->
    x86_step_side tn L (pCMP a b)
| XSS_JMP : forall p target,
    lp_k L <> 3 ->
    x86_step_side tn L (pJMP p target)
| XSS_SHL : forall d a imm,
    d < 16 ->
    a < 16 ->
    x86_step_side tn L (pSHL d a imm)
| XSS_SHR : forall d a imm,
    d < 16 ->
    a < 16 ->
    x86_step_side tn L (pSHR d a imm)
| XSS_ADD : forall d a b,
    d < 16 ->
    a < 16 ->
    b < 16 ->
    x86_step_side tn L (pADD d a b)
| XSS_SUB : forall d a b,
    d < 16 ->
    a < 16 ->
    b < 16 ->
    x86_step_side tn L (pSUB d a b)
| XSS_LD : forall d a imm,
    d < 16 ->
    a < 16 ->
    (N.to_nat (lget_regN (lp_reg L) a) + imm) < image_len_of tn ->
    (mem_getN tn (lp_mem L)
       (N.to_nat (lget_regN (lp_reg L) a) + imm) < 2 ^ 64)%N ->
    x86_step_side tn L (pLD d a imm)
| XSS_ST : forall d a imm,
    d < 16 ->
    a < 16 ->
    (N.to_nat (lget_regN (lp_reg L) a) + imm) < image_len_of tn ->
    (nan_mkwordN (lget_regN (lp_reg L) d) 10 < 2 ^ 64)%N ->
    x86_step_side tn L (pST d a imm)
| XSS_BOOL8 : forall d a b,
    d < 16 ->
    a < 16 ->
    b < 16 ->
    x86_step_side tn L (pBOOL 8 d a b)
| XSS_PUTC : forall d,
    x86_step_side tn L (pPUTC d)
| XSS_CALL : forall target,
    S (lp_pc L) < 2 ^ 32 ->
    x86_step_side tn L (pCALL target)
| XSS_RET :
    x86_step_side tn L pRET
| XSS_RETP : forall p,
    lp_k L <> 3 ->
    x86_step_side tn L (pRETP p)
| XSS_HALT :
    x86_step_side tn L pHALT.

(** ** Literal-instruction refinement theorems *)

Theorem x86_repN_MOVI :
  forall tn L st d imm,
    x86_repN tn L st ->
    d < 16 ->
    imm < 2 ^ 32 ->
    x86_repN tn (lp_execN tn L (pMOVI d imm))
      (x86_exec_core (pMOVI d imm) st).
Proof.
  intros tn L st d imm Hrep Hd Himm.
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lset_word (lp_reg L) d (N.of_nat imm);
       lp_mem := lp_mem L;
       lp_k := lp_k L;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_set_reg st d (N.of_nat imm))).
  apply x86_repN_set_reg_step.
  - exact Hrep.
  - exact Hd.
  - apply N_of_nat_lt_two32. exact Himm.
Qed.

Theorem x86_repN_CMP :
  forall tn L st a b,
    x86_repN tn L st ->
    a < 16 ->
    b < 16 ->
    x86_repN tn (lp_execN tn L (pCMP a b))
      (x86_exec_core (pCMP a b) st).
Proof.
  intros tn L st a b Hrep Ha Hb.
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lp_reg L;
       lp_mem := lp_mem L;
       lp_k := pack_k
                 (N.eqb (lget_regN (lp_reg L) a)
                        (lget_regN (lp_reg L) b))
                 (N.ltb (lget_regN (lp_reg L) a)
                        (lget_regN (lp_reg L) b));
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_cmp32 st a b)).
  apply x86_repN_cmp_step; assumption.
Qed.

Theorem x86_repN_JMP :
  forall tn L st p target,
    x86_repN tn L st ->
    lp_k L <> 3 ->
    x86_repN tn (lp_execN tn L (pJMP p target))
      (x86_exec_core (pJMP p target) st).
Proof.
  intros tn L st p target Hrep Hk3.
  change (x86_repN tn
    {| lp_pc := if pred_passes (pred_nat p) (lp_k L)
                then target else S (lp_pc L);
       lp_reg := lp_reg L;
       lp_mem := lp_mem L;
       lp_k := lp_k L;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_jcc st p target)).
  apply x86_repN_jcc_step; assumption.
Qed.

Theorem x86_repN_ADD :
  forall tn L st d a b,
    x86_repN tn L st ->
    d < 16 ->
    a < 16 ->
    b < 16 ->
    x86_repN tn (lp_execN tn L (pADD d a b))
      (x86_exec_core (pADD d a b) st).
Proof.
  intros tn L st d a b Hrep Hd Ha Hb.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  set (A := lget_regN (lp_reg L) a).
  set (B := lget_regN (lp_reg L) b).
  assert (Hra : x86_reg32 st a = A).
  { unfold A. apply x86_reg32_eq_of_small with (st:=st).
    - apply (Hreg a Ha).
    - apply (Hbound a Ha). }
  assert (Hrb : x86_reg32 st b = B).
  { unfold B. apply x86_reg32_eq_of_small with (st:=st).
    - apply (Hreg b Hb).
    - apply (Hbound b Hb). }
  replace (x86_exec_core (pADD d a b) st)
    with (x86_alu32 st d (mod32N (N.add A B)) (N.leb two32 (N.add A B)))
    by (unfold x86_exec_core, x86_add32; cbn zeta;
        rewrite Hra, Hrb; reflexivity).
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lset_word (lp_reg L) d (mod32N (N.add A B));
       lp_mem := lp_mem L;
       lp_k := pack_k (N.eqb (mod32N (N.add A B)) 0%N)
                      (N.leb two32 (N.add A B));
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_alu32 st d (mod32N (N.add A B)) (N.leb two32 (N.add A B)))).
  apply x86_repN_alu_step; [exact HrepKeep|exact Hd|apply mod32N_lt_two32].
Qed.

Theorem x86_repN_SUB :
  forall tn L st d a b,
    x86_repN tn L st ->
    d < 16 ->
    a < 16 ->
    b < 16 ->
    x86_repN tn (lp_execN tn L (pSUB d a b))
      (x86_exec_core (pSUB d a b) st).
Proof.
  intros tn L st d a b Hrep Hd Ha Hb.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  set (A := lget_regN (lp_reg L) a).
  set (B := lget_regN (lp_reg L) b).
  assert (Hra : x86_reg32 st a = A).
  { unfold A. apply x86_reg32_eq_of_small with (st:=st).
    - apply (Hreg a Ha).
    - apply (Hbound a Ha). }
  assert (Hrb : x86_reg32 st b = B).
  { unfold B. apply x86_reg32_eq_of_small with (st:=st).
    - apply (Hreg b Hb).
    - apply (Hbound b Hb). }
  replace (x86_exec_core (pSUB d a b) st)
    with (x86_alu32 st d (sub32N A B) (N.ltb A B))
    by (unfold x86_exec_core, x86_sub32; cbn zeta;
        rewrite Hra, Hrb; reflexivity).
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lset_word (lp_reg L) d (sub32N A B);
       lp_mem := lp_mem L;
       lp_k := pack_k (N.eqb (sub32N A B) 0%N) (N.ltb A B);
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_alu32 st d (sub32N A B) (N.ltb A B))).
  apply x86_repN_alu_step; [exact HrepKeep|exact Hd|apply sub32N_lt_two32].
Qed.

Theorem x86_repN_SHL :
  forall tn L st d a imm,
    x86_repN tn L st ->
    d < 16 ->
    a < 16 ->
    x86_repN tn (lp_execN tn L (pSHL d a imm))
      (x86_exec_core (pSHL d a imm) st).
Proof.
  intros tn L st d a imm Hrep Hd Ha.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  set (A := lget_regN (lp_reg L) a).
  assert (Hra : x86_reg32 st a = A).
  { unfold A. apply x86_reg32_eq_of_small with (st:=st).
    - apply (Hreg a Ha).
    - apply (Hbound a Ha). }
  replace (x86_exec_core (pSHL d a imm) st)
    with (x86_alu32 st d (shl32N A (imm mod 32)) false)
    by (unfold x86_exec_core, x86_shl32; cbn zeta;
        rewrite Hra; reflexivity).
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lset_word (lp_reg L) d (shl32N A (imm mod 32));
       lp_mem := lp_mem L;
       lp_k := pack_k (N.eqb (shl32N A (imm mod 32)) 0%N) false;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_alu32 st d (shl32N A (imm mod 32)) false)).
  apply x86_repN_alu_step; [exact HrepKeep|exact Hd|apply shl32N_lt_two32].
Qed.

Theorem x86_repN_SHR :
  forall tn L st d a imm,
    x86_repN tn L st ->
    d < 16 ->
    a < 16 ->
    x86_repN tn (lp_execN tn L (pSHR d a imm))
      (x86_exec_core (pSHR d a imm) st).
Proof.
  intros tn L st d a imm Hrep Hd Ha.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  set (A := lget_regN (lp_reg L) a).
  assert (Hra : x86_reg32 st a = A).
  { unfold A. apply x86_reg32_eq_of_small with (st:=st).
    - apply (Hreg a Ha).
    - apply (Hbound a Ha). }
  replace (x86_exec_core (pSHR d a imm) st)
    with (x86_alu32 st d (shr32N A (imm mod 32)) false)
    by (unfold x86_exec_core, x86_shr32; cbn zeta;
        rewrite Hra; reflexivity).
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lset_word (lp_reg L) d (shr32N A (imm mod 32));
       lp_mem := lp_mem L;
       lp_k := pack_k (N.eqb (shr32N A (imm mod 32)) 0%N) false;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_alu32 st d (shr32N A (imm mod 32)) false)).
  apply x86_repN_alu_step; [exact HrepKeep|exact Hd|apply shr32N_lt_two32].
Qed.

Theorem x86_repN_CALL :
  forall tn L st target,
    x86_repN tn L st ->
    S (lp_pc L) < 2 ^ 32 ->
    x86_repN tn (lp_execN tn L (pCALL target))
      (x86_exec_core (pCALL target) st).
Proof.
  intros tn L st target Hrep Hpc32.
  change (x86_repN tn
    {| lp_pc := target;
       lp_reg := lset_word (lp_reg L) 15 (N.of_nat (S (lp_pc L)));
       lp_mem := lp_mem L;
       lp_k := lp_k L;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_call st target)).
  apply x86_repN_call_step; assumption.
Qed.

Theorem x86_repN_RET :
  forall tn L st,
    x86_repN tn L st ->
    x86_repN tn (lp_execN tn L pRET) (x86_exec_core pRET st).
Proof.
  intros tn L st Hrep.
  change (x86_repN tn
    {| lp_pc := lget_reg (lp_reg L) 15;
       lp_reg := lp_reg L;
       lp_mem := lp_mem L;
       lp_k := lp_k L;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_ret st)).
  apply x86_repN_ret_step; exact Hrep.
Qed.

Theorem x86_repN_RETP :
  forall tn L st p,
    x86_repN tn L st ->
    lp_k L <> 3 ->
    x86_repN tn (lp_execN tn L (pRETP p))
      (x86_exec_core (pRETP p) st).
Proof.
  intros tn L st p Hrep Hk3.
  change (x86_repN tn
    {| lp_pc := if pred_passes (pred_nat p) (lp_k L)
                then lget_reg (lp_reg L) 15 else S (lp_pc L);
       lp_reg := lp_reg L;
       lp_mem := lp_mem L;
       lp_k := lp_k L;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_retp st p)).
  apply x86_repN_retp_step; assumption.
Qed.

Theorem x86_repN_HALT :
  forall tn L st,
    x86_repN tn L st ->
    x86_repN tn (lp_execN tn L pHALT) (x86_exec_core pHALT st).
Proof.
  intros tn L st Hrep.
  change (x86_repN tn
    {| lp_pc := lp_pc L;
       lp_reg := lp_reg L;
       lp_mem := lp_mem L;
       lp_k := lp_k L;
       lp_halted := true;
       lp_out := lp_out L |}
    (x86_halt st)).
  apply x86_repN_halt_step; exact Hrep.
Qed.


Theorem x86_repN_LD :
  forall tn L st d a imm,
    x86_repN tn L st ->
    d < 16 ->
    a < 16 ->
    let addr := N.to_nat (lget_regN (lp_reg L) a) + imm in
    addr < image_len_of tn ->
    (mem_getN tn (lp_mem L) addr < 2 ^ 64)%N ->
    x86_repN tn (lp_execN tn L (pLD d a imm))
      (x86_exec_core (pLD d a imm) st).
Proof.
  intros tn L st d a imm Hrep Hd Ha addr Haddrlen Hword64.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  assert (Hra : x86_reg64 st a = lget_regN (lp_reg L) a).
  { unfold x86_reg64. rewrite (Hreg a Ha).
    apply word64_of_lt32. apply (Hbound a Ha). }
  assert (Hread : read64_le (x_mem st) (8 * addr) =
      mem_getN tn (lp_mem L) addr).
  { rewrite Hmem.
    rewrite (read64_le_flat_mem_getN tn (lp_mem L) addr Hwf Haddrlen).
    apply word64_of_lt64. exact Hword64. }
  replace (x86_exec_core (pLD d a imm) st)
    with (x86_set_reg st d
      (word_payload (mem_getN tn (lp_mem L) addr)))
    by (unfold x86_exec_core, x86_ld32, x86_set_reg; cbn zeta;
        replace (N.to_nat (x86_reg64 st a) + imm) with addr
          by (unfold addr; rewrite Hra; reflexivity);
        rewrite Hread; reflexivity).
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lset_word (lp_reg L) d
         (word_payload (mem_getN tn (lp_mem L) addr));
       lp_mem := lp_mem L;
       lp_k := lp_k L;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_set_reg st d (word_payload (mem_getN tn (lp_mem L) addr)))).
  apply x86_repN_set_reg_step.
  - exact HrepKeep.
  - exact Hd.
  - apply word_payload_lt32N.
Qed.

Theorem x86_repN_ST :
  forall tn L st d a imm,
    x86_repN tn L st ->
    d < 16 ->
    a < 16 ->
    let addr := N.to_nat (lget_regN (lp_reg L) a) + imm in
    let v := nan_mkwordN (lget_regN (lp_reg L) d) 10 in
    addr < image_len_of tn ->
    (v < 2 ^ 64)%N ->
    x86_repN tn (lp_execN tn L (pST d a imm))
      (x86_exec_core (pST d a imm) st).
Proof.
  intros tn L st d a imm Hrep Hd Ha addr v Haddrlen Hv64.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  assert (Hra : x86_reg64 st a = lget_regN (lp_reg L) a).
  { unfold x86_reg64. rewrite (Hreg a Ha).
    apply word64_of_lt32. apply (Hbound a Ha). }
  assert (Hrd : x86_reg64 st d = lget_regN (lp_reg L) d).
  { unfold x86_reg64. rewrite (Hreg d Hd).
    apply word64_of_lt32. apply (Hbound d Hd). }
  assert (Hmem' : write64_le (x_mem st) (8 * addr) (word64 v) =
      flat_bytes (flat_wordsN (mem_setN tn (lp_mem L) addr v))).
  { rewrite Hmem.
    rewrite (write64_le_flat_bytes_lset (flat_wordsN (lp_mem L)) addr v).
    2: { rewrite (flat_wordsN_length tn (lp_mem L) Hwf). exact Haddrlen. }
    rewrite word64_of_lt64 by exact Hv64.
    rewrite <- (flat_wordsN_mem_setN tn (lp_mem L) addr v Hwf Haddrlen).
    reflexivity. }
  replace (x86_exec_core (pST d a imm) st)
    with {| x_pc := S (x_pc st);
            x_reg := x_reg st;
            x_mem := write64_le (x_mem st) (8 * addr) (word64 v);
            x_zf := x_zf st;
            x_cf := x_cf st;
            x_sf := x_sf st;
            x_halted := x_halted st |}
    by (unfold x86_exec_core, x86_st32; cbn zeta;
        rewrite Hra, Hrd; reflexivity).
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lp_reg L;
       lp_mem := mem_setN tn (lp_mem L) addr v;
       lp_k := lp_k L;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    {| x_pc := S (x_pc st);
       x_reg := x_reg st;
       x_mem := write64_le (x_mem st) (8 * addr) (word64 v);
       x_zf := x_zf st;
       x_cf := x_cf st;
       x_sf := x_sf st;
       x_halted := x_halted st |}).
  constructor.
  - simpl. rewrite Hpc. reflexivity.
  - simpl. exact Hlen.
  - intros i Hi. simpl. exact (Hreg i Hi).
  - intros i Hi. simpl. exact (Hbound i Hi).
  - simpl. exact Hmem'.
  - simpl. exact Hk.
  - simpl. exact Hhalt.
  - simpl. apply MemP_wfN_mem_setN. exact Hwf.
Qed.

Theorem x86_repN_BOOL8 :
  forall tn L st d a b,
    x86_repN tn L st ->
    d < 16 ->
    a < 16 ->
    b < 16 ->
    x86_repN tn (lp_execN tn L (pBOOL 8 d a b))
      (x86_exec_core (pBOOL 8 d a b) st).
Proof.
  intros tn L st d a b Hrep Hd Ha Hb.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  set (A := lget_regN (lp_reg L) a).
  set (B := lget_regN (lp_reg L) b).
  assert (Hra : x86_reg32 st a = A).
  { unfold A. apply x86_reg32_eq_of_small with (st:=st).
    - apply (Hreg a Ha).
    - apply (Hbound a Ha). }
  assert (Hrb : x86_reg32 st b = B).
  { unfold B. apply x86_reg32_eq_of_small with (st:=st).
    - apply (Hreg b Hb).
    - apply (Hbound b Hb). }
  assert (Hvlt : (bool_resN 8 A B < 2 ^ 32)%N).
  { rewrite bool_resN_8.
    eapply N.le_lt_trans.
    - apply N.land_le_r.
    - apply (Hbound b Hb). }
  replace (x86_exec_core (pBOOL 8 d a b) st)
    with (x86_alu32 st d (bool_resN 8 A B) false)
    by (unfold x86_exec_core, x86_bool32; cbn zeta;
        rewrite Hra, Hrb; reflexivity).
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lset_word (lp_reg L) d (bool_resN 8 A B);
       lp_mem := lp_mem L;
       lp_k := pack_k (N.eqb (bool_resN 8 A B) 0%N) false;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_alu32 st d (bool_resN 8 A B) false)).
  apply x86_repN_alu_step; [exact HrepKeep|exact Hd|exact Hvlt].
Qed.

Theorem x86_repN_PUTC :
  forall tn L st d,
    x86_repN tn L st ->
    x86_repN tn (lp_execN tn L (pPUTC d))
      (x86_exec_core (pPUTC d) st).
Proof.
  intros tn L st d Hrep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  change (x86_repN tn (lp_execN tn L (pPUTC d)) (x86_putc st d)).
  unfold lp_execN, x86_putc.
  constructor.
  - simpl. rewrite Hpc. reflexivity.
  - simpl. exact Hlen.
  - intros i Hi. simpl. exact (Hreg i Hi).
  - intros i Hi. simpl. exact (Hbound i Hi).
  - simpl. exact Hmem.
  - simpl. exact Hk.
  - simpl. exact Hhalt.
  - simpl. exact Hwf.
Qed.

Theorem x86_exec_core_refines :
  forall tn L st ins,
    x86_repN tn L st ->
    x86_step_side tn L ins ->
    x86_repN tn (lp_execN tn L ins) (x86_exec_core ins st).
Proof.
  intros tn L st ins Hrep Hside.
  destruct Hside.
  - eapply x86_repN_MOVI; eauto.
  - eapply x86_repN_CMP; eauto.
  - eapply x86_repN_JMP; eauto.
  - eapply x86_repN_SHL; eauto.
  - eapply x86_repN_SHR; eauto.
  - eapply x86_repN_ADD; eauto.
  - eapply x86_repN_SUB; eauto.
  - eapply x86_repN_LD; eauto.
  - eapply x86_repN_ST; eauto.
  - eapply x86_repN_BOOL8; eauto.
  - eapply x86_repN_PUTC; eauto.
  - eapply x86_repN_CALL; eauto.
  - eapply x86_repN_RET; eauto.
  - eapply x86_repN_RETP; eauto.
  - eapply x86_repN_HALT; eauto.
Qed.


(** ** Fetch and finite-run refinement *)

Definition x86_step_block (st : X86State) : X86State :=
  match decode_word_p (read64_le (x_mem st) (8 * x_pc st)) with
  | Some ins => x86_exec_core ins st
  | None => st
  end.

Fixpoint x86_run_block (fuel : nat) (st : X86State) : X86State :=
  match fuel with
  | 0 => st
  | S f =>
      if x_halted st then st
      else x86_run_block f (x86_step_block st)
  end.

Fixpoint x86_run_side (tn : nat) (fuel : nat) (L : LPState) : Prop :=
  match fuel with
  | 0 => True
  | S f =>
      if lp_halted L then True
      else
        (lp_pc L < image_len_of tn) /\
        (mem_getN tn (lp_mem L) (lp_pc L) < 2 ^ 64)%N /\
        exists ins,
          decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) = Some ins /\
          x86_step_side tn L ins /\
          x86_run_side tn f (lp_execN tn L ins)
  end.

Theorem x86_run_block_refines :
  forall tn fuel L st,
    x86_repN tn L st ->
    x86_run_side tn fuel L ->
    x86_repN tn (lp_runN tn fuel L) (x86_run_block fuel st).
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L st Hrep Hside.
  - cbn. exact Hrep.
  - pose proof Hrep as HrepKeep.
    destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
    destruct (lp_halted L) eqn:Eh.
    + assert (Exh : x_halted st = true) by exact Hhalt.
      cbn [lp_runN]. rewrite Eh.
      cbn [x86_run_block]. rewrite Exh.
      exact HrepKeep.
    + cbn [x86_run_side] in Hside.
      rewrite Eh in Hside.
      destruct Hside as [HpcLen [Hword [ins [Hdec [HsideIns HsideRest]]]]].
      assert (Exh : x_halted st = false) by exact Hhalt.
      cbn [lp_runN]. rewrite Eh.
      cbn [x86_run_block]. rewrite Exh.
      assert (HstepL : lp_stepN tn L = lp_execN tn L ins).
      { unfold lp_stepN. rewrite Hdec. reflexivity. }
      assert (HstepX : x86_step_block st = x86_exec_core ins st).
      { unfold x86_step_block.
        assert (Hread : read64_le (x_mem st) (8 * x_pc st) =
            mem_getN tn (lp_mem L) (lp_pc L)).
        { rewrite Hmem, Hpc.
          rewrite (read64_le_flat_mem_getN tn (lp_mem L)
            (lp_pc L) Hwf HpcLen).
          apply word64_of_lt64. exact Hword. }
        rewrite Hread, Hdec. reflexivity. }
      rewrite HstepL, HstepX.
      apply IH.
      * apply x86_exec_core_refines; assumption.
      * exact HsideRest.
Qed.

Theorem x86_run_block_halted :
  forall tn fuel L st,
    x86_repN tn L st ->
    x86_run_side tn fuel L ->
    x_halted (x86_run_block fuel st) = lp_halted (lp_runN tn fuel L).
Proof.
  intros tn fuel L st Hrep Hside.
  destruct (x86_run_block_refines tn fuel L st Hrep Hside)
    as [_ _ _ _ _ _ Hhalt _].
  exact Hhalt.
Qed.

Theorem x86_run_block_halted_iff :
  forall tn fuel L st,
    x86_repN tn L st ->
    x86_run_side tn fuel L ->
    (x_halted (x86_run_block fuel st) = true <->
     lp_halted (lp_runN tn fuel L) = true).
Proof.
  intros tn fuel L st Hrep Hside.
  rewrite (x86_run_block_halted tn fuel L st Hrep Hside).
  split; intro H; exact H.
Qed.

Print Assumptions x86_repN_alu_step.
Print Assumptions x86_repN_cmp_step.
Print Assumptions x86_repN_jcc_step.
Print Assumptions x86_repN_call_step.
Print Assumptions x86_repN_ret_step.
Print Assumptions x86_repN_retp_step.
Print Assumptions x86_repN_MOVI.
Print Assumptions x86_repN_CMP.
Print Assumptions x86_repN_JMP.
Print Assumptions x86_repN_ADD.
Print Assumptions x86_repN_SUB.
Print Assumptions x86_repN_SHL.
Print Assumptions x86_repN_SHR.
Print Assumptions x86_repN_CALL.
Print Assumptions x86_repN_RET.
Print Assumptions x86_repN_RETP.
Print Assumptions x86_repN_HALT.
Print Assumptions x86_repN_LD.
Print Assumptions x86_repN_ST.
Print Assumptions x86_repN_BOOL8.
Print Assumptions x86_repN_PUTC.
Print Assumptions x86_exec_core_refines.
Print Assumptions x86_run_block_refines.
Print Assumptions x86_run_block_halted.
Print Assumptions x86_run_block_halted_iff.
