(** * Dynamic byte-IP loop versus independent reference ISA

    Composes the generic LP-initialized reference-driver agreement with
    the dynamic byte-IP x86-64 execution theorem
    [x64_ip_dynamic_run_eq_driver].  The resulting theorem relates the
    actual dynamic byte-IP run to the independent architectural
    reference run: the dynamic full state equals the coupled hardware
    full state and the driver state, the reference state remains
    [X64RefRel]-related to hardware, and reference RIP/halting and the
    dynamic output agree. *)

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
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl MinskyNaN16LiteralX86RefIsaHwrLp
  MinskyNaN16LiteralX86RefIsaCapstone
  MinskyNaN16LiteralX86RefIsaInitial
  MinskyNaN16LiteralX86RefIsaEmbedded
  MinskyNaN16LiteralX86RefIsaFixture
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpLoop MinskyNaN16LiteralX86IpStep
  MinskyNaN16LiteralX86IpAll MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86IpConcrete
  MinskyNaN16LiteralX86RelocProgram MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture MinskyNaN16LiteralX86RelocFixtureRun
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64ArchitectureCapstone
  MinskyNaN16LiteralX64OutputCapstone MinskyNaN16LiteralRunSafeN.

Open Scope nat_scope.

Definition x64_dynamic_run_of_lp
    (prog : list InstrP) (tn fuel : nat) (L : LPState) : X64IpState :=
  x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
    (x64_ip_state_of_full prog (x64_full_state_of_lp tn L)).

Theorem x64_ref_hwr_dynamic_agreement :
  forall prog tn fuel L,
    Forall x64_block_wf prog ->
    LPReadyN tn L ->
    lp_halted L = false ->
    lp_out L = EmptyString ->
    lp_k L < 4 ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    x64_hwr_lp_ok_check tn prog fuel L [] = true ->
    x64_ref_lp_shadow_check tn prog fuel L [] true true = true ->
    X64RefRel
      (hwr_hw (x64_hwr_run fuel prog
        (x64_reloc_program_bytes prog)
        (x64_hwr_init_of_lp prog tn L)))
      (x64_ref_hwr_run fuel prog
        (x64_reloc_program_bytes prog)
        (x64_hwr_init_of_lp prog tn L)
        (x64_ref_init_of_lp prog tn L)) /\
    ips_full (x64_dynamic_run_of_lp prog tn fuel L) =
      hwr_full (x64_hwr_run fuel prog
        (x64_reloc_program_bytes prog)
        (x64_hwr_init_of_lp prog tn L)) /\
    ips_full (x64_dynamic_run_of_lp prog tn fuel L) =
      x64_driver_run fuel prog (x64_full_state_of_lp tn L) /\
    ri_rip
      (x64_ref_hwr_run fuel prog
        (x64_reloc_program_bytes prog)
        (x64_hwr_init_of_lp prog tn L)
        (x64_ref_init_of_lp prog tn L)) =
      x64_block_offset prog
        (f_pc (ips_full (x64_dynamic_run_of_lp prog tn fuel L))) /\
    ri_halted
      (x64_ref_hwr_run fuel prog
        (x64_reloc_program_bytes prog)
        (x64_hwr_init_of_lp prog tn L)
        (x64_ref_init_of_lp prog tn L)) =
      f_halted (ips_full (x64_dynamic_run_of_lp prog tn fuel L)) /\
    f_out (ips_full (x64_dynamic_run_of_lp prog tn fuel L)) =
      lp_out (lp_runN tn fuel L).
Proof.
  intros prog tn fuel L Hwf Hready Hhalt Hout Hk
    Hsafe Hextra Hcheck Hshadow.
  pose proof Hready as HreadyKeep.
  destruct Hready as [Hwfmem Hwords Hlen Hregs].
  destruct (x64_ref_hwr_run_lp_init_agreement prog tn fuel L
    Hwf HreadyKeep Hhalt Hout Hk Hsafe Hextra Hcheck Hshadow)
    as [Hrel [Hfull [Hrip [Hrhalt _HoutAg]]]].
  pose proof
    (x64_ip_dynamic_run_eq_driver fuel prog (x64_program_bytes prog)
      (x64_full_state_of_lp tn L) eq_refl Hwf) as Hdyn.
  assert (Hdyn' :
    ips_full (x64_dynamic_run_of_lp prog tn fuel L) =
    x64_driver_run fuel prog (x64_full_state_of_lp tn L)).
  { exact Hdyn. }
  assert (HrepL : Z64FullRep tn L (x64_full_state_of_lp tn L)).
  { apply Z64FullRep_state_of_lp; assumption. }
  pose proof
    (x64_driver_run_refines tn fuel L (x64_full_state_of_lp tn L)
      prog HrepL HreadyKeep Hsafe Hextra) as Hdriver.
  destruct Hdriver as [Hmem Hpc HhaltD HoutD].
  split; [exact Hrel|].
  split.
  { rewrite Hdyn'. symmetry. exact Hfull. }
  split; [exact Hdyn'|].
  split.
  { rewrite Hdyn'. exact Hrip. }
  split.
  { rewrite Hdyn'. exact Hrhalt. }
  rewrite Hdyn'. exact HoutD.
Qed.

Theorem fixture_dynamic_reference_agreement :
  X64RefRel (hwr_hw fixture_hwr_final)
    (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) /\
  ips_full fixture_x64_ip_final = hwr_full fixture_hwr_final /\
  ips_full fixture_x64_ip_final =
    x64_driver_run 21025 fixture_prog_full
      (x64_full_state_of_lp 256 lp_reset) /\
  ri_rip (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) =
    x64_block_offset fixture_prog_full
      (f_pc (ips_full fixture_x64_ip_final)) /\
  ri_halted (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) =
    f_halted (ips_full fixture_x64_ip_final) /\
  f_out (ips_full fixture_x64_ip_final) = pass_string.
Proof.
  destruct fixture_ref_hwr_final_properties as
    (Hrel & Hrip & HrefHalt & _HhwHalt & _HhwIp & _Hout).
  destruct fixture_dynamic_hwr_agreement as
    (HfullEq & _HrelHwr & _HdynIp & _HhwIp2 & HdynHalt & _HhwHalt2 &
     HdynPc & HdynOut & _HhwrOut & _HrepDyn).
  destruct fixture_hwr_run_final as
    (_ & HfullDriver & _ & _ & _ & _ & _).
  split; [exact Hrel|].
  split; [exact HfullEq|].
  split.
  { transitivity (hwr_full fixture_hwr_final).
    - exact HfullEq.
    - exact HfullDriver. }
  split.
  { rewrite HdynPc. exact Hrip. }
  split.
  { rewrite HrefHalt, HdynHalt. reflexivity. }
  exact HdynOut.
Qed.

Print Assumptions x64_ref_hwr_dynamic_agreement.
Print Assumptions fixture_dynamic_reference_agreement.
