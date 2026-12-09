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
      N.of_nat (a_state c')).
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
      (if a_halted c' then 1 else 0)%N).
  { rewrite Hmem. rewrite Hc'. apply BodyMem_payload102; auto. }
  assert (Pwin : WindowTape (lp_mem X) c' K).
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
  split; [exact Hrun|split; [exact Hpost|split; [exact Hmem|]]].
  - split; [exact P100|split; [exact P101|split; [exact P102|split; [exact Pwin|exact Hsafe]]]].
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
    + rewrite (lp_run_one_step_eq L (AtCounter_halted L (S n) H)).
      rewrite (SubState_step L (S n) H).
      apply (loop_test_safe L n Hpos H).
  - rewrite Hrun.
    apply (loop_call_safe (TestState L)).
    apply (TestState_AtCall L n Hpos H HpcT).
Qed.

Print Assumptions loop_control_safe.

Theorem body_iter_run_safe :
  forall L c K n head e,
    0 < n -> S n < 2 ^ 32 ->
    LoopFrame L c K (S n) head ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    e_halt e = false ->
    0 < BodyNewHead (e_move e) head ->
    BodyNewHead (e_move e) head + 1 < 256 ->
    exists k X,
      lp_run k L = X /\
      LoopFrame X (address_step_with find_entry c) K n
        (BodyNewHead (e_move e) head) /\
      lp_run_safe k L fixture_prog_full.
Proof.
  intros L c K n head e Hnpos Hnlt Hfr Hfind Hhalt Hnhpos Hnhsucc.
  pose proof (lf_ahalted Hfr) as Hah.
  pose proof (lf_head_eq Hfr) as Hahd.
  pose proof (lf_head_bound Hfr) as Hhead.
  pose proof (lf_wf Hfr) as Hwf.
  assert (Hcounter : AtCounter L (S n)).
  { unfold AtCounter. split; [exact (lf_pc Hfr)|].
    split; [exact (lf_halted Hfr)|].
    split; [exact (lf_len Hfr)|].
    split; [exact (lf_code Hfr)|].
    split; [exact (lf_r11 Hfr)| exact (lf_r13 Hfr)]. }
  destruct (loop_sub_jmp_succ L n Hnpos Hnlt Hcounter)
    as [Hrun2 [HpcT [HhaltT [Hr11T HmemT]]]].
  assert (Hcall : AtCall (TestState L)).
  { unfold AtCall. split; [exact HpcT|].
    split; [exact HhaltT|].
    split.
    - unfold TestState. rewrite lp_exec_reg_length.
      unfold SubState. rewrite lp_exec_reg_length.
      exact (lf_len Hfr).
    - apply (TestState_code L (S n) Hcounter). }
  assert (Hrun3 : lp_run 3 L = CallState (TestState L)).
  { change (lp_run (2 + 1) L = CallState (TestState L)).
    rewrite (lp_run_add 2 1 L).
    2: { rewrite Hrun2. exact HhaltT. }
    rewrite Hrun2. apply (loop_call_run (TestState L) Hcall). }
  assert (Hf102 : word_payload
      (mem_get (lp_mem (CallState (TestState L))) 102) = 0%N).
  { rewrite CallState_mem, (TestState_mem L). exact (lf_p102 Hfr). }
  assert (HwinX : WindowTape (lp_mem (CallState (TestState L))) c K).
  { rewrite CallState_mem, (TestState_mem L). exact (lf_window Hfr). }
  pose proof (lf_code Hfr) as HcodeL. unfold CodeOK in HcodeL.
  assert (Hsi : StepInv (CallState (TestState L)) (a_state c) head).
  { unfold StepInv. repeat match goal with |- _ /\ _ => split end.
    - apply CallState_pc.
    - apply CallState_halted. exact Hcall.
    - unfold CallState. rewrite lp_exec_reg_length.
      exact (AtCall_length (TestState L) Hcall).
    - unfold CallState. rewrite lp_exec_call_mem, (TestState_mem L).
      exact Hwf.
    - unfold CodeOKm. intros pc Hpc.
      rewrite CallState_mem, (TestState_mem L).
      apply HcodeL. exact Hpc.
    - apply CallState_regN15. exact Hcall.
    - unfold CallState. rewrite (lp_exec_call_regN_neq _ 36 0) by lia.
      unfold TestState. rewrite lp_exec_jmp_regN.
      unfold SubState.
      rewrite (lp_exec_sub_regN_neq L 11 11 13 0) by lia.
      exact (lf_r0 Hfr).
    - unfold CallState. rewrite lp_exec_call_mem, (TestState_mem L).
      exact (lf_p100 Hfr).
    - unfold CallState. rewrite lp_exec_call_mem, (TestState_mem L).
      exact (lf_p101 Hfr).
    - unfold CallState. rewrite lp_exec_call_mem, (TestState_mem L).
      exact (lf_p99 Hfr).
    - exact Hhead. }
  assert (Hload : lget_regN
      (lp_reg (SP11 (CallState (TestState L)))) 4 =
      N.of_nat (a_tape c (a_head c))).
  { apply (SP11_symbol (CallState (TestState L)) (a_state c) head c K
      Hsi HwinX Hahd Hf102). }
  assert (H13X : lget_regN
      (lp_reg (CallState (TestState L))) 13 = 1%N).
  { unfold CallState. rewrite (lp_exec_call_regN_neq _ 36 13) by lia.
    unfold TestState. rewrite lp_exec_jmp_regN.
    unfold SubState.
    rewrite (lp_exec_sub_regN_neq L 11 11 13 13) by lia.
    exact (lf_r13 Hfr). }
  assert (HtableX : forall i, i < 184 ->
      TableRowInv (lp_mem (CallState (TestState L))) i).
  { intros i Hi. rewrite CallState_mem, (TestState_mem L).
    apply (lf_table Hfr). exact Hi. }
  assert (Hin : In e minsky_entries).
  { eapply fixture_entry_in.
    - exact (lf_state Hfr).
    - apply (lf_sym Hfr (a_head c)).
    - exact Hfind. }
  assert (Hnh : (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N)
    by (apply (BodyNewHead_lt_two32 e head Hin (lf_head_succ Hfr))).
  destruct (body_step_memory_full (CallState (TestState L)) c K head e
    Hah Hfind Hsi (lf_state Hfr) (lf_sym Hfr (a_head c)) HtableX Hload
    Hf102 H13X Hahd (lf_head_pos Hfr) (lf_head_succ Hfr) HwinX Hnh)
    as [k [X [Hrun [Hpost [Hmem [H100 [H101 [H102 [HwinX' Hsafe]]]]]]]]].
  destruct Hpost as [HpcX [HhaltX [HlenX [HcodeX [H11X [H13X' [Hr0X Hr15X]]]]]]].
  assert (HrunAll : lp_run (3 + k) L = X).
  { rewrite (lp_run_add 3 k L).
    2: { rewrite Hrun3. apply (CallState_halted (TestState L) Hcall). }
    rewrite Hrun3. exact Hrun. }
  assert (Hsafe3 : lp_run_safe (3 + k) L fixture_prog_full).
  { eapply lp_run_safe_append with (a := 3) (b := k).
    - apply (loop_control_safe L n Hnpos Hnlt Hcounter).
    - rewrite Hrun3. exact Hsafe. }
  exists (3 + k), X.
  refine (conj HrunAll (conj _ Hsafe3)).
  refine {| lf_pc := HpcX;
              lf_halted := HhaltX;
              lf_len := HlenX;
              lf_code := _;
              lf_wf := _;
              lf_r11 := _;
              lf_r13 := H13X';
              lf_r0 := Hr0X;
              lf_r15 := Hr15X;
              lf_state := _;
              lf_ahalted := _;
              lf_head_eq := _;
              lf_p100 := H100;
              lf_p101 := H101;
              lf_p99 := _;
              lf_p103 := _;
              lf_pad := _;
              lf_p102 := _;
              lf_window := HwinX';
              lf_table := _;
              lf_sym := _;
              lf_head_bound := _;
              lf_head_pos := Hnhpos;
              lf_head_succ := Hnhsucc |}.
    + unfold CodeOK, CodeOKm in *. exact HcodeX.
    + rewrite Hmem. apply MemP_wf_BodyMem. exact Hwf.
    + rewrite H11X, (CallState_regN11 (TestState L)). exact Hr11T.
    + rewrite (address_step_state c e Hah Hfind).
      apply minsky_entry_to_lt23. exact Hin.
    + rewrite (address_step_halted c e Hah Hfind). exact Hhalt.
    + rewrite (address_step_head c e Hah Hfind), Hahd.
      symmetry. apply (BodyNewHead_Z e head K Hin (lf_head_pos Hfr)).
    + rewrite Hmem.
      transitivity (word_payload (mem_get (lp_mem L) 99)).
      * apply (BodyMem_payload99 L head
          (8 * a_state c + a_tape c (a_head c))
          (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead).
      * exact (lf_p99 Hfr).
    + rewrite Hmem.
      transitivity (word_payload (mem_get (lp_mem L) 103)).
      * apply (BodyMem_payload103 L head
          (8 * a_state c + a_tape c (a_head c))
          (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead).
      * exact (lf_p103 Hfr).
    + intros i Hi. rewrite Hmem.
      transitivity (mem_get (lp_mem L) (1576 + i)).
      * apply (BodyMem_pad L head
          (8 * a_state c + a_tape c (a_head c))
          (BodyNewHead (e_move e) head) (e_halt e) i Hwf Hhead Hi).
      * apply (lf_pad Hfr i Hi).
    + rewrite H102, (address_step_halted c e Hah Hfind), Hhalt.
      reflexivity.
    + intros i Hi. rewrite Hmem.
      apply (BodyMem_table L head
        (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) i Hwf Hhead Hi).
      apply (lf_table Hfr). exact Hi.
    + intros z. rewrite (address_step_tape c e Hah Hfind).
      apply write_at_lt8.
      * apply minsky_entry_write_lt8. exact Hin.
      * apply (lf_sym Hfr).
    + apply Nat.lt_le_trans with (BodyNewHead (e_move e) head + 1); lia.
Qed.


Print Assumptions body_iter_run_safe.

Theorem body_iters_run_safe :
  forall n L c K head,
    S n < 2 ^ 32 ->
    LoopFrame L c K (S n) head ->
    ok_run n c K = true ->
    exists k X c' head',
      lp_run k L = X /\
      LoopFrame X c' K 1 head' /\
      c' = address_run n address_step_indexed c /\
      lp_run_safe k L fixture_prog_full.
Proof.
  induction n as [|n IH]; intros L c K head Hlt Hfr Hok.
  - exists 0, L, c, head. split; [reflexivity|split; [exact Hfr|]].
    split; [reflexivity|]. cbn. exact I.
  - destruct (ok_run_succ n c K Hok) as [e [Hfind [Hhalt [Hheadok Hok']]]].
    assert (Hin : In e minsky_entries).
    { eapply fixture_entry_in.
      - exact (lf_state Hfr).
      - apply (lf_sym Hfr (a_head c)).
      - exact Hfind. }
    assert (Hnew : head_of (address_step_with find_entry c) K =
        BodyNewHead (e_move e) head).
    { apply (head_of_step c K head e (lf_ahalted Hfr) Hfind
        (lf_head_eq Hfr) Hin (lf_head_pos Hfr)). }
    assert (Hbounds : 0 < BodyNewHead (e_move e) head /\
        BodyNewHead (e_move e) head + 1 < 256).
    { pose proof (head_ok_true _ _ Hheadok) as [Hp Hs].
      rewrite Hnew in Hp, Hs. split; assumption. }
    destruct Hbounds as [Hnhpos Hnhsucc].
    destruct (body_iter_run_safe L c K (S n) head e
      ltac:(lia) Hlt Hfr Hfind Hhalt Hnhpos Hnhsucc)
      as [k1 [X1 [Hrun1 [Hfr1 Hsafe1]]]].
    assert (Hlt' : S n < 2 ^ 32) by lia.
    destruct (IH X1 (address_step_with find_entry c) K
      (BodyNewHead (e_move e) head) Hlt' Hfr1 Hok')
      as [k2 [X2 [c2 [head2 [Hrun2 [Hfr2 [Hc2 Hsafe2]]]]]]].
    exists (k1 + k2), X2, c2, head2. split.
    + rewrite (lp_run_add k1 k2 L).
      2: { rewrite Hrun1. exact (lf_halted Hfr1). }
      rewrite Hrun1. exact Hrun2.
    + split; [exact Hfr2|].
      split.
      * rewrite Hc2.
        rewrite (address_run_succ n c (lf_ahalted Hfr)).
        reflexivity.
      * eapply lp_run_safe_append with (a := k1) (b := k2).
        -- exact Hsafe1.
        -- rewrite Hrun1. exact Hsafe2.
Qed.


Print Assumptions body_iters_run_safe.

(** ** The concrete 100-step safety corollary *)

Theorem body_run100_safe :
  forall L,
    LoopFrame L initial_address_config 128 101 166 ->
    exists k X c' head',
      lp_run k L = X /\
      LoopFrame X c' 128 1 head' /\
      c' = address_run 100 address_step_indexed initial_address_config /\
      a_state c' = 2 /\
      a_head c' = 38%Z /\
      a_halted c' = false /\
      lp_run_safe k L fixture_prog_full.
Proof.
  intros L Hfr.
  destruct (body_iters_run_safe 100 L initial_address_config 128 166
    ltac:(apply Nat.lt_trans with 256; [lia|exact two32_gt_256])
    Hfr ok_run_100_initial)
    as [k [X [c' [head' [Hrun [Hfr' [Hc' Hsafe]]]]]]].
  exists k, X, c', head'. split; [exact Hrun|].
  split; [exact Hfr'|].
  split; [exact Hc'|].
  split.
  - rewrite Hc'. exact initial_final_state.
  - split.
    + rewrite Hc'. exact initial_final_head.
    + split.
      * rewrite Hc'. exact initial_final_halted.
      * exact Hsafe.
Qed.

Print Assumptions body_iters_run_safe.
Print Assumptions body_run100_safe.
