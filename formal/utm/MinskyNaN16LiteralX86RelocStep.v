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
  MinskyNaN16LiteralX86RelocProgram MinskyNaN16LiteralX86IpStep.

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
    + exact Hse.
    + exact Hsh.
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


Definition x64_nonctlP (ins : InstrP) : Prop :=
  match ins with
  | pJMP _ _ | pCALL _ | pRET | pRETP _ | pHALT => False
  | _ => True
  end.

Lemma x64_reloc_block_nonctl :
  forall prog pc ins,
    x64_nonctlP ins ->
    x64_reloc_block prog pc ins = x64_block ins.
Proof.
  intros prog pc ins H.
  destruct ins; cbn [x64_nonctlP x64_reloc_block] in *;
    try contradiction; reflexivity.
Qed.

Lemma x64_block_no_ctl_of_nonctl :
  forall ins,
    x64_nonctlP ins -> Forall x64_no_ctl_instr (x64_block ins).
Proof.
  intros ins H.
  destruct ins; cbn [x64_nonctlP x64_block] in *; try contradiction;
    repeat match goal with
    | |- Forall _ (_ :: _) => constructor
    | |- Forall _ [] => constructor
    | |- x64_no_ctl_instr _ => cbn [x64_no_ctl_instr]; exact I
    end.
Qed.

Lemma x64_no_call_of_nonctl :
  forall ins, x64_nonctlP ins -> x64_no_call ins.
Proof.
  intros ins H.
  destruct ins; cbn [x64_nonctlP x64_no_call] in *;
    try contradiction; exact I.
Qed.

Lemma x64_full_step_all_nonctl_pc :
  forall ins s,
    x64_nonctlP ins ->
    f_pc (x64_full_step_all ins s) = S (f_pc s).
Proof.
  intros ins s H.
  destruct ins; cbn [x64_nonctlP x64_full_step_all x64_full_step f_pc] in *;
    try contradiction; reflexivity.
Qed.

Lemma x64_reloc_nonctl_step :
  forall prog pc ins prefix rest st s,
    x64_nonctlP ins ->
    nth_error prog pc = Some ins ->
    f_pc s = pc ->
    List.length prefix = x64_block_offset prog pc ->
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    hw_exec st = f_exec s ->
    x64_block_wf ins ->
    let bytes :=
      prefix ++ (x64_encode_program (x64_reloc_block prog pc ins) ++ rest) in
    let st' := x64_hw_run (List.length (x64_block ins)) bytes st in
    hw_ip st' = x64_block_offset prog (f_pc (x64_full_step_all ins s)) /\
    hw_exec st' = f_exec (x64_full_step_all ins s) /\
    hw_halted st' = hw_halted st /\
    hw_stack st' = hw_stack st.
Proof.
  intros prog pc ins prefix rest st s Hnc Hnth Hpc Hpref Hip Hhalt
    Hexec Hwf.
  cbn zeta.
  rewrite (x64_reloc_block_nonctl prog pc ins Hnc).
  fold (x64_block_bytes ins).
  rewrite (x64_hw_block_exec_nonctl ins prefix rest st Hip
    (x64_block_no_ctl_of_nonctl ins Hnc) Hwf Hhalt).
  cbn [hw_ip hw_exec hw_halted hw_stack].
  split.
  { rewrite (x64_full_step_all_nonctl_pc ins s Hnc), Hpc.
    rewrite (x64_block_offset_succ prog pc ins Hnth).
    rewrite <- Hpref. reflexivity. }
  split.
  { rewrite Hexec.
    symmetry.
    apply x64_full_step_f_exec_eq_block_exec.
    apply x64_no_call_of_nonctl. exact Hnc. }
  split; [reflexivity | reflexivity].
Qed.

Lemma x64_reloc_phalt_step :
  forall prog pc prefix rest st s,
    nth_error prog pc = Some pHALT ->
    f_pc s = pc ->
    List.length prefix = x64_block_offset prog pc ->
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    hw_exec st = f_exec s ->
    let bytes :=
      prefix ++ (x64_encode_program
        (x64_reloc_block prog pc pHALT) ++ rest) in
    let st' := x64_hw_run 1 bytes st in
    hw_ip st' = x64_block_offset prog
      (f_pc (x64_full_step_all pHALT s)) /\
    hw_exec st' = f_exec (x64_full_step_all pHALT s) /\
    hw_halted st' = true /\
    hw_stack st' = hw_stack st.
