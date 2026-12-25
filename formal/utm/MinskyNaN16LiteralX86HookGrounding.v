(** * Relating the CALL return-slot hook to concrete stack memory

    The coupled driver's CALL hook writes the guest return PC
    [S (f_pc s)] into guest register slot 15, while the concrete
    byte-linear stack push stores the return byte offset on the actual
    stack memory.  This module proves the exact bridge:

    - [x64_hwr_call_fix_slot15] identifies the guest slot-15 write;
    - [x64_stack_push_top_word] reads back the eight-byte word just
      pushed onto concrete stack memory;
    - [x64_call_hook_matches_stack_memory] combines the concrete
      stack-machine refinement with the hook and shows that applying
      [x64_block_offset] to the guest slot-15 return PC yields the same
      return address stored at the concrete stack top. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86IpAll MinskyNaN16LiteralX86RelocStep
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86StackMemory.

Open Scope nat_scope.

Lemma x64_hwr_call_fix_slot15 :
  forall s h,
    z_mem (hw_exec (x64_hwr_call_fix s h)) (x64_slot 15) =
      N.of_nat (S (f_pc s)).
Proof.
  intros s h.
  unfold x64_hwr_call_fix, x64_call_return_write.
  cbn [hw_exec z_mem].
  apply x64_put_eq.
Qed.

Lemma x64_hwr_call_fix_other_slot :
  forall s h r,
    r <> 15 ->
    z_mem (hw_exec (x64_hwr_call_fix s h)) (x64_slot r) =
      z_mem (hw_exec h) (x64_slot r).
Proof.
  intros s h r Hr.
  assert (Hne : x64_slot r <> x64_slot 15).
  { intro Heq. apply Hr. apply x64_slot_inj. exact Heq. }
  unfold x64_hwr_call_fix, x64_call_return_write.
  cbn [hw_exec z_mem].
  apply x64_put_neq. exact Hne.
Qed.

Lemma x64_hwr_call_fix_frame :
  forall s h,
    z_eax (hw_exec (x64_hwr_call_fix s h)) = z_eax (hw_exec h) /\
    z_ecx (hw_exec (x64_hwr_call_fix s h)) = z_ecx (hw_exec h) /\
    z_zf (hw_exec (x64_hwr_call_fix s h)) = z_zf (hw_exec h) /\
    z_cf (hw_exec (x64_hwr_call_fix s h)) = z_cf (hw_exec h) /\
    hw_ip (x64_hwr_call_fix s h) = hw_ip h /\
    hw_stack (x64_hwr_call_fix s h) = hw_stack h /\
    hw_halted (x64_hwr_call_fix s h) = hw_halted h.
Proof.
  intros s h.
  unfold x64_hwr_call_fix, x64_call_return_write.
  cbn [hw_exec hw_ip hw_stack hw_halted z_eax z_ecx z_zf z_cf].
  repeat split; reflexivity.
Qed.

Lemma x64_stack_push_top_word :
  forall stk m sp limit ret,
    X64StackMemRep stk m sp limit ->
    8 <= sp ->
    (N.of_nat ret < 2 ^ 64)%N ->
    read64_le
      (write64_le m (sp - 8) (N.of_nat ret)) (sp - 8) =
    N.of_nat ret.
Proof.
  intros stk m sp limit ret Hrep Hsp Hret.
  destruct Hrep as [HspEq Hfit Hload].
  assert (Hcond : (sp - 8) + 8 <= List.length m) by lia.
  rewrite (read64_le_write64_le m (sp - 8) (N.of_nat ret) Hcond).
  apply land_ones64_id. exact Hret.
Qed.

Theorem x64_call_hook_matches_stack_memory :
  forall prog s h sx r,
    X64StackRel h sx ->
    hw_ip h = x64_block_offset prog (f_pc s) ->
    hw_halted h = false ->
    8 <= sx_sp sx ->
    (N.of_nat (sx_ip sx + List.length (x64_encode (xi_call r)))
      < 2 ^ 64)%N ->
    sx_ip sx + List.length (x64_encode (xi_call r)) =
      x64_block_offset prog (S (f_pc s)) ->
    X64StackRel (x64_hw_step_instr (xi_call r) (hw_ip h) h)
        (x64_sx_step_instr (xi_call r) sx) /\
    z_mem (hw_exec (x64_hwr_call_fix s h)) (x64_slot 15) =
      N.of_nat (S (f_pc s)) /\
    read64_le
      (sx_mem (x64_sx_step_instr (xi_call r) sx))
      (sx_sp (x64_sx_step_instr (xi_call r) sx)) =
      N.of_nat (x64_block_offset prog (S (f_pc s))) /\
    x64_block_offset prog
      (N.to_nat
        (z_mem (hw_exec (x64_hwr_call_fix s h)) (x64_slot 15))) =
      x64_block_offset prog (S (f_pc s)).
Proof.
  intros prog s h sx r Hrel HipH Hhalt Hsp Hret HsxRet.
  pose proof Hrel as HrelKeep.
  destruct Hrel as [He Hi Hh Hs].
  assert (Hrel' :
      X64StackRel (x64_hw_step_instr (xi_call r) (hw_ip h) h)
        (x64_sx_step_instr (xi_call r) sx)).
  { apply x64_sx_step_instr_rel; [exact HrelKeep |].
    cbn. split; assumption. }
  destruct Hrel' as [He' Hi' Hh' Hs'].
  split.
  { constructor; [exact He' | exact Hi' | exact Hh' | exact Hs']. }
  split.
  { exact (x64_hwr_call_fix_slot15 s h). }
  split.
  - destruct Hs' as [Hsp' Hfit' Hload'].
    assert (Hlt0 : 0 < List.length
        (hw_stack (x64_hw_step_instr (xi_call r) (hw_ip h) h))).
    { cbn [x64_hw_step_instr hw_stack List.length]. lia. }
    pose proof (Hload' 0 Hlt0) as Htop.
    replace (sx_sp (x64_sx_step_instr (xi_call r) sx) + 8 * 0)
      with (sx_sp (x64_sx_step_instr (xi_call r) sx)) in Htop by lia.
    cbn [x64_hw_step_instr hw_stack nth] in Htop.
    rewrite Htop. f_equal.
    assert (Haddr : hw_ip h + List.length (x64_encode (xi_call r)) =
        x64_block_offset prog (S (f_pc s))).
    { rewrite <- Hi. exact HsxRet. }
    exact Haddr.
  - rewrite x64_hwr_call_fix_slot15, Nat2N.id. reflexivity.
Qed.

Print Assumptions x64_hwr_call_fix_slot15.
Print Assumptions x64_hwr_call_fix_other_slot.
Print Assumptions x64_hwr_call_fix_frame.
Print Assumptions x64_stack_push_top_word.
Print Assumptions x64_call_hook_matches_stack_memory.
