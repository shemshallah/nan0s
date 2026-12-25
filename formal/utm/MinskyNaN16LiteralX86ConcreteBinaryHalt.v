(** * Concrete source classes reaching actual x86 binary HALT

    This module specializes the head-bounded binary-halt construction to
    all fixed concrete source classes certified in the
    [MinskyNaN16LiteralUnifiedP*] modules.  Each class supplies a concrete
    native clock [m] and window [Kw = m] bounded by [2^20], hence its
    tape window fits inside 32-bit addresses.  From the class's native
    halting certificate we extract the minimal halting prefix, choose a
    tape size at least [264] and strictly above [Kw + m0 + 2], and obtain
    an actual [x_halted] x86 block run together with its representation
    relation and nonzero halt cell. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralBridge MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralPuts
  MinskyNaN16LiteralLoader MinskyNaN16LiteralLoaderN
  MinskyNaN16LiteralImageN MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralLoopControlN MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopFrameN
  MinskyNaN16LiteralLoopHalt MinskyNaN16LiteralLoopHaltN
  MinskyNaN16LiteralLoopIter MinskyNaN16LiteralLoopIterN
  MinskyNaN16LiteralLoopSafe MinskyNaN16LiteralLoopSafeN
  MinskyNaN16LiteralLoopRep MinskyNaN16LiteralLoopRepN
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralStaticSafety
  MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Initial
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86LoopHalt
  MinskyNaN16LiteralX86MainExit MinskyNaN16LiteralX86PutsHalt
  MinskyNaN16LiteralX86MainHalt MinskyNaN16LiteralX86MainPrefix
  MinskyNaN16LiteralX86MainCompare MinskyNaN16LiteralX86MainArith
  MinskyNaN16LiteralX86MainTest MinskyNaN16LiteralX86BinaryHalt
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralWanderN
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1L MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1R3 MinskyNaN16LiteralUnifiedP1RF
  MinskyNaN16LiteralUnifiedP1W MinskyNaN16LiteralUnifiedP2
  MinskyNaN16LiteralUnifiedP2R MinskyNaN16LiteralUnifiedP2S
  MinskyNaN16LiteralUnifiedP3R
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteSentinel
  MinskyBookRawBuffer
  MinskyLeftInfiniteClockRun MinskyWideSource
  MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Definition X86BinaryHaltRunN
    (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig) : Prop :=
  exists tn Kw m k,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    (264 <= tn)%nat /\
    (tape_lo + tn <= 2 ^ 32)%nat /\
    x86_repN tn
      (lp_runN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw))
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN tn
            (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw))) /\
    x_halted
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN tn
            (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw))) = true /\
    x86_halt_cell_nonzero
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN tn
            (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw))) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c Kw) 0)) = true.

Lemma address_halted_of_native_halt :
  forall m rows c Kw,
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c Kw) 0)) = true.
Proof.
  intros m rows c Kw Hhalt.
  pose proof (every_zipper_run_has_address_refinement m
    (lic_native_init rows c Kw) 0) as Hbis.
  destruct Hbis as [_ [Hh _]].
  rewrite <- Hh. exact Hhalt.
Qed.

Lemma tape_twice20_bound :
  tape_lo + 2 ^ 20 + 2 ^ 20 + 2 <= 2 ^ 32.
Proof.
  assert (H20eq : 2 ^ 21 = 2 * 2 ^ 20)
    by (apply Nat.pow_succ_r; lia).
  assert (H20 : 2 ^ 20 + 2 ^ 20 = 2 ^ 21)
    by (rewrite H20eq; lia).
  assert (Htape : tape_lo + 2 <= 2 ^ 13).
  { unfold tape_lo. apply Nat.ltb_lt. vm_compute. reflexivity. }
  assert (Hpow : 2 ^ 13 <= 2 ^ 21).
  { apply Nat.pow_le_mono_r; lia. }
  assert (H21eq : 2 ^ 22 = 2 * 2 ^ 21)
    by (apply Nat.pow_succ_r; lia).
  assert (H21 : 2 ^ 21 + 2 ^ 21 = 2 ^ 22)
    by (rewrite H21eq; lia).
  assert (Hsum22 : tape_lo + 2 ^ 20 + 2 ^ 20 + 2 <= 2 ^ 22) by lia.
  assert (H2232 : 2 ^ 22 <= 2 ^ 32).
  { apply Nat.pow_le_mono_r; lia. }
  eapply Nat.le_trans; [exact Hsum22 | exact H2232].
