(** * x86-64 universality with actual head-window bounds

    Replaces the conservative small-window arithmetic condition
    [tape_lo + Kw + m + 2 <= 2^32] by the actual physical head-window
    bounds used by the VM bridge: [tape_lo + tn <= 2^32] for the real
    tape length [tn], together with the actual per-step head-position
    hypotheses.  The [m <= Kw] reflection condition is retained because
    it identifies the embedded zipper run with the source run. *)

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
  MinskyNaN16LiteralX64Bit32Audit
  MinskyNaN16LiteralWanderN MinskyNaN16LiteralUnifiedN
  MinskyNaN16LiteralLoopIter MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteLift MinskyLeftInfiniteSentinel
  MinskyLeftInfiniteClockRun MinskyBookRawBuffer MinskyWideSource
  MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Definition lic_x64_head_window_halting
    (rows : list WideSourceRow) (c0 : LeftInfiniteConfig) : Prop :=
  exists tn Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (S m < 2 ^ 32)%nat /\
    (264 <= tn)%nat /\
    (tape_lo + tn <= 2 ^ 32)%nat /\
    c_halted (run m (lic_native_init rows c0 Kw)) = true /\
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) /\
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw) /\
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn).

Definition X64HeadReferenceHaltedRunN
    (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig) : Prop :=
  exists tn Kw m k X,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (S m < 2 ^ 32)%nat /\
    (264 <= tn)%nat /\
    (tape_lo + tn <= 2 ^ 32)%nat /\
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

Lemma lic_x64_head_window_intro :
  forall rows c0 tn Kw m,
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    (S m < 2 ^ 32)%nat ->
    (264 <= tn)%nat ->
    (tape_lo + tn <= 2 ^ 32)%nat ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw) ->
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    lic_x64_head_window_halting rows c0.
Proof.
  intros rows c0 tn Kw m
    Hmpos HmKw HKw32 HSm Hge264 Htn
    Hhaltm Hbefore Hlower Hupper.
  unfold lic_x64_head_window_halting.
  exists tn, Kw, m.
  refine (conj Hmpos (conj HmKw (conj HKw32
    (conj HSm (conj Hge264 (conj Htn (conj Hhaltm
    (conj Hbefore (conj Hlower Hupper))))))))).
Qed.

Lemma lic_x64_window_to_head_window :
  forall rows c0,
    lic_halted c0 = false ->
    lic_x64_window_halting rows c0 ->
    lic_x64_head_window_halting rows c0.
