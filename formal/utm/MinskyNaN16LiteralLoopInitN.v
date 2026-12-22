(** * Tape-size-parameterized initial pc-32 loop state

    [lp_loop_initN tn c K n head] is the [N] analogue of
    [lp_loop_init]: it loads the [tn]-cell window with
    [lp_load_windowN], writes the control cells 100/101/102/103 with
    [mem_setN], and sets the loop registers.  The lemmas here expose
    the control-cell payloads, table rows, window relation and VM
    entry condition needed by the [N] halting/wander assembly. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralLoaderN MinskyNaN16LiteralImageN
  MinskyNaN16LiteralStepBridge
  MinskyNaN16Action MinskyNaN16Prelude MinskyNaN16StepSpec
  MinskyNaN16Lookup MinskyNaN16AddressStep
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralSetup
  MinskyNaN16LiteralTapeWindow MinskyNaN16LiteralTapeFrame
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement
  MinskyNaN16Window MinskyNaN16Universality MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopRepN.

Open Scope nat_scope.

(** ** Layered memory updates *)

Definition loop_mem0 (tn : nat) (c : AddressConfig) (K : nat) : MemP :=
  lp_mem (lp_load_windowN tn c K).

Definition loop_mem1 (tn : nat) (c : AddressConfig) (K : nat) : MemP :=
  mem_setN tn (loop_mem0 tn c K) 100
    (nan_mkwordN (N.of_nat (a_state c)) 10).

Definition loop_mem2 (tn : nat) (c : AddressConfig) (K head : nat) : MemP :=
  mem_setN tn (loop_mem1 tn c K) 101
    (nan_mkwordN (N.of_nat head) 10).

Definition loop_mem3 (tn : nat) (c : AddressConfig) (K head : nat) : MemP :=
  mem_setN tn (loop_mem2 tn c K head) 102
    (nan_mkwordN 0%N 10).

Definition lp_loop_init_memN
    (tn : nat) (c : AddressConfig) (K head : nat) : MemP :=
  mem_setN tn (loop_mem3 tn c K head) 103
    (nan_mkwordN 7%N 10).

Definition lp_loop_init_regsN (n : nat) : list N :=
  lset_word
    (lset_word
      (lset_word regs0 11 (N.of_nat n))
      13 1%N)
    15 (N.of_nat 32).

Definition lp_loop_initN
    (tn : nat) (c : AddressConfig) (K n head : nat) : LPState :=
  {| lp_pc := 32;
     lp_reg := lp_loop_init_regsN n;
     lp_mem := lp_loop_init_memN tn c K head;
     lp_k := 0;
     lp_halted := false;
     lp_out := EmptyString |}.

(** ** Well-formedness *)

Lemma MemP_wfN_loop_mem0 :
  forall tn c K, MemP_wfN tn (loop_mem0 tn c K).
Proof.
  intros tn c K. unfold loop_mem0, lp_load_windowN.
  apply MemP_wfN_lp_load_tapeN.
Qed.

Lemma MemP_wfN_loop_mem1 :
  forall tn c K, MemP_wfN tn (loop_mem1 tn c K).
Proof.
  intros tn c K. unfold loop_mem1.
  apply MemP_wfN_mem_setN. apply MemP_wfN_loop_mem0.
Qed.

Lemma MemP_wfN_loop_mem2 :
  forall tn c K head, MemP_wfN tn (loop_mem2 tn c K head).
Proof.
  intros tn c K head. unfold loop_mem2.
  apply MemP_wfN_mem_setN. apply MemP_wfN_loop_mem1.
Qed.

Lemma MemP_wfN_loop_mem3 :
  forall tn c K head, MemP_wfN tn (loop_mem3 tn c K head).
Proof.
  intros tn c K head. unfold loop_mem3.
  apply MemP_wfN_mem_setN. apply MemP_wfN_loop_mem2.
Qed.

Lemma MemP_wfN_lp_loop_init_memN :
  forall tn c K head, MemP_wfN tn (lp_loop_init_memN tn c K head).
Proof.
  intros tn c K head. unfold lp_loop_init_memN.
  apply MemP_wfN_mem_setN. apply MemP_wfN_loop_mem3.
Qed.

(** ** Table rows *)

Lemma mem_get_lp_load_windowN_lt :
  forall tn c K a,
    a < fixture_tape_base ->
    mem_get (lp_mem (lp_load_windowN tn c K)) a = mem_get reset_mem a.
Proof.
  intros tn c K a Ha.
  rewrite <- (mem_getN_below tn (lp_mem (lp_load_windowN tn c K)) a)
    by (unfold tape_lo, fixture_tape_base in *; lia).
  rewrite (lp_load_windowN_mem_get_image tn c K a).
  2: { unfold image_len_of, str_lo_of, tape_hi_of, tape_lo,
         fixture_tape_base in *; lia. }
  rewrite (nth_image_of_tape_below (window_tapeN tn c K) a)
    by (unfold tape_lo, fixture_tape_base in *; lia).
  symmetry.
  rewrite (mem_get_reset a) by (unfold fixture_tape_base in *; lia).
  reflexivity.
Qed.

Lemma TableRowInvN_loop_mem0 :
  forall tn c K i,
    i < 184 -> TableRowInvN tn (loop_mem0 tn c K) i.
Proof.
  intros tn c K i Hi f Hf.
  unfold loop_mem0.
  rewrite mem_getN_below by (unfold fixture_table_base, tape_lo; lia).
  rewrite (mem_get_lp_load_windowN_lt tn c K
    (fixture_table_base + 8 * i + f))
    by (unfold fixture_tape_base, fixture_table_base; lia).
  exact (reset_table_all i Hi f Hf).
Qed.

Lemma TableRowInvN_loop_mem1 :
  forall tn c K i,
    i < 184 -> TableRowInvN tn (loop_mem1 tn c K) i.
Proof.
  intros tn c K i Hi. unfold loop_mem1.
  apply (TableRowInvN_mem_setN_low tn (loop_mem0 tn c K) i 100
    (nan_mkwordN (N.of_nat (a_state c)) 10)).
  - unfold fixture_table_base. lia.
  - exact Hi.
  - apply MemP_wfN_loop_mem0.
  - apply TableRowInvN_loop_mem0. exact Hi.
Qed.

Lemma TableRowInvN_loop_mem2 :
  forall tn c K head i,
    i < 184 -> TableRowInvN tn (loop_mem2 tn c K head) i.
Proof.
  intros tn c K head i Hi. unfold loop_mem2.
  apply (TableRowInvN_mem_setN_low tn (loop_mem1 tn c K) i 101
    (nan_mkwordN (N.of_nat head) 10)).
  - unfold fixture_table_base. lia.
  - exact Hi.
  - apply MemP_wfN_loop_mem1.
  - apply TableRowInvN_loop_mem1. exact Hi.
Qed.

Lemma TableRowInvN_loop_mem3 :
  forall tn c K head i,
    i < 184 -> TableRowInvN tn (loop_mem3 tn c K head) i.
Proof.
  intros tn c K head i Hi. unfold loop_mem3.
  apply (TableRowInvN_mem_setN_low tn (loop_mem2 tn c K head) i 102
    (nan_mkwordN 0%N 10)).
  - unfold fixture_table_base. lia.
  - exact Hi.
  - apply MemP_wfN_loop_mem2.
  - apply TableRowInvN_loop_mem2. exact Hi.
Qed.

Lemma TableRowInvN_lp_loop_init_memN :
  forall tn c K head i,
    i < 184 -> TableRowInvN tn (lp_loop_init_memN tn c K head) i.
Proof.
  intros tn c K head i Hi. unfold lp_loop_init_memN.
  apply (TableRowInvN_mem_setN_low tn (loop_mem3 tn c K head) i 103
    (nan_mkwordN 7%N 10)).
  - unfold fixture_table_base. lia.
  - exact Hi.
  - apply MemP_wfN_loop_mem3.
  - apply TableRowInvN_loop_mem3. exact Hi.
Qed.

(** ** Window relation *)

Lemma load_window_windowtapeN :
  forall tn c K,
    (forall z, a_tape c z < 8) ->
    WindowTapeWN tn (lp_mem (lp_load_windowN tn c K)) c K tn.
Proof.
  intros tn c K Hlt8 i Hi.
  assert (Hb : win_mem c fixture_tape_base K (fixture_tape_base + i) < 2 ^ 32).
  { unfold win_mem.
    replace (fixture_tape_base + i - fixture_tape_base)%nat with i by lia.
    apply Nat.lt_trans with 8.
    - apply Hlt8.
    - apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  pose proof (lp_load_windowN_tape tn c K i Hi Hb) as Hcell.
  unfold payload_word in Hcell.
  unfold win_mem in Hcell.
  replace (fixture_tape_base + i - fixture_tape_base)%nat with i in Hcell by lia.
  change (word_payload
    (mem_getN tn (lp_mem (lp_load_windowN tn c K))
      (fixture_tape_base + i)) =
    N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z)).
  rewrite <- (N2Nat.id (word_payload
    (mem_getN tn (lp_mem (lp_load_windowN tn c K))
      (fixture_tape_base + i)))).
  rewrite Hcell.
  reflexivity.
Qed.

Lemma WindowTapeWN_loop_mem0 :
  forall tn c K,
    (forall z, a_tape c z < 8) ->
    WindowTapeWN tn (loop_mem0 tn c K) c K tn.
Proof.
  intros tn c K Hlt8. unfold loop_mem0.
  apply load_window_windowtapeN. exact Hlt8.
Qed.

Lemma WindowTapeWN_loop_mem1 :
  forall tn c K,
    (forall z, a_tape c z < 8) ->
    WindowTapeWN tn (loop_mem1 tn c K) c K tn.
Proof.
  intros tn c K Hlt8. unfold loop_mem1.
  apply (WindowTapeWN_mem_set_below tn (loop_mem0 tn c K) c K tn 100
    (nan_mkwordN (N.of_nat (a_state c)) 10)).
  - lia.
  - unfold tape_lo. lia.
  - apply WindowTapeWN_loop_mem0. exact Hlt8.
Qed.

Lemma WindowTapeWN_loop_mem2 :
  forall tn c K head,
    (forall z, a_tape c z < 8) ->
    WindowTapeWN tn (loop_mem2 tn c K head) c K tn.
Proof.
  intros tn c K head Hlt8. unfold loop_mem2.
  apply (WindowTapeWN_mem_set_below tn (loop_mem1 tn c K) c K tn 101
    (nan_mkwordN (N.of_nat head) 10)).
  - lia.
  - unfold tape_lo. lia.
  - apply WindowTapeWN_loop_mem1. exact Hlt8.
Qed.

Lemma WindowTapeWN_loop_mem3 :
  forall tn c K head,
    (forall z, a_tape c z < 8) ->
    WindowTapeWN tn (loop_mem3 tn c K head) c K tn.
Proof.
  intros tn c K head Hlt8. unfold loop_mem3.
  apply (WindowTapeWN_mem_set_below tn (loop_mem2 tn c K head) c K tn 102
    (nan_mkwordN 0%N 10)).
  - lia.
  - unfold tape_lo. lia.
  - apply WindowTapeWN_loop_mem2. exact Hlt8.
Qed.

Lemma WindowTapeWN_lp_loop_init_memN :
  forall tn c K head,
    (forall z, a_tape c z < 8) ->
    WindowTapeWN tn (lp_loop_init_memN tn c K head) c K tn.
Proof.
  intros tn c K head Hlt8. unfold lp_loop_init_memN.
  apply (WindowTapeWN_mem_set_below tn (loop_mem3 tn c K head) c K tn 103
    (nan_mkwordN 7%N 10)).
  - lia.
  - unfold tape_lo. lia.
  - apply WindowTapeWN_loop_mem3. exact Hlt8.
Qed.

(** ** Control-cell payloads *)

Lemma loop_mem0_payload99 :
  forall tn c K,
    word_payload (mem_getN tn (loop_mem0 tn c K) 99) = N.of_nat tape_lo.
Proof.
  intros tn c K.
  unfold loop_mem0.
  apply N2Nat.inj.
  rewrite Nat2N.id.
  change (payload_word (mem_getN tn (lp_mem (lp_load_windowN tn c K)) 99) =
    tape_lo).
  rewrite (lp_load_windowN_mem_get_image tn c K 99).
  2: { unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia. }
  rewrite (nth_image_of_tape_below (window_tapeN tn c K) 99)
    by (unfold tape_lo; lia).
  change (payload_word (literal_word_at tape_base_addr) = fixture_tape_base).
  exact literal_tbase_cell.
Qed.

Lemma loop_mem0_payload102 :
  forall tn c K,
    word_payload (mem_getN tn (loop_mem0 tn c K) 102) = 0%N.
Proof.
  intros tn c K.
  unfold loop_mem0.
  apply N2Nat.inj.
  change (payload_word (mem_getN tn (lp_mem (lp_load_windowN tn c K)) 102) =
    0).
  rewrite (lp_load_windowN_mem_get_image tn c K 102).
  2: { unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia. }
  rewrite (nth_image_of_tape_below (window_tapeN tn c K) 102)
    by (unfold tape_lo; lia).
  change (payload_word (literal_word_at action_halt_addr) = 0).
  exact literal_halt_cell.
Qed.

Lemma loop_mem1_payload100 :
  forall tn c K,
    a_state c < 23 ->
    word_payload (mem_getN tn (loop_mem1 tn c K) 100) =
    N.of_nat (a_state c).
Proof.
  intros tn c K Hst.
  unfold loop_mem1.
  rewrite (mem_getN_mem_setN_data tn (loop_mem0 tn c K) 100
    (nan_mkwordN (N.of_nat (a_state c)) 10)
    (MemP_wfN_loop_mem0 tn c K)
    ltac:(unfold code_hi; lia) ltac:(unfold data_hi; lia)).
  apply nan_mkwordN_payload_small.
  apply nat_lt_two32_N.
  apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma loop_mem1_payload99 :
  forall tn c K,
    word_payload (mem_getN tn (loop_mem1 tn c K) 99) = N.of_nat tape_lo.
Proof.
  intros tn c K.
  unfold loop_mem1.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem0 tn c K) 100
    (nan_mkwordN (N.of_nat (a_state c)) 10) 99
    (MemP_wfN_loop_mem0 tn c K)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem0_payload99.
