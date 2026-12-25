(** * Grounding the byte-linear hardware stack in actual stack memory

    [X64HwState] models CALL/RET with an abstract list [hw_stack] of
    return byte offsets.  This module defines a concrete byte-addressed
    stack memory [ByteMem] with a stack pointer [sx_sp] and limit
    [sx_limit].  CALL pushes the return IP as an eight-byte little-endian
    word at [sp-8] and decrements the stack pointer; RET reads the top
    word at [sp] and increments the pointer (or halts on an empty stack).

    [X64StackRel] relates the abstract hardware state to this concrete
    stack-memory state.  [x64_sx_step_instr_rel] proves every
    instruction step preserves the relation, with explicit 8-byte
    address and 64-bit return-address bounds for CALL.  A concrete
    call/return example verifies the pushed word and stack pointer. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ByteControl.

Open Scope nat_scope.

(** ** Helper facts about stack-memory byte operations *)

Lemma land_ones64_id :
  forall w,
    (w < 2 ^ 64)%N ->
    N.land w (N.ones 64) = w.
Proof.
  intros w Hw.
  rewrite N.land_ones.
  apply N.mod_small. exact Hw.
Qed.

Lemma skipn_skipn_local :
  forall (A : Type) (l : list A) (m n : nat),
    skipn n (skipn m l) = skipn (m + n) l.
Proof.
  intros A l.
  induction l as [|x xs IH]; intros m n.
  - destruct n; destruct m; reflexivity.
  - destruct m as [|m].
    + cbn [skipn]. replace (0 + n) with n by lia. reflexivity.
    + cbn [skipn]. apply IH.
Qed.

Lemma write64_le_length :
  forall bs addr w,
    addr + 8 <= List.length bs ->
    List.length (write64_le bs addr w) = List.length bs.
Proof.
  intros bs addr w Hle.
  assert (Hfirst : List.length (firstn addr bs) = addr).
  { apply firstn_length_le_local. lia. }
  unfold write64_le.
  repeat rewrite List.length_app.
  rewrite Hfirst, pack_word_le_length, length_skipn.
  lia.
Qed.

Lemma read64_le_write64_le_ge :
  forall bs addr w b,
    addr + 8 <= List.length bs ->
    addr + 8 <= b ->
    read64_le (write64_le bs addr w) b = read64_le bs b.
Proof.
  intros bs addr w b Hfit Hge.
  assert (Hfirst : List.length (firstn addr bs) = addr).
  { apply firstn_length_le_local. lia. }
  assert (Hcond1 : List.length (firstn addr bs) <= b) by lia.
  unfold read64_le, write64_le.
  rewrite (skipn_app_ge (firstn addr bs)
    (pack_word_le w ++ skipn (addr + 8) bs) b Hcond1).
  replace (b - List.length (firstn addr bs)) with (b - addr) by lia.
  assert (Hcond2 : List.length (pack_word_le w) <= b - addr).
  { rewrite pack_word_le_length. lia. }
  rewrite (skipn_app_ge (pack_word_le w)
    (skipn (addr + 8) bs) (b - addr) Hcond2).
  replace (b - addr - List.length (pack_word_le w))
    with (b - (addr + 8)) by (rewrite pack_word_le_length; lia).
  rewrite skipn_skipn_local.
  replace (addr + 8 + (b - (addr + 8))) with b by lia.
  reflexivity.
Qed.

(** ** Concrete stack-memory state *)

Record X64StackState := {
  sx_exec : X64ExecState;
  sx_ip : nat;
  sx_mem : ByteMem;
  sx_sp : nat;
  sx_limit : nat;
  sx_halted : bool
}.

Record X64StackMemRep
    (stk : list nat) (m : ByteMem) (sp limit : nat) : Prop := {
  smr_bounds : sp + 8 * List.length stk = limit;
  smr_fit : limit <= List.length m;
  smr_load : forall i,
    i < List.length stk ->
    read64_le m (sp + 8 * i) = N.of_nat (nth i stk 0)
}.

Lemma x64_stack_mem_rep_empty :
  forall m sp limit,
    sp = limit ->
    limit <= List.length m ->
    X64StackMemRep [] m sp limit.
Proof.
  intros m sp limit Hsp Hfit.
  constructor.
  - cbn [List.length Nat.mul Nat.add]. lia.
  - exact Hfit.
  - intros i Hi. cbn [List.length] in Hi. lia.
Qed.

Lemma x64_stack_mem_rep_push :
  forall stk m sp limit ret,
    X64StackMemRep stk m sp limit ->
    8 <= sp ->
    (N.of_nat ret < 2 ^ 64)%N ->
    X64StackMemRep (ret :: stk)
      (write64_le m (sp - 8) (N.of_nat ret))
      (sp - 8) limit.
Proof.
  intros stk m sp limit ret Hrep Hsp Hret.
  destruct Hrep as [HspEq Hfit Hload].
  constructor.
  - cbn [List.length].
    replace (8 * S (List.length stk))
      with (8 + 8 * List.length stk) by lia.
    lia.
  - assert (Hcond : (sp - 8) + 8 <= List.length m) by lia.
    rewrite (write64_le_length m (sp - 8) (N.of_nat ret) Hcond).
    exact Hfit.
  - intros i Hi.
    destruct i as [|j].
    + cbn [nth].
      replace (sp - 8 + 8 * 0) with (sp - 8) by lia.
      assert (Htop : (sp - 8) + 8 <= List.length m) by lia.
      rewrite (read64_le_write64_le m (sp - 8) (N.of_nat ret) Htop).
      rewrite land_ones64_id; [reflexivity | exact Hret].
    + cbn [nth List.length] in Hi.
      replace (sp - 8 + 8 * S j) with (sp + 8 * j) by lia.
      assert (Hfit' : (sp - 8) + 8 <= List.length m) by lia.
      assert (Hge' : (sp - 8) + 8 <= sp + 8 * j) by lia.
      rewrite (read64_le_write64_le_ge m (sp - 8) (N.of_nat ret)
        (sp + 8 * j) Hfit' Hge').
      apply Hload. lia.
Qed.

Lemma x64_stack_mem_rep_pop :
  forall ret stk m sp limit,
    X64StackMemRep (ret :: stk) m sp limit ->
    X64StackMemRep stk m (sp + 8) limit /\
    read64_le m sp = N.of_nat ret.
Proof.
  intros ret stk m sp limit Hrep.
  destruct Hrep as [HspEq Hfit Hload].
  split.
  - constructor.
    + cbn [List.length] in HspEq. lia.
    + exact Hfit.
    + intros i Hi.
      pose proof (Hload (S i) ltac:(cbn [List.length]; lia)) as Hsi.
      cbn [nth] in Hsi.
      replace (sp + 8 + 8 * i) with (sp + 8 * S i) by lia.
      exact Hsi.
  - pose proof (Hload 0 ltac:(cbn [List.length]; lia)) as H0.
    cbn [nth] in H0.
    replace (sp + 8 * 0) with sp in H0 by lia.
    exact H0.
Qed.

(** ** Concrete stack-memory instruction step *)

Definition x64_sx_step_instr
    (i : X64Instr) (st : X64StackState) : X64StackState :=
  let len := List.length (x64_encode i) in
  match i with
  | xi_jmp r =>
      {| sx_exec := sx_exec st;
         sx_ip := N.to_nat r;
         sx_mem := sx_mem st;
         sx_sp := sx_sp st;
         sx_limit := sx_limit st;
         sx_halted := sx_halted st |}
  | xi_jcc cc r =>
      if x64_cc_holds cc
           (z_zf (sx_exec st)) (z_cf (sx_exec st))
      then
        {| sx_exec := sx_exec st;
           sx_ip := N.to_nat r;
           sx_mem := sx_mem st;
           sx_sp := sx_sp st;
           sx_limit := sx_limit st;
           sx_halted := sx_halted st |}
      else
        {| sx_exec := sx_exec st;
           sx_ip := sx_ip st + len;
           sx_mem := sx_mem st;
           sx_sp := sx_sp st;
           sx_limit := sx_limit st;
           sx_halted := sx_halted st |}
  | xi_call r =>
      {| sx_exec := sx_exec st;
         sx_ip := N.to_nat r;
         sx_mem := write64_le (sx_mem st) (sx_sp st - 8)
                     (N.of_nat (sx_ip st + len));
         sx_sp := sx_sp st - 8;
         sx_limit := sx_limit st;
         sx_halted := sx_halted st |}
  | xi_ret =>
      if Nat.eqb (sx_sp st) (sx_limit st) then
        {| sx_exec := sx_exec st;
           sx_ip := sx_ip st;
           sx_mem := sx_mem st;
           sx_sp := sx_sp st;
           sx_limit := sx_limit st;
           sx_halted := true |}
      else
        {| sx_exec := sx_exec st;
           sx_ip := N.to_nat (read64_le (sx_mem st) (sx_sp st));
           sx_mem := sx_mem st;
           sx_sp := sx_sp st + 8;
           sx_limit := sx_limit st;
           sx_halted := sx_halted st |}
  | xi_halt =>
      {| sx_exec := sx_exec st;
         sx_ip := sx_ip st;
         sx_mem := sx_mem st;
         sx_sp := sx_sp st;
         sx_limit := sx_limit st;
         sx_halted := true |}
  | _ =>
      {| sx_exec := x64_exec_instr i (sx_exec st);
         sx_ip := sx_ip st + len;
         sx_mem := sx_mem st;
         sx_sp := sx_sp st;
         sx_limit := sx_limit st;
         sx_halted := sx_halted st |}
  end.

Record X64StackRel (st : X64HwState) (sx : X64StackState) : Prop := {
  sxr_exec : sx_exec sx = hw_exec st;
  sxr_ip : sx_ip sx = hw_ip st;
  sxr_halted : sx_halted sx = hw_halted st;
  sxr_stack : X64StackMemRep (hw_stack st) (sx_mem sx) (sx_sp sx) (sx_limit sx)
}.

Lemma x64_sx_step_instr_rel :
  forall i st sx,
    X64StackRel st sx ->
    (match i with
     | xi_call _ =>
         8 <= sx_sp sx /\
         (N.of_nat (sx_ip sx + List.length (x64_encode i)) < 2 ^ 64)%N
     | _ => True
     end) ->
    X64StackRel (x64_hw_step_instr i (hw_ip st) st)
                (x64_sx_step_instr i sx).
Proof.
  intros i st sx Hrel Hside.
  destruct Hrel as [He Hi Hh Hs].
  destruct i; cbn [x64_sx_step_instr x64_hw_step_instr].
  all: try solve [
    constructor;
    [ cbn; try rewrite He; reflexivity
    | cbn; try rewrite Hi; reflexivity
    | cbn; try rewrite Hh; reflexivity
    | exact Hs ] ].
  - (* xi_jcc *)
    constructor.
    + cbn [sx_exec hw_exec].
      rewrite He.
      destruct (x64_cc_holds cc (z_zf (hw_exec st)) (z_cf (hw_exec st)));
        reflexivity.
    + cbn [sx_ip hw_ip].
      rewrite He.
      destruct (x64_cc_holds cc (z_zf (hw_exec st)) (z_cf (hw_exec st)));
        [reflexivity | rewrite Hi; reflexivity].
    + cbn [sx_halted hw_halted].
      rewrite He, Hh.
      destruct (x64_cc_holds cc (z_zf (hw_exec st)) (z_cf (hw_exec st)));
        reflexivity.
    + cbn [hw_stack sx_mem sx_sp sx_limit hw_exec sx_exec].
      rewrite He.
      destruct (x64_cc_holds cc (z_zf (hw_exec st)) (z_cf (hw_exec st)));
        exact Hs.
  - (* xi_call *)
    destruct Hside as [Hsp Hret].
    constructor.
    + cbn; try rewrite He; reflexivity.
    + cbn; reflexivity.
    + cbn; try rewrite Hh; reflexivity.
    + cbn [sx_mem sx_sp sx_limit hw_stack].
      replace (hw_ip st + List.length (x64_encode (xi_call rel)))
        with (sx_ip sx + List.length (x64_encode (xi_call rel)))
        by lia.
      apply x64_stack_mem_rep_push; assumption.
  - (* xi_ret *)
    destruct (hw_stack st) as [|ret rest] eqn:Hstk.
    + rewrite Hstk in Hs.
      assert (HspEq : sx_sp sx = sx_limit sx).
      { pose proof Hs as Hs'.
        destruct Hs' as [HspEq' Hfit' Hload'].
        cbn [List.length Nat.mul Nat.add] in HspEq'. lia. }
      assert (Heqb : Nat.eqb (sx_sp sx) (sx_limit sx) = true).
      { apply Nat.eqb_eq. exact HspEq. }
      rewrite Heqb. cbn iota.
      constructor.
      * cbn; try rewrite He; reflexivity.
      * cbn; try rewrite Hi; reflexivity.
      * cbn; reflexivity.
      * exact Hs.
    + rewrite Hstk in Hs.
      destruct (x64_stack_mem_rep_pop ret rest (sx_mem sx)
        (sx_sp sx) (sx_limit sx) Hs) as [HsRest Htop].
      assert (Hneq : Nat.eqb (sx_sp sx) (sx_limit sx) = false).
      { apply Nat.eqb_neq. pose proof Hs as Hs'.
        destruct Hs' as [HspEq' Hfit' Hload'].
        cbn [List.length] in HspEq'. lia. }
      rewrite Hneq. cbn iota.
      constructor.
      * cbn; try rewrite He; reflexivity.
      * cbn [sx_ip hw_ip]. rewrite Htop, Nat2N.id. reflexivity.
      * cbn; try rewrite Hh; reflexivity.
      * exact HsRest.
Qed.

(** ** Concrete call/return stack-memory check *)

Definition x64_sx_example_init : X64StackState :=
  {| sx_exec := hw_exec x64_hw_init;
     sx_ip := 0;
     sx_mem := repeat 0%N 64;
     sx_sp := 64;
     sx_limit := 64;
     sx_halted := false |}.

Definition x64_sx_example_call : X64StackState :=
  x64_sx_step_instr (xi_call 18%N) x64_sx_example_init.

Definition x64_sx_example_return : X64StackState :=
  x64_sx_step_instr xi_ret x64_sx_example_call.

Lemma x64_sx_example_spec :
  sx_ip x64_sx_example_call = 18 /\
  sx_sp x64_sx_example_call = 56 /\
  read64_le (sx_mem x64_sx_example_call) 56 = 5%N /\
  sx_ip x64_sx_example_return = 5 /\
  sx_sp x64_sx_example_return = 64 /\
  sx_halted x64_sx_example_return = false.
Proof. vm_compute. repeat split; reflexivity. Qed.

Print Assumptions land_ones64_id.
Print Assumptions write64_le_length.
Print Assumptions read64_le_write64_le_ge.
Print Assumptions x64_stack_mem_rep_push.
Print Assumptions x64_stack_mem_rep_pop.
Print Assumptions x64_sx_step_instr_rel.
Print Assumptions x64_sx_example_spec.
