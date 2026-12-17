(** * Bounded-window loader for the literal interpreter

    The concrete fixture run starts from [lp_reset], whose tape block is
    the fixed literal image.  This module starts the universality lift by
    loading an arbitrary 256-cell source window into that block.

    The final universality theorem quantifies a window depth [K] and a
    signed source tape [a_tape].  A window fits the literal machine only
    when its 256 cells are the ones the run visits; that is the bounded
    representative of the still-open finite-memory/unbounded-tape bridge.

    Results:

      - [lp_load_tape] replaces the tape block of [reset_mem];
      - [MemP_wf_lp_load_tape] and [Rlp_lp_load_window] show the loaded
        state still satisfies the executor invariants;
      - [lp_load_window_tape] proves the loaded memory realizes
        [win_mem] at every one of the 256 tape addresses;
      - [bounded_window_bridge] applies [lp_run_refines] to any loaded
        window, leaving only the safety certificate as a hypothesis. *)

From Coq Require Import List Arith Bool Lia NArith String ZArith.
Import ListNotations.
From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralImage MinskyNaN16LiteralPuts
  MinskyNaN16RunConcrete MinskyNaN16Window MinskyAddressRefinement.

Open Scope nat_scope.

(** ** The literal tape-word constructor

    The payload projection ignores the head, so a window cell is stored
    as [nan_mkwordN (N.of_nat x) 0]. *)

Definition tape_word (x : nat) : N :=
  nan_mkwordN (N.of_nat x) 0.

Lemma payload_word_tape_word :
  forall (x : nat), payload_word (tape_word x) = (x mod 2 ^ 32)%nat.
Proof.
  intros x. unfold tape_word, payload_word.
  rewrite nan_mkwordN_payload.
  rewrite N2Nat.inj_mod.
  rewrite N2Nat.inj_pow.
  rewrite Nat2N.id.
  reflexivity.
Qed.

(** ** Loading an arbitrary tape block *)

Definition lp_load_tape (tape : list N) : LPState :=
  {| lp_pc := 0;
     lp_reg := regs0;
     lp_mem :=
       {| mp_low := mp_low reset_mem;
          mp_data := mp_data reset_mem;
          mp_pad := mp_pad reset_mem;
          mp_tape := firstn 256 (tape ++ repeat 0%N 256);
          mp_str := mp_str reset_mem |};
     lp_k := 0;
     lp_halted := false;
     lp_out := EmptyString |}.

Definition window_tape (c : AddressConfig) (K : nat) : list N :=
  map (fun i =>
         tape_word (win_mem c fixture_tape_base K
                      (fixture_tape_base + i)))
      (seq 0 256).

Definition lp_load_window (c : AddressConfig) (K : nat) : LPState :=
  lp_load_tape (window_tape c K).

Lemma MemP_wf_lp_load_tape :
  forall tape, MemP_wf (lp_mem (lp_load_tape tape)).
Proof.
  intro tape. unfold MemP_wf, lp_load_tape.
  cbn [lp_mem mp_low mp_data mp_pad mp_tape mp_str].
  destruct MemP_wf_reset as (H1 & H2 & H3 & H4 & H5).
  repeat split; try assumption.
  rewrite length_firstn, length_app.
  cbn [length repeat].
  rewrite Nat.min_l by (rewrite Nat.add_comm; apply Nat.le_add_r).
  reflexivity.
Qed.

Lemma Rlp_core_lp_load_tape :
  forall tape,
    Rlp_core (lp_load_tape tape) (vm_of_lp (lp_load_tape tape)).
Proof.
  intro tape. constructor.
  - reflexivity.
  - intros i Hi.
    change (0%nat = Nat.modulo (N.to_nat (lget_regN regs0 i)) (2 ^ 32)%nat).
    rewrite lget_regN_regs0.
    symmetry. apply Nat.mod_0_l. exact two32_neq_0.
  - change (0%nat = Nat.modulo (N.to_nat (lget_regN regs0 15)) (2 ^ 32)%nat).
    rewrite lget_regN_regs0.
    symmetry. apply Nat.mod_0_l. exact two32_neq_0.
  - change (0%nat = N.to_nat (lget_regN regs0 15)).
    rewrite lget_regN_regs0. reflexivity.
  - reflexivity.
  - reflexivity.
  - change (Nat.lt 0 4). lia.
  - reflexivity.
  - intros i Hi.
    change (Nat.lt (N.to_nat (lget_regN regs0 i)) (2 ^ 32)%nat).
    rewrite lget_regN_regs0.
    pose proof one_lt_two32. lia.