Qed.

Lemma loop_mem1_payload102 :
  forall tn c K,
    word_payload (mem_getN tn (loop_mem1 tn c K) 102) = 0%N.
Proof.
  intros tn c K.
  unfold loop_mem1.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem0 tn c K) 100
    (nan_mkwordN (N.of_nat (a_state c)) 10) 102
    (MemP_wfN_loop_mem0 tn c K)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem0_payload102.
Qed.

Lemma loop_mem2_payload100 :
  forall tn c K head,
    a_state c < 23 ->
    word_payload (mem_getN tn (loop_mem2 tn c K head) 100) =
    N.of_nat (a_state c).
Proof.
  intros tn c K head Hst.
  unfold loop_mem2.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem1 tn c K) 101
    (nan_mkwordN (N.of_nat head) 10) 100
    (MemP_wfN_loop_mem1 tn c K)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem1_payload100. exact Hst.
Qed.

Lemma loop_mem2_payload101 :
  forall tn c K head,
    head < 2 ^ 32 ->
    word_payload (mem_getN tn (loop_mem2 tn c K head) 101) =
    N.of_nat head.
Proof.
  intros tn c K head Hhead.
  unfold loop_mem2.
  rewrite (mem_getN_mem_setN_data tn (loop_mem1 tn c K) 101
    (nan_mkwordN (N.of_nat head) 10)
    (MemP_wfN_loop_mem1 tn c K)
    ltac:(unfold code_hi; lia) ltac:(unfold data_hi; lia)).
  apply nan_mkwordN_payload_small.
  apply nat_lt_two32_N. exact Hhead.
