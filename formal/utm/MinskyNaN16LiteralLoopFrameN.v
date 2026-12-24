(** * Tape-size-parameterized pc-32 loop frame

    [LoopFrameN tn] is the [N] analogue of [LoopFrame]: the tape window
    is [WindowTapeWN tn ... tn], the memory invariant is [MemP_wfN tn],
    the code/table invariants are [CodeOKmN]/[TableRowInvN], and the
    head is bounded by [tn].  The extra field [lfn_tape_bound] carries
    [tape_lo + tn <= 2 ^ 32] through the iteration. *)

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
  MinskyChartEncoding MinskyChartScan MinskyNaN16Universality
  MinskyNaN16LiteralScan MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralBody
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralExecN MinskyNaN16LiteralStepPreludeN
  MinskyNaN16LiteralScanGenericN MinskyNaN16LiteralBodyN
  MinskyNaN16LiteralBodyStepN MinskyNaN16LiteralLoopControlN
  MinskyNaN16LiteralLoopFrame.

Record LoopFrameN
    (tn : nat) (L : LPState) (c : AddressConfig) (K n head : nat) : Prop := {
  lfn_pc : lp_pc L = 32;
  lfn_halted : lp_halted L = false;
  lfn_len : List.length (lp_reg L) = 16;
  lfn_code : CodeOKmN tn (lp_mem L);
  lfn_wf : MemP_wfN tn (lp_mem L);
  lfn_r11 : lget_regN (lp_reg L) 11 = N.of_nat n;
  lfn_r13 : lget_regN (lp_reg L) 13 = 1%N;
  lfn_r0 : lget_regN (lp_reg L) 0 = 0%N;
  lfn_r15 : lget_regN (lp_reg L) 15 = N.of_nat 32;
  lfn_state : a_state c < 23;
  lfn_ahalted : a_halted c = false;
  lfn_head_eq : a_head c = (Z.of_nat head - Z.of_nat K)%Z;
  lfn_p100 : word_payload (mem_getN tn (lp_mem L) 100) =
    N.of_nat (a_state c);
  lfn_p101 : word_payload (mem_getN tn (lp_mem L) 101) = N.of_nat head;
  lfn_p99 : word_payload (mem_getN tn (lp_mem L) 99) = N.of_nat tape_lo;
  lfn_p103 : word_payload (mem_getN tn (lp_mem L) 103) = N.of_nat 7;
  lfn_pad : forall i, i < 73 ->
    mem_getN tn (lp_mem L) (1576 + i) =
    mem_getN tn reset_mem (1576 + i);
  lfn_p102 : word_payload (mem_getN tn (lp_mem L) 102) = 0%N;
  lfn_window : WindowTapeWN tn (lp_mem L) c K tn;
  lfn_table : forall i, i < 184 -> TableRowInvN tn (lp_mem L) i;
  lfn_sym : forall z, a_tape c z < 8;
  lfn_head_bound : head < tn;
  lfn_head_pos : 0 < head;
  lfn_head_succ : head + 1 < tn;
  lfn_tape_bound : tape_lo + tn <= 2 ^ 32
}.

Arguments lfn_pc {tn L c K n head} _.
Arguments lfn_halted {tn L c K n head} _.
Arguments lfn_len {tn L c K n head} _.
Arguments lfn_code {tn L c K n head} _.
Arguments lfn_wf {tn L c K n head} _.
Arguments lfn_r11 {tn L c K n head} _.
Arguments lfn_r13 {tn L c K n head} _.
Arguments lfn_r0 {tn L c K n head} _.
Arguments lfn_r15 {tn L c K n head} _.
Arguments lfn_state {tn L c K n head} _.
Arguments lfn_ahalted {tn L c K n head} _.
Arguments lfn_head_eq {tn L c K n head} _.
Arguments lfn_p100 {tn L c K n head} _.
Arguments lfn_p101 {tn L c K n head} _.
Arguments lfn_p99 {tn L c K n head} _.
Arguments lfn_p103 {tn L c K n head} _.
Arguments lfn_pad {tn L c K n head} _ _ _.
Arguments lfn_p102 {tn L c K n head} _.
Arguments lfn_window {tn L c K n head} _.
Arguments lfn_table {tn L c K n head} _.
Arguments lfn_sym {tn L c K n head} _.
Arguments lfn_head_bound {tn L c K n head} _.
Arguments lfn_head_pos {tn L c K n head} _.
Arguments lfn_head_succ {tn L c K n head} _.
Arguments lfn_tape_bound {tn L c K n head} _.

