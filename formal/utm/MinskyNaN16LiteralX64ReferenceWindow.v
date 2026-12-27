(** * Windowed reference-augmented x86-64 universality

    The generic x64 reference universality theorem uses a global
    minimal-run window-bound contract.  This module packages the natural
    explicit 32-bit source-window class [lic_x64_window_halting] and
    proves the reference-augmented equivalence directly against that
    class, using one checked halting witness to choose the tape size.
    It also exports the reverse projection from a byte-level binary
    halt witness to the same windowed source predicate. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl MinskyNaN16LiteralX86RefIsaHwrLp
  MinskyNaN16LiteralX86RefIsaCapstone
  MinskyNaN16LiteralX86RefIsaInitial
  MinskyNaN16LiteralX86RefIsaEmbedded
  MinskyNaN16LiteralX86RefIsaEmbeddedInitial
  MinskyNaN16LiteralX86RefIsaFullCheckFixture
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Universality MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceUniversalitySplit
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralUnifiedN
  MinskyNaN16LiteralWanderN
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Opaque lp_run lp_runN x64_driver_run x64_full_state_of_lp x64_lim32.

Definition lic_x64_window_halting
    (rows : list WideSourceRow) (c0 : LeftInfiniteConfig) : Prop :=
  exists Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    tape_lo + Kw + m + 2 <= 2 ^ 32 /\
    c_halted (run m (lic_native_init rows c0 Kw)) = true.

Lemma lic_x64_window_halting_small_window :
  forall rows c0,
    lic_x64_window_halting rows c0 ->
    lic_small_window_halting rows c0.
Proof.
  intros rows c0 [Kw [m [Hmpos [HmKw [Hsum Hhalt]]]]].
  exists Kw, m. split; [exact Hmpos|].
  split; [exact HmKw|].
  split; [|exact Hhalt].
  unfold tape_lo in Hsum. lia.
Qed.

Lemma lic_x64_window_halting_source :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    lic_x64_window_halting rows c0 ->
    left_infinite_eventually_halts rows c0.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hx.
  exact (lic_small_window_halting_source p rows c0
    Hwf Hne Hlen Hok Hhalt0
    (lic_x64_window_halting_small_window rows c0 Hx)).
Qed.

Lemma X64ReferenceHaltedRunN_x64_window :
  forall (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig),
    X64ReferenceHaltedRunN p rows c ->
    lic_x64_window_halting rows c.
Proof.
  intros p rows c [Hbinary _].
  destruct Hbinary as [tn [Kw [m [k [X H]]]]].
  destruct H as
    (Hmpos & HmKw & _ & Hlt & _ & Htn & _ & _ & _ & _ & _ & _ & _ &
     _ & _ & _ & _ & _ & _ & Haddr).
  exists Kw, m. split; [exact Hmpos|].
  split; [exact HmKw|].
  assert (Hsum : tape_lo + Kw + m + 2 <= 2 ^ 32) by lia.
  split; [exact Hsum|].
  destruct (every_zipper_run_has_address_refinement m
    (lic_native_init rows c Kw) 0) as [_ [Hh _]].
  rewrite Hh. exact Haddr.
Qed.

Theorem nan0s_unified_image_x64_reference_window_iffN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (forall tn Kw m k X,
      (1 <= m)%nat ->
      (m <= Kw)%nat ->
      (Kw < 2 ^ 32)%nat ->
      (Kw + m + 1 < tn)%nat ->
      (264 <= tn)%nat ->
      (tape_lo + tn <= 2 ^ 32)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_embedded_full_check tn k
        (x64_embedded_loop_init tn rows c0 Kw m) [7] true true = true) ->
    (lic_x64_window_halting rows c0 <->
     X64ReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hfull.
  split.
  - intros [Kw0 [m0 [Hm0pos [Hm0Kw [Hsum0 Hhaltm0]]]]].
    set (cfg := lic_native_init rows c0 Kw0).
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
      Hdec m0 Hhaltm0) as [m [Hmle0 [Hhaltm Hminm]]].
    assert (Hmpos : (1 <= m)%nat).
    { destruct m as [|m']; [|lia].
      cbn [run] in Hhaltm. rewrite HcfgNotHalt in Hhaltm.
      discriminate. }
    assert (Hbefore : forall i, i < m ->
      c_halted (run i cfg) = false).
    { intros i Hi.
      destruct (c_halted (run i cfg)) eqn:E; [|reflexivity].
      exfalso. exact (Hminm i Hi E). }
    assert (HmKw : (m <= Kw0)%nat) by lia.
    assert (Hsum : tape_lo + Kw0 + m + 2 <= 2 ^ 32) by lia.
    assert (HKw32 : Kw0 < 2 ^ 32) by (unfold tape_lo in Hsum; lia).
    unfold cfg in Hhaltm, Hbefore.
    assert (Hexist : exists tn,
      (Kw0 + m + 1 < tn)%nat /\ (264 <= tn)%nat /\
      tape_lo + tn <= 2 ^ 32).
    { destruct (le_lt_dec (Kw0 + m + 2) 512) as [Hsmall | Hbig].
      - exists 512. split; [lia|]. split;
          [apply Nat.ltb_lt; vm_compute; reflexivity |
           exact tape_lo_512_bound].
      - exists (Kw0 + m + 2). split; [lia|]. split; [lia|exact Hsum]. }
    destruct Hexist as [tn [Hltn [Hge264 Htn32]]].
    assert (HSm : S m < 2 ^ 32).
    { assert (H2m : 2 * m < tn) by lia.
      assert (Htnle : tn <= 2 ^ 32) by lia.
      lia. }
    destruct (embed_x86_binary_halt_pc_of_wanderN tn rows c0 Kw0 m
      Htn32 HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hltn Hge264)
      as [k [X (Hrun & Hsafe & Hhalt & _Hrep & _HhaltX & _HcellX &
                _HpcL & _HpcX)]].
    assert (Hchk : x64_embedded_full_check tn k
        (x64_embedded_loop_init tn rows c0 Kw0 m) [7] true true = true).
    { exact (Hfull tn Kw0 m k X Hmpos HmKw HKw32 Hltn Hge264 Htn32
        Hhaltm Hbefore Hrun Hsafe Hhalt). }
    assert (Hold := x64_embedded_full_check_old tn k
      (x64_embedded_loop_init tn rows c0 Kw0 m) [7] true true Hchk).
    assert (Hbinary : X64BinaryHaltRunN p rows c0).
    { exact (x64_binary_halt_of_exact_check p rows c0 Kw0 m tn k
        Hwf Hne Hlen Hok Hhalt0 Hmpos HmKw HKw32 Htn32 Hltn Hge264
        Hhaltm Hbefore Hold). }
    split; [exact Hbinary|].
    exists tn, Kw0, m, k, X.
    split; [exact Hmpos|].
    split; [exact HmKw|].
    split; [exact HKw32|].
    split; [exact Hltn|].
    split; [exact Hge264|].
    split; [exact Htn32|].
    split; [exact Hrun|].
    split; [exact Hsafe|].
    split; [exact Hhalt|].
    split; [exact Hchk|].
    exact (x64_embedded_full_check_reference_certificate
      tn rows c0 Kw0 m k k X HSm Hchk Hrun Hsafe Hhalt).
  - intros Href.
    exact (X64ReferenceHaltedRunN_x64_window p rows c0 Href).
Qed.

Theorem nan0s_unified_image_x64_reference_window_iffN_split :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (forall tn Kw m k X,
      (1 <= m)%nat ->
      (m <= Kw)%nat ->
      (Kw < 2 ^ 32)%nat ->
      (Kw + m + 1 < tn)%nat ->
      (264 <= tn)%nat ->
      (tape_lo + tn <= 2 ^ 32)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_run_extra tn k (x64_embedded_loop_init tn rows c0 Kw m)) ->
    (forall tn Kw m k X,
      (1 <= m)%nat ->
      (m <= Kw)%nat ->
      (Kw < 2 ^ 32)%nat ->
      (Kw + m + 1 < tn)%nat ->
      (264 <= tn)%nat ->
      (tape_lo + tn <= 2 ^ 32)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_hwr_lp_ok_check tn fixture_prog_full k
        (x64_embedded_loop_init tn rows c0 Kw m) [7] = true) ->
    (forall tn Kw m k X,
      (1 <= m)%nat ->
      (m <= Kw)%nat ->
      (Kw < 2 ^ 32)%nat ->
      (Kw + m + 1 < tn)%nat ->
      (264 <= tn)%nat ->
      (tape_lo + tn <= 2 ^ 32)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_ref_lp_shadow_check tn fixture_prog_full k
        (x64_embedded_loop_init tn rows c0 Kw m) [7] true true = true) ->
    (lic_x64_window_halting rows c0 <->
     X64ReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hextra Hhwr Hshadow.
  eapply nan0s_unified_image_x64_reference_window_iffN;
    try assumption.
  intros tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
    Hhaltm Hbefore Hrun Hsafe HhaltX.
  apply (proj2 (x64_embedded_full_check_iff_components tn k
    (x64_embedded_loop_init tn rows c0 Kw m) [7] true true)).
  split; [|split].
  - apply x64_run_extra_halted_check_exact_complete.
    + rewrite Hrun. exact HhaltX.
    + apply (Hextra tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
        Hhaltm Hbefore Hrun Hsafe HhaltX).
  - apply (Hhwr tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
      Hhaltm Hbefore Hrun Hsafe HhaltX).
  - apply (Hshadow tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
      Hhaltm Hbefore Hrun Hsafe HhaltX).
Qed.

Print Assumptions lic_x64_window_halting_small_window.
Print Assumptions lic_x64_window_halting_source.
Print Assumptions X64ReferenceHaltedRunN_x64_window.
Print Assumptions nan0s_unified_image_x64_reference_window_iffN.
Print Assumptions nan0s_unified_image_x64_reference_window_iffN_split.
