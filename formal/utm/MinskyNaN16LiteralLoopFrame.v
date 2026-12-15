(** * The pc-32 literal loop frame

    [LoopFrame] is the state invariant at the run100 counter (pc 32):
    the literal registers, the table rows, the current address-model
    tape window, and the state/head/halt cells.  [body_iter_run]
    executes

      pc 32: SUB / JMP 31        (counter decrement)
      pc 31: CALL 36             (enter the body)
      pc 36: the scan/action body
      pc 32: RET from the body

    and returns the frame with the address configuration advanced by
    one [address_step_with find_entry] step.  The two tape-boundary
    premises are explicit: keeping the 256-cell block in range for the
    next iteration is a separate global obligation. *)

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
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep.

Record LoopFrame
    (L : LPState) (c : AddressConfig) (K n head : nat) : Prop := {
  lf_pc : lp_pc L = 32;
  lf_halted : lp_halted L = false;
  lf_len : List.length (lp_reg L) = 16;
  lf_code : CodeOK L;
  lf_wf : MemP_wf (lp_mem L);
  lf_r11 : lget_regN (lp_reg L) 11 = N.of_nat n;
  lf_r13 : lget_regN (lp_reg L) 13 = 1%N;
  lf_r0 : lget_regN (lp_reg L) 0 = 0%N;
  lf_r15 : lget_regN (lp_reg L) 15 = N.of_nat 32;
  lf_state : a_state c < 23;
  lf_ahalted : a_halted c = false;
  lf_head_eq : a_head c = (Z.of_nat head - Z.of_nat K)%Z;
  lf_p100 : word_payload (mem_get (lp_mem L) 100) = N.of_nat (a_state c);
  lf_p101 : word_payload (mem_get (lp_mem L) 101) = N.of_nat head;
  lf_p99 : word_payload (mem_get (lp_mem L) 99) = N.of_nat tape_lo;
  lf_p103 : word_payload (mem_get (lp_mem L) 103) = N.of_nat 7;
  lf_pad : forall i, i < 73 ->
    mem_get (lp_mem L) (1576 + i) = mem_get reset_mem (1576 + i);
  lf_p102 : word_payload (mem_get (lp_mem L) 102) = 0%N;
  lf_window : WindowTape (lp_mem L) c K;
  lf_table : forall i, i < 184 -> TableRowInv (lp_mem L) i;
  lf_sym : forall z, a_tape c z < 8;
  lf_head_bound : head < 256;
  lf_head_pos : 0 < head;
  lf_head_succ : head + 1 < 256
}.

Arguments lf_pc {L c K n head} _.
Arguments lf_halted {L c K n head} _.
Arguments lf_len {L c K n head} _.
Arguments lf_code {L c K n head} _.
Arguments lf_wf {L c K n head} _.
Arguments lf_r11 {L c K n head} _.
Arguments lf_r13 {L c K n head} _.
Arguments lf_r0 {L c K n head} _.
Arguments lf_r15 {L c K n head} _.
Arguments lf_state {L c K n head} _.
Arguments lf_ahalted {L c K n head} _.
Arguments lf_head_eq {L c K n head} _.
Arguments lf_p100 {L c K n head} _.
Arguments lf_p101 {L c K n head} _.
Arguments lf_p99 {L c K n head} _.
Arguments lf_p103 {L c K n head} _.
Arguments lf_pad {L c K n head} _ _ _.
Arguments lf_p102 {L c K n head} _.
Arguments lf_window {L c K n head} _.
Arguments lf_table {L c K n head} _.
Arguments lf_sym {L c K n head} _.
Arguments lf_head_bound {L c K n head} _.
Arguments lf_head_pos {L c K n head} _.
Arguments lf_head_succ {L c K n head} _.

(** ** Head arithmetic *)

Lemma BodyNewHead_Z :
  forall e head K,
    In e minsky_entries -> 0 < head ->
    (Z.of_nat (BodyNewHead (e_move e) head) - Z.of_nat K)%Z =
    ((Z.of_nat head - Z.of_nat K) + e_move e)%Z.
