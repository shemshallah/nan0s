(** * LP-level side checker for the full fixture coupled hardware run

    The coupled relocated hardware run needs an explicit side condition
    at every guest step: jump/call targets fit in 32 bits, conditional
    return flags are not simultaneously zero/carry, and hardware return
    stack tops match the guest return register at return instructions.
    This module checks those conditions directly on the literal LP state
    plus a ghost stack of guest return PCs, avoiding raw hardware
    evaluation, and converts the checker to the hardware boolean side
    condition under [Z64FullRep] and the offset-mapped stack relation. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocStep MinskyNaN16LiteralX86RelocRun.

Open Scope nat_scope.
Open Scope list_scope.

Definition x64_lp_zf (L : LPState) : bool :=
  Nat.eqb ((lp_k L / 2) mod 2) 1.

Definition x64_lp_cf (L : LPState) : bool :=
  Nat.eqb (lp_k L mod 2) 1.

Lemma x64_memrep_flags :
  forall tn L s,
    Z64MemRep tn L s ->
    x64_lp_zf L = z_zf s /\ x64_lp_cf L = z_cf s.
Proof.
  intros tn L s Hmem.
  destruct Hmem as [Hz _].
  destruct Hz as [Hlen Hbound Hslot Hk].
  unfold x64_lp_zf, x64_lp_cf.
  split.
  - rewrite <- Hk. apply pack_k_zf.
  - rewrite <- Hk. apply pack_k_lf.
Qed.

Lemma x64_memrep_slot15 :
  forall tn L s,
    Z64MemRep tn L s ->
    z_mem s (x64_slot 15) = lget_regN (lp_reg L) 15.
Proof.
  intros tn L s Hmem.
  destruct Hmem as [Hz _].
  destruct Hz as [Hlen Hbound Hslot Hk].
  apply Hslot. lia.
Qed.

Definition x64_hwr_lp_stack_ok (L : LPState) (stack : list nat) : bool :=
  match stack with
  | [] => false
  | p :: _ => Nat.eqb p (N.to_nat (lget_regN (lp_reg L) 15))
  end.

Definition x64_hwr_lp_ins_bool
    (prog : list InstrP) (L : LPState) (stack : list nat)
    (ins : InstrP) : bool :=
  match ins with
  | pJMP _ target =>
      x64_nat_lt_two32 (x64_block_offset prog target) &&
      x64_nat_lt_two32 (x64_block_offset prog (S (lp_pc L)))
  | pCALL target =>
      x64_nat_lt_two32 (x64_block_offset prog target)
  | pRET =>
      x64_hwr_lp_stack_ok L stack
  | pRETP p =>
      x64_nat_lt_two32 (x64_block_offset prog (S (lp_pc L))) &&
      negb (andb (x64_lp_zf L) (x64_lp_cf L)) &&
      (if x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L)
       then x64_hwr_lp_stack_ok L stack
       else true)
  | _ => true
  end.

Fixpoint x64_hwr_lp_ok_check
    (tn : nat) (prog : list InstrP) (fuel : nat)
    (L : LPState) (stack : list nat) : bool :=
  match fuel with
  | O => true
  | S f =>
      if lp_halted L then true
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | None => false
        | Some ins =>
            x64_hwr_lp_ins_bool prog L stack ins &&
            match ins with
            | pCALL _ =>
                x64_hwr_lp_ok_check tn prog f
                  (lp_execN tn L ins) (S (lp_pc L) :: stack)
            | pRET =>
                match stack with
                | p :: rest =>
                    x64_hwr_lp_ok_check tn prog f
                      (lp_execN tn L ins) rest
                | [] => false
                end
            | pRETP p =>
                if x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L)
                then match stack with
                     | q :: rest =>
                         x64_hwr_lp_ok_check tn prog f
                           (lp_execN tn L ins) rest
                     | [] => false
                     end
                else x64_hwr_lp_ok_check tn prog f
                       (lp_execN tn L ins) stack
            | _ => x64_hwr_lp_ok_check tn prog f
                     (lp_execN tn L ins) stack
            end
        end
  end.

Lemma andb3_true_intro :
  forall a b c : bool,
    a = true -> b = true -> c = true -> (a && b && c) = true.
Proof. intros a b c Ha Hb Hc. subst. reflexivity. Qed.

Lemma x64_hwr_stack_top_of_lp_ok :
  forall tn prog st L stack,
    Z64FullRep tn L (hwr_full st) ->
    hw_stack (hwr_hw st) = map (x64_block_offset prog) stack ->
    x64_hwr_lp_stack_ok L stack = true ->
    x64_hwr_stack_top_matches prog (hwr_full st) (hwr_hw st) = true.
Proof.
  intros tn prog st L stack Hrep Hstack Hok.
  destruct Hrep as [Hmem Hpc Hhalt Hout].
  destruct stack as [|p rest].
  - cbn [x64_hwr_lp_stack_ok] in Hok. discriminate Hok.
  - cbn [x64_hwr_lp_stack_ok] in Hok.
    apply Nat.eqb_eq in Hok.
    unfold x64_hwr_stack_top_matches.
    rewrite Hstack.
    cbn [map].
    rewrite Hok.
    rewrite (x64_memrep_slot15 tn L
      (f_exec (hwr_full st)) Hmem).
    apply Nat.eqb_refl.
Qed.

Lemma x64_hwr_lp_ins_bool_sound :
  forall tn prog st L stack ins,
    Z64FullRep tn L (hwr_full st) ->
    hw_stack (hwr_hw st) = map (x64_block_offset prog) stack ->
    x64_hwr_lp_ins_bool prog L stack ins = true ->
    x64_hwr_ins_side_bool prog st ins = true.
Proof.
  intros tn prog st L stack ins Hrep Hstack H.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hmem Hpc Hhalt Hout].
  destruct (x64_memrep_flags tn L (f_exec (hwr_full st)) Hmem)
    as [Hzf Hcf].
  destruct ins as [a b | p target | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x64_hwr_lp_ins_bool x64_hwr_ins_side_bool] in *;
    try reflexivity.
  - (* pJMP *)
    rewrite Hpc. exact H.
  - (* pCALL *)
    exact H.
  - (* pRET *)
    apply x64_hwr_stack_top_of_lp_ok
      with (tn := tn) (L := L) (stack := stack); assumption.
  - (* pRETP *)
    assert (HboundL := andb3_true_1 _ _ _ H).
    assert (HflagL := andb3_true_2 _ _ _ H).
    assert (HcondL := andb3_true_3 _ _ _ H).
    apply andb3_true_intro.
    + rewrite Hpc. exact HboundL.
    + rewrite <- Hzf, <- Hcf. exact HflagL.
    + rewrite <- Hzf, <- Hcf.
      destruct (x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L)) eqn:Ep.
      * try rewrite Ep in HcondL. cbn iota in HcondL. cbn iota.
        apply x64_hwr_stack_top_of_lp_ok
          with (tn := tn) (L := L) (stack := stack);
          [exact HrepKeep | exact Hstack | exact HcondL].
      * try rewrite Ep in HcondL. cbn iota in HcondL. cbn iota.
        reflexivity.
Qed.

Print Assumptions x64_memrep_flags.
Print Assumptions x64_memrep_slot15.
Print Assumptions x64_hwr_stack_top_of_lp_ok.
Print Assumptions x64_hwr_lp_ins_bool_sound.