Qed.

Lemma Rlp_lp_load_tape :
  forall tape, Rlp (lp_load_tape tape) (vm_of_lp (lp_load_tape tape)).
Proof.
  intro tape.
  apply R_of_core_mem.
  - apply Rlp_core_lp_load_tape.
  - apply vm_mem_of_lp.
Qed.

Lemma Rlp_lp_load_window :
  forall c K, Rlp (lp_load_window c K) (vm_of_lp (lp_load_window c K)).
Proof. intros c K. apply Rlp_lp_load_tape. Qed.

(** ** Tape-cell projection *)

Lemma mem_get_tape :
  forall (m : MemP) i,
    i < 256 ->
    mem_get m (fixture_tape_base + i) = nth i (mp_tape m) 0%N.
Proof.
  intros m i Hi.
  unfold mem_get, tape_lo, data_hi, code_hi, tape_hi, str_lo,
    fixture_tape_base.
  assert (E1 : (4096 + i <? 4096) = false)
    by (apply Nat.ltb_ge; lia).
  assert (E4 : (4096 + i <? 4352) = true)
    by (apply Nat.ltb_lt; lia).
  rewrite E1, E4.
  replace (4096 + i - 4096) with i by lia.
  reflexivity.
Qed.

Lemma nth_window_tape :
  forall c K i,
    i < 256 ->
    nth i (firstn 256 (window_tape c K ++ repeat 0%N 256)) 0%N =
    tape_word (win_mem c fixture_tape_base K (fixture_tape_base + i)).
Proof.
  intros c K i Hi.
  rewrite nth_firstn_lt by exact Hi.
  rewrite app_nth1.
  - unfold window_tape.
    rewrite nth_map_seq_lt by exact Hi.
    replace (0 + i) with i by lia.
    reflexivity.
  - unfold window_tape. rewrite length_map, length_seq. exact Hi.
Qed.

Lemma lp_load_window_tape :
  forall c K i,
    i < 256 ->
    win_mem c fixture_tape_base K (fixture_tape_base + i) < 2 ^ 32 ->
    payload_word (mem_get (lp_mem (lp_load_window c K))
                   (fixture_tape_base + i)) =
    win_mem c fixture_tape_base K (fixture_tape_base + i).
Proof.
  intros c K i Hi Hb.
  unfold lp_load_window, lp_load_tape.
  rewrite mem_get_tape by exact Hi.
  change (payload_word
    (nth i (firstn 256 (window_tape c K ++ repeat 0%N 256)) 0%N) =
    win_mem c fixture_tape_base K (fixture_tape_base + i)).
  rewrite nth_window_tape by exact Hi.
  rewrite payload_word_tape_word.
  apply Nat.mod_small. exact Hb.
Qed.

Lemma lp_load_window_vm_tape :
  forall c K i,
    i < 256 ->
    win_mem c fixture_tape_base K (fixture_tape_base + i) < 2 ^ 32 ->
    vm_mem (vm_of_lp (lp_load_window c K)) (fixture_tape_base + i) =
    win_mem c fixture_tape_base K (fixture_tape_base + i).
Proof.
  intros c K i Hi Hb.
  rewrite vm_mem_of_lp, lp_mem_at_eq.
  apply lp_load_window_tape; assumption.
Qed.

(** ** Code and table preservation

    The loader only replaces the tape block.  Every address below
    [fixture_tape_base] therefore still reads the reset image, and the
    fixture program decodes identically for every loaded window. *)

Lemma mem_get_lp_load_window_lt :
  forall c K a,
    a < fixture_tape_base ->
    mem_get (lp_mem (lp_load_window c K)) a = mem_get reset_mem a.