Proof.
  intros e head K Hin Hpos.
  destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]].
  - rewrite Hm. cbn [BodyNewHead]. rewrite Nat2Z.inj_sub by lia. lia.
  - rewrite Hm. cbn [BodyNewHead]. lia.
  - rewrite Hm. cbn [BodyNewHead]. lia.
Qed.

Lemma BodyNewHead_lt256 :
  forall e head,
    In e minsky_entries -> head + 1 < 256 ->
    BodyNewHead (e_move e) head < 256.
Proof.
  intros e head Hin Hsucc.
  destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]];
    rewrite Hm; cbn [BodyNewHead]; lia.
Qed.

Lemma BodyNewHead_lt_two32 :
  forall e head,
    In e minsky_entries -> head + 1 < 256 ->
    (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N.
Proof.
  intros. apply nat_lt_two32_N.
  apply Nat.lt_trans with 256.
  - apply BodyNewHead_lt256; assumption.
  - exact two32_gt_256.
Qed.

(** ** Address-step projections *)

Lemma address_step_state :
  forall c e,
    a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    a_state (address_step_with find_entry c) = e_to e.
Proof.
  intros. unfold address_step_with. rewrite H, H0. reflexivity.
Qed.

Lemma address_step_head :
  forall c e,
    a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    a_head (address_step_with find_entry c) = (a_head c + e_move e)%Z.
Proof.
  intros. unfold address_step_with. rewrite H, H0. reflexivity.
Qed.

Lemma address_step_tape :
  forall c e,
    a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    a_tape (address_step_with find_entry c) =
      write_at (a_tape c) (a_head c) (e_write e).
Proof.
  intros. unfold address_step_with. rewrite H, H0. reflexivity.
Qed.

Lemma address_step_halted :
  forall c e,
    a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    a_halted (address_step_with find_entry c) = e_halt e.
Proof.
  intros. unfold address_step_with. rewrite H, H0. reflexivity.
Qed.

Lemma write_at_lt8 :
  forall t h w,
    w < 8 -> (forall z, t z < 8) ->
    forall z, write_at t h w z < 8.
Proof.
  intros t h w Hw Ht z. unfold write_at.
  destruct (Z.eqb z h); [exact Hw|apply Ht].
Qed.

(** ** The prelude loads the current tape symbol into r4 *)

Lemma SP11_symbol :
  forall X state head c K,
    StepInv X state head ->
    WindowTape (lp_mem X) c K ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    word_payload (mem_get (lp_mem X) 102) = 0%N ->
    lget_regN (lp_reg (SP11 X)) 4 = N.of_nat (a_tape c (a_head c)).
Proof.
  intros X state head c K H Hwin Hhead Hhalt.
  rewrite (SP11_regN4 X state head H Hhalt).
  assert (Haddr : N.to_nat
      (mod32N (N.add (N.of_nat tape_lo) (N.of_nat head))) =
      tape_lo + head).
  { rewrite (mod32N_add_nat tape_lo head
      (tape_addr_lt_two32 head (SI_head_bound X state head H))).
    apply Nat2N.id. }
  rewrite Haddr.
  rewrite (WindowTape_at (lp_mem X) c K head
    (SI_head_bound X state head H) Hwin).
  rewrite Hhead. reflexivity.
Qed.

(** ** One complete loop iteration *)

Theorem body_iter_run :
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
        (BodyNewHead (e_move e) head).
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
  destruct (body_step_memory (CallState (TestState L)) c K head e
    Hah Hfind Hsi (lf_state Hfr) (lf_sym Hfr (a_head c)) HtableX Hload
    Hf102 H13X Hahd (lf_head_pos Hfr) (lf_head_succ Hfr) HwinX Hnh)
    as [k [X [Hrun [Hpost [Hmem [H100 [H101 [H102 HwinX']]]]]]]].
  destruct Hpost as [HpcX [HhaltX [HlenX [HcodeX [H11X [H13X' [Hr0X Hr15X]]]]]]].
  exists (3 + k), X. split.
  - rewrite (lp_run_add 3 k L).
    2: { rewrite Hrun3. apply (CallState_halted (TestState L) Hcall). }
    rewrite Hrun3. exact Hrun.
  - refine {| lf_pc := HpcX;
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

Print Assumptions body_iter_run.
