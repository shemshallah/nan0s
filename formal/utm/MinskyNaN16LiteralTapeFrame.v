(** * Literal tape window and one-cell body updates

    The literal interpreter keeps its tape in the fixed block
    [tape_lo .. tape_lo + 256).  The signed-address model of
    [MinskyAddressRefinement] stores the same cells at
    [a_tape c (i - K)] for a window shift [K].  This module defines that
    finite window relation and proves the two memory moves the body
    performs:

      - [WindowTape_write] updates the cell under the head;
      - [WindowTape_mem_set_below] frames any write outside the tape
        block (control cells 100/101/102);
      - [body_mem0_window] composes them for the exact [body_mem0]
        memory equation produced by the six body branches.

    The window covers 256 cells, so a caller must keep the head inside
    [0, 255].  Moves that would leave the block are a separate,
    still-open obligation (the unbounded-tape lift). *)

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
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow.

(** The 256-cell literal tape realizes a signed tape under shift [K]:
    address [tape_lo + i] holds the source cell [i - K]. *)

Definition WindowTape (m : MemP) (c : AddressConfig) (K : nat) : Prop :=
  forall i, i < 256 ->
    word_payload (mem_get m (tape_lo + i)) =
    N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z).

Lemma WindowTape_at :
  forall m c K i,
    i < 256 -> WindowTape m c K ->
    word_payload (mem_get m (tape_lo + i)) =
    N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z).
Proof.
  intros m c K i Hi H. unfold WindowTape in H. apply H. exact Hi.
Qed.

Lemma WindowTape_same_tape :
  forall m c1 c2 K,
    a_tape c1 = a_tape c2 ->
    WindowTape m c1 K -> WindowTape m c2 K.
Proof.
  intros m c1 c2 K Ht H i Hi.
  rewrite <- Ht.
  apply (WindowTape_at m c1 K i Hi H).
Qed.

(** Writes at 100/101/102, and every other address below the tape
    block, leave the window unchanged. *)

Lemma WindowTape_mem_set_below :
  forall m c K a v,
    MemP_wf m -> a < tape_lo ->
    WindowTape m c K ->
    WindowTape (mem_set m a v) c K.
Proof.
  intros m c K a v Hwf Ha Hwin i Hi.
  rewrite (mem_get_mem_set_neq_all m a v (tape_lo + i) Hwf).
  - apply (WindowTape_at m c K i Hi Hwin).
  - unfold tape_lo in *. lia.
  - intro H. unfold tape_lo in *. lia.
Qed.

(** The body's tape write: the cell under the head becomes [w], and every
    other window cell keeps its old value. *)

Lemma WindowTape_write :
  forall m c K head w,
    MemP_wf m ->
    head < 256 ->
    (N.of_nat w < 2 ^ 32)%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    WindowTape m c K ->
    WindowTape
      (mem_set m (tape_lo + head) (nan_mkwordN (N.of_nat w) 10))
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c) w;
         a_halted := a_halted c |} K.
Proof.
  intros m c K head w Hwf Hhead Hw Hah Hwin i Hi.
  destruct (Nat.eq_dec i head) as [-> | Hne].
  - rewrite (mem_get_mem_set_eq m (tape_lo + head)
      (nan_mkwordN (N.of_nat w) 10) Hwf ltac:(unfold tape_lo; lia)).
    rewrite nan_mkwordN_payload_small by exact Hw.
    change (N.of_nat w =
      N.of_nat (write_at (a_tape c) (a_head c) w
        (Z.of_nat head - Z.of_nat K)%Z)).
    rewrite Hah, write_at_head. reflexivity.
  - rewrite (mem_get_mem_set_neq_all m (tape_lo + head)
      (nan_mkwordN (N.of_nat w) 10) (tape_lo + i) Hwf
      ltac:(unfold tape_lo; lia) ltac:(intro H; apply Hne; lia)).
    rewrite (WindowTape_at m c K i Hi Hwin).
    change (N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z) =
      N.of_nat (write_at (a_tape c) (a_head c) w
        (Z.of_nat i - Z.of_nat K)%Z)).
    assert (Hp : (Z.of_nat i - Z.of_nat K)%Z <> a_head c).
    { intro H. apply Hne. rewrite Hah in H. apply Nat2Z.inj. lia. }
    rewrite (write_at_frame (a_tape c) (a_head c) w
      (Z.of_nat i - Z.of_nat K)%Z Hp).
    reflexivity.