Qed.

Lemma loop_mem2_payload99 :
  forall tn c K head,
    word_payload (mem_getN tn (loop_mem2 tn c K head) 99) = N.of_nat tape_lo.
Proof.
  intros tn c K head.
  unfold loop_mem2.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem1 tn c K) 101
    (nan_mkwordN (N.of_nat head) 10) 99
    (MemP_wfN_loop_mem1 tn c K)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem1_payload99.
Qed.

Lemma loop_mem2_payload102 :
  forall tn c K head,
    word_payload (mem_getN tn (loop_mem2 tn c K head) 102) = 0%N.
Proof.
  intros tn c K head.
  unfold loop_mem2.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem1 tn c K) 101
    (nan_mkwordN (N.of_nat head) 10) 102
    (MemP_wfN_loop_mem1 tn c K)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem1_payload102.
Qed.

Lemma loop_mem3_payload100 :
  forall tn c K head,
    a_state c < 23 ->
    word_payload (mem_getN tn (loop_mem3 tn c K head) 100) =
    N.of_nat (a_state c).
Proof.
  intros tn c K head Hst.
  unfold loop_mem3.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem2 tn c K head) 102
    (nan_mkwordN 0%N 10) 100
    (MemP_wfN_loop_mem2 tn c K head)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem2_payload100. exact Hst.
