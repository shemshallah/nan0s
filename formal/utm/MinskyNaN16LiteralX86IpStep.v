(** * Instruction-pointer loop agreement with the full-state step

    Except for [pCALL] (whose return-address write depends on the guest
    PC rather than the instruction block), the linear instruction-
    pointer execution of the encoded block bytes transforms the x86
    execution state exactly as the full-state literal step does.
    [x64_full_step_f_exec_eq_block_exec] proves this agreement for all
    non-CALL literal instructions, and [x64_ip_full_step_exec] combines
    it with the linear cursor loop. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop.

Open Scope nat_scope.

Definition x64_no_call (ins : InstrP) : Prop :=
  match ins with
  | pCALL _ => False
  | _ => True
  end.

Lemma x64_full_step_f_exec_eq_block_exec :
  forall ins s,
    x64_no_call ins ->
    f_exec (x64_full_step_all ins s) = x64_block_exec ins (f_exec s).
Proof.
  intros ins s Hnc.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x64_no_call] in Hnc; try contradiction;
    cbn [x64_full_step_all x64_full_step x64_block_exec x64_exec_list
         x64_block x64_jmp_block x64_exec_instr f_exec];
    try reflexivity.
  destruct p;
    cbn [x64_full_step_all x64_block_exec x64_exec_list x64_block
         x64_jmp_block x64_cc_of_preg x64_exec_instr f_exec];
    reflexivity.
Qed.

Theorem x64_ip_full_step_exec :
  forall ins rest ip s,
    x64_block_wf ins ->
    x64_no_call ins ->
    x64_cursor_exec (List.length (x64_block ins))
      (x64_block_bytes ins ++ rest) ip (f_exec s) =
    Some (ip + List.length (x64_block_bytes ins),
          f_exec (x64_full_step_all ins s)).
Proof.
  intros ins rest ip s Hwf Hnc.
  rewrite (x64_full_step_f_exec_eq_block_exec ins s Hnc).
  apply x64_ip_block_exec. exact Hwf.
Qed.

Theorem fixture_x64_ip_full_step_exec :
  forall ins rest ip s,
    In ins fixture_prog_full ->
    x64_no_call ins ->
    x64_cursor_exec (List.length (x64_block ins))
      (x64_block_bytes ins ++ rest) ip (f_exec s) =
    Some (ip + List.length (x64_block_bytes ins),
          f_exec (x64_full_step_all ins s)).
Proof.
  intros ins rest ip s Hin Hnc.
  apply x64_ip_full_step_exec; [|exact Hnc].
  pose proof fixture_x64_prog_blocks_wf as Hwf.
  rewrite Forall_forall in Hwf.
  exact (Hwf ins Hin).
Qed.

Print Assumptions x64_full_step_f_exec_eq_block_exec.
Print Assumptions x64_ip_full_step_exec.
Print Assumptions fixture_x64_ip_full_step_exec.
