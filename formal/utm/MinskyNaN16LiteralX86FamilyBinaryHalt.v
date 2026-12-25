(** * Parameterized source families reaching x86 binary HALT

    Extends the fixed concrete-class witnesses with parameterized source
    families.  The [p1f] family has a uniform clock bound below [2^20],
    yielding an unconditional family theorem.  The remaining families
    take an explicit clock value [Kw] and the non-wrapping tape-window
    side condition [tape_lo + Kw + Kw + 2 <= 2^32], and otherwise
    produce actual [x_halted] x86 block runs. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralBridge MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralLoaderN MinskyNaN16LiteralImageN
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralLoopControlN
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralLoopFrame
  MinskyNaN16LiteralLoopFrameN MinskyNaN16LiteralLoopHalt
  MinskyNaN16LiteralLoopHaltN MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopIterN MinskyNaN16LiteralLoopSafe
  MinskyNaN16LiteralLoopSafeN MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopRepN MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralStaticSafety MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX86LoopHalt MinskyNaN16LiteralX86MainExit
  MinskyNaN16LiteralX86PutsHalt MinskyNaN16LiteralX86MainHalt
  MinskyNaN16LiteralX86MainPrefix MinskyNaN16LiteralX86MainCompare
  MinskyNaN16LiteralX86MainArith MinskyNaN16LiteralX86MainTest
  MinskyNaN16LiteralX86BinaryHalt
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralWanderN
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1FFam MinskyNaN16LiteralUnifiedP1L
  MinskyNaN16LiteralUnifiedP1R MinskyNaN16LiteralUnifiedP1R3
  MinskyNaN16LiteralUnifiedP1RF MinskyNaN16LiteralUnifiedP1RFam
  MinskyNaN16LiteralUnifiedP1W MinskyNaN16LiteralUnifiedP1WFam
  MinskyNaN16LiteralUnifiedP2 MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2RFam MinskyNaN16LiteralUnifiedP2S
  MinskyNaN16LiteralUnifiedP3R MinskyNaN16LiteralUnifiedP3RFam
  MinskyNaN16LiteralUnifiedPWRight MinskyNaN16LiteralUnifiedPWLookup
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem x86_binary_halt_of_native_halt_32N :
  forall (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig)
         Kw m,
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + Kw + m + 2 <= 2 ^ 32)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    X86BinaryHaltRunN p rows c.
Proof.
  intros p rows c Kw m Hwf Hne Hlen Hok Hhalt0
    Hmpos HmKw HKw32 Hsum32 Hhaltm.
  unfold X86BinaryHaltRunN.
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

(** ** Uniform family: [p1f] for every shift [R] *)

Theorem p1f_R_x86_binary_halt :
  forall R, X86BinaryHaltRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intro R.
  apply (x86_binary_halt_of_native_halt_20N 1 p1r_rows
    (p1f_shift_start R) (p1f_R_clock R) (p1f_R_clock R)
    p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R) eq_refl).
  - apply p1f_R_clock_pos.
  - apply Nat.le_refl.
  - apply p1f_R_clock_lt20.
  - apply p1f_R_native_halted_of_clock;
      [reflexivity | apply p1f_R_clock_pos].
Qed.

(** ** Clock-parameterized families *)

Theorem p1r_R_x86_binary_halt :
  forall R Kw,
    Kw = p1r_fam_clock R ->
    S R <= Kw ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + Kw + Kw + 2 <= 2 ^ 32)%nat ->
    X86BinaryHaltRunN 1 p1r_rows (p1r_fam_start R).
Proof.
  intros R Kw HKw Hge Hlt Htape.
  apply (x86_binary_halt_of_native_halt_32N 1 p1r_rows
    (p1r_fam_start R) Kw Kw
    p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length R) (p1r_fam_left_infinite_ok R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - exact Htape.
  - apply p1r_fam_native_halted_of_clock; assumption.
Qed.

Theorem p1w_R_x86_binary_halt :
  forall R Kw,
    Kw = p1w_R_clock R ->
    S R <= Kw ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + Kw + Kw + 2 <= 2 ^ 32)%nat ->
    X86BinaryHaltRunN 1 [p1w_row] (p1w_start_R R).
