(** * One-step control simulation for the finite abstract automaton

    Given a concrete [CtrlInv] state and a fixture instruction, one
    concrete replacement either halts (for [HALT]) or reaches one of the
    abstract successors from [abs_step].  The abstract successor records
    the concrete updated pc, return stack, link register, known-flag bits
    and register-3 class. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64ControlAbstract
  MinskyNaN16LiteralX64ControlShape
  MinskyNaN16LiteralX64ControlSimAux
  MinskyNaN16LiteralX64ControlSimStepAux
  MinskyNaN16LiteralX64ControlStepFields
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete.

Open Scope nat_scope.

Lemma pred_passes_always4 :
  forall k, k < 4 -> pred_passes (pred_nat pALWAYS) k = true.
Proof.
  intros k Hk.
  destruct k as [|[|[|[|k]]]];
    try (vm_compute; reflexivity); lia.
Qed.

Lemma pred_passes_never4 :
  forall k, k < 4 -> pred_passes (pred_nat pNEVER) k = false.
Proof.
  intros k Hk.
  destruct k as [|[|[|[|k]]]];
    try (vm_compute; reflexivity); lia.
Qed.

Definition ctrl_next_abs
    (tn : nat) (L : LPState) (stack : list nat)
    (zk ck : bool) (s : CtrlAbs) (ins : InstrP) : CtrlAbs :=
  let p := x64_ref_next_known ins (zk, ck) in
  mkCtrlAbs
    (lp_pc (lp_execN tn L ins))
    (x64_hwr_lp_next_stack L ins stack)
    (abs_r15_next s ins)
    (fst p) (snd p)
    (abs_r3_next s ins).

Definition ctrl_plain_ins (ins : InstrP) : Prop :=
  match ins with
  | pJMP _ _ | pCALL _ | pRET | pRETP _ | pHALT => False
  | _ => True
  end.

Lemma ctrl_inv_next_of_member :
  forall tn L stack zk ck s ins,
    CtrlInv tn L stack zk ck s ->
    nth_error fixture_prog_full (lp_pc L) = Some ins ->
    LPInstrSideN tn L ins ->
    In (ctrl_next_abs tn L stack zk ck s ins) (abs_step s) ->
    CtrlInv tn (lp_execN tn L ins)
      (x64_hwr_lp_next_stack L ins stack)
      (fst (x64_ref_next_known ins (zk, ck)))
      (snd (x64_ref_next_known ins (zk, ck)))
      (ctrl_next_abs tn L stack zk ck s ins).
Proof.
  intros tn L stack zk ck s ins Hinv Hnth Hside Hin.
  pose proof (ctrl_step_state_fields tn L stack zk ck s ins
    Hinv Hnth Hside) as Hf.
  destruct Hf as [Hready [Hk [Hr0 [Hm99 [Hm103 [Hr15 [Hr3hi Hr3lo]]]]]]].
  set (s' := ctrl_next_abs tn L stack zk ck s ins).
  change (In s' (abs_step s)) in Hin.
  change (CtrlInv tn (lp_execN tn L ins)
      (x64_hwr_lp_next_stack L ins stack)
      (fst (x64_ref_next_known ins (zk, ck)))
      (snd (x64_ref_next_known ins (zk, ck))) s').
  constructor.
  - unfold s', ctrl_next_abs. reflexivity.
  - unfold s', ctrl_next_abs. reflexivity.
  - unfold s', ctrl_next_abs. reflexivity.
  - unfold s', ctrl_next_abs. reflexivity.
  - unfold s', ctrl_next_abs. cbn [ca_r15]. exact Hr15.
  - unfold s', ctrl_next_abs. cbn [ca_r3hi]. intro Hb. apply Hr3hi. exact Hb.
  - unfold s', ctrl_next_abs. cbn [ca_r3hi]. intro Hb. apply Hr3lo. exact Hb.
  - exact Hready.
  - exact Hk.
  - exact Hr0.
  - exact Hm99.
  - exact Hm103.
  - apply ctrl_abs_ok_step with (s := s).
    + exact (ci_abs tn L stack zk ck s Hinv).
    + exact Hin.
Qed.

Lemma ctrl_next_abs_plain_in :
  forall tn L stack zk ck s ins,
    lp_pc L = ca_pc s ->
    stack = ca_stack s ->
    zk = ca_zk s ->
    ck = ca_ck s ->
    nth_error fixture_prog_full (ca_pc s) = Some ins ->
    ctrl_plain_ins ins ->
    In (ctrl_next_abs tn L stack zk ck s ins) (abs_step s).
Proof.
  intros tn L stack zk ck s ins Hpc Hstk Hzk Hck Hnth Hplain.
  unfold abs_step. rewrite Hnth.
  unfold ctrl_next_abs.
  destruct ins; simpl in Hplain; try contradiction;
    cbn [abs_ins_step lp_execN lp_pc x64_hwr_lp_next_stack
         x64_ref_next_known abs_r15_next abs_r3_next];
    left; try rewrite Hpc; try rewrite Hstk;
    try rewrite Hzk; try rewrite Hck; reflexivity.
Qed.

Lemma ctrl_next_abs_jmp_in :
  forall tn L stack zk ck s p target,
    lp_pc L = ca_pc s ->
    stack = ca_stack s ->
    zk = ca_zk s ->
    ck = ca_ck s ->
    nth_error fixture_prog_full (ca_pc s) = Some (pJMP p target) ->
    lp_k L < 4 ->
    In (ctrl_next_abs tn L stack zk ck s (pJMP p target)) (abs_step s).
Proof.
  intros tn L stack zk ck s p target
    Hpc Hstk Hzk Hck Hnth Hk.
  unfold abs_step. rewrite Hnth.
  unfold ctrl_next_abs.
  destruct p;
    cbn [abs_ins_step lp_execN lp_pc x64_hwr_lp_next_stack
         x64_ref_next_known abs_r15_next abs_r3_next].
  - (* pEQ *)
    destruct (pred_passes (pred_nat pEQ) (lp_k L)) eqn:E;
      [left|right; left]; try rewrite Hpc; try rewrite Hstk;
      try rewrite Hzk; try rewrite Hck; reflexivity.
  - (* pNE *)
    destruct (pred_passes (pred_nat pNE) (lp_k L)) eqn:E;
      [left|right; left]; try rewrite Hpc; try rewrite Hstk;
      try rewrite Hzk; try rewrite Hck; reflexivity.
  - (* pLT *)
    destruct (pred_passes (pred_nat pLT) (lp_k L)) eqn:E;
      [left|right; left]; try rewrite Hpc; try rewrite Hstk;
      try rewrite Hzk; try rewrite Hck; reflexivity.
  - (* pGE *)
    destruct (pred_passes (pred_nat pGE) (lp_k L)) eqn:E;
      [left|right; left]; try rewrite Hpc; try rewrite Hstk;
      try rewrite Hzk; try rewrite Hck; reflexivity.
  - (* pGT *)
    destruct (pred_passes (pred_nat pGT) (lp_k L)) eqn:E;
      [left|right; left]; try rewrite Hpc; try rewrite Hstk;
      try rewrite Hzk; try rewrite Hck; reflexivity.
  - (* pLE *)
    destruct (pred_passes (pred_nat pLE) (lp_k L)) eqn:E;
      [left|right; left]; try rewrite Hpc; try rewrite Hstk;
      try rewrite Hzk; try rewrite Hck; reflexivity.
  - (* pALWAYS *)
    rewrite pred_passes_always4 by exact Hk. cbn.
    left. try rewrite Hpc; try rewrite Hstk;
      try rewrite Hzk; try rewrite Hck; reflexivity.
  - (* pNEVER *)
    rewrite pred_passes_never4 by exact Hk. cbn.
    left. try rewrite Hpc; try rewrite Hstk;
      try rewrite Hzk; try rewrite Hck; reflexivity.
Qed.

Lemma ctrl_next_abs_call_in :
  forall tn L stack zk ck s target,
    lp_pc L = ca_pc s ->
    stack = ca_stack s ->
    zk = ca_zk s ->
    ck = ca_ck s ->
    nth_error fixture_prog_full (ca_pc s) = Some (pCALL target) ->
    In (ctrl_next_abs tn L stack zk ck s (pCALL target)) (abs_step s).
Proof.
  intros tn L stack zk ck s target Hpc Hstk Hzk Hck Hnth.
  unfold abs_step. rewrite Hnth.
  unfold ctrl_next_abs.
  cbn [abs_ins_step lp_execN lp_pc x64_hwr_lp_next_stack
       x64_ref_next_known abs_r15_next abs_r3_next].
  left. try rewrite Hpc; try rewrite Hstk;
    try rewrite Hzk; try rewrite Hck; reflexivity.
Qed.

Lemma ctrl_next_abs_ret_in :
  forall tn L stack zk ck s,
    lp_pc L = ca_pc s ->
    stack = ca_stack s ->
    zk = ca_zk s ->
    ck = ca_ck s ->
    nth_error fixture_prog_full (ca_pc s) = Some pRET ->
    lget_reg (lp_reg L) 15 = ca_r15 s ->
    stack_head_eq_bool (ca_stack s) (ca_r15 s) = true ->
    In (ctrl_next_abs tn L stack zk ck s pRET) (abs_step s).
Proof.
  intros tn L stack zk ck s Hpc Hstk Hzk Hck Hnth Hreg15 Hhead.
  destruct (ca_stack s) as [|top rest] eqn:Est.
  { cbn [stack_head_eq_bool] in Hhead. discriminate Hhead. }
  cbn [stack_head_eq_bool] in Hhead.
  apply Nat.eqb_eq in Hhead. subst top.
  unfold abs_step, ctrl_next_abs.
  rewrite Hnth.
  cbn [abs_ins_step lp_execN lp_pc x64_hwr_lp_next_stack
       x64_ref_next_known abs_r15_next abs_r3_next].
  try rewrite Hpc; try rewrite Hstk; try rewrite Est;
    try rewrite Hzk; try rewrite Hck; try rewrite Hreg15.
  try rewrite Nat.eqb_refl.
  cbn; first [apply in_eq | left; reflexivity | reflexivity | auto].
Qed.

Lemma ctrl_next_abs_retp_in :
  forall tn L stack zk ck s p,
    lp_pc L = ca_pc s ->
    stack = ca_stack s ->
    zk = ca_zk s ->
    ck = ca_ck s ->
    nth_error fixture_prog_full (ca_pc s) = Some (pRETP p) ->
    lp_k L < 4 ->
    lp_k L <> 3 ->
    lget_reg (lp_reg L) 15 = ca_r15 s ->
    stack_head_eq_bool (ca_stack s) (ca_r15 s) = true ->
    In (ctrl_next_abs tn L stack zk ck s (pRETP p)) (abs_step s).
Proof.
  intros tn L stack zk ck s p
    Hpc Hstk Hzk Hck Hnth Hklt Hkne Hreg15 Hhead.
  destruct (ca_stack s) as [|top rest] eqn:Est.
  { cbn [stack_head_eq_bool] in Hhead. discriminate Hhead. }
  cbn [stack_head_eq_bool] in Hhead.
  apply Nat.eqb_eq in Hhead. subst top.
  unfold abs_step, ctrl_next_abs.
  rewrite Hnth.
  cbn [abs_ins_step lp_execN lp_pc x64_hwr_lp_next_stack
       x64_ref_next_known abs_r15_next abs_r3_next].
  try rewrite Hpc; try rewrite Hstk; try rewrite Est;
    try rewrite Hzk; try rewrite Hck; try rewrite Hreg15.
  try rewrite Nat.eqb_refl.
  rewrite (x86_pred_holds_lp_eq L p Hklt Hkne).
  destruct (pred_passes (pred_nat p) (lp_k L)) eqn:E;
    cbn; first [apply in_eq | left; reflexivity | reflexivity | auto].
Qed.

Lemma abs_hwr_stack_head_of_ok :
  forall s ins,
    abs_hwr_res_ok s = true ->
    nth_error fixture_prog_full (ca_pc s) = Some ins ->
    match ins with
    | pRET => stack_head_eq_bool (ca_stack s) (ca_r15 s) = true
    | pRETP _ => stack_head_eq_bool (ca_stack s) (ca_r15 s) = true
    | _ => True
    end.
Proof.
  intros s ins Hok Hnth.
  unfold abs_hwr_res_ok in Hok.
  rewrite Hnth in Hok.
  destruct ins; try exact I; assumption.
Qed.

Theorem ctrl_step_sim :
  forall tn L stack zk ck s ins,
    CtrlInv tn L stack zk ck s ->
    nth_error fixture_prog_full (lp_pc L) = Some ins ->
    LPInstrSideN tn L ins ->
    lp_halted (lp_execN tn L ins) = true \/
    exists s',
      In s' (abs_step s) /\
      CtrlInv tn (lp_execN tn L ins)
        (x64_hwr_lp_next_stack L ins stack)
        (fst (x64_ref_next_known ins (zk, ck)))
        (snd (x64_ref_next_known ins (zk, ck))) s'.
Proof.
  intros tn L stack zk ck s ins Hinv Hnth Hside.
  pose proof (ci_pc tn L stack zk ck s Hinv) as Hpc.
  pose proof (ci_stack tn L stack zk ck s Hinv) as Hstk.
  pose proof (ci_zk tn L stack zk ck s Hinv) as Hzk.
  pose proof (ci_ck tn L stack zk ck s Hinv) as Hck.
  pose proof (ci_klt tn L stack zk ck s Hinv) as Hklt.
  pose proof (ci_r15 tn L stack zk ck s Hinv) as Hr15N.
  assert (Hreg15 : lget_reg (lp_reg L) 15 = ca_r15 s).
  { unfold lget_reg. rewrite Hr15N. apply Nat2N.id. }
  pose proof (ci_abs tn L stack zk ck s Hinv) as Habs.
  pose proof (ctrl_abs_ok_local s Habs) as Hloc.
  destruct (abs_local_ok_parts s Hloc)
    as [Hhwrok [Hshadowok [Hp29 [Hp22 [Hp42 [Hp92 Hp58]]]]]].
  assert (Hnth_abs :
      nth_error fixture_prog_full (ca_pc s) = Some ins).
  { rewrite <- Hpc. exact Hnth. }
  destruct ins as [a b | p target | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | target | |
                 p |].
  - (* pCMP *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pCMP a b)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pCMP a b)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pJMP *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pJMP p target)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pJMP p target)) (abs_step s)).
    { apply ctrl_next_abs_jmp_in; assumption.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pSHL *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pSHL d a imm)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pSHL d a imm)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pSHR *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pSHR d a imm)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pSHR d a imm)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pADD *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pADD d a b)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pADD d a b)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pSUB *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pSUB d a b)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pSUB d a b)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pLD *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pLD d a imm)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pLD d a imm)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pST *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pST d a imm)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pST d a imm)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pMOVI *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pMOVI d imm)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pMOVI d imm)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pBOOL *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pBOOL tbl d a b)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pBOOL tbl d a b)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pPUTC *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pPUTC d)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pPUTC d)) (abs_step s)).
    { apply ctrl_next_abs_plain_in; auto; try exact I.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pCALL *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pCALL target)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pCALL target)) (abs_step s)).
    { apply ctrl_next_abs_call_in; assumption.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pRET *)
    right. exists (ctrl_next_abs tn L stack zk ck s pRET).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s pRET) (abs_step s)).
    { apply ctrl_next_abs_ret_in; try assumption.
      pose proof (abs_hwr_stack_head_of_ok s pRET Hhwrok Hnth_abs) as Hhead.
      cbn in Hhead. exact Hhead.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pRETP *)
    right. exists (ctrl_next_abs tn L stack zk ck s (pRETP p)).
    assert (Hin : In (ctrl_next_abs tn L stack zk ck s (pRETP p)) (abs_step s)).
    { apply ctrl_next_abs_retp_in; try assumption.
      * cbn [LPInstrSideN] in Hside. exact Hside.
      * pose proof (abs_hwr_stack_head_of_ok s (pRETP p)
          Hhwrok Hnth_abs) as Hhead.
        cbn in Hhead. exact Hhead.
    }
    split; [exact Hin|].
    apply ctrl_inv_next_of_member; auto.
  - (* pHALT *)
    left. reflexivity.
Qed.

Print Assumptions pred_passes_always4.
Print Assumptions pred_passes_never4.
Print Assumptions ctrl_inv_next_of_member.
Print Assumptions ctrl_next_abs_plain_in.
Print Assumptions ctrl_next_abs_jmp_in.
Print Assumptions ctrl_next_abs_call_in.
Print Assumptions ctrl_next_abs_ret_in.
Print Assumptions ctrl_next_abs_retp_in.
Print Assumptions ctrl_step_sim.
