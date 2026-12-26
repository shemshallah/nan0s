(** * Output-device and byte-level output capstone for the fixture

    Records that the concrete fixture output is identically [pass_string]
    across all executed layers: literal final state, dynamic byte-IP
    x86-64 state, relocated hardware run, output device, and x86 trace. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralMemory
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX86Output
  MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86IpConcrete
  MinskyNaN16LiteralX86OutputDevice
  MinskyNaN16LiteralX86OutputDeviceFixture
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixtureRun
  MinskyNaN16LiteralX86FullRun MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralRun
  MinskyNaN16Action.

Open Scope nat_scope.

Opaque lp_run literal_final lp_runN x64_driver_run x64_full_state_of_lp.

Theorem fixture_output_layers_agree :
  f_out (ips_full fixture_x64_ip_final) = pass_string /\
  f_out (hwr_full fixture_hwr_final) = pass_string /\
  hwr_out fixture_hwr_final = pass_string /\
  dev_out fixture_out_dev_final = pass_string /\
  lp_out_chars pass_string =
    x86_run_trace 21025 (x86_state_of_lp lp_reset) /\
  x64_byte_run_trace 21025 fixture_prog_full
    (map x64_block_bytes fixture_prog_full)
    (x64_full_state_of_lp 256 lp_reset) /\
  fixture_x64 = List.concat (map x64_block_bytes fixture_prog_full).
Proof.
  pose proof fixture_output_device_final as Hdev.
  destruct Hdev as [HdevOut HdevTrace].
  rewrite HdevOut in HdevTrace.
  pose proof fixture_hwr_run_final as Hhwr.
  destruct Hhwr as (_ & HhwrFull & _ & _ & HhwrOut & _ & _).
  pose proof fixture_x64_ip_dynamic_run_final_state as Hdyn.
  destruct Hdyn as (_ & _ & _ & HdynOut & _ & _ & _ & _ & _).
  pose proof fixture_x64_driver_run_with_byte_fetch as Hfetch.
  split; [exact HdynOut|].
  split.
  { rewrite HhwrFull. rewrite <- fixture_x64_ip_final_eq_driver.
    exact HdynOut. }
  split; [exact HhwrOut|].
  split; [exact HdevOut|].
  split; [exact HdevTrace|].
  split; [exact (proj2 Hfetch)|].
  exact fixture_x64_prog_flat_bytes.
Qed.

Print Assumptions fixture_output_layers_agree.
