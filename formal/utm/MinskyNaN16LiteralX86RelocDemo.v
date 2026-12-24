(** * Relocated byte program agreement between the guest driver and
      the pure byte-linear hardware machine

    A concrete countdown guest program is assembled at byte offsets
    where the backward conditional branch target is the byte offset
    [22] of the subtraction block.  The guest program-list driver
    executes its twelve literal instructions from a zeroed full state;
    the pure hardware machine [x64_hw_run] fetches and executes the
    encoded bytes linearly from the same initial state, using its byte
    IP for the back-edge.  Both runs halt at the same visible state. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86ByteControl.

Open Scope nat_scope.

Definition hw_guest_prog : list InstrP :=
  [pMOVI 1 3;
   pMOVI 2 1;
   pSUB 1 1 2;
   pCMP 1 0;
   pJMP pNE 2;
   pHALT].

Definition hw_guest_hw_prog : list X64Instr :=
  [xi_mov_mi (x64_slot 1) 3%N;
   xi_mov_mi (x64_slot 2) 1%N;
   xi_mov_eax_m (x64_slot 1);
   xi_mov_ecx_m (x64_slot 2);
   xi_sub_eax_ecx;
   xi_mov_m_eax (x64_slot 1);
   xi_mov_eax_m (x64_slot 1);
   xi_mov_ecx_m (x64_slot 0);
   xi_cmp_eax_ecx;
   xi_jcc cc_ne 22%N;
   xi_halt].

Definition hw_guest_bytes : list N :=
  x64_encode_program hw_guest_hw_prog.

Definition hw_guest_init_full : X64FullState :=
  {| f_exec := hw_exec x64_hw_init;
     f_pc := 0;
     f_halted := false;
     f_out := EmptyString |}.

Definition hw_guest_driver_final : X64FullState :=
  x64_driver_run 12 hw_guest_prog hw_guest_init_full.

Definition hw_guest_hw_final : X64HwState :=
  x64_hw_run 12 hw_guest_bytes x64_hw_init.

Lemma hw_guest_driver_spec :
  f_halted hw_guest_driver_final = true /\
  f_pc hw_guest_driver_final = 5 /\
  z_eax (f_exec hw_guest_driver_final) = 0%N /\
  z_ecx (f_exec hw_guest_driver_final) = 0%N /\
  z_zf (f_exec hw_guest_driver_final) = true.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Lemma hw_guest_hw_spec :
  hw_halted hw_guest_hw_final = true /\
  hw_ip hw_guest_hw_final = 67 /\
  z_eax (hw_exec hw_guest_hw_final) = 0%N /\
  z_ecx (hw_exec hw_guest_hw_final) = 0%N /\
  z_zf (hw_exec hw_guest_hw_final) = true.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Theorem hw_guest_agreement :
  f_halted hw_guest_driver_final = hw_halted hw_guest_hw_final /\
  f_pc hw_guest_driver_final = 5 /\
  hw_ip hw_guest_hw_final = 67 /\
  z_eax (f_exec hw_guest_driver_final) =
    z_eax (hw_exec hw_guest_hw_final) /\
  z_ecx (f_exec hw_guest_driver_final) =
    z_ecx (hw_exec hw_guest_hw_final) /\
  z_zf (f_exec hw_guest_driver_final) =
    z_zf (hw_exec hw_guest_hw_final).
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Print Assumptions hw_guest_driver_spec.
Print Assumptions hw_guest_hw_spec.
Print Assumptions hw_guest_agreement.