Qed.

Lemma loop_mem3_payload101 :
  forall tn c K head,
    head < 2 ^ 32 ->
    word_payload (mem_getN tn (loop_mem3 tn c K head) 101) =
    N.of_nat head.
Proof.
  intros tn c K head Hhead.
  unfold loop_mem3.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem2 tn c K head) 102
    (nan_mkwordN 0%N 10) 101
    (MemP_wfN_loop_mem2 tn c K head)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem2_payload101. exact Hhead.
Qed.

Lemma loop_mem3_payload102 :
  forall tn c K head,
    word_payload (mem_getN tn (loop_mem3 tn c K head) 102) = 0%N.
Proof.
  intros tn c K head.
  unfold loop_mem3.
  rewrite (mem_getN_mem_setN_data tn (loop_mem2 tn c K head) 102
    (nan_mkwordN 0%N 10)
    (MemP_wfN_loop_mem2 tn c K head)
    ltac:(unfold code_hi; lia) ltac:(unfold data_hi; lia)).
  apply nan_mkwordN_payload_small.
  change (0 < 2 ^ 32)%N.
  apply N_lt_two32_of_nat.
  change (0 < 2 ^ 32).
  apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma loop_mem3_payload99 :
  forall tn c K head,
    word_payload (mem_getN tn (loop_mem3 tn c K head) 99) = N.of_nat tape_lo.
