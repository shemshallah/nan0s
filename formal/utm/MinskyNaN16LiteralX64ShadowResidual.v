(** * Static reduction of the reference known-flag shadow checker

    For the fixed fixture program, shift-count positivity and call-target
    byte-offset bounds are static.  The shadow checker
    [x64_ref_lp_shadow_check] therefore reduces to two dynamic residual
    obligations: knownness of ZF/CF at conditional jumps and predicated
    returns, and return-stack depth below eight at calls. *)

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
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocProgram MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64ControlResidual
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralExternalFixtureAnchors
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralX64Initial
  MinskyAddressRefinement MinskyNaN16Universality.

Open Scope nat_scope.

Definition x64_ref_lp_shadow_residual
    (stack : list nat) (zk ck : bool) (ins : InstrP) : Prop :=
  match ins with
  | pJMP p _ =>
      match p with
      | pALWAYS | pNEVER => True
      | _ => x64_ref_ready_pair (x64_cc_of_preg p) zk ck = true
      end
  | pRETP p =>
      x64_ref_ready_pair (x64_cc_not_of_preg p) zk ck = true
  | pCALL _ => Nat.ltb (List.length stack) 8 = true
  | _ => True
  end.

Lemma x64_ref_lp_shadow_ins_bool_of_fixture :
  forall pc ins stack zk ck,
    nth_error fixture_prog_full pc = Some ins ->
    x64_ref_lp_shadow_residual stack zk ck ins ->
    x64_ref_lp_shadow_ins_bool fixture_prog_full pc stack zk ck ins = true.
Proof.
  intros pc ins stack zk ck Hnth Hres.
  assert (Hin : In ins fixture_prog_full).
  { eapply nth_error_In. exact Hnth. }
  assert (Hctrl : x64_fixture_control_shape ins = true).
  { apply fixture_in_control_shape. exact Hin. }
  assert (Hpc : pc < 99) by (apply nth_error_fixture_lt99 with ins; exact Hnth).
  destruct ins;
    cbn [x64_ref_lp_shadow_ins_bool x64_ref_lp_shadow_residual
          x64_fixture_control_shape] in *;
    try reflexivity.
  - (* pJMP *)
    destruct p;
      cbn [x64_ref_lp_shadow_ins_bool x64_ref_lp_shadow_residual] in *;
      try reflexivity;
      exact Hres.
  - (* pSHL *)
    exact Hctrl.
  - (* pSHR *)
    exact Hctrl.
  - (* pCALL *)
    apply andb_true_iff. split.
    + exact Hres.
    + apply x64_nat_lt_two32_of_nat_lt.
      apply fixture_block_offset_lt_two32. lia.
  - (* pRETP *)
    exact Hres.
Qed.

Fixpoint x64_ref_lp_shadow_check_residual
    (tn : nat) (fuel : nat) (L : LPState)
    (stack : list nat) (zk ck : bool) : Prop :=
  match fuel with
  | O => True
  | S f =>
      if lp_halted L then True
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            x64_ref_lp_shadow_residual stack zk ck ins /\
            let p := x64_ref_next_known ins (zk, ck) in
            x64_ref_lp_shadow_check_residual tn f (lp_execN tn L ins)
              (x64_hwr_lp_next_stack L ins stack)
              (fst p) (snd p)
        | None => False
        end
  end.

Theorem x64_ref_lp_shadow_check_of_residual :
  forall tn fuel L stack zk ck,
    lp_run_safeN tn fuel L fixture_prog_full ->
    x64_ref_lp_shadow_check_residual tn fuel L stack zk ck ->
    x64_ref_lp_shadow_check tn fixture_prog_full fuel L stack zk ck = true.
Proof.
  induction fuel as [|f IH]; intros L stack zk ck Hsafe Hres.
  - cbn [x64_ref_lp_shadow_check]. reflexivity.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x64_ref_lp_shadow_check]. rewrite Eh. reflexivity.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe. destruct Hsafe as [Hnth [Hside Htail]].
      cbn [x64_ref_lp_shadow_check_residual] in Hres.
      rewrite Eh, Hdec in Hres. destruct Hres as [Hstep HtailRes].
      cbn [x64_ref_lp_shadow_check]. rewrite Eh, Hdec.
      apply andb_true_iff. split.
      * exact (x64_ref_lp_shadow_ins_bool_of_fixture (lp_pc L) ins
          stack zk ck Hnth Hstep).
      * cbn zeta. apply (IH (lp_execN tn L ins)
          (x64_hwr_lp_next_stack L ins stack)
          (fst (x64_ref_next_known ins (zk, ck)))
          (snd (x64_ref_next_known ins (zk, ck)))).
        -- exact Htail.
        -- exact HtailRes.
Qed.

Theorem x64_ref_lp_shadow_check_embedded_of_residual :
  forall tn rows c Kw m k,
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    x64_ref_lp_shadow_check_residual tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] true true ->
    x64_ref_lp_shadow_check tn fixture_prog_full k
      (x64_embedded_loop_init tn rows c Kw m) [7] true true = true.
Proof.
  intros tn rows c Kw m k Hsafe Hres.
  exact (x64_ref_lp_shadow_check_of_residual tn k
    (x64_embedded_loop_init tn rows c Kw m) [7] true true Hsafe Hres).
Qed.

Print Assumptions x64_ref_lp_shadow_ins_bool_of_fixture.
Print Assumptions x64_ref_lp_shadow_check_of_residual.
Print Assumptions x64_ref_lp_shadow_check_embedded_of_residual.
