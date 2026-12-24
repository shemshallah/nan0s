(** * Relocated guest CALL/RET agreement with the hardware stack

    A concrete guest call/return program is assembled with the call
    target encoded as a byte offset.  The guest driver writes the return
    guest PC into register slot 15 and returns through it, while the
    pure byte-linear hardware machine pushes the byte return IP on its
    stack and returns through [xi_ret].  Both runs halt at the same
    visible state with the subroutine's register write committed. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86ByteControl.

Open Scope nat_scope.

Definition hw_call_guest_prog : list InstrP :=
  [pMOVI 1 5;
   pCALL 4;
   pHALT;
   pHALT;
   pMOVI 2 7;
   pRET].

Definition hw_call_hw_prog : list X64Instr :=
  [xi_mov_mi (x64_slot 1) 5%N;
   xi_call 18%N;
   xi_halt;
   xi_halt;
   xi_mov_mi (x64_slot 2) 7%N;
   xi_ret].

Definition hw_call_bytes : list N :=
  x64_encode_program hw_call_hw_prog.

Definition hw_call_init_full : X64FullState :=
  {| f_exec := hw_exec x64_hw_init;
     f_pc := 0;
     f_halted := false;
     f_out := EmptyString |}.

Definition hw_call_driver_final : X64FullState :=
  x64_driver_run 5 hw_call_guest_prog hw_call_init_full.

Definition hw_call_hw_final : X64HwState :=
  x64_hw_run 5 hw_call_bytes x64_hw_init.

Lemma hw_call_driver_spec :
  f_halted hw_call_driver_final = true /\
  f_pc hw_call_driver_final = 2 /\
  z_mem (f_exec hw_call_driver_final) (x64_slot 2) = 7%N /\
  z_eax (f_exec hw_call_driver_final) = 0%N /\
  z_ecx (f_exec hw_call_driver_final) = 0%N /\ 
  z_zf (f_exec hw_call_driver_final) = false.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Lemma hw_call_hw_spec :
  hw_halted hw_call_hw_final = true /\
  hw_ip hw_call_hw_final = 16 /\
  hw_stack hw_call_hw_final = [] /\
  z_mem (hw_exec hw_call_hw_final) (x64_slot 2) = 7%N /\
  z_eax (hw_exec hw_call_hw_final) = 0%N /\
  z_ecx (hw_exec hw_call_hw_final) = 0%N /\
  z_zf (hw_exec hw_call_hw_final) = false.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Theorem hw_call_agreement :
  f_halted hw_call_driver_final = hw_halted hw_call_hw_final /\
  f_pc hw_call_driver_final = 2 /\
  hw_ip hw_call_hw_final = 16 /\
  hw_stack hw_call_hw_final = [] /\
  z_mem (f_exec hw_call_driver_final) (x64_slot 2) =
    z_mem (hw_exec hw_call_hw_final) (x64_slot 2) /\
  z_eax (f_exec hw_call_driver_final) =
    z_eax (hw_exec hw_call_hw_final) /\
  z_ecx (f_exec hw_call_driver_final) =
    z_ecx (hw_exec hw_call_hw_final) /\
  z_zf (f_exec hw_call_driver_final) =
    z_zf (hw_exec hw_call_hw_final).
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Print Assumptions hw_call_driver_spec.
Print Assumptions hw_call_hw_spec.
Print Assumptions hw_call_agreement.
