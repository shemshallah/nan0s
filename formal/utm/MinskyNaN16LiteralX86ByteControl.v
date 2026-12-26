(** * A pure byte-linear instruction-pointer control machine

    [X64HwState] adds an x86 byte instruction pointer, a return-address
    stack and a halted flag to [X64ExecState].  [x64_hw_step] fetches the
    next instruction directly from the flat byte stream at the current
    IP, decodes it, executes it, and advances or redirects the IP.
    Branch and call targets are immediates interpreted as byte offsets
    in the instruction stream, and [xi_call]/[xi_ret] use the explicit
    return stack.

    Concrete assembled programs check an unconditional byte jump, a
    call/return sequence and conditional-branch taken/fall-through
    behaviour entirely by linear fetch/decode execution. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec.

Open Scope nat_scope.

Definition x64_cc_holds (cc : X64CC) (zf cf : bool) : bool :=
  match cc with
  | cc_o => false
  | cc_no => true
  | cc_b => cf
  | cc_ae => orb zf (negb cf)
  | cc_e => zf
  | cc_ne => negb zf
  | cc_be => orb zf cf
  | cc_a => andb (negb zf) (negb cf)
  end.

Lemma x64_cc_holds_of_preg :
  forall p zf cf,
    p <> pALWAYS ->
    p <> pNEVER ->
    x64_cc_holds (x64_cc_of_preg p) zf cf =
    MinskyNaN16LiteralX86.x86_pred_holds p zf cf.
Proof.
  intros p zf cf H1 H2.
  destruct p; try contradiction;
    cbn [x64_cc_of_preg x64_cc_holds MinskyNaN16LiteralX86.x86_pred_holds];
    reflexivity.
Qed.

Record X64HwState := {
  hw_exec : X64ExecState;
  hw_ip : nat;
  hw_stack : list nat;
  hw_halted : bool
}.

Definition x64_hw_step_instr
    (i : X64Instr) (ip : nat) (st : X64HwState) : X64HwState :=
  let len := List.length (x64_encode i) in
  match i with
  | xi_jmp r =>
      {| hw_exec := hw_exec st;
         hw_ip := N.to_nat r;
         hw_stack := hw_stack st;
         hw_halted := hw_halted st |}
  | xi_jcc cc r =>
      if x64_cc_holds cc (z_zf (hw_exec st)) (z_cf (hw_exec st))
      then
        {| hw_exec := hw_exec st;
           hw_ip := N.to_nat r;
           hw_stack := hw_stack st;
           hw_halted := hw_halted st |}
      else
        {| hw_exec := hw_exec st;
           hw_ip := ip + len;
           hw_stack := hw_stack st;
           hw_halted := hw_halted st |}
  | xi_call r =>
      {| hw_exec := hw_exec st;
         hw_ip := N.to_nat r;
         hw_stack := (ip + len) :: hw_stack st;
         hw_halted := hw_halted st |}
  | xi_ret =>
      match hw_stack st with
      | [] =>
          {| hw_exec := hw_exec st;
             hw_ip := ip;
             hw_stack := [];
             hw_halted := true |}
      | ret :: rest =>
          {| hw_exec := hw_exec st;
             hw_ip := ret;
             hw_stack := rest;
             hw_halted := hw_halted st |}
      end
  | xi_halt =>
      {| hw_exec := hw_exec st;
         hw_ip := ip;
         hw_stack := hw_stack st;
         hw_halted := true |}
  | _ =>
      {| hw_exec := x64_exec_instr i (hw_exec st);
         hw_ip := ip + len;
         hw_stack := hw_stack st;
         hw_halted := hw_halted st |}
  end.

Definition x64_hw_step (bytes : list N) (st : X64HwState) : X64HwState :=
  if hw_halted st then st
  else
    match x64_decode (skipn (hw_ip st) bytes) with
    | Some (i, _) => x64_hw_step_instr i (hw_ip st) st
    | None => st
    end.

Fixpoint x64_hw_run
    (fuel : nat) (bytes : list N) (st : X64HwState) : X64HwState :=
  match fuel with
  | O => st
  | S f =>
      if hw_halted st then st
      else x64_hw_run f bytes (x64_hw_step bytes st)
  end.

Definition x64_hw_init : X64HwState :=
  {| hw_exec := {| z_mem := fun _ : N => 0%N;
                  z_eax := 0%N;
                  z_ecx := 0%N;
                  z_zf := false;
                  z_cf := false |};
     hw_ip := 0;
     hw_stack := [];
     hw_halted := false |}.

(** ** Unconditional byte jump *)

Definition hw_jump_prog : list X64Instr :=
  [xi_mov_eax_imm 5; xi_jmp 14; xi_halt].

Definition hw_jump_bytes : list N := x64_encode_program hw_jump_prog.

Definition hw_jump_final : X64HwState :=
  x64_hw_run 3 hw_jump_bytes x64_hw_init.

Lemma hw_jump_final_spec :
  hw_halted hw_jump_final = true /\
  z_eax (hw_exec hw_jump_final) = 5%N /\
  hw_ip hw_jump_final = 14.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

(** ** Call and return through the byte-return stack *)

Definition hw_call_prog : list X64Instr :=
  [xi_mov_eax_imm 7; xi_call 15; xi_halt;
   xi_mov_ecx_imm 3; xi_ret].

Definition hw_call_bytes : list N := x64_encode_program hw_call_prog.

Definition hw_call_final : X64HwState :=
  x64_hw_run 5 hw_call_bytes x64_hw_init.

Lemma hw_call_final_spec :
  hw_halted hw_call_final = true /\
  z_eax (hw_exec hw_call_final) = 7%N /\
  z_ecx (hw_exec hw_call_final) = 3%N /\
  hw_stack hw_call_final = [] /\
  hw_ip hw_call_final = 14.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

(** ** Conditional branch taken and fall-through *)

Definition hw_jcc_prog (cc : X64CC) : list X64Instr :=
  [xi_mov_eax_imm 5; xi_mov_ecx_imm 3; xi_cmp_eax_ecx;
   xi_jcc cc 28; xi_mov_eax_imm 0; xi_halt].

Definition hw_jcc_ne_bytes : list N :=
  x64_encode_program (hw_jcc_prog cc_ne).

Definition hw_jcc_ne_final : X64HwState :=
  x64_hw_run 5 hw_jcc_ne_bytes x64_hw_init.

Lemma hw_jcc_taken_spec :
  hw_halted hw_jcc_ne_final = true /\
  z_eax (hw_exec hw_jcc_ne_final) = 5%N /\
  z_ecx (hw_exec hw_jcc_ne_final) = 3%N /\
  hw_ip hw_jcc_ne_final = 28.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Definition hw_jcc_eq_bytes : list N :=
  x64_encode_program (hw_jcc_prog cc_e).

Definition hw_jcc_eq_final : X64HwState :=
  x64_hw_run 6 hw_jcc_eq_bytes x64_hw_init.

Lemma hw_jcc_fallthrough_spec :
  hw_halted hw_jcc_eq_final = true /\
  z_eax (hw_exec hw_jcc_eq_final) = 0%N /\
  z_ecx (hw_exec hw_jcc_eq_final) = 3%N /\
  hw_ip hw_jcc_eq_final = 28.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

(** ** A byte-linear countdown loop *)

Definition hw_loop_prog : list X64Instr :=
  [xi_mov_eax_imm 3;
   xi_mov_ecx_imm 1;
   xi_sub_eax_ecx;
   xi_jcc cc_ne 10;
   xi_halt].

Definition hw_loop_bytes : list N := x64_encode_program hw_loop_prog.

Definition hw_loop_final : X64HwState :=
  x64_hw_run 9 hw_loop_bytes x64_hw_init.

Lemma hw_loop_final_spec :
  hw_halted hw_loop_final = true /\
  z_eax (hw_exec hw_loop_final) = 0%N /\
  z_ecx (hw_exec hw_loop_final) = 1%N /\
  z_zf (hw_exec hw_loop_final) = true /\
  hw_ip hw_loop_final = 23.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

(** ** Immediate store/load through the hardware memory view *)

Definition hw_mem_prog : list X64Instr :=
  [xi_mov_mi (x64_slot 1) 7;
   xi_mov_eax_m (x64_slot 1);
   xi_halt].

Definition hw_mem_bytes : list N := x64_encode_program hw_mem_prog.

Definition hw_mem_final : X64HwState :=
  x64_hw_run 3 hw_mem_bytes x64_hw_init.

Lemma hw_mem_final_spec :
  hw_halted hw_mem_final = true /\
  z_eax (hw_exec hw_mem_final) = 7%N /\
  hw_ip hw_mem_final = 18.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Print Assumptions x64_cc_holds_of_preg.
Print Assumptions hw_jump_final_spec.
Print Assumptions hw_call_final_spec.
Print Assumptions hw_jcc_taken_spec.
Print Assumptions hw_jcc_fallthrough_spec.
Print Assumptions hw_loop_final_spec.
Print Assumptions hw_mem_final_spec.
