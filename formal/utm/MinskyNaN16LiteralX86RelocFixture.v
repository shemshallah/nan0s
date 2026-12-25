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

Definition x64_hwr_next_stack
    (f : X64FullState) (ins : InstrP) (stack : list nat) : list nat :=
  match ins with
  | pCALL _ => S (f_pc f) :: stack
  | pRET =>
      match stack with [] => [] | _ :: rest => rest end
  | pRETP p =>
      if x86_pred_holds p (z_zf (f_exec f)) (z_cf (f_exec f))
      then match stack with [] => [] | _ :: rest => rest end
      else stack
  | _ => stack
  end.

Definition x64_hwr_lp_next_stack
    (L : LPState) (ins : InstrP) (stack : list nat) : list nat :=
  match ins with
  | pCALL _ => S (lp_pc L) :: stack
  | pRET =>
      match stack with [] => [] | _ :: rest => rest end
  | pRETP p =>
      if x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L)
      then match stack with [] => [] | _ :: rest => rest end
      else stack
  | _ => stack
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
            x64_hwr_lp_ok_check tn prog f (lp_execN tn L ins)
              (x64_hwr_lp_next_stack L ins stack)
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

Lemma x64_hwr_next_stack_eq_lp :
  forall tn L s ins stack,
    Z64FullRep tn L s ->
    x64_hwr_next_stack s ins stack =
    x64_hwr_lp_next_stack L ins stack.
Proof.
  intros tn L s ins stack Hrep.
  destruct Hrep as [Hmem Hpc Hhalt Hout].
  destruct (x64_memrep_flags tn L (f_exec s) Hmem) as [Hzf Hcf].
  destruct ins as [a b | p target | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x64_hwr_next_stack x64_hwr_lp_next_stack]; try reflexivity.
  - (* pCALL *)
    rewrite Hpc. reflexivity.
  - (* pRETP *)
    rewrite <- Hzf, <- Hcf. reflexivity.
Qed.

Lemma x64_hwr_step_stack :
  forall prog bytes st ins stack,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    x64_hwr_ins_side prog st ins ->
    hw_stack (hwr_hw st) = map (x64_block_offset prog) stack ->
    hw_stack (hwr_hw (x64_hwr_step prog bytes st)) =
      map (x64_block_offset prog)
        (x64_hwr_next_stack (hwr_full st) ins stack).
