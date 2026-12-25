(** * Explicit semantic choices for the stack machine

    The byte-linear stack machine's boundary behavior is a semantic
    choice of the model rather than a consequence of the x64 bytes.
    This module records the two choices explicitly and proves the
    concrete stack-memory machine implements them:

    - An empty-stack RET (when [sx_sp = sx_limit]) halts, preserving
      the instruction pointer, stack pointer and memory.
    - The stack is bounded: [sp - 8 + 8 <= length mem] and the return
      word must fit in 64 bits.  A CALL is in contract only when
      [8 <= sp] and [sx_ip + encoded_length < 2^64]; outside that
      precondition no refinement claim is made.

    It also proves that in-contract steps preserve the stack region
    [sp <= limit <= length mem]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86StackMemory MinskyNaN16LiteralX86StackMemoryRun.

Open Scope nat_scope.

(** ** The two explicit choices *)

Inductive X64EmptyReturnBehavior :=
| x64_empty_return_fault
| x64_empty_return_wrap
| x64_empty_return_halts.

Definition x64_empty_return_choice : X64EmptyReturnBehavior :=
  x64_empty_return_halts.

Inductive X64StackBoundsMode :=
| x64_bounds_checked
| x64_bounds_unchecked_wrap.

Definition x64_stack_bounds_mode : X64StackBoundsMode :=
  x64_bounds_checked.

(** ** Bounds contract and region invariant *)

Definition x64_stack_region_ok (sx : X64StackState) : Prop :=
  sx_sp sx <= sx_limit sx /\
  sx_limit sx <= List.length (sx_mem sx).

Definition x64_stack_bounds_choice
    (i : X64Instr) (len : nat) (sx : X64StackState) : Prop :=
  match i with
  | xi_call _ =>
      8 <= sx_sp sx /\
      (N.of_nat (sx_ip sx + len) < 2 ^ 64)%N
  | _ => True
  end.

Lemma x64_region_from_rel :
  forall st sx,
    X64StackRel st sx ->
    x64_stack_region_ok sx.
Proof.
  intros st sx Hrel.
  destruct Hrel as [He Hi Hh [HspEq Hfit Hload]].
  split; [lia | exact Hfit].
Qed.

Lemma x64_stack_bounds_choice_of_call_bound :
  forall bytes sx i rest,
    x64_sx_call_bound bytes sx ->
    x64_decode (skipn (sx_ip sx) bytes) = Some (i, rest) ->
    x64_stack_bounds_choice i (List.length (x64_encode i)) sx.
Proof.
  intros bytes sx i rest Hb Hdec.
  unfold x64_sx_call_bound in Hb. rewrite Hdec in Hb.
  destruct i; cbn [x64_stack_bounds_choice] in *; try exact I.
  exact Hb.
Qed.

(** ** RET boundary rules *)

Lemma x64_ret_empty_choice_fields :
  forall sx,
    sx_sp sx = sx_limit sx ->
    sx_halted (x64_sx_step_instr xi_ret sx) = true /\
    sx_ip (x64_sx_step_instr xi_ret sx) = sx_ip sx /\
    sx_sp (x64_sx_step_instr xi_ret sx) = sx_sp sx /\
    sx_mem (x64_sx_step_instr xi_ret sx) = sx_mem sx /\
    sx_limit (x64_sx_step_instr xi_ret sx) = sx_limit sx.
Proof.
  intros sx Hsp.
  cbn [x64_sx_step_instr].
  rewrite Hsp, Nat.eqb_refl.
  repeat split; reflexivity.
Qed.

Lemma x64_ret_nonempty_choice_fields :
  forall sx,
    sx_sp sx <> sx_limit sx ->
    sx_halted (x64_sx_step_instr xi_ret sx) = sx_halted sx /\
    sx_ip (x64_sx_step_instr xi_ret sx) =
      N.to_nat (read64_le (sx_mem sx) (sx_sp sx)) /\
    sx_sp (x64_sx_step_instr xi_ret sx) = sx_sp sx + 8 /\
    sx_mem (x64_sx_step_instr xi_ret sx) = sx_mem sx /\
    sx_limit (x64_sx_step_instr xi_ret sx) = sx_limit sx.
Proof.
  intros sx Hne.
  cbn [x64_sx_step_instr].
  destruct (Nat.eqb (sx_sp sx) (sx_limit sx)) eqn:E.
  - exfalso. apply Nat.eqb_eq in E. exact (Hne E).
  - repeat split; reflexivity.
Qed.

(** ** CALL bounds rules *)

Lemma x64_call_choice_fields :
  forall r sx,
    sx_halted (x64_sx_step_instr (xi_call r) sx) = sx_halted sx /\
    sx_ip (x64_sx_step_instr (xi_call r) sx) = N.to_nat r /\
    sx_sp (x64_sx_step_instr (xi_call r) sx) = sx_sp sx - 8 /\
    sx_mem (x64_sx_step_instr (xi_call r) sx) =
      write64_le (sx_mem sx) (sx_sp sx - 8)
        (N.of_nat (sx_ip sx +
          List.length (x64_encode (xi_call r)))) /\
    sx_limit (x64_sx_step_instr (xi_call r) sx) = sx_limit sx.
Proof.
  intros r sx.
  cbn [x64_sx_step_instr].
  repeat split; reflexivity.
Qed.

Lemma x64_call_memory_bounds :
  forall stk m sp limit ip len,
    X64StackMemRep stk m sp limit ->
    8 <= sp ->
    sp - 8 + 8 <= List.length m /\
    sp - 8 <= limit /\
    List.length (write64_le m (sp - 8) (N.of_nat (ip + len))) =
      List.length m /\
    limit <= List.length (write64_le m (sp - 8) (N.of_nat (ip + len))).
Proof.
  intros stk m sp limit ip len Hrep Hsp.
  destruct Hrep as [HspEq Hfit Hload].
  assert (Hle : sp <= limit) by lia.
  assert (Hfit' : sp - 8 + 8 <= List.length m) by lia.
  assert (Hlen := write64_le_length m (sp - 8)
    (N.of_nat (ip + len)) Hfit').
  split; [lia | split; [lia | split; [exact Hlen | rewrite Hlen; exact Hfit]]].
Qed.

Lemma x64_call_underflow_outside_contract :
  forall r sx,
    sx_sp sx < 8 ->
    ~ x64_stack_bounds_choice (xi_call r)
        (List.length (x64_encode (xi_call r))) sx.
Proof.
  intros r sx Hlt Hc. cbn [x64_stack_bounds_choice] in Hc.
  destruct Hc as [Hsp _]. lia.
Qed.

Lemma x64_call_return_wrap_outside_contract :
  forall r sx,
    ~ (N.of_nat (sx_ip sx +
         List.length (x64_encode (xi_call r))) < 2 ^ 64)%N ->
    ~ x64_stack_bounds_choice (xi_call r)
        (List.length (x64_encode (xi_call r))) sx.
Proof.
  intros r sx Hwrap Hc. cbn [x64_stack_bounds_choice] in Hc.
  destruct Hc as [_ Hlt]. exact (Hwrap Hlt).
Qed.

Lemma x64_sx_jcc_frame :
  forall cc rel sx,
    sx_sp (x64_sx_step_instr (xi_jcc cc rel) sx) = sx_sp sx /\
    sx_limit (x64_sx_step_instr (xi_jcc cc rel) sx) = sx_limit sx /\
    sx_mem (x64_sx_step_instr (xi_jcc cc rel) sx) = sx_mem sx.
Proof.
  intros cc rel sx.
  cbn [x64_sx_step_instr].
  destruct (x64_cc_holds cc (z_zf (sx_exec sx)) (z_cf (sx_exec sx)));
    repeat split; reflexivity.
Qed.

(** ** The region is preserved by in-contract steps *)

Lemma x64_sx_step_region_preserved :
  forall i st sx,
    X64StackRel st sx ->
    x64_stack_bounds_choice i (List.length (x64_encode i)) sx ->
    x64_stack_region_ok (x64_sx_step_instr i sx).
Proof.
  intros i st sx Hrel Hchoice.
  destruct Hrel as [He Hi Hh Hrep].
  destruct Hrep as [HspEq Hfit Hload].
  destruct i; cbn [x64_sx_step_instr x64_stack_bounds_choice] in *;
    try (unfold x64_stack_region_ok;
         cbn [x64_sx_step_instr sx_sp sx_limit sx_mem];
         split; [lia | exact Hfit]).
  - (* xi_jcc *)
    unfold x64_stack_region_ok.
    destruct (x64_cc_holds cc (z_zf (sx_exec sx)) (z_cf (sx_exec sx))) eqn:E;
      cbn [sx_sp sx_limit sx_mem].
    + split; [lia | exact Hfit].
    + split; [lia | exact Hfit].
  - (* xi_call *)
    destruct Hchoice as [Hcall_sp _].
    unfold x64_stack_region_ok.
    change (sx_sp sx - 8 <= sx_limit sx /\
        sx_limit sx <= List.length
          (write64_le (sx_mem sx) (sx_sp sx - 8)
            (N.of_nat (sx_ip sx +
              List.length (x64_encode (xi_call rel)))))).
    assert (Hle : sx_sp sx <= sx_limit sx)
      by (rewrite <- HspEq; apply Nat.le_add_r).
    assert (Hfit' : sx_sp sx - 8 + 8 <= List.length (sx_mem sx)) by lia.
    split.
    + lia.
    + erewrite write64_le_length; [exact Hfit | exact Hfit'].
  - (* xi_ret *)
    destruct (Nat.eqb (sx_sp sx) (sx_limit sx)) eqn:E.
    + apply Nat.eqb_eq in E.
      destruct (hw_stack st) as [|r rest] eqn:Hstk.
      * unfold x64_stack_region_ok.
        change (sx_sp sx <= sx_limit sx /\
                sx_limit sx <= List.length (sx_mem sx)).
        split; [rewrite E; apply le_n | exact Hfit].
      * pose proof HspEq as HK.
        cbn [List.length Nat.mul Nat.add] in HK.
        rewrite E in HK. lia.
    + assert (Hne : sx_sp sx <> sx_limit sx).
      { intro Heq. rewrite Heq, Nat.eqb_refl in E. discriminate E. }
      destruct (hw_stack st) as [|r rest] eqn:Hstk.
      * pose proof HspEq as HK.
        cbn [List.length Nat.mul Nat.add] in HK.
        assert (Heq : sx_sp sx = sx_limit sx) by lia.
        exfalso. exact (Hne Heq).
      * cbn [List.length] in HspEq.
        unfold x64_stack_region_ok.
        change (sx_sp sx + 8 <= sx_limit sx /\
                sx_limit sx <= List.length (sx_mem sx)).
        split; [lia | exact Hfit].
Qed.

(** ** Bundled certificate of the explicit choices *)

Theorem x64_stack_semantic_choices :
  x64_empty_return_choice = x64_empty_return_halts /\
  x64_stack_bounds_mode = x64_bounds_checked /\
  (forall sx,
     sx_sp sx = sx_limit sx ->
     sx_halted (x64_sx_step_instr xi_ret sx) = true /\
     sx_ip (x64_sx_step_instr xi_ret sx) = sx_ip sx /\
     sx_sp (x64_sx_step_instr xi_ret sx) = sx_sp sx /\
     sx_mem (x64_sx_step_instr xi_ret sx) = sx_mem sx) /\
  (forall sx,
     sx_sp sx <> sx_limit sx ->
     sx_ip (x64_sx_step_instr xi_ret sx) =
       N.to_nat (read64_le (sx_mem sx) (sx_sp sx)) /\
     sx_sp (x64_sx_step_instr xi_ret sx) = sx_sp sx + 8) /\
  (forall bytes sx i rest,
     x64_sx_call_bound bytes sx ->
     x64_decode (skipn (sx_ip sx) bytes) = Some (i, rest) ->
     x64_stack_bounds_choice i (List.length (x64_encode i)) sx) /\
  (forall r sx,
     sx_sp sx < 8 ->
     ~ x64_stack_bounds_choice (xi_call r)
         (List.length (x64_encode (xi_call r))) sx) /\
  (forall i st sx,
     X64StackRel st sx ->
     x64_stack_bounds_choice i (List.length (x64_encode i)) sx ->
     x64_stack_region_ok (x64_sx_step_instr i sx)).
Proof.
  split.
  { reflexivity. }
  split.
  { reflexivity. }
  split.
  { intros sx Hsp.
    destruct (x64_ret_empty_choice_fields sx Hsp) as [Hh [Hip [Hsp' [Hmem _]]]].
    repeat split; assumption. }
  split.
  { intros sx Hne.
    destruct (x64_ret_nonempty_choice_fields sx Hne) as [_ [Hip [Hsp' _]]].
    split; assumption. }
  split.
  { intros bytes sx i rest Hb Hdec.
    apply x64_stack_bounds_choice_of_call_bound with (bytes := bytes) (rest := rest);
      [exact Hb | exact Hdec]. }
  split.
  { intros r sx Hlt. apply x64_call_underflow_outside_contract. exact Hlt. }
  { intros i st sx Hrel Hchoice.
    exact (x64_sx_step_region_preserved i st sx Hrel Hchoice). }
Qed.

Print Assumptions x64_region_from_rel.
Print Assumptions x64_stack_bounds_choice_of_call_bound.
Print Assumptions x64_ret_empty_choice_fields.
Print Assumptions x64_ret_nonempty_choice_fields.
Print Assumptions x64_call_choice_fields.
Print Assumptions x64_call_memory_bounds.
Print Assumptions x64_call_underflow_outside_contract.
Print Assumptions x64_call_return_wrap_outside_contract.
Print Assumptions x64_sx_jcc_frame.
Print Assumptions x64_sx_step_region_preserved.
Print Assumptions x64_stack_semantic_choices.
