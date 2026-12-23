(** * Concrete readiness of the N-parameterized loop initial state

    This module discharges [LPReadyN] for the actual loop-entry state
    [lp_loop_initN].  Every word in [literal_image] is checked to fit
    in 64 bits by a boolean VM computation; the window loader stores
    only [tape_word]s (which are [nan_mkwordN] instances), and the four
    control-cell updates also store [nan_mkwordN] values.  The initial
    register file has length 16 and all entries below [2^32] whenever
    the loop counter parameter [n] is below [2^32].

    Combined with [MinskyNaN16LiteralX86Invariants], this yields an
    actual x86 block-run refinement for loop initial states without any
    per-step address side condition. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralImage
  MinskyNaN16LiteralImageN MinskyNaN16LiteralLoader
  MinskyNaN16LiteralLoaderN MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralWordBounds MinskyNaN16LiteralX86Initial
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86SafeBridge
  MinskyNaN16LiteralBridge MinskyNaN16LiteralLoopFrameN
  MinskyNaN16LiteralLoopRepN MinskyNaN16LiteralLoopIterN
  MinskyAddressRefinement LiteralImageData
  MinskyNaN16LiteralPuts MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralLoopRep MinskyNaN16RunConcrete
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralExecN.

Open Scope nat_scope.

(** ** Every concrete image word fits in 64 bits *)

Definition word_lt64b (w : N) : bool := N.ltb w (2 ^ 64)%N.

Lemma literal_image_lt64b :
  forallb word_lt64b literal_image = true.
Proof. vm_compute. reflexivity. Qed.

Lemma literal_image_nth_lt64 :
  forall i, (nth i literal_image 0%N < 2 ^ 64)%N.
Proof.
  intros i.
  destruct (Nat.lt_ge_cases i (List.length literal_image)) as [Hi | Hi].
  - apply N.ltb_lt.
    apply (forallb_forall_in N word_lt64b literal_image literal_image_lt64b).
    apply nth_In. exact Hi.
  - rewrite nth_overflow by exact Hi.
    cbn. vm_compute. reflexivity.
Qed.

(** ** Bounds for the parameterized image and window tape *)

Lemma image_of_tape_nth_lt64 :
  forall tape,
    (forall i, i < List.length tape ->
      (nth i tape 0%N < 2 ^ 64)%N) ->
    forall a,
      (nth a (image_of_tape tape) 0%N < 2 ^ 64)%N.
Proof.
  intros tape Htape a.
  destruct (Nat.lt_ge_cases a 4096) as [Ha | Hge1].
  - rewrite (nth_image_of_tape_below tape a Ha).
    apply literal_image_nth_lt64.
  - destruct (Nat.lt_ge_cases a (4096 + List.length tape)) as [Ha | Hge2].
    + assert (Hi : a - 4096 < List.length tape) by lia.
      replace a with (4096 + (a - 4096)) by lia.
      rewrite (nth_image_of_tape_tape tape (a - 4096) Hi).
      apply Htape. exact Hi.
    + assert (Hk : a = 4096 + List.length tape +
          (a - (4096 + List.length tape))) by lia.
      rewrite Hk.
      rewrite (nth_image_of_tape_suffix tape
        (a - (4096 + List.length tape))).
      rewrite nth_skipn.
      apply literal_image_nth_lt64.
Qed.

Lemma window_tapeN_nth_lt64 :
  forall tn c K i,
    (nth i (window_tapeN tn c K) 0%N < 2 ^ 64)%N.
Proof.
  intros tn c K i.
  destruct (Nat.lt_ge_cases i (List.length (window_tapeN tn c K)))
    as [Hi | Hi].
  - rewrite (window_tapeN_length tn c K) in Hi.
    unfold window_tapeN in *.
    rewrite nth_map_seq_lt by exact Hi.
    replace (0 + i) with i by lia.
    unfold tape_word.
    apply nan_mkwordN_lt_two64.
  - rewrite nth_overflow by exact Hi.
    cbn. vm_compute. reflexivity.
Qed.

Lemma MemP_words_lt64N_mem_of_tape :
  forall tape,
    (forall i, i < List.length tape ->
      (nth i tape 0%N < 2 ^ 64)%N) ->
    MemP_words_lt64N (List.length tape) (mem_of_tape tape).
Proof.
  intros tape Htape a.
  destruct (Nat.lt_ge_cases a (image_len_of (List.length tape)))
    as [Ha | Hge].
  - rewrite (mem_getN_mem_of_tape tape a Ha).
    apply image_of_tape_nth_lt64; exact Htape.
  - rewrite (mem_getN_high (List.length tape) (mem_of_tape tape) a
      (MemP_wfN_mem_of_tape tape) Hge).
    cbn. vm_compute. reflexivity.
Qed.

Lemma MemP_words_lt64N_mem_of_tape_tn :
  forall tn tape,
    List.length tape = tn ->
    (forall i, i < List.length tape ->
      (nth i tape 0%N < 2 ^ 64)%N) ->
    MemP_words_lt64N tn (mem_of_tape tape).
Proof.
  intros tn tape Hlen Htape.
  rewrite <- Hlen.
  apply MemP_words_lt64N_mem_of_tape. exact Htape.
Qed.

Lemma MemP_words_lt64N_lp_load_windowN :
  forall tn c K,
    MemP_words_lt64N tn (lp_mem (lp_load_windowN tn c K)).
Proof.
  intros tn c K.
  rewrite (lp_mem_lp_load_windowN tn c K).
  apply (MemP_words_lt64N_mem_of_tape_tn tn (window_tapeN tn c K)).
  - apply window_tapeN_length.
  - intros i Hi. apply window_tapeN_nth_lt64.
Qed.

(** ** Word bounds through the four layered loop-init stores *)

Lemma MemP_words_lt64N_loop_mem0 :
  forall tn c K,
    MemP_words_lt64N tn (loop_mem0 tn c K).
Proof.
  intros tn c K. unfold loop_mem0.
  apply MemP_words_lt64N_lp_load_windowN.
Qed.

Lemma MemP_words_lt64N_loop_mem1 :
  forall tn c K,
    MemP_words_lt64N tn (loop_mem1 tn c K).
Proof.
  intros tn c K. unfold loop_mem1.
  eapply MemP_words_lt64N_mem_setN.
  - apply MemP_wfN_loop_mem0.
  - apply MemP_words_lt64N_loop_mem0.
  - unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
  - apply nan_mkwordN_lt_two64.
Qed.

Lemma MemP_words_lt64N_loop_mem2 :
  forall tn c K head,
    MemP_words_lt64N tn (loop_mem2 tn c K head).
Proof.
  intros tn c K head. unfold loop_mem2.
  eapply MemP_words_lt64N_mem_setN.
  - apply MemP_wfN_loop_mem1.
  - apply MemP_words_lt64N_loop_mem1.
  - unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
  - apply nan_mkwordN_lt_two64.
Qed.

Lemma MemP_words_lt64N_loop_mem3 :
  forall tn c K head,
    MemP_words_lt64N tn (loop_mem3 tn c K head).
Proof.
  intros tn c K head. unfold loop_mem3.
  eapply MemP_words_lt64N_mem_setN.
  - apply MemP_wfN_loop_mem2.
  - apply MemP_words_lt64N_loop_mem2.
  - unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
  - apply nan_mkwordN_lt_two64.
Qed.

Lemma MemP_words_lt64N_lp_loop_init_memN :
  forall tn c K head,
    MemP_words_lt64N tn (lp_loop_init_memN tn c K head).
Proof.
  intros tn c K head. unfold lp_loop_init_memN.
  eapply MemP_words_lt64N_mem_setN.
  - apply MemP_wfN_loop_mem3.
  - apply MemP_words_lt64N_loop_mem3.
  - unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
  - apply nan_mkwordN_lt_two64.
Qed.

(** ** Register bounds for the loop-entry register file *)

Lemma regs0_bounded :
  forall i, i < 16 -> (lget_regN regs0 i < 2 ^ 32)%N.
Proof.
  intros i Hi. rewrite lget_regN_regs0.
  change (N.of_nat 0 < 2 ^ 32)%N.
  apply N_of_nat_lt_two32.
  pose proof one_lt_two32. lia.
Qed.

Lemma loop_init_regsN_bounded :
  forall n,
    n < 2 ^ 32 ->
    forall i, i < 16 ->
      (lget_regN (lp_loop_init_regsN n) i < 2 ^ 32)%N.
Proof.
  intros n Hn.
  unfold lp_loop_init_regsN.
  assert (Hlen0 : List.length regs0 = 16) by reflexivity.
  assert (H1 : forall i, i < 16 ->
      (lget_regN (lset_word regs0 11 (N.of_nat n)) i < 2 ^ 32)%N).
  { eapply lset_word_regs_bounded.
    - exact Hlen0.
    - lia.
    - apply N_of_nat_lt_two32. exact Hn.
    - exact regs0_bounded. }
  assert (Hlen1 : List.length (lset_word regs0 11 (N.of_nat n)) = 16).
  { rewrite lset_word_length. exact Hlen0. }
  assert (H2 : forall i, i < 16 ->
      (lget_regN
        (lset_word (lset_word regs0 11 (N.of_nat n)) 13 1%N) i
        < 2 ^ 32)%N).
  { eapply lset_word_regs_bounded.
    - exact Hlen1.
    - lia.
    - change (N.of_nat 1 < 2 ^ 32)%N.
      apply N_of_nat_lt_two32. exact one_lt_two32.
    - exact H1. }
  assert (Hlen2 : List.length
      (lset_word (lset_word regs0 11 (N.of_nat n)) 13 1%N) = 16).
  { rewrite lset_word_length. exact Hlen1. }
  eapply lset_word_regs_bounded.
  - exact Hlen2.
  - lia.
  - change (N.of_nat 32 < 2 ^ 32)%N.
    apply N_of_nat_lt_two32.
    pose proof lt_100_two32. lia.
  - exact H2.
Qed.

Lemma LPReadyN_lp_loop_initN :
  forall tn c K n head,
    n < 2 ^ 32 ->
    LPReadyN tn (lp_loop_initN tn c K n head).
Proof.
  intros tn c K n head Hn.
  constructor.
  - unfold lp_loop_initN. cbn [lp_mem].
    apply MemP_wfN_lp_loop_init_memN.
  - unfold lp_loop_initN. cbn [lp_mem].
    apply MemP_words_lt64N_lp_loop_init_memN.
  - unfold lp_loop_initN. cbn [lp_reg].
    apply lp_loop_init_regsN_length.
  - unfold LPRegsBoundedN, lp_loop_initN. cbn [lp_reg].
    intros i Hi. apply loop_init_regsN_bounded; assumption.
Qed.

(** ** Concrete x86 block refinement from loop entry *)

Theorem lp_loop_initN_x86_run_refines :
  forall tn c K n head fuel,
    n < 2 ^ 32 ->
    lp_run_safeN tn fuel (lp_loop_initN tn c K n head) fixture_prog_full ->
    x86_repN tn (lp_runN tn fuel (lp_loop_initN tn c K n head))
      (x86_run_block fuel
        (x86_state_of_lp (lp_loop_initN tn c K n head))) /\
    LPReadyN tn (lp_runN tn fuel (lp_loop_initN tn c K n head)).
Proof.
  intros tn c K n head fuel Hn Hsafe.
  pose proof (LPReadyN_lp_loop_initN tn c K n head Hn) as Hready.
  pose proof Hready as HreadyKeep.
  destruct Hready as [Hwf Hwords Hlen Hregs].
  assert (Hrep : x86_repN tn (lp_loop_initN tn c K n head)
      (x86_state_of_lp (lp_loop_initN tn c K n head))).
  { apply x86_repN_state_of_lp.
    - exact Hlen.
    - exact Hregs.
    - unfold lp_loop_initN. cbn [lp_k]. lia.
    - exact Hwf. }
  exact (x86_run_block_refines_of_ready_safeN tn fuel
    (lp_loop_initN tn c K n head)
    (x86_state_of_lp (lp_loop_initN tn c K n head))
    fixture_prog_full Hrep HreadyKeep Hsafe).
Qed.

Theorem lp_loop_initN_x86_run_halted :
  forall tn c K n head fuel,
    n < 2 ^ 32 ->
    lp_run_safeN tn fuel (lp_loop_initN tn c K n head) fixture_prog_full ->
    x_halted (x86_run_block fuel
        (x86_state_of_lp (lp_loop_initN tn c K n head))) =
    lp_halted (lp_runN tn fuel (lp_loop_initN tn c K n head)).
Proof.
  intros tn c K n head fuel Hn Hsafe.
  destruct (lp_loop_initN_x86_run_refines tn c K n head fuel Hn Hsafe)
    as [Hrep _].
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  exact Hhalt.
Qed.

(** ** Direct corollary of the bounded-iteration representation theorem *)

Corollary lp_loop_init_run_bounded_x86_repN :
  forall tn c K n head,
    tape_lo + tn <= 2 ^ 32 ->
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < tn ->
    S n < 2 ^ 32 ->
    ok_runN tn n c K = true ->
    exists k X c' head',
      lp_runN tn k (lp_loop_initN tn c K (S n) head) = X /\
      LoopFrameN tn X c' K 1 head' /\
      c' = address_run n address_step_indexed c /\
      nstate_window_rep_boundedN tn fixture_table_base fixture_tape_base K tn
        c' (lp_nstateN tn X head') /\
      lp_run_safeN tn k (lp_loop_initN tn c K (S n) head) fixture_prog_full /\
      x86_repN tn X
        (x86_run_block k
          (x86_state_of_lp (lp_loop_initN tn c K (S n) head))).