Proof.
  intros c K a Ha.
  unfold lp_load_window, lp_load_tape.
  unfold mem_get, tape_lo, data_hi, code_hi, pad_lo, tape_hi, str_lo,
    fixture_tape_base in *.
  assert (E1 : (a <? 4096) = true) by (apply Nat.ltb_lt; exact Ha).
  rewrite E1.
  destruct (a <? 1576) eqn:E2;
    destruct (a <? 99) eqn:E3;
    reflexivity.
Qed.

Lemma lp_load_window_decode :
  forall c K i,
    i < 99 ->
    decode_word_p (mem_get (lp_mem (lp_load_window c K)) i) =
    nth_error fixture_prog_full i.
Proof.
  intros c K i Hi.
  rewrite mem_get_lp_load_window_lt by (unfold fixture_tape_base; lia).
  rewrite mem_get_reset by lia.
  change (decode_word_p (literal_word_at i) = nth_error fixture_prog_full i).
  rewrite decode_full_pointwise by exact Hi.
  symmetry. apply nth_error_nth'.
  destruct literal_full_code_decodes as (_ & _ & Hlen).
  rewrite Hlen. exact Hi.
Qed.

(** ** Conditional bounded-window refinement *)

Theorem bounded_window_bridge :
  forall c K fuel,
    lp_run_safe fuel (lp_load_window c K) fixture_prog_full ->
    Rlp (lp_run fuel (lp_load_window c K))
        (vm_run_p fuel fixture_prog_full (vm_of_lp (lp_load_window c K))) /\
    List.length (lp_reg (lp_run fuel (lp_load_window c K))) = 16 /\
    MemP_wf (lp_mem (lp_run fuel (lp_load_window c K))).
Proof.
  intros c K fuel Hsafe.
  apply lp_run_refines.
  - apply Rlp_lp_load_window.
  - reflexivity.
  - apply MemP_wf_lp_load_tape.
  - exact Hsafe.
Qed.

Print Assumptions bounded_window_bridge.

(** ** A global flag-bound invariant

    [lp_k] is always a two-bit packed flag word.  This holds for every
    instruction and therefore for every run from a loaded window,
    independent of the tape data. *)

Lemma lp_exec_k_lt4 :
  forall L ins,
    lp_k L < 4 ->
    lp_k (lp_exec L ins) < 4.
Proof.
  intros L ins H. destruct ins; cbn; try exact H;
    try (apply pack_k_lt_4).
Qed.

Lemma lp_run_k_lt4 :
  forall fuel L,
    lp_k L < 4 ->
    lp_k (lp_run fuel L) < 4.
Proof.
  induction fuel as [|fuel IH]; intros L H.
  - cbn. exact H.
  - cbn [lp_run]. destruct (lp_halted L) eqn:E.
    + exact H.
    + unfold lp_step.
      destruct (decode_word_p (mem_get (lp_mem L) (lp_pc L))) as [ins|].
      * apply IH. apply lp_exec_k_lt4. exact H.
      * apply IH. exact H.
Qed.

Lemma lp_load_window_k :
  forall c K, lp_k (lp_load_window c K) = 0.
Proof. intros. reflexivity. Qed.

Lemma lp_run_k_lt4_loaded :
  forall c K fuel, lp_k (lp_run fuel (lp_load_window c K)) < 4.
Proof.
  intros c K fuel.
  apply lp_run_k_lt4.
  rewrite lp_load_window_k. lia.
Qed.

Print Assumptions lp_run_k_lt4_loaded.

(** ** Literal/VM halting bridge

    [lp_run_refines] gives the representation relation between the
    literal executor and the Coq VM.  Projecting its halted component is
    the literal half of the bounded-window universality interface. *)

Theorem bounded_window_halted_bridge :
  forall c K fuel,
    lp_run_safe fuel (lp_load_window c K) fixture_prog_full ->
    lp_halted (lp_run fuel (lp_load_window c K)) =
    vm_halted (vm_run_p fuel fixture_prog_full
      (vm_of_lp (lp_load_window c K))).