Qed.

Theorem x86_binary_halt_of_native_halt_20N :
  forall (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig)
         Kw m,
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 20)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    X86BinaryHaltRunN p rows c.
Proof.
  intros p rows c Kw m Hwf Hne Hlen Hok Hhalt0
    Hmpos HmKw HKw20 Hhaltm.
  unfold X86BinaryHaltRunN.
  assert (HKw32 : Kw < 2 ^ 32).
  { eapply Nat.lt_le_trans; [exact HKw20 | apply Nat.pow_le_mono_r; lia]. }
  assert (Hsum32 : tape_lo + Kw + m + 2 <= 2 ^ 32).
  { assert (Hle : tape_lo + Kw + m + 2 <=
        tape_lo + 2 ^ 20 + 2 ^ 20 + 2) by lia.
    exact (Nat.le_trans _ _ _ Hle tape_twice20_bound). }
  assert (HcfgNotHalt :
      c_halted (lic_native_init rows c Kw) = false).
  { unfold lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hdec : forall i,
      {c_halted (run i (lic_native_init rows c Kw)) = true} +
      {~ c_halted (run i (lic_native_init rows c Kw)) = true}).
  { intro i. destruct (c_halted (run i (lic_native_init rows c Kw))) eqn:E.
    - left. reflexivity.
    - right. intro H. discriminate. }
  destruct (minimal_witness
    (fun i => c_halted (run i (lic_native_init rows c Kw)) = true)
    Hdec m Hhaltm) as [m0 [Hm0lem [Hhaltm0 Hmin0]]].
  assert (Hm0pos : (1 <= m0)%nat).
  { destruct m0 as [|m0']; [|lia].
    cbn [run] in Hhaltm0. rewrite HcfgNotHalt in Hhaltm0.
    discriminate. }
  assert (Hbefore : forall i, i < m0 ->
      c_halted (run i (lic_native_init rows c Kw)) = false).
  { intros i Hi. destruct (c_halted (run i (lic_native_init rows c Kw))) eqn:E;
      [|reflexivity].
    exfalso. exact (Hmin0 i Hi E). }
  assert (Hm0Kw : (m0 <= Kw)%nat) by lia.
  assert (Hsum0 : tape_lo + Kw + m0 + 2 <= 2 ^ 32) by lia.
  assert (Hbase264 : tape_lo + 264 <= 2 ^ 32).
  { eapply Nat.le_trans; [|exact tape_lo_512_bound]. lia. }
  destruct (le_lt_dec (Kw + m0 + 2) 264) as [Hsmall | Hbig].
  - assert (Hmun : Kw + m0 + 1 < 264) by lia.
    destruct (embed_x86_binary_halt_of_wanderN 264 rows c Kw m0
      Hbase264 HKw32 Hhalt0 Hhaltm0 Hbefore Hm0pos Hm0Kw Hmun
      ltac:(lia))
      as [k [X [Hrun [Hsafe [HhaltL [Hrep [HhaltX HcellX]]]]]]].
    exists 264, Kw, m0, k.
    split; [exact Hm0pos|].
    split; [exact Hm0Kw|].
    split; [exact HKw32|].
    split; [exact Hmun|].
    split; [exact (Nat.le_refl 264)|].
    split; [exact Hbase264|].
    split; [rewrite Hrun; exact Hrep|].
    split; [exact HhaltX|].
    split; [exact HcellX|].
    exact (address_halted_of_native_halt m0 rows c Kw Hhaltm0).
  - assert (Hmun : Kw + m0 + 1 < Kw + m0 + 2) by lia.
    assert (Hltn0 : 264 <= Kw + m0 + 2) by lia.
    assert (Htape0 : tape_lo + (Kw + m0 + 2) <= 2 ^ 32) by lia.
    destruct (embed_x86_binary_halt_of_wanderN (Kw + m0 + 2)
      rows c Kw m0 Htape0 HKw32 Hhalt0 Hhaltm0 Hbefore
      Hm0pos Hm0Kw Hmun Hltn0)
      as [k [X [Hrun [Hsafe [HhaltL [Hrep [HhaltX HcellX]]]]]]].
    exists (Kw + m0 + 2), Kw, m0, k.
    split; [exact Hm0pos|].
    split; [exact Hm0Kw|].
    split; [exact HKw32|].
    split; [exact Hmun|].
    split; [exact Hltn0|].
    split; [exact Htape0|].
    split; [rewrite Hrun; exact Hrep|].
    split; [exact HhaltX|].
    split; [exact HcellX|].
    exact (address_halted_of_native_halt m0 rows c Kw Hhaltm0).
Qed.

(** ** Concrete fixed source classes *)

Lemma p1_native_m_lt20 : p1_native_m < 2 ^ 20.
Proof.
  unfold p1_native_m. apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1l_native_m_lt20 : p1l_native_m < 2 ^ 20.
Proof.
  unfold p1l_native_m, p1l_R_clock, p1l_start_R.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1r_native_m_lt20 : p1r_native_m < 2 ^ 20.
Proof.
  unfold p1r_native_m. apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1r3_native_m_lt20 : p1r3_native_m < 2 ^ 20.
Proof.
  unfold p1r3_native_m. apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1rf_native_m_lt20 : p1rf_native_m < 2 ^ 20.
Proof.
  unfold p1rf_native_m, p1rf_R_clock, p1rf_start_R.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1w_native_m_lt20 : p1w_native_m < 2 ^ 20.
Proof.
  unfold p1w_native_m, p1w_start. apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p2_native_m_lt20 : p2_native_m < 2 ^ 20.
Proof.
  unfold p2_native_m, p2_start. apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p2r_native_m_lt20 : p2r_native_m < 2 ^ 20.
Proof.
  unfold p2r_native_m, p2r_start. apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p2s_native_m_lt20 : p2s_native_m < 2 ^ 20.
Proof.
  unfold p2s_native_m, p2s_start. apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p3r_native_m_lt20 : p3r_native_m < 2 ^ 20.
Proof.
  unfold p3r_native_m, p3r_start. apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Theorem p1_x86_binary_halt : X86BinaryHaltRunN 1 [p1_row] p1_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 1 [p1_row] p1_start
    p1_native_m p1_native_m
    p1_rows_wellformed p1_rows_nonempty p1_state_length
    p1_left_infinite_ok eq_refl).
  - exact p1_native_m_pos.
  - apply Nat.le_refl.
  - exact p1_native_m_lt20.
  - exact p1_native_halted.
