(** * x86-64 universality with a clock boundary instead of [m <= Kw]

    The previous physical head-window class retained the conservative
    inequality [m <= Kw] to reflect embedded native halting back to the
    source.  It can be replaced by the semantic bounded-clock condition
    [m <= lic_bounded_clock ... Kw ...], which is exactly the hypothesis
    used by the backward left-infinite simulation theorem. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceBinary
  MinskyNaN16LiteralX64ReferenceWindow
  MinskyNaN16LiteralX64Unconditional
  MinskyNaN16LiteralX64HeadWindow
  MinskyNaN16LiteralWanderN MinskyNaN16LiteralUnifiedN
  MinskyNaN16LiteralLoopIter MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteEncoding
  MinskyLeftInfiniteLift MinskyLeftInfiniteSentinel
  MinskyLeftInfiniteLeftDepth
  MinskyLeftInfiniteBounded MinskyLeftInfiniteLiftBackward
  MinskyLeftInfiniteClockRun
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Definition lic_x64_clock_window_halting
    (rows : list WideSourceRow) (c0 : LeftInfiniteConfig) : Prop :=
  exists tn Kw m,
    (1 <= m)%nat /\
    (S m < 2 ^ 32)%nat /\
    (264 <= tn)%nat /\
    (tape_lo + tn <= 2 ^ 32)%nat /\
    (m <= lic_bounded_clock (lic_lift_rows rows) Kw
      (lic_head c0 - Z.of_nat Kw - 2) (lic_lift_cfg c0))%nat /\
    c_halted (run m (lic_native_init rows c0 Kw)) = true /\
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) /\
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw) /\
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn).

Definition X64ClockReferenceHaltedRunN
    (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig) : Prop :=
  exists tn Kw m k X,
    (1 <= m)%nat /\
    (S m < 2 ^ 32)%nat /\
    (264 <= tn)%nat /\
    (tape_lo + tn <= 2 ^ 32)%nat /\
    (m <= lic_bounded_clock (lic_lift_rows rows) Kw
      (lic_head c - Z.of_nat Kw - 2) (lic_lift_cfg c))%nat /\
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c Kw)) = false) /\
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c Kw) 0)) Kw) /\
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c Kw) 0)) Kw + 1 < tn) /\
    lp_runN tn k (x64_embedded_loop_init tn rows c Kw m) = X /\
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full /\
    lp_halted X = true /\
    x64_embedded_full_check tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] true true = true /\
    X64RefHaltedCertificate tn rows c Kw m k X /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c Kw) 0)) = true.

Lemma lic_x64_clock_window_halting_not_halted :
  forall rows c0,
    lic_x64_clock_window_halting rows c0 ->
    lic_halted c0 = false.
Proof.
  intros rows c0 H.
  destruct H as [tn [Kw [m H]]].
  destruct H as (Hmpos & _HSm & _Hge & _Htn & _Hclk & _Hhaltm &
    Hbefore & _Hlower & _Hupper).
  destruct (lic_halted c0) eqn:Eh; [|reflexivity].
  exfalso.
  specialize (Hbefore 0 ltac:(lia)).
  cbn [run] in Hbefore.
  unfold lic_native_init in Hbefore.
  rewrite Eh in Hbefore.
  cbn in Hbefore.
  discriminate Hbefore.
Qed.

Lemma X64ClockReferenceHaltedRunN_not_halted :
  forall p rows c,
    X64ClockReferenceHaltedRunN p rows c ->
    lic_halted c = false.
Proof.
  intros p rows c H.
  destruct H as [tn [Kw [m [k [X H]]]]].
  destruct H as
    (Hmpos & _ & _ & _ & _ & Hbefore & _ & _ & _ & _ & _ & _ & _ & _).
  destruct (lic_halted c) eqn:Eh; [|reflexivity].
  exfalso.
  specialize (Hbefore 0 ltac:(lia)).
  cbn [run] in Hbefore.
  unfold lic_native_init in Hbefore.
  rewrite Eh in Hbefore.
  cbn in Hbefore.
  discriminate Hbefore.
Qed.

Lemma head_of_embed_config_zero :
  forall cfg Kw,
    head_of (embed_config cfg 0) Kw = Kw.
Proof.
  intros cfg Kw.
  unfold head_of, embed_config. cbn [a_head].
  replace (0 + Z.of_nat Kw)%Z with (Z.of_nat Kw) by lia.
  apply Nat2Z.id.
Qed.

Lemma x64_clock_window_Kw_lt :
  forall rows c0 tn Kw m,
    (1 <= m)%nat ->
    (tape_lo + tn <= 2 ^ 32)%nat ->
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    (Kw < 2 ^ 32)%nat.
Proof.
  intros rows c0 tn Kw m Hmpos Htn Hupper.
  specialize (Hupper 0 ltac:(lia)).
  cbn [address_run] in Hupper.
  rewrite head_of_embed_config_zero in Hupper.
  unfold tape_lo in Htn. lia.