Lemma BodyNewHead_lt_two32_N :
  forall tn e head,
    In e minsky_entries -> head < tn -> tn < 2 ^ 32 ->
    (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N.
Proof.
  intros tn e head Hin Hhead Htn.
  apply nat_lt_two32_N.
  destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]];
    rewrite Hm; cbn [BodyNewHead]; lia.
Qed.

Lemma SP11_symbolN :
  forall tn X state head c K,
    StepInvN tn X state head ->
    WindowTapeWN tn (lp_mem X) c K tn ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    word_payload (mem_getN tn (lp_mem X) 102) = 0%N ->
    tape_lo + tn <= 2 ^ 32 ->
    lget_regN (lp_reg (SP11N tn X)) 4 =
    N.of_nat (a_tape c (a_head c)).
Proof.
  intros tn X state head c K H Hwin Hhead Hhalt Htn.
  rewrite (SP11_regN4N tn X state head H Hhalt).
  assert (Haddr : N.to_nat
      (mod32N (N.add (N.of_nat tape_lo) (N.of_nat head))) =
      tape_lo + head).
  { rewrite (mod32N_add_nat tape_lo head
      (tape_addr_lt_two32N tn head (SIN_head_bound tn X state head H) Htn)).
    apply Nat2N.id. }
  rewrite Haddr.
  rewrite (Hwin head (SIN_head_bound tn X state head H)).
  rewrite Hhead. reflexivity.
Qed.

Theorem body_iter_runN :
  forall tn L c K n head e,
    0 < n -> S n < 2 ^ 32 ->
    LoopFrameN tn L c K (S n) head ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    e_halt e = false ->
    0 < BodyNewHead (e_move e) head ->
    BodyNewHead (e_move e) head + 1 < tn ->
    exists k X,
      lp_runN tn k L = X /\
      LoopFrameN tn X (address_step_with find_entry c) K n
        (BodyNewHead (e_move e) head).
