(** * Relocation layout and single-instruction hardware control steps

    [x64_block_offset_succ] shows that the byte offset of the next
    block is the current block offset plus its encoded byte length.
    [x64_hw_step_cons] isolates fetching the first instruction from a
    byte-prefixed stream, and the following corollaries give the exact
    one-step effects of the pure hardware jump, conditional jump, call,
    return and halt instructions. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86HwBlock.

Open Scope nat_scope.

Lemma x64_block_offset_zero :
  forall prog, x64_block_offset prog 0 = 0.
Proof. intro prog. destruct prog as [|a rest]; reflexivity. Qed.

Lemma x64_block_offset_succ :
  forall prog pc ins,
    nth_error prog pc = Some ins ->
    x64_block_offset prog (S pc) =
    x64_block_offset prog pc + List.length (x64_block_bytes ins).
Proof.
  induction prog as [|a rest IH]; intros pc ins Hnth.
  - destruct pc; cbn [nth_error] in Hnth; discriminate Hnth.
  - destruct pc as [|pc].
    + cbn [nth_error] in Hnth. inversion Hnth; subst ins.
      change (List.length (x64_block_bytes a) + x64_block_offset rest 0 =
              0 + List.length (x64_block_bytes a)).
      rewrite (x64_block_offset_zero rest).
      rewrite Nat.add_0_r. reflexivity.
    + cbn [nth_error] in Hnth.
      pose proof (IH pc ins Hnth) as Hoff.
      cbn [x64_block_offset]. rewrite Hoff. lia.
Qed.

Lemma x64_hw_step_cons :
  forall i rest prefix st,
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    x64_wf i ->
    x64_hw_step (prefix ++ (x64_encode i ++ rest)) st =
    x64_hw_step_instr i (hw_ip st) st.
Proof.
  intros i rest prefix st Hip Hhalt Hwf.
  unfold x64_hw_step.
  rewrite Hhalt. cbn iota.
  rewrite Hip.
  rewrite skipn_prefix_bytes.
  rewrite (x64_decode_encode i rest Hwf).
  cbn. reflexivity.
Qed.

Lemma x64_hw_step_jmp_cons :
  forall rest prefix r st,
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    (r < 2 ^ 32)%N ->
    x64_hw_step (prefix ++ (x64_encode (xi_jmp r) ++ rest)) st =
    {| hw_exec := hw_exec st;
       hw_ip := N.to_nat r;
       hw_stack := hw_stack st;
       hw_halted := hw_halted st |}.
Proof.
  intros rest prefix r st Hip Hhalt Hr.
  rewrite (x64_hw_step_cons (xi_jmp r) rest prefix st Hip Hhalt Hr).
  reflexivity.
Qed.

Lemma x64_hw_step_jcc_cons :
  forall rest prefix cc r st,
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    (r < 2 ^ 32)%N ->
    hw_halted (x64_hw_step
      (prefix ++ (x64_encode (xi_jcc cc r) ++ rest)) st) =
    hw_halted st /\
    hw_exec (x64_hw_step
      (prefix ++ (x64_encode (xi_jcc cc r) ++ rest)) st) =
    hw_exec st /\
    hw_stack (x64_hw_step
      (prefix ++ (x64_encode (xi_jcc cc r) ++ rest)) st) =
    hw_stack st /\
    hw_ip (x64_hw_step
      (prefix ++ (x64_encode (xi_jcc cc r) ++ rest)) st) =
    if x64_cc_holds cc (z_zf (hw_exec st)) (z_cf (hw_exec st))
    then N.to_nat r
    else hw_ip st + List.length (x64_encode (xi_jcc cc r)).
Proof.
  intros rest prefix cc r st Hip Hhalt Hr.
  rewrite (x64_hw_step_cons (xi_jcc cc r) rest prefix st Hip Hhalt Hr).
  cbn [x64_hw_step_instr].
  destruct (x64_cc_holds cc (z_zf (hw_exec st)) (z_cf (hw_exec st)));
    repeat split; reflexivity.
Qed.

Lemma x64_hw_step_call_cons :
  forall rest prefix r st,
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    (r < 2 ^ 32)%N ->
    x64_hw_step (prefix ++ (x64_encode (xi_call r) ++ rest)) st =
    {| hw_exec := hw_exec st;
       hw_ip := N.to_nat r;
       hw_stack := (hw_ip st + List.length (x64_encode (xi_call r)))
                    :: hw_stack st;
       hw_halted := hw_halted st |}.
Proof.
  intros rest prefix r st Hip Hhalt Hr.
  rewrite (x64_hw_step_cons (xi_call r) rest prefix st Hip Hhalt Hr).
  reflexivity.
Qed.

Lemma x64_hw_step_ret_cons :
  forall rest prefix st,
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    hw_halted (x64_hw_step
      (prefix ++ (x64_encode xi_ret ++ rest)) st) =
      match hw_stack st with
      | [] => true
      | _ :: _ => hw_halted st
      end /\
    hw_ip (x64_hw_step
      (prefix ++ (x64_encode xi_ret ++ rest)) st) =
      match hw_stack st with
      | [] => hw_ip st
      | ret :: _ => ret
      end /\
    hw_stack (x64_hw_step
      (prefix ++ (x64_encode xi_ret ++ rest)) st) =
      match hw_stack st with
      | [] => []
      | _ :: rest' => rest'
      end.
Proof.
  intros rest prefix st Hip Hhalt.
  rewrite (x64_hw_step_cons xi_ret rest prefix st Hip Hhalt I).
  cbn [x64_hw_step_instr].
  destruct (hw_stack st) as [|ret rest']; repeat split; reflexivity.
Qed.

Lemma x64_hw_step_halt_cons :
  forall rest prefix st,
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    x64_hw_step (prefix ++ (x64_encode xi_halt ++ rest)) st =
    {| hw_exec := hw_exec st;
       hw_ip := hw_ip st;
       hw_stack := hw_stack st;
       hw_halted := true |}.
Proof.
  intros rest prefix st Hip Hhalt.
  rewrite (x64_hw_step_cons xi_halt rest prefix st Hip Hhalt I).
  reflexivity.
Qed.

Print Assumptions x64_block_offset_succ.
Print Assumptions x64_hw_step_cons.
Print Assumptions x64_hw_step_jmp_cons.
Print Assumptions x64_hw_step_jcc_cons.
Print Assumptions x64_hw_step_call_cons.
Print Assumptions x64_hw_step_ret_cons.
Print Assumptions x64_hw_step_halt_cons.
