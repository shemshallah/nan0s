(** * Full fixture run through the independent reference ISA

    Discharges the reference-driver contract for the complete 21,025-step
    fixture by computation, and derives the final reference architectural
    state relation, RIP, halted flag and hardware output. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86StackMemory
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaHwrDemo MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpLoop MinskyNaN16LiteralX86IpStep
  MinskyNaN16LiteralX86IpAll MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocProgram MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture MinskyNaN16LiteralX86RelocFixtureRun
  MinskyNaN16LiteralX86FullRun MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64ArchitectureCapstone MinskyNaN16LiteralRun
  MinskyNaN16Action.

Open Scope nat_scope.

Lemma fixture_ref_hwr_ok_bool :
  x64_ref_hwr_ok_bool 21025 fixture_prog_full fixture_hwr_bytes
    fixture_hwr_init fixture_hwr_init_ref = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_ref_hwr_ok :
  x64_ref_hwr_ok 21025 fixture_prog_full fixture_hwr_bytes
    fixture_hwr_init fixture_hwr_init_ref.
Proof.
  apply x64_ref_hwr_ok_bool_sound. exact fixture_ref_hwr_ok_bool.
Qed.

Theorem fixture_hwr_ref_run_rel :
  X64RefRel (hwr_hw fixture_hwr_final)
    (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref).
Proof.
  unfold fixture_hwr_final.
  apply (x64_hwr_run_ref_rel 21025 fixture_prog_full fixture_hwr_bytes
    fixture_hwr_init fixture_hwr_init_ref eq_refl
    fixture_x64_prog_blocks_wf).
  - exact (proj1 fixture_hwr_init_ref_rel).
  - exact fixture_ref_hwr_ok.
Qed.

Theorem fixture_ref_hwr_final_properties :
  X64RefRel (hwr_hw fixture_hwr_final)
    (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) /\
  ri_rip (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) =
    x64_block_offset fixture_prog_full 28 /\
  ri_halted (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) = true /\
  hw_halted (hwr_hw fixture_hwr_final) = true /\
  hw_ip (hwr_hw fixture_hwr_final) =
    x64_block_offset fixture_prog_full 28 /\
  hwr_out fixture_hwr_final = pass_string.
Proof.
  pose proof fixture_hwr_ref_run_rel as Href.
  destruct Href as [Hrip Hhalt _ _ _ _ _ _ _].
  pose proof fixture_dynamic_hwr_agreement as Hag.
  destruct Hag as (_ & _ & _ & HhwIp & _ & HhwHalt & _ & _ & Hout & _).
  split; [exact fixture_hwr_ref_run_rel|].
  split.
  { rewrite Hrip. exact HhwIp. }
  split.
  { rewrite Hhalt. exact HhwHalt. }
  split; [exact HhwHalt|].
  split; [exact HhwIp|exact Hout].
Qed.

Print Assumptions fixture_ref_hwr_ok_bool.
Print Assumptions fixture_ref_hwr_ok.
Print Assumptions fixture_hwr_ref_run_rel.
Print Assumptions fixture_ref_hwr_final_properties.
