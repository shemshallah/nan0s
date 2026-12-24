(** * Relocated guest store/load agreement through hardware data memory

    A concrete guest program stores a value to an indexed data cell,
    loads it back through a different pointer register, and halts.  Its
    encoded byte blocks use the standard load/store instruction
    sequences with [x64_dbase] addressing.  The guest driver and the
    pure byte-linear hardware loop agree on the register held in slot 3
    and on the payload data cell at address 200. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX86ByteControl.

Open Scope nat_scope.

Definition hw_mem_guest_prog : list InstrP :=
  [pMOVI 1 42;
   pMOVI 2 200;
   pST 1 2 0;
   pLD 3 2 0;
   pHALT].

Definition hw_mem_hw_prog : list X64Instr :=
  [xi_mov_mi (x64_slot 1) 42%N;
   xi_mov_mi (x64_slot 2) 200%N;
   xi_mov_ecx_m (x64_slot 2);
   xi_add_ecx_imm 0%N;
   xi_mov_eax_m (x64_slot 1);
   xi_mov_idx_eax x64_dbase;
   xi_mov_ecx_m (x64_slot 2);
   xi_add_ecx_imm 0%N;
   xi_mov_eax_idx x64_dbase;
   xi_mov_m_eax (x64_slot 3);
   xi_halt].

Definition hw_mem_bytes : list N :=
  x64_encode_program hw_mem_hw_prog.

Definition hw_mem_init_full : X64FullState :=
  {| f_exec := hw_exec x64_hw_init;
     f_pc := 0;
     f_halted := false;
     f_out := EmptyString |}.

Definition hw_mem_driver_final : X64FullState :=
  x64_driver_run 5 hw_mem_guest_prog hw_mem_init_full.

Definition hw_mem_hw_final : X64HwState :=
  x64_hw_run 11 hw_mem_bytes x64_hw_init.

Definition hw_mem_addr : N := x64_data_addr 200.

Lemma hw_mem_driver_spec :
  f_halted hw_mem_driver_final = true /\
  f_pc hw_mem_driver_final = 4 /\
  z_mem (f_exec hw_mem_driver_final) (x64_slot 3) = 42%N /\
  z_mem (f_exec hw_mem_driver_final) hw_mem_addr = 42%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Lemma hw_mem_hw_spec :
  hw_halted hw_mem_hw_final = true /\
  hw_ip hw_mem_hw_final = 76 /\
  z_mem (hw_exec hw_mem_hw_final) (x64_slot 3) = 42%N /\
  z_mem (hw_exec hw_mem_hw_final) hw_mem_addr = 42%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Theorem hw_mem_agreement :
  f_halted hw_mem_driver_final = hw_halted hw_mem_hw_final /\
  f_pc hw_mem_driver_final = 4 /\
  hw_ip hw_mem_hw_final = 76 /\
  z_mem (f_exec hw_mem_driver_final) (x64_slot 3) =
    z_mem (hw_exec hw_mem_hw_final) (x64_slot 3) /\
  z_mem (f_exec hw_mem_driver_final) hw_mem_addr =
    z_mem (hw_exec hw_mem_hw_final) hw_mem_addr.
Proof. vm_compute. repeat split; reflexivity. Qed.

Print Assumptions hw_mem_driver_spec.
Print Assumptions hw_mem_hw_spec.
Print Assumptions hw_mem_agreement.
