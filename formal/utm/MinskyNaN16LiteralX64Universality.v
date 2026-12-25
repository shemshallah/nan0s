(** * Exact x86-64 extra-bound checker and universal byte-level HALT

    Isolates the sole semantic side condition needed to lift the generic
    x86 block binary-HALT equivalence to the dynamic x86-64 byte-IP loop:
    the load/store address bounds [x64_run_extra].  An exact boolean
    checker is proved sound and complete for this predicate, and the
    generic universality theorem is proved modulo an explicit premise
    discharging [x64_run_extra] for the minimal halted run. *)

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
  MinskyNaN16LiteralLoopRepN MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralStaticSafety MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX86LoopHalt MinskyNaN16LiteralX86MainExit
  MinskyNaN16LiteralX86PutsHalt MinskyNaN16LiteralX86MainHalt
  MinskyNaN16LiteralX86MainPrefix MinskyNaN16LiteralX86MainCompare
  MinskyNaN16LiteralX86MainArith MinskyNaN16LiteralX86MainTest
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX64RunProjection
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralWanderN
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Opaque lp_run lp_runN x64_driver_run x64_full_state_of_lp x64_lim32.

(** ** Exact extra-bound checker *)

Definition x64_step_extra_check_exact
    (L : LPState) (ins : InstrP) : bool :=
  match ins with
  | pLD _ a imm =>
      Nat.ltb (N.to_nat (lget_regN (lp_reg L) a) + imm) x64_lim32
  | pST _ a imm =>
      Nat.ltb (N.to_nat (lget_regN (lp_reg L) a) + imm) x64_lim32
  | pPUTC d => Nat.ltb d 16
  | _ => true
  end.

Lemma x64_step_extra_check_exact_sound :
  forall tn L ins,
    x64_step_extra_check_exact L ins = true ->
    x64_step_extra tn L ins.
Proof.
  intros tn L ins H.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x64_step_extra_check_exact x64_step_extra] in *; try exact I.
  - apply Nat.ltb_lt in H. exact H.
  - apply Nat.ltb_lt in H. exact H.
  - apply Nat.ltb_lt in H. exact H.
Qed.

Lemma x64_step_extra_check_exact_complete :
  forall tn L ins,
    x64_step_extra tn L ins ->
    x64_step_extra_check_exact L ins = true.
Proof.
  intros tn L ins H.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x64_step_extra_check_exact x64_step_extra] in *;
    try reflexivity.
  - apply Nat.ltb_lt. exact H.
  - apply Nat.ltb_lt. exact H.
  - apply Nat.ltb_lt. exact H.
Qed.

Fixpoint x64_run_extra_halted_check_exact
    (tn : nat) (fuel : nat) (L : LPState) : bool :=
  match fuel with
  | O => lp_halted L
  | S f =>
      if lp_halted L then true
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            x64_step_extra_check_exact L ins &&
            x64_run_extra_halted_check_exact tn f (lp_execN tn L ins)
        | None => false
        end
  end.

Transparent lp_runN.

Lemma x64_run_extra_halted_check_exact_sound :
  forall tn fuel L,
    x64_run_extra_halted_check_exact tn fuel L = true ->
    lp_halted (lp_runN tn fuel L) = true /\
    x64_run_extra tn fuel L.
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L H.
  - cbn [x64_run_extra_halted_check_exact] in H.
    cbn [lp_runN]. split; [exact H|exact I].
  - cbn [x64_run_extra_halted_check_exact] in H.
    destruct (lp_halted L) eqn:Eh.
    + cbn [lp_runN]. rewrite Eh. split; [exact Eh|].
      cbn [x64_run_extra]. rewrite Eh. exact I.
    + destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { discriminate H. }
      apply andb_true_iff in H. destruct H as [Hstep Hrec].
      destruct (IH (lp_execN tn L ins) Hrec) as [HhaltTail HextraTail].
      split.
      * rewrite (lp_run_succN tn f L Eh).
        unfold lp_stepN. rewrite Hdec. exact HhaltTail.
      * cbn [x64_run_extra]. rewrite Eh, Hdec. cbn.
        split; [apply x64_step_extra_check_exact_sound; exact Hstep |
                exact HextraTail].
Qed.

Lemma x64_run_extra_halted_check_exact_complete :
  forall tn fuel L,
    lp_halted (lp_runN tn fuel L) = true ->
    x64_run_extra tn fuel L ->
    x64_run_extra_halted_check_exact tn fuel L = true.
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L Hhalt Hextra.
  - cbn [lp_runN] in Hhalt.
    cbn [x64_run_extra_halted_check_exact]. exact Hhalt.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x64_run_extra_halted_check_exact]. rewrite Eh. reflexivity.
    + cbn [x64_run_extra] in Hextra. rewrite Eh in Hextra.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { destruct Hextra. }
      cbn in Hextra. destruct Hextra as [Hstep Htail].
      cbn [x64_run_extra_halted_check_exact]. rewrite Eh, Hdec. cbn.
      apply andb_true_iff. split.
      * exact (x64_step_extra_check_exact_complete tn L ins Hstep).
      * apply IH with (L := lp_execN tn L ins).
        -- rewrite (lp_run_succN tn f L Eh) in Hhalt.
           unfold lp_stepN in Hhalt. rewrite Hdec in Hhalt. exact Hhalt.
        -- exact Htail.
