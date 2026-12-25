(** * X86 universal halt-cell theorem for the unified image

    Replays the source-halting equivalence at the x86 block level.  For
    a source that eventually halts, the assembled image with the loop
    entry state of counter [S m] runs under [x86_run_block] for some fuel
    [k], with an [x86_repN]-related literal state, and the flat-byte halt
    cell (memory cell 102) is nonzero.  Conversely, the existence of such
    an x86 run together with the address-machine halting certificate
    reflects source halting.

    The arithmetic side condition [tape_lo + Kw + m + 2 <= 2^32] is
    explicit: it is exactly the non-wrapping 32-bit tape-address window
    required by the literal executor at tape size [tn = Kw + m + 2]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopFrameN
  MinskyNaN16LiteralLoopHalt MinskyNaN16LiteralLoopHaltN
  MinskyNaN16LiteralLoopIter MinskyNaN16LiteralLoopIterN
  MinskyNaN16LiteralLoopSafe MinskyNaN16LiteralLoopSafeN
  MinskyNaN16LiteralLoopRep MinskyNaN16LiteralLoopRepN
  MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Initial
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86LoopHalt
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralWanderN
  MinskyNaN16LiteralX86AlwaysRight MinskyNaN16Action
  MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyBookRawBuffer
  MinskyLeftInfiniteClockRun MinskyWideSource
  MinskyAddressRefinement MinskyTable MinskyTableData
  MinskyNaN16LiteralPuts.

Open Scope nat_scope.

Theorem nan0s_unified_image_x86_halt_cell_iffN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      tape_lo + Kw + m + 2 <= 2 ^ 32) ->
    (left_infinite_eventually_halts rows c0 <->
     exists tn Kw m k,
       (1 <= m)%nat /\
       (m <= Kw)%nat /\
       (Kw < 2 ^ 32)%nat /\
       (Kw + m + 1 < tn)%nat /\
       (tape_lo + tn <= 2 ^ 32)%nat /\
       x86_repN tn
         (lp_runN tn k
           (lp_loop_initN tn
             (embed_config (lic_native_init rows c0 Kw) 0)
             Kw (S m) Kw))
         (x86_run_block k
           (x86_state_of_lp
             (lp_loop_initN tn
               (embed_config (lic_native_init rows c0 Kw) 0)
               Kw (S m) Kw))) /\
       x86_halt_cell_nonzero
         (x86_run_block k
           (x86_state_of_lp
             (lp_loop_initN tn
               (embed_config (lic_native_init rows c0 Kw) 0)
               Kw (S m) Kw))) /\
       a_halted (address_run m address_step_indexed
         (embed_config (lic_native_init rows c0 Kw) 0)) = true).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hbound.
  split.
  - intros Hsrc.
    destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
      Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [HnotHaltm Hbefore]]]]]].
    pose proof (Hbound Kw m HmKw Hhaltm Hbefore) as Hsum32.
    assert (HKw32 : Kw < 2 ^ 32) by (unfold tape_lo in Hsum32; lia).
    assert (Hsum32' : tape_lo + (Kw + m + 2) <= 2 ^ 32) by lia.
    destruct (embed_x86_halt_cell_of_wanderN (Kw + m + 2) rows c0 Kw m
      Hsum32' HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw ltac:(lia))
      as [k [X [Hrun [Hfr [Hsafe [Hwin [Hsym [Hp103 [Hrep Hcell]]]]]]]]].
    exists (Kw + m + 2), Kw, m, k.
    split; [exact Hmpos|].
    split; [exact HmKw|].
    split; [exact HKw32|].
    split; [lia|].
    split; [exact Hsum32'|].
    split; [rewrite Hrun; exact Hrep|].
    split; [exact Hcell|].
    pose proof (every_zipper_run_has_address_refinement m
      (lic_native_init rows c0 Kw) 0) as Hbis.
    destruct Hbis as [_ [Hh _]].
    rewrite <- Hh. exact Hhaltm.
  - intros [tn [Kw [m [k Hrest]]]].
    destruct Hrest as (_ & HmKw & _ & _ & _ & _ & _ & Haddr).
    assert (HcfgRun : c_halted (run m
        (lic_native_init rows c0 Kw)) = true).
    { pose proof (every_zipper_run_has_address_refinement m
        (lic_native_init rows c0 Kw) 0) as Hbis.
      destruct Hbis as [_ [Hh_m _]].
      rewrite Hh_m. exact Haddr. }
    apply (proj2 (lic_lifted_halting_equivalence p rows c0
      Hwf Hne Hlen Hok)).
    exists Kw, m. split; [exact HmKw|].
    unfold lic_native_init in HcfgRun. exact HcfgRun.
Qed.

Print Assumptions nan0s_unified_image_x86_halt_cell_iffN.

(** ** Concrete always-right instance at tape size 512 *)

Theorem always_right_x86_halt_cell_512N :
  exists k,
    x86_repN 512
      (lp_runN 512 k
        (lp_loop_initN 512 always_right_loop_cfg 128 528 128))
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN 512 always_right_loop_cfg 128 528 128))) /\
    x86_halt_cell_nonzero
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN 512 always_right_loop_cfg 128 528 128))).
Proof.
  unfold always_right_loop_cfg.
  assert (Htn : tape_lo + 512 <= 2 ^ 32).
  { unfold tape_lo. apply Nat.lt_le_incl.
    apply Nat.lt_le_trans with (m := 2 ^ 13);
      [apply Nat.ltb_lt; vm_compute; reflexivity |
       apply Nat.pow_le_mono_r; lia]. }
  assert (Hmlt : S 527 < 2 ^ 32).
  { apply Nat.lt_le_trans with (m := 2 ^ 10);
      [apply Nat.ltb_lt; vm_compute; reflexivity |
       apply Nat.pow_le_mono_r; lia]. }
  destruct (embed_x86_halt_cell_of_head_boundsN 512 always_right_rows
    lic_always_right_start 128 527
    Htn eq_refl always_right_cfg_halted_527
    always_right_cfg_not_halted_before ltac:(lia) Hmlt
    ltac:(intros i Hi; destruct (always_right_head_bounds_512 i ltac:(lia)) as [B1 _]; exact B1)
    ltac:(intros i Hi; destruct (always_right_head_bounds_512 i Hi) as [_ B2]; exact B2))
    as [k [X [Hrun [Hfr [Hsafe [Hwin [Hsym [Hp103 [Hrep Hcell]]]]]]]]].
  exists k.
  split; [rewrite Hrun; exact Hrep| exact Hcell].
Qed.

Print Assumptions always_right_x86_halt_cell_512N.