Qed.

Theorem p1f_x86_binary_halt : X86BinaryHaltRunN 1 p1r_rows p1f_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 1 p1r_rows p1f_start
    p1f_native_m p1f_native_m
    p1r_rows_wellformed p1r_rows_nonempty p1f_state_length
    p1f_left_infinite_ok eq_refl).
  - exact p1f_native_m_ge1.
  - apply Nat.le_refl.
  - exact p1f_native_m_lt.
  - exact p1f_native_halted.
Qed.

Theorem p1l_x86_binary_halt : X86BinaryHaltRunN 1 p1l_rows p1l_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 1 p1l_rows p1l_start
    p1l_native_m p1l_native_m
    p1l_rows_wellformed p1l_rows_nonempty
    (p1l_R_state_length 0) (p1l_R_left_infinite_ok 0) eq_refl).
  - pose proof p1l_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p1l_native_m_lt20.
  - exact p1l_native_halted.
Qed.

Theorem p1r_x86_binary_halt : X86BinaryHaltRunN 1 p1r_rows p1r_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 1 p1r_rows p1r_start
    p1r_native_m p1r_native_m
    p1r_rows_wellformed p1r_rows_nonempty p1r_state_length
    p1r_left_infinite_ok eq_refl).
  - pose proof p1r_native_m_ge5. lia.
  - apply Nat.le_refl.
  - exact p1r_native_m_lt20.
  - exact p1r_native_halted.
Qed.

Theorem p1r3_x86_binary_halt : X86BinaryHaltRunN 1 p1r_rows p1r3_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 1 p1r_rows p1r3_start
    p1r3_native_m p1r3_native_m
    p1r_rows_wellformed p1r_rows_nonempty p1r3_state_length
    p1r3_left_infinite_ok eq_refl).
  - pose proof p1r3_native_m_ge5. lia.
  - apply Nat.le_refl.
  - exact p1r3_native_m_lt20.
  - exact p1r3_native_halted.
