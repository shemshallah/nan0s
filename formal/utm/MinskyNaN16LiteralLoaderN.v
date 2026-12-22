(** * Tape-size-parameterized bounded-window loader bridge

    The [N]-parameterized loader [lp_load_windowN tn] already provides
    the memory and window projections.  This module adds the [RlpN]
    relation for loaded windows, the [N] version of the conditional
    bounded-window refinement theorem, and its halted-cell corollary.

    It also records the exact connection between [lp_load_tapeN] and
    the parameterized image builder [mem_of_tape]/[image_of_tape] from
    [MinskyNaN16LiteralImageN]. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralBridgeN MinskyNaN16LiteralStepBridgeN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralLoader
  MinskyNaN16LiteralPuts MinskyNaN16LiteralImageN.

(** ** Loader and image-builder agreement *)

Lemma firstn_app_length :
  forall (A : Type) (n : nat) (l l' : list A),
    length l = n -> firstn n (l ++ l') = l.
Proof.
  intros A n l. revert n.
  induction l as [|x xs IH]; intros n l' H.
  - destruct n as [|n]; simpl in *; [reflexivity|lia].
  - destruct n as [|n]; simpl in *; [lia|].
    injection H as Hlen. f_equal. apply IH. exact Hlen.
Qed.

Lemma window_tapeN_length :
  forall tn c K, length (window_tapeN tn c K) = tn.
Proof.
  intros tn c K. unfold window_tapeN.
  rewrite length_map, length_seq. lia.
Qed.

Lemma lp_mem_lp_load_tapeN :
  forall tn tape,
    length tape = tn ->
    lp_mem (lp_load_tapeN tn tape) = mem_of_tape tape.
Proof.
  intros tn tape Hlen.
  assert (Htn : tn = length tape) by lia.
  subst tn.
  unfold lp_load_tapeN, mem_of_tape.
  cbn [lp_mem mp_low mp_data mp_pad mp_tape mp_str].
  rewrite (firstn_app_length N (length tape) tape
    (repeat 0%N (length tape)) eq_refl).
  reflexivity.
Qed.

Lemma lp_mem_lp_load_windowN :
  forall tn c K,
    lp_mem (lp_load_windowN tn c K) =
    mem_of_tape (window_tapeN tn c K).
Proof.
  intros tn c K. unfold lp_load_windowN.
  apply lp_mem_lp_load_tapeN.
  apply window_tapeN_length.
Qed.

Lemma lp_load_tapeN_mem_get_image :
  forall tn tape a,
    length tape = tn ->
    a < image_len_of tn ->
    mem_getN tn (lp_mem (lp_load_tapeN tn tape)) a =
    nth a (image_of_tape tape) 0%N.
Proof.
  intros tn tape a Hlen Ha.
  rewrite (lp_mem_lp_load_tapeN tn tape Hlen).
  rewrite <- Hlen.
  apply mem_getN_mem_of_tape.
  rewrite <- Hlen in Ha. exact Ha.
Qed.

Lemma lp_load_windowN_mem_get_image :
  forall tn c K a,
    a < image_len_of tn ->
    mem_getN tn (lp_mem (lp_load_windowN tn c K)) a =
    nth a (image_of_tape (window_tapeN tn c K)) 0%N.
Proof.
  intros tn c K a Ha.
  rewrite lp_mem_lp_load_windowN.
  rewrite <- (window_tapeN_length tn c K).
  apply mem_getN_mem_of_tape.
  rewrite <- (window_tapeN_length tn c K) in Ha. exact Ha.
Qed.

(** ** [RlpN] for loaded windows *)

Lemma Rlp_core_vm_of_lpN :
  forall tn L,
    Rlp_core L (vm_of_lp L) ->
    Rlp_core L (vm_of_lpN tn L).
Proof.
  intros tn L H.
  destruct H as [Hpc Hregs Hreg15 Hlink Hzf Hlf Hk Hhalt Hbound].
  constructor; assumption.
Qed.

Lemma RlpN_lp_load_tapeN :
  forall tn tape,
    RlpN tn (lp_load_tapeN tn tape)
      (vm_of_lpN tn (lp_load_tapeN tn tape)).
Proof.
  intros tn tape. unfold RlpN.
  apply R_of_core_memN.
  - apply (Rlp_core_vm_of_lpN tn).
    apply Rlp_core_lp_load_tapeN.
  - apply vm_mem_of_lpN.
Qed.

Lemma RlpN_lp_load_windowN :
  forall tn c K,
    RlpN tn (lp_load_windowN tn c K)
      (vm_of_lpN tn (lp_load_windowN tn c K)).
Proof. intros tn c K. apply RlpN_lp_load_tapeN. Qed.

(** ** Conditional bounded-window refinement at tape size [tn] *)

Theorem bounded_window_bridgeN :
  forall tn c K fuel,
    lp_run_safeN tn fuel (lp_load_windowN tn c K) fixture_prog_full ->
    RlpN tn (lp_runN tn fuel (lp_load_windowN tn c K))
      (vm_run_p fuel fixture_prog_full
        (vm_of_lpN tn (lp_load_windowN tn c K))) /\
    List.length (lp_reg (lp_runN tn fuel (lp_load_windowN tn c K))) = 16 /\
    MemP_wfN tn (lp_mem (lp_runN tn fuel (lp_load_windowN tn c K))).
Proof.
  intros tn c K fuel Hsafe.
  apply lp_run_refinesN.
  - apply RlpN_lp_load_windowN.
  - reflexivity.
  - apply MemP_wfN_lp_load_tapeN.
  - exact Hsafe.
Qed.

Theorem bounded_window_halted_bridgeN :
  forall tn c K fuel,
    lp_run_safeN tn fuel (lp_load_windowN tn c K) fixture_prog_full ->
    lp_halted (lp_runN tn fuel (lp_load_windowN tn c K)) =
    vm_halted (vm_run_p fuel fixture_prog_full
      (vm_of_lpN tn (lp_load_windowN tn c K))).
Proof.
  intros tn c K fuel Hsafe.
  destruct (bounded_window_bridgeN tn c K fuel Hsafe) as [HR _].
  unfold RlpN, R in HR.
  destruct HR as (_ & _ & _ & _ & _ & _ & _ & _ & Hhalt & _).
  symmetry. exact Hhalt.
Qed.

Corollary bounded_window_halts_iffN :
  forall tn c K fuel,
    lp_run_safeN tn fuel (lp_load_windowN tn c K) fixture_prog_full ->
    (lp_halted (lp_runN tn fuel (lp_load_windowN tn c K)) = true <->
     vm_halted (vm_run_p fuel fixture_prog_full
       (vm_of_lpN tn (lp_load_windowN tn c K))) = true).
Proof.
  intros tn c K fuel Hsafe.
  rewrite (bounded_window_halted_bridgeN tn c K fuel Hsafe).
  reflexivity.
Qed.

Print Assumptions lp_load_windowN_mem_get_image.
Print Assumptions RlpN_lp_load_windowN.
Print Assumptions bounded_window_bridgeN.
Print Assumptions bounded_window_halted_bridgeN.
Print Assumptions bounded_window_halts_iffN.
