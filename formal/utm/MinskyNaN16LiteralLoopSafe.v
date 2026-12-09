(** * Safety for the literal run100 loop

    [body_step_memory_full] copies the memory projection of
    [body_step_memory] while carrying the synchronized safety fuel of
    [body_run_generic_full].  [body_iter_run_safe] then adds the three
    driver instructions (counter decrement, branch and call) and
    [body_iters_run_safe] iterates the result over [ok_run]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralStaticSafety MinskyNaN16RunConcrete
  MinskyAddressRefinement MinskyNaN16LiteralValue
  MinskyTableData MinskyTable MinskyNaN16Lookup MinskyNaN16Words
  MinskyChartEncoding MinskyNaN16Universality MinskyNaN16LiteralScan
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralStepPrelude MinskyNaN16LiteralScanGeneric
  MinskyNaN16LiteralBody MinskyNaN16LiteralTableLink
  MinskyNaN16LiteralTapeWindow MinskyNaN16LiteralTapeFrame
  MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralBodySafe MinskyNaN16LiteralLoopFrame
  MinskyNaN16LiteralLoopStep MinskyNaN16LiteralLoopHalt
  MinskyNaN16LiteralLoopIter.

(** ** One body step with its memory projection and safety *)

Theorem body_step_memory_full :
  forall L c K head e,
    a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    StepInv L (a_state c) head ->
    a_state c < 23 ->
    a_tape c (a_head c) < 8 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat (a_tape c (a_head c)) ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < 256 ->
    WindowTape (lp_mem L) c K ->
    (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N ->
    exists k X,
      lp_run k L = X /\
      BodyPost L X /\
      lp_mem X = BodyMem L head
        (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) /\
      word_payload (mem_get (lp_mem X) 100) =
        N.of_nat (a_state (address_step_with find_entry c)) /\
      word_payload (mem_get (lp_mem X) 101) =
        N.of_nat (BodyNewHead (e_move e) head) /\
      word_payload (mem_get (lp_mem X) 102) =
        (if a_halted (address_step_with find_entry c) then 1 else 0)%N /\
      WindowTape (lp_mem X) (address_step_with find_entry c) K /\
      lp_run_safe k L fixture_prog_full.
Proof.
  intros L c K head e Hhalt Hfind Hstep Hst Hsym Hall Hload Hzero H13
    Hah Hpos Hsucc Hwin Hnh.
  set (c' := address_step_with find_entry c).
  assert (Hc' : c' =
      {| a_state := e_to e;
         a_head := (a_head c + e_move e)%Z;
         a_tape := write_at (a_tape c) (a_head c) (e_write e);
         a_halted := e_halt e |}).
  { unfold c'. unfold address_step_with.
    rewrite Hhalt, Hfind. reflexivity. }
  destruct (body_run_generic_full L (a_state c) head (a_tape c (a_head c)) e
    Hstep Hzero H13 Hst Hsym Hload Hall Hfind Hpos Hsucc)
    as [X [Hrun [Hpost [Hmem Hsafe]]]].
  assert (Hwf : MemP_wf (lp_mem L)) by exact (SI_wf L _ _ Hstep).
  assert (Hhead : head < 256) by exact (SI_head_bound L _ _ Hstep).
  assert (Hw4 : (N.of_nat (nth 4
      (nth (8 * a_state c + a_tape c (a_head c)) fixture_table [])
      0%nat) < 2 ^ 32)%N).
  { apply nat_lt_two32_N.
    apply Nat.lt_trans with 23.
    - apply (fixture_to_lt23 (a_state c) (a_tape c (a_head c)) Hst Hsym).
    - apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (Hw2 : (N.of_nat (nth 2
      (nth (8 * a_state c + a_tape c (a_head c)) fixture_table [])
      0%nat) < 2 ^ 32)%N).
  { apply nat_lt_two32_N.
    apply Nat.lt_trans with 8.
    - apply (fixture_write_lt8 (a_state c) (a_tape c (a_head c)) Hst Hsym).
    - apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (P100 : word_payload (mem_get (lp_mem X) 100) =
      N.of_nat (a_state (address_step_with find_entry c))).
  { rewrite Hmem.
    rewrite (BodyMem_payload100 L head
      (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead Hw4).
    rewrite (fixture_row_field4 (a_state c) (a_tape c (a_head c)) e
      Hst Hsym Hfind).
    rewrite Hc'. cbn. reflexivity. }
  assert (P101 : word_payload (mem_get (lp_mem X) 101) =
      N.of_nat (BodyNewHead (e_move e) head)).
  { rewrite Hmem. apply BodyMem_payload101; auto. }
  assert (P102 : word_payload (mem_get (lp_mem X) 102) =
      (if a_halted (address_step_with find_entry c) then 1 else 0)%N).
  { rewrite Hmem. rewrite Hc'. apply BodyMem_payload102; auto. }
  assert (Pwin : WindowTape (lp_mem X)
      (address_step_with find_entry c) K).
  { rewrite Hmem.
    apply (WindowTape_same_tape
      (BodyMem L head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e))
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth (8 * a_state c + a_tape c (a_head c))
                       fixture_table []) 0);
         a_halted := a_halted c |}
      c' K).
    - rewrite Hc'. cbn [a_tape].
      rewrite (fixture_row_field2 (a_state c) (a_tape c (a_head c)) e
        Hst Hsym Hfind).
      reflexivity.
    - apply BodyMem_window; auto. }
  exists (body_fuel (a_state c) (a_tape c (a_head c)) e), X.
  split; [exact Hrun|split; [exact Hpost|split; [exact Hmem|split]]].
  - repeat split; [exact P100|exact P101|exact P102|exact Pwin].
  - exact Hsafe.
Qed.

Print Assumptions body_step_memory_full.

(** ** The three driver instructions *)

Lemma loop_sub_safe :
  forall L n, 0 < n -> AtCounter L (S n) ->
    lp_run_safe 1 L fixture_prog_full.
Proof.
  intros L n Hpos H. eapply lp_run_safe_one_step.
  - apply (AtCounter_halted L (S n) H).
  - rewrite (AtCounter_pc L (S n) H).
    rewrite (AtCounter_code L (S n) H 32 ltac:(lia)). reflexivity.
  - rewrite (AtCounter_pc L (S n) H). reflexivity.
  - apply LPInstrSide_sub_local; [lia|lia|lia|lia|].
    rewrite (AtCounter_regN13 L (S n) H).
    rewrite (AtCounter_regN11 L (S n) H).
    rewrite Nat2N.id. cbn. lia.
Qed.

Lemma loop_test_safe :
  forall L n, 0 < n -> AtCounter L (S n) ->
    lp_run_safe 1 (SubState L) fixture_prog_full.
Proof.
  intros L n Hpos H. eapply lp_run_safe_one_step.
  - apply (SubState_halted L (S n) H).
  - rewrite (SubState_pc L (S n) H).
    rewrite (SubState_mem L).
    rewrite (AtCounter_code L (S n) H 33 ltac:(lia)). reflexivity.
  - rewrite (SubState_pc L (S n) H). reflexivity.
  - apply LPInstrSide_jmp.
    unfold SubState. rewrite lp_exec_sub_k.
    rewrite (AtCounter_regN11 L (S n) H), (AtCounter_regN13 L (S n) H).
    rewrite (N_ltb_nat_one_false_local (S n) ltac:(lia)).
    apply pack_k_lf_false_neq3.
Qed.

Lemma loop_call_safe :
  forall L, AtCall L -> lp_run_safe 1 L fixture_prog_full.
Proof.
  intros L H. eapply lp_run_safe_one_step.
  - apply (AtCall_halted L H).
  - rewrite (AtCall_pc L H).
    rewrite (AtCall_code L H 31 ltac:(lia)). reflexivity.
  - rewrite (AtCall_pc L H). reflexivity.
  - apply LPInstrSide_call. rewrite (AtCall_pc L H). lia.
Qed.

Lemma loop_control_safe :
  forall L n, 0 < n -> S n < 2 ^ 32 -> AtCounter L (S n) ->
    lp_run_safe 3 L fixture_prog_full.
Proof.
  intros L n Hpos Hlt H.
  destruct (loop_sub_jmp_succ L n Hpos Hlt H)
    as [Hrun [HpcT [HhaltT [Hr11T HmemT]]]].
  change (lp_run_safe (2 + 1) L fixture_prog_full).
  eapply lp_run_safe_append with (a := 2) (b := 1).
  - change (lp_run_safe (1 + 1) L fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 1).
    + apply (loop_sub_safe L n Hpos H).
    + rewrite (SubState_step L (S n) H).
      apply (loop_test_safe L n Hpos H).
  - rewrite Hrun.
    apply (loop_call_safe (TestState L)).
    apply (TestState_AtCall L n Hpos H HpcT).
Qed.

Print Assumptions loop_control_safe.