Proof.
  intros tn c K head.
  unfold loop_mem3.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem2 tn c K head) 102
    (nan_mkwordN 0%N 10) 99
    (MemP_wfN_loop_mem2 tn c K head)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem2_payload99.
Qed.

Lemma lp_loop_init_memN_payload100 :
  forall tn c K head,
    a_state c < 23 ->
    word_payload (mem_getN tn (lp_loop_init_memN tn c K head) 100) =
    N.of_nat (a_state c).
Proof.
  intros tn c K head Hst.
  unfold lp_loop_init_memN.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem3 tn c K head) 103
    (nan_mkwordN 7%N 10) 100
    (MemP_wfN_loop_mem3 tn c K head)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem3_payload100. exact Hst.
Qed.

Lemma lp_loop_init_memN_payload101 :
  forall tn c K head,
    head < 2 ^ 32 ->
    word_payload (mem_getN tn (lp_loop_init_memN tn c K head) 101) =
    N.of_nat head.
Proof.
  intros tn c K head Hhead.
  unfold lp_loop_init_memN.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem3 tn c K head) 103
    (nan_mkwordN 7%N 10) 101
    (MemP_wfN_loop_mem3 tn c K head)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem3_payload101. exact Hhead.
Qed.

Lemma lp_loop_init_memN_payload102 :
  forall tn c K head,
    word_payload (mem_getN tn (lp_loop_init_memN tn c K head) 102) = 0%N.
Proof.
  intros tn c K head.
  unfold lp_loop_init_memN.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem3 tn c K head) 103
    (nan_mkwordN 7%N 10) 102
    (MemP_wfN_loop_mem3 tn c K head)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem3_payload102.
Qed.

Lemma lp_loop_init_memN_payload99 :
  forall tn c K head,
    word_payload (mem_getN tn (lp_loop_init_memN tn c K head) 99) =
    N.of_nat tape_lo.
Proof.
  intros tn c K head.
  unfold lp_loop_init_memN.
  rewrite (mem_getN_mem_setN_low_neq tn (loop_mem3 tn c K head) 103
    (nan_mkwordN 7%N 10) 99
    (MemP_wfN_loop_mem3 tn c K head)
    ltac:(unfold tape_lo; lia) ltac:(unfold tape_lo; lia) ltac:(lia)).
  apply loop_mem3_payload99.
Qed.

(** ** VM view of the N loop entry state *)

Definition vm_of_lp_loop_initN
    (tn : nat) (c : AddressConfig) (K n head : nat) : VM :=
  {| vm_pc := 0;
     vm_reg := fun r => match r with
                       | 2 => head
                       | 13 => 1
                       | _ => 0
                       end;
     vm_mem := fun a => payload_word
       (mem_getN tn (lp_mem (lp_loop_initN tn c K n head)) a);
     vm_zf := false;
     vm_lf := false;
     vm_halted := false;
     vm_link := 0 |}.

