(** * Bounded reflection from clock-window reference runs

    Strengthens the reflection direction by keeping the source horn
    bound: if a clock-window reference witness with parameter [Kw]
    halts, then the source halts at some step [k <= Kw]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralLoopRep
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteEncoding
  MinskyLeftInfiniteLift MinskyLeftInfiniteLeftDepth
  MinskyLeftInfiniteBounded MinskyLeftInfiniteLiftBackward
  MinskyLeftInfiniteUniversality
  MinskyWideSource MinskyTable MinskyNaN16Universality
  MinskyAddressRefinement.

Open Scope nat_scope.

Theorem X64ClockReferenceHaltedRunN_to_source_halt_bounded :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    X64ClockReferenceHaltedRunN p rows c ->
    exists Kw k,
      (k <= Kw)%nat /\
      lic_halted (left_infinite_run k rows c) = true.
Proof.
  intros p rows c Hwf Hne Hlen Hok Href.
  assert (Hhalt0 : lic_halted c = false).
  { apply (X64ClockReferenceHaltedRunN_not_halted p rows c). exact Href. }
  destruct Href as [tn [Kw [m [k [X H]]]]].
  destruct H as
    (_Hmpos & _HSm & _Hge & _Htn & Hclk & _Hbefore & _Hlower &
     _Hupper & _Hrun & _Hsafe & _Hhalt & _Hfull & _Hcert & Haddr).
  set (lo := (lic_head c - Z.of_nat Kw - 2)%Z).
  assert (Hleft : lic_left_ok lo Kw c).
  { unfold lo. apply (lic_left_ok_window Kw Kw c (Nat.le_refl Kw) Hok). }
  assert (HcfgRun : c_halted (run m
      (lic_native_init rows c Kw)) = true).
  { destruct (every_zipper_run_has_address_refinement m
      (lic_native_init rows c Kw) 0) as [_ [Hh _]].
    rewrite Hh. exact Haddr. }
  assert (Hnative' : c_halted (run m
      (lic_q5_encode lo (lic_lift_cfg c)
        (lic_book_rows (lic_lift_rows rows)) [])) = true).
  { unfold lo. unfold lic_native_init in HcfgRun.
    rewrite Hhalt0 in HcfgRun. exact HcfgRun. }
  destruct (lic_lifted_native_halt_to_source Kw p lo c rows m
    Hwf Hne Hlen Hleft Hhalt0 Hclk Hnative') as [k' [Hle Hhalt]].
  exists Kw, k'. split; [exact Hle|].
  rewrite <- (left_infinite_run_lift k' rows c) in Hhalt.
  cbn [lic_halted lic_lift_cfg] in Hhalt.
  exact Hhalt.
Qed.

Print Assumptions X64ClockReferenceHaltedRunN_to_source_halt_bounded.
