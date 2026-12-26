(** * End-to-end test of the relocated program encoder

    The concrete countdown guest program is converted to bytes by
    [x64_reloc_program_bytes], which computes the backward byte-offset
    target for the conditional jump.  Both the guest driver and the pure
    byte-linear hardware machine run that encoding and agree on halt,
    PC/IP and visible registers/flags. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86RelocProgram.

Open Scope nat_scope.

Definition hw_reloc_guest_prog : list InstrP :=
  [pMOVI 1 3;
   pMOVI 2 1;
   pSUB 1 1 2;
   pCMP 1 0;
   pJMP pNE 2;
   pHALT].

Definition hw_reloc_bytes : list N :=
  x64_reloc_program_bytes hw_reloc_guest_prog.

Definition hw_reloc_init_full : X64FullState :=
  {| f_exec := hw_exec x64_hw_init;
     f_pc := 0;
     f_halted := false;
     f_out := EmptyString |}.

Definition hw_reloc_driver_final : X64FullState :=
  x64_driver_run 12 hw_reloc_guest_prog hw_reloc_init_full.

Definition hw_reloc_hw_final : X64HwState :=
  x64_hw_run 27 hw_reloc_bytes x64_hw_init.

Theorem hw_reloc_agreement :
  f_halted hw_reloc_driver_final = hw_halted hw_reloc_hw_final /\
  f_pc hw_reloc_driver_final = 5 /\
  hw_ip hw_reloc_hw_final = 72 /\
  z_eax (f_exec hw_reloc_driver_final) =
    z_eax (hw_exec hw_reloc_hw_final) /\
  z_ecx (f_exec hw_reloc_driver_final) =
    z_ecx (hw_exec hw_reloc_hw_final) /\
  z_zf (f_exec hw_reloc_driver_final) =
    z_zf (hw_exec hw_reloc_hw_final) /\
  f_halted hw_reloc_driver_final = true.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Print Assumptions hw_reloc_agreement.