Lemma vm_to_nstate_loop_initN :
  forall tn c K n head,
    vm_to_nstate (vm_of_lp_loop_initN tn c K n head) =
    lp_nstateN tn (lp_loop_initN tn c K n head) head.
Proof.
  intros tn c K n head.
  unfold vm_to_nstate, lp_nstateN, vm_of_lp_loop_initN.
  unfold lp_loop_initN.
  cbn [n_state n_head n_halt n_mem vm_mem vm_reg lp_mem].
  reflexivity.
Qed.

Lemma vm_of_loop_init_entry_okN :
  forall tn c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < tn ->
    tape_lo + tn <= 2 ^ 32 ->
    entry_ok (vm_of_lp_loop_initN tn c K n head)
      fixture_table fixture_table_base fixture_tape_base.
Proof.
  intros tn c K n head Hst Hhalt Hhead Hpos Hsucc Htn.
  assert (Hhead32 : head < 2 ^ 32) by lia.
  assert (Hp101 := lp_loop_init_memN_payload101 tn c K head Hhead32).
  assert (Hp99 := lp_loop_init_memN_payload99 tn c K head).
  assert (Htable : forall i, i < 184 ->
      TableRowInvN tn (lp_mem (lp_loop_initN tn c K n head)) i).
  { intros i Hi. exact (TableRowInvN_lp_loop_init_memN tn c K head i Hi). }
  unfold entry_ok, vm_of_lp_loop_initN.
  unfold lp_loop_initN.
  cbn [vm_reg vm_mem vm_halted lp_mem].
  split; [reflexivity|]. split.
  - change (head = payload_word
      (mem_getN tn (lp_loop_init_memN tn c K head) 101)).
    unfold payload_word. rewrite Hp101. rewrite Nat2N.id. reflexivity.
  - split; [reflexivity|]. split; [reflexivity|]. split.
    + change (payload_word
        (mem_getN tn (lp_loop_init_memN tn c K head) 99) =
        fixture_tape_base).
      unfold payload_word. rewrite Hp99. rewrite Nat2N.id.
      unfold fixture_tape_base, tape_lo. reflexivity.
    + intros i f Hi Hf.
      assert (Hi184 : i < 184).
      { rewrite <- nan16_rows_length. exact Hi. }
      assert (Hf8 : f < 8).
      { rewrite <- (nan16_rows_nth_len i Hi). exact Hf. }
      change (payload_word
        (mem_getN tn (lp_loop_init_memN tn c K head)
          (fixture_table_base + 8 * i + f)) =
        nth f (nth i nan16_rows []) 0).
      unfold payload_word.
      rewrite (Htable i Hi184 f Hf8).
      rewrite Nat2N.id.
      rewrite (fixture_table_eq_nan16_rows).
      reflexivity.
Qed.

Lemma lp_loop_init_repN :
  forall tn c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < tn ->
    tape_lo + tn <= 2 ^ 32 ->
    nstate_window_rep_boundedN tn fixture_table_base fixture_tape_base K tn c
      (lp_nstateN tn (lp_loop_initN tn c K n head) head).
