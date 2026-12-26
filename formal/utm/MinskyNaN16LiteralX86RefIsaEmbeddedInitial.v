(** * Correct initial hardware/reference states for embedded loop runs

    The embedded loop starts at PC 32 inside [run100], with the outer
    main call frame already active.  Its initial hardware/reference
    return stack therefore contains the main continuation PC 7 rather
    than being empty.  This module defines the corresponding hardware
    and reference architectural initial states with that pending return
    frame and proves the initial representation, reference-relation and
    stack-memory facts. *)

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
  MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86StackMemory MinskyNaN16LiteralX86RefIsaData
  MinskyNaN16LiteralX86RefIsa MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture.

Open Scope nat_scope.

Definition x64_embedded_pending_stack : list nat := [7].
Definition x64_embedded_hw_stack : list nat :=
  map (x64_block_offset fixture_prog_full) x64_embedded_pending_stack.
Definition x64_embedded_stack_slot : N :=
  N.of_nat (x64_block_offset fixture_prog_full 7).

Lemma x64_embedded_stack_slot_lt64 :
  (x64_embedded_stack_slot < 2 ^ 64)%N.
Proof. unfold x64_embedded_stack_slot. vm_compute. reflexivity. Qed.

Definition x64_embedded_hwr_init
    (tn : nat) (L : LPState) : X64HwRunState :=
  {| hwr_full := x64_full_state_of_lp tn L;
     hwr_hw :=
       {| hw_exec := f_exec (x64_full_state_of_lp tn L);
          hw_ip := x64_block_offset fixture_prog_full (lp_pc L);
          hw_stack := x64_embedded_hw_stack;
          hw_halted := false |};
     hwr_out := EmptyString |}.

Definition x64_embedded_ref_init
    (tn : nat) (L : LPState) : X64RefState :=
  let h := hwr_hw (x64_embedded_hwr_init tn L) in
  {| ri_mem := z_mem (hw_exec h);
     ri_rax := z_eax (hw_exec h);
     ri_rcx := z_ecx (hw_exec h);
     ri_zf := z_zf (hw_exec h);
     ri_cf := z_cf (hw_exec h);
     ri_zf_known := true;
     ri_cf_known := true;
     ri_rip := hw_ip h;
     ri_rsp := 56;
     ri_limit := 64;
     ri_stack := write64_le (repeat 0%N 64) 56 x64_embedded_stack_slot;
     ri_halted := hw_halted h |}.

Lemma x64_embedded_hwr_init_rel :
  forall tn L,
    lp_halted L = false ->
    lp_out L = EmptyString ->
    x64_hwr_rel fixture_prog_full (x64_embedded_hwr_init tn L).
Proof.
  intros tn L Hhalt Hout.
  unfold x64_hwr_rel, x64_embedded_hwr_init, x64_full_state_of_lp.
  cbn [hwr_full hwr_hw hwr_out hw_ip hw_exec hw_halted f_pc f_out].
  split; [reflexivity|].
  split; [reflexivity|].
  split.
  - rewrite Hhalt. reflexivity.
  - rewrite Hout. reflexivity.
Qed.

Lemma x64_embedded_stack_rep :
  X64StackMemRep x64_embedded_hw_stack
    (write64_le (repeat 0%N 64) 56 x64_embedded_stack_slot) 56 64.
Proof.
  unfold x64_embedded_hw_stack, x64_embedded_pending_stack.
  cbn [map].
  constructor.
  - cbn [List.length]. reflexivity.
  - rewrite write64_le_length; [rewrite repeat_length; reflexivity|].
    rewrite repeat_length. lia.
  - intros i Hi.
    cbn [List.length] in Hi.
    assert (i = 0) by lia. subst i.
    cbn [nth].
    rewrite read64_le_write64_le; [|rewrite repeat_length; lia].
    rewrite land_ones64_id; [reflexivity|exact x64_embedded_stack_slot_lt64].
Qed.

Lemma x64_embedded_ref_init_rel :
  forall tn L,
    X64RefRel (hwr_hw (x64_embedded_hwr_init tn L))
      (x64_embedded_ref_init tn L).
Proof.
  intros tn L.
  constructor.
  - reflexivity.
  - reflexivity.
  - cbn [x64_embedded_ref_init x64_embedded_hwr_init hwr_hw hw_exec
         x64_full_state_of_lp f_exec z_eax x64_ref_eax].
    apply ref_mod32N_id_of_lt.
    change (N.of_nat 0 < 2 ^ 32)%N.
    apply N_of_nat_lt_two32.
    pose proof one_lt_two32. lia.
  - cbn [x64_embedded_ref_init x64_embedded_hwr_init hwr_hw hw_exec
         x64_full_state_of_lp f_exec z_ecx x64_ref_ecx].
    apply ref_mod32N_id_of_lt.
    change (N.of_nat 0 < 2 ^ 32)%N.
    apply N_of_nat_lt_two32.
    pose proof one_lt_two32. lia.
  - cbn [x64_embedded_ref_init x64_embedded_hwr_init hwr_hw hw_exec
         x64_full_state_of_lp f_exec z_ecx x64_ref_ecx].
    symmetry. apply ref_mod32N_id_of_lt.
    change (N.of_nat 0 < 2 ^ 32)%N.
    apply N_of_nat_lt_two32.
    pose proof one_lt_two32. lia.
  - reflexivity.
  - intros _. reflexivity.
  - intros _. reflexivity.
  - cbn [x64_embedded_ref_init x64_embedded_hwr_init hwr_hw hw_stack].
    exact x64_embedded_stack_rep.
Qed.

Lemma x64_embedded_ref_init_basic :
  forall tn L,
    ri_limit (x64_embedded_ref_init tn L) = 64 /\
    ri_zf_known (x64_embedded_ref_init tn L) = true /\
    ri_cf_known (x64_embedded_ref_init tn L) = true /\
    ri_rsp (x64_embedded_ref_init tn L) = 56 /\
    hw_stack (hwr_hw (x64_embedded_hwr_init tn L)) =
      map (x64_block_offset fixture_prog_full) [7].
Proof.
  intros tn L.
  unfold x64_embedded_ref_init, x64_embedded_hwr_init, x64_embedded_hw_stack,
    x64_embedded_pending_stack.
  cbn [ri_limit ri_zf_known ri_cf_known ri_rsp hwr_hw hw_stack map].
  repeat split; reflexivity.
Qed.

Lemma x64_embedded_hwr_init_Z64FullRep :
  forall tn L,
    List.length (lp_reg L) = 16 ->
    LPRegsBoundedN L ->
    lp_k L < 4 ->
    Z64FullRep tn L (hwr_full (x64_embedded_hwr_init tn L)).
Proof.
  intros tn L Hlen Hregs Hk.
  unfold x64_embedded_hwr_init. cbn [hwr_full].
  apply Z64FullRep_state_of_lp; assumption.
Qed.

Print Assumptions x64_embedded_stack_slot_lt64.
Print Assumptions x64_embedded_hwr_init_rel.
Print Assumptions x64_embedded_stack_rep.
Print Assumptions x64_embedded_ref_init_rel.
Print Assumptions x64_embedded_ref_init_basic.
Print Assumptions x64_embedded_hwr_init_Z64FullRep.