Qed.

Lemma lic_x64_clock_window_intro :
  forall rows c0 tn Kw m,
    (1 <= m)%nat ->
    (S m < 2 ^ 32)%nat ->
    (264 <= tn)%nat ->
    (tape_lo + tn <= 2 ^ 32)%nat ->
    (m <= lic_bounded_clock (lic_lift_rows rows) Kw
      (lic_head c0 - Z.of_nat Kw - 2) (lic_lift_cfg c0))%nat ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw) ->
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    lic_x64_clock_window_halting rows c0.
Proof.
  intros rows c0 tn Kw m
    Hmpos HSm Hge264 Htn Hclk Hhaltm Hbefore Hlower Hupper.
  unfold lic_x64_clock_window_halting.
  exists tn, Kw, m.
  refine (conj Hmpos (conj HSm (conj Hge264
    (conj Htn (conj Hclk (conj Hhaltm (conj Hbefore
    (conj Hlower Hupper)))))))).
Qed.

Lemma lic_x64_head_window_to_clock_window :
  forall p rows c0,
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    lic_x64_head_window_halting rows c0 ->
    lic_x64_clock_window_halting rows c0.
Proof.
  intros p rows c0 Hwf Hne Hlen
    [tn [Kw [m [Hmpos [HmKw [_HKw32 [HSm [Hge264 [Htn
      [Hhaltm [Hbefore [Hlower Hupper]]]]]]]]]]]].
  assert (Hwf' : Forall (wide_row_wellformed (p + 2))
      (lic_lift_rows rows)).
  { apply lic_lift_rows_wellformed. exact Hwf. }
  assert (Hne' : lic_lift_rows rows <> []).
  { destruct rows as [|r rest]; [contradiction|].
    simpl. discriminate. }
  assert (Hlen' : Datatypes.length (lic_state (lic_lift_cfg c0)) = p + 2)
    by (rewrite lic_lift_cfg_state_length; lia).
  assert (HclkK : (Kw <= lic_bounded_clock (lic_lift_rows rows) Kw
      (lic_head c0 - Z.of_nat Kw - 2) (lic_lift_cfg c0))%nat).
  { exact (lic_bounded_clock_at_least_steps_general Kw (p + 2)
      (lic_lift_rows rows)
      (lic_head c0 - Z.of_nat Kw - 2) (lic_lift_cfg c0)
      Hwf' Hne' Hlen'). }
  assert (Hclk : (m <= lic_bounded_clock (lic_lift_rows rows) Kw
      (lic_head c0 - Z.of_nat Kw - 2) (lic_lift_cfg c0))%nat) by lia.
  exact (lic_x64_clock_window_intro rows c0 tn Kw m
    Hmpos HSm Hge264 Htn Hclk Hhaltm Hbefore Hlower Hupper).
Qed.

Lemma X64ClockReferenceHaltedRunN_to_source_halt :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    X64ClockReferenceHaltedRunN p rows c ->
    left_infinite_eventually_halts rows c.
Proof.
  intros p rows c Hwf Hne Hlen Hok Href.
  assert (Hhalt0 : lic_halted c = false)
    by (apply (X64ClockReferenceHaltedRunN_not_halted p rows c); exact Href).
  destruct Href as [tn [Kw [m [k [X H]]]]].
  destruct H as
    (_Hmpos & _HSm & _Hge264 & _Htn & Hclk &
     _Hbefore & _Hlower & _Hupper & _Hrun & _Hsafe & _Hhalt &
     _Hfull & _Hcert & Haddr).
  set (lo := (lic_head c - Z.of_nat Kw - 2)%Z).
  assert (Hleft : lic_left_ok lo Kw c).
  { subst lo. apply (lic_left_ok_window Kw Kw c (Nat.le_refl Kw) Hok). }
  assert (HcfgRun : c_halted (run m
      (lic_native_init rows c Kw)) = true).
  { destruct (every_zipper_run_has_address_refinement m
      (lic_native_init rows c Kw) 0) as [_ [Hh _]].
    rewrite Hh. exact Haddr. }
  assert (Hnative' : c_halted (run m
      (lic_q5_encode lo (lic_lift_cfg c)
        (lic_book_rows (lic_lift_rows rows)) [])) = true).
  { subst lo. unfold lic_native_init in HcfgRun.
    rewrite Hhalt0 in HcfgRun. exact HcfgRun. }
  assert (Hwf' : Forall (wide_row_wellformed (p + 2))
      (lic_lift_rows rows)).
  { apply lic_lift_rows_wellformed. exact Hwf. }
  assert (Hne' : lic_lift_rows rows <> []).
  { destruct rows as [|r rest]; [contradiction|].
    simpl. discriminate. }
  assert (Hlen' : Datatypes.length (lic_state (lic_lift_cfg c)) = p + 2)
    by (rewrite lic_lift_cfg_state_length; lia).
  destruct (lic_lifted_native_halt_to_source Kw p lo c rows m
    Hwf Hne Hlen Hleft Hhalt0 Hclk Hnative')
    as [k' [_ Hhalt]].
  apply (proj2 (left_infinite_halts_lift rows c)).
  exists k'. exact Hhalt.
Qed.

Theorem nan0s_unified_image_x64_clock_window_reference_iffN :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    (lic_x64_clock_window_halting rows c0 <->
     X64ClockReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok.
  split.
  - intros Hclkwin.
    assert (Hhalt0 : lic_halted c0 = false)
      by (apply (lic_x64_clock_window_halting_not_halted rows c0);
        exact Hclkwin).
    destruct Hclkwin as [tn [Kw [m [Hmpos [HSm [Hge264 [Htn [Hclk
      [Hhaltm [Hbefore [Hlower Hupper]]]]]]]]]]].
    destruct (embed_x86_binary_halt_pc_of_head_boundsN tn rows c0 Kw m
      Htn Hhalt0 Hhaltm Hbefore Hmpos HSm Hlower Hupper Hge264)
      as [k [X (Hrun & Hsafe & Hhalt & _Hrest)]].
    assert (Hready : LPReadyN tn
        (x64_embedded_loop_init tn rows c0 Kw m)).
    { unfold x64_embedded_loop_init.
      apply LPReadyN_lp_loop_initN. exact HSm. }
    assert (Hfull : x64_embedded_full_check tn k
        (x64_embedded_loop_init tn rows c0 Kw m) [7] true true = true).
    { exact (x64_embedded_full_check_unconditional tn rows c0 Kw m k X
        Hready Hrun Hsafe Hhalt). }
    assert (Hcert : X64RefHaltedCertificate tn rows c0 Kw m k X).
    { exact (x64_embedded_full_check_reference_certificate
        tn rows c0 Kw m k k X HSm Hfull Hrun Hsafe Hhalt). }
    assert (Haddr : a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true).
    { exact (address_halted_of_native_halt m rows c0 Kw Hhaltm). }
    exists tn, Kw, m, k, X.
    refine (conj Hmpos (conj HSm (conj Hge264 (conj Htn (conj Hclk (conj Hbefore (conj Hlower (conj Hupper (conj Hrun (conj Hsafe (conj Hhalt (conj Hfull (conj Hcert Haddr))))))))))))).
  - intros [tn [Kw [m [k [X H]]]]].
    destruct H as
      (Hmpos & HSm & Hge264 & Htn & Hclk & Hbefore &
       Hlower & Hupper & _Hrun & _Hsafe & _Hhalt & _Hfull &
       _Hcert & Haddr).
    assert (HcfgRun : c_halted (run m
        (lic_native_init rows c0 Kw)) = true).
    { destruct (every_zipper_run_has_address_refinement m
        (lic_native_init rows c0 Kw) 0) as [_ [Hh _]].
      rewrite Hh. exact Haddr. }
    exact (lic_x64_clock_window_intro rows c0 tn Kw m
      Hmpos HSm Hge264 Htn Hclk HcfgRun
      Hbefore Hlower Hupper).
Qed.

Theorem X64ClockReferenceHaltedRunN_of_reference :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    X64ReferenceHaltedRunN p rows c ->
    X64ClockReferenceHaltedRunN p rows c.
Proof.
  intros p rows c Hwf Hne Hlen Hok Hhalt0 Href.
  apply (proj1 (nan0s_unified_image_x64_clock_window_reference_iffN p rows c
    Hwf Hne Hlen Hok)).
  apply (lic_x64_head_window_to_clock_window p rows c Hwf Hne Hlen).
  apply (lic_x64_window_to_head_window rows c Hhalt0).
  exact (X64ReferenceHaltedRunN_x64_window p rows c Href).
Qed.

Print Assumptions x64_clock_window_Kw_lt.
Print Assumptions lic_x64_clock_window_halting_not_halted.
Print Assumptions X64ClockReferenceHaltedRunN_not_halted.
Print Assumptions X64ClockReferenceHaltedRunN_of_reference.
Print Assumptions lic_x64_head_window_to_clock_window.
Print Assumptions X64ClockReferenceHaltedRunN_to_source_halt.
Print Assumptions nan0s_unified_image_x64_clock_window_reference_iffN.