Qed.

Theorem p1rf_x86_binary_halt : X86BinaryHaltRunN 1 [p1_row] p1rf_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 1 [p1_row] p1rf_start
    p1rf_native_m p1rf_native_m
    p1_rows_wellformed p1_rows_nonempty
    (p1rf_R_state_length 1) (p1rf_R_left_infinite_ok 1) eq_refl).
  - pose proof p1rf_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p1rf_native_m_lt20.
  - exact p1rf_native_halted.
Qed.

Theorem p1w_x86_binary_halt : X86BinaryHaltRunN 1 p1w_rows p1w_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 1 p1w_rows p1w_start
    p1w_native_m p1w_native_m
    p1w_rows_wellformed p1w_rows_nonempty p1w_state_length
    p1w_left_infinite_ok eq_refl).
  - pose proof p1w_native_m_ge3. lia.
  - apply Nat.le_refl.
  - exact p1w_native_m_lt20.
  - exact p1w_native_halted.
Qed.

Theorem p2_x86_binary_halt : X86BinaryHaltRunN 2 p2_rows p2_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 2 p2_rows p2_start
    p2_native_m p2_native_m
    p2_rows_wellformed p2_rows_nonempty p2_state_length
    p2_left_infinite_ok eq_refl).
  - exact p2_native_m_pos.
  - apply Nat.le_refl.
  - exact p2_native_m_lt20.
  - exact p2_native_halted.
Qed.

Theorem p2r_x86_binary_halt : X86BinaryHaltRunN 2 p2r_rows p2r_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 2 p2r_rows p2r_start
    p2r_native_m p2r_native_m
    p2r_rows_wellformed p2r_rows_nonempty p2r_state_length
    p2r_left_infinite_ok eq_refl).
  - pose proof p2r_native_m_ge4. lia.
  - apply Nat.le_refl.
  - exact p2r_native_m_lt20.
  - exact p2r_native_halted.
Qed.

Theorem p2s_x86_binary_halt : X86BinaryHaltRunN 2 p2_rows p2s_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 2 p2_rows p2s_start
    p2s_native_m p2s_native_m
    p2_rows_wellformed p2_rows_nonempty p2s_state_length
    p2s_left_infinite_ok eq_refl).
  - pose proof p2s_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p2s_native_m_lt20.
  - exact p2s_native_halted.
Qed.

Theorem p3r_x86_binary_halt : X86BinaryHaltRunN 3 p3r_rows p3r_start.
Proof.
  apply (x86_binary_halt_of_native_halt_20N 3 p3r_rows p3r_start
    p3r_native_m p3r_native_m
    p3r_rows_wellformed p3r_rows_nonempty p3r_state_length
    p3r_left_infinite_ok eq_refl).
  - pose proof p3r_native_m_ge3. lia.
  - apply Nat.le_refl.
  - exact p3r_native_m_lt20.
  - exact p3r_native_halted.
Qed.

Print Assumptions tape_twice20_bound.
Print Assumptions address_halted_of_native_halt.
Print Assumptions x86_binary_halt_of_native_halt_20N.
Print Assumptions p1_native_m_lt20.
Print Assumptions p1l_native_m_lt20.
Print Assumptions p1r_native_m_lt20.
Print Assumptions p1r3_native_m_lt20.
Print Assumptions p1rf_native_m_lt20.
Print Assumptions p1w_native_m_lt20.
Print Assumptions p2_native_m_lt20.
Print Assumptions p2r_native_m_lt20.
Print Assumptions p2s_native_m_lt20.
Print Assumptions p3r_native_m_lt20.
Print Assumptions p1_x86_binary_halt.
Print Assumptions p1f_x86_binary_halt.
Print Assumptions p1l_x86_binary_halt.
Print Assumptions p1r_x86_binary_halt.
Print Assumptions p1r3_x86_binary_halt.
Print Assumptions p1rf_x86_binary_halt.
Print Assumptions p1w_x86_binary_halt.
Print Assumptions p2_x86_binary_halt.
Print Assumptions p2r_x86_binary_halt.
Print Assumptions p2s_x86_binary_halt.
Print Assumptions p3r_x86_binary_halt.
