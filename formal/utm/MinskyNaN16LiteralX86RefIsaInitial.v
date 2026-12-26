(** * Generic LP-initialized coupled hardware/reference runs

    Defines the canonical coupled hardware state initialized from an
    arbitrary tight LP state [L], together with the corresponding
    reference architectural initial state.  Proves the initial
    hardware-driver and reference relations and packages the generic
    LP-checked reference-driver agreement theorem at this initial
    state, so arbitrary checked runs (not only the fixture) have a
    synchronized reference-ISA execution certificate. *)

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
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86StackMemory MinskyNaN16LiteralX86RefIsaData
  MinskyNaN16LiteralX86RefIsa MinskyNaN16LiteralX86RefIsaBridge
  MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl MinskyNaN16LiteralX86RefIsaHwrLp
  MinskyNaN16LiteralX86RefIsaCapstone
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocProgram MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX64FullRun MinskyNaN16LiteralRunSafeN.

Open Scope nat_scope.

Definition x64_hwr_init_of_lp
    (prog : list InstrP) (tn : nat) (L : LPState) : X64HwRunState :=
  {| hwr_full := x64_full_state_of_lp tn L;
     hwr_hw :=
       {| hw_exec := f_exec (x64_full_state_of_lp tn L);
          hw_ip := x64_block_offset prog (lp_pc L);
          hw_stack := [];
          hw_halted := false |};
     hwr_out := EmptyString |}.

Definition x64_ref_init_of_lp
    (prog : list InstrP) (tn : nat) (L : LPState) : X64RefState :=
  x64_ref_state_of_hw (hwr_hw (x64_hwr_init_of_lp prog tn L)).

Lemma x64_hwr_init_of_lp_rel :
  forall prog tn L,
    lp_halted L = false ->
    lp_out L = EmptyString ->
    x64_hwr_rel prog (x64_hwr_init_of_lp prog tn L).
Proof.
  intros prog tn L Hhalt Hout.
  unfold x64_hwr_rel, x64_hwr_init_of_lp, x64_full_state_of_lp.
  cbn [hwr_full hwr_hw hwr_out hw_ip hw_exec hw_halted f_pc f_out].
  split; [reflexivity|].
  split; [reflexivity|].
  split.
  - rewrite Hhalt. reflexivity.
  - rewrite Hout. reflexivity.
Qed.

Lemma x64_hwr_init_of_lp_ref_rel :
  forall prog tn L,
    X64RefRel (hwr_hw (x64_hwr_init_of_lp prog tn L))
      (x64_ref_init_of_lp prog tn L).
Proof.
  intros prog tn L.
  unfold x64_ref_init_of_lp.
  apply x64_ref_state_of_hw_rel.
  - cbn [x64_hwr_init_of_lp hwr_hw hw_stack]. reflexivity.
  - cbn [x64_hwr_init_of_lp hwr_hw hw_exec x64_full_state_of_lp
         f_exec z_eax].
    change (N.of_nat 0 < 2 ^ 32)%N.
    apply N_of_nat_lt_two32.
    pose proof one_lt_two32. lia.
  - cbn [x64_hwr_init_of_lp hwr_hw hw_exec x64_full_state_of_lp
         f_exec z_ecx].
    change (N.of_nat 0 < 2 ^ 32)%N.
    apply N_of_nat_lt_two32.
    pose proof one_lt_two32. lia.
Qed.

Lemma x64_hwr_init_of_lp_Z64FullRep :
  forall prog tn L,
    List.length (lp_reg L) = 16 ->
    LPRegsBoundedN L ->
    lp_k L < 4 ->
    Z64FullRep tn L (hwr_full (x64_hwr_init_of_lp prog tn L)).
Proof.
  intros prog tn L Hlen Hregs Hk.
  unfold x64_hwr_init_of_lp. cbn [hwr_full].
  apply Z64FullRep_state_of_lp; assumption.
Qed.

