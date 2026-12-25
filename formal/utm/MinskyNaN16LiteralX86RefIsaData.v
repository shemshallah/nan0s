(** * Reference x86-64 subset semantics: data instructions

    This module gives an independent architectural reference model for
    the non-control instructions of the [X64Instr] subset:

    - [X64RefState] stores full 64-bit [RAX] and [RCX], 32-bit zero-
      extension semantics on writes to the 32-bit names, architectural
      [RIP] and [RSP], a byte-addressed stack image with the same stack
      limit convention, and known/unknown flag tracking;
    - [X64RefRel] relates it to the hardware word-level state
      [X64HwState] and its abstract return stack;
    - [x64_ref_data_effect] specifies each data instruction from the
      reference ISA: dword memory accesses, 32-bit wrapping ALU results,
      ZF/CF for compare and arithmetic, carry-out for shifts, and flag
      liveness after [add ecx,imm32] and shifts;
    - [x64_ref_data_step_rel] proves every used non-control instruction
      preserves the relation, including the byte-stack frame fields.

    The reference model tracks flags more precisely than the compact
    hardware state: flags whose architectural value is not represented
    by the hardware (CF after shifts, and both flags after the internal
    [add ecx,imm32] address adjustment) are marked unknown rather than
    equated; control-flow agreement requires them to be known. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86StackMemory.

Open Scope nat_scope.

(** ** Reference architectural state *)

Record X64RefState := {
  ri_mem : N -> N;
  ri_rax : N;
  ri_rcx : N;
  ri_zf : bool;
  ri_cf : bool;
  ri_zf_known : bool;
  ri_cf_known : bool;
  ri_rip : nat;
  ri_rsp : nat;
  ri_limit : nat;
  ri_stack : ByteMem;
  ri_halted : bool
}.

Definition x64_ref_eax (r : X64RefState) : N := mod32N (ri_rax r).
Definition x64_ref_ecx (r : X64RefState) : N := mod32N (ri_rcx r).

Record X64RefRel (h : X64HwState) (r : X64RefState) : Prop := {
  rr_ip : ri_rip r = hw_ip h;
  rr_halted : ri_halted r = hw_halted h;
  rr_eax : x64_ref_eax r = z_eax (hw_exec h);
  rr_ecx : x64_ref_ecx r = z_ecx (hw_exec h);
  rr_rcx_wide : ri_rcx r = x64_ref_ecx r;
  rr_mem : ri_mem r = z_mem (hw_exec h);
  rr_zf : ri_zf_known r = true -> ri_zf r = z_zf (hw_exec h);
  rr_cf : ri_cf_known r = true -> ri_cf r = z_cf (hw_exec h);
  rr_stack : X64StackMemRep (hw_stack h) (ri_stack r) (ri_rsp r) (ri_limit r)
}.

(** ** Local 32-bit word facts *)

Lemma ref_land_mask32_id :
  forall v,
    (v < 2 ^ 32)%N ->
    N.land v word_mask32 = v.
Proof.
  intros v Hv.
  rewrite word_mask32_eq_ones.
  rewrite N.land_ones.
  apply N.mod_small. exact Hv.
Qed.

Lemma ref_mod32N_id_of_lt :
  forall v,
    (v < 2 ^ 32)%N ->
    mod32N v = v.
Proof.
  intros v Hv. unfold mod32N. apply ref_land_mask32_id. exact Hv.
Qed.

Lemma ref_mod32N_idem :
  forall x, mod32N (mod32N x) = mod32N x.
Proof.
  intro x. apply ref_mod32N_id_of_lt. apply mod32N_lt_two32.
Qed.

Lemma ref_land_mod32_lt :
  forall a b,
    (N.land (mod32N a) (mod32N b) < 2 ^ 32)%N.
Proof.
  intros a b.
  eapply N.le_lt_trans.
  - apply N.land_le_r.
  - apply mod32N_lt_two32.
Qed.

(** ** Reference effects and data-instruction semantics *)

Record X64RefEffect := {
  ef_mem : N -> N;
  ef_rax : N;
  ef_rcx : N;
  ef_zf : bool;
  ef_cf : bool;
  ef_zf_known : bool;
  ef_cf_known : bool
}.

Definition ref_eff_base (r : X64RefState) : X64RefEffect :=
  {| ef_mem := ri_mem r;
     ef_rax := ri_rax r;
     ef_rcx := ri_rcx r;
     ef_zf := ri_zf r;
     ef_cf := ri_cf r;
     ef_zf_known := ri_zf_known r;
     ef_cf_known := ri_cf_known r |}.

Definition ref_eff_mem (r : X64RefState) (m : N -> N) : X64RefEffect :=
  {| ef_mem := m;
     ef_rax := ri_rax r;
     ef_rcx := ri_rcx r;
     ef_zf := ri_zf r;
     ef_cf := ri_cf r;
     ef_zf_known := ri_zf_known r;
     ef_cf_known := ri_cf_known r |}.

Definition ref_eff_rax (r : X64RefState) (v : N) : X64RefEffect :=
  {| ef_mem := ri_mem r;
     ef_rax := v;
     ef_rcx := ri_rcx r;
     ef_zf := ri_zf r;
     ef_cf := ri_cf r;
     ef_zf_known := ri_zf_known r;
     ef_cf_known := ri_cf_known r |}.

Definition ref_eff_rcx (r : X64RefState) (v : N) : X64RefEffect :=
  {| ef_mem := ri_mem r;
     ef_rax := ri_rax r;
     ef_rcx := v;
     ef_zf := ri_zf r;
     ef_cf := ri_cf r;
     ef_zf_known := ri_zf_known r;
     ef_cf_known := ri_cf_known r |}.

Definition ref_eff_alu
    (r : X64RefState) (v : N) (cf : bool) : X64RefEffect :=
  {| ef_mem := ri_mem r;
     ef_rax := v;
     ef_rcx := ri_rcx r;
     ef_zf := N.eqb v 0%N;
     ef_cf := cf;
     ef_zf_known := true;
     ef_cf_known := true |}.

Definition ref_eff_flags
    (r : X64RefState) (zf cf : bool) (zk ck : bool) : X64RefEffect :=
  {| ef_mem := ri_mem r;
     ef_rax := ri_rax r;
     ef_rcx := ri_rcx r;
     ef_zf := zf;
     ef_cf := cf;
     ef_zf_known := zk;
     ef_cf_known := ck |}.

Definition ref_eff_ecx_flags_dead
    (r : X64RefState) (v : N) (zf cf : bool) : X64RefEffect :=
  {| ef_mem := ri_mem r;
     ef_rax := ri_rax r;
     ef_rcx := v;
     ef_zf := zf;
     ef_cf := cf;
     ef_zf_known := false;
     ef_cf_known := false |}.

Definition ref_eff_shift
    (r : X64RefState) (v : N) (cf : bool) : X64RefEffect :=
  {| ef_mem := ri_mem r;
     ef_rax := v;
     ef_rcx := ri_rcx r;
     ef_zf := N.eqb v 0%N;
     ef_cf := cf;
     ef_zf_known := true;
     ef_cf_known := false |}.

Definition ref_bit_set (a : N) (k : nat) : bool :=
  N.eqb (N.land (N.shiftr a (N.of_nat k)) 1%N) 1%N.

Definition x64_ref_shl_cf (a : N) (cnt : nat) : bool :=
  ref_bit_set a (32 - cnt).

Definition x64_ref_shr_cf (a : N) (cnt : nat) : bool :=
  ref_bit_set a (cnt - 1).

Definition x64_ref_data_effect
    (i : X64Instr) (r : X64RefState) : X64RefEffect :=
  let M := ri_mem r in
  let RAX := ri_rax r in
  let RCX := ri_rcx r in
  let A := mod32N RAX in
  let B := mod32N RCX in
  match i with
  | xi_mov_mi a v => ref_eff_mem r (x64_put M a (mod32N v))
  | xi_mov_m_eax a => ref_eff_mem r (x64_put M a (mod32N RAX))
  | xi_mov_m_ecx a => ref_eff_mem r (x64_put M a (mod32N RCX))
  | xi_mov_eax_m a => ref_eff_rax r (mod32N (M a))
  | xi_mov_ecx_m a => ref_eff_rcx r (mod32N (M a))
  | xi_mov_eax_idx b =>
      ref_eff_rax r (mod32N (M (N.add b (N.shiftl RCX 2))))
  | xi_mov_idx_eax b =>
      ref_eff_mem r (x64_put M (N.add b (N.shiftl RCX 2))
        (mod32N RAX))
  | xi_add_eax_ecx =>
      let S := N.add A B in
      ref_eff_alu r (mod32N S) (N.leb two32 S)
  | xi_sub_eax_ecx =>
      let V := sub32N A B in
      ref_eff_alu r V (N.ltb A B)
  | xi_cmp_eax_ecx =>
      ref_eff_flags r (N.eqb A B) (N.ltb A B) true true
  | xi_and_eax_ecx =>
      let V := N.land A B in
      ref_eff_alu r V false
  | xi_add_ecx_imm v =>
      let S := N.add B v in
      let V := mod32N S in
      ref_eff_ecx_flags_dead r V (N.eqb V 0%N) (N.leb two32 S)
  | xi_shl_eax imm =>
      let cnt := N.to_nat imm mod 32 in
      let V := shl32N A cnt in
      ref_eff_shift r V (x64_ref_shl_cf A cnt)
  | xi_shr_eax imm =>
      let cnt := N.to_nat imm mod 32 in
      let V := shr32N A cnt in
      ref_eff_shift r V (x64_ref_shr_cf A cnt)
  | xi_mov_eax_imm v => ref_eff_rax r (mod32N v)
  | xi_mov_ecx_imm v => ref_eff_rcx r (mod32N v)
  | _ => ref_eff_base r
  end.

Definition x64_ref_ctl
    (r : X64RefState) (ip rsp : nat) (stk : ByteMem)
    (halted : bool) : X64RefState :=
  {| ri_mem := ri_mem r;
     ri_rax := ri_rax r;
     ri_rcx := ri_rcx r;
     ri_zf := ri_zf r;
     ri_cf := ri_cf r;
     ri_zf_known := ri_zf_known r;
     ri_cf_known := ri_cf_known r;
     ri_rip := ip;
     ri_rsp := rsp;
     ri_limit := ri_limit r;
     ri_stack := stk;
     ri_halted := halted |}.

Definition x64_ref_apply_effect
    (r : X64RefState) (e : X64RefEffect) : X64RefState :=
  {| ri_mem := ef_mem e;
     ri_rax := ef_rax e;
     ri_rcx := ef_rcx e;
     ri_zf := ef_zf e;
     ri_cf := ef_cf e;
     ri_zf_known := ef_zf_known e;
     ri_cf_known := ef_cf_known e;
     ri_rip := ri_rip r;
     ri_rsp := ri_rsp r;
     ri_limit := ri_limit r;
     ri_stack := ri_stack r;
     ri_halted := ri_halted r |}.

Definition x64_ref_nonctl_step
    (i : X64Instr) (r : X64RefState) : X64RefState :=
  let r' := x64_ref_apply_effect r (x64_ref_data_effect i r) in
  x64_ref_ctl r' (ri_rip r + List.length (x64_encode i))
    (ri_rsp r) (ri_stack r) (ri_halted r).

Definition x64_ref_data_instr_ok (i : X64Instr) : Prop :=
  match i with
  | xi_jmp _ | xi_jcc _ _ | xi_call _ | xi_ret | xi_halt => False
  | _ => True
  end.

Ltac ref_data_simpl :=
  unfold x64_ref_eax, x64_ref_ecx, x64_ref_nonctl_step,
         x64_hw_step_instr;
  unfold x64_ref_ctl, x64_ref_apply_effect, x64_ref_data_effect,
         x64_exec_instr;
  unfold ref_eff_mem, ref_eff_rax, ref_eff_rcx, ref_eff_alu, ref_eff_flags,
         ref_eff_ecx_flags_dead, ref_eff_shift, ref_eff_base;
  unfold ri_mem, ri_rax, ri_rcx, ri_zf, ri_cf, ri_zf_known, ri_cf_known,
         ri_rip, ri_rsp, ri_limit, ri_stack, ri_halted,
         ef_mem, ef_rax, ef_rcx, ef_zf, ef_cf, ef_zf_known, ef_cf_known,
         z_mem, z_eax, z_ecx, z_zf, z_cf,
         hw_exec, hw_ip, hw_stack, hw_halted;
  cbn beta iota zeta.

(** ** Data-instruction equivalence *)

Theorem x64_ref_data_step_rel :
  forall i h r,
    x64_ref_data_instr_ok i ->
    X64RefRel h r ->
    X64RefRel (x64_hw_step_instr i (hw_ip h) h)
              (x64_ref_nonctl_step i r).
Proof.
  intros i h r Hok Hrel.
  destruct h as [he hip hstk hhalt].
  destruct he as [hm heax hecx hzf hcf].
  destruct r as [rmem rrax rrcx rzf rcf rzk rck rrip rrsp rlim rstk rha].
  destruct Hrel as [Hip Hhalt Heax Hecx Hrcw Hmem Hzf Hcf Hstk].
  unfold x64_ref_eax in Heax.
  unfold x64_ref_ecx in Hecx.
  unfold x64_ref_ecx in Hrcw.
  cbn [ri_mem ri_rax ri_rcx ri_zf ri_cf ri_zf_known ri_cf_known
       ri_rip ri_rsp ri_limit ri_stack ri_halted
       z_mem z_eax z_ecx z_zf z_cf hw_exec hw_ip hw_stack hw_halted] in *.
  destruct i; cbn [x64_ref_data_instr_ok] in Hok; try contradiction;
    cbn [x64_hw_step_instr x64_ref_nonctl_step x64_ref_data_effect
         ref_eff_mem ref_eff_rax ref_eff_rcx ref_eff_alu ref_eff_flags
         ref_eff_ecx_flags_dead ref_eff_shift ref_eff_base
         x64_ref_apply_effect x64_ref_ctl
         x64_exec_instr x64_ref_eax x64_ref_ecx
         z_mem z_eax z_ecx z_zf z_cf hw_exec hw_ip hw_stack hw_halted].
  - (* mov_mi *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite Hmem; reflexivity.
  - (* mov_m_eax *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite Hmem, Heax; reflexivity.
  - (* mov_m_ecx *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite Hmem, Hecx; reflexivity.
  - (* mov_eax_m *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite Hmem, ref_mod32N_idem; reflexivity.
  - (* mov_ecx_m *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite Hmem, ref_mod32N_idem; reflexivity.
    + rewrite Hmem; symmetry; apply ref_mod32N_idem.
  - (* mov_eax_idx *)
    assert (Hrcx : rrcx = hecx).
    { transitivity (mod32N rrcx); [exact Hrcw | exact Hecx]. }
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite Hmem, Hrcx, ref_mod32N_idem; reflexivity.
  - (* mov_idx_eax *)
    assert (Hrcx : rrcx = hecx).
    { transitivity (mod32N rrcx); [exact Hrcw | exact Hecx]. }
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite Hmem, Hrcx, Heax; reflexivity.
  - (* add_eax_ecx *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite Heax, Hecx, ref_mod32N_idem; reflexivity.
    + intros _. rewrite Heax, Hecx; reflexivity.
    + intros _. rewrite Heax, Hecx; reflexivity.
  - (* sub_eax_ecx *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite <- Heax, <- Hecx.
      apply ref_mod32N_id_of_lt. apply sub32N_lt_two32.
    + intros _. rewrite Heax, Hecx; reflexivity.
    + intros _. rewrite Heax, Hecx; reflexivity.
  - (* cmp_eax_ecx *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + intros _. rewrite Heax, Hecx; reflexivity.
    + intros _. rewrite Heax, Hecx; reflexivity.
  - (* and_eax_ecx *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite <- Heax, <- Hecx.
      apply ref_mod32N_id_of_lt. apply ref_land_mod32_lt.
    + intros _. rewrite <- Heax, <- Hecx; reflexivity.
  - (* add_ecx_imm *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite ref_mod32N_idem, <- Hecx; reflexivity.
    + symmetry; apply ref_mod32N_idem.
    + intro Hbad; discriminate Hbad.
    + intro Hbad; discriminate Hbad.
  - (* shl_eax *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite <- Heax.
      apply ref_mod32N_id_of_lt. apply shl32N_lt_two32.
    + intros _. rewrite <- Heax; reflexivity.
    + intro Hbad; discriminate Hbad.
  - (* shr_eax *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + rewrite <- Heax.
      apply ref_mod32N_id_of_lt. apply shr32N_lt_two32.
    + intros _. rewrite <- Heax; reflexivity.
    + intro Hbad; discriminate Hbad.
  - (* mov_eax_imm *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + apply ref_mod32N_idem.
  - (* mov_ecx_imm *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
    + apply ref_mod32N_idem.
    + symmetry; apply ref_mod32N_idem.
  - (* nop *)
    constructor; ref_data_simpl; try assumption; try reflexivity; try (intros _; reflexivity).
    + rewrite Hip; reflexivity.
Qed.

Print Assumptions ref_land_mask32_id.
Print Assumptions ref_mod32N_id_of_lt.
Print Assumptions ref_mod32N_idem.
Print Assumptions ref_land_mod32_lt.
Print Assumptions x64_ref_data_step_rel.