Qed.

(** Exact [body_mem0] window.  The record keeps the old head because the
    window relation does not inspect the head coordinate; callers move the
    head separately. *)

Lemma body_mem0_window :
  forall (L : LPState) (c : AddressConfig) (K : nat) (head j nh : nat),
    MemP_wf (lp_mem L) ->
    head < 256 ->
    (N.of_nat (nth 2 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    WindowTape (lp_mem L) c K ->
    WindowTape (body_mem0 L head j nh)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K.
Proof.
  intros L c K head j nh Hwf Hhead Hw Hah Hwin.
  unfold body_mem0.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (WindowTape
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs)
    {| a_state := a_state c;
       a_head := a_head c;
       a_tape := write_at (a_tape c) (a_head c)
                   (nth 2 (nth j fixture_table []) 0);
       a_halted := a_halted c |} K).
  assert (H1 : MemP_wf (mem_set (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wf_mem_set; exact Hwf).
  assert (Hwin1 : WindowTape
      (mem_set (lp_mem L) (tape_lo + head) vw)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K).
  { apply WindowTape_write; auto. }
  assert (H2 : MemP_wf
      (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wf_mem_set; exact H1).
  assert (Hwin2 : WindowTape
      (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K).
  { eapply WindowTape_mem_set_below.
    - exact H1.
    - unfold tape_lo. lia.
    - exact Hwin1. }
  eapply WindowTape_mem_set_below.
  - exact H2.
  - unfold tape_lo. lia.
  - exact Hwin2.
Qed.

(** The body halting branch adds [mem_set ... 102].  That cell is below
    the tape block, so it is a frame. *)

Lemma body_halt_window :
  forall m c K,
    MemP_wf m -> WindowTape m c K ->
    WindowTape (mem_set m 102 (nan_mkwordN 1%N 10)) c K.
Proof.
  intros m c K Hwf Hwin.
  eapply WindowTape_mem_set_below; [exact Hwf | unfold tape_lo; lia | exact Hwin].
Qed.

Print Assumptions WindowTape_write.
Print Assumptions WindowTape_mem_set_below.
Print Assumptions body_mem0_window.
Print Assumptions body_halt_window.

(** ** Width-parameterized tape windows

    The physical tape block has 256 cells today.  These `W`-versions are
    proved for every `W <= 256` with the same arguments, so a future
    wider block only needs the `W <= 256` hypotheses discharged at the
    layout level. *)

Definition WindowTapeW (m : MemP) (c : AddressConfig) (K W : nat) : Prop :=
  forall i, i < W ->
    word_payload (mem_get m (tape_lo + i)) =
    N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z).

Lemma WindowTapeW_of_WindowTape :
  forall m c K W,
    (W <= 256)%nat -> WindowTape m c K -> WindowTapeW m c K W.
Proof.
  intros m c K W HW Hwin i Hi.
  apply (WindowTape_at m c K i ltac:(lia) Hwin).
Qed.

Lemma WindowTapeW_at :
  forall m c K W i,
    i < W -> WindowTapeW m c K W ->
    word_payload (mem_get m (tape_lo + i)) =
    N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z).
Proof.
  intros m c K W i Hi H. unfold WindowTapeW in H. apply H. exact Hi.
Qed.

Lemma WindowTapeW_mem_set_below :
  forall m c K W a v,
    (W <= 256)%nat ->
    MemP_wf m -> a < tape_lo ->
    WindowTapeW m c K W ->
    WindowTapeW (mem_set m a v) c K W.
Proof.
  intros m c K W a v HW Hwf Ha Hwin i Hi.
  rewrite (mem_get_mem_set_neq_all m a v (tape_lo + i) Hwf).
  - apply (WindowTapeW_at m c K W i Hi Hwin).
  - unfold tape_lo in *. lia.
  - intro H. unfold tape_lo in *. lia.
Qed.

Lemma WindowTapeW_write :
  forall m c K W head w,
    (W <= 256)%nat ->
    MemP_wf m ->
    head < W ->
    (N.of_nat w < 2 ^ 32)%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    WindowTapeW m c K W ->
    WindowTapeW
      (mem_set m (tape_lo + head) (nan_mkwordN (N.of_nat w) 10))
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c) w;
         a_halted := a_halted c |} K W.
Proof.
  intros m c K W head w HW Hwf Hhead Hw Hah Hwin i Hi.
  destruct (Nat.eq_dec i head) as [-> | Hne].
  - rewrite (mem_get_mem_set_eq m (tape_lo + head)
      (nan_mkwordN (N.of_nat w) 10) Hwf ltac:(unfold tape_lo; lia)).
    rewrite nan_mkwordN_payload_small by exact Hw.
    change (N.of_nat w =
      N.of_nat (write_at (a_tape c) (a_head c) w
        (Z.of_nat head - Z.of_nat K)%Z)).
    rewrite Hah, write_at_head. reflexivity.
  - rewrite (mem_get_mem_set_neq_all m (tape_lo + head)
      (nan_mkwordN (N.of_nat w) 10) (tape_lo + i) Hwf
      ltac:(unfold tape_lo; lia) ltac:(intro H; apply Hne; lia)).
    rewrite (WindowTapeW_at m c K W i Hi Hwin).
    change (N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z) =
      N.of_nat (write_at (a_tape c) (a_head c) w
        (Z.of_nat i - Z.of_nat K)%Z)).
    assert (Hp : (Z.of_nat i - Z.of_nat K)%Z <> a_head c).
    { intro H. apply Hne. rewrite Hah in H. apply Nat2Z.inj. lia. }
    rewrite (write_at_frame (a_tape c) (a_head c) w
      (Z.of_nat i - Z.of_nat K)%Z Hp).
    reflexivity.
