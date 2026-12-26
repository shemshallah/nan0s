(** * Dynamic byte-IP and relocated hardware agreement for x86-64

    Connects the unrelocated dynamic byte-IP loop with the coupled
    relocated hardware driver for the same guest program, and packages
    the full concrete fixture capstone across the dynamic loop, the
    relocated hardware run, and the literal final state. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralPuts MinskyNaN16LiteralMemory
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86IpConcrete
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86HwBlock
  MinskyNaN16LiteralX86RelocLayout MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocStep MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture MinskyNaN16LiteralX86RelocFixtureRun
  MinskyNaN16LiteralX86FullRun MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralRun
  MinskyNaN16Action.

Open Scope nat_scope.

Opaque lp_run literal_final lp_runN x64_driver_run x64_full_state_of_lp.

Theorem x64_dynamic_hwr_agreement :
  forall fuel prog bytes tn L st,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    hwr_full st = x64_full_state_of_lp tn L ->
    x64_hwr_rel prog st ->
    x64_hwr_ok fuel prog bytes st ->
    let dyn := x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
        (x64_ip_state_of_full prog (x64_full_state_of_lp tn L)) in
    let hwr := x64_hwr_run fuel prog bytes st in
    ips_full dyn = hwr_full hwr /\
    x64_hwr_rel prog hwr /\
    ips_ip dyn = hw_ip (hwr_hw hwr) /\
    hw_exec (hwr_hw hwr) = f_exec (ips_full dyn) /\
    hw_halted (hwr_hw hwr) = f_halted (ips_full dyn) /\
    hwr_out hwr = f_out (ips_full dyn).
Proof.
  intros fuel prog bytes tn L st Hbytes Hwf Hinit Hrel Hok.
  set (s0 := x64_full_state_of_lp tn L).
  set (dyn := x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
    (x64_ip_state_of_full prog s0)).
  set (hwr := x64_hwr_run fuel prog bytes st).
  assert (Hdyn : ips_full dyn = x64_driver_run fuel prog s0).
  { unfold dyn, x64_ip_state_of_full.
    apply x64_ip_dynamic_run_eq_driver; [reflexivity | exact Hwf]. }
  assert (Hhwr : hwr_full hwr = x64_driver_run fuel prog s0).
  { unfold hwr. rewrite x64_hwr_run_full_eq_driver.
    rewrite Hinit. reflexivity. }
  assert (Hfull : ips_full dyn = hwr_full hwr).
  { transitivity (x64_driver_run fuel prog s0);
      [exact Hdyn | symmetry; exact Hhwr]. }
  pose proof (x64_hwr_run_rel fuel prog bytes st
    Hbytes Hwf Hrel Hok) as HrelF.
  pose proof HrelF as HrelKeep.
  destruct HrelF as [Hip [Hex [Hhalt Hout]]].
  assert (Hoff : ips_ip dyn =
      x64_block_offset prog (f_pc (ips_full dyn))).
  { unfold dyn. apply x64_ip_dynamic_run_ip_offset.
    unfold x64_ip_state_of_full. reflexivity. }
  assert (HipEq : ips_ip dyn = hw_ip (hwr_hw hwr)).
  { rewrite Hoff, Hfull. symmetry. exact Hip. }
  assert (HexEq : hw_exec (hwr_hw hwr) = f_exec (ips_full dyn)).
  { rewrite Hfull. exact Hex. }
  assert (HhaltEq : hw_halted (hwr_hw hwr) = f_halted (ips_full dyn)).
  { rewrite Hfull. exact Hhalt. }
  assert (HoutEq : hwr_out hwr = f_out (ips_full dyn)).
  { rewrite Hfull. exact Hout. }
  split; [exact Hfull|].
  split; [exact HrelKeep|].
  split; [exact HipEq|].
  split; [exact HexEq|].
  split; [exact HhaltEq|exact HoutEq].
Qed.

Theorem fixture_dynamic_hwr_agreement :
  ips_full fixture_x64_ip_final = hwr_full fixture_hwr_final /\
  x64_hwr_rel fixture_prog_full fixture_hwr_final /\
  ips_ip fixture_x64_ip_final =
    x64_block_offset fixture_prog_full 28 /\
  hw_ip (hwr_hw fixture_hwr_final) =
    x64_block_offset fixture_prog_full 28 /\
  f_halted (ips_full fixture_x64_ip_final) = true /\
  hw_halted (hwr_hw fixture_hwr_final) = true /\
  f_pc (ips_full fixture_x64_ip_final) = 28 /\
  f_out (ips_full fixture_x64_ip_final) = pass_string /\
  hwr_out fixture_hwr_final = pass_string /\
  Z64FullRep 256 literal_final (ips_full fixture_x64_ip_final).
Proof.
  assert (Hok : x64_hwr_ok 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init).
  { apply x64_hwr_ok_bool_sound. exact fixture_hwr_ok_bool. }
  pose proof (x64_dynamic_hwr_agreement 21025 fixture_prog_full
    fixture_hwr_bytes 256 lp_reset fixture_hwr_init
    eq_refl fixture_x64_prog_blocks_wf eq_refl
    fixture_hwr_init_rel Hok) as Hag.
  cbn zeta in Hag.
  destruct Hag as (Hfull & Hrel & Hip & Hex & Hhalt & Hout).
  pose proof fixture_hwr_run_final as Hfin.
  destruct Hfin as (_ & HhwrFull & _ & _ & HhwrOut & _ & HhwrIp).
  pose proof fixture_x64_ip_dynamic_run_final_state as Hdyn.
  destruct Hdyn as (HrepDyn & HdynHalt & HdynPc & HdynOut &
    HdynIp & _ & _ & _ & _).
  split.
  { transitivity (hwr_full fixture_hwr_final); [exact Hfull|].
    symmetry. exact HhwrFull. }
  split; [exact Hrel|].
  split; [exact HdynIp|].
  split.
  { transitivity (x64_block_offset fixture_prog_full
      (f_pc (hwr_full fixture_hwr_final))).
    - exact HhwrIp.
    - rewrite <- Hfull. rewrite HdynPc. reflexivity. }
  split; [exact HdynHalt|].
  split; [rewrite Hhalt; exact HdynHalt|].
  split; [exact HdynPc|].
  split; [exact HdynOut|].
  split.
  { rewrite Hout, HdynOut. reflexivity. }
  exact HrepDyn.
Qed.

Print Assumptions x64_dynamic_hwr_agreement.
Print Assumptions fixture_dynamic_hwr_agreement.