Proof.
  intros rows c0 Hhalt0 [Kw [m [Hmpos [HmKw [Hsum Hhalt]]]]].
  set (cfg := lic_native_init rows c0 Kw).
  assert (HcfgNotHalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hdec : forall i,
    {c_halted (run i cfg) = true} +
    {~ c_halted (run i cfg) = true}).
  { intro i. destruct (c_halted (run i cfg)) eqn:E.
    - left. reflexivity.
    - right. intro H. discriminate. }
  destruct (minimal_witness (fun i => c_halted (run i cfg) = true)
    Hdec m Hhalt) as [m0 [Hm0lem [Hm0halt Hm0min]]].
  assert (Hm0pos : (1 <= m0)%nat).
  { destruct m0 as [|m0']; [|lia].
    cbn [run] in Hm0halt. rewrite HcfgNotHalt in Hm0halt.
    discriminate. }
  assert (Hbefore : forall i, i < m0 ->
    c_halted (run i cfg) = false).
  { intros i Hi.
    destruct (c_halted (run i cfg)) eqn:E; [|reflexivity].
    exfalso. exact (Hm0min i Hi E). }
  assert (Hm0Kw : (m0 <= Kw)%nat) by lia.
  assert (Hm0sum : tape_lo + Kw + m0 + 2 <= 2 ^ 32) by lia.
  assert (HKw32 : Kw < 2 ^ 32).
  { unfold tape_lo in Hm0sum. lia. }
  assert (HSm0 : S m0 < 2 ^ 32).
  { unfold tape_lo in Hm0sum. lia. }
  unfold cfg in Hm0halt, Hbefore.
  assert (Hlower : forall i, i < m0 ->
      0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw).
  { intros i Hi.
    exact (embed_head_lower_of_wanderN
      (lic_native_init rows c0 Kw) Kw m0 i Hi Hm0Kw). }
  destruct (le_lt_dec 264 (Kw + m0 + 2)) as [Hbig | Hsmall].
  - apply (lic_x64_head_window_intro rows c0 (Kw + m0 + 2) Kw m0);
      try assumption.
    + exact Hbig.
    + unfold tape_lo in *. lia.
    + intros i Hi.
      exact (embed_head_upper_of_wanderN
        (lic_native_init rows c0 Kw) Kw m0 (Kw + m0 + 2) i
        Hm0Kw Hi ltac:(lia)).
  - apply (lic_x64_head_window_intro rows c0 264 Kw m0);
      try assumption.
    + lia.
    + eapply Nat.le_trans; [|exact tape_lo_512_bound]; lia.
    + intros i Hi.
      exact (embed_head_upper_of_wanderN
        (lic_native_init rows c0 Kw) Kw m0 264 i
        Hm0Kw Hi ltac:(lia)).
Qed.

Lemma lic_x64_head_window_to_head_window :
  forall rows c0,
    lic_x64_head_window_halting rows c0 ->
    lic_head_window_halting rows c0.
Proof.
  intros rows c0
    [tn [Kw [m [Hmpos [HmKw [HKw32 [_ [_ [_ [Hhaltm
      [Hbefore [Hlower Hupper]]]]]]]]]]]].
  exists tn, Kw, m.
  split; [exact Hmpos|].
  split; [exact HKw32|].
  split; [exact Hhaltm|].
  split; [exact Hbefore|].
  split; [exact Hlower|exact Hupper].
Qed.

Lemma X64HeadReferenceHaltedRunN_to_source_halt :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    X64HeadReferenceHaltedRunN p rows c ->
    left_infinite_eventually_halts rows c.
Proof.
  intros p rows c Hwf Hne Hlen Hok
    [tn [Kw [m [k [X H]]]]].
  destruct H as
    (_Hmpos & HmKw & _HKw32 & _HSm & _Hge264 & _Htn &
     _Hbefore & _Hlower & _Hupper & _Hrun & _Hsafe & _Hhalt &
     _Hfull & _Hcert & Haddr).
  assert (HcfgRun : c_halted (run m
      (lic_native_init rows c Kw)) = true).
  { destruct (every_zipper_run_has_address_refinement m
      (lic_native_init rows c Kw) 0) as [_ [Hh _]].
    rewrite Hh. exact Haddr. }
  apply (proj2 (lic_lifted_halting_equivalence p rows c
    Hwf Hne Hlen Hok)).
  exists Kw, m. split; [exact HmKw|].
  unfold lic_native_init in HcfgRun. exact HcfgRun.
Qed.

Theorem nan0s_unified_image_x64_head_window_reference_iffN :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (lic_x64_head_window_halting rows c0 <->
     X64HeadReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0.
  split.
  - intros [tn [Kw [m [Hmpos [HmKw [HKw32 [HSm [Hge264 [Htn
      [Hhaltm [Hbefore [Hlower Hupper]]]]]]]]]]]].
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
    refine (conj Hmpos (conj HmKw (conj HKw32 (conj HSm
      (conj Hge264 (conj Htn (conj Hbefore (conj Hlower
      (conj Hupper (conj Hrun (conj Hsafe (conj Hhalt
      (conj Hfull (conj Hcert Haddr)))))))))))))).
  - intros [tn [Kw [m [k [X H]]]]].
    destruct H as
      (Hmpos & HmKw & HKw32 & HSm & Hge264 & Htn & Hbefore &
       Hlower & Hupper & _Hrun & _Hsafe & _Hhalt & _Hfull &
       _Hcert & Haddr).
    assert (HcfgRun : c_halted (run m
        (lic_native_init rows c0 Kw)) = true).
    { destruct (every_zipper_run_has_address_refinement m
        (lic_native_init rows c0 Kw) 0) as [_ [Hh _]].
      rewrite Hh. exact Haddr. }
    exact (lic_x64_head_window_intro rows c0 tn Kw m
      Hmpos HmKw HKw32 HSm Hge264 Htn HcfgRun Hbefore Hlower Hupper).
Qed.

Print Assumptions lic_x64_window_to_head_window.
Print Assumptions nan0s_unified_image_x64_head_window_reference_iffN.
Print Assumptions X64HeadReferenceHaltedRunN_to_source_halt.