Proof.
  intros tn c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc Htn.
  assert (Hhead32 : head < 2 ^ 32) by lia.
  assert (HheadZ : (a_head c + Z.of_nat K)%Z = Z.of_nat head) by lia.
  assert (Hnstate : payload_word
      (mem_getN tn (lp_mem (lp_loop_initN tn c K n head))
        action_state_addr) = a_state c).
  { unfold lp_loop_initN. cbn [lp_mem].
    change (N.to_nat (word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 100)) = a_state c).
    rewrite (lp_loop_init_memN_payload100 tn c K head Hst).
    rewrite Nat2N.id. reflexivity. }
  assert (Hnhead : head =
      Z.to_nat (a_head c + Z.of_nat K)).
  { rewrite HheadZ. symmetry. apply Nat2Z.id. }
  assert (HposZ : (0 <= a_head c + Z.of_nat K)%Z).
  { rewrite HheadZ. apply Zle_0_nat. }
  assert (Hnhalt : payload_word
      (mem_getN tn (lp_mem (lp_loop_initN tn c K n head))
        action_halt_addr) = (if a_halted c then 1 else 0)).
  { unfold lp_loop_initN. cbn [lp_mem].
    change (N.to_nat (word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head) 102)) =
      (if a_halted c then 1 else 0)).
    rewrite (lp_loop_init_memN_payload102 tn c K head).
    rewrite Hhalt. reflexivity. }
  assert (Hwin : forall z : Z, (0 <= z + Z.of_nat K)%Z ->
      Z.to_nat (z + Z.of_nat K) < tn ->
      (fun a => payload_word
        (mem_getN tn (lp_mem (lp_loop_initN tn c K n head)) a))
        (win_addr fixture_tape_base K z) = a_tape c z).
  { intros z Hz Hlt.
    unfold payload_word.
    change (N.to_nat (word_payload
      (mem_getN tn (lp_mem (lp_loop_initN tn c K n head))
        (win_addr fixture_tape_base K z))) = a_tape c z).
    assert (Hi : Z.to_nat (z + Z.of_nat K) < tn) by exact Hlt.
    assert (Haddr : win_addr fixture_tape_base K z =
        tape_lo + Z.to_nat (z + Z.of_nat K)).
    { unfold win_addr, fixture_tape_base, tape_lo. reflexivity. }
    unfold lp_loop_initN. cbn [lp_mem].
    rewrite Haddr.
    rewrite (WindowTapeWN_lp_loop_init_memN tn c K head Hlt8
      (Z.to_nat (z + Z.of_nat K)) Hi).
    rewrite Nat2N.id.
    assert (HzK : (Z.of_nat (Z.to_nat (z + Z.of_nat K)) =
        z + Z.of_nat K)%Z) by (apply Z2Nat.id; exact Hz).
    rewrite HzK.
    replace (z + Z.of_nat K - Z.of_nat K)%Z with z by lia.
    reflexivity. }
  assert (Htable : table_mem_at fixture_table_base nan16_rows
      (fun a => payload_word
        (mem_getN tn (lp_mem (lp_loop_initN tn c K n head)) a))).
  { intros i f Hi Hf.
    assert (Hi184 : i < 184).
    { rewrite <- nan16_rows_length. exact Hi. }
    assert (Hf8 : f < 8).
    { rewrite <- (nan16_rows_nth_len i Hi). exact Hf. }
    unfold payload_word.
    change (N.to_nat (word_payload
      (mem_getN tn (lp_mem (lp_loop_initN tn c K n head))
        (fixture_table_base + 8 * i + f))) =
      nth f (nth i nan16_rows []) 0).
    unfold lp_loop_initN. cbn [lp_mem].
    change (N.to_nat (word_payload
      (mem_getN tn (lp_loop_init_memN tn c K head)
        (fixture_table_base + 8 * i + f))) =
      nth f (nth i nan16_rows []) 0).
    rewrite (TableRowInvN_lp_loop_init_memN tn c K head i Hi184 f Hf8).
    rewrite Nat2N.id.
    rewrite (fixture_table_eq_nan16_rows).
    reflexivity. }
  assert (Hheadtn : head < tn) by lia.
  unfold nstate_window_rep_boundedN, lp_nstateN.
  split; [exact Hnstate|].
  split; [exact Hnhead|].
  split; [exact HposZ|].
  split; [exact Hheadtn|].
  split; [exact Hnhalt|].
  split; [exact Hnhalt|].
  split; [exact Hwin|].
  exact Htable.
Qed.

Lemma lp_loop_initN_256 :
  forall c K n head,
    lp_loop_initN 256 c K n head = lp_loop_init c K n head.
Proof.
  intros c K n head.
  unfold lp_loop_initN, lp_loop_init, lp_loop_init_memN, lp_loop_init_mem,
    lp_loop_init_regsN, lp_loop_init_regs, loop_mem3, loop_mem2, loop_mem1,
    loop_mem0.
  rewrite lp_load_windowN_256.
  rewrite !mem_setN_256.
  reflexivity.
Qed.

Print Assumptions MemP_wfN_lp_loop_init_memN.
Print Assumptions TableRowInvN_lp_loop_init_memN.
Print Assumptions WindowTapeWN_lp_loop_init_memN.
Print Assumptions vm_of_loop_init_entry_okN.
Print Assumptions lp_loop_init_repN.
Print Assumptions lp_loop_initN_256.