Proof.
  intros tn c K n head Htn Hst Hhalt Hhead Hlt8 Hpos Hsucc Hlt Hok.
  destruct (lp_loop_init_run_bounded_repN tn c K n head
    Htn Hst Hhalt Hhead Hlt8 Hpos Hsucc Hlt Hok)
    as [k [X [c' [head' [Hrun [Hfr [Hc [Hwin Hsafe]]]]]]]].
  destruct (lp_loop_initN_x86_run_refines tn c K (S n) head k Hlt Hsafe)
    as [Hx86 _].
  rewrite Hrun in Hx86.
  exists k, X, c', head'.
  split; [exact Hrun|].
  split; [exact Hfr|].
  split; [exact Hc|].
  split; [exact Hwin|].
  split; [exact Hsafe|exact Hx86].
Qed.

Print Assumptions literal_image_lt64b.
Print Assumptions literal_image_nth_lt64.
Print Assumptions MemP_words_lt64N_lp_load_windowN.
Print Assumptions MemP_words_lt64N_lp_loop_init_memN.
Print Assumptions loop_init_regsN_bounded.
Print Assumptions LPReadyN_lp_loop_initN.
Print Assumptions lp_loop_initN_x86_run_refines.
Print Assumptions lp_loop_initN_x86_run_halted.
Print Assumptions lp_loop_init_run_bounded_x86_repN.