Lemma x64_ref_init_of_lp_basic :
  forall prog tn L,
    ri_limit (x64_ref_init_of_lp prog tn L) = 64 /\
    ri_zf_known (x64_ref_init_of_lp prog tn L) = true /\
    ri_cf_known (x64_ref_init_of_lp prog tn L) = true /\
    hw_stack (hwr_hw (x64_hwr_init_of_lp prog tn L)) = [].
Proof.
  intros prog tn L.
  unfold x64_ref_init_of_lp, x64_ref_state_of_hw, x64_hwr_init_of_lp.
  cbn [ri_limit ri_zf_known ri_cf_known hw_stack hwr_hw].
  repeat split; reflexivity.
Qed.

Theorem x64_ref_hwr_run_lp_init_agreement :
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
        (x64_reloc_program_bytes prog) (x64_hwr_init_of_lp prog tn L)))
      (x64_ref_hwr_run fuel prog (x64_reloc_program_bytes prog)
        (x64_hwr_init_of_lp prog tn L) (x64_ref_init_of_lp prog tn L)) /\
    hwr_full (x64_hwr_run fuel prog
      (x64_reloc_program_bytes prog) (x64_hwr_init_of_lp prog tn L)) =
      x64_driver_run fuel prog (x64_full_state_of_lp tn L) /\
    ri_rip (x64_ref_hwr_run fuel prog (x64_reloc_program_bytes prog)
      (x64_hwr_init_of_lp prog tn L) (x64_ref_init_of_lp prog tn L)) =
      x64_block_offset prog
        (f_pc (x64_driver_run fuel prog (x64_full_state_of_lp tn L))) /\
    ri_halted (x64_ref_hwr_run fuel prog (x64_reloc_program_bytes prog)
      (x64_hwr_init_of_lp prog tn L) (x64_ref_init_of_lp prog tn L)) =
      f_halted (x64_driver_run fuel prog (x64_full_state_of_lp tn L)) /\
    hwr_out (x64_hwr_run fuel prog
      (x64_reloc_program_bytes prog) (x64_hwr_init_of_lp prog tn L)) =
      f_out (x64_driver_run fuel prog (x64_full_state_of_lp tn L)).
Proof.
  intros prog tn fuel L Hwf Hready Hhalt Hout Hk
    Hsafe Hextra Hcheck Hshadow.
  pose proof Hready as HreadyKeep.
  destruct Hready as [Hwfmem Hwords Hlen Hregs].
  destruct (x64_ref_init_of_lp_basic prog tn L)
    as [Hlimit [Hzk [Hck Hstack]]].
  assert (HstackMap :
    hw_stack (hwr_hw (x64_hwr_init_of_lp prog tn L)) =
    map (x64_block_offset prog) []).
  { rewrite Hstack. reflexivity. }
  pose proof
    (x64_ref_hwr_run_lp_agreement tn fuel prog
      (x64_reloc_program_bytes prog)
      (x64_hwr_init_of_lp prog tn L)
      (x64_ref_init_of_lp prog tn L)
      L [] true true
      eq_refl Hwf HreadyKeep
      (x64_hwr_init_of_lp_Z64FullRep prog tn L Hlen Hregs Hk)
      (x64_hwr_init_of_lp_rel prog tn L Hhalt Hout)
      (x64_hwr_init_of_lp_ref_rel prog tn L)
      Hlimit HstackMap Hzk Hck Hsafe Hextra Hcheck Hshadow) as Hres.
  unfold x64_hwr_init_of_lp in *.
  cbn [hwr_full hwr_hw hw_exec hwr_out] in *.
  exact Hres.
Qed.

Print Assumptions x64_hwr_init_of_lp_rel.
Print Assumptions x64_hwr_init_of_lp_ref_rel.
Print Assumptions x64_hwr_init_of_lp_Z64FullRep.
Print Assumptions x64_ref_init_of_lp_basic.
Print Assumptions x64_ref_hwr_run_lp_init_agreement.