Proof.
  intros tn L c K n head e Hnpos Hnlt Hfr Hfind Hhalt Hnhpos Hnhsucc.
  pose proof (lfn_ahalted Hfr) as Hah.
  pose proof (lfn_head_eq Hfr) as Hahd.
  pose proof (lfn_head_bound Hfr) as Hhead.
  pose proof (lfn_wf Hfr) as Hwf.
  pose proof (lfn_tape_bound Hfr) as Htn.
  assert (Hcounter : AtCounterN tn L (S n)).
  { unfold AtCounterN. split; [exact (lfn_pc Hfr)|].
    split; [exact (lfn_halted Hfr)|].
    split; [exact (lfn_len Hfr)|].
    split; [exact (lfn_code Hfr)|].
    split; [exact (lfn_r11 Hfr)| exact (lfn_r13 Hfr)]. }
  destruct (loop_sub_jmp_succN tn L n Hnpos Hnlt Hcounter)
    as [Hrun2 [HpcT [HhaltT [Hr11T HmemT]]]].
  assert (Hcall : AtCallTN tn (TestStateN tn L)).
  { unfold AtCallTN. split; [exact HpcT|].
    split; [exact HhaltT|].
    split.
    - unfold TestStateN. rewrite lp_execN_reg_length.
      unfold SubStateN. rewrite lp_execN_reg_length.
      exact (lfn_len Hfr).
    - apply (TestStateN_codeN tn L (S n) Hcounter). }
  assert (Hrun3 : lp_runN tn 3 L = CallStateN tn (TestStateN tn L)).
  { change (lp_runN tn (2 + 1) L = CallStateN tn (TestStateN tn L)).
    rewrite (lp_run_addN tn 2 1 L).
    2: { rewrite Hrun2. exact HhaltT. }
    rewrite Hrun2. apply (loop_call_runN tn (TestStateN tn L) Hcall). }
  assert (Hf102 : word_payload
      (mem_getN tn (lp_mem (CallStateN tn (TestStateN tn L))) 102) = 0%N).
  { rewrite CallStateN_mem, (TestStateN_mem tn L). exact (lfn_p102 Hfr). }
  assert (HwinX : WindowTapeWN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) c K tn).
  { rewrite CallStateN_mem, (TestStateN_mem tn L).
    exact (lfn_window Hfr). }
  pose proof (lfn_code Hfr) as HcodeL.
  assert (Hsi : StepInvN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head).
  { unfold StepInvN. repeat match goal with |- _ /\ _ => split end.
    - apply CallStateN_pc.
    - apply CallStateN_halted. exact Hcall.
    - unfold CallStateN. rewrite lp_execN_reg_length.
      exact (AtCallTN_length tn (TestStateN tn L) Hcall).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact Hwf.
    - unfold CodeOKmN. intros pc Hpc.
      rewrite CallStateN_mem, (TestStateN_mem tn L).
      apply HcodeL. exact Hpc.
    - apply CallStateN_regN15. exact Hcall.
    - unfold CallStateN. rewrite (lp_execN_call_regN_neq tn _ 36 0) by lia.
      unfold TestStateN. rewrite lp_execN_jmp_regN.
      unfold SubStateN.
      rewrite (lp_execN_sub_regN_neq tn L 11 11 13 0) by lia.
      exact (lfn_r0 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (lfn_p100 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (lfn_p101 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (lfn_p99 Hfr).
    - exact Hhead. }
  assert (Hload : lget_regN
      (lp_reg (SP11N tn (CallStateN tn (TestStateN tn L)))) 4 =
      N.of_nat (a_tape c (a_head c))).
  { apply (SP11_symbolN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head c K Hsi HwinX Hahd Hf102 Htn). }
  assert (H13X : lget_regN
      (lp_reg (CallStateN tn (TestStateN tn L))) 13 = 1%N).
  { unfold CallStateN. rewrite (lp_execN_call_regN_neq tn _ 36 13) by lia.
    unfold TestStateN. rewrite lp_execN_jmp_regN.
    unfold SubStateN.
    rewrite (lp_execN_sub_regN_neq tn L 11 11 13 13) by lia.
    exact (lfn_r13 Hfr). }
  assert (HtableX : forall i, i < 184 ->
      TableRowInvN tn (lp_mem (CallStateN tn (TestStateN tn L))) i).
  { intros i Hi. rewrite CallStateN_mem, (TestStateN_mem tn L).
    apply (lfn_table Hfr). exact Hi. }
  assert (Hin : In e minsky_entries).
  { eapply fixture_entry_in.
    - exact (lfn_state Hfr).
    - apply (lfn_sym Hfr (a_head c)).
    - exact Hfind. }
  assert (Hnh : (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N).
  { apply (BodyNewHead_lt_two32_N tn e head Hin Hhead).
    unfold tape_lo in Htn; lia. }
  destruct (body_step_memoryN tn
    (CallStateN tn (TestStateN tn L)) c K head e
    Htn Hah Hfind Hsi (lfn_state Hfr) (lfn_sym Hfr (a_head c))
    HtableX Hload Hf102 H13X Hahd (lfn_head_pos Hfr)
    (lfn_head_succ Hfr) HwinX Hnh)
    as [k [X [Hrun [Hpost [Hmem [H100 [H101 [H102 HwinX']]]]]]]].
  destruct Hpost as
    [HpcX [HhaltX [HlenX [HcodeX [H11X [H13X' [Hr0X Hr15X]]]]]]].
  assert (Hwf' : MemP_wfN tn
      (lp_mem (CallStateN tn (TestStateN tn L)))).
  { rewrite CallStateN_mem, (TestStateN_mem tn L). exact Hwf. }
  assert (HrunAll : lp_runN tn (3 + k) L = X).
  { rewrite (lp_run_addN tn 3 k L).
    2: { rewrite Hrun3. apply (CallStateN_halted tn (TestStateN tn L) Hcall). }
    rewrite Hrun3. exact Hrun. }
  exists (3 + k), X. split; [exact HrunAll|].
  refine {| lfn_pc := HpcX;
            lfn_halted := HhaltX;
            lfn_len := HlenX;
            lfn_code := HcodeX;
            lfn_wf := _;
            lfn_r11 := _;
            lfn_r13 := H13X';
            lfn_r0 := Hr0X;
            lfn_r15 := Hr15X;
            lfn_state := _;
            lfn_ahalted := _;
            lfn_head_eq := _;
            lfn_p100 := H100;
            lfn_p101 := H101;
            lfn_p99 := _;
            lfn_p103 := _;
            lfn_pad := _;
            lfn_p102 := _;
            lfn_window := HwinX';
            lfn_table := _;
            lfn_sym := _;
            lfn_head_bound := _;
            lfn_head_pos := Hnhpos;
            lfn_head_succ := Hnhsucc;
            lfn_tape_bound := Htn |}.
  - rewrite Hmem. apply MemP_wf_BodyMemN. exact Hwf'.
  - rewrite H11X, (CallStateN_regN11 tn (TestStateN tn L)). exact Hr11T.
  - rewrite (address_step_state c e Hah Hfind).
    apply minsky_entry_to_lt23. exact Hin.
  - rewrite (address_step_halted c e Hah Hfind). exact Hhalt.
  - rewrite (address_step_head c e Hah Hfind), Hahd.
    symmetry. apply (BodyNewHead_Z e head K Hin (lfn_head_pos Hfr)).
  - rewrite Hmem.
    transitivity (word_payload (mem_getN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) 99)).
    + apply (BodyMem_payload99N tn (CallStateN tn (TestStateN tn L))
        head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) Hwf' Hhead).
    + rewrite CallStateN_mem, (TestStateN_mem tn L).
      exact (lfn_p99 Hfr).
  - rewrite Hmem.
    transitivity (word_payload (mem_getN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) 103)).
    + apply (BodyMem_payload103N tn (CallStateN tn (TestStateN tn L))
        head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) Hwf' Hhead).
    + rewrite CallStateN_mem, (TestStateN_mem tn L).
      exact (lfn_p103 Hfr).
  - intros i Hi. rewrite Hmem.
    transitivity (mem_getN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) (1576 + i)).
    + apply (BodyMem_padN tn (CallStateN tn (TestStateN tn L))
        head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) i Hwf' Hhead Hi).
    + rewrite CallStateN_mem, (TestStateN_mem tn L).
      exact (lfn_pad Hfr i Hi).
  - rewrite H102, (address_step_halted c e Hah Hfind), Hhalt.
    reflexivity.
  - intros i Hi. rewrite Hmem.
    apply (BodyMem_tableN tn (CallStateN tn (TestStateN tn L))
      head (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) i Hwf' Hhead Hi).
    rewrite CallStateN_mem, (TestStateN_mem tn L).
    apply (lfn_table Hfr). exact Hi.
  - intros z. rewrite (address_step_tape c e Hah Hfind).
    apply write_at_lt8.
    + apply minsky_entry_write_lt8. exact Hin.
    + apply (lfn_sym Hfr).
  - lia.
Qed.

Print Assumptions body_iter_runN.
