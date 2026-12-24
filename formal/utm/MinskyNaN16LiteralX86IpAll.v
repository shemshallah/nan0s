(** * Uniform IP-loop agreement including CALL

    [x64_ip_block_exec_full] post-processes the linear instruction-
    pointer result with the single guest-PC-dependent effect that the
    encoded block cannot express by itself: for [pCALL] it writes the
    return address into guest register slot 15.  For all other literal
    instructions it is the identity.  With this hook,
    [x64_ip_full_step_exec_all] covers all fifteen literal instruction
    forms, including [pCALL], and [fixture_x64_ip_full_step_exec_all]
    specializes it to the assembled fixture program. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep.

Open Scope nat_scope.

Definition x64_call_return_write (pc : nat) (e : X64ExecState)
    : X64ExecState :=
  {| z_mem := x64_put (z_mem e) (x64_slot 15) (N.of_nat (S pc));
     z_eax := z_eax e;
     z_ecx := z_ecx e;
     z_zf := z_zf e;
     z_cf := z_cf e |}.

Definition x64_ip_block_exec_full
    (ins : InstrP) (s : X64FullState) (e : X64ExecState) : X64ExecState :=
  match ins with
  | pCALL _ => x64_call_return_write (f_pc s) e
  | _ => e
  end.

Lemma x64_full_step_f_exec_eq_ip_exec_all :
  forall ins s,
    x64_ip_block_exec_full ins s (x64_block_exec ins (f_exec s)) =
    f_exec (x64_full_step_all ins s).
Proof.
  intros ins s.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    try (unfold x64_ip_block_exec_full;
         symmetry;
         apply x64_full_step_f_exec_eq_block_exec;
         exact I).
  unfold x64_ip_block_exec_full.
  cbn [x64_block_exec x64_exec_list x64_exec_instr x64_block
       x64_full_step_all f_exec].
  reflexivity.
Qed.

Theorem x64_ip_full_step_exec_all :
  forall ins rest ip s,
    x64_block_wf ins ->
    x64_cursor_exec (List.length (x64_block ins))
      (x64_block_bytes ins ++ rest) ip (f_exec s) =
    Some (ip + List.length (x64_block_bytes ins),
          x64_ip_block_exec_full ins s (x64_block_exec ins (f_exec s))) /\
    x64_ip_block_exec_full ins s (x64_block_exec ins (f_exec s)) =
    f_exec (x64_full_step_all ins s).
Proof.
  intros ins rest ip s Hwf.
  split.
  - apply x64_ip_block_exec. exact Hwf.
  - apply x64_full_step_f_exec_eq_ip_exec_all.
Qed.

Theorem fixture_x64_ip_full_step_exec_all :
  forall ins rest ip s,
    In ins fixture_prog_full ->
    x64_cursor_exec (List.length (x64_block ins))
      (x64_block_bytes ins ++ rest) ip (f_exec s) =
    Some (ip + List.length (x64_block_bytes ins),
          x64_ip_block_exec_full ins s (x64_block_exec ins (f_exec s))) /\
    x64_ip_block_exec_full ins s (x64_block_exec ins (f_exec s)) =
    f_exec (x64_full_step_all ins s).
Proof.
  intros ins rest ip s Hin.
  assert (Hwf : x64_block_wf ins).
  { pose proof fixture_x64_prog_blocks_wf as H.
    rewrite Forall_forall in H.
    exact (H ins Hin). }
  apply x64_ip_full_step_exec_all. exact Hwf.
Qed.

Print Assumptions x64_full_step_f_exec_eq_ip_exec_all.
Print Assumptions x64_ip_full_step_exec_all.
Print Assumptions fixture_x64_ip_full_step_exec_all.