Qed.

Opaque lp_runN.

(** ** Binary-HALT construction from the exact checker *)

Theorem x64_binary_halt_of_exact_check :
  forall (p : nat) (rows : list WideSourceRow)
         (c : LeftInfiniteConfig) (Kw m tn bound : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + tn <= 2 ^ 32)%nat ->
    (Kw + m + 1 < tn)%nat ->
    (264 <= tn)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c Kw)) = false) ->
    x64_run_extra_halted_check_exact tn bound
      (x64_embedded_loop_init tn rows c Kw m) = true ->
    X64BinaryHaltRunN p rows c.
Proof.
  intros p rows c Kw m tn bound Hwf Hne Hlen Hok Hhalt0
    Hmpos HmKw HKw32 Htn Hsum Hge Hhaltm Hbefore Hchk.
  set (L0 := x64_embedded_loop_init tn rows c Kw m).
  destruct (embed_x86_binary_halt_pc_of_wanderN tn rows c Kw m
    Htn HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum Hge)
    as [k [X (Hrun & Hsafe & Hhalt & Hrep & HhaltX &
              HcellX & HpcL & HpcX)]].
  assert (HrunL : lp_runN tn k L0 = X).
  { unfold L0. exact Hrun. }
  assert (HsafeL : lp_run_safeN tn k L0 fixture_prog_full).
  { unfold L0. exact Hsafe. }
  assert (HSm : S m < 2 ^ 32).
  { assert (H2m : 2 * m < tn) by lia.
    assert (Htn32 : tn <= 2 ^ 32) by lia.
    lia. }
  assert (Hready : LPReadyN tn L0).
  { unfold L0, x64_embedded_loop_init.
    apply LPReadyN_lp_loop_initN. exact HSm. }
  assert (Hklt : lp_k L0 < 4).
  { unfold L0, x64_embedded_loop_init, lp_loop_initN.
    cbn [lp_k]. lia. }
  assert (HchkL :
      x64_run_extra_halted_check_exact tn bound L0 = true).
  { unfold L0. exact Hchk. }
  destruct (x64_run_extra_halted_check_exact_sound tn bound L0 HchkL)
    as [HhaltBound HextraBound].
  assert (Hhaltk : lp_halted (lp_runN tn k L0) = true).
  { rewrite HrunL. exact Hhalt. }
  assert (Hextrak : x64_run_extra tn k L0).
  { exact (x64_run_extra_halted_eq tn bound k L0
      HhaltBound HextraBound Hhaltk). }
  destruct (x64_ip_dynamic_run_state_of_lp_projection tn k L0
    fixture_prog_full fixture_x64_prog_blocks_wf
    Hready Hklt HsafeL Hextrak)
    as (_ & HrepDyn & HhaltDyn & HpcDyn & HoutDyn & HipDyn & Htrace).
  rewrite HrunL in HrepDyn, HhaltDyn, HpcDyn, HoutDyn.
  change (Z64FullRep tn X
    (ips_full (x64_ip_fixture_run tn k L0))) in HrepDyn.
  change (f_halted (ips_full (x64_ip_fixture_run tn k L0)) =
    lp_halted X) in HhaltDyn.
  change (f_pc (ips_full (x64_ip_fixture_run tn k L0)) =
    lp_pc X) in HpcDyn.
  change (f_out (ips_full (x64_ip_fixture_run tn k L0)) =
    lp_out X) in HoutDyn.
  change (ips_ip (x64_ip_fixture_run tn k L0) =
    x64_block_offset fixture_prog_full
      (f_pc (ips_full (x64_ip_fixture_run tn k L0)))) in HipDyn.
  assert (HpcDyn' :
      f_pc (ips_full (x64_ip_fixture_run tn k L0)) = 98 \/
      f_pc (ips_full (x64_ip_fixture_run tn k L0)) = 28).
  { destruct HpcL as [H98 | H28].
    - left. rewrite HpcDyn. exact H98.
    - right. rewrite HpcDyn. exact H28. }
  assert (HhaltDyn' :
      f_halted (ips_full (x64_ip_fixture_run tn k L0)) = true).
  { rewrite HhaltDyn. exact Hhalt. }
  assert (Haddr : a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c Kw) 0)) = true).
  { exact (address_halted_of_native_halt m rows c Kw Hhaltm). }
  unfold X64BinaryHaltRunN.
  exists tn, Kw, m, k, X.
  split; [exact Hmpos|].
  split; [exact HmKw|].
  split; [exact HKw32|].
  split; [exact Hsum|].
  split; [exact Hge|].
  split; [exact Htn|].
  split; [exact HrunL|].
  split; [exact HsafeL|].
  split; [exact Hhalt|].
  split; [exact HpcL|].
  split; [exact Hrep|].
  split; [exact HhaltX|].
  split; [exact HcellX|].
  split; [exact HrepDyn|].
  split; [exact HhaltDyn'|].
  split; [exact HpcDyn'|].
  split; [exact HoutDyn|].
  split; [exact HipDyn|].
  split; [exact Htrace|].
  exact Haddr.
Qed.

(** ** Reverse projection of an x86-64 binary-HALT witness *)

Lemma X64BinaryHaltRunN_addr :
  forall p rows c,
    X64BinaryHaltRunN p rows c ->
    exists Kw m,
      (m <= Kw)%nat /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c Kw) 0)) = true.
