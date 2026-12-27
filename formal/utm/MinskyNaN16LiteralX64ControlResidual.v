(** * Static reduction of the coupled-hardware control checker

    For the fixed fixture program, every jump/call target byte offset is
    below [2^32], and the predicated-return flag admissibility follows
    from [LPInstrSideN] together with the invariant [lp_k < 4].  The
    coupled-hardware LP checker [x64_hwr_lp_ok_check] therefore reduces
    to the residual dynamic obligations on the symbolic return stack:
    matching return top/link register at [RET] and taken [RETP], plus the
    predicate outcome for [RETP]. *)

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
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralExternalFixtureAnchors
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralX64Initial
  MinskyAddressRefinement MinskyNaN16Universality.

Open Scope nat_scope.

(** ** Fixture target and shift shape *)

Definition x64_fixture_control_shape (ins : InstrP) : bool :=
  match ins with
  | pJMP _ target => Nat.ltb target 99
  | pCALL target => Nat.ltb target 99
  | pSHL _ _ imm | pSHR _ _ imm => Nat.ltb 0 (imm mod 32)
  | _ => true
  end.

Lemma fixture_prog_full_control_shape :
  forallb x64_fixture_control_shape fixture_prog_full = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_in_control_shape :
  forall ins,
    In ins fixture_prog_full ->
    x64_fixture_control_shape ins = true.
Proof.
  intros ins Hin.
  exact (forallb_forall_in InstrP x64_fixture_control_shape
    fixture_prog_full fixture_prog_full_control_shape ins Hin).
Qed.

Lemma fixture_prog_full_length :
  List.length fixture_prog_full = 99%nat.
Proof.
  destruct literal_full_code_decodes as [_ [_ Hlen]].
  exact Hlen.
Qed.

Lemma nth_error_lt_length :
  forall (A : Type) (l : list A) (i : nat) (x : A),
    nth_error l i = Some x -> i < List.length l.
Proof.
  intros A l. induction l as [|a rest IH]; intros i x H.
  - destruct i; cbn [nth_error] in H; discriminate.
  - destruct i as [|i].
    + cbn [nth_error] in H. inversion H; subst.
      cbn [List.length]. lia.
    + cbn [nth_error] in H.
      apply IH in H. cbn [List.length]. lia.
Qed.

Lemma nth_error_fixture_lt99 :
  forall pc ins,
    nth_error fixture_prog_full pc = Some ins -> pc < 99.
Proof.
  intros pc ins H.
  rewrite <- fixture_prog_full_length.
  exact (nth_error_lt_length InstrP fixture_prog_full pc ins H).
Qed.

(** ** Byte-offset bound for every fixture program counter *)

Lemma x64_program_bytes_cons :
  forall ins rest,
    x64_program_bytes (ins :: rest) =
    x64_block_bytes ins ++ x64_program_bytes rest.
Proof.
  intros ins rest.
  unfold x64_program_bytes.
  rewrite x64_program_flat_bytes.
  change (List.concat (x64_block_bytes ins :: map x64_block_bytes rest) =
    x64_block_bytes ins ++
      x64_encode_program (x64_program rest)).
  cbn [List.concat].
  rewrite <- x64_program_flat_bytes.
  reflexivity.
Qed.

Lemma x64_block_offset_le_program_bytes :
  forall prog pc,
    pc <= List.length prog ->
    x64_block_offset prog pc <= List.length (x64_program_bytes prog).
Proof.
  induction prog as [|ins rest IH]; intros pc Hpc.
  - destruct pc; cbn [x64_block_offset List.length] in *; [lia|lia].
  - destruct pc as [|k].
    + cbn [x64_block_offset]. lia.
    + cbn [List.length] in Hpc.
      assert (Hk : k <= List.length rest) by lia.
      specialize (IH k Hk).
      cbn [x64_block_offset].
      rewrite x64_program_bytes_cons.
      rewrite List.length_app.
      lia.
Qed.

Lemma fixture_program_bytes_length :
  List.length (x64_program_bytes fixture_prog_full) = 1647%nat.
Proof.
  unfold x64_program_bytes.
  change (List.length fixture_x64 = 1647%nat).
  apply external_anchor_fixture_x64_bytes.
Qed.

Lemma fixture_block_offset_lt_two32 :
  forall pc, pc <= 99 -> x64_block_offset fixture_prog_full pc < 2 ^ 32.