Proof.
  intros c K fuel Hsafe.
  destruct (lp_run_refines fuel (lp_load_window c K)
    (vm_of_lp (lp_load_window c K)) fixture_prog_full
    (Rlp_lp_load_window c K) eq_refl
    (MemP_wf_lp_load_tape (window_tape c K)) Hsafe)
    as [HR _].
  unfold Rlp, R in HR.
  destruct HR as (_ & _ & _ & _ & _ & _ & _ & _ & Hhalt & _).
  symmetry. exact Hhalt.
Qed.

Corollary bounded_window_halts_iff :
  forall c K fuel,
    lp_run_safe fuel (lp_load_window c K) fixture_prog_full ->
    (lp_halted (lp_run fuel (lp_load_window c K)) = true <->
     vm_halted (vm_run_p fuel fixture_prog_full
       (vm_of_lp (lp_load_window c K))) = true).
Proof.
  intros c K fuel Hsafe.
  rewrite (bounded_window_halted_bridge c K fuel Hsafe).
  reflexivity.
Qed.

Print Assumptions bounded_window_halted_bridge.
Print Assumptions bounded_window_halts_iff.

(** ** N-parameterized loading *)

Definition lp_load_tapeN (tn : nat) (tape : list N) : LPState :=
  {| lp_pc := 0;
     lp_reg := regs0;
     lp_mem :=
       {| mp_low := mp_low reset_mem;
          mp_data := mp_data reset_mem;
          mp_pad := mp_pad reset_mem;
          mp_tape := firstn tn (tape ++ repeat 0%N tn);
          mp_str := mp_str reset_mem |};
     lp_k := 0;
     lp_halted := false;
     lp_out := EmptyString |}.

Definition window_tapeN (tn : nat) (c : AddressConfig) (K : nat) : list N :=
  map (fun i =>
         tape_word (win_mem c fixture_tape_base K
                      (fixture_tape_base + i)))
      (seq 0 tn).

Definition lp_load_windowN (tn : nat) (c : AddressConfig) (K : nat) : LPState :=
  lp_load_tapeN tn (window_tapeN tn c K).

Lemma lp_load_tapeN_256 :
  forall tape, lp_load_tapeN 256 tape = lp_load_tape tape.
Proof. intro tape. reflexivity. Qed.

Lemma lp_load_windowN_256 :
  forall c K, lp_load_windowN 256 c K = lp_load_window c K.
Proof.
  intros c K. unfold lp_load_windowN, lp_load_window, window_tapeN,
    window_tape. rewrite lp_load_tapeN_256. reflexivity.
Qed.

Lemma MemP_wfN_lp_load_tapeN :
  forall tn tape, MemP_wfN tn (lp_mem (lp_load_tapeN tn tape)).
Proof.
  intros tn tape. unfold MemP_wfN, lp_load_tapeN.
  cbn [lp_mem mp_low mp_data mp_pad mp_tape mp_str].
  destruct MemP_wf_reset as (H1 & H2 & H3 & H4 & H5).
  repeat split; try assumption.
  rewrite length_firstn, length_app, repeat_length.
  rewrite Nat.min_l by lia. reflexivity.
Qed.

Lemma Rlp_core_lp_load_tapeN :
  forall tn tape,
    Rlp_core (lp_load_tapeN tn tape) (vm_of_lp (lp_load_tapeN tn tape)).
Proof.
  intros tn tape. constructor.
  - reflexivity.
  - intros i Hi.
    change (0%nat = Nat.modulo (N.to_nat (lget_regN regs0 i)) (2 ^ 32)%nat).
    rewrite lget_regN_regs0.
    symmetry. apply Nat.mod_0_l. exact two32_neq_0.
  - change (0%nat = Nat.modulo (N.to_nat (lget_regN regs0 15)) (2 ^ 32)%nat).
    rewrite lget_regN_regs0.
    symmetry. apply Nat.mod_0_l. exact two32_neq_0.
  - change (0%nat = N.to_nat (lget_regN regs0 15)).
    rewrite lget_regN_regs0. reflexivity.
  - reflexivity.
  - reflexivity.
  - change (Nat.lt 0 4). lia.
  - reflexivity.
  - intros i Hi.
    change (Nat.lt (N.to_nat (lget_regN regs0 i)) (2 ^ 32)%nat).
    rewrite lget_regN_regs0.
    pose proof one_lt_two32. lia.