Proof.
  intros prog bytes st ins stack Hbytes Hwf Hrel Hh Hnth Hside Hstack.
  destruct Hrel as [Hip [Hexec [Hhalt Hout]]].
  destruct ins as [a b | p target | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |].
  - (* pCMP nonctl *)
    assert (Hwfins : x64_block_wf (pCMP a b)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pCMP a b) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pCMP a b)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pCMP a b)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pCMP a b)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pJMP *)
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pJMP p target) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pJMP p target)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_pjmp_step prog (f_pc (hwr_full st)) p target
      prefix rest (hwr_hw st) (hwr_full st) Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec (proj1 Hside) (proj2 Hside)) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_pjmp prog bytes st p target Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pSHL nonctl *)
    assert (Hwfins : x64_block_wf (pSHL d a imm)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pSHL d a imm) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pSHL d a imm)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pSHL d a imm)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pSHL d a imm)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pSHR nonctl *)
    assert (Hwfins : x64_block_wf (pSHR d a imm)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pSHR d a imm) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pSHR d a imm)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pSHR d a imm)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pSHR d a imm)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pADD nonctl *)
    assert (Hwfins : x64_block_wf (pADD d a b)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pADD d a b) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pADD d a b)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pADD d a b)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pADD d a b)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pSUB nonctl *)
    assert (Hwfins : x64_block_wf (pSUB d a b)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pSUB d a b) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pSUB d a b)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pSUB d a b)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pSUB d a b)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pLD nonctl *)
    assert (Hwfins : x64_block_wf (pLD d a imm)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pLD d a imm) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pLD d a imm)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pLD d a imm)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pLD d a imm)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pST nonctl *)
    assert (Hwfins : x64_block_wf (pST d a imm)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pST d a imm) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pST d a imm)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pST d a imm)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pST d a imm)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pMOVI nonctl *)
    assert (Hwfins : x64_block_wf (pMOVI d imm)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pMOVI d imm) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pMOVI d imm)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pMOVI d imm)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pMOVI d imm)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pBOOL nonctl *)
    assert (Hwfins : x64_block_wf (pBOOL tbl d a b)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pBOOL tbl d a b) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pBOOL tbl d a b)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pBOOL tbl d a b)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pBOOL tbl d a b)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pPUTC nonctl *)
    assert (Hwfins : x64_block_wf (pPUTC d)).
    { rewrite Forall_forall in Hwf. apply Hwf.
      eapply nth_error_In. exact Hnth. }
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pPUTC d) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pPUTC d)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) (pPUTC d)
      prefix rest (hwr_hw st) (hwr_full st) I Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hwfins) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_nonctl prog bytes st (pPUTC d)
      I Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
  - (* pCALL *)
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pCALL t) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pCALL t)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_pcall_step prog (f_pc (hwr_full st)) t
      prefix rest (hwr_hw st) (hwr_full st) Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec Hside) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_pcall prog bytes st t Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack x64_hwr_call_fix].
    rewrite Hrs, Hstack. reflexivity.
  - (* pRET *)
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) pRET Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) pRET) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    destruct Hside as [restk HsideStack].
    pose proof (x64_reloc_pret_step prog (f_pc (hwr_full st))
      prefix rest (hwr_hw st) (hwr_full st) restk Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec HsideStack) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_pret prog bytes st Hh Hnth) as Hstep.
    destruct stack as [|phead prest].
    + cbn [map] in Hstack. rewrite Hstack in HsideStack. discriminate HsideStack.
    + assert (Hcomb : map (x64_block_offset prog) (phead :: prest) =
          x64_block_offset prog
            (N.to_nat (z_mem (f_exec (hwr_full st)) (x64_slot 15))) :: restk).
      { rewrite <- Hstack. exact HsideStack. }
      cbn [map] in Hcomb. injection Hcomb as Htop Htail.
      rewrite Hstep.
      cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
      rewrite Hrs.
      exact (eq_sym Htail).
  - (* pRETP *)
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) (pRETP p) Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) (pRETP p)) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    destruct Hside as [HboundS [HflagG HstackCond]].
    assert (HflagH : negb (andb
        (z_zf (hw_exec (hwr_hw st)))
        (z_cf (hw_exec (hwr_hw st)))) = true).
    { rewrite Hexec. exact HflagG. }
    destruct (x86_pred_holds p
      (z_zf (f_exec (hwr_full st)))
      (z_cf (f_exec (hwr_full st)))) eqn:Hpred.
    + cbn iota in HstackCond.
      destruct HstackCond as [restk HsideStack].
      pose proof (x64_reloc_pretp_tk_step prog (f_pc (hwr_full st)) p
        prefix rest (hwr_hw st) (hwr_full st) restk Hnth eq_refl
        Hpref HipPrefix HhwHalt Hexec HflagH Hpred HsideStack HboundS)
        as Hrun.
      cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
      destruct Hrun as [Hri [Hre [Hrh Hrs]]].
      pose proof (x64_hwr_step_eq_pretp_tk prog bytes st p
        Hh Hnth Hpred) as Hstep.
      destruct stack as [|phead prest].
      * cbn [map] in Hstack. rewrite Hstack in HsideStack. discriminate HsideStack.
      * assert (Hcomb : map (x64_block_offset prog) (phead :: prest) =
            x64_block_offset prog
              (N.to_nat (z_mem (f_exec (hwr_full st)) (x64_slot 15))) :: restk).
        { rewrite <- Hstack. exact HsideStack. }
        cbn [map] in Hcomb. injection Hcomb as Htop Htail.
        rewrite Hstep.
        cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
        rewrite Hpred.
        cbn iota.
        rewrite Hrs.
        exact (eq_sym Htail).
    + pose proof (x64_reloc_pretp_ft_step prog (f_pc (hwr_full st)) p
        prefix rest (hwr_hw st) (hwr_full st) Hnth eq_refl
        Hpref HipPrefix HhwHalt Hexec HflagH Hpred HboundS)
        as Hrun.
      cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
      destruct Hrun as [Hri [Hre [Hrh Hrs]]].
      pose proof (x64_hwr_step_eq_pretp_ft prog bytes st p
        Hh Hnth Hpred) as Hstep.
      rewrite Hstep.
      cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
      rewrite Hpred.
      cbn iota.
      rewrite Hrs, Hstack. reflexivity.
  - (* pHALT *)
    destruct (x64_reloc_program_bytes_lookup prog
      (f_pc (hwr_full st)) pHALT Hnth)
      as [prefix [rest [HbytesEq Hpref]]].
    assert (Hbytes' : bytes =
        prefix ++ (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) pHALT) ++ rest)).
    { rewrite Hbytes, HbytesEq. reflexivity. }
    assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
    { rewrite Hip. symmetry. exact Hpref. }
    assert (HhwHalt : hw_halted (hwr_hw st) = false).
    { rewrite Hhalt. exact Hh. }
    pose proof (x64_reloc_phalt_step prog (f_pc (hwr_full st))
      prefix rest (hwr_hw st) (hwr_full st) Hnth eq_refl Hpref
      HipPrefix HhwHalt Hexec) as Hrun.
    cbn zeta in Hrun. rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_phalt prog bytes st Hh Hnth) as Hstep.
    rewrite Hstep.
    cbn [hwr_hw hwr_full hw_stack x64_hwr_next_stack].
    rewrite Hrs, Hstack. reflexivity.
