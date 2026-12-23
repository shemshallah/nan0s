(** * Track D output-level x86 refinement

    The halting refinement in [MinskyNaN16LiteralX86Refine.v] deliberately
    ignores the literal output buffer [lp_out].  This module adds the
    output observation without changing the x86 state: [x86_run_trace]
    records the characters emitted by the [PUTC] blocks while replaying
    the same fetch/execute sequence as [x86_run_block].  The theorem
    [x86_run_trace_refines] proves that the literal output buffer grows
    by exactly that trace under the guest representation relation and
    the run side conditions. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
From Coq Require Import Strings.String.

Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralX86Refine.

Open Scope nat_scope.

(** ** Literal output as a character list *)

Fixpoint lp_out_chars (s : string) : list Ascii.ascii :=
  match s with
  | EmptyString => []
  | String c rest => c :: lp_out_chars rest
  end.

Lemma lp_out_chars_snoc :
  forall s c,
    lp_out_chars (append s (String c EmptyString)) =
    app (lp_out_chars s) [c].
Proof.
  intros s c. induction s as [|a rest IH].
  - reflexivity.
  - simpl. rewrite IH. reflexivity.
Qed.

Lemma decode_word_p_pPUTC_d_lt16 :
  forall w d,
    decode_word_p w = Some (pPUTC d) ->
    d < 16.
Proof.
  intros w d H.
  unfold decode_word_p in H.
  destruct (andb (nan_hvalid_N (N.shiftr w 48))
                 (nan_hvalid_N (swap16 (N.land w 0xFFFF)))) eqn:E;
    [|discriminate H].
  destruct (Nat.eqb (word_op w) 0) eqn:E0; [discriminate H|].
  destruct (Nat.eqb (word_op w) 1) eqn:E1; [discriminate H|].
  destruct (Nat.eqb (word_op w) 3) eqn:E3; [discriminate H|].
  destruct (Nat.eqb (word_op w) 4) eqn:E4; [discriminate H|].
  destruct (Nat.eqb (word_op w) 5) eqn:E5; [discriminate H|].
  destruct (Nat.eqb (word_op w) 6) eqn:E6; [discriminate H|].
  destruct (Nat.eqb (word_op w) 7) eqn:E7; [discriminate H|].
  destruct (Nat.eqb (word_op w) 8) eqn:E8; [discriminate H|].
  destruct (Nat.eqb (word_op w) 9) eqn:E9; [discriminate H|].
  destruct (Nat.eqb (word_op w) 10) eqn:E10.
  { destruct (pred_of_n_full (word_n_N w)) as [p|] eqn:Ep;
      [discriminate H|discriminate H]. }
  destruct (Nat.eqb (word_op w) 11) eqn:E11; [discriminate H|].
  destruct (Nat.eqb (word_op w) 12) eqn:E12.
  { destruct (Nat.eqb (word_n_N w) 15) eqn:E15; [discriminate H|].
    destruct (pred_of_n_full (word_n_N w)) as [p|] eqn:Ep;
      [discriminate H|discriminate H]. }
  destruct (Nat.eqb (word_op w) 21) eqn:E21.
  - injection H as Heq. rewrite <- Heq. apply word_d_lt_16.
  - destruct (Nat.eqb (word_op w) 255) eqn:E255.
    + destruct (Nat.eqb (word_n_N w) 15) eqn:E15;
        [discriminate H|discriminate H].
    + discriminate H.
Qed.

(** ** x86 output trace *)

Definition x86_out_char (st : X86State) (d : nat) : Ascii.ascii :=
  Ascii.ascii_of_nat
    (N.to_nat (N.land (x86_reg64 st d) 255%N)).

Definition x86_ins_trace (ins : InstrP) (st : X86State) : list Ascii.ascii :=
  match ins with
  | pPUTC d => [x86_out_char st d]
  | _ => []
  end.

Fixpoint x86_run_trace (fuel : nat) (st : X86State) : list Ascii.ascii :=
  match fuel with
  | 0 => []
  | S f =>
      if x_halted st then []
      else
        match decode_word_p (read64_le (x_mem st) (8 * x_pc st)) with
        | Some ins =>
            app (x86_ins_trace ins st)
              (x86_run_trace f (x86_exec_core ins st))
        | None => []
        end
  end.

(** ** Per-instruction and run-level output agreement *)

Lemma lp_out_execN_chars :
  forall tn L ins st,
    x86_repN tn L st ->
    (forall d, ins = pPUTC d -> d < 16) ->
    lp_out_chars (lp_out (lp_execN tn L ins)) =
    app (lp_out_chars (lp_out L)) (x86_ins_trace ins st).
Proof.
  intros tn L ins st Hrep Hguard.
  destruct ins;
    try (simpl; rewrite app_nil_r; reflexivity).
  (* Remaining case: pPUTC d *)
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  assert (Hd : d < 16).
  { apply Hguard. reflexivity. }
  assert (Hx86d : x86_reg64 st d = lget_regN (lp_reg L) d).
  { unfold x86_reg64. rewrite (Hreg d Hd).
    apply word64_of_lt32. apply (Hbound d Hd). }
  change (lp_out_chars
      (append (lp_out L)
        (String (Ascii.ascii_of_nat
          (N.to_nat (N.land (lget_regN (lp_reg L) d) 255%N)))
          EmptyString)) =
    app (lp_out_chars (lp_out L)) [x86_out_char st d]).
  rewrite lp_out_chars_snoc.
  unfold x86_out_char.
  f_equal.
  f_equal.
  f_equal.
  rewrite Hx86d. reflexivity.
Qed.

Theorem x86_run_trace_refines :
  forall tn fuel L st,
    x86_repN tn L st ->
    x86_run_side tn fuel L ->
    lp_out_chars (lp_out (lp_runN tn fuel L)) =
    app (lp_out_chars (lp_out L)) (x86_run_trace fuel st).
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L st Hrep Hside.
  - cbn. rewrite app_nil_r. reflexivity.
  - pose proof Hrep as HrepKeep.
    destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
    destruct (lp_halted L) eqn:Eh.
    + cbn [lp_runN x86_run_trace]. rewrite Eh, Hhalt.
      cbn. rewrite app_nil_r. reflexivity.
    + cbn [x86_run_side] in Hside.
      rewrite Eh in Hside.
      destruct Hside as [HpcLen [Hword [ins [Hdec [HsideIns HsideRest]]]]].
      cbn [lp_runN]. rewrite Eh.
      assert (Hread : read64_le (x_mem st) (8 * x_pc st) =
          mem_getN tn (lp_mem L) (lp_pc L)).
      { rewrite Hmem, Hpc.
        rewrite (read64_le_flat_mem_getN tn (lp_mem L)
          (lp_pc L) Hwf HpcLen).
        apply word64_of_lt64. exact Hword. }
      assert (HstepL : lp_stepN tn L = lp_execN tn L ins).
      { unfold lp_stepN. rewrite Hdec. reflexivity. }
      assert (HstepX : x86_step_block st = x86_exec_core ins st).
      { unfold x86_step_block. rewrite Hread, Hdec. reflexivity. }
      rewrite HstepL.
      assert (HrepNew : x86_repN tn (lp_execN tn L ins)
          (x86_exec_core ins st)).
      { apply x86_exec_core_refines; assumption. }
      assert (Hguard : forall d, ins = pPUTC d -> d < 16).
      { intros d Hins. subst ins.
        apply decode_word_p_pPUTC_d_lt16 in Hdec. exact Hdec. }
      rewrite (IH (lp_execN tn L ins) (x86_exec_core ins st)
        HrepNew HsideRest).
      rewrite (lp_out_execN_chars tn L ins st HrepKeep Hguard).
      cbn [x86_run_trace].
      rewrite Hhalt.
      rewrite Hread, Hdec, HstepX.
      rewrite app_assoc. reflexivity.
Qed.

Corollary x86_run_trace_from_empty :
  forall tn fuel L st,
    x86_repN tn L st ->
    x86_run_side tn fuel L ->
    lp_out L = EmptyString ->
    lp_out_chars (lp_out (lp_runN tn fuel L)) = x86_run_trace fuel st.
Proof.
  intros tn fuel L st Hrep Hside Hempty.
  rewrite (x86_run_trace_refines tn fuel L st Hrep Hside).
  rewrite Hempty. reflexivity.
Qed.

Print Assumptions lp_out_chars_snoc.
Print Assumptions decode_word_p_pPUTC_d_lt16.
Print Assumptions lp_out_execN_chars.
Print Assumptions x86_run_trace_refines.
Print Assumptions x86_run_trace_from_empty.
