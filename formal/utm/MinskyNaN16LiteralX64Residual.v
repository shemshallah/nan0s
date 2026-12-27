(** * Static reduction of the x86-64 extra-address checker

    Most [x64_step_extra] obligations for the fixed fixture program are
    structurally discharged: [PUTC] registers are below 16, loads/stores
    with immediate displacements use register zero, whose value is
    preserved as zero along every safe fixture run, loads through other
    registers have zero displacement, and the tape store base register
    is bounded by [LPReadyN].  Only one dynamic residual case remains
    visible: positive-displacement loads based on register 7
    ([pLD _ 7 imm] with [imm] nonzero).

    The module proves the static shape audit, register-zero preservation,
    and the reduction from [x64_run_extra] to the residual recursive
    predicate [x64_run_extra_residual]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralImage MinskyNaN16LiteralMemory
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Initial MinskyAddressRefinement
  MinskyNaN16LiteralActionPrelude MinskyNaN16Universality.

Open Scope nat_scope.

(** ** Static shape of every memory-touching fixture instruction *)

Definition x64_fixture_mem_shape (ins : InstrP) : bool :=
  match ins with
  | pLD _ a imm =>
      (Nat.eqb a 0 && Nat.leb imm 103) || Nat.eqb a 7 || Nat.eqb imm 0
  | pST _ a imm =>
      (Nat.eqb a 0 && Nat.leb imm 103) ||
      (Nat.eqb a 3 && Nat.eqb imm 0)
  | pPUTC d => Nat.ltb d 16
  | _ => true
  end.

Lemma fixture_prog_full_mem_shape :
  forallb x64_fixture_mem_shape fixture_prog_full = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_in_mem_shape :
  forall ins,
    In ins fixture_prog_full ->
    x64_fixture_mem_shape ins = true.
Proof.
  intros ins Hin.
  exact (forallb_forall_in InstrP x64_fixture_mem_shape
    fixture_prog_full fixture_prog_full_mem_shape ins Hin).
Qed.

(** ** Register zero is never written by fixture code *)

Definition x64_fixture_writes_reg0 (ins : InstrP) : bool :=
  match ins with
  | pLD d _ _ | pMOVI d _ | pSHL d _ _ | pSHR d _ _ =>
      Nat.eqb d 0
  | pADD d _ _ | pSUB d _ _ | pBOOL _ d _ _ => Nat.eqb d 0
  | _ => false
  end.

Lemma fixture_prog_full_no_write_reg0 :
  forallb (fun ins => negb (x64_fixture_writes_reg0 ins))
    fixture_prog_full = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_in_no_write_reg0 :
  forall ins,
    In ins fixture_prog_full ->
    x64_fixture_writes_reg0 ins = false.
Proof.
  intros ins Hin.
  pose proof (forallb_forall_in InstrP
    (fun i => negb (x64_fixture_writes_reg0 i))
    fixture_prog_full fixture_prog_full_no_write_reg0 ins Hin) as H.
  change (negb (x64_fixture_writes_reg0 ins) = true) in H.
  destruct (x64_fixture_writes_reg0 ins) eqn:E.
  - cbn in H. discriminate H.
  - reflexivity.
Qed.

Lemma lp_execN_reg0_preserved :
  forall tn L ins,
    x64_fixture_writes_reg0 ins = false ->
    lget_regN (lp_reg (lp_execN tn L ins)) 0 =
    lget_regN (lp_reg L) 0.
Proof.
  intros tn L ins H.
  destruct ins;
    cbn [lp_execN lp_reg x64_fixture_writes_reg0] in *;
    try reflexivity.
  - (* pSHL *) apply Nat.eqb_neq in H.
    apply (lget_regN_lset_word_neq (lp_reg L)).
    intro Hd. apply H. symmetry. exact Hd.
  - (* pSHR *) apply Nat.eqb_neq in H.
    apply (lget_regN_lset_word_neq (lp_reg L)).
    intro Hd. apply H. symmetry. exact Hd.
  - (* pADD *) apply Nat.eqb_neq in H.
    apply (lget_regN_lset_word_neq (lp_reg L)).
    intro Hd. apply H. symmetry. exact Hd.
  - (* pSUB *) apply Nat.eqb_neq in H.
    apply (lget_regN_lset_word_neq (lp_reg L)).
    intro Hd. apply H. symmetry. exact Hd.
  - (* pLD *) apply Nat.eqb_neq in H.
    apply (lget_regN_lset_word_neq (lp_reg L)).
    intro Hd. apply H. symmetry. exact Hd.
  - (* pMOVI *) apply Nat.eqb_neq in H.
    apply (lget_regN_lset_word_neq (lp_reg L)).
    intro Hd. apply H. symmetry. exact Hd.
  - (* pBOOL *) apply Nat.eqb_neq in H.
    apply (lget_regN_lset_word_neq (lp_reg L)).
    intro Hd. apply H. symmetry. exact Hd.
  - (* pCALL *)
    apply (lget_regN_lset_word_neq (lp_reg L) 15
      (N.of_nat (S (lp_pc L))) 0); lia.
Qed.

Lemma lp_runN_reg0_preserved_safe :
  forall tn fuel L,
    lget_regN (lp_reg L) 0 = 0%N ->
    lp_run_safeN tn fuel L fixture_prog_full ->
    lget_regN (lp_reg (lp_runN tn fuel L)) 0 = 0%N.
Proof.
  induction fuel as [|f IH]; intros L H0 Hsafe.
  - cbn [lp_runN]. exact H0.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [lp_runN]. rewrite Eh. exact H0.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe. destruct Hsafe as [Hnth [Hside Htail]].
      rewrite (lp_run_succN tn f L Eh).
      unfold lp_stepN. rewrite Hdec.
      apply IH.
      * rewrite lp_execN_reg0_preserved; [exact H0|].
        apply fixture_in_no_write_reg0.
        eapply nth_error_In. exact Hnth.
      * exact Htail.
Qed.

Lemma x64_embedded_loop_init_reg0 :
  forall tn rows c Kw m,
    lget_regN (lp_reg (x64_embedded_loop_init tn rows c Kw m)) 0 = 0%N.
Proof.
  intros. unfold x64_embedded_loop_init.
  change (lget_regN (lp_reg (lp_loop_initN tn
    (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw)) 0 = 0%N).
  unfold lp_loop_initN. cbn [lp_reg].
  apply lp_loop_init_regsN_r0.
Qed.

Lemma lp_runN_reg0_embedded_safe :
  forall tn rows c Kw m k,
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    lget_regN (lp_reg (lp_runN tn k
      (x64_embedded_loop_init tn rows c Kw m))) 0 = 0%N.
Proof.
  intros.
  eapply lp_runN_reg0_preserved_safe;
    [apply x64_embedded_loop_init_reg0|exact H].
Qed.

(** ** Residual dynamic address obligations *)

Definition x64_step_extra_residual (L : LPState) (ins : InstrP) : Prop :=
  match ins with
  | pLD _ 7 imm =>
      if Nat.eqb imm 0 then True
      else N.to_nat (lget_regN (lp_reg L) 7) + imm < x64_lim32
  | _ => True
  end.

Lemma N_to_nat_lt_two32_of_N :
  forall x, (x < 2 ^ 32)%N -> N.to_nat x < x64_lim32.
Proof.
  intros x H.
  rewrite x64_lim32_eq.
  rewrite <- N_to_nat_two32.
  apply N_lt_to_nat_lt. exact H.
Qed.

Lemma le_103_lt_x64_lim32 :
  forall n, n <= 103 -> n < x64_lim32.
Proof.
  intros n Hn.
  rewrite x64_lim32_eq.
  eapply Nat.le_lt_trans; [exact Hn|].
  apply Nat.lt_trans with (m := 256); [lia|exact two32_gt_256].
Qed.

Lemma x64_step_extra_of_fixture_shape :
  forall tn L ins,
    LPReadyN tn L ->
    LPInstrSideN tn L ins ->
    x64_fixture_mem_shape ins = true ->
    lget_regN (lp_reg L) 0 = 0%N ->
    x64_step_extra_residual L ins ->
    x64_step_extra tn L ins.
Proof.
  intros tn L ins Hready Hside Hshape Hr0 Hres.
  destruct Hready as [Hwf Hwords Hlen Hregs].
  destruct ins as [a b | p target | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | target | |
                 p |];
    cbn [x64_step_extra x64_step_extra_residual
          x64_fixture_mem_shape] in *; try exact I.
  - (* pLD *)
    repeat rewrite orb_true_iff in Hshape.
    destruct Hshape as [[Hshape | Ha7] | Himm0].
    + apply andb_true_iff in Hshape. destruct Hshape as [Ha0 Himm].
      apply Nat.eqb_eq in Ha0. apply Nat.leb_le in Himm.
      subst a. rewrite Hr0. cbn [N.to_nat].
      apply le_103_lt_x64_lim32. exact Himm.
    + apply Nat.eqb_eq in Ha7. subst a.
      cbn [x64_step_extra_residual] in Hres.
      destruct (Nat.eqb imm 0) eqn:Eimm.
      * apply Nat.eqb_eq in Eimm. subst imm.
        rewrite Nat.add_0_r.
        apply N_to_nat_lt_two32_of_N.
        apply Hregs. lia.
      * exact Hres.
    + apply Nat.eqb_eq in Himm0. subst imm.
      unfold LPInstrSideN in Hside. destruct Hside as [Hd Ha].
      rewrite Nat.add_0_r.
      apply N_to_nat_lt_two32_of_N.
      apply Hregs. exact Ha.
  - (* pST *)
    unfold LPInstrSideN in Hside. destruct Hside as [Hd [Ha _]].
    apply orb_true_iff in Hshape.
    destruct Hshape as [Hshape | Hshape].
    + apply andb_true_iff in Hshape. destruct Hshape as [Ha0 Himm].
      apply Nat.eqb_eq in Ha0. apply Nat.leb_le in Himm.
      subst a. rewrite Hr0. cbn [N.to_nat].
      apply le_103_lt_x64_lim32. exact Himm.
    + apply andb_true_iff in Hshape. destruct Hshape as [Ha3 Himm0].
      apply Nat.eqb_eq in Ha3. apply Nat.eqb_eq in Himm0.
      subst a. subst imm.
      rewrite Nat.add_0_r.
      apply N_to_nat_lt_two32_of_N.
      apply Hregs. exact Ha.
  - (* pPUTC *)
    apply Nat.ltb_lt in Hshape. exact Hshape.
Qed.

Fixpoint x64_run_extra_residual
    (tn : nat) (fuel : nat) (L : LPState) : Prop :=
  match fuel with
  | O => True
  | S f =>
      if lp_halted L then True
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            x64_step_extra_residual L ins /\
            x64_run_extra_residual tn f (lp_execN tn L ins)
        | None => False
        end
  end.

Theorem x64_run_extra_of_residual :
  forall tn fuel L,
    LPReadyN tn L ->
    lget_regN (lp_reg L) 0 = 0%N ->
    lp_run_safeN tn fuel L fixture_prog_full ->
    x64_run_extra_residual tn fuel L ->
    x64_run_extra tn fuel L.
Proof.
  induction fuel as [|f IH]; intros L Hready Hr0 Hsafe Hres.
  - cbn [x64_run_extra x64_run_extra_residual]. exact I.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x64_run_extra]. rewrite Eh. exact I.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe. destruct Hsafe as [Hnth [Hside Htail]].
      cbn [x64_run_extra_residual] in Hres.
      rewrite Eh, Hdec in Hres. destruct Hres as [Hstep HtailRes].
      cbn [x64_run_extra]. rewrite Eh, Hdec. split.
      * assert (Hin : In ins fixture_prog_full).
        { eapply nth_error_In. exact Hnth. }
        exact (x64_step_extra_of_fixture_shape tn L ins Hready Hside
          (fixture_in_mem_shape ins Hin) Hr0 Hstep).
      * assert (Hin : In ins fixture_prog_full).
        { eapply nth_error_In. exact Hnth. }
        apply (IH (lp_execN tn L ins)).
        -- apply LPReadyN_lp_execN; [exact Hside|exact Hready].
        -- rewrite lp_execN_reg0_preserved; [exact Hr0|].
           apply fixture_in_no_write_reg0. exact Hin.
        -- exact Htail.
        -- exact HtailRes.
Qed.

Theorem x64_run_extra_of_residual_embedded :
  forall tn rows c Kw m k,
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m) ->
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    x64_run_extra_residual tn k
      (x64_embedded_loop_init tn rows c Kw m) ->
    x64_run_extra tn k (x64_embedded_loop_init tn rows c Kw m).
Proof.
  intros tn rows c Kw m k Hready Hsafe Hres.
  exact (x64_run_extra_of_residual tn k
    (x64_embedded_loop_init tn rows c Kw m)
    Hready (x64_embedded_loop_init_reg0 tn rows c Kw m) Hsafe Hres).
Qed.

Print Assumptions fixture_prog_full_mem_shape.
Print Assumptions fixture_prog_full_no_write_reg0.
Print Assumptions lp_execN_reg0_preserved.
Print Assumptions lp_runN_reg0_preserved_safe.
Print Assumptions x64_embedded_loop_init_reg0.
Print Assumptions x64_step_extra_of_fixture_shape.
Print Assumptions x64_run_extra_of_residual.
Print Assumptions x64_run_extra_of_residual_embedded.