Qed.

Lemma x64_hwr_ok_bool_of_lp_check :
  forall tn fuel prog bytes st L stack,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    LPReadyN tn L ->
    Z64FullRep tn L (hwr_full st) ->
    x64_hwr_rel prog st ->
    hw_stack (hwr_hw st) = map (x64_block_offset prog) stack ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    x64_hwr_lp_ok_check tn prog fuel L stack = true ->
    x64_hwr_ok_bool fuel prog bytes st = true.
Proof.
  intros tn fuel prog bytes st L stack
    Hbytes Hwf Hready Hrep Hrel Hstack Hsafe Hextra Hcheck.
  revert tn prog bytes st L stack Hbytes Hwf Hready Hrep Hrel Hstack
    Hsafe Hextra Hcheck.
  induction fuel as [|f IH]; intros tn prog bytes st L stack
    Hbytes Hwf Hready Hrep Hrel Hstack Hsafe Hextra Hcheck.
  - cbn [x64_hwr_ok_bool]. reflexivity.
  - destruct (lp_halted L) eqn:EhL.
    + assert (Ehf : f_halted (hwr_full st) = true).
      { destruct Hrep as [_ _ Hhalt _]. rewrite Hhalt. exact EhL. }
      cbn [x64_hwr_ok_bool]. rewrite Ehf. reflexivity.
    + pose proof Hrep as HrepKeep.
      cbn [lp_run_safeN] in Hsafe. rewrite EhL in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe. destruct Hsafe as [Hnth [Hside HsafeTail]].
      cbn [x64_run_extra] in Hextra. rewrite EhL in Hextra.
      rewrite Hdec in Hextra. cbn in Hextra.
      destruct Hextra as [HextraIns HextraTail].
      destruct Hrep as [Hmem Hpc Hhalt Hout].
      assert (Ehf : f_halted (hwr_full st) = false).
      { rewrite Hhalt. exact EhL. }
      assert (Hfetch : nth_error prog (f_pc (hwr_full st)) = Some ins)
        by (rewrite Hpc; exact Hnth).
      cbn [x64_hwr_ok_bool]. rewrite Ehf, Hfetch. cbn iota.
      cbn [x64_hwr_lp_ok_check] in Hcheck.
      rewrite EhL in Hcheck. rewrite Hdec in Hcheck. cbn iota in Hcheck.
      apply andb_true_iff in Hcheck.
      destruct Hcheck as [HsideBool HcheckTail].
      apply andb_true_iff. split.
      * apply x64_hwr_lp_ins_bool_sound with (tn := tn) (L := L)
          (stack := stack); assumption.
      * assert (HsideProp : x64_hwr_ins_side prog st ins).
        { apply x64_hwr_ins_side_bool_sound.
          apply x64_hwr_lp_ins_bool_sound with (tn := tn) (L := L)
            (stack := stack); assumption. }
        assert (HnextEq : x64_hwr_next_stack (hwr_full st) ins stack =
            x64_hwr_lp_next_stack L ins stack).
        { apply x64_hwr_next_stack_eq_lp with (tn := tn). exact HrepKeep. }
        rewrite <- HnextEq in HcheckTail.
        assert (HnewRep : Z64FullRep tn (lp_execN tn L ins)
            (hwr_full (x64_hwr_step prog bytes st))).
        { rewrite (x64_hwr_step_full prog bytes st ins Ehf Hfetch).
          apply (x64_full_step_all_refines tn L (hwr_full st) ins HrepKeep).
          apply x64_full_side_of_LPInstrSideN; assumption. }
        assert (HnewRel : x64_hwr_rel prog (x64_hwr_step prog bytes st)).
        { apply x64_hwr_step_rel with (ins := ins); assumption. }
        assert (HnewStack :
            hw_stack (hwr_hw (x64_hwr_step prog bytes st)) =
            map (x64_block_offset prog)
              (x64_hwr_next_stack (hwr_full st) ins stack)).
        { apply x64_hwr_step_stack with (ins := ins); assumption. }
        eapply IH with (tn := tn) (prog := prog) (bytes := bytes)
          (st := x64_hwr_step prog bytes st)
          (L := lp_execN tn L ins)
          (stack := x64_hwr_next_stack (hwr_full st) ins stack).
        -- exact Hbytes.
        -- exact Hwf.
        -- apply LPReadyN_lp_execN. exact Hready.
        -- exact HnewRep.
        -- exact HnewRel.
        -- exact HnewStack.
        -- exact HsafeTail.
        -- exact HextraTail.
        -- exact HcheckTail.
Qed.

Print Assumptions x64_hwr_next_stack_eq_lp.
Print Assumptions x64_hwr_step_stack.
Print Assumptions x64_hwr_ok_bool_of_lp_check.
