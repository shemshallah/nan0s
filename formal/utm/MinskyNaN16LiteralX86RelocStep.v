(** * Single-step hardware refinement for relocated control blocks

    The relocated block at guest [pc] is executed by the pure byte-linear
    hardware machine from the byte offset of [pc].  For a relocated jump
    block, one hardware fetch moves the byte IP to the byte offset of the
    guest's next program counter, leaving the execution state, halted
    flag and return stack unchanged.  This covers unconditional jumps,
    never-taken jumps and all conditional predicate jumps. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86HwBlock MinskyNaN16LiteralX86RelocLayout
  MinskyNaN16LiteralX86RelocProgram.

Open Scope nat_scope.

Lemma x64_encode_single :
  forall i,
    x64_encode_program [i] = x64_encode i.
Proof.
  intro i.
  cbn [x64_encode_program map concat app].
  rewrite app_nil_r. reflexivity.
Qed.

Lemma x64_encode_single_length :
  forall i,
    List.length (x64_encode_program [i]) =
    List.length (x64_encode i).
Proof.
  intro i. rewrite x64_encode_single. reflexivity.
Qed.

Lemma x64_hw_run_one :
  forall bytes st,
    hw_halted st = false ->
    x64_hw_run 1 bytes st = x64_hw_step bytes st.
Proof.
  intros bytes st Hh. cbn [x64_hw_run]. rewrite Hh. reflexivity.
Qed.

Lemma x64_reloc_pjmp_cond :
  forall prog pc p target prefix rest st s,
    p <> pALWAYS ->
    p <> pNEVER ->
    nth_error prog pc = Some (pJMP p target) ->
    f_pc s = pc ->
    List.length prefix = x64_block_offset prog pc ->
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    hw_exec st = f_exec s ->
    (N.of_nat (x64_block_offset prog target) < 2 ^ 32)%N ->
    let bytes :=
      prefix ++ (x64_encode_program
        (x64_reloc_block prog pc (pJMP p target)) ++ rest) in
    let st' := x64_hw_run 1 bytes st in
    hw_ip st' =
      x64_block_offset prog
        (f_pc (x64_full_step_all (pJMP p target) s)) /\
    hw_exec st' = hw_exec st /\
    hw_halted st' = hw_halted st /\
    hw_stack st' = hw_stack st.
Proof.
  intros prog pc p target prefix rest st s HneA HneN Hnth Hpc Hpref
    Hip Hhalt Hexec Hbound.
  assert (Hrel : x64_reloc_block prog pc (pJMP p target) =
      [xi_jcc (x64_cc_of_preg p)
         (N.of_nat (x64_block_offset prog target))]).
  { unfold x64_reloc_block. destruct p; try contradiction; reflexivity. }
  cbn zeta.
  rewrite Hrel, x64_encode_single, (x64_hw_run_one _ st Hhalt).
  destruct (x64_hw_step_jcc_cons rest prefix (x64_cc_of_preg p)
    (N.of_nat (x64_block_offset prog target)) st Hip Hhalt Hbound)
    as [Hsh [Hse [Hss Hip']]].
  split.
  - rewrite Hip'.
    cbn [x64_full_step_all f_pc].
    rewrite Hpc.
    assert (Hcond :
        x64_cc_holds (x64_cc_of_preg p)
          (z_zf (hw_exec st)) (z_cf (hw_exec st)) =
        x86_pred_holds p (z_zf (f_exec s)) (z_cf (f_exec s))).
    { rewrite <- Hexec. apply x64_cc_holds_of_preg; assumption. }
    rewrite <- Hcond.
    destruct (x64_cc_holds (x64_cc_of_preg p)
      (z_zf (hw_exec st)) (z_cf (hw_exec st))) eqn:Ec.
    + rewrite Nat2N.id. reflexivity.
    + rewrite Hip, Hpref.
      rewrite (x64_block_offset_succ prog pc (pJMP p target) Hnth).
      assert (Hlen :
        List.length (x64_encode (xi_jcc (x64_cc_of_preg p)
          (N.of_nat (x64_block_offset prog target)))) =
        List.length (x64_block_bytes (pJMP p target))).
      { rewrite <- x64_encode_single.
        rewrite <- Hrel.
        apply x64_reloc_block_bytes_length. }
      rewrite Hlen. reflexivity.
  - split; [| split; [| exact Hss]].
    + rewrite Hse. reflexivity.
    + rewrite Hsh. exact Hhalt.
Qed.

Lemma x64_reloc_pjmp_step :
  forall prog pc p target prefix rest st s,
    nth_error prog pc = Some (pJMP p target) ->
    f_pc s = pc ->
    List.length prefix = x64_block_offset prog pc ->
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    hw_exec st = f_exec s ->
    (N.of_nat (x64_block_offset prog target) < 2 ^ 32)%N ->
    (N.of_nat (x64_block_offset prog (S pc)) < 2 ^ 32)%N ->
    let bytes :=
      prefix ++ (x64_encode_program
        (x64_reloc_block prog pc (pJMP p target)) ++ rest) in
    let st' := x64_hw_run 1 bytes st in
    hw_ip st' =
      x64_block_offset prog
        (f_pc (x64_full_step_all (pJMP p target) s)) /\
    hw_exec st' = hw_exec st /\
    hw_halted st' = hw_halted st /\
    hw_stack st' = hw_stack st.
Proof.
  intros prog pc p target prefix rest st s Hnth Hpc Hpref Hip Hhalt
    Hexec Ht32 Hn32.
  destruct p.
  - (* pEQ *)
    apply x64_reloc_pjmp_cond.
    { intro H; discriminate H. }
    { intro H; discriminate H. }
    all: assumption.
  - (* pNE *)
    apply x64_reloc_pjmp_cond.
    { intro H; discriminate H. }
    { intro H; discriminate H. }
    all: assumption.
  - (* pLT *)
    apply x64_reloc_pjmp_cond.
    { intro H; discriminate H. }
    { intro H; discriminate H. }
    all: assumption.
  - (* pGE *)
    apply x64_reloc_pjmp_cond.
    { intro H; discriminate H. }
    { intro H; discriminate H. }
    all: assumption.
  - (* pGT *)
    apply x64_reloc_pjmp_cond.
    { intro H; discriminate H. }
    { intro H; discriminate H. }
    all: assumption.
  - (* pLE *)
    apply x64_reloc_pjmp_cond.
    { intro H; discriminate H. }
    { intro H; discriminate H. }
    all: assumption.
  - (* pALWAYS *)
    cbn zeta.
    assert (Hrel : x64_reloc_block prog pc (pJMP pALWAYS target) =
      [xi_jmp (N.of_nat (x64_block_offset prog target))])
      by reflexivity.
    rewrite Hrel, x64_encode_single, (x64_hw_run_one _ st Hhalt).
    rewrite (x64_hw_step_jmp_cons rest prefix
      (N.of_nat (x64_block_offset prog target)) st Hip Hhalt Ht32).
    cbn [x64_full_step_all f_pc x86_pred_holds].
    rewrite Nat2N.id.
    repeat split; reflexivity.
  - (* pNEVER *)
    cbn zeta.
    assert (Hrel : x64_reloc_block prog pc (pJMP pNEVER target) =
      [xi_jmp (N.of_nat (x64_block_offset prog (S pc)))])
      by reflexivity.
    rewrite Hrel, x64_encode_single, (x64_hw_run_one _ st Hhalt).
    rewrite (x64_hw_step_jmp_cons rest prefix
      (N.of_nat (x64_block_offset prog (S pc))) st Hip Hhalt Hn32).
    cbn [x64_full_step_all f_pc x86_pred_holds].
    rewrite Hpc, Nat2N.id.
    repeat split; reflexivity.
Qed.

Print Assumptions x64_encode_single.
Print Assumptions x64_hw_run_one.
Print Assumptions x64_reloc_pjmp_cond.
Print Assumptions x64_reloc_pjmp_step.
