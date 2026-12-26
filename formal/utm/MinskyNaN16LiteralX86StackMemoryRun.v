(** * Lifting concrete stack-memory semantics to byte-linear runs

    [x64_sx_hw_step] fetches instructions from the same flat byte stream
    as [x64_hw_step] and executes them with concrete stack memory.
    Under [X64StackRel] and one explicit per-call bound, every fetched
    step preserves the relation to the abstract hardware machine.
    [x64_sx_run_ok_bool] checks the per-step bounds, and
    [x64_sx_hw_run_rel] lifts the correspondence to an arbitrary fuel.
    A concrete call/return program is run through both machines, and the
    concrete stack memory is checked to hold the pushed return IP 14. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86StackMemory.

Open Scope nat_scope.

(** ** Byte-fetched concrete stack-machine execution *)

Definition x64_sx_call_bound
    (bytes : list N) (sx : X64StackState) : Prop :=
  match x64_decode (skipn (sx_ip sx) bytes) with
  | Some (xi_call r, _) =>
      8 <= sx_sp sx /\
      (N.of_nat (sx_ip sx + List.length (x64_encode (xi_call r)))
        < 2 ^ 64)%N
  | _ => True
  end.

Definition x64_sx_call_bound_bool
    (bytes : list N) (sx : X64StackState) : bool :=
  match x64_decode (skipn (sx_ip sx) bytes) with
  | Some (xi_call r, _) =>
      Nat.leb 8 (sx_sp sx) &&
      N.ltb (N.of_nat (sx_ip sx + List.length (x64_encode (xi_call r))))
        (2 ^ 64)%N
  | _ => true
  end.

Lemma x64_sx_call_bound_bool_sound :
  forall bytes sx,
    x64_sx_call_bound_bool bytes sx = true ->
    x64_sx_call_bound bytes sx.
Proof.
  intros bytes sx H.
  unfold x64_sx_call_bound_bool, x64_sx_call_bound in *.
  destruct (x64_decode (skipn (sx_ip sx) bytes)) as [[i rest]|] eqn:E.
  - destruct i; cbn in *; try exact I.
    apply andb_true_iff in H. destruct H as [Hle Hlt].
    split; [apply Nat.leb_le; exact Hle | apply N.ltb_lt; exact Hlt].
  - cbn in *. exact I.
Qed.

Definition x64_sx_hw_step
    (bytes : list N) (sx : X64StackState) : X64StackState :=
  if sx_halted sx then sx
  else
    match x64_decode (skipn (sx_ip sx) bytes) with
    | Some (i, _) => x64_sx_step_instr i sx
    | None => sx
    end.

Fixpoint x64_sx_hw_run
    (fuel : nat) (bytes : list N) (sx : X64StackState) : X64StackState :=
  match fuel with
  | O => sx
  | S f =>
      if sx_halted sx then sx
      else x64_sx_hw_run f bytes (x64_sx_hw_step bytes sx)
  end.

Lemma x64_sx_hw_step_rel :
  forall bytes h sx,
    X64StackRel h sx ->
    x64_sx_call_bound bytes sx ->
    X64StackRel (x64_hw_step bytes h) (x64_sx_hw_step bytes sx).
Proof.
  intros bytes h sx Hrel Hbound.
  pose proof Hrel as HrelKeep.
  destruct Hrel as [He Hi Hh Hs].
  unfold x64_hw_step, x64_sx_hw_step.
  assert (Hh' : hw_halted h = sx_halted sx) by (symmetry; exact Hh).
  rewrite Hh'.
  destruct (sx_halted sx) eqn:Ehs.
  - exact HrelKeep.
  - destruct (x64_decode (skipn (sx_ip sx) bytes))
      as [[i rest]|] eqn:Ed.
    + assert (Hdec : x64_decode (skipn (hw_ip h) bytes) = Some (i, rest)).
      { rewrite <- Hi. exact Ed. }
      rewrite Hdec. cbn iota.
      apply x64_sx_step_instr_rel.
      * exact HrelKeep.
      * unfold x64_sx_call_bound in Hbound. rewrite Ed in Hbound.
        destruct i; cbn in Hbound |- *; try exact I; exact Hbound.
    + assert (Hnone : x64_decode (skipn (hw_ip h) bytes) = None).
      { rewrite <- Hi. exact Ed. }
      rewrite Hnone. exact HrelKeep.
Qed.

(** ** Fuel-indexed run bounds and full run refinement *)

Fixpoint x64_sx_run_ok
    (fuel : nat) (bytes : list N)
    (h : X64HwState) (sx : X64StackState) : Prop :=
  match fuel with
  | O => True
  | S f =>
      if sx_halted sx then True
      else x64_sx_call_bound bytes sx /\
           x64_sx_run_ok f bytes
             (x64_hw_step bytes h) (x64_sx_hw_step bytes sx)
  end.

Fixpoint x64_sx_run_ok_bool
    (fuel : nat) (bytes : list N)
    (h : X64HwState) (sx : X64StackState) : bool :=
  match fuel with
  | O => true
  | S f =>
      if sx_halted sx then true
      else x64_sx_call_bound_bool bytes sx &&
           x64_sx_run_ok_bool f bytes
             (x64_hw_step bytes h) (x64_sx_hw_step bytes sx)
  end.

Lemma x64_sx_run_ok_bool_sound :
  forall fuel bytes h sx,
    x64_sx_run_ok_bool fuel bytes h sx = true ->
    x64_sx_run_ok fuel bytes h sx.
Proof.
  induction fuel as [|f IH]; intros bytes h sx H.
  - cbn [x64_sx_run_ok_bool x64_sx_run_ok]. exact I.
  - cbn [x64_sx_run_ok_bool x64_sx_run_ok] in *.
    destruct (sx_halted sx) eqn:Ehs.
    + exact I.
    + apply andb_true_iff in H. destruct H as [Hb Hrec].
      split.
      * apply x64_sx_call_bound_bool_sound. exact Hb.
      * apply IH. exact Hrec.
Qed.

Lemma x64_sx_hw_run_rel :
  forall fuel bytes h sx,
    X64StackRel h sx ->
    x64_sx_run_ok fuel bytes h sx ->
    X64StackRel (x64_hw_run fuel bytes h)
      (x64_sx_hw_run fuel bytes sx).
Proof.
  induction fuel as [|f IH]; intros bytes h sx Hrel Hok.
  - cbn [x64_hw_run x64_sx_hw_run]. exact Hrel.
  - pose proof Hrel as HrelKeep.
    destruct Hrel as [He Hi Hh Hs].
    cbn [x64_sx_hw_run x64_hw_run].
    assert (Hh' : hw_halted h = sx_halted sx) by (symmetry; exact Hh).
    rewrite Hh'.
    destruct (sx_halted sx) eqn:Ehs.
    + exact HrelKeep.
    + cbn [x64_sx_run_ok] in Hok.
      rewrite Ehs in Hok. cbn iota in Hok.
      destruct Hok as [Hbound HokTail].
      apply IH with (bytes := bytes).
      * apply x64_sx_hw_step_rel; [exact HrelKeep | exact Hbound].
      * exact HokTail.
Qed.

(** ** Concrete call/return byte run *)

Definition x64_sx_hw_init : X64StackState :=
  {| sx_exec := hw_exec x64_hw_init;
     sx_ip := 0;
     sx_mem := repeat 0%N 64;
     sx_sp := 64;
     sx_limit := 64;
     sx_halted := false |}.

Lemma x64_sx_hw_init_rel :
  X64StackRel x64_hw_init x64_sx_hw_init.
Proof.
  constructor.
  - cbn [x64_sx_hw_init x64_hw_init sx_exec hw_exec]. reflexivity.
  - cbn [x64_sx_hw_init x64_hw_init sx_ip hw_ip]. reflexivity.
  - cbn [x64_sx_hw_init x64_hw_init sx_halted hw_halted]. reflexivity.
  - apply x64_stack_mem_rep_empty.
    + cbn [x64_sx_hw_init sx_sp sx_limit]. reflexivity.
    + cbn [x64_sx_hw_init sx_mem]. vm_compute. exact (le_n 64).
Qed.

Lemma x64_sx_hw_call_ok_bool :
  x64_sx_run_ok_bool 5 hw_call_bytes x64_hw_init x64_sx_hw_init = true.
Proof. vm_compute. reflexivity. Qed.

Lemma x64_sx_hw_call_final_spec :
  sx_ip (x64_sx_hw_run 5 hw_call_bytes x64_sx_hw_init) = 14 /\
  sx_sp (x64_sx_hw_run 5 hw_call_bytes x64_sx_hw_init) = 64 /\
  sx_halted (x64_sx_hw_run 5 hw_call_bytes x64_sx_hw_init) = true /\
  read64_le (sx_mem (x64_sx_hw_run 5 hw_call_bytes x64_sx_hw_init)) 56 =
    14%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Theorem x64_sx_hw_call_run_rel :
  X64StackRel hw_call_final
    (x64_sx_hw_run 5 hw_call_bytes x64_sx_hw_init) /\
  sx_ip (x64_sx_hw_run 5 hw_call_bytes x64_sx_hw_init) = 14 /\
  sx_sp (x64_sx_hw_run 5 hw_call_bytes x64_sx_hw_init) = 64 /\
  sx_halted (x64_sx_hw_run 5 hw_call_bytes x64_sx_hw_init) = true /\
  read64_le (sx_mem (x64_sx_hw_run 5 hw_call_bytes x64_sx_hw_init)) 56 =
    14%N.
Proof.
  split.
  { unfold hw_call_final.
    apply x64_sx_hw_run_rel with (bytes := hw_call_bytes).
    - exact x64_sx_hw_init_rel.
    - apply x64_sx_run_ok_bool_sound. exact x64_sx_hw_call_ok_bool. }
  exact x64_sx_hw_call_final_spec.
Qed.

Print Assumptions x64_sx_call_bound_bool_sound.
Print Assumptions x64_sx_hw_step_rel.
Print Assumptions x64_sx_run_ok_bool_sound.
Print Assumptions x64_sx_hw_run_rel.
Print Assumptions x64_sx_hw_init_rel.
Print Assumptions x64_sx_hw_call_ok_bool.
Print Assumptions x64_sx_hw_call_final_spec.
Print Assumptions x64_sx_hw_call_run_rel.
