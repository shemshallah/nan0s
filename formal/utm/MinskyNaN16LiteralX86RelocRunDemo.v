(** * Concrete agreement of the coupled relocated hardware driver

    A small guest program exercises CALL/RET, a countdown loop, the
    fall-through direction of RETP, PUTC output and HALT.  Its relocated
    byte stream is executed by the coupled hardware driver with the
    explicit side-condition boolean checker verified, and the final
    driver and hardware states agree on halt, PC/IP, output string and
    registers. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralImage MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocProgram MinskyNaN16LiteralX86RelocStep
  MinskyNaN16LiteralX86RelocRun.

Open Scope nat_scope.
Open Scope list_scope.

Definition hwr_demo_prog : list InstrP :=
  [pMOVI 13 1;
   pMOVI 1 2;
   pCALL 5;
   pHALT;
   pHALT;
   pMOVI 2 65;
   pPUTC 2;
   pCMP 2 0;
   pRETP pEQ;
   pSUB 1 1 13;
   pCMP 1 0;
   pJMP pNE 5;
   pRET].

Definition hwr_demo_bytes : list N :=
  x64_reloc_program_bytes hwr_demo_prog.

Definition hwr_demo_init_full : X64FullState :=
  {| f_exec := hw_exec x64_hw_init;
     f_pc := 0;
     f_halted := false;
     f_out := EmptyString |}.

Definition hwr_demo_init : X64HwRunState :=
  {| hwr_full := hwr_demo_init_full;
     hwr_hw := x64_hw_init;
     hwr_out := EmptyString |}.

Definition hwr_demo_final : X64HwRunState :=
  x64_hwr_run 25 hwr_demo_prog hwr_demo_bytes hwr_demo_init.

Definition hwr_demo_driver_final : X64FullState :=
  x64_driver_run 25 hwr_demo_prog hwr_demo_init_full.

Definition hwr_demo_expected_out : string :=
  String (Ascii.ascii_of_nat 65)
    (String (Ascii.ascii_of_nat 65) EmptyString).

Lemma hwr_demo_prog_wf : Forall x64_block_wf hwr_demo_prog.
Proof.
  assert (H : forallb x64_block_wf_bool hwr_demo_prog = true)
    by (vm_compute; reflexivity).
  rewrite Forall_forall. intros ins Hin.
  apply x64_block_wf_bool_sound.
  exact (forallb_forall_in InstrP x64_block_wf_bool hwr_demo_prog
    H ins Hin).
Qed.

Lemma hwr_demo_init_rel :
  x64_hwr_rel hwr_demo_prog hwr_demo_init.
Proof.
  unfold x64_hwr_rel. cbn [hwr_full hwr_hw hwr_out
    hwr_demo_init hwr_demo_init_full hw_ip hw_exec hw_halted].
  repeat split; reflexivity.
Qed.

Lemma hwr_demo_ok_bool :
  x64_hwr_ok_bool 25 hwr_demo_prog hwr_demo_bytes hwr_demo_init = true.
Proof. vm_compute. reflexivity. Qed.

Lemma hwr_demo_driver_spec :
  f_halted (x64_driver_run 25 hwr_demo_prog hwr_demo_init_full) = true /\
  f_pc (x64_driver_run 25 hwr_demo_prog hwr_demo_init_full) = 3 /\
  f_out (x64_driver_run 25 hwr_demo_prog hwr_demo_init_full) =
    hwr_demo_expected_out.
Proof.
  vm_compute. repeat split; reflexivity.
Qed.

Theorem hwr_demo_agreement :
  x64_hwr_rel hwr_demo_prog
    (x64_hwr_run 25 hwr_demo_prog hwr_demo_bytes hwr_demo_init) /\
  hwr_full (x64_hwr_run 25 hwr_demo_prog hwr_demo_bytes hwr_demo_init) =
    x64_driver_run 25 hwr_demo_prog hwr_demo_init_full /\
  f_halted (hwr_full
    (x64_hwr_run 25 hwr_demo_prog hwr_demo_bytes hwr_demo_init)) = true /\
  f_pc (hwr_full
    (x64_hwr_run 25 hwr_demo_prog hwr_demo_bytes hwr_demo_init)) = 3 /\
  hwr_out (x64_hwr_run 25 hwr_demo_prog hwr_demo_bytes hwr_demo_init) =
    hwr_demo_expected_out /\
  hw_halted (hwr_hw
    (x64_hwr_run 25 hwr_demo_prog hwr_demo_bytes hwr_demo_init)) = true /\
  hw_ip (hwr_hw
    (x64_hwr_run 25 hwr_demo_prog hwr_demo_bytes hwr_demo_init)) =
    x64_block_offset hwr_demo_prog 3.
Proof.
  pose proof (x64_hwr_run_agreement_bool 25 hwr_demo_prog
    hwr_demo_bytes hwr_demo_init eq_refl hwr_demo_prog_wf
    hwr_demo_init_rel hwr_demo_ok_bool) as Hag.
  destruct Hag as [HrelF HfullF].
  pose proof HrelF as HrelFKeep.
  destruct HrelF as [HipF [HexecF [HhaltF HoutF]]].
  pose proof hwr_demo_driver_spec as Hspec.
  destruct Hspec as [Hdh [Hdpc Hdout]].
  assert (HdpcH : f_pc (x64_driver_run 25 hwr_demo_prog
      (hwr_full hwr_demo_init)) = 3) by exact Hdpc.
  split.
  { exact HrelFKeep. }
  split.
  { exact HfullF. }
  split.
  { rewrite HfullF. exact Hdh. }
  split.
  { rewrite HfullF. exact Hdpc. }
  split.
  { rewrite HoutF, HfullF. exact Hdout. }
  split.
  { rewrite HhaltF, HfullF. exact Hdh. }
  { rewrite HipF, HfullF, HdpcH. reflexivity. }
Qed.

Print Assumptions hwr_demo_prog_wf.
Print Assumptions hwr_demo_init_rel.
Print Assumptions hwr_demo_driver_spec.
Print Assumptions hwr_demo_agreement.
