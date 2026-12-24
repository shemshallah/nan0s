(** * Pure byte-linear output blocks for the hardware machine

    The standard block encoding represents [PUTC] by a single register
    load into [eax].  This module builds an output-aware wrapper around
    the byte-linear hardware machine: in the relocated/probed encoding a
    [PUTC] block is preceded by an [xi_nop] marker, which puts the wrapper
    in pending-output state; the following [xi_mov_eax_m] load emits its
    low byte and clears the pending flag.

    A concrete guest program storing and printing two ASCII bytes is
    executed by both the guest-list driver and the pure byte hardware
    loop, and the two final states agree on halt, PC/IP, output string
    and visible registers/flags. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86ByteControl.

Open Scope nat_scope.

Record X64HwOutState := {
  hwo_hw : X64HwState;
  hwo_out : string;
  hwo_pending : bool
}.

Definition x64_hwo_init : X64HwOutState :=
  {| hwo_hw := x64_hw_init;
     hwo_out := EmptyString;
     hwo_pending := false |}.

Definition x64_instr_is_nop (i : X64Instr) : bool :=
  match i with
  | xi_nop => true
  | _ => false
  end.

Definition x64_instr_is_mov_eax_m (i : X64Instr) : bool :=
  match i with
  | xi_mov_eax_m _ => true
  | _ => false
  end.

Definition x64_hwo_step (bytes : list N) (st : X64HwOutState)
    : X64HwOutState :=
  if hw_halted (hwo_hw st) then st
  else
    match x64_decode (skipn (hw_ip (hwo_hw st)) bytes) with
    | Some (i, _) =>
        let hw' := x64_hw_step_instr i (hw_ip (hwo_hw st)) (hwo_hw st) in
        if andb (hwo_pending st) (x64_instr_is_mov_eax_m i) then
          {| hwo_hw := hw';
             hwo_out := append (hwo_out st)
               (String (Ascii.ascii_of_nat
                  (N.to_nat (N.land (z_eax (hw_exec hw')) 255%N)))
                  EmptyString);
             hwo_pending := false |}
        else if x64_instr_is_nop i then
          {| hwo_hw := hw';
             hwo_out := hwo_out st;
             hwo_pending := true |}
        else
          {| hwo_hw := hw';
             hwo_out := hwo_out st;
             hwo_pending := false |}
    | None => st
    end.

Fixpoint x64_hwo_run
    (fuel : nat) (bytes : list N) (st : X64HwOutState) : X64HwOutState :=
  match fuel with
  | O => st
  | S f =>
      if hw_halted (hwo_hw st) then st
      else x64_hwo_run f bytes (x64_hwo_step bytes st)
  end.

(** ** Concrete two-character output program *)

Definition hw_putc_prog : list InstrP :=
  [pMOVI 1 65; pPUTC 1; pMOVI 1 66; pPUTC 1; pHALT].

Definition hw_putc_hw_prog : list X64Instr :=
  [xi_mov_mi (x64_slot 1) 65%N;
   xi_nop;
   xi_mov_eax_m (x64_slot 1);
   xi_mov_mi (x64_slot 1) 66%N;
   xi_nop;
   xi_mov_eax_m (x64_slot 1);
   xi_halt].

Definition hw_putc_bytes : list N :=
  x64_encode_program hw_putc_hw_prog.

Definition hw_putc_init_full : X64FullState :=
  {| f_exec := hw_exec x64_hw_init;
     f_pc := 0;
     f_halted := false;
     f_out := EmptyString |}.

Definition hw_putc_driver_final : X64FullState :=
  x64_driver_run 5 hw_putc_prog hw_putc_init_full.

Definition hw_putc_hw_final : X64HwOutState :=
  x64_hwo_run 7 hw_putc_bytes x64_hwo_init.

Definition hw_putc_expected_out : string :=
  String (Ascii.ascii_of_nat 65)
    (String (Ascii.ascii_of_nat 66) EmptyString).

Lemma hw_putc_driver_spec :
  f_halted hw_putc_driver_final = true /\
  f_pc hw_putc_driver_final = 5 /\
  f_out hw_putc_driver_final = hw_putc_expected_out /\
  z_eax (f_exec hw_putc_driver_final) = 66%N.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Lemma hw_putc_hw_spec :
  hw_halted (hwo_hw hw_putc_hw_final) = true /\
  hw_ip (hwo_hw hw_putc_hw_final) = 38 /\
  hwo_out hw_putc_hw_final = hw_putc_expected_out /\
  hwo_pending hw_putc_hw_final = false /\
  z_eax (hw_exec (hwo_hw hw_putc_hw_final)) = 66%N.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Theorem hw_putc_agreement :
  f_halted hw_putc_driver_final =
    hw_halted (hwo_hw hw_putc_hw_final) /\
  f_pc hw_putc_driver_final = 5 /\
  hw_ip (hwo_hw hw_putc_hw_final) = 38 /\
  f_out hw_putc_driver_final = hwo_out hw_putc_hw_final /\
  z_eax (f_exec hw_putc_driver_final) =
    z_eax (hw_exec (hwo_hw hw_putc_hw_final)).
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Print Assumptions hw_putc_driver_spec.
Print Assumptions hw_putc_hw_spec.
Print Assumptions hw_putc_agreement.