Proof.
  intros R Kw HKw Hge Hlt Htape.
  apply (x86_binary_halt_of_native_halt_32N 1 [p1w_row]
    (p1w_start_R R) Kw Kw
    p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length R) (p1w_R_left_infinite_ok R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - exact Htape.
  - apply p1w_R_native_halted_of_clock; assumption.
Qed.

Theorem p2r_R_x86_binary_halt :
  forall R Kw,
    Kw = p2r_R_clock R ->
    S R <= Kw ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + Kw + Kw + 2 <= 2 ^ 32)%nat ->
    X86BinaryHaltRunN 2 p2r_rows (p2r_start_R R).
Proof.
  intros R Kw HKw Hge Hlt Htape.
  apply (x86_binary_halt_of_native_halt_32N 2 p2r_rows
    (p2r_start_R R) Kw Kw
    p2r_rows_wellformed p2r_rows_nonempty
    (p2r_start_R_state_length R) (p2r_start_R_left_infinite_ok R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - exact Htape.
  - apply p2r_R_native_halted_of_clock; assumption.
Qed.

Theorem p3r_R_x86_binary_halt :
  forall R Kw,
    Kw = p3r_R_clock R ->
    S R <= Kw ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + Kw + Kw + 2 <= 2 ^ 32)%nat ->
    X86BinaryHaltRunN 3 p3r_rows (p3r_start_R R).
Proof.
  intros R Kw HKw Hge Hlt Htape.
  apply (x86_binary_halt_of_native_halt_32N 3 p3r_rows
    (p3r_start_R R) Kw Kw
    p3r_rows_wellformed p3r_rows_nonempty
    (p3r_start_R_state_length R) (p3r_start_R_left_infinite_ok R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - exact Htape.
  - apply p3r_R_native_halted_of_clock; assumption.
Qed.

Theorem pwr_R_x86_binary_halt :
  forall p R Kw,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + Kw + Kw + 2 <= 2 ^ 32)%nat ->
    X86BinaryHaltRunN p (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R Kw HKw Hge Hlt Htape.
  apply (x86_binary_halt_of_native_halt_32N p (pwr_rows p)
    (pwr_start_R p R) Kw Kw
    (pwr_rows_wellformed p) (pwr_rows_nonempty p)
    (pwr_start_R_state_length p R) (pwr_start_R_left_infinite_ok p R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - exact Htape.
  - apply pwr_R_native_halted_of_clock; assumption.
Qed.

Theorem pwl_x86_binary_halt :
  forall p Kw,
    1 <= p ->
    Kw = pwl_clock p ->
    2 <= Kw ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + Kw + Kw + 2 <= 2 ^ 32)%nat ->
    X86BinaryHaltRunN p (pwl_rows p) (pwl_start p).
Proof.
  intros p Kw Hp HKw Hge Hlt Htape.
  apply (x86_binary_halt_of_native_halt_32N p (pwl_rows p)
    (pwl_start p) Kw Kw
    (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p)
    (pwl_start_state_length p) (pwl_start_left_infinite_ok p) eq_refl).
  - lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - exact Htape.
  - apply pwl_native_halted_of_clock; assumption.
Qed.

Print Assumptions x86_binary_halt_of_native_halt_32N.
Print Assumptions p1f_R_x86_binary_halt.
Print Assumptions p1r_R_x86_binary_halt.
Print Assumptions p1w_R_x86_binary_halt.
Print Assumptions p2r_R_x86_binary_halt.
Print Assumptions p3r_R_x86_binary_halt.
Print Assumptions pwr_R_x86_binary_halt.
Print Assumptions pwl_x86_binary_halt.