Proof.
  intros prog pc prefix rest st s Hnth Hpc Hpref Hip Hhalt Hexec.
  cbn zeta.
  assert (Hrel : x64_reloc_block prog pc pHALT = [xi_halt]) by reflexivity.
  rewrite Hrel, x64_encode_single, (x64_hw_run_one _ st Hhalt).
  rewrite (x64_hw_step_halt_cons rest prefix st Hip Hhalt).
  cbn [x64_full_step_all f_pc f_exec].
  split.
  { rewrite Hip, Hpref, Hpc. reflexivity. }
  split.
  { exact Hexec. }
  split; reflexivity.
Qed.

Lemma x64_reloc_pcall_step :
  forall prog pc target prefix rest st s,
    nth_error prog pc = Some (pCALL target) ->
    f_pc s = pc ->
    List.length prefix = x64_block_offset prog pc ->
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    hw_exec st = f_exec s ->
    (N.of_nat (x64_block_offset prog target) < 2 ^ 32)%N ->
    let bytes :=
      prefix ++ (x64_encode_program
        (x64_reloc_block prog pc (pCALL target)) ++ rest) in
    let st' := x64_hw_run 1 bytes st in
    hw_ip st' = x64_block_offset prog
      (f_pc (x64_full_step_all (pCALL target) s)) /\
    hw_exec st' = hw_exec st /\
    hw_halted st' = hw_halted st /\
    hw_stack st' = x64_block_offset prog (S pc) :: hw_stack st.
Proof.
  intros prog pc target prefix rest st s Hnth Hpc Hpref Hip Hhalt
    Hexec Hbound.
  cbn zeta.
  assert (Hrel : x64_reloc_block prog pc (pCALL target) =
      [xi_call (N.of_nat (x64_block_offset prog target))])
    by reflexivity.
  rewrite Hrel, x64_encode_single, (x64_hw_run_one _ st Hhalt).
  rewrite (x64_hw_step_call_cons rest prefix
    (N.of_nat (x64_block_offset prog target)) st Hip Hhalt Hbound).
  cbn [x64_full_step_all f_pc hw_ip hw_exec hw_halted hw_stack].
  split.
  { rewrite Nat2N.id. reflexivity. }
  split.
  { reflexivity. }
  split.
  { reflexivity. }
  { rewrite Hip, Hpref.
    rewrite (x64_block_offset_succ prog pc (pCALL target) Hnth).
    assert (Hlen :
      List.length (x64_encode (xi_call
        (N.of_nat (x64_block_offset prog target)))) =
      List.length (x64_block_bytes (pCALL target))).
    { rewrite <- x64_encode_single.
      rewrite <- Hrel.
      apply x64_reloc_block_bytes_length. }
    rewrite Hlen. reflexivity. }
Qed.

Lemma x64_reloc_pret_step :
  forall prog pc prefix rest st s restk,
    nth_error prog pc = Some pRET ->
    f_pc s = pc ->
    List.length prefix = x64_block_offset prog pc ->
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    hw_exec st = f_exec s ->
    hw_stack st =
      x64_block_offset prog
        (N.to_nat (z_mem (f_exec s) (x64_slot 15))) :: restk ->
    let bytes :=
      prefix ++ (x64_encode_program
        (x64_reloc_block prog pc pRET) ++ rest) in
    let st' := x64_hw_run 1 bytes st in
    hw_ip st' = x64_block_offset prog
      (f_pc (x64_full_step_all pRET s)) /\
    hw_exec st' = hw_exec st /\
    hw_halted st' = hw_halted st /\
    hw_stack st' = restk.
