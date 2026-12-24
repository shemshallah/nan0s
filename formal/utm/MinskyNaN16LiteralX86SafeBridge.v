(** * Bridge from literal safety certificates to x86 run side conditions

    [x86_run_side] carries the fetch and per-instruction side conditions
    needed by the x86 refinement theorems.  The literal safety certificate
    [lp_run_safeN] already supplies decoding, [LPInstrSideN], and the
    tail certificate.  The few differences are explicit in
    [x86_step_extra]: bounded fetch/read addresses and 64-bit word bounds
    for [LD]/[ST].  This module proves that safe literal runs satisfying
    those extra bounds satisfy [x86_run_side], and packages the resulting
    x86 block, halting and output refinements. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Output.

Open Scope nat_scope.

Definition x86_step_extra
    (tn : nat) (L : LPState) (ins : InstrP) : Prop :=
  match ins with
  | pLD _ a imm =>
      (N.to_nat (lget_regN (lp_reg L) a) + imm < image_len_of tn) /\
      (mem_getN tn (lp_mem L)
         (N.to_nat (lget_regN (lp_reg L) a) + imm) < 2 ^ 64)%N
  | pST d _ _ =>
      (nan_mkwordN (lget_regN (lp_reg L) d) 10 < 2 ^ 64)%N
  | _ => True
  end.

Fixpoint x86_run_extra (tn : nat) (fuel : nat) (L : LPState) : Prop :=
  match fuel with
  | 0 => True
  | S f =>
      if lp_halted L then True
      else
        (lp_pc L < image_len_of tn) /\
        (mem_getN tn (lp_mem L) (lp_pc L) < 2 ^ 64)%N /\
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            x86_step_extra tn L ins /\
            x86_run_extra tn f (lp_execN tn L ins)
        | None => False
        end
  end.

Lemma lt_100_two32 : 100 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 8).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma x86_step_side_of_LPInstrSideN :
  forall tn L ins,
    LPInstrSideN tn L ins ->
    x86_step_extra tn L ins ->
    x86_step_side tn L ins.
Proof.
  intros tn L ins Hside Hextra.
  destruct ins; unfold LPInstrSideN in Hside;
    unfold x86_step_extra in Hextra.
  - destruct Hside as [Ha Hb]. apply XSS_CMP; assumption.
  - apply XSS_JMP. exact Hside.
  - destruct Hside as [Hd [Hd15 [Ha [Himm Hov]]]].
    apply XSS_SHL; assumption.
  - destruct Hside as [Hd [Hd15 [Ha Himm]]].
    apply XSS_SHR; assumption.
  - destruct Hside as [Hd [Hd15 [Ha [Hb Hsum]]]].
    apply XSS_ADD; assumption.
  - destruct Hside as [Hd [Hd15 [Ha [Hb Hle]]]].
    apply XSS_SUB; assumption.
  - destruct Hside as [Hd Ha].
    destruct Hextra as [Hlen Hword].
    apply XSS_LD; assumption.
  - destruct Hside as [Hd [Ha Haddr]].
    unfold lget_reg in Haddr.
    apply XSS_ST; [exact Hd|exact Ha|exact Haddr|exact Hextra].
  - destruct Hside as [Hd [Hd15 Himm]].
    apply XSS_MOVI; assumption.
  - destruct Hside as [Htbl [Hd [Hd15 [Ha [Hb Hvb]]]]].
    subst tbl. apply XSS_BOOL8; assumption.
  - apply XSS_PUTC.
  - apply XSS_CALL.
    apply Nat.lt_le_trans with (m := 100); [lia|].
    apply Nat.lt_le_incl. exact lt_100_two32.
  - apply XSS_RET.
  - apply XSS_RETP. exact Hside.
  - apply XSS_HALT.
Qed.

Theorem lp_run_safeN_to_x86_run_side :
  forall tn fuel L prog,
    lp_run_safeN tn fuel L prog ->
    x86_run_extra tn fuel L ->
    x86_run_side tn fuel L.
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L prog Hsafe Hextra.
  - cbn. exact I.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x86_run_side]. rewrite Eh. exact I.
    + cbn [x86_run_extra] in Hextra. rewrite Eh in Hextra.
      destruct Hextra as [HpcLen [Hword HdecExtra]].
      cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe, HdecExtra.
      destruct Hsafe as [Hnth [Hside Htail]].
      destruct HdecExtra as [HextraIns HextraTail].
      cbn [x86_run_side]. rewrite Eh.
      split; [exact HpcLen|].
      split; [exact Hword|].
      exists ins. split; [exact Hdec|].
      split.
      * apply x86_step_side_of_LPInstrSideN; assumption.
      * apply IH with (prog := prog); assumption.
Qed.

Theorem x86_run_block_refines_of_safeN :
  forall tn fuel L st prog,
    x86_repN tn L st ->
    lp_run_safeN tn fuel L prog ->
    x86_run_extra tn fuel L ->
    x86_repN tn (lp_runN tn fuel L) (x86_run_block fuel st).
Proof.
  intros tn fuel L st prog Hrep Hsafe Hextra.
  apply x86_run_block_refines.
  - exact Hrep.
  - apply lp_run_safeN_to_x86_run_side with (prog := prog); assumption.
Qed.

Theorem x86_run_trace_refines_of_safeN :
  forall tn fuel L st prog,
    x86_repN tn L st ->
    lp_run_safeN tn fuel L prog ->
    x86_run_extra tn fuel L ->
    lp_out_chars (lp_out (lp_runN tn fuel L)) =
    app (lp_out_chars (lp_out L)) (x86_run_trace fuel st).
Proof.
  intros tn fuel L st prog Hrep Hsafe Hextra.
  apply x86_run_trace_refines.
  - exact Hrep.
  - apply lp_run_safeN_to_x86_run_side with (prog := prog); assumption.
Qed.

Theorem x86_run_block_halted_iff_of_safeN :
  forall tn fuel L st prog,
    x86_repN tn L st ->
    lp_run_safeN tn fuel L prog ->
    x86_run_extra tn fuel L ->
    (x_halted (x86_run_block fuel st) = true <->
     lp_halted (lp_runN tn fuel L) = true).
Proof.
  intros tn fuel L st prog Hrep Hsafe Hextra.
  apply x86_run_block_halted_iff.
  - exact Hrep.
  - apply lp_run_safeN_to_x86_run_side with (prog := prog); assumption.
Qed.

Print Assumptions x86_step_side_of_LPInstrSideN.
Print Assumptions lp_run_safeN_to_x86_run_side.
Print Assumptions x86_run_block_refines_of_safeN.
Print Assumptions x86_run_trace_refines_of_safeN.
Print Assumptions x86_run_block_halted_iff_of_safeN.