Proof.
  intros pc Hpc.
  pose proof (x64_block_offset_le_program_bytes fixture_prog_full pc
    ltac:(rewrite fixture_prog_full_length; exact Hpc)) as Hle.
  rewrite fixture_program_bytes_length in Hle.
  assert (Hlt : 1647 < 2 ^ 32).
  { eapply Nat.lt_le_trans with (m := 2 ^ 11).
    - apply Nat.ltb_lt. vm_compute. reflexivity.
    - apply Nat.pow_le_mono_r; lia. }
  lia.
Qed.

Lemma x64_nat_lt_two32_of_nat_lt :
  forall n, n < 2 ^ 32 -> x64_nat_lt_two32 n = true.
Proof.
  intros n H.
  unfold x64_nat_lt_two32.
  apply N.ltb_lt.
  apply N_of_nat_lt_two32.
  exact H.
Qed.

(** ** [lp_k < 4] is preserved along safe runs *)

Lemma lp_execN_k_lt4 :
  forall tn L ins,
    lp_k L < 4 ->
    lp_k (lp_execN tn L ins) < 4.
Proof.
  intros tn L ins Hk.
  destruct ins; cbn [lp_execN lp_k] in *;
    try exact Hk; try apply pack_k_lt_4.
Qed.

Lemma lp_runN_k_lt4_safe :
  forall tn fuel L,
    lp_k L < 4 ->
    lp_run_safeN tn fuel L fixture_prog_full ->
    lp_k (lp_runN tn fuel L) < 4.
Proof.
  induction fuel as [|f IH]; intros L Hk Hsafe.
  - cbn [lp_runN]. exact Hk.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [lp_runN]. rewrite Eh. exact Hk.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe. destruct Hsafe as [Hnth [Hside Htail]].
      rewrite (lp_run_succN tn f L Eh).
      unfold lp_stepN. rewrite Hdec.
      apply IH.
      * apply lp_execN_k_lt4. exact Hk.
      * exact Htail.
Qed.

Lemma x64_embedded_loop_init_k_lt4 :
  forall tn rows c Kw m,
    lp_k (x64_embedded_loop_init tn rows c Kw m) < 4.
Proof.
  intros. unfold x64_embedded_loop_init.
  change (lp_k (lp_loop_initN tn
    (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw) < 4).
  unfold lp_loop_initN. cbn [lp_k]. lia.
Qed.

Lemma x64_lp_flags_not_both_of_k :
  forall L,
    lp_k L < 4 ->
    lp_k L <> 3 ->
    negb (andb (x64_lp_zf L) (x64_lp_cf L)) = true.
Proof.
  intros L Hlt Hne.
  destruct (lp_k L) as [|[|[|[|k]]]] eqn:Ek.
  - rewrite Ek. cbn [x64_lp_zf x64_lp_cf]. reflexivity.
  - rewrite Ek. cbn [x64_lp_zf x64_lp_cf]. reflexivity.
  - rewrite Ek. cbn [x64_lp_zf x64_lp_cf]. reflexivity.
  - exfalso. apply Hne. exact Ek.
  - lia.
Qed.

(** ** Residual coupled-hardware obligations *)

Definition x64_hwr_lp_stack_residual
    (L : LPState) (stack : list nat) (ins : InstrP) : Prop :=
  match ins with
  | pRET => x64_hwr_lp_stack_ok L stack = true
  | pRETP p =>
      if x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L)
      then x64_hwr_lp_stack_ok L stack = true
      else True
  | _ => True
  end.

Lemma x64_hwr_lp_stack_residual_elim :
  forall L stack p,
    (if x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L)
     then x64_hwr_lp_stack_ok L stack = true else True) ->
    (if x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L)
     then x64_hwr_lp_stack_ok L stack else true) = true.
Proof.
  intros L stack p H.
  destruct (x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L)) eqn:E.
  - cbn. exact H.
  - reflexivity.
Qed.

Lemma x64_hwr_lp_ins_bool_of_fixture :
  forall tn L stack pc ins,
    nth_error fixture_prog_full pc = Some ins ->
    LPInstrSideN tn L ins ->
    lp_k L < 4 ->
    x64_hwr_lp_stack_residual L stack ins ->
    x64_hwr_lp_ins_bool fixture_prog_full L stack ins = true.