Proof.
  intros p rows c H.
  destruct H as [tn [Kw [m [k [X H]]]]].
  destruct H as
    (_ & HmKw & _ & _ & _ & _ & _ & _ & _ & _ & _ & _ & _ & _ & _ & _ & _ & _ & _ & Haddr).
  exists Kw, m. split; [exact HmKw | exact Haddr].
Qed.

(** ** Generic x86-64 universality modulo the extra-bound premise *)

Theorem nan0s_unified_image_x64_binary_halt_iffN :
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
    (left_infinite_eventually_halts rows c0 <->
     X64BinaryHaltRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hbound Hextra.
  split.
  - intros Hsrc.
    destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
      Hhalt0 Hsrc) as
      [Kw [m [HmKw [Hmpos [Hhaltm [HnotHaltm Hbefore]]]]]].
    pose proof (Hbound Kw m HmKw Hhaltm Hbefore) as Hsum32.
    assert (HKw32 : Kw < 2 ^ 32) by (unfold tape_lo in Hsum32; lia).
    assert (Hexist : exists tn, (Kw + m + 1 < tn)%nat /\
        (264 <= tn)%nat /\ tape_lo + tn <= 2 ^ 32).
    { destruct (le_lt_dec (Kw + m + 2) 512) as [Hsmall | Hbig].
      - exists 512. split; [lia|]. split;
          [apply Nat.ltb_lt; vm_compute; reflexivity |
           exact tape_lo_512_bound].
      - exists (Kw + m + 2). split; [lia|]. split; [lia | exact Hsum32]. }
    destruct Hexist as [tn [Hsum [Hge Htn]]].
    destruct (embed_x86_binary_halt_pc_of_wanderN tn rows c0 Kw m
      Htn HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum Hge)
      as [k [X (Hrun & Hsafe & Hhalt & Hrep & HhaltX &
                HcellX & HpcL & HpcX)]].
    assert (Hextrak : x64_run_extra tn k
        (x64_embedded_loop_init tn rows c0 Kw m)).
    { exact (Hextra tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
        Hhaltm Hbefore Hrun Hsafe Hhalt). }
    assert (HchkExact :
        x64_run_extra_halted_check_exact tn k
          (x64_embedded_loop_init tn rows c0 Kw m) = true).
    { apply x64_run_extra_halted_check_exact_complete.
      - unfold x64_embedded_loop_init. rewrite Hrun. exact Hhalt.
      - exact Hextrak. }
    exact (x64_binary_halt_of_exact_check p rows c0 Kw m tn k
      Hwf Hne Hlen Hok Hhalt0 Hmpos HmKw HKw32 Htn Hsum Hge
      Hhaltm Hbefore HchkExact).
  - intros Hx64.
    destruct (X64BinaryHaltRunN_addr p rows c0 Hx64)
      as [Kw [m [HmKw Haddr]]].
    assert (HcfgRun : c_halted (run m
        (lic_native_init rows c0 Kw)) = true).
    { pose proof (every_zipper_run_has_address_refinement m
        (lic_native_init rows c0 Kw) 0) as Hbis.
      destruct Hbis as [_ [Hh _]].
      rewrite Hh. exact Haddr. }
    apply (proj2 (lic_lifted_halting_equivalence p rows c0
      Hwf Hne Hlen Hok)).
    exists Kw, m. split; [exact HmKw|].
    unfold lic_native_init in HcfgRun. exact HcfgRun.
Qed.

Print Assumptions x64_step_extra_check_exact_sound.
Print Assumptions x64_step_extra_check_exact_complete.
Print Assumptions x64_run_extra_halted_check_exact_sound.
Print Assumptions x64_run_extra_halted_check_exact_complete.
Print Assumptions x64_binary_halt_of_exact_check.
Print Assumptions X64BinaryHaltRunN_addr.
Print Assumptions nan0s_unified_image_x64_binary_halt_iffN.