Qed.

Lemma body_mem0_windowW :
  forall (L : LPState) (c : AddressConfig) (K W head j nh : nat),
    (W <= 256)%nat ->
    MemP_wf (lp_mem L) ->
    head < W ->
    (N.of_nat (nth 2 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    WindowTapeW (lp_mem L) c K W ->
    WindowTapeW (body_mem0 L head j nh)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K W.
Proof.
  intros L c K W head j nh HW Hwf Hhead Hw Hah Hwin.
  unfold body_mem0.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (WindowTapeW
    (mem_set (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      100 vs)
    {| a_state := a_state c;
       a_head := a_head c;
       a_tape := write_at (a_tape c) (a_head c)
                   (nth 2 (nth j fixture_table []) 0);
       a_halted := a_halted c |} K W).
  assert (H1 : MemP_wf (mem_set (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wf_mem_set; exact Hwf).
  assert (Hwin1 : WindowTapeW
      (mem_set (lp_mem L) (tape_lo + head) vw)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K W).
  { apply WindowTapeW_write; auto. }
  assert (H2 : MemP_wf
      (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wf_mem_set; exact H1).
  assert (Hwin2 : WindowTapeW
      (mem_set (mem_set (lp_mem L) (tape_lo + head) vw) 101 vh)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K W).
  { eapply WindowTapeW_mem_set_below.
    - exact HW.
    - exact H1.
    - unfold tape_lo. lia.
    - exact Hwin1. }
  eapply WindowTapeW_mem_set_below.
  - exact HW.
  - exact H2.
  - unfold tape_lo. lia.
  - exact Hwin2.
Qed.

Lemma body_halt_windowW :
  forall m c K W,
    (W <= 256)%nat ->
    MemP_wf m -> WindowTapeW m c K W ->
    WindowTapeW (mem_set m 102 (nan_mkwordN 1%N 10)) c K W.
Proof.
  intros m c K W HW Hwf Hwin.
  eapply WindowTapeW_mem_set_below;
    [exact HW | exact Hwf | unfold tape_lo; lia | exact Hwin].
Qed.

Print Assumptions WindowTapeW_of_WindowTape.
Print Assumptions WindowTapeW_write.
Print Assumptions body_mem0_windowW.
Print Assumptions body_halt_windowW.

(** ** N-parameterized window lemmas *)

Definition WindowTapeWN (tn : nat) (m : MemP) (c : AddressConfig)
    (K W : nat) : Prop :=
  forall i, i < W ->
    word_payload (mem_getN tn m (tape_lo + i)) =
    N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z).

Lemma WindowTapeWN_mem_set_below :
  forall tn m c K W a v,
    (W <= tn)%nat ->
    a < tape_lo ->
    WindowTapeWN tn m c K W ->
    WindowTapeWN tn (mem_setN tn m a v) c K W.
Proof.
  intros tn m c K W a v HW Ha Hwin i Hi.
  rewrite mem_getN_mem_setN_below_window.
  - exact (Hwin i Hi).
  - lia.
  - lia.
  - unfold tape_hi_of.
    pose proof (Nat.lt_le_trans _ _ _ Hi HW). lia.
Qed.

Lemma WindowTapeWN_write :
  forall tn m c K W head w,
    (W <= tn)%nat ->
    MemP_wfN tn m ->
    head < W ->
    (N.of_nat w < 2 ^ 32)%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    WindowTapeWN tn m c K W ->
    WindowTapeWN tn
      (mem_setN tn m (tape_lo + head) (nan_mkwordN (N.of_nat w) 10))
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c) w;
         a_halted := a_halted c |} K W.
Proof.
  intros tn m c K W head w HW Hwf Hhead Hw Hah Hwin i Hi.
  destruct (Nat.eq_dec i head) as [-> | Hne].
  - rewrite (mem_getN_mem_setN_tape tn m (tape_lo + head)
      (nan_mkwordN (N.of_nat w) 10) Hwf ltac:(lia)
      ltac:(unfold tape_hi_of; lia)).
    rewrite nan_mkwordN_payload_small by exact Hw.
    change (N.of_nat w =
      N.of_nat (write_at (a_tape c) (a_head c) w
        (Z.of_nat head - Z.of_nat K)%Z)).
    rewrite Hah, write_at_head. reflexivity.
  - rewrite (mem_getN_mem_setN_tape_neq tn m (tape_lo + head)
      (nan_mkwordN (N.of_nat w) 10) (tape_lo + i) Hwf
      ltac:(lia) ltac:(unfold tape_hi_of; lia) ltac:(lia)
      ltac:(unfold tape_hi_of; lia) ltac:(intro H; apply Hne; lia)).
    rewrite (Hwin i Hi).
    change (N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z) =
      N.of_nat (write_at (a_tape c) (a_head c) w
        (Z.of_nat i - Z.of_nat K)%Z)).
    assert (Hp : (Z.of_nat i - Z.of_nat K)%Z <> a_head c).
    { intro H. apply Hne. rewrite Hah in H. apply Nat2Z.inj. lia. }
    rewrite (write_at_frame (a_tape c) (a_head c) w
      (Z.of_nat i - Z.of_nat K)%Z Hp).
    reflexivity.
Qed.

Print Assumptions WindowTapeWN_mem_set_below.
Print Assumptions WindowTapeWN_write.

Lemma body_mem0_windowWN' :
  forall (L : LPState) (c : AddressConfig) (tn K W head j nh : nat),
    (W <= tn)%nat ->
    MemP_wfN tn (lp_mem L) ->
    head < W ->
    (N.of_nat (nth 2 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    WindowTapeWN tn (lp_mem L) c K W ->
    WindowTapeWN tn (body_mem0N tn L head j nh)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K W.
Proof.
  intros L c tn K W head j nh HW Hwf Hhead Hw Hah Hwin.
  unfold body_mem0N.
  set (vw := nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
  set (vh := nan_mkwordN (N.of_nat nh) 10).
  set (vs := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
  change (WindowTapeWN tn
    (mem_setN tn (mem_setN tn (mem_setN tn (lp_mem L)
      (tape_lo + head) vw) 101 vh) 100 vs)
    {| a_state := a_state c;
       a_head := a_head c;
       a_tape := write_at (a_tape c) (a_head c)
                   (nth 2 (nth j fixture_table []) 0);
       a_halted := a_halted c |} K W).
  assert (H1 : MemP_wfN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw))
    by (apply MemP_wfN_mem_setN; exact Hwf).
  assert (Hwin1 : WindowTapeWN tn
      (mem_setN tn (lp_mem L) (tape_lo + head) vw)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K W).
  { apply WindowTapeWN_write; auto. }
  assert (H2 : MemP_wfN tn
      (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh))
    by (apply MemP_wfN_mem_setN; exact H1).
  assert (Hwin2 : WindowTapeWN tn
      (mem_setN tn (mem_setN tn (lp_mem L) (tape_lo + head) vw) 101 vh)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K W).
  { eapply WindowTapeWN_mem_set_below.
    - exact HW.
    - unfold tape_lo. lia.
    - exact Hwin1. }
  eapply WindowTapeWN_mem_set_below.
  - exact HW.
  - unfold tape_lo. lia.
  - exact Hwin2.
Qed.

Print Assumptions body_mem0_windowWN'.

Lemma mem_getN_tape_eq :
  forall tn m i,
    i < 256 -> i < tn ->
    mem_getN tn m (tape_lo + i) = mem_get m (tape_lo + i).
Proof.
  intros tn m i Hi Htn.
  unfold mem_getN, mem_get.
  assert (E1 : (tape_lo + i <? tape_lo) = false)
    by (apply Nat.ltb_ge; lia).
  assert (E4 : (tape_lo + i <? tape_hi_of tn) = true)
    by (apply Nat.ltb_lt; unfold tape_hi_of; lia).
  assert (E5 : (tape_lo + i <? tape_hi) = true)
    by (apply Nat.ltb_lt; unfold tape_hi, tape_lo; lia).
  rewrite E1, E4, E5. reflexivity.
Qed.

Print Assumptions mem_getN_tape_eq.

Lemma WindowTapeWN_of_WindowTape :
  forall tn m c K W,
    (W <= 256)%nat -> (W <= tn)%nat ->
    WindowTape m c K -> WindowTapeWN tn m c K W.
Proof.
  intros tn m c K W HW Htn Hwin i Hi.
  rewrite mem_getN_tape_eq by lia.
  apply (WindowTape_at m c K i ltac:(lia) Hwin).
Qed.

Print Assumptions WindowTapeWN_of_WindowTape.

Lemma WindowTape_of_WindowTapeWN :
  forall tn m c K W,
    (256 <= tn)%nat -> (256 <= W)%nat ->
    WindowTapeWN tn m c K W -> WindowTape m c K.
Proof.
  intros tn m c K W Htn HW Hwin i Hi.
  rewrite <- (mem_getN_tape_eq tn m i Hi ltac:(lia)).
  apply (Hwin i ltac:(lia)).
Qed.

Print Assumptions WindowTape_of_WindowTapeWN.
