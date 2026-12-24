(** * Control-flow byte semantics for the full guest state

    Completes the byte-level execution fragment by interpreting the
    control-flow blocks: conditional/unconditional jumps (using the x86
    predicate flags), call/return through guest register 15, conditional
    return and halt.  [x64_full_step_all] agrees with [lp_execN] on all
    fifteen literal instruction forms under [Z64FullRep] and the
    explicit side predicate [x64_full_side_all]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull.

Open Scope nat_scope.

(** ** Generic payload-memory update for a register write *)

Lemma Z64MemRep_update_reg_gen :
  forall tn L L' s s' d v,
    Z64MemRep tn L s ->
    lp_reg L' = lset_word (lp_reg L) d v ->
    lp_mem L' = lp_mem L ->
    lp_k L' = lp_k L ->
    d < 16 ->
    (v < 2 ^ 32)%N ->
    z_mem s' = x64_put (z_mem s) (x64_slot d) v ->
    z_zf s' = z_zf s ->
    z_cf s' = z_cf s ->
    Z64MemRep tn L' s'.
Proof.
  intros tn L L' s s' d v Hmem HregL HmemL HkL Hd Hv Hzmem Hzf Hcf.
  pose proof Hmem as HmemKeep.
  destruct Hmem as [Hzreg Hzdata].
  constructor.
  - rewrite HregL, HkL.
    apply (Z64Rep_lset_keep (lp_reg L) (lp_k L) s s' d v
      Hzreg Hd Hv Hzmem Hzf Hcf).
  - intros a.
    rewrite HmemL.
    rewrite Hzmem.
    rewrite (x64_put_neq (z_mem s) (x64_slot d) v
      (x64_data_addr a) (x64_data_neq_slot d a Hd)).
    apply Hzdata.
Qed.

Lemma Z64MemRep_retarget :
  forall tn L L' s s',
    Z64MemRep tn L s ->
    s' = s ->
    lp_reg L' = lp_reg L ->
    lp_mem L' = lp_mem L ->
    lp_k L' = lp_k L ->
    Z64MemRep tn L' s'.
Proof.
  intros tn L L' s s' Hmem Hs HregL HmemL HkL.
  subst s'.
  destruct Hmem as [Hzreg Hzdata].
  constructor.
  - rewrite HregL, HkL. exact Hzreg.
  - intros a. rewrite HmemL. apply Hzdata.
Qed.

(** ** Full control-flow step semantics *)

Definition x64_full_step_all
    (ins : InstrP) (s : X64FullState) : X64FullState :=
  match ins with
  | pJMP p target =>
      {| f_exec := f_exec s;
         f_pc := if x86_pred_holds p
                    (z_zf (f_exec s)) (z_cf (f_exec s))
                 then target else S (f_pc s);
         f_halted := f_halted s;
         f_out := f_out s |}
  | pCALL target =>
      {| f_exec := {|
            z_mem := x64_put (z_mem (f_exec s)) (x64_slot 15)
              (N.of_nat (S (f_pc s)));
            z_eax := z_eax (f_exec s);
            z_ecx := z_ecx (f_exec s);
            z_zf := z_zf (f_exec s);
            z_cf := z_cf (f_exec s) |};
         f_pc := target;
         f_halted := f_halted s;
         f_out := f_out s |}
  | pRET =>
      {| f_exec := f_exec s;
         f_pc := N.to_nat (z_mem (f_exec s) (x64_slot 15));
         f_halted := f_halted s;
         f_out := f_out s |}
  | pRETP p =>
      {| f_exec := f_exec s;
         f_pc := if x86_pred_holds p
                    (z_zf (f_exec s)) (z_cf (f_exec s))
                 then N.to_nat (z_mem (f_exec s) (x64_slot 15))
                 else S (f_pc s);
         f_halted := f_halted s;
         f_out := f_out s |}
  | pHALT =>
      {| f_exec := f_exec s;
         f_pc := f_pc s;
         f_halted := true;
         f_out := f_out s |}
  | _ => x64_full_step ins s
  end.

Definition x64_full_side_all
    (tn : nat) (L : LPState) (ins : InstrP) : Prop :=
  match ins with
  | pJMP _ _ => lp_k L <> 3
  | pCALL _ => S (lp_pc L) < 2 ^ 32
  | pRET => True
  | pRETP _ => lp_k L <> 3
  | pHALT => True
  | _ => x64_full_side tn L ins
  end.

Theorem x64_full_step_all_refines :
  forall tn L s ins,
    Z64FullRep tn L s ->
    x64_full_side_all tn L ins ->
    Z64FullRep tn (lp_execN tn L ins) (x64_full_step_all ins s).
Proof.
  intros tn L s ins Hrep Hside.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    try (apply x64_full_step_refines; assumption).
  - (* pJMP *) destruct Hrep as [Hmem Hpc Hhalt Hout].
    pose proof Hmem as HmemOld.
    destruct Hmem as [Hzreg Hzdata].
    destruct Hzreg as [Hlen Hbound Hslot Hk].
    constructor.
    + eapply (Z64MemRep_retarget tn L (lp_execN tn L (pJMP p t))
        (f_exec s) (f_exec (x64_full_step_all (pJMP p t) s)) HmemOld).
      * reflexivity.
      * cbn [lp_execN lp_reg]; reflexivity.
      * cbn [lp_execN lp_mem]; reflexivity.
      * cbn [lp_execN lp_k]; reflexivity.
    + cbn [x64_full_step_all lp_execN f_pc lp_pc f_exec z_zf z_cf].
      rewrite Hpc.
      assert (Hpk : pack_k (z_zf (f_exec s)) (z_cf (f_exec s)) <> 3).
      { intro He. apply Hside. rewrite <- Hk. exact He. }
      pose proof (x86_pred_holds_matches_pack_k p
        (z_zf (f_exec s)) (z_cf (f_exec s)) Hpk) as Hpred.
      rewrite Hpred, Hk. reflexivity.
    + cbn [x64_full_step_all lp_execN f_halted lp_halted].
      rewrite Hhalt. reflexivity.
    + cbn [x64_full_step_all lp_execN f_out lp_out].
      rewrite Hout. reflexivity.
  - (* pCALL *) destruct Hrep as [Hmem Hpc Hhalt Hout].
    pose proof Hmem as HmemOld.
    destruct Hmem as [Hzreg Hzdata].
    destruct Hzreg as [Hlen Hbound Hslot Hk].
    assert (Hval : (N.of_nat (S (f_pc s)) < 2 ^ 32)%N).
    { apply N_of_nat_lt_two32. rewrite Hpc. exact Hside. }
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pCALL t))
        (f_exec (x64_full_step_all (pCALL t) s))).
    { eapply Z64MemRep_update_reg_gen with
        (L := L) (L' := lp_execN tn L (pCALL t))
        (s := f_exec s)
        (s' := f_exec (x64_full_step_all (pCALL t) s))
        (d := 15) (v := N.of_nat (S (f_pc s))).
      - exact HmemOld.
      - cbn [lp_execN lp_reg]. rewrite <- Hpc. reflexivity.
      - reflexivity.
      - reflexivity.
      - lia.
      - exact Hval.
      - reflexivity.
      - reflexivity.
      - reflexivity. }
    constructor.
    + exact HmemNew.
    + cbn [x64_full_step_all lp_execN f_pc lp_pc]. reflexivity.
    + cbn [x64_full_step_all lp_execN f_halted lp_halted].
      rewrite Hhalt. reflexivity.
    + cbn [x64_full_step_all lp_execN f_out lp_out].
      rewrite Hout. reflexivity.
  - (* pRET *) destruct Hrep as [Hmem Hpc Hhalt Hout].
    pose proof Hmem as HmemOld.
    destruct Hmem as [Hzreg Hzdata].
    destruct Hzreg as [Hlen Hbound Hslot Hk].
    constructor.
    + eapply (Z64MemRep_retarget tn L (lp_execN tn L pRET)
        (f_exec s) (f_exec (x64_full_step_all pRET s)) HmemOld).
      * reflexivity.
      * cbn [lp_execN lp_reg]; reflexivity.
      * cbn [lp_execN lp_mem]; reflexivity.
      * cbn [lp_execN lp_k]; reflexivity.
    + cbn [x64_full_step_all lp_execN f_pc lp_pc].
      unfold lget_reg.
      rewrite (Hslot 15 ltac:(lia)).
      reflexivity.
    + cbn [x64_full_step_all lp_execN f_halted lp_halted].
      rewrite Hhalt. reflexivity.
    + cbn [x64_full_step_all lp_execN f_out lp_out].
      rewrite Hout. reflexivity.
  - (* pRETP *) destruct Hrep as [Hmem Hpc Hhalt Hout].
    pose proof Hmem as HmemOld.
    destruct Hmem as [Hzreg Hzdata].
    destruct Hzreg as [Hlen Hbound Hslot Hk].
    constructor.
    + eapply (Z64MemRep_retarget tn L (lp_execN tn L (pRETP p))
        (f_exec s) (f_exec (x64_full_step_all (pRETP p) s)) HmemOld).
      * reflexivity.
      * cbn [lp_execN lp_reg]; reflexivity.
      * cbn [lp_execN lp_mem]; reflexivity.
      * cbn [lp_execN lp_k]; reflexivity.
    + cbn [x64_full_step_all lp_execN f_pc lp_pc].
      unfold lget_reg.
      rewrite (Hslot 15 ltac:(lia)).
      rewrite Hpc.
      assert (Hpk : pack_k (z_zf (f_exec s)) (z_cf (f_exec s)) <> 3).
      { intro He. apply Hside. rewrite <- Hk. exact He. }
      pose proof (x86_pred_holds_matches_pack_k p
        (z_zf (f_exec s)) (z_cf (f_exec s)) Hpk) as Hpred.
      rewrite Hpred, Hk. reflexivity.
    + cbn [x64_full_step_all lp_execN f_halted lp_halted].
      rewrite Hhalt. reflexivity.
    + cbn [x64_full_step_all lp_execN f_out lp_out].
      rewrite Hout. reflexivity.
  - (* pHALT *) destruct Hrep as [Hmem Hpc Hhalt Hout].
    pose proof Hmem as HmemOld.
    constructor.
    + eapply (Z64MemRep_retarget tn L (lp_execN tn L pHALT)
        (f_exec s) (f_exec (x64_full_step_all pHALT s)) HmemOld).
      * reflexivity.
      * cbn [lp_execN lp_reg]; reflexivity.
      * cbn [lp_execN lp_mem]; reflexivity.
      * cbn [lp_execN lp_k]; reflexivity.
    + cbn [x64_full_step_all lp_execN f_pc lp_pc].
      rewrite Hpc. reflexivity.
    + cbn [x64_full_step_all lp_execN f_halted lp_halted]. reflexivity.
    + cbn [x64_full_step_all lp_execN f_out lp_out].
      rewrite Hout. reflexivity.
Qed.

Print Assumptions Z64MemRep_update_reg_gen.
Print Assumptions x64_full_step_all_refines.