Qed.

Lemma Rlp_lp_load_tapeN :
  forall tn tape,
    Rlp (lp_load_tapeN tn tape) (vm_of_lp (lp_load_tapeN tn tape)).
Proof.
  intros tn tape.
  apply R_of_core_mem.
  - apply Rlp_core_lp_load_tapeN.
  - apply vm_mem_of_lp.
Qed.

Lemma Rlp_lp_load_windowN :
  forall tn c K,
    Rlp (lp_load_windowN tn c K) (vm_of_lp (lp_load_windowN tn c K)).
Proof. intros tn c K. apply Rlp_lp_load_tapeN. Qed.

Lemma mem_getN_tape :
  forall tn m i,
    i < tn ->
    mem_getN tn m (fixture_tape_base + i) = nth i (mp_tape m) 0%N.
Proof.
  intros tn m i Hi.
  unfold mem_getN, data_hi, code_hi, tape_hi_of, tape_lo,
    fixture_tape_base.
  assert (E1 : (4096 + i <? 4096) = false)
    by (apply Nat.ltb_ge; lia).
  assert (E4 : (4096 + i <? 4096 + tn) = true)
    by (apply Nat.ltb_lt; lia).
  rewrite E1, E4.
  replace (4096 + i - 4096) with i by lia.
  reflexivity.
Qed.

Lemma nth_window_tapeN :
  forall tn c K i,
    i < tn ->
    nth i (firstn tn (window_tapeN tn c K ++ repeat 0%N tn)) 0%N =
    tape_word (win_mem c fixture_tape_base K (fixture_tape_base + i)).
Proof.
  intros tn c K i Hi.
  rewrite nth_firstn_lt by exact Hi.
  rewrite app_nth1.
  - unfold window_tapeN.
    rewrite nth_map_seq_lt by exact Hi.
    replace (0 + i) with i by lia.
    reflexivity.
  - unfold window_tapeN. rewrite length_map, length_seq. exact Hi.
Qed.

Lemma lp_load_windowN_tape :
  forall tn c K i,
    i < tn ->
    win_mem c fixture_tape_base K (fixture_tape_base + i) < 2 ^ 32 ->
    payload_word
      (mem_getN tn (lp_mem (lp_load_windowN tn c K))
        (fixture_tape_base + i)) =
    win_mem c fixture_tape_base K (fixture_tape_base + i).
Proof.
  intros tn c K i Hi Hb.
  unfold lp_load_windowN, lp_load_tapeN.
  rewrite mem_getN_tape by exact Hi.
  change (payload_word
    (nth i (firstn tn (window_tapeN tn c K ++ repeat 0%N tn)) 0%N) =
    win_mem c fixture_tape_base K (fixture_tape_base + i)).
  rewrite nth_window_tapeN by exact Hi.
  rewrite payload_word_tape_word.
  apply Nat.mod_small. exact Hb.
Qed.

Print Assumptions MemP_wfN_lp_load_tapeN.
Print Assumptions Rlp_lp_load_windowN.
Print Assumptions lp_load_windowN_tape.

Lemma win_mem_at :
  forall c base K i,
    win_mem c base K (base + i) = a_tape c (Z.of_nat i - Z.of_nat K).
Proof.
  intros c base K i. unfold win_mem.
  replace (base + i - base) with i by lia.
  reflexivity.
Qed.

Lemma lp_load_windowN_window :
  forall tn c K,
    (forall i, i < tn ->
      win_mem c fixture_tape_base K (fixture_tape_base + i) < 2 ^ 32) ->
    forall i, i < tn ->
      word_payload
        (mem_getN tn (lp_mem (lp_load_windowN tn c K)) (tape_lo + i)) =
      N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)).
Proof.
  intros tn c K Hb i Hi.
  change (word_payload
    (mem_getN tn (lp_mem (lp_load_windowN tn c K))
      (fixture_tape_base + i)) =
    N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K))).
  rewrite (lp_load_windowN_tape tn c K i Hi (Hb i Hi)).
  rewrite (win_mem_at c fixture_tape_base K i).
  reflexivity.
Qed.

Print Assumptions lp_load_windowN_window.
