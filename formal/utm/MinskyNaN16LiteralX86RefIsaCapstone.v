(** * Generic and fixture-level reference-driver capstones

    Packages the LP-checked synchronized reference contract for an
    arbitrary relocated program/run, and instantiates it at the full
    fixture.  The resulting agreement theorem links the independent
    reference run to the coupled hardware run, the full-state driver,
    the final reference RIP/halting flag, the hardware IP/halting flag
    and the output string. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86StackMemory
  MinskyNaN16LiteralX86OutputDevice
  MinskyNaN16LiteralX86OutputDeviceFixture
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl MinskyNaN16LiteralX86RefIsaHwrLp
  MinskyNaN16LiteralX86RefIsaFixture
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RelocFixtureRun MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64ArchitectureCapstone
  MinskyNaN16LiteralX64OutputCapstone
  MinskyNaN16LiteralArchitectureCapstone MinskyNaN16LiteralRun
  MinskyNaN16Action.

Open Scope nat_scope.

Theorem x64_ref_hwr_run_lp_agreement :
  forall tn fuel prog bytes st r L stack zk ck,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    LPReadyN tn L ->
    Z64FullRep tn L (hwr_full st) ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    ri_limit r = 64 ->
    hw_stack (hwr_hw st) =
      map (x64_block_offset prog) stack ->
    ri_zf_known r = zk ->
    ri_cf_known r = ck ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    x64_hwr_lp_ok_check tn prog fuel L stack = true ->
    x64_ref_lp_shadow_check tn prog fuel L stack zk ck = true ->
    X64RefRel (hwr_hw (x64_hwr_run fuel prog bytes st))
      (x64_ref_hwr_run fuel prog bytes st r) /\
    hwr_full (x64_hwr_run fuel prog bytes st) =
      x64_driver_run fuel prog (hwr_full st) /\
    ri_rip (x64_ref_hwr_run fuel prog bytes st r) =
      x64_block_offset prog
        (f_pc (x64_driver_run fuel prog (hwr_full st))) /\
    ri_halted (x64_ref_hwr_run fuel prog bytes st r) =
      f_halted (x64_driver_run fuel prog (hwr_full st)) /\
    hwr_out (x64_hwr_run fuel prog bytes st) =
      f_out (x64_driver_run fuel prog (hwr_full st)).
Proof.
  intros tn fuel prog bytes st r L stack zk ck
    Hbytes Hwf Hready Hrep Hwrel Hrel Hlimit Hstack Hzk Hck
    Hsafe Hextra Hcheck Hshadow.
  pose proof
    (x64_ref_hwr_ok_of_lp_check tn fuel prog bytes st r L stack zk ck
      Hbytes Hwf Hready Hrep Hwrel Hrel Hlimit Hstack Hzk Hck
      Hsafe Hextra Hcheck Hshadow) as HrefOk.
  pose proof
    (x64_hwr_ok_bool_of_lp_check tn fuel prog bytes st L stack
      Hbytes Hwf Hready Hrep Hwrel Hstack Hsafe Hextra Hcheck)
    as HokBool.
  destruct (x64_hwr_run_agreement_bool fuel prog bytes st
    Hbytes Hwf Hwrel HokBool) as [HwrelF HfullF].
  assert (HrefRel :
    X64RefRel (hwr_hw (x64_hwr_run fuel prog bytes st))
      (x64_ref_hwr_run fuel prog bytes st r)).
  { apply (x64_hwr_run_ref_rel fuel prog bytes st r
      Hbytes Hwf Hrel HrefOk). }
  destruct HwrelF as [Hip [Hexec [Hhalt Hout]]].
  split; [exact HrefRel|].
  split; [exact HfullF|].
  split.
  { rewrite (@rr_ip (hwr_hw (x64_hwr_run fuel prog bytes st))
      (x64_ref_hwr_run fuel prog bytes st r) HrefRel), Hip, HfullF.
    reflexivity. }
  split.
  { rewrite (@rr_halted (hwr_hw (x64_hwr_run fuel prog bytes st))
      (x64_ref_hwr_run fuel prog bytes st r) HrefRel), Hhalt, HfullF.
    reflexivity. }
  rewrite Hout, HfullF. reflexivity.
Qed.

Theorem fixture_ref_hwr_driver_agreement :
  X64RefRel (hwr_hw fixture_hwr_final)
    (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) /\
  hwr_full fixture_hwr_final =
    x64_driver_run 21025 fixture_prog_full
      (x64_full_state_of_lp 256 lp_reset) /\
  ri_rip (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) =
    x64_block_offset fixture_prog_full 28 /\
  ri_halted (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) = true /\
  hwr_out fixture_hwr_final = pass_string /\
  hw_halted (hwr_hw fixture_hwr_final) = true /\
  hw_ip (hwr_hw fixture_hwr_final) =
    x64_block_offset fixture_prog_full 28.
Proof.
  destruct fixture_hwr_run_final as
    (_ & Hfull & _ & _ & _ & _ & _).
  destruct fixture_ref_hwr_final_properties as
    (Hrel & Hrip & HrefHalt & HhwHalt & HhwIp & Hout).
  split; [exact Hrel|].
  split; [exact Hfull|].
  split; [exact Hrip|].
  split; [exact HrefHalt|].
  split; [exact Hout|].
  split; [exact HhwHalt|exact HhwIp].
Qed.

Theorem fixture_reference_capstone :
  X64RefRel (hwr_hw fixture_hwr_final)
    (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) /\
  ri_rip (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) =
    x64_block_offset fixture_prog_full 28 /\
  ri_halted (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) = true /\
  hwr_full fixture_hwr_final =
    x64_driver_run 21025 fixture_prog_full
      (x64_full_state_of_lp 256 lp_reset) /\
  hw_halted (hwr_hw fixture_hwr_final) = true /\
  hw_ip (hwr_hw fixture_hwr_final) =
    x64_block_offset fixture_prog_full 28 /\
  hwr_out fixture_hwr_final = pass_string /\
  f_out (hwr_full fixture_hwr_final) = pass_string /\
  dev_out fixture_out_dev_final = pass_string /\
  Z64FullRep 256 literal_final (hwr_full fixture_hwr_final).
Proof.
  destruct fixture_ref_hwr_driver_agreement as
    (Hrel & Hfull & Hrip & HrefHalt & Hout & HhwHalt & HhwIp).
  destruct fixture_output_layers_agree as
    (_ & HoutFull & _ & Hdev & _ & _ & _).
  destruct fixture_dynamic_hwr_agreement as
    (HfullEq & _ & _ & _ & _ & _ & _ & _ & _ & HrepDyn).
  split; [exact Hrel|].
  split; [exact Hrip|].
  split; [exact HrefHalt|].
  split; [exact Hfull|].
  split; [exact HhwHalt|].
  split; [exact HhwIp|].
  split; [exact Hout|].
  split; [exact HoutFull|].
  split; [exact Hdev|].
  rewrite <- HfullEq. exact HrepDyn.
Qed.

Print Assumptions x64_ref_hwr_run_lp_agreement.
Print Assumptions fixture_ref_hwr_driver_agreement.
Print Assumptions fixture_reference_capstone.