Proof.
  intros prog pc prefix rest st s restk Hnth Hpc Hpref Hip Hhalt
    Hexec Hstack.
  cbn zeta.
  assert (Hrel : x64_reloc_block prog pc pRET = [xi_ret]) by reflexivity.
  rewrite Hrel, x64_encode_single, (x64_hw_run_one _ st Hhalt).
  pose proof (x64_hw_step_ret_cons rest prefix st Hip Hhalt) as Hstep.
  rewrite Hstack in Hstep.
  cbn iota in Hstep.
  destruct Hstep as [Hsh [Hip' Hss]].
  assert (Hexec' : hw_exec (x64_hw_step
      (prefix ++ (x64_encode xi_ret ++ rest)) st) = hw_exec st).
  { rewrite (x64_hw_step_cons xi_ret rest prefix st Hip Hhalt I).
    cbn [x64_hw_step_instr].
    rewrite Hstack. reflexivity. }
  split.
  { rewrite Hip'. cbn [x64_full_step_all f_pc]. reflexivity. }
  split.
  { exact Hexec'. }
  split.
  { exact Hsh. }
  { exact Hss. }
Qed.

Lemma x64_list_mid_assoc :
  forall (A : Type) (a b c d : list A),
    a ++ ((b ++ c) ++ d) = (a ++ b) ++ (c ++ d).
Proof.
  intros A a b c d.
  rewrite <- (app_assoc a b (c ++ d)).
  rewrite <- (app_assoc b c d).
  reflexivity.
Qed.

Lemma x64_encode_pair :
  forall i j,
    x64_encode_program [i; j] = x64_encode i ++ x64_encode j.
Proof.
  intros i j.
  change (x64_encode_program ([i] ++ [j]) = x64_encode i ++ x64_encode j).
  rewrite x64_encode_program_app, !x64_encode_single.
  reflexivity.
Qed.

Lemma x64_hw_run_two :
  forall bytes st,
    hw_halted st = false ->
    hw_halted (x64_hw_step bytes st) = false ->
    x64_hw_run 2 bytes st =
    x64_hw_step bytes (x64_hw_step bytes st).
Proof.
  intros bytes st H1 H2.
  cbn [x64_hw_run]. rewrite H1.
  cbn [x64_hw_run]. rewrite H2. reflexivity.
Qed.

Lemma x64_hw_run_jcc_ret_fallthrough :
  forall cc r tail prefix st ret_addr restk,
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    (r < 2 ^ 32)%N ->
    x64_cc_holds cc (z_zf (hw_exec st)) (z_cf (hw_exec st)) = false ->
    hw_stack st = ret_addr :: restk ->
    x64_hw_run 2
      ((prefix ++ x64_encode (xi_jcc cc r)) ++
       (x64_encode xi_ret ++ tail)) st =
    {| hw_exec := hw_exec st;
       hw_ip := ret_addr;
       hw_stack := restk;
       hw_halted := hw_halted st |}.
Proof.
  intros cc r tail prefix st ret_addr restk Hip Hhalt Hbound Hcond Hstack.
  pose proof (x64_hw_step_jcc_cons (x64_encode xi_ret ++ tail)
    prefix cc r st Hip Hhalt Hbound) as Hj.
  rewrite app_assoc in Hj.
  destruct Hj as [Hjh [Hje [Hjs Hji]]].
  rewrite Hcond in Hji. cbn iota in Hji.
  assert (Hstep1 : x64_hw_step
      ((prefix ++ x64_encode (xi_jcc cc r)) ++
       (x64_encode xi_ret ++ tail)) st =
      {| hw_exec := hw_exec st;
         hw_ip := hw_ip st + List.length (x64_encode (xi_jcc cc r));
         hw_stack := hw_stack st;
         hw_halted := hw_halted st |}).
  { destruct (x64_hw_step
      ((prefix ++ x64_encode (xi_jcc cc r)) ++
       (x64_encode xi_ret ++ tail)) st) as [ex ip stk hlt] eqn:E.
    rewrite E in Hjh, Hje, Hjs, Hji.
    cbn [hw_exec hw_ip hw_stack hw_halted] in Hjh, Hje, Hjs, Hji.
    subst ex. subst ip. subst stk. subst hlt.
    exact E. }
  assert (Hip2 : hw_ip (x64_hw_step
      ((prefix ++ x64_encode (xi_jcc cc r)) ++
       (x64_encode xi_ret ++ tail)) st) =
      List.length (prefix ++ x64_encode (xi_jcc cc r))).
  { rewrite Hstep1. cbn [hw_ip].
    rewrite Hip, List.length_app. reflexivity. }
  assert (Hhalt2 : hw_halted (x64_hw_step
      ((prefix ++ x64_encode (xi_jcc cc r)) ++
       (x64_encode xi_ret ++ tail)) st) = false).
  { rewrite Hstep1. cbn [hw_halted]. exact Hhalt. }
  assert (Hstack2 : hw_stack (x64_hw_step
      ((prefix ++ x64_encode (xi_jcc cc r)) ++
       (x64_encode xi_ret ++ tail)) st) = ret_addr :: restk).
  { rewrite Hstep1. cbn [hw_stack]. exact Hstack. }
  rewrite (x64_hw_run_two
    ((prefix ++ x64_encode (xi_jcc cc r)) ++
     (x64_encode xi_ret ++ tail)) st Hhalt Hhalt2).
  pose proof (x64_hw_step_ret_cons tail
    (prefix ++ x64_encode (xi_jcc cc r))
    (x64_hw_step
      ((prefix ++ x64_encode (xi_jcc cc r)) ++
       (x64_encode xi_ret ++ tail)) st) Hip2 Hhalt2) as Hret.
  rewrite Hstack2 in Hret.
  destruct Hret as [Hrh [Hri Hrs]].
  cbn iota in Hrh, Hri, Hrs.
  assert (HexecOuter : hw_exec (x64_hw_step
      ((prefix ++ x64_encode (xi_jcc cc r)) ++
       (x64_encode xi_ret ++ tail))
      (x64_hw_step
        ((prefix ++ x64_encode (xi_jcc cc r)) ++
         (x64_encode xi_ret ++ tail)) st)) =
      hw_exec (x64_hw_step
        ((prefix ++ x64_encode (xi_jcc cc r)) ++
         (x64_encode xi_ret ++ tail)) st)).
  { rewrite (x64_hw_step_cons xi_ret tail
      (prefix ++ x64_encode (xi_jcc cc r))
      (x64_hw_step
        ((prefix ++ x64_encode (xi_jcc cc r)) ++
         (x64_encode xi_ret ++ tail)) st) Hip2 Hhalt2 I).
    cbn [x64_hw_step_instr].
    rewrite Hstack2. reflexivity. }
  destruct (x64_hw_step
      ((prefix ++ x64_encode (xi_jcc cc r)) ++
       (x64_encode xi_ret ++ tail))
      (x64_hw_step
        ((prefix ++ x64_encode (xi_jcc cc r)) ++
         (x64_encode xi_ret ++ tail)) st)) as [ex ip stk hlt] eqn:Eout.
  rewrite Eout in HexecOuter, Hrh, Hri, Hrs.
  cbn [hw_exec hw_ip hw_stack hw_halted] in HexecOuter, Hrh, Hri, Hrs.
  assert (Hex : ex = hw_exec st).
  { rewrite HexecOuter. exact Hje. }
  assert (Hhl : hlt = hw_halted st).
  { rewrite Hrh. exact Hjh. }
  subst ex. subst ip. subst stk. subst hlt.
  exact Eout.
Qed.

Lemma x64_reloc_pretp_ft_step :
  forall prog pc p prefix rest st s,
    nth_error prog pc = Some (pRETP p) ->
    f_pc s = pc ->
    List.length prefix = x64_block_offset prog pc ->
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    hw_exec st = f_exec s ->
    negb (andb (z_zf (hw_exec st)) (z_cf (hw_exec st))) = true ->
    x86_pred_holds p (z_zf (f_exec s)) (z_cf (f_exec s)) = false ->
    (N.of_nat (x64_block_offset prog (S pc)) < 2 ^ 32)%N ->
    let bytes :=
      prefix ++ (x64_encode_program
        (x64_reloc_block prog pc (pRETP p)) ++ rest) in
    let st' := x64_hw_run 1 bytes st in
    hw_ip st' = x64_block_offset prog
      (f_pc (x64_full_step_all (pRETP p) s)) /\
    hw_exec st' = hw_exec st /\
    hw_halted st' = hw_halted st /\
    hw_stack st' = hw_stack st.
Proof.
  intros prog pc p prefix rest st s Hnth Hpc Hpref Hip Hhalt
    Hexec Hflag Hpred Hn32.
  cbn zeta.
  assert (Hrel : x64_reloc_block prog pc (pRETP p) =
      [xi_jcc (x64_cc_not_of_preg p)
         (N.of_nat (x64_block_offset prog (S pc)));
       xi_ret]) by reflexivity.
  rewrite Hrel, x64_encode_pair.
  rewrite x64_list_mid_assoc.
  rewrite <- app_assoc.
  rewrite (x64_hw_run_one _ st Hhalt).
  assert (HpredH : x86_pred_holds p
      (z_zf (hw_exec st)) (z_cf (hw_exec st)) = false).
  { rewrite Hexec. exact Hpred. }
  assert (HcondT : x64_cc_holds (x64_cc_not_of_preg p)
      (z_zf (hw_exec st)) (z_cf (hw_exec st)) = true).
  { rewrite (x64_cc_not_holds_of_preg p _ _ Hflag), HpredH.
    reflexivity. }
  pose proof (x64_hw_step_jcc_cons (x64_encode xi_ret ++ rest)
    prefix (x64_cc_not_of_preg p)
    (N.of_nat (x64_block_offset prog (S pc))) st Hip Hhalt Hn32)
    as Hstep.
  destruct Hstep as [Hsh [Hse [Hss Hip']]].
  rewrite HcondT in Hip'.
  rewrite Nat2N.id in Hip'.
  split.
  { rewrite Hip'.
    cbn [x64_full_step_all f_pc].
    rewrite Hpred.
    rewrite <- Hpc.
    reflexivity. }
  split.
  { exact Hse. }
  split.
  { exact Hsh. }
  { exact Hss. }
Qed.

Lemma x64_reloc_pretp_tk_step :
  forall prog pc p prefix rest st s restk,
    nth_error prog pc = Some (pRETP p) ->
    f_pc s = pc ->
    List.length prefix = x64_block_offset prog pc ->
    hw_ip st = List.length prefix ->
    hw_halted st = false ->
    hw_exec st = f_exec s ->
    negb (andb (z_zf (hw_exec st)) (z_cf (hw_exec st))) = true ->
    x86_pred_holds p (z_zf (f_exec s)) (z_cf (f_exec s)) = true ->
    hw_stack st =
      x64_block_offset prog
        (N.to_nat (z_mem (f_exec s) (x64_slot 15))) :: restk ->
    (N.of_nat (x64_block_offset prog (S pc)) < 2 ^ 32)%N ->
    let bytes :=
      prefix ++ (x64_encode_program
        (x64_reloc_block prog pc (pRETP p)) ++ rest) in
    let st' := x64_hw_run 2 bytes st in
    hw_ip st' = x64_block_offset prog
      (f_pc (x64_full_step_all (pRETP p) s)) /\
    hw_exec st' = hw_exec st /\
    hw_halted st' = hw_halted st /\
    hw_stack st' = restk.
Proof.
  intros prog pc p prefix rest st s restk Hnth Hpc Hpref Hip Hhalt
    Hexec Hflag Hpred Hstack Hn32.
  cbn zeta.
  assert (Hrel : x64_reloc_block prog pc (pRETP p) =
      [xi_jcc (x64_cc_not_of_preg p)
         (N.of_nat (x64_block_offset prog (S pc)));
       xi_ret]) by reflexivity.
  rewrite Hrel, x64_encode_pair.
  rewrite x64_list_mid_assoc.
  assert (HpredH : x86_pred_holds p
      (z_zf (hw_exec st)) (z_cf (hw_exec st)) = true).
  { rewrite Hexec. exact Hpred. }
  assert (HcondF : x64_cc_holds (x64_cc_not_of_preg p)
      (z_zf (hw_exec st)) (z_cf (hw_exec st)) = false).
  { rewrite (x64_cc_not_holds_of_preg p _ _ Hflag), HpredH.
    reflexivity. }
  rewrite (x64_hw_run_jcc_ret_fallthrough
    (x64_cc_not_of_preg p)
    (N.of_nat (x64_block_offset prog (S pc)))
    rest prefix st
    (x64_block_offset prog
      (N.to_nat (z_mem (f_exec s) (x64_slot 15))))
    restk Hip Hhalt Hn32 HcondF Hstack).
  cbn [hw_ip hw_exec hw_halted hw_stack].
  split.
  { cbn [x64_full_step_all f_pc].
    rewrite Hpred. reflexivity. }
  split; [reflexivity | split; [reflexivity | reflexivity]].
Qed.

Print Assumptions x64_encode_single.
Print Assumptions x64_hw_run_one.
Print Assumptions x64_reloc_pjmp_cond.
Print Assumptions x64_reloc_pjmp_step.
Print Assumptions x64_reloc_block_nonctl.
Print Assumptions x64_block_no_ctl_of_nonctl.
Print Assumptions x64_reloc_nonctl_step.
Print Assumptions x64_reloc_phalt_step.
Print Assumptions x64_reloc_pcall_step.
Print Assumptions x64_reloc_pret_step.
Print Assumptions x64_hw_run_jcc_ret_fallthrough.
Print Assumptions x64_reloc_pretp_ft_step.
Print Assumptions x64_reloc_pretp_tk_step.
