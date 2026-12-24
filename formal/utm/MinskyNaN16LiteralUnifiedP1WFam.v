(** * Parameterized write-true right-running family

    The row [p1w_row] keeps state [false], writes [true] at the visited
    cell and moves right.  Starting at head 0 with an arbitrary right
    boundary [R], the source halts at the boundary after [R] running
    steps and one blocked step.  This module proves that every [R]
    eventually halts, with a conditional small-window/head-window
    packaging under the 32-bit clock condition.  The invariant records
    that all cells at or to the right of the current head remain blank.
 *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskySourceEncoding
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun MinskyNaN16Universality
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1
  MinskyNaN16LiteralUnifiedP1W
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition p1w_shift_start (h R : nat) : LeftInfiniteConfig :=
  {| lic_state := [false];
     lic_head := Z.of_nat h;
     lic_tape := fun _ : Z => false;
     lic_R := Z.of_nat R;
     lic_halted := false |}.

Definition p1w_start_R (R : nat) : LeftInfiniteConfig :=
  p1w_shift_start 0 R.

Definition p1w_cfg_rel (h R : nat) (c : LeftInfiniteConfig) : Prop :=
  lic_state c = [false] /\
  lic_head c = Z.of_nat h /\
  lic_R c = Z.of_nat R /\
  lic_halted c = false /\
  (forall z, (Z.of_nat h <= z)%Z -> lic_tape c z = false).

Lemma p1w_lookup_false :
  wide_source_lookup [p1w_row] [false] false = Some p1w_row.
Proof. vm_compute. reflexivity. Qed.

Lemma p1w_rel_lookup :
  forall h R c,
    p1w_cfg_rel h R c ->
    wide_source_lookup [p1w_row] (lic_state c) (lic_tape c (lic_head c)) =
    Some p1w_row.
Proof.
  intros h R c [Hs [Hh [HR [Hhalt Hblank]]]].
  rewrite Hs.
  assert (Hle : (Z.of_nat h <= lic_head c)%Z) by lia.
  rewrite (Hblank (lic_head c) Hle).
  apply p1w_lookup_false.
Qed.

Lemma p1w_rel_step_lt :
  forall h R c,
    h < R ->
    p1w_cfg_rel h R c ->
    p1w_cfg_rel (S h) R (left_infinite_step [p1w_row] c).
Proof.
  intros h R c Hlt Hrel.
  pose proof Hrel as HrelKeep.
  destruct Hrel as [Hs [Hh [HR [Hhalt Hblank]]]].
  pose proof (p1w_rel_lookup h R c HrelKeep) as Hlook.
  assert (Hblocked : left_infinite_right_blocked c p1w_row = false).
  { unfold left_infinite_right_blocked. cbn [wr_right p1w_row].
    rewrite Hh, HR.
    assert (HZ : (Z.of_nat h < Z.of_nat R)%Z) by
      (apply Nat2Z.inj_lt; exact Hlt).
    assert (Hneq : (Z.of_nat h <> Z.of_nat R)%Z) by lia.
    apply Z.eqb_neq in Hneq. rewrite Hneq. reflexivity. }
  destruct (left_infinite_step_running_fields [p1w_row] c p1w_row
    Hhalt Hlook Hblocked) as [Hs' [Hh' [Ht' [HR' Hhalt']]]].
  split; [exact Hs'|].
  split.
  - rewrite Hh', Hh. cbn [wr_right p1w_row].
    rewrite Nat2Z.inj_succ. reflexivity.
  - split.
    + rewrite HR'. exact HR.
    + split; [exact Hhalt'|].
      intros z Hz.
      rewrite Nat2Z.inj_succ in Hz.
      rewrite Ht'.
      cbn [wr_write p1w_row].
      rewrite (source_write_at_above (lic_tape c) (lic_head c) z true).
      * apply Hblank. rewrite Hh in *. lia.
      * rewrite Hh. lia.
Qed.

Lemma p1w_rel_step_end :
  forall h c,
    p1w_cfg_rel h h c ->
    lic_halted (left_infinite_step [p1w_row] c) = true.
Proof.
  intros h c Hrel.
  pose proof Hrel as HrelKeep.
  destruct Hrel as [Hs [Hh [HR [Hhalt Hblank]]]].
  pose proof (p1w_rel_lookup h h c HrelKeep) as Hlook.
  apply (left_infinite_step_right_blocked_halts [p1w_row] c p1w_row
    Hhalt Hlook).
  - reflexivity.
  - rewrite Hh, HR. reflexivity.
Qed.

Lemma p1w_rel_run_halted :
  forall d h R c,
    h + d = R ->
    p1w_cfg_rel h R c ->
    lic_halted (left_infinite_run (S d) [p1w_row] c) = true.
Proof.
  induction d as [|d IH]; intros h R c Heq Hrel.
  - assert (HhR : R = h) by lia.
    rewrite HhR in Hrel.
    cbn [left_infinite_run].
    apply (p1w_rel_step_end h c). exact Hrel.
  - assert (Hlt : h < R) by lia.
    cbn [left_infinite_run].
    eapply IH with (h := S h) (R := R).
    + lia.
    + apply p1w_rel_step_lt; assumption.
Qed.

Lemma p1w_R_state_length :
  forall R, List.length (lic_state (p1w_start_R R)) = 1.
Proof. reflexivity. Qed.

Lemma p1w_R_left_infinite_ok :
  forall R, left_infinite_ok (p1w_start_R R).
Proof.
  intro R. unfold left_infinite_ok, p1w_start_R, p1w_shift_start. cbn.
  pose proof (Nat2Z.is_nonneg R) as HR.
  split; [lia|]. intros z Hz. reflexivity.
Qed.

Lemma p1w_start_R_rel :
  forall R, p1w_cfg_rel 0 R (p1w_start_R R).
Proof.
  intro R. unfold p1w_cfg_rel, p1w_start_R, p1w_shift_start.
  split; [reflexivity|].
  split; [reflexivity|].
  split; [reflexivity|].
  split; [reflexivity|].
  intros z Hz. reflexivity.
Qed.

Lemma p1w_R_run_halted :
  forall R,
    lic_halted (left_infinite_run (S R) [p1w_row] (p1w_start_R R)) = true.
Proof.
  intro R.
  apply (p1w_rel_run_halted R 0 R (p1w_start_R R)).
  - lia.
  - apply p1w_start_R_rel.
Qed.

Theorem p1w_R_eventually_halts :
  forall R,
    left_infinite_eventually_halts [p1w_row] (p1w_start_R R).
Proof.
  intro R. exists (S R). apply p1w_R_run_halted.
Qed.

Definition p1w_R_clock (R : nat) : nat :=
  lic_forward_clock [p1w_row] (S R) (-7)%Z (p1w_start_R R).

Lemma p1w_R_native_halted_of_clock :
  forall R Kw,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    c_halted (run Kw
      (lic_native_init [p1w_row] (p1w_start_R R) Kw)) = true.
Proof.
  intros R Kw HKw Hge.
  pose proof (lic_forward_clock_run (S R) 1
    (lic_head (p1w_start_R R) - Z.of_nat Kw - 2)%Z
    (p1w_start_R R) [p1w_row]
    p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length R) (p1w_R_left_infinite_ok R)
    (lic_left_ok_window Kw (S R) (p1w_start_R R) Hge
      (p1w_R_left_infinite_ok R))
    (p1w_R_run_halted R)) as Hrun.
  assert (Hclock : lic_forward_clock [p1w_row] (S R)
      (lic_head (p1w_start_R R) - Z.of_nat Kw - 2)%Z
      (p1w_start_R R) = Kw).
  { rewrite (lic_forward_clock_lo_ind [p1w_row] (S R)
      (lic_head (p1w_start_R R) - Z.of_nat Kw - 2)%Z (-7)%Z
      (p1w_start_R R)).
    symmetry. exact HKw. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_p1w_family :
  forall R Kw,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    lic_small_window_halting [p1w_row] (p1w_start_R R).
Proof.
  intros R Kw HKw Hge Hlt.
  apply lic_small_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1w_R_native_halted_of_clock; assumption.
Qed.

Theorem lic_head_window_halting_p1w_family :
  forall R Kw,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    lic_head_window_halting [p1w_row] (p1w_start_R R).
Proof.
  intros R Kw HKw Hge Hlt.
  apply lic_head_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - reflexivity.
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1w_R_native_halted_of_clock; assumption.
Qed.

Theorem p1w_R_image_halting_of_clock :
  forall R Kw,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    exists tn Kw' m',
      (1 <= m')%nat /\
      (m' <= Kw')%nat /\
      (Kw' < 2 ^ 32)%nat /\
      (Kw' + m' + 1 < tn)%nat /\
      nan16_vm_halted
        (vm_run m'
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init [p1w_row]
              (p1w_start_R R) Kw') 0)
            Kw' m' Kw')
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init [p1w_row]
          (p1w_start_R R) Kw') 0)) = true.
Proof.
  intros R Kw HKw Hge Hlt.
  apply (image_halting_of_native_halt 1 [p1w_row] (p1w_start_R R)
    Kw Kw p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length R) (p1w_R_left_infinite_ok R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1w_R_native_halted_of_clock; assumption.
Qed.

Theorem p1w_R_head_window_image_halting_of_clock :
  forall R Kw,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    exists tn Kw' m',
      (1 <= m')%nat /\
      (Kw' < 2 ^ 32)%nat /\
      nan16_vm_halted
        (vm_run m'
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init [p1w_row]
              (p1w_start_R R) Kw') 0)
            Kw' m' Kw')
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m'
          (nan16_vm_of_addr Kw'
            (embed_config (lic_native_init [p1w_row]
              (p1w_start_R R) Kw') 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init [p1w_row]
          (p1w_start_R R) Kw') 0)) = true.
Proof.
  intros R Kw HKw Hge Hlt.
  apply (head_window_image_halting_of_native_halt 1 [p1w_row]
    (p1w_start_R R) Kw Kw p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length R) (p1w_R_left_infinite_ok R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1w_R_native_halted_of_clock; assumption.
Qed.

Print Assumptions p1w_rel_run_halted.
Print Assumptions p1w_R_eventually_halts.
Print Assumptions p1w_R_native_halted_of_clock.
Print Assumptions lic_small_window_halting_p1w_family.
Print Assumptions lic_head_window_halting_p1w_family.
Print Assumptions p1w_R_image_halting_of_clock.
Print Assumptions p1w_R_head_window_image_halting_of_clock.
