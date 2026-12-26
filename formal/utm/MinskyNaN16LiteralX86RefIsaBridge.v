(** * Reference-ISA initial-state bridge and fixture starting relation

    Lifts the empty-stack reference-init relation from the zero hardware
    state to arbitrary hardware states with bounded 32-bit accumulators
    and an empty stack, and instantiates it at the concrete fixture
    initial hardware state. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86StackMemory
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86FullRun MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX86RelocFixtureRun MinskyNaN16LiteralRun
  MinskyNaN16Action.

Open Scope nat_scope.

Definition x64_ref_state_of_hw (h : X64HwState) : X64RefState :=
  {| ri_mem := z_mem (hw_exec h);
     ri_rax := z_eax (hw_exec h);
     ri_rcx := z_ecx (hw_exec h);
     ri_zf := z_zf (hw_exec h);
     ri_cf := z_cf (hw_exec h);
     ri_zf_known := true;
     ri_cf_known := true;
     ri_rip := hw_ip h;
     ri_rsp := 64;
     ri_limit := 64;
     ri_stack := repeat 0%N 64;
     ri_halted := hw_halted h |}.

Lemma x64_ref_state_of_hw_rel :
  forall h,
    hw_stack h = [] ->
    (z_eax (hw_exec h) < 2 ^ 32)%N ->
    (z_ecx (hw_exec h) < 2 ^ 32)%N ->
    X64RefRel h (x64_ref_state_of_hw h).
Proof.
  intros h Hstack Heax Hecx.
  constructor.
  - reflexivity.
  - reflexivity.
  - cbn [x64_ref_state_of_hw x64_ref_eax].
    apply ref_mod32N_id_of_lt. exact Heax.
  - cbn [x64_ref_state_of_hw x64_ref_ecx].
    apply ref_mod32N_id_of_lt. exact Hecx.
  - cbn [x64_ref_state_of_hw x64_ref_ecx].
    symmetry. apply ref_mod32N_id_of_lt. exact Hecx.
  - reflexivity.
  - intros _. reflexivity.
  - intros _. reflexivity.
  - rewrite Hstack. apply x64_stack_mem_rep_empty.
    + reflexivity.
    + vm_compute. exact (le_n 64).
Qed.

Theorem x64_ref_run_refines_hw_of_rel :
  forall fuel bytes h,
    hw_stack h = [] ->
    (z_eax (hw_exec h) < 2 ^ 32)%N ->
    (z_ecx (hw_exec h) < 2 ^ 32)%N ->
    x64_ref_run_pre fuel bytes (x64_ref_state_of_hw h) ->
    X64RefRel (x64_hw_run fuel bytes h)
      (x64_ref_run fuel bytes (x64_ref_state_of_hw h)).
Proof.
  intros fuel bytes h Hstack Heax Hecx Hpre.
  apply x64_ref_run_rel with (h := h).
  - apply x64_ref_state_of_hw_rel; assumption.
  - exact Hpre.
Qed.

Lemma fixture_hwr_init_eax_lt :
  (z_eax (hw_exec fixture_hwr_init_hw) < 2 ^ 32)%N.
Proof.
  unfold fixture_hwr_init_hw, hw_exec, x64_full_state_of_lp.
  cbn [f_exec z_eax].
  change (N.of_nat 0 < 2 ^ 32)%N.
  apply N_of_nat_lt_two32.
  pose proof one_lt_two32. lia.
Qed.

Lemma fixture_hwr_init_ecx_lt :
  (z_ecx (hw_exec fixture_hwr_init_hw) < 2 ^ 32)%N.
Proof.
  unfold fixture_hwr_init_hw, hw_exec, x64_full_state_of_lp.
  cbn [f_exec z_ecx].
  change (N.of_nat 0 < 2 ^ 32)%N.
  apply N_of_nat_lt_two32.
  pose proof one_lt_two32. lia.
Qed.

Definition fixture_hwr_init_ref : X64RefState :=
  x64_ref_state_of_hw fixture_hwr_init_hw.

Theorem fixture_hwr_init_ref_rel :
  X64RefRel fixture_hwr_init_hw fixture_hwr_init_ref /\
  ri_rip fixture_hwr_init_ref = 0 /\
  ri_rsp fixture_hwr_init_ref = 64 /\
  ri_halted fixture_hwr_init_ref = false /\
  ri_stack fixture_hwr_init_ref = repeat 0%N 64.
Proof.
  split.
  { unfold fixture_hwr_init_ref. apply x64_ref_state_of_hw_rel.
    - reflexivity.
    - exact fixture_hwr_init_eax_lt.
    - exact fixture_hwr_init_ecx_lt. }
  split; [reflexivity|].
  split; [reflexivity|].
  split; [reflexivity|reflexivity].
Qed.

Print Assumptions x64_ref_state_of_hw_rel.
Print Assumptions x64_ref_run_refines_hw_of_rel.
Print Assumptions fixture_hwr_init_eax_lt.
Print Assumptions fixture_hwr_init_ecx_lt.
Print Assumptions fixture_hwr_init_ref_rel.
