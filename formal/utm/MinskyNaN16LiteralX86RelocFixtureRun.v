(** * Full N = 256 fixture run of the coupled relocated hardware driver

    The literal reset run [lp_reset] is paired with a pure byte-linear
    hardware state initialised to the same sparse memory image.  The
    LP-level side-condition checker is discharged by computation, hence
    [x64_hwr_ok_bool] holds by
    [x64_hwr_ok_bool_of_lp_check].  The coupled relocated hardware run
    agrees with the 21,025-step guest driver and reaches the same
    halted pc 28 with the PASS output string. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX86RelocLayout MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocStep MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture.

Open Scope nat_scope.
Open Scope list_scope.

Definition fixture_hwr_bytes : list N :=
  x64_reloc_program_bytes fixture_prog_full.

Definition fixture_hwr_init_hw : X64HwState :=
  {| hw_exec := f_exec (x64_full_state_of_lp 256 lp_reset);
     hw_ip := 0;
     hw_stack := [];
     hw_halted := false |}.

Definition fixture_hwr_init : X64HwRunState :=
  {| hwr_full := x64_full_state_of_lp 256 lp_reset;
     hwr_hw := fixture_hwr_init_hw;
     hwr_out := EmptyString |}.

Definition fixture_hwr_final : X64HwRunState :=
  x64_hwr_run 21025 fixture_prog_full fixture_hwr_bytes fixture_hwr_init.

Lemma fixture_hwr_lp_ok_check_true :
  x64_hwr_lp_ok_check 256 fixture_prog_full 21025 lp_reset [] = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_hwr_init_rel :
  x64_hwr_rel fixture_prog_full fixture_hwr_init.
Proof.
  unfold x64_hwr_rel.
  cbn [hwr_full hwr_hw hwr_out fixture_hwr_init fixture_hwr_init_hw
       x64_full_state_of_lp hw_ip hw_exec hw_halted hw_stack
       lp_reset lp_pc lp_halted lp_out].
  repeat split.
Qed.

Lemma fixture_hwr_ok_bool :
  x64_hwr_ok_bool 21025 fixture_prog_full fixture_hwr_bytes
    fixture_hwr_init = true.
Proof.
  eapply x64_hwr_ok_bool_of_lp_check with
    (tn := 256) (L := lp_reset) (stack := []).
  - reflexivity.
  - exact fixture_x64_prog_blocks_wf.
  - exact LPReadyN_lp_reset.
  - apply Z64FullRep_state_of_lp.
    + exact (lpr_len 256 lp_reset LPReadyN_lp_reset).
    + exact (lpr_regs 256 lp_reset LPReadyN_lp_reset).
    + cbn [lp_reset lp_k]. lia.
  - exact fixture_hwr_init_rel.
  - cbn [fixture_hwr_init fixture_hwr_init_hw hw_stack map]. reflexivity.
  - exact fixture_safeN_reset.
  - exact fixture_x64_run_extra.
  - exact fixture_hwr_lp_ok_check_true.
Qed.

Theorem fixture_hwr_run_final :
  x64_hwr_rel fixture_prog_full fixture_hwr_final /\
  hwr_full fixture_hwr_final =
    x64_driver_run 21025 fixture_prog_full
      (x64_full_state_of_lp 256 lp_reset) /\
  f_halted (hwr_full fixture_hwr_final) = true /\
  f_pc (hwr_full fixture_hwr_final) = 28 /\
  hwr_out fixture_hwr_final = pass_string /\
  hw_halted (hwr_hw fixture_hwr_final) = true /\
  hw_ip (hwr_hw fixture_hwr_final) =
    x64_block_offset fixture_prog_full 28.
Proof.
  pose proof (x64_hwr_run_agreement_bool 21025 fixture_prog_full
    fixture_hwr_bytes fixture_hwr_init eq_refl
    fixture_x64_prog_blocks_wf fixture_hwr_init_rel
    fixture_hwr_ok_bool) as Hag.
  destruct Hag as [HrelF HfullF].
  pose proof HrelF as HrelFKeep.
  destruct HrelF as [HipF [HexecF [HhaltF HoutF]]].
  assert (HoutF' : hwr_out fixture_hwr_final =
      f_out (hwr_full fixture_hwr_final)).
  { unfold fixture_hwr_final. exact HoutF. }
  assert (HhaltF' : hw_halted (hwr_hw fixture_hwr_final) =
      f_halted (hwr_full fixture_hwr_final)).
  { unfold fixture_hwr_final. exact HhaltF. }
  assert (HfullF' : hwr_full fixture_hwr_final =
      x64_driver_run 21025 fixture_prog_full
        (x64_full_state_of_lp 256 lp_reset)).
  { unfold fixture_hwr_final, fixture_hwr_init.
    exact HfullF. }
  pose proof fixture_x64_driver_run_final as Hd.
  destruct Hd as [Hdrep [Hdh [Hdpc Hdout]]].
  pose proof Hdpc as Hdpc_keep.
  split.
  { unfold fixture_hwr_final. exact HrelFKeep. }
  split.
  { exact HfullF'. }
  split.
  { rewrite HfullF'. exact Hdh. }
  split.
  { rewrite HfullF'. exact Hdpc. }
  split.
  { rewrite HoutF', HfullF'. exact Hdout. }
  split.
  { rewrite HhaltF', HfullF'. exact Hdh. }
  { unfold fixture_hwr_final.
    rewrite HipF.
    change (x64_block_offset fixture_prog_full
      (f_pc (x64_driver_run 21025 fixture_prog_full
        (x64_full_state_of_lp 256 lp_reset))) =
      x64_block_offset fixture_prog_full 28).
    rewrite Hdpc_keep. reflexivity. }
Qed.

Print Assumptions fixture_hwr_lp_ok_check_true.
Print Assumptions fixture_hwr_init_rel.
Print Assumptions fixture_hwr_ok_bool.
Print Assumptions fixture_hwr_run_final.
