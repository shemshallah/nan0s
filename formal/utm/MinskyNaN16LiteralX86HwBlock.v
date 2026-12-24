(** * Straight-line hardware block execution at the instruction pointer

    When a block contains no control-flow instruction, the pure
    byte-linear hardware machine decodes and executes its encoded
    instructions sequentially from the initial byte IP, leaves the
    return stack and halted flag unchanged, and transforms the execution
    state exactly as [x64_block_exec].  The IP advances by the encoded
    block length. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86ByteControl.

Open Scope nat_scope.

Definition x64_no_ctl_instr (i : X64Instr) : Prop :=
  match i with
  | xi_jmp _ | xi_jcc _ _ | xi_call _ | xi_ret | xi_halt => False
  | _ => True
  end.

Lemma x64_hw_step_instr_no_ctl :
  forall i ip st,
    x64_no_ctl_instr i ->
    x64_hw_step_instr i ip st =
    {| hw_exec := x64_exec_instr i (hw_exec st);
       hw_ip := ip + List.length (x64_encode i);
       hw_stack := hw_stack st;
       hw_halted := hw_halted st |}.
Proof.
  intros i ip st H.
  destruct i; cbn [x64_no_ctl_instr x64_hw_step_instr] in *;
    try contradiction; reflexivity.
Qed.

Lemma skipn_prefix_bytes :
  forall (A : Type) (l1 l2 : list A),
    skipn (List.length l1) (l1 ++ l2) = l2.
Proof.
  intros A l1. induction l1 as [|x xs IH]; intros l2.
  - reflexivity.
  - cbn [List.length app skipn]. apply IH.
Qed.

Lemma x64_hw_run_straight_encode :
  forall is prefix rest st,
    hw_ip st = List.length prefix ->
    Forall x64_no_ctl_instr is ->
    Forall x64_wf is ->
    hw_halted st = false ->
    x64_hw_run (List.length is)
      (prefix ++ (x64_encode_program is ++ rest)) st =
    {| hw_exec := x64_exec_list is (hw_exec st);
       hw_ip := List.length prefix + List.length (x64_encode_program is);
       hw_stack := hw_stack st;
       hw_halted := hw_halted st |}.
Proof.
  intros is.
  induction is as [|i is IH]; intros prefix rest st Hprem Hnc Hwf Hhalt.
  - cbn [List.length x64_encode_program map concat x64_exec_list x64_hw_run].
    rewrite Nat.add_0_r.
    destruct st as [ex ip stk haltf].
    cbn [hw_ip] in Hprem. subst ip.
    reflexivity.
  - inversion Hnc as [|? ? Hnci Hncis]; subst.
    inversion Hwf as [|? ? Hwfi Hwfis]; subst.
    change (x64_hw_run (S (List.length is))
      (prefix ++ ((x64_encode i ++ x64_encode_program is) ++ rest)) st =
      {| hw_exec := x64_exec_list is (x64_exec_instr i (hw_exec st));
         hw_ip := List.length prefix +
           List.length (x64_encode i ++ x64_encode_program is);
         hw_stack := hw_stack st;
         hw_halted := hw_halted st |}).
    cbn [x64_hw_run].
    rewrite Hhalt. cbn iota.
    assert (Hstep : x64_hw_step
        (prefix ++ ((x64_encode i ++ x64_encode_program is) ++ rest)) st =
      {| hw_exec := x64_exec_instr i (hw_exec st);
         hw_ip := List.length prefix + List.length (x64_encode i);
         hw_stack := hw_stack st;
         hw_halted := false |}).
    { unfold x64_hw_step. rewrite Hhalt. cbn iota.
      rewrite Hprem.
      rewrite skipn_prefix_bytes.
      rewrite <- app_assoc.
      rewrite (x64_decode_encode i (x64_encode_program is ++ rest) Hwfi).
      cbn. rewrite <- Hhalt.
      apply x64_hw_step_instr_no_ctl. exact Hnci. }
    rewrite Hstep.
    assert (Hbytes :
      prefix ++ ((x64_encode i ++ x64_encode_program is) ++ rest) =
      (prefix ++ x64_encode i) ++ (x64_encode_program is ++ rest)).
    { rewrite <- app_assoc. rewrite app_assoc. reflexivity. }
    rewrite Hbytes.
    rewrite (IH (prefix ++ x64_encode i) rest
      {| hw_exec := x64_exec_instr i (hw_exec st);
         hw_ip := List.length prefix + List.length (x64_encode i);
         hw_stack := hw_stack st;
         hw_halted := false |}).
    + cbn [hw_exec hw_ip hw_stack hw_halted].
      rewrite List.length_app, List.length_app.
      rewrite <- Nat.add_assoc. reflexivity.
    + cbn [hw_ip]. rewrite List.length_app. reflexivity.
    + exact Hncis.
    + exact Hwfis.
    + cbn [hw_halted]. reflexivity.
Qed.

Theorem x64_hw_block_exec_nonctl :
  forall ins prefix rest st,
    hw_ip st = List.length prefix ->
    Forall x64_no_ctl_instr (x64_block ins) ->
    x64_block_wf ins ->
    hw_halted st = false ->
    x64_hw_run (List.length (x64_block ins))
      (prefix ++ (x64_block_bytes ins ++ rest)) st =
    {| hw_exec := x64_block_exec ins (hw_exec st);
       hw_ip := List.length prefix + List.length (x64_block_bytes ins);
       hw_stack := hw_stack st;
       hw_halted := hw_halted st |}.
Proof.
  intros ins prefix rest st Hprem Hnc Hwf Hhalt.
  unfold x64_block_bytes, x64_block_exec.
  apply x64_hw_run_straight_encode; assumption.
Qed.

Print Assumptions x64_hw_step_instr_no_ctl.
Print Assumptions x64_hw_run_straight_encode.
Print Assumptions x64_hw_block_exec_nonctl.
