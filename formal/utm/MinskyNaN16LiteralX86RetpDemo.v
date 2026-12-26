(** * Relocated conditional-return byte program agreements

    The guest [pRETP pEQ] block returns when the predicate holds and
    falls through otherwise.  In the relocated byte encoding the block
    is [xi_jcc cc_ne next_offset; xi_ret]: when equality fails the
    conditional jump skips [xi_ret] to the next block; when equality
    holds it falls through to [xi_ret] and pops the hardware return
    address.  Both the fall-through and taken cases are checked against
    the guest driver on concrete assembled programs. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86ByteControl.

Open Scope nat_scope.

Definition hw_retp_hw_tail : list X64Instr :=
  [xi_call 22%N;
   xi_halt;
   xi_halt;
   xi_mov_mi (x64_slot 2) 0%N;
   xi_mov_eax_m (x64_slot 1);
   xi_mov_ecx_m (x64_slot 0);
   xi_cmp_eax_ecx;
   xi_jcc cc_ne 61%N;
   xi_ret;
   xi_mov_mi (x64_slot 2) 1%N;
   xi_ret].

Definition hw_retp_ft_hw_prog : list X64Instr :=
  xi_mov_mi (x64_slot 1) 5%N :: hw_retp_hw_tail.

Definition hw_retp_tk_hw_prog : list X64Instr :=
  xi_mov_mi (x64_slot 1) 0%N :: hw_retp_hw_tail.

Definition hw_retp_ft_bytes : list N :=
  x64_encode_program hw_retp_ft_hw_prog.

Definition hw_retp_tk_bytes : list N :=
  x64_encode_program hw_retp_tk_hw_prog.

Definition hw_retp_ft_guest_prog : list InstrP :=
  [pMOVI 1 5;
   pCALL 4;
   pHALT;
   pHALT;
   pMOVI 2 0;
   pCMP 1 0;
   pRETP pEQ;
   pMOVI 2 1;
   pRET].

Definition hw_retp_tk_guest_prog : list InstrP :=
  [pMOVI 1 0;
   pCALL 4;
   pHALT;
   pHALT;
   pMOVI 2 0;
   pCMP 1 0;
   pRETP pEQ;
   pMOVI 2 1;
   pRET].

Definition hw_retp_init_full : X64FullState :=
  {| f_exec := hw_exec x64_hw_init;
     f_pc := 0;
     f_halted := false;
     f_out := EmptyString |}.

Definition hw_retp_ft_driver_final : X64FullState :=
  x64_driver_run 8 hw_retp_ft_guest_prog hw_retp_init_full.

Definition hw_retp_tk_driver_final : X64FullState :=
  x64_driver_run 6 hw_retp_tk_guest_prog hw_retp_init_full.

Definition hw_retp_ft_hw_final : X64HwState :=
  x64_hw_run 10 hw_retp_ft_bytes x64_hw_init.

Definition hw_retp_tk_hw_final : X64HwState :=
  x64_hw_run 9 hw_retp_tk_bytes x64_hw_init.

Lemma hw_retp_ft_driver_spec :
  f_halted hw_retp_ft_driver_final = true /\
  f_pc hw_retp_ft_driver_final = 2 /\
  z_mem (f_exec hw_retp_ft_driver_final) (x64_slot 2) = 1%N /\
  z_eax (f_exec hw_retp_ft_driver_final) = 5%N /\
  z_ecx (f_exec hw_retp_ft_driver_final) = 0%N /\
  z_zf (f_exec hw_retp_ft_driver_final) = false.
Proof. vm_compute. repeat split; reflexivity. Qed.

Lemma hw_retp_ft_hw_spec :
  hw_halted hw_retp_ft_hw_final = true /\
  hw_ip hw_retp_ft_hw_final = 20 /\
  hw_stack hw_retp_ft_hw_final = [] /\
  z_mem (hw_exec hw_retp_ft_hw_final) (x64_slot 2) = 1%N /\
  z_eax (hw_exec hw_retp_ft_hw_final) = 5%N /\
  z_ecx (hw_exec hw_retp_ft_hw_final) = 0%N /\
  z_zf (hw_exec hw_retp_ft_hw_final) = false.
Proof. vm_compute. repeat split; reflexivity. Qed.

Theorem hw_retp_ft_agreement :
  f_halted hw_retp_ft_driver_final = hw_halted hw_retp_ft_hw_final /\
  f_pc hw_retp_ft_driver_final = 2 /\
  hw_ip hw_retp_ft_hw_final = 20 /\
  hw_stack hw_retp_ft_hw_final = [] /\
  z_mem (f_exec hw_retp_ft_driver_final) (x64_slot 2) =
    z_mem (hw_exec hw_retp_ft_hw_final) (x64_slot 2) /\
  z_eax (f_exec hw_retp_ft_driver_final) =
    z_eax (hw_exec hw_retp_ft_hw_final) /\
  z_ecx (f_exec hw_retp_ft_driver_final) =
    z_ecx (hw_exec hw_retp_ft_hw_final) /\
  z_zf (f_exec hw_retp_ft_driver_final) =
    z_zf (hw_exec hw_retp_ft_hw_final).
Proof. vm_compute. repeat split; reflexivity. Qed.

Lemma hw_retp_tk_driver_spec :
  f_halted hw_retp_tk_driver_final = true /\
  f_pc hw_retp_tk_driver_final = 2 /\
  z_mem (f_exec hw_retp_tk_driver_final) (x64_slot 2) = 0%N /\
  z_eax (f_exec hw_retp_tk_driver_final) = 0%N /\
  z_ecx (f_exec hw_retp_tk_driver_final) = 0%N /\
  z_zf (f_exec hw_retp_tk_driver_final) = true.
Proof. vm_compute. repeat split; reflexivity. Qed.

Lemma hw_retp_tk_hw_spec :
  hw_halted hw_retp_tk_hw_final = true /\
  hw_ip hw_retp_tk_hw_final = 20 /\
  hw_stack hw_retp_tk_hw_final = [] /\
  z_mem (hw_exec hw_retp_tk_hw_final) (x64_slot 2) = 0%N /\
  z_eax (hw_exec hw_retp_tk_hw_final) = 0%N /\
  z_ecx (hw_exec hw_retp_tk_hw_final) = 0%N /\
  z_zf (hw_exec hw_retp_tk_hw_final) = true.
Proof. vm_compute. repeat split; reflexivity. Qed.

Theorem hw_retp_tk_agreement :
  f_halted hw_retp_tk_driver_final = hw_halted hw_retp_tk_hw_final /\
  f_pc hw_retp_tk_driver_final = 2 /\
  hw_ip hw_retp_tk_hw_final = 20 /\
  hw_stack hw_retp_tk_hw_final = [] /\
  z_mem (f_exec hw_retp_tk_driver_final) (x64_slot 2) =
    z_mem (hw_exec hw_retp_tk_hw_final) (x64_slot 2) /\
  z_eax (f_exec hw_retp_tk_driver_final) =
    z_eax (hw_exec hw_retp_tk_hw_final) /\
  z_ecx (f_exec hw_retp_tk_driver_final) =
    z_ecx (hw_exec hw_retp_tk_hw_final) /\
  z_zf (f_exec hw_retp_tk_driver_final) =
    z_zf (hw_exec hw_retp_tk_hw_final).
Proof. vm_compute. repeat split; reflexivity. Qed.

Print Assumptions hw_retp_ft_driver_spec.
Print Assumptions hw_retp_ft_hw_spec.
Print Assumptions hw_retp_ft_agreement.
Print Assumptions hw_retp_tk_driver_spec.
Print Assumptions hw_retp_tk_hw_spec.
Print Assumptions hw_retp_tk_agreement.