Proof.
  intros tn L stack pc ins Hnth Hside Hk Hres.
  assert (Hin : In ins fixture_prog_full).
  { eapply nth_error_In. exact Hnth. }
  assert (Hctrl : x64_fixture_control_shape ins = true).
  { apply fixture_in_control_shape. exact Hin. }
  assert (Hpc : pc < 99) by (apply nth_error_fixture_lt99 with ins; exact Hnth).
  destruct ins;
    cbn [x64_hwr_lp_ins_bool x64_hwr_lp_stack_residual
          x64_fixture_control_shape] in *;
    try reflexivity.
  - (* pJMP *)
    apply Nat.ltb_lt in Hctrl.
    apply andb_true_iff. split.
    + apply x64_nat_lt_two32_of_nat_lt.
      apply fixture_block_offset_lt_two32. lia.
    + apply x64_nat_lt_two32_of_nat_lt.
      apply fixture_block_offset_lt_two32. lia.
  - (* pCALL *)
    apply Nat.ltb_lt in Hctrl.
    apply x64_nat_lt_two32_of_nat_lt.
    apply fixture_block_offset_lt_two32. lia.
  - (* pRET *)
    exact Hres.
  - (* pRETP *)
    cbn [LPInstrSideN] in Hside.
    apply andb_true_iff. split.
    + apply andb_true_iff. split.
      * apply x64_nat_lt_two32_of_nat_lt.
        apply fixture_block_offset_lt_two32. lia.
      * apply (x64_lp_flags_not_both_of_k L Hk Hside).
    + apply x64_hwr_lp_stack_residual_elim.
      exact Hres.
Qed.

Fixpoint x64_hwr_lp_ok_check_residual
    (tn : nat) (fuel : nat) (L : LPState) (stack : list nat) : Prop :=
  match fuel with
  | O => True
  | S f =>
      if lp_halted L then True
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            x64_hwr_lp_stack_residual L stack ins /\
            x64_hwr_lp_ok_check_residual tn f (lp_execN tn L ins)
              (x64_hwr_lp_next_stack L ins stack)
        | None => False
        end
  end.

Theorem x64_hwr_lp_ok_check_of_residual :
  forall tn fuel L stack,
    lp_k L < 4 ->
    lp_run_safeN tn fuel L fixture_prog_full ->
    x64_hwr_lp_ok_check_residual tn fuel L stack ->
    x64_hwr_lp_ok_check tn fixture_prog_full fuel L stack = true.
Proof.
  induction fuel as [|f IH]; intros L stack Hk Hsafe Hres.
  - cbn [x64_hwr_lp_ok_check]. reflexivity.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x64_hwr_lp_ok_check]. rewrite Eh. reflexivity.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe. destruct Hsafe as [Hnth [Hside Htail]].
      cbn [x64_hwr_lp_ok_check_residual] in Hres.
      rewrite Eh, Hdec in Hres. destruct Hres as [Hstep HtailRes].
      cbn [x64_hwr_lp_ok_check]. rewrite Eh, Hdec.
      apply andb_true_iff. split.
      * exact (x64_hwr_lp_ins_bool_of_fixture tn L stack (lp_pc L) ins
          Hnth Hside Hk Hstep).
      * apply (IH (lp_execN tn L ins)
          (x64_hwr_lp_next_stack L ins stack)).
        -- apply lp_execN_k_lt4. exact Hk.
        -- exact Htail.
        -- exact HtailRes.
Qed.

Theorem x64_hwr_lp_ok_check_embedded_of_residual :
  forall tn rows c Kw m k,
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    x64_hwr_lp_ok_check_residual tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] ->
    x64_hwr_lp_ok_check tn fixture_prog_full k
      (x64_embedded_loop_init tn rows c Kw m) [7] = true.
Proof.
  intros tn rows c Kw m k Hsafe Hres.
  exact (x64_hwr_lp_ok_check_of_residual tn k
    (x64_embedded_loop_init tn rows c Kw m) [7]
    (x64_embedded_loop_init_k_lt4 tn rows c Kw m) Hsafe Hres).
Qed.

Print Assumptions fixture_prog_full_control_shape.
Print Assumptions fixture_block_offset_lt_two32.
Print Assumptions lp_runN_k_lt4_safe.
Print Assumptions x64_lp_flags_not_both_of_k.
Print Assumptions x64_hwr_lp_ins_bool_of_fixture.
Print Assumptions x64_hwr_lp_ok_check_of_residual.
Print Assumptions x64_hwr_lp_ok_check_embedded_of_residual.
